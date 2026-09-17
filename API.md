# Framewise API contract (proposed v1)

This contract describes a **future production service**. The interactive demo does not call live payment, identity, shipping, insurance, booking or AI providers. All monetary amounts are integer minor units plus ISO 4217 currency. All times are ISO 8601 UTC. Mutations require authenticated sessions, CSRF protection where cookies are used, an `Idempotency-Key` header, server-side authorization and an audit request ID. Responses use stable opaque IDs. List endpoints are cursor paginated.

## Shared conventions

`GET /v1/config/capabilities` returns the effective environment and feature gates, for example:
```json
{
  "mode": "demo",
  "capabilities": {
    "livePayments": false,
    "liveReservations": false,
    "shipping": false,
    "identityVerification": false,
    "insurance": false,
    "liveAdvisor": false
  }
}
```
These gates are enforced in server handlers and provider adapters, never only by UI hiding. In demo mode a simulated route may return `simulated: true`; production routes reject with `CAPABILITY_DISABLED` until the corresponding gate is approved. Do not publish claims of coverage from an integration toggle alone.

Errors use `{ "error": { "code": "UNAVAILABLE", "message": "...", "requestId": "..." } }`. Use 400 for invalid input, 401/403 for auth, 404 for inaccessible object, 409 for version/availability conflict, 422 for business-rule failure, 429 for rate limit and 503 for gated or provider outage. Avoid leaking which private unit or user exists. Mutations return resource version or ETag. A scoped idempotency record binds actor, route, key and request digest; a changed request with the same key returns 409 and a true retry returns the original response. Unexpected provider retries return the original idempotent outcome.

## Catalog and discovery

- `GET /v1/products?category=&brand=&mount=&cursor=`: public normalized Product models. Specs are structured and versioned.
- `GET /v1/products/{id}`: model facts and compatibility sources.
- `POST /v1/compatibility/check`: body `{ "candidateProductId": "...", "existingProductIds": ["..."], "useCase": "..." }`; returns `compatible | incompatible | unknown | requires_adapter`, rule IDs, evidence and caveats. Unknown never silently becomes compatible.
- `GET /v1/listings?q=&category=&kind=&condition=&priceMaxMinor=&currency=&location=&startAt=&endAt=&cursor=`: public active listings. Inventory/date and price results are informative; commitment endpoint rechecks atomically.
- `GET /v1/listings/{id}`: listing revision, verification, custody summary, condition evidence summary, seller terms, total-cost components and availability quote TTL. Never expose serial or private custody addresses.
- `POST /v1/lists/saved`, `GET /v1/lists/saved`: authenticated saved listings/briefs, subject to consent and deletion policies.

## Outcome advisor

`POST /v1/advisor/briefs` accepts a structured brief:
```json
{
  "outcome": "handheld low light documentary",
  "budget": {"maxMinor": 150000, "currency": "USD"},
  "ownedProductIds": [],
  "dateRange": {"startAt": "2026-10-01T09:00:00Z", "endAt": "2026-10-04T09:00:00Z"},
  "location": "94103",
  "constraints": {"weightPreference": "light", "experience": "beginner"}
}
```
Response contains a brief ID and missing clarification fields. `POST /v1/advisor/briefs/{id}/recommendations` returns ranked listing IDs, product IDs, recommendation reasons, tradeoffs, compatibility status, price and availability quote timestamps, evidence IDs, model/prompt/retrieval versions and `requiresConfirmation`. Before any cart action, a deterministic server validator rechecks compatibility, price, eligibility and availability. Advisor output cannot write orders or payments directly. A listing's prose is untrusted input; tool access is scoped. `POST /v1/advisor/recommendations/{id}/feedback` records fit/helpfulness with consent. Release requires versioned offline evals, severe-error gate and monitored online failures; live provider/model calls are behind `liveAdvisor`.

## Seller and consignment

- `POST /v1/owner/units`: register Product, ownership evidence reference, serial through a sensitive intake channel, accessories and reported condition. Creates `owner_reported` Unit with `custody=owner`.
- `POST /v1/owner/units/{id}/consignment-applications`: request managed intake. Returns terms version, proposed fees, coverage-policy reference if approved, logistics steps and status. This does not assert inspection or insured coverage.
- `POST /v1/operator/units/{id}/intake`: role-gated custody evidence, inspection checklist/media, serial match and verification result. Physical inspection is distinct from taking custody; neither field implies the other.
- `POST /v1/owner/listings`: create draft Listing for owner sale, consigned sale or managed rental. Activation requires listing-kind-specific server gate: ownership, price/terms, media moderation, condition, eligibility, custody/inspection threshold and risk review.
- `POST /v1/owner/listings/{id}/submit`, `POST /v1/operator/listings/{id}/approve`, `PATCH /v1/owner/listings/{id}`, `POST /v1/owner/listings/{id}/pause`: transitions and revision history. A Unit can have only one active sale listing, and an active rental cannot conflict with a sale commitment. Server transition functions verify seller ownership or consignment authority, physical verification and custody independently, and guard cross-row buyer, unit and currency consistency.
- `GET /v1/owner/units`, `GET /v1/owner/earnings`: asset status, utilization, pending/eligible/paid balances, fees, reserve and claim deductions, linked to ledger-backed statements. Estimates are labeled.

Owner-reported sales and physically inspected consignment have distinct labels and policy rules. The platform must not infer custody or inspection from a listing type.

## Quote, commitment and order lifecycle

`POST /v1/quotes` accepts listing ID, quantity=1 for a physical Unit, rental interval if relevant, delivery method and destination. Returns a quote ID, version, expiry, line-item gross/fees/tax/shipping/deposit estimate, currency, cancellation policy and provider-dependent caveats. An estimate is not a reservation.

`POST /v1/commitments/holds` accepts quote ID and its version. A serializable transaction (or per-Unit lock) rechecks listing state, ownership/verification, sale/rental eligibility, risk policy, price and all active Unit claims. It inserts a finite-expiry hold with an inclusive-start/exclusive-end blocked interval covering dispatch, return, inspection and cleaning buffers. A sale hold itself blocks the Unit indefinitely from hold creation; a completed sale remains a permanent Unit claim. Expired holds are marked expired synchronously under the Unit lock before a new hold is considered, with a cleanup worker as backup. Exclusion constraints reject overlapping unexpired holds, sales, rentals and service blocks. A conflict returns 409 with alternatives, never a second authorization.

`POST /v1/commitments/{id}/confirm` checks hold expiry, current quote, buyer eligibility and provider state. The backend creates an order and payment intent through the configured provider and returns only the provider's client token where appropriate. The exact authorization/capture/deposit strategy depends on region, rental duration, provider capabilities and approved terms. No generic “escrow” promise. The verified provider webhook is deduplicated before order/ledger transition. Failed or expired payments release the hold. Never rely on client success redirects for settlement.

`GET /v1/orders/{id}` returns status, price snapshot, fulfillment timeline, policy versions, and available actions. `POST /v1/orders/{id}/cancel` and `POST /v1/orders/{id}/refund-request` calculate policy effects server-side; refunds are provider-executed and posted as new reversing/adjusting ledger entries. Payouts require eligible settled funds, return inspection and elapsed dispute reserve window. Later claims use preagreed reserves, negative owner balance and recovery/write-off policy, subject to legal/provider approval.

`POST /v1/operator/commitments/{id}/fulfillment-events` records custody handoff and carrier evidence. `POST /v1/operator/commitments/{id}/return-inspection` records condition delta and blocked follow-on capacity. Late/damaged returns trigger proactive reassignment or refund of affected subsequent bookings. `POST /v1/claims` opens a claim with pre/post inspection IDs, evidence and policy version; operator adjudication and appeal are separate audited steps. Owner and renter receive scoped evidence access.

## Ledger and provider reconciliation

Only the finance service can call internal `POST /internal/ledger/journals`, with source ID, currency, balanced postings, idempotency key and optional reversal reference. Entries are immutable and corrections use explicit reversals. Public users only read scoped statements, never post money. `POST /internal/provider-webhooks/{provider}` verifies signature and stores unique provider event ID before processing. A scheduled reconciliation compares provider balances/events with ledger accounts, records exceptions and blocks payout on unresolved breaks. Provider adapters for real payments, tax, shipping and identity remain disabled until their named phase gates pass.

## Roles, privacy and operations

Public listing reads have safe fields only. Owner endpoints require ownership or membership; buyer reads require order participation; operator actions require least-privilege role grants and reason codes; finance functions use isolated service credentials. Apply PostgreSQL RLS with verified server identity and audit privileged access. Encrypt serial and personal data; store a keyed serial fingerprint for duplicate checks. Respect retention, access and deletion policies, with financial records retained only as required. Rate-limit advice, search, messaging and write endpoints. Admin case endpoints support risk review, moderation, disputes, incident flags, user data requests and appeal history.

## Contract tests and launch gates

Test: simultaneous holds; hold expiry; sale during rental; maintenance overlap; provider webhook replay/out-of-order; failed authorization; refund and reversal balance; late return; claim after payout; cross-tenant reads; role escalation; listing injection into advisor; compatibility mismatch; stale quote; accessibility of error flows. Production capability gates require written owner and evidence for jurisdiction, merchant-of-record and tax status, coverage terms, provider onboarding, reconciliation, support/incident readiness and AI evaluation thresholds. The initial demo must show simulated labels wherever money, shipping, identity or AI behavior appears.
