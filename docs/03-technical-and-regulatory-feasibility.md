# Technical and regulatory feasibility

Research date: 30 December 2026. Findings come from web research by a research agent. Items marked **(unverified)** come from third-party or possibly outdated sources. Regulatory status changes often; each item gives the date of the latest development found. Sections 4 and the credential-risk notes are general knowledge and need legal review before you rely on them.

**Summary.** Tracking is feasible and cheap if the first version avoids bank linking and Gmail access. Cancelling on the user's behalf is the hard part: it is legally grey and operationally brittle. New laws are forcing merchants to offer easy online cancellation, which favours deep links and guided cancellation over bots that log in with the user's credentials.

## 1. Detecting subscriptions

| Method | What it gives you | Cost and friction |
|---|---|---|
| Bank or card aggregation | Best passive coverage. Misses annual plans outside the history window, app-store purchases (shown only as "APPLE.COM/BILL") and shared cards. | Recurring per-user fee; connections break and need re-authentication |
| Email receipt parsing | Merchant, plan, renewal date and trials, which bank data cannot show. | Gmail access triggers an annual security assessment |
| App-store data | Nothing. Neither Apple nor Google exposes a user's subscriptions to third-party apps. | Not available |
| SMS parsing | Android only; mainly useful in India. | Google Play permission review |
| Browser extension | Can catch sign-up and cancel pages. Low install rate, no mobile. | Store review; users distrust broad permissions |
| Manual entry with a catalogue | Accuracy depends on user effort. | Near zero |
| Statement or screenshot import read by an LLM | Good one-off import from a bank PDF or an App Store subscriptions screenshot. No credentials stored. | Cents per import (estimate) |

### Aggregator pricing

| Provider | Region | Price | Confidence |
|---|---|---|---|
| Plaid | US, Canada, UK, Europe | Billed per connected account per month; rate not public. Third-party figures suggest $0.25 to $0.30. Has a dedicated Recurring Transactions add-on. | Billing model confirmed ([Plaid](https://plaid.com/docs/account/billing/)); rate **(unverified)** |
| Teller | US | $0.30 per enrolment per month; free up to 100 live enrolments | From [teller.io](https://teller.io/) |
| Tink | Europe | About €0.50 per user per month | **(unverified)** |
| TrueLayer, Salt Edge, MX, Finicity | Various | Quote only | Not found |
| GoCardless Bank Account Data | Europe | Free tier reportedly closed to new sign-ups; sources conflict | **(unverified)** |

JPMorgan began charging aggregators for data in September 2025 ([Banking Dive](https://www.bankingdive.com/news/plaid-pay-jpmorgan-data-open-banking-fintech/760264/)). Plaid says customer pricing is unchanged, but this is an upward cost risk.

### Email access

- Gmail's read scopes are "restricted". If the data touches your servers, Google requires an annual CASA security assessment ([Google](https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification)).
- Google does not publish the cost or timeline. Reported figures range from about $540 a year (a forum post) to over $10,000, and four to eight weeks or more **(unverified)**.
- Parsing on the device, or asking users to forward receipts to an address, may avoid the assessment. This was not settled by the research.

### SMS

Google Play restricts SMS permissions, but "SMS-based money management" is a listed exception subject to a declaration and review ([Google Play](https://support.google.com/googleplay/android-developer/answer/9047303)). iOS gives apps no access to the SMS inbox.

## 2. Cancelling or changing subscriptions

| Approach | Assessment |
|---|---|
| Deep links to cancellation pages plus step-by-step guides | Cheapest and safest. Becomes more effective as cancellation-button laws spread. |
| Human concierge | Works, but labour cost grows with every request. |
| AI-agent or scripted cancellation | Inconsistent in hands-on tests; blocked by anti-bot defences. Liability for errors is argued to fall on the agent provider ([Venable](https://www.venable.com/insights/publications/2026/12/agentic-commerce-meets-consumer-protection)). |
| Logging in with the user's credentials | Usually breaches merchant terms and can create unauthorised-access liability. Get legal advice before building this. |
| Virtual cards per merchant | Privacy.com (US) offers merchant-locked cards with pause and close; API access from $5 a month ([Privacy.com](https://privacy.com/pricing)). Issuing your own means a card programme with a sponsor bank. Pausing a card stops the payment, not the contract, so the user may still owe the merchant. |
| Card-network tools | Visa Enhanced Subscription Manager (March 2026) and Mastercard Smart Subscriptions are sold to card issuers, not to startups. |

## 3. Regulation

| Area | Status | Latest development found |
|---|---|---|
| US FTC click-to-cancel rule | Vacated by a federal appeals court in July 2025. The FTC restarted rulemaking in March 2026; no new rule proposed yet. Enforcement continues under existing law. | May 2026 ([Jones Day](https://www.jonesday.com/en/insights/2026/05/ftc-revives-clicktocancel-rule-new-risks-for-subscription-businesses)) |
| California auto-renewal law (AB 2863) | In force since 1 July 2025: cancel by the same method as sign-up, annual reminders. | [DWT](https://www.dwt.com/insights/2024/10/ab-2863-updates-california-automatic-renewal-law) |
| New York City click-to-cancel rule | Effective 1 October 2026. | August 2026 |
| UK subscription regime (DMCC Act) | Brought forward to January 2027. The two research agents disagree on how firm this is: law-firm notes call it confirmed, but secondary legislation was still unpublished in October 2026, so treat the date as **(unverified)**. | October 2026 ([DWF](https://dwfgroup.com/de-de/news-and-insights/insights/2026/10/dmcca-subscription-contracts-regime-preparing-for-the-new-restrictions)) |
| EU online withdrawal button | Applies since 19 June 2026. Covers the withdrawal right, not cancellation in general. | [Hogan Lovells](https://www.hoganlovells.com/en/publications/eu-consumer-protection-law-update-new-mandatory-withdrawal-button-what-online-traders-need-to-know) |
| EU payment rules (PSD3) | Agreed in principle; entry into force expected 2027 **(unverified)**. Reading account data in the EU or UK needs your own licence or a licensed provider. | May 2026 |
| US open-banking rule (CFPB Section 1033) | The 2024 rule is blocked by a court. A revised proposal went for review in August 2026. Whether banks may charge for data is the open question. | August 2026 ([Consumer Finance Monitor](https://www.consumerfinancemonitor.com/2026/08/06/cfpb-sends-new-section-1033-open-banking-proposal-to-oira-for-review/)) |
| App stores | Apple requires in-app account deletion; developers report inconsistent rejections of aggregation apps **(unverified)**. Google Play requires a financial-features declaration. | |

Privacy law (GDPR, CCPA) was not researched in detail. Transaction data can reveal health, religion or political affiliation, so plan for data minimisation and for deletion and export rights from the start.

## 4. Security and compliance

This section is mostly general knowledge and needs professional review.

- Read-only aggregation does not put you in the flow of funds, so money-transmitter licensing should not apply.
- Card-security rules (PCI DSS) apply only if you handle card numbers. Issuing virtual cards brings them in.
- SOC 2 is not a legal requirement, but aggregators and bank partners ask for it.
- Baseline: encrypt access tokens at rest, never store bank or merchant passwords, keep raw transaction data for as short a time as possible.

## 5. Cost

- Bank linking costs roughly $0.30 to $0.60 per linked user per month **(unverified)**, for as long as the link exists. On a free tier that is a real cost.
- A version with no bank linking costs close to nothing per user.
- Best accuracy per dollar, in the researcher's judgement: user-initiated statement or screenshot import first, bank linking for paying users second, email parsing third because of its fixed compliance cost.

## Biggest risks

**Technical**

- Aggregator prices rise as banks start charging for data.
- Connections break and users abandon re-authentication.
- App-store-billed subscriptions stay invisible.
- Anti-bot defences block automated cancellation.
- Gmail assessment cost, and dependence on Google's policy.

**Legal**

- Credential-based cancellation: merchant terms, unauthorised access, liability for wrong cancellations.
- Unsettled US rules change data-access economics.
- Licensing requirements in the EU and UK.
- Sensitive-data exposure under privacy law.
- App Store rejection of finance apps.
