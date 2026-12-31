# Subscription manager

Research and plan for an app that shows and manages all of a person's subscriptions and recurring payments in one place.

Status: research and planning complete as of 30 December 2026. The MVP app is in [app/](app/README.md): it passes its tests, builds a release APK and has run on a phone; the features added on 31 December 2026 are not yet tried on a phone.

## The short version

- **The problem is real.** People underestimate what they spend on subscriptions, forget free trials and find cancelling hard.
- **A generic tracker is a weak business.** Banks, card networks and India's NPCI are giving the core feature away, users tend to clean up once and leave, and the waste per user is too small to support a high price.
- **There is a narrower opening.** Nobody joins up UPI AutoPay, card standing instructions, NACH debits and telecom bundles in India, and the market leader is in regulatory trouble over its own billing practices.
- **Recommendation:** test demand cheaply first. If it holds, build a privacy-first, Android-first app for India that needs no bank login and costs almost nothing per user to run.

## Documents

| # | Document | What it covers |
|---|---|---|
| 01 | [Competitor landscape](docs/01-competitor-landscape.md) | Existing products globally and in India, with advantages, disadvantages and gaps |
| 02 | [Market and business](docs/02-market-and-business.md) | Evidence for the problem, market size, business models, exits and failures |
| 03 | [Technical and regulatory feasibility](docs/03-technical-and-regulatory-feasibility.md) | How subscriptions can be detected and cancelled, costs, and the law |
| 04 | [SWOT analysis](docs/04-swot.md) | Strengths, weaknesses, opportunities and threats for this venture |
| 05 | [Product plan](docs/05-product-plan.md) | Positioning, roadmap, pricing, measures and open decisions |
| 06 | [Architecture outline](docs/06-architecture.md) | Proposed MVP design and stack |
| 07 | [India app design](docs/07-india-app-design.md) | Screen designs for the India-first app and the decisions behind them |

## How far to trust the research

The research was done by four web-research agents on 30 December 2026. Read it with these limits in mind:

- Most figures were taken from search summaries of the linked pages, not from the original documents.
- Items marked **(unverified)** rest on a single vendor, blog or secondary source.
- Regulatory status moves quickly. Check the dated items in document 03 before relying on them.
- Three things were not found at all: a reliable customer acquisition cost for this category, willingness-to-pay data for India, and a current figure for subscriptions per Indian user.
- Targets, prices and go-ahead thresholds in document 05 are suggestions to test, not research findings.
- Nothing here is legal advice.

## Next steps

1. Answer the open questions at the end of the [product plan](docs/05-product-plan.md).
2. Run the Phase 0 validation.
3. If it passes, build the MVP described in documents 05 and 06.
