/// Bech32 (BIP-0173) encode/decode. Ported from the vector-tested web vendor module.
library;

const _charset = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';
const _generator = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3];

List<int> _hrpExpand(String hrp) {
  final ret = <int>[];
  for (var i = 0; i < hrp.length; i++) {
    ret.add(hrp.codeUnitAt(i) >> 5);
  }
  ret.add(0);
  for (var i = 0; i < hrp.length; i++) {
    ret.add(hrp.codeUnitAt(i) & 31);
  }
  return ret;
}

int _polymod(List<int> values) {
  var chk = 1;
  for (final v in values) {
    final top = chk >> 25;
    chk = ((chk & 0x1ffffff) << 5) ^ v;
    for (var i = 0; i < 5; i++) {
      if ((top >> i) & 1 == 1) chk ^= _generator[i];
    }
  }
  return chk;
}

List<int> _createChecksum(String hrp, List<int> data) {
  final values = [..._hrpExpand(hrp), ...data, 0, 0, 0, 0, 0, 0];
  final mod = _polymod(values) ^ 1;
  return List<int>.generate(6, (p) => (mod >> (5 * (5 - p))) & 31);
}

List<int> _convertBits(List<int> data, int fromBits, int toBits, bool pad) {
  var acc = 0;
  var bits = 0;
  final ret = <int>[];
  final maxv = (1 << toBits) - 1;
  for (final value in data) {
    if (value < 0 || value >> fromBits != 0) {
      throw ArgumentError('invalid data range');
    }
    acc = (acc << fromBits) | value;
    bits += fromBits;
    while (bits >= toBits) {
      bits -= toBits;
      ret.add((acc >> bits) & maxv);
    }
  }
  if (pad) {
    if (bits > 0) ret.add((acc << (toBits - bits)) & maxv);
  } else if (bits >= fromBits || ((acc << (toBits - bits)) & maxv) != 0) {
    throw FormatException('invalid padding');
  }
  return ret;
}

/// Encode [dataBytes] with the given human-readable prefix.
String encodeBech32(String hrp, List<int> dataBytes) {
  final data = _convertBits(dataBytes, 8, 5, true);
  final checksum = _createChecksum(hrp, data);
  final sb = StringBuffer(hrp)..write('1');
  for (final d in [...data, ...checksum]) {
    sb.write(_charset[d]);
  }
  return sb.toString();
}

/// Decode a bech32 string; returns the HRP and the 8-bit payload.
({String hrp, List<int> bytes}) decodeBech32(String address) {
  if (address != address.toLowerCase() && address != address.toUpperCase()) {
    throw FormatException('mixed-case bech32 address');
  }
  final a = address.toLowerCase();
  final sep = a.lastIndexOf('1');
  if (sep < 1 || sep + 7 > a.length) {
    throw FormatException('invalid bech32 shape');
  }
  final hrp = a.substring(0, sep);
  final data = <int>[];
  for (final ch in a.substring(sep + 1).split('')) {
    final v = _charset.indexOf(ch);
    if (v < 0) throw FormatException('invalid bech32 character');
    data.add(v);
  }
  if (_polymod([..._hrpExpand(hrp), ...data]) != 1) {
    throw FormatException('bech32 checksum mismatch');
  }
  return (
    hrp: hrp,
    bytes: _convertBits(data.sublist(0, data.length - 6), 5, 8, false)
  );
}
