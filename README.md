# YakiPro

The creator studio for [YakiHonne](https://yakihonne.com) — write, publish,
monetize and measure your work on the Nostr protocol, from your phone.

Where the YakiHonne mobile app is the reader's side of the network, YakiPro is
the writer's side: a long-form editor, a paid-subscription business, and the
analytics to run it — all keyed to a Nostr identity you own outright.

**Current version:** 1.0.2+15 · Android and iOS

## Why it exists

Publishing platforms rent you an audience. Nostr doesn't. Your identity is a
keypair, your subscribers are yours, your posts live on relays you choose, and
payments settle over Lightning with no commission taken in between. YakiPro is
the tooling that makes running that as an actual business practical.

## Features

**Writing**

- Long-form markdown article editor with drafts, scheduling, cover images and
  tags
- Note composer with mentions, media attachments and scheduled publishing
- A content manager for everything published, drafted or queued

**AI assistance**

- **Ask YakiAI** — a writing assistant with an inline diff viewer, so you accept
  or reject every suggested edit rather than letting it rewrite you
- **Second Reader** — five reader personas that respond to your draft paragraph
  by paragraph, with one-tap "fix with AI"
- **Energy Mapper** — a per-sentence emotion and energy graph for a note or
  article

**Monetization**

- Your own subscription tiers, priced in fiat or sats
- Fiat payouts via Stripe Connect; sats over Lightning, no commission
- Premium content gating (NIP-63) for subscriber-only articles
- Subscriber management

**Analytics**

- Followers, publishing frequency, engagement and sats earned over time
- Top-content table and follower list
- Up to 3 months of history on Creator, 3 years with per-day drill-down on
  Premium

**Identity and media**

- Sign in with a private key, Amber, a remote signer (`bunker://`), or Google
  via the Pomegranate protocol — keys never leave the device
- Onboarding that claims your username, NIP-05 address and Lightning address
- Blossom media library: upload, mirror, delete and track storage across servers
- Yaki Points — XP, levels, tiers and rewards
- Five languages, four themes

## Getting started

### Prerequisites

- Flutter SDK with Dart `^3.11.5`
- Xcode (iOS) / Android Studio with the Android SDK

### Setup

```bash
flutter pub get
dart run slang            # regenerate translations after editing lib/i18n/*.json
flutter run
```

### Release builds

Android release signing reads `android/key.properties`, which is gitignored and
points at a keystore stored outside the repository. Both must be present before
`flutter build appbundle --release` will produce a signed artifact.

## Project layout

```
lib/
  logic/         cubits — one folder per feature
  views/         screens and their widgets
  repositories/  network and relay access
  models/        data models
  common/        shared widgets, helpers, markdown, Pomegranate
  i18n/          slang translation sources (en, fr, es, ja, zh)
  utils/         constants, enums, theming
```

## Related

- [YakiHonne mobile app](https://github.com/YakiHonne/mobile-app) — the reader
  client
- [CHANGELOG.md](CHANGELOG.md)
