/// BIP-0032 HD derivation (secp256k1, private only) via package:crypto HMAC-SHA512.

library;

import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'secp256k1.dart' show getPublicKey;

final _n = BigInt.parse(
  'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141',
  radix: 16,
);

class HdNode {
  final Uint8List privateKey;
  final Uint8List chainCode;
  const HdNode(this.privateKey, this.chainCode);
}

List<int> _ser32(int i) {
  final out = Uint8List(4);
  final view = ByteData.view(out.buffer);
  view.setUint32(0, i);
  return out;
}

Uint8List _ser256(BigInt p) {
  final h = p.toRadixString(16).padLeft(64, '0');
  final out = Uint8List(32);
  for (var i = 0; i < 32; i++) {
    out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

BigInt _parse256(Uint8List bytes) => BigInt.parse(
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      radix: 16,
    );

/// Master key from seed (BIP32): HMAC-SHA512(key = "Bitcoin seed", seed).
HdNode masterKeyFromSeed(Uint8List seed) {
  final hmac =
      crypto.Hmac(crypto.sha512, Uint8List.fromList('Bitcoin seed'.codeUnits));
  final I = hmac.convert(seed).bytes;
  return HdNode(
      Uint8List.fromList(I.sublist(0, 32)), Uint8List.fromList(I.sublist(32)));
}

/// Private child derivation; [parentPublicKey] (compressed) required for
/// non-hardened indexes.
HdNode deriveChild(HdNode parent, int index, {Uint8List? parentPublicKey}) {
  final hardened = index >= 0x80000000;
  late List<int> data;
  if (hardened) {
    data = [0x00, ...parent.privateKey, ..._ser32(index)];
  } else {
    final pub = parentPublicKey ?? getPublicKey(parent.privateKey);
    data = [...pub, ..._ser32(index)];
  }
  final hmac = crypto.Hmac(crypto.sha512, parent.chainCode);
  final I = hmac.convert(data).bytes;
  final il = _parse256(Uint8List.fromList(I.sublist(0, 32)));
  final childKey = (il + _parse256(parent.privateKey)) % _n;
  if (il >= _n || childKey == BigInt.zero) {
    throw StateError('invalid child key');
  }
  return HdNode(_ser256(childKey), Uint8List.fromList(I.sublist(32)));
}

/// Derive [path] (e.g. m/44'/118'/0'/0/0) from seed.
HdNode derivePath(Uint8List seed, List<int> path) {
  var node = masterKeyFromSeed(seed);
  for (final index in path) {
    final parentPub = getPublicKey(node.privateKey);
    node = deriveChild(node, index, parentPublicKey: parentPub);
  }
  return node;
}
