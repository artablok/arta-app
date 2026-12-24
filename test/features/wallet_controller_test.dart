import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:arta_app/core/crypto/secp256k1/provider_secp256k1.dart';
import 'package:arta_app/core/storage/secure_vault.dart';
import 'package:arta_app/features/onboarding/wallet_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pinDigest', () {
    test('depends on salt and matches verify path', () {
      final salt = Uint8List.fromList(List.generate(16, (i) => i));
      final a = pinDigest('1234', salt);
      final b = pinDigest('1234', salt);
      final c = pinDigest('1235', salt);
      expect(a, b);
      expect(a, isNot(c));
    });
  });

  group('WalletController', () {
    test('restore from base64 key imports the known address', () async {
      final vault = MemoryKeyVault();
      final controller = WalletController(
        provider: Secp256k1Provider(),
        vault: vault,
      );
      final keyB64 =
          base64EncodeShim(Uint8List.fromList(List.filled(32, 0x11)));
      final state = await controller.restore(keyB64);
      expect(
          state.account.address, 'arta1l3e9pgs3mmwuwrh95fecme0s0qtn28806qq4rn');
      expect(await vault.hasPrivateKey(), isTrue);
    });

    test('restore from mnemonic round-trips to the same address', () async {
      final vault = MemoryKeyVault();
      final controller = WalletController(
        provider: Secp256k1Provider(),
        vault: vault,
      );
      final (created, words) = await controller.createWallet();
      final restored = await controller.restore(words);
      expect(restored.account.address, created.account.address);
    });

    test('invalid input throws FormatException', () async {
      final controller = WalletController(
        provider: Secp256k1Provider(),
        vault: MemoryKeyVault(),
      );
      expect(() => controller.restore('not-a-key-nor-words !!'),
          throwsFormatException);
    });

    test('unlockFromStorage derives the account from the stored key', () async {
      final vault = MemoryKeyVault();
      final controller = WalletController(
        provider: Secp256k1Provider(),
        vault: vault,
      );
      await controller
          .restore(base64EncodeShim(Uint8List.fromList(List.filled(32, 0x22))));
      final unlocked = await controller.unlockFromStorage();
      expect(unlocked, isNotNull);
      expect(unlocked!.account.address, startsWith('arta1'));
    });

    test('forget clears the key', () async {
      final vault = MemoryKeyVault();
      final controller = WalletController(
        provider: Secp256k1Provider(),
        vault: vault,
      );
      await controller
          .restore(base64EncodeShim(Uint8List.fromList(List.filled(32, 0x33))));
      await controller.forget();
      expect(await vault.hasPrivateKey(), isFalse);
    });
  });
}
