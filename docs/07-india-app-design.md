# India app design

The screen designs are on a design canvas: [Subscription manager for India: app design](https://claude.ai/artifact/NZh1D11DMQaPe4hPz2FKWo). It is private to you until you share it. This document records the design decisions behind it.

Status: first draft. The screens were checked in a local browser preview for layout and overflow, but not inside the canvas itself and not with users. All names, amounts and dates on them are sample data.

## Design decisions specific to India

| Decision | Why |
|---|---|
| Call them "recurring payments", not only "subscriptions" | SIPs, insurance premiums and loan instalments run on the same mandates as Netflix, and users think of them together |
| Group by rail: UPI AutoPay, cards, NACH | Each rail has a different place to view and cancel a mandate, so the rail decides what the user does next |
| Keep SIPs and insurance out of "savings" nudges | The app should never push someone to cancel an investment or cover; these get balance reminders instead |
| "Included in your plans" section | Many OTT subscriptions arrive bundled with mobile plans; showing them exposes duplicates |
| Two-step cancel guide: cancel with the merchant, then revoke the mandate | Revoking a mandate stops the debit but does not end the subscription |
| Show the SMS line each detection came from | Makes on-device reading visible and lets the user judge a wrong match |
| "No bank login needed" on the add screen | Trust is the main contrast with bank-linked trackers |
| Link out to NPCI UPI Help and the card mandate portals | The app cannot cancel mandates itself; official routes are the honest path |
| Rupee amounts in Indian grouping (₹1,49,999) | Local convention |
| "Keep balance ready" alerts before NACH debits | Failed mandates on low balances are common and can bring bank charges |

## Screens

| # | Screen | Purpose | Leads to |
|---|---|---|---|
| 1 | Home | Month's total, split by rail, next 7 days, prompt to review new finds | Review, All payments, Alerts |
| 2 | Review SMS finds | Confirm or dismiss each payment detected from SMS; nothing is added silently | Home |
| 3 | All payments | Every payment grouped by rail, with bundled plans listed separately | Payment detail, Alerts |
| 4 | Payment and cancel guide | Facts about one payment and the two-step cancel route | All payments |
| 5 | Alerts | Duplicates, price rises, yearly renewals, balance reminders | Payment detail |
| 6 | Add payments | SMS scan, statement upload, manual entry, links to official mandate lists | Home |

## Not designed yet

- Onboarding and the SMS permission request, including the consent wording the data-protection rules will need.
- iOS, where there is no SMS access: the add flow there starts from statement upload.
- Household sharing, the paid plan and settings (export, delete everything).
- Empty, loading and error states.
- Hindi and other language versions.

## Brand

The app has its own identity and its own design system.

**Name: Outflow.** The finance term for money leaving an account, which is what the app tracks. Chosen on 30 December 2026 over Baari (not English) and Outgo (read as an outings app). No trademark, app-store or domain check has been done yet.

| Element | Choice | Use |
|---|---|---|
| Deep green | `#0F3D2E` | The summary card on Home |
| Green | `#0E6B4E` (hover `#0A4E39`) | Primary buttons, links, active tab |
| Green tint | `#DCEFE6` | Privacy note, positive tags, icon tiles |
| Marigold | `#F5B301` | Logo dot, alert badge, chart accent. Fills only, never text |
| Marigold tint | `#FFF1C7` | Review prompt, warnings, price-rise tags |
| Red tint | `#FBE3E0` with `#8C1D18` text | "Paying twice" tag |
| Ink / body / muted | `#15211C` / `#3D4A44` / `#5E6B65` | Text |
| Ground / line | `#F3F5F1` / `#DCE2DB` | Page background, card borders |
| Headings | Space Grotesk 600 to 700 | Titles and the wordmark |
| Body and figures | Inter, tabular numbers | Everything else, including all rupee amounts |

- **Logo:** a green ring with a marigold dot at one o'clock, for a payment coming round again, next to the wordmark.
- **Shape:** 14px card corners, 10px buttons, pill tags, 1px borders and no shadows.
- **Buttons:** at least 44px tall so they are easy to tap.
- **Languages:** Space Grotesk and Inter cover Latin script only. Hindi and other Indian languages will need a companion typeface such as Noto Sans Devanagari.
