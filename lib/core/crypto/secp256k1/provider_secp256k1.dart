/// secp256k1 SigningProvider for the Arta Quantum network.

library;

import 'dart:typed_data';

import '../provider.dart';
import 'bech32.dart';
import 'bip32.dart' show derivePath;
import 'bip39.dart' show mnemonicToSeed;
import 'hashes.dart' show pubkeyToAddressBytes;
import 'secp256k1.dart' show getPublicKey, signDigest;

class Secp256k1Provider extends SigningProvider {
  @override
  final String addressPrefix = 'arta';
  @override
  final String chainId = 'arta-quantum-1';
  @override
  final String baseDenom = 'art';
  @override
  final int decimals = 6;

  static const _cosmosPath = [
    44 | 0x80000000,
    118 | 0x80000000,
    0 | 0x80000000,
    0,
    0
  ];

  @override
  Future<Account> deriveAccount(String mnemonic, {int index = 0}) async {
    final seed = await mnemonicToSeed(mnemonic);
    final path = [..._cosmosPath.sublist(0, 4), index];
    final node = derivePath(seed, path);
    return importPrivateKey(node.privateKey);
  }

  @override
  Account importPrivateKey(Uint8List privateKey) {
    if (privateKey.length != 32) {
      throw ArgumentError('private key must be 32 bytes');
    }
    final pub = getPublicKey(privateKey);
    final address = encodeBech32(addressPrefix, pubkeyToAddressBytes(pub));
    return Account(privateKey, pub, address);
  }

  @override
  Uint8List signDirect(Uint8List signDocBytes, Account account) =>
      signDigest(account.privateKey, signDocBytes);
}
