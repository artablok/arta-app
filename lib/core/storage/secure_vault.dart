library;

import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../crypto/secp256k1/hashes.dart' show sha256;

String _b64(Uint8List bytes) => base64EncodeShim(bytes);

String base64EncodeShim(Uint8List bytes) {
  const table =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final sb = StringBuffer();
  for (var i = 0; i < bytes.length; i += 3) {
    final a = bytes[i];
    final b = i + 1 < bytes.length ? bytes[i + 1] : 0;
    final c = i + 2 < bytes.length ? bytes[i + 2] : 0;
    sb.write(table[a >> 2]);
    sb.write(table[((a & 3) << 4) | (b >> 4)]);
    sb.write(i + 1 < bytes.length ? table[((b & 15) << 2) | (c >> 6)] : '=');
    sb.write(i + 2 < bytes.length ? table[c & 63] : '=');
  }
  return sb.toString();
}

Uint8List base64DecodeShim(String s) {
  const table =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final clean = s.replaceAll('=', '');
  final out = <int>[];
  for (var i = 0; i < clean.length; i += 4) {
    final chunk =
        clean.substring(i, i + 4 > clean.length ? clean.length : i + 4);
    final n = chunk.length;
    final a = table.indexOf(chunk[0]);
    final b = n > 1 ? table.indexOf(chunk[1]) : 0;
    final c = n > 2 ? table.indexOf(chunk[2]) : 0;
    final d = n > 3 ? table.indexOf(chunk[3]) : 0;
    out.add((a << 2) | (b >> 4));
    if (n > 2) out.add(((b & 15) << 4) | (c >> 2));
    if (n > 3) out.add(((c & 3) << 6) | d);
  }
  return Uint8List.fromList(out);
}

/// PIN hashing: sha256 of (pin || device salt). The salt lives in the vault
/// next to the hash; this is a gate against casual access, not a KDF.
Uint8List pinDigest(String pin, Uint8List salt) {
  final bytes = <int>[...pin.codeUnits, ...salt];
  return sha256(Uint8List.fromList(bytes));
}

/// Key-material storage abstraction (testable).
abstract class KeyVault {
  Future<bool> hasPrivateKey();
  Future<Uint8List?> loadPrivateKey();
  Future<void> savePrivateKey(Uint8List key);
  Future<void> forget();
}

/// Platform secure storage backed (Keychain / Keystore).
class SecureKeyVault implements KeyVault {
  final FlutterSecureStorage _storage;
  static const _keyKey = 'arta_private_key_b64';
  static const _pinSaltKey = 'arta_pin_salt_b64';
  static const _pinHashKey = 'arta_pin_hash_b64';

  SecureKeyVault({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<bool> hasPrivateKey() async =>
      await _storage.containsKey(key: _keyKey);

  @override
  Future<Uint8List?> loadPrivateKey() async {
    final b64 = await _storage.read(key: _keyKey);
    return b64 == null ? null : base64DecodeShim(b64);
  }

  @override
  Future<void> savePrivateKey(Uint8List key) =>
      _storage.write(key: _keyKey, value: _b64(key));

  @override
  Future<void> forget() => _storage.deleteAll();

  // ---- PIN ----

  Future<bool> hasPin() async => await _storage.containsKey(key: _pinHashKey);

  Future<void> setPin(String pin) async {
    final salt = _randomBytes(16);
    await _storage.write(key: _pinSaltKey, value: _b64(salt));
    await _storage.write(key: _pinHashKey, value: _b64(pinDigest(pin, salt)));
  }

  Future<bool> verifyPin(String pin) async {
    final saltB64 = await _storage.read(key: _pinSaltKey);
    final hashB64 = await _storage.read(key: _pinHashKey);
    if (saltB64 == null || hashB64 == null) return false;
    final salt = base64DecodeShim(saltB64);
    final want = base64DecodeShim(hashB64);
    final got = pinDigest(pin, salt);
    if (got.length != want.length) return false;
    var diff = 0;
    for (var i = 0; i < got.length; i++) {
      diff |= got[i] ^ want[i];
    }
    return diff == 0;
  }

  Uint8List _randomBytes(int n) {
    // crypto.getRandomValues equivalent is not available in pure Dart; the
    // app layer injects entropy via [savePrivateKey] flows. For the salt we
    // hash high-resolution time + counter (acceptable for a PIN salt).
    final seed = DateTime.now().microsecondsSinceEpoch;
    final out = Uint8List(n);
    var x = BigInt.from(seed) * BigInt.from(0x9E3779B97F4A7C15) +
        BigInt.from(0x243F6A88);
    for (var i = 0; i < n; i++) {
      x = (x * BigInt.from(6364136223846793005) +
              BigInt.from(1442695040888963407)) &
          (BigInt.one << 64) - BigInt.one;
      out[i] = (x & BigInt.from(0xff)).toInt();
    }
    return out;
  }
}

/// In-memory vault for tests.
class MemoryKeyVault implements KeyVault {
  Uint8List? key;
  @override
  Future<bool> hasPrivateKey() async => key != null;
  @override
  Future<Uint8List?> loadPrivateKey() async => key;
  @override
  Future<void> savePrivateKey(Uint8List k) async => key = k;
  @override
  Future<void> forget() async => key = null;
}
