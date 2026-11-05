# FinBardo mobile (Flutter)

Android first, iOS-compatible. Talks to the NestJS backend in `../backend`.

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

Demo logins: `vp.demo@finbardo.local` / `fm.demo@finbardo.local`, password `demo-password-2026`.

Plain HTTP is allowed **only in debug builds** (`android/app/src/debug/res/xml/network_security_config.xml`);
release builds require HTTPS.

Hidden design system screen (debug builds): **More → long-press the version text**.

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
    theme/    tokens (colors, typography, spacing, radius, elevation, motion) + Material 3 themes
    router/   go_router, guards (pure redirect function), bottom-navigation shell
    widgets/  reusable components (buttons, fields, money, states, sheets, lists)
    l10n/     app_en.arb: every user-facing string
  features/<feature>/{data,domain,presentation}
```

## Rules

- Money is always `Decimal` (never `double`), sent to the API as a string with 3 decimals.
  `test/core/no_double_money_test.dart` fails if `double`/`num` appears in money, API, data or domain code.
- Widgets use theme tokens only (`context.colors`, `context.text`, `Space`, `Radii`, `Motion`…), no hard-coded values.
- All text comes from `context.l10n`.
- Tokens are stored only in `flutter_secure_storage`.
