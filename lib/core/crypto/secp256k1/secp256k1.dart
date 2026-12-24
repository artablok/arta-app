/// Minimal secp256k1 ECDSA over Dart BigInt for the Arta Quantum wallet.
/// Ported from the vector-tested arta-wallet web vendor module.
/// Deterministic RFC 6979 nonces, low-S signatures. Not constant-time.

library;

import 'dart:typed_data';

import 'hashes.dart';

final _p = BigInt.two.pow(256) - BigInt.two.pow(32) - BigInt.from(977);
final _n = BigInt.parse(
  'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141',
  radix: 16,
);
final _gx = BigInt.parse(
  '79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798',
  radix: 16,
);
final _gy = BigInt.parse(
  '483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8',
  radix: 16,
);

final _g = [_gx, _gy];

BigInt _mod(BigInt a, BigInt m) {
  final r = a % m;
  return r >= BigInt.zero ? r : r + m;
}

BigInt _powMod(BigInt base, BigInt exp, BigInt m) {
  var result = BigInt.one;
  var b = _mod(base, m);
  var e = exp;
  while (e > BigInt.zero) {
    if (e.isOdd) result = _mod(result * b, m);
    b = _mod(b * b, m);
    e >>= 1;
  }
  return result;
}

BigInt _invMod(BigInt a, BigInt m) {
  var oldR = _mod(a, m);
  var r = m;
  var oldS = BigInt.one;
  var s = BigInt.zero;
  while (r != BigInt.zero) {
    final q = oldR ~/ r;
    final tmpR = r;
    r = oldR - q * r;
    oldR = tmpR;
    final tmpS = s;
    s = oldS - q * s;
    oldS = tmpS;
  }
  return _mod(oldS, m);
}

List<BigInt>? _pointAdd(List<BigInt>? p1, List<BigInt>? p2) {
  if (p1 == null) return p2;
  if (p2 == null) return p1;
  final x1 = p1[0], y1 = p1[1], x2 = p2[0], y2 = p2[1];
  if (x1 == x2 && _mod(y1 + y2, _p) == BigInt.zero) return null;
  late BigInt m;
  if (x1 == x2 && y1 == y2) {
    m = _mod((BigInt.from(3) * x1 * x1) * _invMod(BigInt.two * y1, _p), _p);
  } else {
    m = _mod((y2 - y1) * _invMod(x2 - x1, _p), _p);
  }
  final x3 = _mod(m * m - x1 - x2, _p);
  final y3 = _mod(m * (x1 - x3) - y1, _p);
  return [x3, y3];
}

List<BigInt>? _scalarMul(BigInt k, List<BigInt> point) {
  List<BigInt>? result;
  var addend = point;
  var kk = _mod(k, _n);
  while (kk > BigInt.zero) {
    if (kk.isOdd) {
      result = _pointAdd(result, addend);
    }
    addend = _pointAdd(addend, addend)!;
    kk >>= 1;
  }
  return result;
}

String _hex(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List _bigTo32(BigInt b) {
  final h = b.toRadixString(16).padLeft(64, '0');
  final out = Uint8List(32);
  for (var i = 0; i < 32; i++) {
    out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

List<int> _concat(List<int> a, List<int> b) => [...a, ...b];

List<int> _hmacSha256(Uint8List key, List<int> msg) {
  const block = 64;
  var k = key;
  if (k.length > block) k = sha256(k);
  final ipad = List<int>.filled(block, 0x36);
  final opad = List<int>.filled(block, 0x5c);
  for (var i = 0; i < k.length; i++) {
    ipad[i] ^= k[i];
    opad[i] ^= k[i];
  }
  final inner = _concat(ipad, msg);
  return sha256(_concat(opad, sha256(inner)));
}

BigInt _deterministicK(BigInt priv, Uint8List digest) {
  final x = _bigTo32(priv);
  final h1 = digest.length == 32 ? digest : sha256(digest);
  var v = Uint8List(32);
  for (var i = 0; i < 32; i++) {
    v[i] = 0x01;
  }
  var k = Uint8List(32);
  k = Uint8List.fromList(
      _hmacSha256(k, _concat(_concat(v, [0x00]), _concat(x, h1))));
  v = Uint8List.fromList(_hmacSha256(k, v));
  k = Uint8List.fromList(
      _hmacSha256(k, _concat(_concat(v, [0x01]), _concat(x, h1))));
  v = Uint8List.fromList(_hmacSha256(k, v));
  for (;;) {
    v = Uint8List.fromList(_hmacSha256(k, v));
    final candidate = BigInt.parse(_hex(v), radix: 16);
    if (candidate >= BigInt.one && candidate < _n) return candidate;
    k = Uint8List.fromList(_hmacSha256(k, _concat(v, [0x00])));
    v = Uint8List.fromList(_hmacSha256(k, v));
  }
}

/// Compressed secp256k1 public key (33 bytes) for a 32-byte private key.
Uint8List getPublicKey(Uint8List privkey, {bool compressed = true}) {
  final priv = BigInt.parse(_hex(privkey), radix: 16);
  if (priv <= BigInt.zero || priv >= _n) {
    throw ArgumentError('private key out of range');
  }
  final point = _scalarMul(priv, _g)!;
  final xb = _bigTo32(point[0]);
  if (!compressed) {
    final out = Uint8List(65);
    out[0] = 0x04;
    out.setRange(1, 33, xb);
    out.setRange(33, 65, _bigTo32(point[1]));
    return out;
  }
  final out = Uint8List(33);
  out[0] = point[1].isEven ? 0x02 : 0x03;
  out.setRange(1, 33, xb);
  return out;
}

/// Deterministic low-S ECDSA signature (r || s, 64 bytes) over a 32-byte digest.
Uint8List signDigest(Uint8List privkey, Uint8List digest32) {
  final priv = BigInt.parse(_hex(privkey), radix: 16);
  if (priv <= BigInt.zero || priv >= _n) {
    throw ArgumentError('private key out of range');
  }
  final z = BigInt.parse(_hex(digest32), radix: 16);
  final k = _deterministicK(priv, digest32);
  final r = _mod(_scalarMul(k, _g)![0], _n);
  if (r == BigInt.zero) throw StateError('bad nonce');
  var s = _mod(_invMod(k, _n) * (z + r * priv), _n);
  if (s == BigInt.zero) throw StateError('bad signature');
  if (s > _n >> 1) s = _n - s; // low-S
  final out = Uint8List(64);
  out.setRange(0, 32, _bigTo32(r));
  out.setRange(32, 64, _bigTo32(s));
  return out;
}

List<BigInt>? _decompress(Uint8List bytes) {
  if (bytes.length == 33 && (bytes[0] == 0x02 || bytes[0] == 0x03)) {
    final x = BigInt.parse(_hex(bytes.sublist(1)), radix: 16);
    final y2 = _mod(x * x * x + BigInt.from(7), _p);
    var y = _powMod(y2, (_p + BigInt.one) ~/ BigInt.from(4), _p);
    if (y.isEven != (bytes[0] == 0x02)) y = _p - y;
    return [x, y];
  }
  if (bytes.length == 65 && bytes[0] == 0x04) {
    return [
      BigInt.parse(_hex(bytes.sublist(1, 33)), radix: 16),
      BigInt.parse(_hex(bytes.sublist(33)), radix: 16),
    ];
  }
  return null;
}

/// ECDSA verification (used by tests; the wallet itself only signs).
bool verifyDigest(
    Uint8List compressedPubkey, Uint8List digest32, Uint8List signature64) {
  final q = _decompress(compressedPubkey);
  if (q == null) return false;
  final r = BigInt.parse(_hex(signature64.sublist(0, 32)), radix: 16);
  final s = BigInt.parse(_hex(signature64.sublist(32)), radix: 16);
  if (r < BigInt.one || r >= _n || s < BigInt.one || s >= _n) return false;
  final z = BigInt.parse(_hex(digest32), radix: 16);
  final w = _invMod(s, _n);
  final u1 = _mod(z * w, _n);
  final u2 = _mod(r * w, _n);
  final pt = _pointAdd(_scalarMul(u1, _g)!, _scalarMul(u2, q)!);
  if (pt == null) return false;
  return _mod(pt[0], _n) == r;
}
