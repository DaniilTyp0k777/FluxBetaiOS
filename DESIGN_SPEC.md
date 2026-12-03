# Flux - Design Spec (web -> iOS)

Source of truth for the SwiftUI port. Extracted from `index.html`, `auth.html`, `settings.html`, `styles.css`, `auth.css`, `app.js`, `auth.js`, `settings.js`, `ui.js`, `server.js`.
Every token below has a Swift counterpart in `Flux/Core/Design/` (`Palette`, `Tokens`, `FluxFont`).

## 1. Screens

| Web | iOS | Notes |
| --- | --- | --- |
| `auth.html#signin-form` | `AuthView` (`.signIn`) | email -> next. iOS adds a password step (web accepted any 5-digit code, which is not a real check) |
| `auth.html#signup-form` | `AuthView` (`.signUp`) | name, email, username, password (min 8) |
| `auth.html#verification-form` | `AuthView` (`.verify`) | 5 code cells, local test code shown in banner, "Resend code" |
| `index.html .sidebar` | `ChatListView` | search field, chat rows, footer "new" button (pencil) |
| `index.html .chat-area` | `ChatView` | header (back, title, subtitle, search/call/details/more), messages, input bar |
| new message menu modal | `NewChatMenu` | New contact / New group / New channel |
| new contact modal | `NewContactSheet` | find by email or @username among local accounts |
| create group / channel modals | `CreateGroupSheet` | name (+ description for channel), member picker from DM peers |
| search mode (sidebar) | `ChatListView` searchable | local chats + local registered users |
| `settings.html` menu | `SettingsView` | profile header + menu rows |
| sections `my_profile`, `edit` | `ProfileView`, `EditProfileView` | name, username, bio, avatar (PhotosPicker) |
| `appearance` | `AppearanceView` | theme (dark, midnight, slate, light), message font size, bubble radius |
| `language` | `LanguageView` | en / ru / uk |
| `notifications`, `privacy`, `power`, `storage`, `devices`, `advanced`, `folders` | `SettingsDetailViews` | toggles / pickers stored locally |
| `stars` | `StarsView` | balance, top-up packs (local, free) |
| `fluxplus` | `FluxPlusView` | tiers, local activation |
| gifts (shop, view, pin, upgrade) | `GiftShopView`, `GiftDetailView` | send gifts for stars, limited stock, pin to profile |

## 2. Components

- Chat row: avatar 50 pt circle (gradient accent -> accent2, initial 18 pt/600, white), name 16/500, preview 14/400 muted, time 12 muted, unread badge 20 pt circle accent, 11/600.
- Message bubble: padding 7/10/22 (bottom room for meta), radius 16, tail corner 4 (bottom-right sent, bottom-left received), min width 84, max width 76% (88% on phone), font size = setting (default 14), line-height 1.35.
- Message meta: absolute right 9 / bottom 5, 11 pt, time + ticks (1 tick = sent, 2 = delivered, 2 blue = read).
- Input bar: min height 56, padding 6/10, bg `#17212B`, top hairline border; icons 42 pt circles muted: attach, field (14 pt, transparent), emoji, mic <-> send (swap when text not empty).
- Chat header: min height 56, padding 8/14/8/18, surface bg, title 18/500 (16 on phone), subtitle 12 muted ("в сети" / "был(а) недавно"), actions 36 pt circles muted.
- Toast: bottom 18, padding 12/14, radius 14, bg rgba(15,23,42,.92), border rgba(148,163,184,.22), shadow 0 12 30 rgba(0,0,0,.35), 14 pt, success border green .45, error border red .5, blur 10.
- Settings row: padding 12, surface bg, 1 px border, radius 14; icon tile 34 pt radius 12 bg + border, accent icon; title 14/500, sub 12 muted; chevron #64748B.
- Settings profile: avatar 52 pt `#FACC15` with `#0B1220` initial 18/700; name 16/600; sub 13 muted.
- Auth card: white, radius 12, padding 40 (30/20 on phone), shadow 0 10 25 rgba(0,0,0,.1); page gradient 135deg `#0088CC` -> `#00BCD4`; logo gradient `#38BDF8` -> `#7C3AED` -> `#F97316`; title 24/500 `#0088CC`; h2 22 `#333`; hint 14 `#666`; label 14/500 `#555`; input padding 12/15, 1 px `#DDD`, radius 8, focus border `#0088CC` + 2 px ring rgba(0,136,204,.2); primary button padding 12, `#0088CC`, radius 8, 16/500; code cell 50x60 (40x50 phone), 2 px border, radius 8, 24 pt.

## 3. Colors

Theme variables (`--tg-*`):

| Token | dark (default) | midnight | slate | light |
| --- | --- | --- | --- | --- |
| bg | `#0F172A` | `#020617` | `#0B1220` | `#F1F5F9` |
| surface | `#1E293B` | `#0B2A4A` | `#111B2F` | `#FFFFFF` |
| surface2 | `#0B1220` | `#071A30` | `#0B1220` | `#FFFFFF` |
| border | `#334155` | `#16324F` | `#1F2A44` | `#E2E8F0` |
| text | `#FFFFFF` | `#E5E7EB` | `#FFFFFF` | `#0F172A` |
| muted | `#94A3B8` | `#93A4B8` | `#94A3B8` | `#64748B` |
| accent | `#3B82F6` | `#38BDF8` | `#22C55E` | `#2563EB` |
| accent2 | `#2563EB` | `#0284C7` | `#16A34A` | `#1D4ED8` |

Fixed chat colors (not themed in web): messages bg `#0E1621`, sent bubble `#2B5278`, received bubble `#182533`, input bar `#17212B`, sent time `#8FAAC3`, received time `#8B9AAA`, read ticks `#93C5FD`.
iOS: the light theme gets light chat colors (sent `#E1EFFE`, received `#FFFFFF`, chat bg `#E7EDF3`) so it is readable; dark themes keep the web values exactly.

## 4. Typography

Family: **Roboto** (300/400/500/700), bundled in `Flux/Resources/Fonts` and registered at launch. All sizes scale with Dynamic Type (`relativeTo:`).

| Role | Size | Weight | Line height |
| --- | --- | --- | --- |
| Auth logo title | 24 | 500 | - |
| Auth h2 | 22 | 400 (h2 default bold in web -> 700) | - |
| Chat header title | 18 (16 phone) | 500 | 1.2 |
| Chat row name | 16 | 500 | - |
| Settings profile name | 16 | 600 -> Medium/Bold | - |
| Body / preview / input | 14 | 400 | 1.35 in bubbles |
| Settings row title | 14 | 500 | - |
| Settings sub / profile sub | 12-13 | 400 | - |
| Chat time / subtitle | 12 | 400 | 1.2 |
| Message meta | 11 | 400 | 1 |
| Unread badge | 11 | 600 | - |

## 5. Spacing, radii, sizes

- Spacing scale used: 2, 4, 6, 8, 10, 12, 14, 15, 16, 18, 20.
- Radii: bubble 16 (tail 4), toast 14, settings row 14, sidebar action 14, icon tile 12, menu item 12, image 12, auth card 12, input 8, search pill 20, avatar 50%.
- Icon sizes: 22 pt glyphs in input bar and header, 12 pt ticks, 18 pt sender avatar.
- Hit targets: 42 (input), 36 (header), 44 (sidebar action). iOS raises everything below 44 to a 44 pt hit area without changing the drawn size.

## 6. Shadows

- Toast: `0 12 30 rgba(0,0,0,.35)`.
- Auth card: `0 10 25 rgba(0,0,0,.1)`.

## 7. Animations

| Web | iOS |
| --- | --- |
| View transition 120 ms ease-in-out between pages | navigation push + `.easeInOut(0.12)` cross-fade for root switch |
| Toast in: 160 ms ease-out, translateY 8 -> 0, fade | `.move(edge: .bottom).combined(with: .opacity)`, spring |
| Toast out: 180 ms, translateY 6, fade | same transition reversed |
| `tg-pinned-gift-float` (pinned gifts orbit avatar) | `PinnedGiftOrbit` repeating float |
| Input icon color/bg 150 ms | `.easeOut(0.15)` and mic <-> send scale/opacity swap |
| `prefers-reduced-motion` | `@Environment(\.accessibilityReduceMotion)` |

iOS additions: haptics (send, select, success/error), swipe-back, swipe-to-reply on bubbles, spring scroll-to-bottom, keyboard avoidance, safe areas, context menu on bubbles (reply, copy, delete).

## 8. Data (was server/localStorage, now on device)

Server endpoints replaced by local services:

| Web endpoint | iOS |
| --- | --- |
| `POST /api/auth/signup`, `signin` | `AuthService` (SwiftData `Account`, PBKDF2-SHA256 100k hash in Keychain, session id in Keychain) |
| `GET /api/me` | `SessionStore.currentAccount` |
| `GET /api/users/search`, `by-email`, `:username` | `AccountDirectory` over local accounts |
| `GET/POST /api/messages/dm/:peerId`, `threads` | `ChatService` (SwiftData `Chat`, `Message`); a DM between two local accounts is mirrored to the peer's chat, statuses go sent -> delivered -> read locally |
| `/api/gifts/*` | `GiftService` (catalog, limited stock, stars balance) |

`localStorage` keys `tg_settings`, `tg_stars`, `tg_fluxplus`, `tg_gifts`, `tg_pinned_gifts`, `tg_profile_nft`, `tg_profile_avatar` map to per-account SwiftData fields and `AppSettings`.
