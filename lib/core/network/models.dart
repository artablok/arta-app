library;

/// Small value objects shared by the network layer.
class AccountInfo {
  final BigInt accountNumber;
  final BigInt sequence;
  const AccountInfo(this.accountNumber, this.sequence);
}

class ValidatorInfo {
  final String operatorAddress;
  final String moniker;
  final BigInt tokens;
  const ValidatorInfo(this.operatorAddress, this.moniker, this.tokens);
}

class DelegationInfo {
  final String validatorAddress;
  final BigInt staked;
  const DelegationInfo(this.validatorAddress, this.staked);
}

class RewardInfo {
  final String validatorAddress;
  final BigInt reward;
  const RewardInfo(this.validatorAddress, this.reward);
}

class BlockInfo {
  final BigInt height;
  final DateTime time;
  final int txCount;
  const BlockInfo(this.height, this.time, this.txCount);
}

class BroadcastResult {
  final String txHash;
  const BroadcastResult(this.txHash);
}

class TxConfirmation {
  final BigInt height;
  final int code;
  const TxConfirmation(this.height, this.code);
  bool get success => code == 0;
}
