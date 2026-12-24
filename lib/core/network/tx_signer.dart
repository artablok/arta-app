library;

import 'dart:convert';
import 'dart:typed_data';

import '../crypto/provider.dart';
import '../crypto/secp256k1/cosmos_tx.dart' as tx;
import '../crypto/secp256k1/hashes.dart' show sha256;
import 'models.dart';

/// Chain fee policy: 0.057 art per gas unit, mirroring the web wallet.
class FeePolicy {
  static const gasPriceMilli = 57; // 0.057 art
  static const sendGas = 100000;
  static const delegateGas = 200000;
  static const withdrawGasPerValidator = 200000;
  static const withdrawGasExtra = 150000;

  static String feeFor(int gas) {
    final fee =
        (BigInt.from(gas) * BigInt.from(gasPriceMilli)) ~/ BigInt.from(1000);
    return fee == BigInt.zero ? '1' : fee.toString();
  }
}

class TxBuildResult {
  final Uint8List txBytes;
  final String txBytesBase64;
  final String feeAmount;
  final int gasLimit;
  const TxBuildResult({
    required this.txBytes,
    required this.txBytesBase64,
    required this.feeAmount,
    required this.gasLimit,
  });
}

/// Builds, signs (SIGN_MODE_DIRECT) and encodes a transaction.
class TxSigner {
  final SigningProvider provider;
  const TxSigner(this.provider);

  /// Sign [messages] with the account's current on-chain state.
  Future<TxBuildResult> buildAndSign({
    required Account account,
    required List<TxMessageRef> messages,
    required AccountInfo accountInfo,
    required int gasLimit,
    String memo = '',
  }) async {
    final feeAmount = FeePolicy.feeFor(gasLimit);
    final bodyBytes = tx.encodeTxBody(
      messages.map((m) => tx.TxMessage(m.typeUrl, m.value)).toList(),
      memo,
    );
    final authInfoBytes = tx.encodeAuthInfo(
      pubkeyCompressed: account.publicKeyCompressed,
      sequence: accountInfo.sequence,
      feeDenom: provider.baseDenom,
      feeAmount: feeAmount,
      gasLimit: BigInt.from(gasLimit),
    );
    final signDoc = tx.encodeSignDoc(
      bodyBytes: bodyBytes,
      authInfoBytes: authInfoBytes,
      chainId: provider.chainId,
      accountNumber: accountInfo.accountNumber,
    );
    final digest = sha256(Uint8List.fromList(signDoc));
    final signature = provider.signDirect(digest, account);
    final txBytes = tx.encodeTxRaw(
      bodyBytes: bodyBytes,
      authInfoBytes: authInfoBytes,
      signatures: [signature],
    );
    return TxBuildResult(
      txBytes: Uint8List.fromList(txBytes),
      txBytesBase64: base64Encode(Uint8List.fromList(txBytes)),
      feeAmount: feeAmount,
      gasLimit: gasLimit,
    );
  }
}
