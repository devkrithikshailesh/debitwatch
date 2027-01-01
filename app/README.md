# DebitWatch app (MVP)

A Flutter app for testing the core flows: give a name, see what goes out this month, review payments found in SMS, add payments by hand, see alerts, and follow the steps to cancel.

**Status (31 December 2026, version 1.3.0):** the code passes the analyzer and 73 unit tests, and the screens were checked as a web build in a browser in English, Hindi and Tamil. A release APK builds. An earlier build has run on a phone. The Android-only parts (reminders, backup and restore, CSV export, app lock, the home-screen widget, the check for new SMS on open) and the haptics **have not been tried on a phone yet**.

There are no accounts. The first screen asks for a name, keeps it on the phone and opens the app; every feature is free. Supabase sign-in was removed in 1.2.0.

## Languages

English, Hindi and Tamil. The person picks one on the welcome screen or in Settings.

- **Source of truth:** `tool/lang.py` holds one row per text: English, Hindi, Tamil. Run `python3 tool/lang.py .` to regenerate `lib/l10n_hi.dart`, `lib/l10n_ta.dart` and `lib/l10n_en.dart`. Do not edit those three by hand.
- **Rules followed:** respectful address (आप, நீங்கள்) and polite requests (करें, -வும்); Latin digits and the ₹ sign; product and standard names (DebitWatch, UPI AutoPay, NACH, SMS, Android) stay in Latin letters; Hindi keeps the nukta (ज़, फ़, ख़, क़) and chandrabindu throughout; no case ending is attached to a name or amount the app fills in, so sentences stay grammatical whatever the name is.
- **Terms** follow Google's own Hindi and Tamil interface wording where it could be checked (for example சந்தா, பேமெண்ட், ரத்துசெய், அமைப்புகள்; रद्द करें, फिर शुरू करें, सेटिंग) and Microsoft's Hindi and Tamil style guides for tone.
- **Counts:** a key ending in `#1` is the wording for exactly one ("1 debit", not "1 debits"), in all three languages.
- **Tests** (`test/language_test.dart`) fail if any on-screen text lacks a Hindi or Tamil entry, if a placeholder is lost, if one language's script appears in the other's table, or if a Hindi word is spelt two ways.
- **Not done:** no native speaker has reviewed the Hindi or the Tamil. Have one read `tool/lang.py` before a public release.

## Features

| Feature | Where | Notes |
| --- | --- | --- |
| Debit reminders | Settings | Local notification at 9 am, 1 to 3 days before a debit. Scheduled for the next two debits of each payment and refreshed whenever the app opens or data changes. |
| Backup, restore, CSV export | Settings, Your data | Uses Android's file picker, so no storage permission. Restore replaces the payments on the phone. |
| Free trial | Add or edit a payment | Nothing counts before the first charge date; an alert and a reminder come before it. |
| Calendar | Calendar icon on Home | Month grid with the amount on each debit day. |
| Check new SMS on open | Settings | Runs at most once an hour and only if SMS access was already granted. |
| Notes and tags | Add or edit a payment | Search and tag filter on the Payments tab. |
| Pause | Payment page | Paused payments leave totals, alerts and reminders. |
| Subscription budget | Settings | A bar on Home and an alert when subscriptions go over. |
| App lock | Settings | Android's fingerprint, face or screen-lock prompt at launch and after 30 seconds in the background. |
| Dark mode | Settings | Same as phone, light or dark. |
| Hindi and Tamil | Welcome screen, Settings | Every screen, including reasons shown on scan finds. Bank message text stays as the bank wrote it. See Languages above. |
| Home-screen widget | Android widget list | This month's total and the next debit. Updates when the app is opened or data changes, not on its own. |
| Split a cost | Add or edit a payment | Totals count your share; the NACH balance alert uses the full debit. |

## What is stored where

| Data | Where it lives |
| --- | --- |
| Your name | On the phone only. |
| Payments, settings, SMS finds, dismissed finds | On the phone only (`shared_preferences`). Never uploaded. |
| SMS messages | Read on the phone, parsed, and only the confirmed details are kept. |

Uninstalling the app or clearing its data deletes the payments. Use Settings, Back up to a file first; there is no automatic sync.

## Run it

```bash
flutter test
```

```bash
flutter run -d chrome
```

The web build is for looking at screens. SMS scanning only works in the Android app.

## Build the APK

The Android SDK is at `/opt/homebrew/share/android-commandlinetools` (installed with Homebrew; Flutter is configured to use it).

```bash
flutter build apk --release
```

The file appears at `build/app/outputs/flutter-apk/app-release.apk`. It is signed with the debug key, which is fine for installing on your own phone but not for the Play Store.

## Installing on a phone

- Allow installs from the source you use to open the APK.
- On Android 13 and later, a sideloaded app cannot be given SMS access until you open its App info page, tap the three-dot menu and choose "Allow restricted settings".
- Google Play only allows `READ_SMS` for approved uses and needs a declaration form. That matters at release, not for this test build.

## Testing without real data

Settings (gear icon on Home) has three test actions: load 11 sample payments, run a sample SMS scan of 10 made-up messages, and delete everything. On the Add tab, "Paste a message" checks a single bank SMS.

## Known limits

- SMS detection reads 13 months of messages. A payee counts as recurring if a message names a mandate, AutoPay, standing instruction, NACH debit or SIP; if it is a known subscription service; or if the same amount went to it at a steady interval (three times for weekly or monthly, twice for longer cycles). Adverts, OTPs, credits, refunds and bill reminders are dropped.
- The bank message layouts were written from memory of common formats, not checked against a real inbox. "What the scan saw" on the Add tab lists debits whose merchant could not be read, with numbers masked.
- Debits are grouped by payee and then by amount, so a store such as Google Play can yield several payments; the app asks which app each one is. Card charges in another currency are detected and the rupee amount is asked for on accept.
- "What the scan saw" also lists payees that were paid but not judged recurring, each with an Add button.
- Subscriptions whose price changes each cycle, or that have been charged only once or twice, can still be missed. Every find is confirmed by the user before it is saved.
- Reminders are scheduled only while the app gets opened now and then: each payment has its next two debits queued. Android may delay them by a few minutes.
- The split is an equal share only; there is no tracking of who has paid whom.
- No statement or screenshot import, and no sync between phones other than backup and restore.
- `flutter_local_notifications` is held at 22.x because 23.x needs Android SDK 37, which is not installed here.
- Sample amounts are illustrative, not current prices.

## Layout

| File | Purpose |
| --- | --- |
| `lib/models.dart` | Payment, SMS find, alert types, cycle date arithmetic |
| `lib/store.dart` | On-device data, totals, alerts, SMS find review |
| `lib/sms_parser.dart` | Reads one bank SMS into amount, merchant, rail and date; drops adverts |
| `lib/detector.dart` | Groups messages by payee and decides which are recurring |
| `lib/auth.dart` | The name given on the welcome screen |
| `lib/motion.dart` | Shared animation timing, reveal, count-up, press and pulse effects |
| `lib/sms_channel.dart` and `android/.../MainActivity.kt` | Reading the Android SMS inbox |
| `lib/device.dart` and `android/.../MainActivity.kt` | File save and open, the unlock prompt, widget refresh |
| `android/.../SummaryWidget.kt` | The home-screen widget |
| `lib/reminders.dart` | Plans and schedules debit reminders |
| `tool/lang.py` | Every Hindi and Tamil text, in one table |
| `lib/l10n.dart`, `lib/l10n_hi.dart`, `lib/l10n_ta.dart`, `lib/l10n_en.dart` | Translation lookup; generated Hindi, Tamil and singular-English text |
| `lib/screens/` | The tabs, detail, form, review, calendar and settings pages |
| `lib/theme.dart` | Brand colours, type and shared widgets |
