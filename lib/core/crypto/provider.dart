/// Crypto-provider abstraction (see docs/adr/ADR-001-flutter-stack.md).

library;

import 'dart:typed_data';

/// A derived on-chain account.
class Account {
  final Uint8List privateKey;
  final Uint8List publicKeyCompressed;
  final String address;
  const Account(this.privateKey, this.publicKeyCompressed, this.address);
}

/// Transaction request handed to a provider for signing.
class TxRequest {
  final List<TxMessageRef> messages;
  final String memo;
  final BigInt gasLimit;
  final String feeAmount;
  final BigInt accountNumber;
  final BigInt sequence;
  const TxRequest({
    required this.messages,
    required this.memo,
    required this.gasLimit,
    required this.feeAmount,
    required this.accountNumber,
    required this.sequence,
  });
}

/// Reference to an encoded message: its protobuf Any type URL + value bytes.
class TxMessageRef {
  final String typeUrl;
  final List<int> value;
  const TxMessageRef(this.typeUrl, this.value);
}

/// Swappable signing backend: secp256k1 today, post-quantum / new chains later.
abstract class SigningProvider {
  String get addressPrefix;
  String get chainId;
  String get baseDenom;
  int get decimals;

  /// Derive account [index] (BIP44) from a 24-word mnemonic.
  Future<Account> deriveAccount(String mnemonic, {int index = 0});

  /// Import from a raw 32-byte private key.
  Account importPrivateKey(Uint8List privateKey);

  /// Sign [signDocBytes] (already SHA-256 digested by the caller flow);
  /// returns the fixed-length 64-byte signature.
  Uint8List signDirect(Uint8List signDocBytes, Account account);

  /// Optional: export helpers live in the app layer, not here.
}
