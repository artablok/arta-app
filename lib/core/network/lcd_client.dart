library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class LcdException implements Exception {
  final String message;
  final int? statusCode;
  const LcdException(this.message, [this.statusCode]);
  @override
  String toString() => 'LcdException($statusCode): $message';
}

/// Minimal LCD (REST) client for the Arta Quantum network.
/// The HTTP client is injectable so tests can supply a fake.
class LcdClient {
  final String baseUrl;
  final http.Client _http;
  final String baseDenom;

  LcdClient(
      {required this.baseUrl, http.Client? httpClient, this.baseDenom = 'art'})
      : _http = httpClient ?? http.Client();

  Uri _u(String path) => Uri.parse('$baseUrl$path');

  Future<dynamic> _jget(String path) async {
    final r = await _http.get(_u(path));
    if (r.statusCode != 200) {
      throw LcdException(
          'GET $path -> HTTP ${r.statusCode}: ${r.body.substring(0, r.body.length > 160 ? 160 : r.body.length)}',
          r.statusCode);
    }
    return jsonDecode(r.body);
  }

  Future<dynamic> _jpost(String path, Map<String, dynamic> body) async {
    final r = await _http.post(_u(path),
        headers: {'content-type': 'application/json'}, body: jsonEncode(body));
    if (r.statusCode != 200) {
      throw LcdException(
          'POST $path -> HTTP ${r.statusCode}: ${r.body.substring(0, r.body.length > 160 ? 160 : r.body.length)}',
          r.statusCode);
    }
    return jsonDecode(r.body);
  }

  static BigInt _artOf(List<dynamic>? coins) {
    for (final c in coins ?? const []) {
      if (c['denom'] == 'art') {
        final raw = c['amount'] as String;
        // rewards can be fractional base units; keep the whole part
        return BigInt.parse(raw.contains('.') ? raw.split('.').first : raw);
      }
    }
    return BigInt.zero;
  }

  /// Liquid balance of [address] in base units.
  Future<BigInt> getBalance(String address) async {
    final d = await _jget('/cosmos/bank/v1beta1/balances/$address');
    return _artOf((d['balances'] as List?)?.cast<dynamic>());
  }

  Future<AccountInfo> getAccount(String address) async {
    final d = await _jget('/cosmos/auth/v1beta1/accounts/$address');
    final acc = d['account']?['base_account'] ?? d['account'] ?? const {};
    if (acc is! Map || acc['account_number'] == null) {
      // fresh address: not on chain yet -> number/sequence 0
      return AccountInfo(BigInt.zero, BigInt.zero);
    }
    return AccountInfo(
      BigInt.parse(acc['account_number'] as String),
      BigInt.parse(acc['sequence'] as String),
    );
  }

  Future<List<ValidatorInfo>> getValidators() async {
    final d =
        await _jget('/cosmos/staking/v1beta1/validators?pagination.limit=200');
    final out = <ValidatorInfo>[];
    for (final v in (d['validators'] as List? ?? const [])) {
      out.add(ValidatorInfo(
        v['operator_address'] as String,
        (v['description']?['moniker'] as String?) ??
            v['operator_address'] as String,
        BigInt.parse((v['tokens'] as String?) ?? '0'),
      ));
    }
    return out;
  }

  Future<List<DelegationInfo>> getDelegations(String address) async {
    final d = await _jget('/cosmos/staking/v1beta1/delegations/$address');
    final out = <DelegationInfo>[];
    for (final r in (d['delegation_responses'] as List? ?? const [])) {
      out.add(DelegationInfo(
        r['delegation']['validator_address'] as String,
        BigInt.parse((r['balance']?['amount'] as String?) ?? '0'),
      ));
    }
    return out;
  }

  Future<List<RewardInfo>> getRewards(String address) async {
    final d =
        await _jget('/cosmos/distribution/v1beta1/delegators/$address/rewards');
    final out = <RewardInfo>[];
    for (final r in (d['rewards'] as List? ?? const [])) {
      final whole = _artOf((r['reward'] as List?)?.cast<dynamic>());
      out.add(RewardInfo(r['validator_address'] as String, whole));
    }
    return out;
  }

  Future<BlockInfo> getBlock(BigInt height) async {
    final d = await _jget('/cosmos/base/tendermint/v1beta1/blocks/$height');
    final header = d['block']['header'];
    return BlockInfo(
      BigInt.parse(header['height'] as String),
      DateTime.parse(header['time'] as String).toUtc(),
      ((d['block']['data']?['txs']) as List?)?.length ?? 0,
    );
  }

  Future<BroadcastResult> broadcastTx(String txBytesBase64) async {
    final d = await _jpost('/cosmos/tx/v1beta1/txs', {
      'tx_bytes': txBytesBase64,
      'mode': 'BROADCAST_MODE_SYNC',
    });
    final txResponse = d['tx_response'];
    if (txResponse is! Map || txResponse['txhash'] == null) {
      throw LcdException(
          'broadcast failed: ${jsonEncode(d).substring(0, 200)}');
    }
    return BroadcastResult(txResponse['txhash'] as String);
  }

  /// Recent transactions sent by [address] (transfer.sender events).
  Future<List<Map<String, dynamic>>> getTxsBySender(String address,
      {int limit = 10}) async {
    final enc = Uri.encodeQueryComponent(address);
    final d = await _jget(
        "/cosmos/tx/v1beta1/txs?events=transfer.sender='$enc'&order_by=2&pagination.limit=$limit");
    final out = <Map<String, dynamic>>[];
    for (final t in (d['tx_responses'] as List? ?? const [])) {
      out.add({
        'txhash': t['txhash'],
        'height': t['height'],
        'code': int.tryParse((t['code']?.toString()) ?? '0') ?? 0,
      });
    }
    return out;
  }

  Future<TxConfirmation?> getTx(String txHash) async {
    final r = await _http.get(_u('/cosmos/tx/v1beta1/txs/$txHash'));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) {
      throw LcdException('GET tx -> HTTP ${r.statusCode}', r.statusCode);
    }
    final d = jsonDecode(r.body);
    final txResponse = d['tx_response'];
    if (txResponse is! Map) return null;
    return TxConfirmation(
      BigInt.parse((txResponse['height'] as String?) ?? '0'),
      int.parse((txResponse['code']?.toString()) ?? '0'),
    );
  }

  /// Faucet claim on the same API origin. Returns the raw server message.
  Future<String> faucetClaim(String address, {String? ref}) async {
    final r = await _http.post(
      _u('/faucet'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'address': address, if (ref != null) 'ref': ref}),
    );
    if (r.statusCode != 200) {
      throw LcdException(
          'POST /faucet -> HTTP ${r.statusCode}: ${r.body.substring(0, r.body.length > 160 ? 160 : r.body.length)}',
          r.statusCode);
    }
    return r.body;
  }

  Future<int> faucetRefs(String address) async {
    final r = await _http.get(_u('/faucet/refs?address=$address'));
    if (r.statusCode != 200) return 0;
    final d = jsonDecode(r.body);
    return int.tryParse((d['count'] ?? d['invited'] ?? 0).toString()) ?? 0;
  }

  void close() => _http.close();
}
