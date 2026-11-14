# FinBardo mobile (Flutter)

Android first, iOS-compatible. Talks to the NestJS backend in `../backend`.

## Setup (Windows and Linux)

1. Install Flutter **3.47.9** (stable channel, the version CI uses): <https://docs.flutter.dev/get-started/install>.
   Newer releases deprecate `package:flutter/material.dart` and fail `flutter analyze`; upgrade only in a dedicated PR.
   - **Windows:** extract the SDK to e.g. `C:\src\flutter` (no spaces, not under Program Files) and
     add `C:\src\flutter\bin` to `PATH`. Install **Android Studio** (it brings the Android SDK and the
     emulator). Run Flutter from Windows itself, not from inside WSL.
   - **Linux:** install the SDK (or `snap install flutter --classic`) and Android Studio, or the
     command-line Android SDK with `platform-tools` (adb).
2. Accept the Android licences and check everything is green:
   ```bash
   flutter doctor --android-licenses
   flutter doctor
   ```
3. `cd mobile && flutter pub get`

## Point the app at the dev backend

Start the backend first (Docker `dev` profile or `npm run start:dev`, see `../CONTRIBUTING.md`).
The API listens on port 3000; receipts are served by the storage on port 9000.

| Device | Command |
|---|---|
| Android **emulator** | `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000` (`10.0.2.2` is the host computer) |
| **Phone over USB** | `adb reverse tcp:3000 tcp:3000` and `adb reverse tcp:9000 tcp:9000`, then `flutter run --dart-define=API_BASE_URL=http://localhost:3000` |
| **Phone over Wi-Fi** | `flutter run --dart-define=API_BASE_URL=http://<computer-LAN-IP>:3000` (firewall must allow TCP 3000) |
| Any debug build | run without `--dart-define` and set the address on the login screen (**Server: … · Change**) |

Details for each option follow below.

## Run on an Android phone (USB)

1. Start the backend (database up, demo data seeded):
   ```bash
   cd backend && npm run start:dev
   ```
2. Plug in the phone (USB debugging on) and check it is listed: `flutter devices`.
3. **Easiest: USB port forwarding** (no Wi-Fi or firewall setup needed):
   ```bash
   adb reverse tcp:3000 tcp:3000
   cd mobile && flutter run --dart-define=API_BASE_URL=http://localhost:3000
   ```
   Run `adb reverse` again after reconnecting the phone.
4. **Or over Wi-Fi** (phone and computer on the same network):
   ```bash
   ip -4 addr show | grep inet          # find your LAN IP, e.g. 192.168.1.20
   cd mobile && flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000
   ```
   Your firewall must allow inbound TCP 3000.

5. **No `--dart-define` (debug builds only):** the login screen shows **Server: … · Change**, where the
   address can be typed, tested (`GET /health`) and saved on the phone. One debug APK
   (`scripts/build-test-apk.sh`) then works against any computer on the same Wi-Fi. Release builds
   hide this, ignore any saved address and still require `API_BASE_URL`.

Demo logins: `vp.demo@finbardo.local` / `fm.demo@finbardo.local`, password `demo-password-2026`.

Plain HTTP is allowed **only in debug builds** (`android/app/src/debug/res/xml/network_security_config.xml`);
release builds require HTTPS.

## Commands

```bash
flutter analyze        # must report zero issues
flutter test           # unit + widget tests
flutter gen-l10n       # regenerate strings after editing lib/core/l10n/app_en.arb
```

## Structure

```
lib/
  core/
    config/   API_BASE_URL (--dart-define)
    api/      dio client, auth/refresh interceptor, error mapping, pagination
    money/    Decimal parsing/formatting (TND, 3 decimals), input formatter
    theme/    Lucky7 tokens (colors, typography, spacing, radius, elevation, motion) + Material 3 themes
    router/   go_router, guards (pure redirect function), bottom-navigation shell
    widgets/  reusable components (buttons, fields, money, states, sheets, lists) and the
              Lucky7 board kit (board.dart: tiles, dice loader, coin burst, no-stretch scrolling)
    push/     phone notifications (local, plus the ~15-minute WorkManager background check)
    refresh/  refreshAll(): reloads every provider after an action or on resume
    l10n/     app_en.arb: every user-facing string
  features/<feature>/{data,domain,presentation}
assets/brand/ the Lucky7 badge (also the Android launcher and splash icon)
```

## Rules

- Money is always `Decimal` (never `double`), sent to the API as a string with 3 decimals.
  `test/core/no_double_money_test.dart` fails if `double`/`num` appears in money, API, data or domain code.
- Widgets use theme tokens only (`context.colors`, `context.text`, `Space`, `Radii`, `Motion`…), no hard-coded values.
- All text comes from `context.l10n`.
- Tokens are stored only in `flutter_secure_storage`.

## Responsive rules

Phones differ a lot: a Samsung at 360 dp with a large system font has much less room than an
emulator. Every screen must work at **320–600+ dp wide, text size 1.0–2.0, light and dark,
portrait and landscape**.

- **Breakpoints** (`lib/core/layout/breakpoints.dart`): `compact` < 360 dp, `standard` 360–599,
  `medium` ≥ 600. Read them with `context.windowClass` / `isCompact` / `isMedium`; use
  `context.gutter` for side padding and `context.largeText` (text ≥ 1.3×) to drop decorative icons.
- **Width**: pages are capped at 600 dp and centered (`ContentWidth`, applied by the router).
  On `medium` the shell shows a `NavigationRail` instead of the bottom bar.
- **Labels never wrap mid-word.** Short labels (buttons, chips, segments, nav items, titles) use
  `OneLineLabel`: one line, shrink a little, then "…". `AppButton`, `StatusChip`, `AppSegmented`,
  `AppNavigationBar` and `AppBarTitle` already do this; use them instead of raw Material widgets.
- **Side by side or stacked**: label/value rows, from → to and list rows switch to a stacked
  layout with `shouldStack(context, width)` when the width per text size is too small.
- **No fixed heights around text.** Use min sizes (48 dp touch targets) and let things grow.
  Amounts never wrap and are never cut with "…": `MoneyText` stays on one line and `TxAmount`
  shrinks it with `ShrinkToFit` when the slot is narrow.
- **Scrollable bodies**: every screen body scrolls, so landscape and 2.0× text stay usable.
- **Safe areas**: bottom bars use `SafeArea(top: false)` (gesture and 3-button bars); lists leave
  room for the FAB plus the bottom inset.
- **Tests**: add every new screen **and bottom sheet** to `test/responsive/responsive_matrix_test.dart`
  in the same task. It renders each one at every width × text size × theme (plus landscape) with the
  real Lato font, at the top and scrolled to the bottom, and fails on overflow (naming the widget),
  on a word broken across lines, and on misaligned nav icons. One line per screen:
  ```dart
  testWidgets('Treasury', (t) => checkAllVariants(t, 'Treasury', const TreasuryScreen()));
  // A sheet: open it first.
  testWidgets('filters sheet', (t) => checkAllVariants(t, 'filters sheet',
      const TransactionsScreen(), open: (t) => tapVisible(t, find.byKey(const Key('open-filters')))));
  ```
  Covered today: bottom bar, Login (+ expired banner, server address not set), server-address sheet (default, custom saved), Splash, Home, Transactions list, transaction
  detail (Draft, Done, Reversed), transaction form, Treasury (data, empty), location detail (VP, FM),
  every operation form, reimbursement form, movement detail (normal, reversed), reconciliation list /
  form / detail (open, confirmed, FM), People, person profile (open balances, all settled), Dashboard (data, all clear), P&L report
  (surplus, deficit, empty, groups opened), P&L account drill-down (total passed, total loaded), Profile, Users (list, add/edit sheet), Approvals (VP, Finance Manager), Home with approvals waiting, Operations list (VP, FM, sync off, empty), Operations GT tab with separators, participant (ICX unpaid; OGX slot dates; contract holder and payment description; to be set + review, FM; partial with cash and reversed payments; OGX re-approved not reported; OGX unpaid with the re-approve button), Export data, P&L section drill-down, P&L with the bank and cash card, Budget (data, none yet), Budget account sheet, Budget import (before a file, preview), Home with the budget, contract-holder picker, and the P&L period (month, semester, custom), filters, sort,
  reverse, Mark-as-Done, account-picker, person-picker, member-positions, location-picker,
  member-picker, operation-confirm, movement-reverse, confirm-shortage, add-person, edit-person, operations-filters,
  record-payment (cash), payment-confirm, amount-due and reverse-payment sheets; receipts (R3):
  image viewer, receipt-picker, remove-receipt, payment-proof sheets, transaction form with a queued
  receipt, and the upload in-progress / failed states; National Committee year table, month (VP, FM waiting,
  viewer) and payment sheet; To-Do list (data, empty) and To-Do sheet; Notifications (data, empty); Statistics;
  Home with the National Committee and To-Do card.
