# Arta Quantum Wallet — mobile app

**Native, non-custodial wallet for the Arta Quantum network. By Arta Blockchain LLC.**
Stack: **Flutter** (single codebase, iOS + Android). Status: **architecture plan — code starts after owner approval of this document.**

- Keys are created and stored **on the device only** (secure storage + PIN/biometrics). The mnemonic is shown once and requires an explicit "I wrote them down" confirmation.
- Network: live mainnet `arta-quantum-1` — bech32 prefix `arta1…`, denom `art` (6 decimals, ART), LCD `https://api.artaquantum.com`, broadcast mode `BROADCAST_MODE_SYNC`.
- Design language matches artaquantum.com: warm light theme (`#FAF7F1`), graphite text, a single orange accent, no purple/AI gradients.

## Repository layout (planned)

```
lib/
  main.dart
  core/
    crypto/            # crypto-provider abstraction (see ADR-001)
      provider.dart    #   SigningProvider interface
      secp256k1/       #   BIP39 + BIP32 + secp256k1 + bech32 (pure Dart)
      models.dart      #   Account, TxRequest, SignedTx
    network/
      lcd_client.dart  # LCD REST: balances, account, validators, txs
      tx_encoder.dart  # protobuf wire encoding (SignDoc/TxRaw), port of web vendor logic
    storage/
      secure_vault.dart# flutter_secure_storage wrapper (keys, PIN verifier)
    i18n/              # JSON-file localization (see below)
  features/
    onboarding/        # create / restore (24 words OR base64 key), backup confirmation
    unlock/            # PIN + biometrics gate
    home/              # big balance, Available / Earning / Earned cards
    send/              # transfer ART (fee buffer: max = balance − 0.05 ART)
    staking/           # validators list, delegate, collect rewards
    faucet/            # Get 10 ART + referral (share link ?ref=, /faucet/refs counter)
    history/           # transactions (transfer.sender lookup)
    settings/          # export (words/key), language, forget key
assets/
  i18n/                # en.json (default), ru.json, hy.json, ar.json, es.json,
                       # fr.json, pt.json, zh.json, hi.json
test/                  # unit tests mirroring web/vendor vectors (hashes, bech32,
                       # secp256k1, bip39 checksum, byte-exact SignDoc)
docs/
  adr/ADR-001-flutter-stack.md
```

## Crypto-provider abstraction

`SigningProvider` (interface in `core/crypto/provider.dart`):

```dart
abstract class SigningProvider {
  Account deriveAccount(String mnemonic, {int account = 0});
  Uint8List signDirect(Uint8List signDocBytes, Account account); // SIGN_MODE_DIRECT
  String get addressPrefix;      // "arta"
  String get chainId;            // "arta-quantum-1"
}
```

- `Secp256k1Provider` implements it today (BIP39-24 + BIP32 m/44'/118'/0'/0/0 + secp256k1 ECDSA deterministic RFC 6979 + bech32).
- Future providers (post-quantum signatures, other chains) plug in **without touching wallet/business logic** — stage-gated by ADR.

## i18n scheme

- Flat JSON key-value files, one per language, `en` is the fallback.
- Start set: **EN (default), RU, HY + AR, ES, FR, PT, ZH, HI** — new languages = one JSON file + one line in the registry.
- AR marked RTL-ready (layout direction switch).
- Same key set as the web wallet where screens match.

## Security model

- Mnemonic displayed exactly once at creation; "I wrote them down" checkbox gates continue (same rule as the web wallet).
- Private key material lives in platform secure storage (Keychain / Keystore) via `flutter_secure_storage`; app-level PIN + biometrics (`local_auth`) gate access.
- Export: 24 words or base64 private key, explicit warning before reveal. "Forget key" wipes storage.
- Failed transactions burn ~0.0114 ART fee — the send/stake forms keep the 0.05 ART buffer.

## Screens (stage 1)

Onboarding (create/restore) → Unlock (PIN/biometrics) → Home (balance + 4 actions) → Send / Staking / Faucet / History / Settings.

## CI (added with the first code PR)

One Linux lane: format → `flutter analyze` → `flutter test`; PR + main only, cancel-in-progress, 15-min timeout, `contents: read`. No golden/screenshot jobs in the fast lane.

## Roadmap (owner-gated)

1. **Stage 1 (this plan):** Arta Quantum wallet — after owner OK of this document.
2. Stage 2: Tron (TRC20) — after owner OK.
3. Stage 3: EVM — Ethereum + BNB Chain — after owner OK.
4. Stage 4 (large holders): watch-only addresses, Ledger hardware, multisig — after owner OK.

## License

Apache-2.0, see [LICENSE](LICENSE). Copyright 2026 Arta Blockchain LLC.
