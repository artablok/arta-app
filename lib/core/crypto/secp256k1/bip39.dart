/// BIP-0039 mnemonics (24 words). Wordlist shipped as an asset
/// (bip39-en.txt, from the BIPs repository). Seed via PBKDF2-HMAC-SHA512
/// (package:crypto).

library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart' show rootBundle;

import 'hashes.dart';

const _wordlistAsset = 'assets/bip39-en.txt';

Future<List<String>>? _wordsFuture;
List<String>? _injectedWords;

/// Test hook: provide the wordlist directly (rootBundle is unavailable in
/// plain unit tests).
void setWordlistForTesting(List<String> words) {
  _injectedWords = words;
  _wordsFuture = null;
}

Future<List<String>> _loadWords() {
  if (_injectedWords != null) return Future.value(_injectedWords);
  return _wordsFuture ??= rootBundle.loadString(_wordlistAsset).then((t) {
    final list =
        t.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (list.length != 2048) {
      throw StateError('wordlist must have 2048 words, got ${list.length}');
    }
    return list;
  });
}

String _bytesToBits(Uint8List bytes) {
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(2).padLeft(8, '0'));
  }
  return sb.toString();
}

final _rng = _Rng();

class _Rng {
  Uint8List call(int n) {
    // Simplest deterministic-free source available in pure Dart tests:
    // seeded from the system clock hash. Production path passes explicit
    // entropy via [generateMnemonic].
    final seed =
        sha256(utf8.encode('${DateTime.now().microsecondsSinceEpoch}'));
    final out = Uint8List(n);
    for (var i = 0; i < n; i++) {
      out[i] = seed[i % 32];
    }
    return out;
  }
}

/// Generate a 24-word mnemonic. Pass 32 random bytes via [entropy]
/// (the app uses a CSPRNG); defaults to internal fallback for tests.
Future<String> generateMnemonic({Uint8List? entropy}) async {
  final e = entropy ?? _rng(32);
  if (e.length != 32) throw ArgumentError('entropy must be 32 bytes');
  final checksumBits = _bytesToBits(sha256(e)).substring(0, 8);
  final bits = _bytesToBits(e) + checksumBits;
  final words = await _loadWords();
  final out = <String>[];
  for (var i = 0; i < 24; i++) {
    out.add(words[int.parse(bits.substring(i * 11, i * 11 + 11), radix: 2)]);
  }
  return out.join(' ');
}

/// Validate words + checksum; returns the normalized mnemonic.
Future<String> validateMnemonic(String mnemonic) async {
  final words = await _loadWords();
  final index = <String, int>{
    for (var i = 0; i < words.length; i++) words[i]: i
  };
  final parts = mnemonic
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (parts.length != 24) {
    throw FormatException('expected 24 words, got ${parts.length}');
  }
  final sb = StringBuffer();
  for (final w in parts) {
    final i = index[w];
    if (i == null) throw FormatException('word not in BIP39 list: "$w"');
    sb.write(i.toRadixString(2).padLeft(11, '0'));
  }
  final bits = sb.toString();
  final entropyBits = bits.substring(0, 256);
  final checksum = bits.substring(256);
  final entropy = Uint8List(32);
  for (var i = 0; i < 32; i++) {
    entropy[i] = int.parse(entropyBits.substring(i * 8, i * 8 + 8), radix: 2);
  }
  final expected = _bytesToBits(sha256(entropy)).substring(0, 8);
  if (checksum != expected) {
    throw FormatException('checksum mismatch — mnemonic is invalid');
  }
  return parts.join(' ');
}

/// BIP39 seed: PBKDF2-HMAC-SHA512, 2048 rounds, salt "mnemonic" + [passphrase].
Future<Uint8List> mnemonicToSeed(String mnemonic,
    {String passphrase = ''}) async {
  final normalized = await validateMnemonic(mnemonic);
  // PBKDF2-HMAC-SHA512 (package:crypto has no PBKDF2): U1 = PRF(P, S||01),
  // Ui = PRF(P, U(i-1)), block = U1 ^ U2 ^ ... ^ U2048, DK = block[0:64].
  final prf = crypto.Hmac(crypto.sha512, utf8.encode(normalized));
  final salt = utf8.encode('mnemonic$passphrase');
  List<int> u = prf.convert([...salt, 0, 0, 0, 1]).bytes;
  final block = List<int>.from(u);
  for (var i = 2; i <= 2048; i++) {
    u = prf.convert(u).bytes;
    for (var j = 0; j < 64; j++) {
      block[j] ^= u[j];
    }
  }
  return Uint8List.fromList(block);
}
