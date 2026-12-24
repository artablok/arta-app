library;

import '../../core/crypto/provider.dart';
import '../../core/crypto/secp256k1/bip39.dart'
    show generateMnemonic, validateMnemonic;
import '../../core/storage/secure_vault.dart';

class WalletState {
  final Account account;
  const WalletState(this.account);
}

/// Wallet lifecycle: create / restore / import / unlock / forget.
/// UI-agnostic; screens call these methods and react to results.
class WalletController {
  final SigningProvider provider;
  final KeyVault vault;

  WalletController({required this.provider, required this.vault});

  /// Create a fresh wallet: returns the 24 words (shown ONCE to the user).
  /// The account is unlocked in memory and the key is persisted.
  Future<(WalletState, String)> createWallet() async {
    final mnemonic = await generateMnemonic();
    final account = await provider.deriveAccount(mnemonic);
    await vault.savePrivateKey(account.privateKey);
    return (WalletState(account), mnemonic);
  }

  /// Restore from 24 words OR a base64 private key.
  Future<WalletState> restore(String input) async {
    final trimmed = input.trim();
    try {
      if (trimmed.contains(' ')) {
        final normalized = await validateMnemonic(trimmed);
        final account = await provider.deriveAccount(normalized);
        await vault.savePrivateKey(account.privateKey);
        return WalletState(account);
      }
      final key = base64DecodeShim(trimmed);
      final account = provider.importPrivateKey(key);
      await vault.savePrivateKey(account.privateKey);
      return WalletState(account);
    } on FormatException {
      throw const FormatException('invalid words or key');
    }
  }

  Future<bool> hasKey() => vault.hasPrivateKey();

  Future<WalletState?> unlockFromStorage() async {
    final key = await vault.loadPrivateKey();
    if (key == null) return null;
    return WalletState(provider.importPrivateKey(key));
  }

  Future<void> forget() => vault.forget();
}
