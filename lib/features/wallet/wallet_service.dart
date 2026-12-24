library;

import '../../core/crypto/provider.dart';
import '../../core/crypto/secp256k1/cosmos_tx.dart' as tx;
import '../../core/network/lcd_client.dart';
import '../../core/network/models.dart';
import '../../core/network/tx_signer.dart';

class Balances {
  final BigInt liquid;
  final BigInt staked;
  final BigInt rewards;
  const Balances(this.liquid, this.staked, this.rewards);
  BigInt get total => liquid + staked + rewards;
}

/// High-level wallet operations over the LCD + signer stack.
class WalletService {
  final LcdClient lcd;
  final TxSigner signer;
  final SigningProvider provider;

  WalletService(
      {required this.lcd, required this.signer, required this.provider});

  Future<Balances> balances(String address) async {
    final results = await Future.wait([
      lcd.getBalance(address),
      lcd.getDelegations(address),
      lcd.getRewards(address),
    ]);
    final liquid = results[0] as BigInt;
    final staked = (results[1] as List<DelegationInfo>)
        .fold(BigInt.zero, (BigInt a, DelegationInfo d) => a + d.staked);
    final rewards = (results[2] as List<RewardInfo>)
        .fold(BigInt.zero, (BigInt a, RewardInfo r) => a + r.reward);
    return Balances(liquid, staked, rewards);
  }

  Future<String> send({
    required Account account,
    required String to,
    required String amountBase,
  }) =>
      _signBroadcast(
        account,
        [
          TxMessageRef(
            '/cosmos.bank.v1beta1.MsgSend',
            tx.encodeMsgSend(
              fromAddress: account.address,
              toAddress: to,
              denom: provider.baseDenom,
              amount: amountBase,
            ),
          ),
        ],
        FeePolicy.sendGas,
      );

  Future<String> delegate({
    required Account account,
    required String validator,
    required String amountBase,
  }) =>
      _signBroadcast(
        account,
        [
          TxMessageRef(
            '/cosmos.staking.v1beta1.MsgDelegate',
            tx.encodeMsgDelegate(
              delegatorAddress: account.address,
              validatorAddress: validator,
              denom: provider.baseDenom,
              amount: amountBase,
            ),
          ),
        ],
        FeePolicy.delegateGas,
      );

  Future<String> collectRewards({
    required Account account,
    required List<RewardInfo> rewards,
  }) {
    final msgs = <TxMessageRef>[];
    for (final r in rewards) {
      if (r.reward <= BigInt.zero) continue;
      msgs.add(TxMessageRef(
        '/cosmos.distribution.v1beta1.MsgWithdrawDelegatorReward',
        tx.encodeMsgWithdrawDelegatorReward(
          delegatorAddress: account.address,
          validatorAddress: r.validatorAddress,
        ),
      ));
    }
    if (msgs.isEmpty) {
      throw StateError('no rewards to collect');
    }
    final gas = FeePolicy.withdrawGasPerValidator +
        FeePolicy.withdrawGasExtra * (msgs.length - 1);
    return _signBroadcast(account, msgs, gas);
  }

  Future<String> _signBroadcast(
    Account account,
    List<TxMessageRef> messages,
    int gas,
  ) async {
    final info = await lcd.getAccount(account.address);
    final built = await signer.buildAndSign(
      account: account,
      messages: messages,
      accountInfo: info,
      gasLimit: gas,
    );
    final res = await lcd.broadcastTx(built.txBytesBase64);
    return res.txHash;
  }

  /// Waits for inclusion and returns the confirmation (throws if code != 0).
  Future<TxConfirmation> confirmIncluded(String txHash) async {
    for (var i = 0; i < 30; i++) {
      final tx = await lcd.getTx(txHash);
      if (tx != null) {
        if (!tx.success) {
          throw StateError('tx $txHash included with non-zero code ${tx.code}');
        }
        return tx;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    throw StateError('tx $txHash not included within the confirmation window');
  }
}
