library;

import 'dart:typed_data';

/// SHA-256 and RIPEMD-160 (pure Dart, no native code).
/// Ported from the vector-tested arta-wallet web vendor modules
/// (RIPEMD-160 structure per hash.js, MIT, Fedor Indutny).

const _k256 = [
  0x428a2f98,
  0x71374491,
  0xb5c0fbcf,
  0xe9b5dba5,
  0x3956c25b,
  0x59f111f1,
  0x923f82a4,
  0xab1c5ed5,
  0xd807aa98,
  0x12835b01,
  0x243185be,
  0x550c7dc3,
  0x72be5d74,
  0x80deb1fe,
  0x9bdc06a7,
  0xc19bf174,
  0xe49b69c1,
  0xefbe4786,
  0x0fc19dc6,
  0x240ca1cc,
  0x2de92c6f,
  0x4a7484aa,
  0x5cb0a9dc,
  0x76f988da,
  0x983e5152,
  0xa831c66d,
  0xb00327c8,
  0xbf597fc7,
  0xc6e00bf3,
  0xd5a79147,
  0x06ca6351,
  0x14292967,
  0x27b70a85,
  0x2e1b2138,
  0x4d2c6dfc,
  0x53380d13,
  0x650a7354,
  0x766a0abb,
  0x81c2c92e,
  0x92722c85,
  0xa2bfe8a1,
  0xa81a664b,
  0xc24b8b70,
  0xc76c51a3,
  0xd192e819,
  0xd6990624,
  0xf40e3585,
  0x106aa070,
  0x19a4c116,
  0x1e376c08,
  0x2748774c,
  0x34b0bcb5,
  0x391c0cb3,
  0x4ed8aa4a,
  0x5b9cca4f,
  0x682e6ff3,
  0x748f82ee,
  0x78a5636f,
  0x84c87814,
  0x8cc70208,
  0x90befffa,
  0xa4506ceb,
  0xbef9a3f7,
  0xc67178f2,
];

int _rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xffffffff;

Uint8List _padded(List<int> msg, Endian endian) {
  final bitLen = msg.length * 8;
  final total = msg.length + 1 + 8;
  final buf = Uint8List(total + ((64 - (total % 64)) % 64));
  buf.setRange(0, msg.length, msg);
  buf[msg.length] = 0x80;
  final view = ByteData.view(buf.buffer);
  if (endian == Endian.big) {
    // SHA-256: big-endian length, high word first.
    view.setUint32(buf.length - 8, bitLen ~/ 0x100000000, endian);
    view.setUint32(buf.length - 4, bitLen & 0xffffffff, endian);
  } else {
    // RIPEMD-160: little-endian length, low word at length-8 (word 14).
    view.setUint32(buf.length - 8, bitLen & 0xffffffff, endian);
    view.setUint32(buf.length - 4, bitLen ~/ 0x100000000, endian);
  }
  return buf;
}

/// SHA-256 digest of [data].
Uint8List sha256(List<int> data) {
  final msg = Uint8List.fromList(data);
  final buf = _padded(msg, Endian.big);
  final view = ByteData.view(buf.buffer);
  var h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
  var h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;
  final w = List<int>.filled(64, 0);
  for (var off = 0; off < buf.length; off += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = view.getUint32(off + i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ (~e & g);
      final t1 = (h + s1 + ch + _k256[i] + w[i]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }
  final out = Uint8List(32);
  final ov = ByteData.view(out.buffer);
  ov.setUint32(0, h0);
  ov.setUint32(4, h1);
  ov.setUint32(8, h2);
  ov.setUint32(12, h3);
  ov.setUint32(16, h4);
  ov.setUint32(20, h5);
  ov.setUint32(24, h6);
  ov.setUint32(28, h7);
  return out;
}

const _r160 = [
  0,
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
  7,
  4,
  13,
  1,
  10,
  6,
  15,
  3,
  12,
  0,
  9,
  5,
  2,
  14,
  11,
  8,
  3,
  10,
  14,
  4,
  9,
  15,
  8,
  1,
  2,
  7,
  0,
  6,
  13,
  11,
  5,
  12,
  1,
  9,
  11,
  10,
  0,
  8,
  12,
  4,
  13,
  3,
  7,
  15,
  14,
  5,
  6,
  2,
  4,
  0,
  5,
  9,
  7,
  12,
  2,
  10,
  14,
  1,
  3,
  8,
  11,
  6,
  15,
  13,
];
const _r160h = [
  5,
  14,
  7,
  0,
  9,
  2,
  11,
  4,
  13,
  6,
  15,
  8,
  1,
  10,
  3,
  12,
  6,
  11,
  3,
  7,
  0,
  13,
  5,
  10,
  14,
  15,
  8,
  12,
  4,
  9,
  1,
  2,
  15,
  5,
  1,
  3,
  7,
  14,
  6,
  9,
  11,
  8,
  12,
  2,
  10,
  0,
  4,
  13,
  8,
  6,
  4,
  1,
  3,
  11,
  15,
  0,
  5,
  12,
  2,
  13,
  9,
  7,
  10,
  14,
  12,
  15,
  10,
  4,
  1,
  5,
  8,
  7,
  6,
  2,
  13,
  14,
  0,
  3,
  9,
  11,
];
const _s160 = [
  11,
  14,
  15,
  12,
  5,
  8,
  7,
  9,
  11,
  13,
  14,
  15,
  6,
  7,
  9,
  8,
  7,
  6,
  8,
  13,
  11,
  9,
  7,
  15,
  7,
  12,
  15,
  9,
  11,
  7,
  13,
  12,
  11,
  13,
  6,
  7,
  14,
  9,
  13,
  15,
  14,
  8,
  13,
  6,
  5,
  12,
  7,
  5,
  11,
  12,
  14,
  15,
  14,
  15,
  9,
  8,
  9,
  14,
  5,
  6,
  8,
  6,
  5,
  12,
  9,
  15,
  5,
  11,
  6,
  8,
  13,
  12,
  5,
  12,
  13,
  14,
  11,
  8,
  5,
  6,
];
const _s160h = [
  8,
  9,
  9,
  11,
  13,
  15,
  15,
  5,
  7,
  7,
  8,
  11,
  14,
  14,
  12,
  6,
  9,
  13,
  15,
  7,
  12,
  8,
  9,
  11,
  7,
  7,
  12,
  7,
  6,
  15,
  13,
  11,
  9,
  7,
  15,
  11,
  8,
  6,
  6,
  14,
  12,
  13,
  5,
  14,
  13,
  13,
  7,
  5,
  15,
  5,
  8,
  11,
  14,
  14,
  6,
  14,
  6,
  9,
  12,
  9,
  12,
  5,
  15,
  8,
  8,
  5,
  12,
  9,
  12,
  5,
  14,
  6,
  8,
  13,
  6,
  5,
  15,
  13,
  11,
  11,
];

int _rol(int x, int n) => ((x << n) | (x >>> (32 - n))) & 0xffffffff;

int _rf(int j, int x, int y, int z) {
  if (j <= 15) return x ^ y ^ z;
  if (j <= 31) return (x & y) | (~x & z);
  if (j <= 47) return (x | ~y) ^ z;
  if (j <= 63) return (x & z) | (y & ~z);
  return x ^ (y | ~z);
}

int _k160(int j) {
  if (j <= 15) return 0x00000000;
  if (j <= 31) return 0x5a827999;
  if (j <= 47) return 0x6ed9eba1;
  if (j <= 63) return 0x8f1bbcdc;
  return 0xa953fd4e;
}

int _k160h(int j) {
  if (j <= 15) return 0x50a28be6;
  if (j <= 31) return 0x5c4dd124;
  if (j <= 47) return 0x6d703ef3;
  if (j <= 63) return 0x7a6d76e9;
  return 0x00000000;
}

/// RIPEMD-160 digest of [data].
Uint8List ripemd160(List<int> data) {
  final buf = _padded(data, Endian.little);
  final view = ByteData.view(buf.buffer);
  final h = [0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476, 0xc3d2e1f0];
  final x = List<int>.filled(16, 0);
  for (var off = 0; off < buf.length; off += 64) {
    for (var i = 0; i < 16; i++) {
      x[i] = view.getUint32(off + i * 4, Endian.little);
    }
    var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4];
    var ah = a, bh = b, ch = c, dh = d, eh = e;
    for (var j = 0; j < 80; j++) {
      var t = (a + _rf(j, b, c, d) + x[_r160[j]] + _k160(j)) & 0xffffffff;
      t = (_rol(t, _s160[j]) + e) & 0xffffffff;
      a = e;
      e = d;
      d = _rol(c, 10);
      c = b;
      b = t;
      t = (ah + _rf(79 - j, bh, ch, dh) + x[_r160h[j]] + _k160h(j)) &
          0xffffffff;
      t = (_rol(t, _s160h[j]) + eh) & 0xffffffff;
      ah = eh;
      eh = dh;
      dh = _rol(ch, 10);
      ch = bh;
      bh = t;
    }
    final t = (h[1] + c + dh) & 0xffffffff;
    h[1] = (h[2] + d + eh) & 0xffffffff;
    h[2] = (h[3] + e + ah) & 0xffffffff;
    h[3] = (h[4] + a + bh) & 0xffffffff;
    h[4] = (h[0] + b + ch) & 0xffffffff;
    h[0] = t;
    // ignore: avoid_print
  }
  final out = Uint8List(20);
  final ov = ByteData.view(out.buffer);
  for (var i = 0; i < 5; i++) {
    ov.setUint32(i * 4, h[i], Endian.little);
  }
  return out;
}

/// Cosmos address bytes = RIPEMD160(SHA256(compressed pubkey)).
Uint8List pubkeyToAddressBytes(Uint8List compressedPubkey) =>
    ripemd160(sha256(compressedPubkey));
