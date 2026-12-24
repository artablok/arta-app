library;

/// Convert an ART display string (up to 6 decimals) to base units.
BigInt artToBase(String art) {
  final clean = art.trim();
  final parts = clean.split('.');
  final whole =
      BigInt.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? BigInt.zero;
  var frac = parts.length > 1 ? parts[1] : '';
  frac = '${frac}000000'.substring(0, 6);
  return whole * BigInt.from(1000000) + BigInt.parse(frac);
}

String baseToArt(BigInt base) {
  final whole = base ~/ BigInt.from(1000000);
  var frac = (base % BigInt.from(1000000)).toString().padLeft(6, '0');
  frac = frac.replaceAll(RegExp(r'0+$'), '');
  return frac.isEmpty ? whole.toString() : '$whole.$frac';
}
