# Architecture outline

A proposed design for the MVP in document 05. Nothing here is built yet. The stack choices are recommendations and can change.

## Principles

1. **Local first.** The subscription list lives on the device and works offline. The server holds only what sync and sharing need.
2. **Raw data stays on the device.** SMS text never leaves the phone. Only the extracted subscription record (merchant, amount, cycle, next date) syncs.
3. **No credentials.** The app never asks for bank, UPI or merchant passwords.
4. **Everything deletable.** One action removes the account and all server data.

## Components

```mermaid
flowchart LR
  subgraph Device
    UI[App UI]
    DB[(Local database)]
    SMS[SMS parser<br/>Android only]
    N[Local notifications]
  end
  subgraph Server
    API[API]
    PG[(Postgres)]
    CAT[Service catalogue]
    IMP[Statement import worker]
  end
  LLM[LLM API]
  SMS --> DB
  UI <--> DB
  DB --> N
  DB <-->|sync extracted records| API
  API <--> PG
  API --> CAT
  UI -->|statement or screenshot, with consent| IMP
  IMP --> LLM
  IMP -->|parsed subscriptions| API
```

| Component | Job | Suggested choice |
|---|---|---|
| Mobile app | UI, local storage, reminders | Flutter (one codebase for Android and iOS) |
| Local database | Subscriptions, detected events, settings | SQLite through Drift |
| SMS parser | Match pre-debit and mandate messages, extract merchant, amount and date | On-device rules per sender, versioned and updatable from the server |
| API | Auth, sync, catalogue, household sharing | TypeScript with NestJS, or Python with FastAPI |
| Server database | Accounts, synced subscription records, catalogue | Postgres |
| Statement import worker | Turn a PDF or screenshot into subscription candidates | Queue worker calling an LLM; file deleted after parsing |
| Catalogue | Services, plans, prices, cancel links, mandate portals | Table in Postgres with an admin screen |
| Web app (phase 2) | Statement upload, household view | Next.js |

## Core data model

| Entity | Key fields |
|---|---|
| `Subscription` | name, catalogue service, amount, currency, billing cycle, next charge date, payment rail (UPI, card, NACH, app store, other), status, source (manual, SMS, import), trial end date |
| `ChargeEvent` | subscription, date, amount, source; used to detect price changes |
| `Service` (catalogue) | name, category, plans and prices, cancel link, cancellation steps, bundles that include it |
| `Household` | members, shared subscriptions, split rules |
| `Alert` | subscription, type (renewal, trial end, price rise, duplicate), due date, delivered |

## Detection pipeline

1. **Capture.** A signal arrives: an SMS, an imported statement line or a manual entry.
2. **Normalise.** Clean the merchant string and match it to the catalogue.
3. **Group.** Link the signal to an existing subscription or propose a new one.
4. **Infer.** Work out the billing cycle and next charge date from the history.
5. **Confirm.** The user accepts, edits or dismisses each proposal. Nothing is added silently.

## Security and privacy

- Encrypt the local database and all server data at rest; TLS in transit.
- Uploaded statements are processed and deleted; only extracted records are kept. Tell the user plainly that the file is sent to an LLM provider for parsing.
- Itemised, purpose-specific consent for SMS access and for statement import, each revocable.
- Minimal analytics, with no transaction content.
- Play Store: submit the SMS money-management declaration and the financial-features declaration before launch.
- Take legal advice on India's data-protection rules before the May 2027 deadline, and before adding Account Aggregator or any assisted cancellation.

## Later additions

| Addition | What it needs |
|---|---|
| Account Aggregator | A regulated partner as the data user, plus a technology provider such as Setu or Finvu |
| Gmail receipt parsing | Google's annual security assessment, or a forward-to-address design that avoids it |
| Bank linking outside India | Plaid or Teller in the US; a licensed open-banking provider in the UK and EU |
| Assisted cancellation | Human review, per-action approval, legal review |
