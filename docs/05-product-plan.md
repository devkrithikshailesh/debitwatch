# Product plan

This plan is a recommendation built on the research in documents 01 to 04. The choices marked **Decision** are yours to confirm or change.

## Positioning

**One honest place to see and control every recurring payment, without handing over your bank login.**

- **Decision: launch market.** India first. The rails are fragmented, regulation creates usable signals, and no incumbent unifies them. The UK is the best second market.
- **Decision: platform.** Mobile first, Android before iOS. The strongest India signal (SMS) exists only on Android, and reminders need push notifications. A web app follows for statement upload and the household view.
- **Decision: first segment.** Salaried urban users aged 22 to 40 with payments spread across UPI AutoPay, cards and NACH. Households are the first expansion.

## What it must do better than free tools

Free tools already list UPI mandates. The product earns its place with four things they lack:

1. **Cross-rail view.** UPI mandates, card standing instructions, NACH debits and manually added items in one list.
2. **Alerts that arrive in time.** Renewal, free-trial end, annual renewal and price-rise alerts.
3. **Duplicate and bundle detection.** "Your mobile plan already includes this."
4. **Guided cancellation.** The exact official route for each service and each mandate, with a note that revoking a mandate does not cancel the subscription.

## Roadmap

### Phase 0: validate before building (2 to 3 weeks)

- Landing page with a waitlist and a short survey on number of subscriptions and what was last cancelled.
- Ten to fifteen user interviews.
- A concierge test: users send a statement, you return their subscription list by hand.
- **Go ahead if:** 300 or more sign-ups from under ₹15,000 of spend or from organic posts, and at least half of concierge users find something they did not know about. These thresholds are starting suggestions, not researched benchmarks.

### Phase 1: MVP (8 to 10 weeks)

| Feature | Notes |
|---|---|
| Manual entry with a catalogue | About 200 popular services with plans, prices and logos |
| On-device SMS detection (Android) | Reads pre-debit and mandate messages; nothing raw leaves the phone |
| Statement and screenshot import | PDF or image read by an LLM, with clear consent |
| Dashboard | Monthly and yearly totals, upcoming debits, category split |
| Alerts | Renewal, trial end, annual renewal |
| Cancellation guides | Deep links to each service, UPI app, NPCI UPI Help, SiHub and MandateHQ |
| Account | Sign-in, export, delete everything |

Left out on purpose: bank linking, email scanning, automated cancellation, payments.

### Phase 2: retention and revenue (months 4 to 8)

- Household sharing and cost splitting.
- Price-rise alerts driven by the catalogue.
- Bundle and duplicate detection for telecom plans.
- iOS app and web app.
- Paid tier.
- Account Aggregator through a regulated partner, for paying users only.

### Phase 3: depth (months 9 and after)

- Assisted cancellation with a human in the loop and explicit approval for each action.
- Freelancer and small-team workspace for SaaS spend.
- White-label offering for banks and fintechs.
- UK launch using open banking.

## Business model

| Tier | Price (to test) | Includes |
|---|---|---|
| Free | ₹0 | Unlimited manual entries, SMS detection, basic alerts, cancellation guides |
| Plus | About ₹99 a month or ₹799 a year | Statement import beyond a free allowance, household sharing, price-rise and bundle alerts, bank data through Account Aggregator |

Rules that protect the trust position:

- No percentage-of-savings fees.
- No sale of user data.
- Cancel the paid plan in one tap, with a reminder before every renewal.

Prices are placeholders anchored on Fold's ₹999 a year; no willingness-to-pay data for India was found.

## Measures of success

| Stage | Measure | Target to test |
|---|---|---|
| Activation | Users with five or more subscriptions tracked in the first session | 50% |
| Value | Users who find at least one unknown or unwanted charge | 40% |
| Retention | Still active at day 30 | 15%, against a 3% to 7% category norm |
| Revenue | Free to paid | 2% to 3% |
| Cost | Acquisition cost per install | Under ₹50, mostly organic |

These targets are suggestions for a first experiment. Only the category retention figure comes from research.

## Main risks and how the plan handles them

| Risk | Response |
|---|---|
| Users leave after a one-off clean-up | Event-driven alerts, price tracking and household features give a reason to return |
| Google Play refuses SMS permission | Statement import and manual entry work without it; apply early with the money-management declaration |
| NPCI or a large app covers the core | Compete on cross-rail coverage, bundles and households, not on the UPI list |
| Low willingness to pay | Keep cost per user near zero; pursue partnerships early |
| Data-protection obligations from May 2027 | On-device processing, itemised consent, deletion and export from day one |
| Catalogue goes stale | Start with 200 services; let users flag wrong prices |

## Open questions for you

1. India first, or a different market?
2. Side project or a venture you want to fund? This changes how much validation is worth doing.
3. Is there a regulated partner available for Account Aggregator access later?
4. Consumer households or freelancers and small teams as the second segment?
