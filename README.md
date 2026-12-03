# Flux for iOS

Native SwiftUI rewrite of the Flux web messenger. Everything runs on the phone: accounts, chats, messages, gifts and settings live in a local SwiftData store, passwords are hashed (PBKDF2-SHA256, 100k rounds) and kept in the Keychain. No servers, no API, works fully offline.

The original web version (`index.html`, `app.js`, `settings.*`, `auth.*`, `server.js`) stays in the repo root as the reference. Design tokens taken from it are in [DESIGN_SPEC.md](DESIGN_SPEC.md).

## Download the .ipa

1. Open the **Actions** tab -> **Build unsigned IPA**.
2. Open the latest green run.
3. In **Artifacts**, download `Flux-unsigned-ipa` (a zip with `Flux-unsigned.ipa` inside).

To build a fresh one, push to `main` or press **Run workflow** on that page.

## Install on iPhone

The .ipa is unsigned (no Apple Developer account), so it has to be signed on install by one of these:

- **Sideloadly** (Windows/macOS): connect the iPhone, drag in `Flux-unsigned.ipa`, sign in with any Apple ID, press Start. Then on the phone: Settings -> General -> VPN & Device Management -> trust your Apple ID.
- **AltStore / SideStore**: My Apps -> `+` -> pick the .ipa.
- **TrollStore** (supported iOS versions only): open the .ipa with TrollStore.

With a free Apple ID the app has to be re-signed every 7 days.

Requires iOS 17 or newer.

## Build locally

```bash
brew install xcodegen
xcodegen generate
open Flux.xcodeproj
```

## Structure (MVVM)

```
Flux/
  App/            entry point, root switch (auth / main), navigation router
  Core/
    Design/       Palette (4 themes), Tokens (radii, sizes, gradients), Roboto
    Security/     Keychain, PBKDF2 password hasher
    Localization/ en / ru / uk strings (from ui.js)
    Settings/     AppSettings (replaces tg_settings)
  Models/         SwiftData: Account, Chat, Message, OwnedGift + gift catalog
  Services/       SessionStore (auth), ChatService (local delivery), GiftService, audio
  Features/
    Auth/         sign in, sign up, 5-digit verification
    ChatList/     chat list, search, folders, new contact / group / channel
    Chat/         chat screen, bubbles, input bar, emoji panel, chat info
    Settings/     all sections from settings.html, Stars, Flux+
    Gifts/        gift shop, my gifts, pin / upgrade / convert
  Shared/         avatar, header, rows, toasts
  Resources/      Roboto, gift images, app icon
```

## How "offline" replaces the server

- Sign up / sign in: accounts in SwiftData, password hash in Keychain, current session id in Keychain (survives restarts).
- Several accounts can live on one phone. A DM between two of them is delivered into the other account's chat; ticks go sent -> delivered -> read (blue) when the other account opens the chat.
- Stars and Flux+ have no payments: stars are credited locally.
