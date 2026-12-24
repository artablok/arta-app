import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:arta_app/core/crypto/secp256k1/bech32.dart';
import 'dart:io';

import 'package:arta_app/core/crypto/secp256k1/bip39.dart'
    show
        generateMnemonic,
        mnemonicToSeed,
        setWordlistForTesting,
        validateMnemonic;
import 'package:arta_app/core/crypto/secp256k1/cosmos_tx.dart';
import 'package:arta_app/core/crypto/secp256k1/hashes.dart';
import 'package:arta_app/core/crypto/secp256k1/secp256k1.dart'
    show getPublicKey, signDigest, verifyDigest;

String hex(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List fromHex(String h) {
  final out = Uint8List(h.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(h.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

Uint8List repeatByte(int b, int n) => Uint8List.fromList(List.filled(n, b));

void main() {
  setUpAll(() {
    final words = File('assets/bip39-en.txt')
        .readAsStringSync()
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    setWordlistForTesting(words);
  });

  group('hashes', () {
    test('sha256 known vector', () {
      expect(
        hex(sha256(utf8.encode('abc'))),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('sha256 empty', () {
      expect(
        hex(sha256(Uint8List(0))),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('ripemd160 known vector', () {
      expect(
        hex(ripemd160(utf8.encode('abc'))),
        '8eb208f7e05d987a9b044a8e98c6b087f15a0bfc',
      );
    });

    test('ripemd160 empty', () {
      expect(
        hex(ripemd160(Uint8List(0))),
        '9c1185a5c5e9fc54612808977ee8f548b2258d31',
      );
    });
  });

  group('bech32', () {
    test('round-trips with checksum', () {
      final addr = encodeBech32('arta', repeatByte(0x42, 20));
      expect(addr.startsWith('arta1'), isTrue);
      final decoded = decodeBech32(addr);
      expect(decoded.hrp, 'arta');
      expect(hex(Uint8List.fromList(decoded.bytes)), hex(repeatByte(0x42, 20)));
    });

    test('detects corrupted checksum', () {
      final addr = encodeBech32('arta', repeatByte(1, 20));
      final bad = addr.endsWith('q')
          ? '${addr.substring(0, addr.length - 1)}p'
          : '${addr.substring(0, addr.length - 1)}q';
      expect(() => decodeBech32(bad), throwsFormatException);
    });
  });

  group('secp256k1', () {
    test('generator times 1 = known G (compressed)', () {
      final one = repeatByte(0, 32);
      one[31] = 1;
      final pub = getPublicKey(one);
      expect(
        hex(pub),
        '0279be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798',
      );
    });

    test('sign/verify round-trip, deterministic', () {
      final priv = repeatByte(0x11, 32);
      final digest = sha256(utf8.encode('arta quantum'));
      final sig = signDigest(priv, digest);
      final pub = getPublicKey(priv);
      expect(verifyDigest(pub, digest, sig), isTrue);
      expect(hex(signDigest(priv, digest)), hex(sig));
    });

    test('rejects tampered digest', () {
      final priv = repeatByte(0x22, 32);
      final digest = sha256(utf8.encode('arta'));
      final sig = signDigest(priv, digest);
      expect(
          verifyDigest(getPublicKey(priv), sha256(utf8.encode('arta!')), sig),
          isFalse);
    });
  });

  group('bip39', () {
    test('zero entropy gives the canonical 24-word mnemonic', () async {
      final mnemonic = await generateMnemonic(entropy: repeatByte(0, 32));
      expect(mnemonic, '${List.filled(23, 'abandon').join(' ')} art');
    });

    test('checksum validation catches bad words', () async {
      final good = await generateMnemonic(entropy: repeatByte(0, 32));
      expect(await validateMnemonic(good), good);
      final bad = good.replaceFirst('abandon', 'zoo');
      expect(() => validateMnemonic(bad), throwsFormatException);
    });

    test('seed matches the BIP39 reference (empty passphrase)', () async {
      final mnemonic = '${List.filled(23, 'abandon').join(' ')} art';
      final seed = await mnemonicToSeed(mnemonic);
      // Reference value from node:crypto PBKDF2-HMAC-SHA512 (2048 rounds).
      expect(
        hex(seed),
        '408b285c123836004f4b8842c89324c1f01382450c0d439af345ba7fc49acf705489c6fc77dbd4e3dc1dd8cc6bc9f043db8ada1e243c4a0eafb290d399480840',
      );
    });
  });

  group('cosmos-tx encoding matches the Go reference', () {
    test(
        'SignDoc bytes reproduce the Go encoding (sender cross-checked with Go)',
        () async {
      final priv = repeatByte(0x11, 32);
      final pub = getPublicKey(priv);
      final from = encodeBech32('arta', pubkeyToAddressBytes(pub));
      expect(from, 'arta1l3e9pgs3mmwuwrh95fecme0s0qtn28806qq4rn');
      final to = encodeBech32('arta', repeatByte(0x42, 20));

      final bodyBytes = encodeTxBody(
        [
          TxMessage(
            '/cosmos.bank.v1beta1.MsgSend',
            encodeMsgSend(
              fromAddress: from,
              toAddress: to,
              denom: 'art',
              amount: '1000000',
            ),
          ),
        ],
        'arta wallet sign fixture',
      );
      final authInfoBytes = encodeAuthInfo(
        pubkeyCompressed: pub,
        sequence: BigInt.zero,
        feeDenom: 'art',
        feeAmount: '5000',
        gasLimit: BigInt.from(87548),
      );
      final signDoc = encodeSignDoc(
        bodyBytes: bodyBytes,
        authInfoBytes: authInfoBytes,
        chainId: 'arta-quantum-devnet-1',
        accountNumber: BigInt.from(7),
      );

      String b64(List<int> u8) => base64Encode(Uint8List.fromList(u8));
      expect(
        b64(bodyBytes),
        'CooBChwvY29zbW9zLmJhbmsudjFiZXRhMS5Nc2dTZW5kEmoKK2FydGExbDNlOXBnczNtbXd1d3JoOTVmZWNtZTBzMHF0bjI4ODA2cXE0cm4SK2FydGExZ2ZweXlzanpnZnB5eXNqemdmcHl5c2p6Z2ZweXlzanozbWV2d24aDgoDYXJ0EgcxMDAwMDAwEhhhcnRhIHdhbGxldCBzaWduIGZpeHR1cmU=',
      );
      expect(
        b64(authInfoBytes),
        'Ck4KRgofL2Nvc21vcy5jcnlwdG8uc2VjcDI1NmsxLlB1YktleRIjCiEDTzVb3LfMCvco7zzOuWFdkGhLtbLKX4WasPC3BAdYcaoSBAoCCAESEQoLCgNhcnQSBDUwMDAQ/KsF',
      );
      expect(
        b64(signDoc),
        'CqcBCooBChwvY29zbW9zLmJhbmsudjFiZXRhMS5Nc2dTZW5kEmoKK2FydGExbDNlOXBnczNtbXd1d3JoOTVmZWNtZTBzMHF0bjI4ODA2cXE0cm4SK2FydGExZ2ZweXlzanpnZnB5eXNqemdmcHl5c2p6Z2ZweXlzanozbWV2d24aDgoDYXJ0EgcxMDAwMDAwEhhhcnRhIHdhbGxldCBzaWduIGZpeHR1cmUSYwpOCkYKHy9jb3Ntb3MuY3J5cHRvLnNlY3AyNTZrMS5QdWJLZXkSIwohA081W9y3zAr3KO88zrlhXZBoS7Wyyl+FmrDwtwQHWHGqEgQKAggBEhEKCwoDYXJ0EgQ1MDAwEPyrBRoVYXJ0YS1xdWFudHVtLWRldm5ldC0xIAc=',
      );
    });
  });
}
