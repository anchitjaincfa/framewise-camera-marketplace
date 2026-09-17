# Framewise — product and delivery plan

## 1. Vision and boundaries
Framewise is a camera gear marketplace that answers a buyer's intended creative outcome ("film a dim wedding reception", "shoot birds with my existing body") and helps owners earn from unused equipment through an eventually managed rental fleet. The product combines a curated commerce catalog, an explainable shopping agent, and an owner portal. Cameras, lenses, lighting, audio, support, storage, and bundles are in scope. The initial release is an interactive demonstration with seeded data and simulated checkout, rentals, payouts, and assistant responses. No live commerce is implied by a visual flow.

### Audiences and jobs
- Buyer: discover compatible gear for an outcome and budget; compare new, used, and rental paths; judge condition and trust; complete a safe transaction.
- Seller: list owned gear with structured attributes and photos; receive a fair offer or sell; track fulfillment and returns.
- Rental owner: enroll equipment, understand utilization, wear, insurance, fees, and net earnings; approve managed intake; track each unit and payout.
- Operator: verify inventory, manage disputes and exceptions, set catalog quality, inspect ledger and risk queues, and monitor service health.
- Partner: repair shop, inspection center, insurer, carrier, or creator affiliate with narrow scoped access later.

### Product principles
1. Begin with a managed fleet and manually reviewed supply. Expand to peer-to-peer only after inspection, loss, fraud, and dispute processes prove reliable.
2. Keep recommendations explainable: disclose compatibility constraints, assumptions, price basis, uncertainty, and sponsored influence.
3. Treat each physical unit as a tracked asset, each reservation as a time interval, and each movement of funds as an auditable ledger event.
4. Reveal total price, deposit, protections, delivery dates, cancellation terms, and condition before commitment.
5. Design for accessibility, mobile use, low bandwidth, and clear recourse.

## 2. Full product map
### Discovery and commerce
Catalog taxonomy; brand/model normalization; variants; lens mount and sensor compatibility; camera body, lens, lighting, audio, tripod, stabilizer, drone, media, and accessory attributes; outcome pages; keyword and faceted search; location and delivery filters; saved searches; watchlists; price alerts; compare; recently viewed; condition grading; photo/video proof; serial redaction; estimated market value; seller profiles and histories; authenticated reviews; questions; bundles; accessory completeness; warranty and return disclosures; offers; cart; taxes and shipping estimates; order tracking; returns and disputes. Demand signals may later inform owner acquisition.

### Outcome-based shopping agent
Conversational brief collection for subject, scene, light, motion, platform, existing kit, skill, budget, dates, location, and preferences. Structured intent extraction; tool-mediated catalog search; deterministic compatibility checking; inventory and price checks; candidate ranking; explanation with tradeoffs; new/used/rent/bundle comparison; alternatives when constraints conflict; citations to listing facts; transparent uncertainty; follow-up questions; comparison and cart actions with confirmation. No autonomous purchase or unreviewed price promise. Human escalation and feedback capture.

### Rental fleet and owner earnings
Owner application; identity and ownership proof; equipment eligibility; condition intake and standardized inspection; asset tagging and serial escrow; custody chain; pricing and availability; maintenance and calibration; calendar; reservation hold and expiration; dispatch and return scan; condition deltas; loss/damage workflow; cleaning and repair downtime; insurance/coverage terms; utilization; owner earnings forecast and statements; reserve/chargeback handling; withdrawal; buyout or exit requests. One physical serial maps to one inventory unit. Cross-channel availability is atomic.

### Trust, operations, and community
Seller/owner/buyer trust tiers; email and phone verification; KYC/KYB as applicable; manual review; risk scoring; listing moderation; stolen equipment and serial checks subject to source availability; duplicate detection; suspicious behavior queues; transaction limits; payment protection; fraud and abuse reporting; evidence intake; dispute and appeal process; SLA and audit log. Guides, compatibility explainers, creator kits, buying checklists, community Q&A, referrals, and affiliate attribution can add acquisition without distorting rankings.

### Accounts and notifications
Email/passkey or trusted identity login; role-based accounts; preferences; consent and privacy controls; notification inbox; email/SMS opt-in; receipts and lifecycle messages; deletion and export requests; saved gear kits and project briefs.

## 3. Delivery phases and gates
The phases are sequential release gates, with independent implementation tracks in parallel after shared contracts settle.

| Phase | Outcome | Scope | Exit gate |
|---|---|---|---|
| 0. Research and contracts | Test the business model | Interviews with buyers/owners/operators; competitive mapping; unit economics; jurisdiction, payments, insurance and tax counsel; model taxonomy; synthetic fixtures; architecture decision records | Written assumptions, target launch market, policy drafts and measurable hypotheses |
| 1. Interactive demo | Evaluate demand and usability | Responsive marketplace, seeded listings and search, outcome agent simulation, comparisons, listing details, owner dashboard, simulated reservation/checkout, operator sample views | Accessible deployed UI, no misleading live transaction controls, QA of key journeys; consent-aware demo analytics with retention notice and predeclared interview/conversion thresholds tied to Phase 0 hypotheses. Treat simulated agent feedback as UX evidence only |
| 2. Managed pilot foundation | Operate real assets safely | Auth, catalog admin, intake, asset records, inventory reservations, verified seller/owner flows, managed fulfillment, payment provider sandbox, ledger, observability | End-to-end sandbox test including concurrency, cancellation, damage, refund and payout |
| 3. Limited managed launch | Real transactions under supervision | One region and categories; capped inventory and order limits; manual risk and condition reviews; provider payment integration; support and policy operations | Legal/provider approvals, incident drills, reconciled funds, tracked fulfillment and support SLAs |
| 4. Marketplace expansion | Broaden supply and reach | Seller self-service, shipping expansion, more categories, offer flows, richer agent and recommendations, owner earnings controls | Healthy fraud, dispute, damage, unit economics and satisfaction cohorts |
| 5. Network and platform | Compound liquidity | Select peer-to-peer rentals, partner APIs, repair/insurance integrations, financing where approved, creator affiliate and B2B fleet tools | Per-market compliance and trust gates independently met |

A phase gate is evidence-based. Failed metrics pause rollout and trigger root-cause review, rollback, or narrower limits.

## 4. Reference architecture
For production, use a TypeScript web application with server-side rendering and route handlers, a typed domain/service layer, PostgreSQL as system of record, object storage for media, a search index for retrieval, queue/workers for asynchronous jobs, and managed auth/payments/notifications providers. Keep the first implementation a modular monolith to preserve transaction boundaries and deployment simplicity. Separate services only when measured scaling or isolation needs warrant it. A distinct demo mode uses seeded fixtures and simulated events; no provider secrets or customer data are needed.

Core modules: identity and roles; catalog; listings and media; compatibility knowledge; search and ranking; agent orchestration; inventory and reservations; orders; payments and ledger; rentals and inspections; risk and disputes; notifications; analytics; admin. APIs expose versioned schemas; public content and private asset records have separate access policies. Background jobs handle indexing, expiration, webhooks, notifications, image processing, and reconciliation with idempotency keys and dead-letter queues.

### Data model and invariants
- User, organization, role grant, consent, verification, address.
- Product model, variant, mount, compatibility rule, accessory relationship, category and attribute schema.
- Listing, listing revision, seller, offer, condition grade, media and moderation decision.
- Physical asset, serial fingerprint, ownership proof, intake inspection, custody event, maintenance event, availability block.
- Reservation hold, rental agreement, fulfillment leg, inspection delta, damage claim, return event.
- Cart, order, line item, payment intent, refund, tax/shipping quote, payout account.
- Ledger account, journal entry and posting; every money movement balances and has source references. Corrections use compensating entries.
- Agent brief, tool call, recommendation, evidence snapshot, feedback and evaluation label.
- Review, dispute, case event, support ticket, notification, audit record, experiment assignment.

Important constraints: inventory unit has no overlapping active claims across unexpired holds, confirmed rentals, sales, transit, cleaning, inspections and maintenance; database constraints and transactional server checks enforce this. Late or damaged returns trigger reassignment, alternatives or refunds for downstream bookings. Reservations have an expiration and idempotent confirmation; unit status derives from custody and condition; no payout exceeds settled eligible balance; ledger postings sum to zero per currency; listing changes retain revision history; public identifiers do not expose serial numbers; recommendation claims refer to the exact data snapshot used.

## 5. Trust and transaction design
Before launch, choose a payment provider that supports marketplace split payments, delayed transfers, refunds, and owner onboarding in the intended region. Provider webhooks are verified, replay-safe, idempotent, and reconciled daily. The internal ledger records gross charges, tax, shipping, platform fees, reserves, refunds, owner shares, adjustments, and payouts. Payout timing accounts for return inspection and dispute windows. Payment authorization lifetime must be checked against rental length; long rentals need a provider-supported collection/deposit and follow-on charge policy rather than assumed indefinite holds. Define negative balances, owner reserves, later damage claims and recovery or write-off rules before launch. Tax, consumer protection, insurance, privacy, rental terms and applicable product rules require jurisdiction-specific professional review.

Reservation flow: price and eligibility quote with expiry; atomically hold a concrete asset; authorize payment or collect deposit as permitted; confirm; release hold on failure/timeout; record handoff scans; return and inspection; settle charges; release reserves and pay owner. Stripe/provider state is evidence, not the sole source of business state. A reconciliation worker compares provider balances and ledger daily. All operator interventions require a reason and are logged.

Trust tiers: unverified browser; verified buyer; verified seller; inspected managed asset owner; selected high-volume partner. Permissions and limits increase only after evidence and operational history. Fraud controls include rate limits, bot defense, velocity and identity signals, risky listing review, address/payment mismatch review, device/session signals subject to privacy policy, chargeback tracking, and manual override with audit trail. Clear appeals prevent automated harm.

## 6. Agent quality and safety
The agent is a decision aid. It receives only scoped product and inventory tools, never raw payment credentials. Tool inputs are validated; prompts and retrieved listing text are untrusted; outputs are schema checked. Deterministic checks enforce mount, sensor coverage, battery/media dependencies, rental location/date, budget, and prohibited combinations. Rank candidates by fit, evidence quality, availability, total cost, seller trust, and user priorities. Business margin may influence ranking only under a disclosed, measured policy and must not override hard fit constraints.

Build an evaluation set from expert authored cases and consented, anonymized feedback: low light video, sports telephoto, beginner travel, existing lens compatibility, rental vs purchase, missing inventory, conflicting budgets, damaged listing, prompt injection in listing text, and accessibility/locale cases. Score hard constraint violations, factual grounding, price/date freshness, top-k relevance, explanation usefulness, clarification quality, bias and unsafe actions. Require zero severe compatibility or fabricated-stock failures in release evals; set and version numerical thresholds from the baseline. Run regression evals on prompt, model, retrieval, and catalog changes; maintain a manual review lane and cost/latency budgets. Capture source IDs and versions for every recommendation.

## 7. Operations, security and privacy
Define owner and operator runbooks for intake, inspection, packaging, dispatch, returns, damage, theft, loss, chargebacks, recalls, outages and data requests. Set response and resolution SLAs with escalation. Track serials privately, encrypt personal data, minimize retention, segregate production/test, rotate secrets, enforce least privilege and MFA for operators, and log access to sensitive records. Threat model account takeover, fraudulent listings, webhook forgery, double booking, prompt injection, cross-tenant data access, payout diversion, and media abuse. Perform dependency scans, code review, backup restore drills, penetration testing before launch, and incident exercises. Accessibility targets WCAG 2.2 AA with keyboard and screen reader checks. Define data retention and deletion policy consistent with transaction record obligations.

Production readiness requires legal/policy signoff, provider onboarding, usable support, load and concurrency tests, database migration rollback, monitored SLOs, error budgets, backups, and a practiced incident path. The demo is explicitly isolated from real money and customer records. If visitors consent to analytics or submit feedback, show a demo privacy notice, retention period and deletion route.

## 8. Measurement and growth
North star: successful gear outcomes, measured as fulfilled purchases/rentals with low dispute and positive post-use fit feedback. Track acquisition source, brief completion, search-to-detail, compare, add-to-cart, quote-to-order, owner application-to-intake, listed-to-utilized days, average order value, take rate, net contribution after shipping/claims/support, returns, damages, fraud, chargebacks, on-time delivery, support resolution and repeat use. Segment by category, location, buyer experience, source, and trust tier; avoid optimizing conversion at the expense of harm.

Instrument consent-aware events with stable event names, schema versions, timestamps, anonymous/user IDs and experiment exposure. Keep operational and product analytics separate; validate event quality and retention. Growth experiments: outcome-focused SEO pages, creator kits, used trade-in partnerships, referral credits, camera club and school programs, local production partners, repeat rental subscriptions and owner utilization reports. Evaluate incremental contribution margin and customer satisfaction; ensure affiliate and sponsorship disclosure.

## 9. Build sequence, parallel work and review
1. Establish repo, demo mode and contracts for listing, asset, reservation, recommendation and ledger records.
2. In parallel, build responsive buyer UI, owner/operator UI, catalog/search fixtures and agent behavior tests against those contracts.
3. Integrate the demo journeys and reconcile copy, prices, navigation and accessibility.
4. Add production services behind isolated interfaces: auth/catalog, availability/order/ledger, risk/operations, and agent retrieval/evaluation.
5. Test cross-module workflows and failure cases, then run phased deployment gates.
6. Invite independent Claude review for each meaningful phase and fix factual, usability, security and operational findings before proceeding. Record review prompts, findings and resolutions in PRs. Human expert review remains necessary for payment, legal and insurance specifics.

### Four planning debate rounds
Four Claude challenge rounds shaped this plan:\n\n1. **Marketplace failure modes.** Claude pressed on fraud and damage, payouts and refunds, race-free availability, factual compatibility, condition quality, and supply liquidity. The plan responds with operational queues, an auditable ledger, atomic unit holds, deterministic compatibility, standardized condition evidence, and managed supply acquisition.\n2. **Money, custody and operating reality.** Claude challenged ambiguous escrow language and asked for custody and verification to be modeled separately, with insurance, bundles, tax, messaging, logistics and replay-safe payments addressed. The plan avoids calling ordinary provider holds “escrow,” uses a double-entry ledger with idempotent webhooks, and stages a managed fleet before broader supply. Coverage is policy-dependent and requires insurer/legal approval.\n3. **Domain boundaries and release quality.** Claude separated inspected consignment from owner-reported sales and recommended server-enforced gates, Product/Unit/Listing/Commitment concepts, AI evals, accessibility, admin, analytics and growth. Product describes a model; Unit a physical item; Listing a commercial offer; Commitment a reservation, order or rental claim against capacity. Verification level and custody are independent fields.\n4. **Lifecycle corrections and remote delivery.** Claude emphasized reinspection after each rental, reversing ledger entries, privacy, GitHub Actions verification, and clear demo boundaries. The demo labels money, shipping, identity and AI as simulated, makes no insurance claim, and never processes live transactions.\n\nThese are decision summaries, not verbatim debate transcripts.

## 10. Open decisions before production
Launch geography and tax nexus; legal merchant-of-record, ownership vs consignment terms and tax reporting (decide before Phase 2 ledger design); insurance/coverage limits; payment provider and payout timing; shipping or local handoff; damage valuation and depreciation; stolen-gear data source; trust tier evidence; cancellation terms; provider costs; photo rights; AI model and data retention; jurisdictional accessibility and privacy details. Each decision needs a named owner, written policy and test case before the relevant gate.

### Post-draft Claude review
Claude identified three corrections incorporated above: active claims must include holds, sales and downtime; demo demand hypotheses require analytics and privacy treatment; and payment authorization, late claims and owner payout timing need an explicit provider-compatible policy. The legal seller/renter role is a Phase 2 entry decision.
