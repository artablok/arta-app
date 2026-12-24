# Project status

**Owner:** Arta Blockchain LLC
**Last updated:** 2026-12-24 — Stage 1 (MVP) code complete

## Stage 1 — Arta Quantum wallet (Flutter)

| Piece | State |
|-------|-------|
| Crypto core | done — pure-Dart BIP39 (24 words), BIP32 (m/44'/118'/0'/0/0), secp256k1 (RFC 6979), bech32, protobuf tx encoder; 13 vector tests incl. byte-exact SignDoc vs the Go reference |
| SigningProvider abstraction | done (ADR-001) — PQ/new chains plug in behind the interface |
| Network | done — LCD client (balances/account/validators/delegations/rewards/blocks/txs), broadcast `BROADCAST_MODE_SYNC`, faucet + referral counter |
| Tx signing | done — FeePolicy 0.057 art/gas, send/delegate/withdraw gas limits |
| Storage | done — secure storage (Keychain/Keystore), salted PIN digest (constant-time), biometrics abstraction |
| Wallet lifecycle | done — create (words once + mandatory written-down checkbox), restore (24 words or base64 key), unlock, forget |
| Main screens | done — big Your ART, Available/Earning/Earned, faucet / stake (Max = balance − 0.05 ART) / collect / send, referral block |
| i18n | done — JSON files, EN default + RU/HY/AR/ES/FR/PT/ZH/HI (AR RTL-marked) |
| CI | done — one Linux lane (format/analyze/test), SHA-pinned actions |

**Verified:** `flutter analyze` clean, `flutter test` **36/36** (WSL2, Flutter 3.50.4 / Dart 3.14.4), CI green on every PR (#1–#5).

## Next (owner-gated per roadmap)

- Stage 2: Tron (TRC20). Stage 3: EVM (ETH + BNB). Stage 4: watch-only, Ledger, multisig.
- Mobile release plumbing (icons, signing, stores) when asked.
