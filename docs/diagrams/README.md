# Diagrams

The "map" of the system, drawn before building it. Every diagram is derived from [intent.md](../../intent.md) and the [SRS](../SRS.docx), and was reviewed against them.

- **Source:** Mermaid inside `.md` files. GitHub renders them automatically, and changes are easy to track in git.
- **Images:** each `.png` sits next to its `.md` and has the same name. When a file holds several related diagrams, the PNGs are numbered in the order they appear: `<file>-1-<section>.png`, `<file>-2-<section>.png`.
- **Rule:** every diagram has a clear engineering purpose. Process details that a diagram would only repeat stay in the SRS and in the `database/` rules.

> **Status: version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date.** When a diagram changes, update its `.md` source and re-render the PNGs.

## Folders

| Folder | What it holds | When to read it |
|---|---|---|
| `main/` | The core design: architecture, deployment, use cases, database overview, security and store isolation, the processes that make the project different, and the module dependencies | **Start here**, in number order |
| `database/` | The full tables of each area (columns and rules) | When designing or building an area |

## main: the core design (read in this order)

| # | Diagram | What it shows | Area | Why it is needed |
|---|---|---|---|---|
| 01 | [System architecture](main/01-system-architecture.md) | Users, main components and how they talk | Whole system | The base for every other diagram and for the code structure |
| 02 | [Deployment](main/02-deployment.md) | Where each part runs: Docker Compose, Supabase, separate AI resources, CI | Whole system | Needed to set up the environment and plan the move to the cloud |
| 03 | [Use case diagram](main/03-use-case-diagram.md) | Who does what: actors and UC-01 … UC-14 | Whole system | Links the SRS use cases to the actors |
| 04 | [Database overview](main/04-database-overview.md) · [1 areas map](main/04-database-overview-1-areas-map-start-here.png) · [2 full ERD](main/04-database-overview-2-full-erd-all-tables.png) | How the data areas connect, then all tables with their relations | Database | One view of the whole data model before reading each area |
| 05 | [Security & store isolation](main/05-security-overview.md) · [1 layers](main/05-security-overview-1-request-protection-layers.png) · [2 isolation](main/05-security-overview-2-data-isolation-model.png) · [3 support access](main/05-security-overview-3-super-admin-support-access.png) | Protection layers and permission checks of every request, store data isolation (RLS), Super Admin support access (UC-13), login and other controls | Security, isolation, permissions | Tenant isolation and deny-by-default are non-negotiable |
| 06 | [Import sales file (UC-03)](main/06-import-sales-flow.md) | POS file → batches of full days, one transaction per batch, retries, duplicates, FEFO / FIFO stock, automatic corrections, sales before the opening count | Sales & inventory | The main data entry point: the system is not a POS |
| 07 | [Forecast training & refresh](main/07-forecast-training-sequence.md) · [1 training](main/07-forecast-training-sequence-1-training.png) · [2 refresh](main/07-forecast-training-sequence-2-refresh-after-an-import.png) | One model per store, cold start, stock-out days, LightGBM vs baselines, where the model is saved, and refreshing forecasts after each import | Forecasting | The core AI differentiator |
| 08 | [Purchase recommendation (UC-08)](main/08-purchase-recommendation-flow.md) | PUR calculates → REC stores and follows → owner decision → confirmed order, partial and late deliveries → outcome | Recommendations | Day-one usefulness and learning from outcomes |
| 09 | [Pricing scenarios (UC-09)](main/09-pricing-scenarios-flow.md) | Scenario comparison with the ₪ impact of each option, profit calculated by Finance | Recommendations | A key differentiator: explained, scenario-based decisions |
| 10 | [Smart assistant (UC-11)](main/10-smart-assistant-sequence.md) | Question → permitted data → answer; actions only after confirmation; its own API process | Smart assistant | AI isolation, permission limits and confirmation |
| 11 | [Module dependencies](main/11-module-dependencies.md) | The 17 modules in layers, which needs which and why, the matrix, table ownership, automated checks | Whole system | Keeps the Modular Monolith free of cycles and ready to be separated later |
| 12 | [Past sales correction](main/12-past-sales-correction.md) | What is kept and what is recalculated when a past day, or the cost of a past receipt, changes | Sales, inventory, finance | Batches, costs and profit stay correct after a correction |
| 13 | [Reliable events](main/13-reliable-events.md) | How an update reaches every module even after a crash (Transactional Outbox) | Whole system | No lost or repeated updates |

## database: tables per area

| # | Diagram | What it shows | Why it is needed |
|---|---|---|---|
| 01 | [Stores, users & permissions](database/01-stores-users-permissions.md) | Users, stores, memberships, permissions, invitations, support access | Base of multi-tenancy and access control |
| 02 | [Products & suppliers](database/02-products-suppliers.md) | Definitions shared by one owner's stores, and what each store keeps for itself: prices, supply terms, status, working hours, holidays | Master data used by every other area |
| 03 | [Inventory](database/03-inventory.md) | Opening count, batches, receipts, movements, counts at any time (also several a day), automatic corrections, operations at the same time, recalculation, availability, transfers, average, historical and original purchase cost, thresholds | Per-batch stock with FEFO / FIFO and moving average cost |
| 04 | [Sales, import & promotions](database/04-sales-import-promotions.md) | How sales arrive per store, import jobs and batches, transactions, daily sales, customer refunds, promotions | Holds the imported POS data |
| 05 | [Returns & losses](database/05-returns-losses.md) | Customer returns, the five loss types, units that are found again, goods sent back to a supplier (original cost, compensation, net loss), how each amount is counted once, and what happens when a refund disappears | Financial loss calculation |
| 06 | [Finance & VAT](database/06-finance-vat.md) | VAT rates, sales with or without VAT, expenses, recurring expenses, P&L rules, incomplete and estimated results | Correct VAT and profit calculation |
| 07 | [Employees & labor cost](database/07-employees-labor-cost.md) | Employee records, attendance, shifts, labor cost per employee or as a total | Employee management, and labor cost for the profit calculation |
| 08 | [Forecasting, recommendations & assistant](database/08-forecasting-recommendations-assistant.md) | Models, forecasts, recommendations, decisions, quantities on the way, outcomes, chat | AI data, kept per store |
| 09 | [Targets, report files, alerts, audit & events](database/09-targets-alerts-audit.md) | Sales targets, large report files, alerts, audit log, stored events | Targets, exported files, in-app alerts, the audit trail and reliable delivery |

## Not drawn on purpose

These were drawn in a first draft and removed after review, because the SRS and the `database/` rules already describe them fully. Their rules were kept:

| Topic | Where its rules are now |
|---|---|
| Login, 2FA, lockout, password recovery | `main/05` controls table |
| Store-scoped request (permissions + RLS step by step) | `main/05` layers diagram and its note |
| Add employee & permissions (UC-02) | `main/05` layers diagram, `database/01` and `database/09` rules |
| Open a new store (UC-01), support access flow (UC-13) | SRS; UC-13 as a state diagram in `main/05` |
| Receive goods (UC-04), opening and regular stock count (UC-05), transfer stock (UC-06) | `database/03` and `database/05` rules |
| Customer return & refund (UC-07) | `database/04` and `database/05` rules |
| Sales target (UC-10), report export (UC-14) | `database/09` rules, SRS |
| Attendance, shifts & labor cost (UC-12) | `database/07` and `database/06` rules |
| Background import and scheduled jobs | `main/01` notes, `main/05` note on workers |

## Re-rendering the PNGs

Requires Node.js. From the repo root:

```bash
npm install --prefix /tmp/mmdc @mermaid-js/mermaid-cli
python3 docs/diagrams/render_diagrams.py docs/diagrams /tmp/mmdc/node_modules/.bin/mmdc
```

The script deletes the old PNGs, then writes each diagram as a PNG next to its `.md`. A large diagram can ask for a bigger image with a first line like `%% render-size: 7000` (max width or height in px). To render one file only, add its path as a third argument.
