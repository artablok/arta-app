/// Cosmos SDK transaction wire encoding (protobuf, pure Dart).
/// Ported from the vector-tested arta-wallet web vendor module;
/// proto3 default-omission semantics match Go marshaling.

library;

import 'dart:convert';
import 'dart:typed_data';

List<int> _varint(BigInt n) {
  var v = n;
  final out = <int>[];
  do {
    var b = (v & BigInt.from(0x7f)).toInt();
    v = v >> 7;
    if (v > BigInt.zero) b |= 0x80;
    out.add(b);
  } while (v > BigInt.zero);
  return out;
}

List<int> _tag(int field, int wire) =>
    _varint(BigInt.from((field << 3) | wire));

List<int> _bytesField(int field, List<int> bytes) =>
    [..._tag(field, 2), ..._varint(BigInt.from(bytes.length)), ...bytes];

List<int> _stringField(int field, String s) =>
    _bytesField(field, utf8.encode(s));

List<int> _uint64Field(int field, BigInt n) =>
    [..._tag(field, 0), ..._varint(n)];

List<int> _any(String typeUrl, List<int> valueBytes) =>
    [..._stringField(1, typeUrl), ..._bytesField(2, valueBytes)];

List<int> _coin(String denom, String amount) =>
    [..._stringField(1, denom), ..._stringField(2, amount)];

/// cosmos.bank.v1beta1.MsgSend
List<int> encodeMsgSend({
  required String fromAddress,
  required String toAddress,
  required String denom,
  required String amount,
}) =>
    [
      ..._stringField(1, fromAddress),
      ..._stringField(2, toAddress),
      ..._bytesField(3, _coin(denom, amount)),
    ];

/// cosmos.staking.v1beta1.MsgDelegate
List<int> encodeMsgDelegate({
  required String delegatorAddress,
  required String validatorAddress,
  required String denom,
  required String amount,
}) =>
    [
      ..._stringField(1, delegatorAddress),
      ..._stringField(2, validatorAddress),
      ..._bytesField(3, _coin(denom, amount)),
    ];

/// cosmos.distribution.v1beta1.MsgWithdrawDelegatorReward
List<int> encodeMsgWithdrawDelegatorReward({
  required String delegatorAddress,
  required String validatorAddress,
}) =>
    [
      ..._stringField(1, delegatorAddress),
      ..._stringField(2, validatorAddress)
    ];

class TxMessage {
  final String typeUrl;
  final List<int> value;
  const TxMessage(this.typeUrl, this.value);
}

/// cosmos.tx.v1beta1.TxBody
List<int> encodeTxBody(List<TxMessage> messages, String memo) {
  final body = <int>[
    for (final m in messages) ..._bytesField(1, _any(m.typeUrl, m.value)),
  ];
  return [...body, ..._stringField(2, memo)];
}

const signModeDirect = 1;

/// cosmos.tx.v1beta1.AuthInfo; sequence 0 is omitted (proto3 default).
List<int> encodeAuthInfo({
  required Uint8List pubkeyCompressed,
  required BigInt sequence,
  required String feeDenom,
  required String feeAmount,
  required BigInt gasLimit,
}) {
  final pubkeyAny = _any(
    '/cosmos.crypto.secp256k1.PubKey',
    _bytesField(1, pubkeyCompressed),
  );
  final single = _uint64Field(1, BigInt.from(signModeDirect));
  final modeInfo = _bytesField(
      2, [..._tag(1, 2), ..._varint(BigInt.from(single.length)), ...single]);
  final signerInfo = sequence == BigInt.zero
      ? [..._bytesField(1, pubkeyAny), ...modeInfo]
      : [
          ..._bytesField(1, pubkeyAny),
          ...modeInfo,
          ..._uint64Field(3, sequence)
        ];
  final fee = [
    ..._bytesField(1, _coin(feeDenom, feeAmount)),
    ..._uint64Field(2, gasLimit),
  ];
  return [..._bytesField(1, signerInfo), ..._bytesField(2, fee)];
}

/// cosmos.tx.v1beta1.SignDoc
List<int> encodeSignDoc({
  required List<int> bodyBytes,
  required List<int> authInfoBytes,
  required String chainId,
  required BigInt accountNumber,
}) =>
    [
      ..._bytesField(1, bodyBytes),
      ..._bytesField(2, authInfoBytes),
      ..._stringField(3, chainId),
      ..._uint64Field(4, accountNumber),
    ];

/// cosmos.tx.v1beta1.TxRaw
List<int> encodeTxRaw({
  required List<int> bodyBytes,
  required List<int> authInfoBytes,
  required List<List<int>> signatures,
}) =>
    [
      ..._bytesField(1, bodyBytes),
      ..._bytesField(2, authInfoBytes),
      for (final s in signatures) ..._bytesField(3, s),
    ];
