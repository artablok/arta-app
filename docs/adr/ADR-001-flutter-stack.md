# ADR-001: Flutter stack and crypto-provider abstraction

- **Status:** proposed (2026-12-24) — awaiting owner confirmation before code starts
- **Author:** Arta Blockchain LLC
- **Scope:** arta-app — Arta Quantum Wallet mobile application

## Decision

1. **Flutter** as the single mobile codebase (Dart), targeting iOS and Android.
2. **Feature-first package layout** with a `core/` layer for crypto, network, storage and i18n.
3. **`SigningProvider` interface** isolates all cryptography behind one abstraction.
4. **JSON-file i18n** with `en` fallback; AR is RTL-ready.

## Rationale

- **Flutter:** one language/toolchain for both platforms; mature ecosystem for the pieces this app needs (secure storage, biometrics, localization); compiles to native performance without a JS bridge; small-team friendly — the same team ships iOS and Android features in lockstep. Alternatives (React Native, native Kotlin/Swift ×2) mean either a JS runtime dependency or doubled maintenance; rejected for a small team.
- **Crypto-provider abstraction:** the web wallet already proved the value of swappable crypto modules (vendored secp256k1, BIP39/BIP32, protobuf encoder — all vector-tested, including byte-exact SignDoc against the Go reference). On mobile the same boundary lets us add **post-quantum signature providers and additional chains** (Tron in stage 2, EVM in stage 3) without touching wallet flows, screens or storage. New chain = new `SigningProvider` + network client + address codec.
- **Pure-Dart cryptography for stage 1:** port the vector-tested web vendor logic (SHA-256, RIPEMD-160, bech32, secp256k1 with RFC 6979, BIP39 checksum, BIP32, protobuf wire encoding) so the app has zero native crypto dependencies and the same test vectors apply 1:1. PQ candidates stay behind the interface until a dedicated ADR approves them.

## Security notes

- Key material: platform secure storage only; never leaves the device; export is explicit and warned.
- PIN gates app access; biometrics (local_auth) is a convenience unlock over the same gate.
- The "mnemonic shown once + written-down confirmation" rule from the web wallet is mandatory here too.

## Consequences

- Tests mirror `arta-wallet/test/webvendor.test.ts` vectors in Dart — cross-implementation consistency is a hard requirement.
- Chain parameters (prefix `arta1`, denom `art`, 6 decimals, chain-id `arta-quantum-1`, gas price `0.057art`, broadcast `BROADCAST_MODE_SYNC`) live in one config object per provider.
