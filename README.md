# Framewise

Framewise is an outcome-first marketplace concept for camera gear. A buyer can describe the shot they want, inspect recommended gear and compatibility, compare listings, and explore rental or purchase paths. Owners can see how a managed rental fleet might turn idle gear into revenue.

## Current state
This repository begins with an **interactive demo** and a [detailed delivery plan](PLAN.md). Demo inventory, prices, orders, owner earnings, payment, shipping, identity checks and AI answers are simulated unless an individual screen says otherwise. The demo does not create a real transaction, reserve a physical item, provide insurance, or promise a payout. No real payment credentials should be entered.

The reference [database schema](schema.sql) and [API contract](API.md) detail production boundaries and invariants. They are design artifacts, not a deployed service or complete migration set. The production design in PLAN.md describes the work and gates required for actual commerce. A production launch requires provider integrations, asset intake, legal and insurance review, a balanced ledger, verification, reconciliation, support, security and operational readiness.

## Demo journeys
- Browse camera bodies, lenses and accessories; search and filter by creative outcome.
- Ask the shopping guide about a shoot, budget or existing kit and inspect the reasons behind suggested items.
- Compare equipment, condition, total cost, availability and purchase versus rental paths.
- Walk through a clearly simulated checkout or reservation.
- Explore an owner dashboard showing illustrative utilization and earnings.
- Open `admin.html` for a separate simulated operator view of listings, intake and claims.

## Technology and verification
The demo is designed as a static, dependency-light web experience that GitHub Actions can check with Node. Open `index.html` in a browser for local inspection if desired, or use the Vercel deployment supplied with the project. To run the repository checks, use `node tests.js` where Node is available. CI runs the same test script against commits and pull requests.

No local checkout is required for project delivery: source lives in this private GitHub repository, and CI/deployment run remotely. Vercel access depends on deployment configuration and any protection settings on the private project.

## Development contract
Treat seeded data as examples only. Any transition to live use must put booking, price, eligibility and financial rules on the server; identify each physical unit; maintain an idempotent double-entry ledger; reconcile provider events; inspect gear across custody transfers; and complete the release gates in [PLAN.md](PLAN.md). Agent recommendations require deterministic compatibility checks and regression evaluation.

## Deployment and checks
Live demo: https://framewise-camera-marketplace-anchit-jain-s-projects.vercel.app/ and operator preview: https://framewise-camera-marketplace-anchit-jain-s-projects.vercel.app/admin.html. Vercel runs `node build.mjs`, which executes `tests.js` and publishes only the demo assets from `dist`. GitHub Actions has been configured to run the same test, but the first run encountered a hosted runner startup failure before executing repository code; its result does not establish test success or failure.
