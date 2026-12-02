# Changelog

## [1.0.2] - 2026-12-02

### Added

- Article Zap Goals (NIP-75): create, replace, or remove funding goals when publishing articles, with live verified progress and supporters in the article reader.

### Fixed

- Startup crashes when the remote cache is slow or offline.
- Failed offline retries being dropped from the unsent queue.
- Google and Bunker accounts switching to Amber on Android restart.
- HTTP client initialization races, cookie conflicts, and header leaks.
- Publishing stalling on unreachable relays or skipping retry on timeout.
- Crashes from malformed Nostr event tags and lost article zap splits.
- AI tools: Second Reader now shows errors and quota limits, and its cache no longer leaks between accounts or content; Energy Mapper shows errors and ignores double taps.
- Lightning checkout: requests time out, stuck payments are guarded, and the live payment stream recovers reliably.
- Switching accounts or resetting no longer shows stale Subscription, Content, Analytics, or Media Servers data.
- Logging out now clears remote signer credentials, survives corrupt saved entries on startup, and always dismisses the loading overlay.
- Video controller leaks and stuck spinners in shared and fallback players.
- Blossom requests time out, and deleting the active media server cleans up correctly.
- Profile settings accept `lud06` Lightning URLs and report signing failures.
- Creator Plans save and delete errors are now shown.
- Login, Amber, and Nostr Connect failures now give clear feedback.
- Spinner contrast in light mode and dialog controller disposal.
- Android no longer requests broad photo and video library access (build 16).

## [1.0.1] - 2026-08-31

### Added

- Blossom media server management from settings.
- Premium badge on notes and articles in the content library, and inside the article view.
- New Yakihonne article reader view.
- Edit article from the pull-down menu.
- Posting time shown in the analytics top-content table.
- What's new screen in settings.
- Italian, Portuguese and Thai translations.

### Changed

- New country picker when enabling Stripe payouts.
- Redesigned the publish article sheet: container-style cover upload, "Update" label once a cover is picked, bordered sheet, and fixed side-by-side Publish and Save draft buttons.
- Second Reader AI actions now match each paragraph's feedback, and the AI assistant stays open after processing.
- Warn before discarding an article's AI discussion and Second Reader data.
- Analytics drill-down clears the previous data when a new bar is selected.
- Lazy tab loading for faster navigation.

### Fixed

- Removing a tag in the publish article sheet no longer takes multiple taps.
- Enabling premium on content now animates immediately and reverts if the requirements aren't met.
- General bug fixes and performance enhancements.

## [1.0.0] - 2026-08-20

### Added

- **Nostr-native sign in** — private key (nsec/npub/hex), Amber external signer,
  remote signer (`bunker://`), and Google sign in through the Pomegranate
  protocol. Keys are stored on device and never leave it.
- **Identity onboarding** — claim a username, get a NIP-05 address and an
  optional Lightning address wired into your Nostr profile.
- **Article editor** — rich markdown authoring with drafts, scheduling, and a
  publish sheet for tags, summary and cover image.
- **Note composer** — mentions, media attachments and scheduled notes.
- **Content manager** — one place for published articles, notes, drafts and
  scheduled posts, with filtering.
- **Creator analytics** — followers, publishing frequency, engagement and sats
  earned over time, plus a top-content table and a followers list. History up to
  3 months on Creator, 3 years with per-day drill-down on Premium.
- **Subscription plans** — build your own pricing tiers, take payment in fiat via
  Stripe Connect or in sats over Lightning, with no commission on earnings.
- **Subscriber management** — see and manage who is subscribed to you.
- **Premium content gating (NIP-63)** — publish paywalled articles to your
  subscribers.
- **Media library** — Blossom server management, upload, mirror, delete,
  download, and storage usage across servers. 50 GB on Creator, 100 GB on
  Premium.
- **Ask YakiAI** — AI writing assistant with an inline diff viewer to accept or
  reject suggested changes.
- **Second Reader** — five AI reader personas that comment on your article
  paragraph by paragraph, with one-tap "fix with AI".
- **Energy Mapper** — per-sentence emotion and energy graph for notes and
  articles.
- **Yaki Points** — XP, levels, tiers and one-time or recurring rewards, with
  redeem codes.
- **Checkout** — subscribe with Lightning, card, points, or native in-app
  purchase on iOS, including purchase restore.
- **Settings** — four themes (Graphite, Noir, Neige, Ivory), text size, gossip
  protocol, link/image/video preview toggles, key management and account
  deletion.
- **Localization** — English, French, Spanish, Japanese and Chinese.
