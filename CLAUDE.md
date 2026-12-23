# CLAUDE.md

Guidance for Claude when working in this repository.

## Project

Smart multi-tenant **web app** for supermarket management and decision support (final-year software engineering project). Read **[intent.md](intent.md)** before any task. It is the source of truth for scope and requirements.

## Golden Rules

1. **Stay in scope.** Implement only what intent.md describes. If something is missing, unclear or would add scope, **stop and ask** before building it.
2. **Never assume, always ask with options (mandatory).** Any decision related to the project idea, requirements, scope or behavior that is not already settled in intent.md **must** be asked to the team as a **multiple-choice question** (use AskUserQuestion) before acting. Never decide it on your own, never "fill the gap", and never pick a default silently. This keeps the work from drifting away from the core idea. After the team answers, update intent.md.
3. **Not a POS and not a payroll system.** Never add cashier, checkout or discount-application features, and never calculate pay, overtime, legal entitlements, payroll taxes or payslips.
4. **Tenant isolation is non-negotiable.** Every query, API endpoint, report, export, ML model and assistant answer must be scoped to the current store, and checked against the user's permissions. No cross-store data leaks, ever. Only the basic definitions of products and suppliers are shared, and only between stores of the same owner.
5. **Deny by default.** Access requires an explicit permission for the user in that store (View / Add / Edit / Delete). Editing a definition shared between the owner's stores is owner-only by default, and needs its own permission, separate from editing the store's data. All 13 services are always on; there is no activation per store.
6. **Audit important actions.** Record who, what, when, and before/after values for create/update/delete, permission changes, imports and stock adjustments.
7. **One ML model per store.** Never train on pooled data from multiple stores.

## Communication

- Talk with the user in **Arabic (Levantine)**. Code, comments, commit messages and project docs are in **English**.

## Architecture

Decided with the team (2026-12-17). Details: [docs/diagrams/main/11-module-dependencies.md](docs/diagrams/main/11-module-dependencies.md).

- **Modular Monolith** with **17 modules**: one Django project, one deployment, one database.
- **Layers** (a module may depend only on a lower layer, or on an earlier module in the same layer):

| Layer | Modules |
|---|---|
| 0. Kernel | KRN (money & VAT, tenant context, audit log, events and outbox, Module Registry, result completeness) |
| 1. Foundation | PLT (platform, users, permissions) → MD (master data) |
| 2. Facts | PRM (promotions), SAL (sales), EMP (employees) |
| 3. Operations | INV (inventory) → RET (returns & losses) |
| 4. Planning | FCS (forecasting) → PUR (purchasing) → TGT (targets) → FIN (finance) → REC (recommendations) |
| 5. Entry & consumers | IMP (import), RPT (reports), ALR (alerts), AST (assistant) |

- **Boundaries:**
  - Every table and business rule has one owning module. Other modules never import its models; they use its public interface (queries, commands, events).
  - **Direct calls** when an immediate result is needed. **Events** for side effects (alerts, refreshing recommendations, retraining, loss values, finance cache).
  - **Events never get lost:** they go through a **Transactional Outbox** in PostgreSQL (KRN), saved in the same transaction as the change, and delivered by Celery. Each consumer does its work and marks the delivery as done in one transaction (idempotent). Temporary errors are retried; undelivered events stay stored until they succeed. Details: [docs/diagrams/main/13-reliable-events.md](docs/diagrams/main/13-reliable-events.md).
  - Foreign keys between modules follow the dependency direction. **No circular dependencies.**
  - Interfaces between modules work on lists (batch queries), never one item at a time.
- **One transaction across modules** only where consistency needs it: SAL + INV for each import batch, and RET + INV.
- **Concurrent stock changes:** every operation that changes stock first locks its products (`SELECT ... FOR UPDATE` on their `PRODUCT_COST` rows), always in the same order (the changed record, then products sorted by store and product), and reads quantities only after the lock. Financial results read from one database snapshot. Details: [docs/diagrams/database/03-inventory.md](docs/diagrams/database/03-inventory.md).
- **Module Registry in code** with `is_enabled`, which always returns `True` for now. No `SERVICE` or `STORE_SERVICE` tables.
- **Simulator:** a separate tool in its own backend folder, not an 18th module. It uses only the public interfaces of the modules, no module depends on it, and it runs only on demo stores (`STORE.is_demo`). Its screen is for the Super Admin.
- **Assistant API:** requests to the smart assistant run in their own API process (same Django code, separate container), so waiting for the AI layer never blocks the main API. It answers fewer questions at once than it has workers.
- **Cross-store dashboard:** owned by RPT. It asks for each store's figures separately, with that store's context. Owner only.
- **No overengineering:** no microservices and no extra infrastructure (for example, a message broker) unless the team decides so. The outbox uses only PostgreSQL and Celery.

## Tech Stack

Decided with the team (2026-12-13). Do not add or swap major libraries without asking the team (with options).

| Area | Choice |
|---|---|
| Repo | **Monorepo**: `backend/`, `frontend/`, `ai/`, `docs/` |
| Backend | **Python + Django**, **Django REST Framework** |
| Auth | **Django Auth** (users, roles, fine-grained permissions, 2FA, invitations, lockout) |
| Database | **PostgreSQL on Supabase**, single DB, `store_id` on every tenant table + **RLS** policies. Exception: shared product, supplier and category definitions carry `owner_id` |
| Supabase extras | **Storage** only (uploaded import files, exported reports, trained forecast models), one folder per store, reached only through the server. No Supabase Auth or Realtime |
| Background jobs | **Celery + Redis** (training, imports, recurring expenses, alerts, large reports). Redis is also the cache |
| Forecasting | **LightGBM** as the main model, compared with **Moving Average** and **Seasonal Naive** baselines via backtesting. No deep learning unless experiments prove a need |
| Smart assistant | **Ollama** to start, behind an independent **AI Service Layer** so it can move to **vLLM** later. Model chosen by testing on Hebrew, Arabic and English. Dev hardware: Apple Silicon Mac |
| Frontend | **React + TypeScript**, built with **Vite** (SPA) |
| UI | **MUI** (RTL), **MUI X Charts** |
| i18n / data | **react-i18next**, **TanStack Query** |
| Barcode | **ZXing** and **html5-qrcode**: try both on real devices, then choose |
| Reports export | Backend: **WeasyPrint** (PDF, RTL) + **openpyxl** (Excel), heavy ones via Celery |
| Python deps | **uv** (lock file) |
| Code quality | **Ruff + mypy** (Python), **Import Linter** (module boundaries), **ESLint + Prettier** (TS), run in pre-commit and CI |
| Testing | **pytest** (backend + AI), **Vitest** (React), **Playwright** (E2E), **Locust** (load) |
| CI | **GitHub Actions** (free plan). No merge unless all checks pass |
| Run / deploy | **Docker Compose** locally (Django, Assistant API, Celery, Redis, Ollama, frontend), cloud-ready with the same setup |

### Critical implementation rules
- **RLS with Django:** Django must connect with a **dedicated, limited DB role**, never `postgres` or the service role (they bypass RLS). On every request, set the current store in the DB session (for example, `SET LOCAL app.current_store_id`), and make RLS policies filter on it. Isolation is enforced in **both** app code and the database.
  - `SET LOCAL` ends with its transaction: background jobs set the store again at the start of **every transaction**, not once per job. The kernel does this in one place.
  - Requests without a store (own account, list of my stores) use `app.current_user_id` and read only the user's own rows.
- **Performance matters, without trading away security:**
  - index `store_id` (and common filters);
  - optimize queries and avoid N+1;
  - paginate and batch-load;
  - cache with Redis;
  - run heavy work (imports, training, big reports) in Celery;
  - performance and security are load-tested.
- **Architecture checks:** **Import Linter** checks imports between modules (layers, forbidden imports). **pytest** checks what it cannot see: foreign-key direction, store isolation, security and integration. Do not test the same rule in both.
- **AI isolation:** the AI Service Layer runs on separate resources. Load on the assistant must never slow down the rest of the system. It handles concurrent requests, respects tenant isolation, and is load-tested.

## Domain Notes

- Currency: ILS (₪) only.
- UI is trilingual: Hebrew, Arabic (RTL) and English (LTR). No hard-coded UI strings; use i18n from day one, and layouts must support RTL.
- Inventory is tracked **per batch** with expiry dates. Stock moves **FEFO**. COGS uses **Moving Weighted Average Cost**. Keep the two concerns separate.
- **Opening stock count is mandatory** before inventory management starts. Sales from before the inventory start time are never deducted from stock. Stores that import daily totals set the opening count as before opening or after closing; an exact time needs transactions with times.
- **Regular counts** are allowed at any time. With daily totals, the count difference is matched with that day's sales, so units are never deducted twice; only the unexplained part is a shortage. Several counts of a product in one day share that day's sales in time order, and each one starts from the previous count plus the movements between them.
- **Batches of a count difference** are settled automatically: missing units leave by FEFO / FIFO; extra units go to the matching batch if it is known, otherwise to a separate correction quantity without an invented expiry date. A permitted user can change the division between batches and the expiry dates later.
- **Negative stock:** add the missing units as a correction movement, then deduct the full sale. Never a fake receipt, expiry date, expense or supplier debt. Cost is estimated until the owner confirms it. The correction alone never changes the availability state and never forces a count.
- **Goods receipts** always have a supplier, manual or imported.
- **Store transfers** always keep the origin of the goods (original supplier, purchase cost, receipt date, expiry date), also when the target store does not work with that supplier. Origin is separate from returnability, which depends on the returns policy of the store that holds the goods.
- **Manual adjustments** outside a count need a reason: theft or missing units are a loss (RET); an entry error does not change the profit.
- **Units found again** (count, or manual adjustment with the reason "found") cancel earlier shortages of the same product (count, theft or missing), oldest first, up to their quantity. The recovery is recorded on the day they were found, linked to the original loss, at the original loss value, and never twice. It never changes the original record. Anything beyond is information only. Never count the same units as a loss and as COGS.
  - Units added because of an **entry error** cancel an earlier shortage only when a permitted user confirms it and links them to the original shortage record. Otherwise the stock is corrected and the loss stays.
- **Goods sent back to a supplier:** keep three amounts apart, each actual / estimated / unknown: original purchase cost, compensation, and net loss (cost − compensation). Never use the current price or the last order's price.
  - Purchase cost: the known batch → possible batches (product + supplier + expiry) that the user can choose from → their average weighted by **received** quantity (estimated) → unknown, naming what is missing.
  - Compensation is estimated from the policy until a user records what the supplier really gave. It replaces the estimate on the same return. An unknown return window or policy never blocks recording a return, and never means that the supplier accepts it.
  - An estimated purchase cost or compensation makes the result estimated; an unknown one makes it incomplete.
  - Stock still leaves at the moving average cost. FIN shows the gap to the original cost as a separate line (cost method difference), so the profit stays exact.
- **Restocked customer returns** go to the batch the employee chose, otherwise to a separate quantity without an invented expiry date.
- **Quantities on the way:** approving a purchase recommendation is not an order. Only the owner's separate confirmation puts a quantity on the way. Partial receipts leave the rest on the way. A late supplier creates an alert, never an automatic cancellation.
- **Availability** is available / out of stock / unknown. Give a state only when the data proves it.
- **Changes to past sales or stock** (including a corrected purchase cost of a past receipt): replay the affected products from that day in INV. Recorded facts (receipts, counts, adjustments, transfers, losses) never change; calculated values (batch allocation, average cost, COGS, automatic corrections) are replaced, and the old ones are kept as history.
- **Three different prices:** last actual purchase price (from goods receipts), current purchase price (used for purchase calculations, editable by the owner), and selling price (from the POS). Never mix them.
- Quantities can be decimal (weighted items). Never assume integer quantities.
- Money: never use floating point for amounts. Store the VAT rate used on every transaction (rates change over time). Profit is always computed excluding VAT.
- **VAT of a sale:** actual POS data first, then the exemption of the store or product, then the rate of the sale date. It is saved on the row. Showing sales with or without VAT is a display choice, and never changes the profit.
- **Incomplete data:** always calculate with what is available, and list every detectable missing item by name. Never show an unknown value as zero. Distinguish zero, unknown and estimated. Same rule in reports, the assistant and every financial screen.
- **Profit names:** incomplete → «الربح حسب البيانات المتوفرة»; estimated costs → «الربح التقديري»; complete → «صافي الربح». If both apply, state both.
- **Single source of truth:** SAL owns revenue and refunds, INV owns cost and stock, RET owns losses, EMP owns labor cost per employee, and only FIN calculates profit.
- **Customer refunds** reduce revenue once. The cost of returned goods is counted once: back to stock, or as a loss. If a replaced file no longer has the refund of a decided return, never change the return automatically: alert the owner, show the financial effect and let them review it.
- **Frozen store:** the owner can only view and export. No changes, no employee access, and its automatic jobs stop.
- The Super Admin has **no access** to store business data, except temporary, owner-approved and audit-logged support access.
- The system may **suggest** (thresholds, classifications, targets, recommendations), but never overrides a user's manual value without approval.
- The smart assistant runs actions only after explicit user confirmation, and only within the user's permissions.
- Security and privacy are by design. See intent.md §7.1.
- **Forecasts are refreshed** after every successful sales import with the same trained model; training stays monthly, then dynamic.
- **Report files:** large reports run in the background. The owner can download every file of their stores; an employee only files whose every section they may view, whoever asked for them. Files that compare stores are for the owner only. Store and permissions are checked at every download, and only the generated file is deleted after 7 days, never the request record or the original data.
- Core functions must never depend on an AI model being ready. When data is insufficient, fall back to rules and calculations and state the uncertainty; never show unsupported forecasts.
- Data import: CSV/Excel now. Keep the import layer behind an adapter interface so a POS API adapter can be added later without changing sales or inventory logic. The owner chooses per store: daily files (now) or direct sales (later). Both use the same inventory engine.
- **Sales import:** batches of full business days, in date order per store; one transaction per batch (sales + stock); stop at the first failed batch; 3 automatic retries with backoff for temporary errors only. Unique source keys in the database prevent duplicates.
- Dev and test data comes from public datasets plus synthetic data. Keep generators reproducible (seeded).
- **Labor cost, not payroll:** recorded per employee (EMP) or as one total in the store's expenses (FIN), and never counted twice for the same period. Never store employee ID numbers or bank details.
- **Period costs** (labor, rent and similar) are spread evenly over the calendar days of their period in shorter reports, and the report says so.

## Workflow

- **Git:** one **branch per feature**, merged through a pull request. Never commit directly to `main`.
- **The user makes all commits.** Claude never runs `git commit` or `git push`, and never opens PRs. When work is ready, tell the user which files changed and suggest a commit message.
- **Testing: everything must be tested.** Every feature ships with tests. Pay special attention to:
  - tenant isolation and permission checks,
  - financial calculations, incomplete data, VAT exemptions and labor cost (no double counting),
  - recovered shortages (never twice, never from an entry error without a confirmed link), store transfers that keep the origin of the goods, and goods sent back to a supplier: known, possible and unknown batches, estimated and actual compensation,
  - report downloads: owner, employee with a missing section, another store,
  - quantities on the way (partial and late deliveries),
  - forecasting (including stock-out days) and recommendation logic,
  - import and parsing, batch rollback and duplicate prevention,
  - recalculation after changes to past days, count matching (several counts a day) and automatic stock corrections,
  - concurrent stock operations (a receipt or count during a recalculation, two corrections of the same day, no deadlocks),
  - event delivery (crash after saving, retries, the same event twice).
- Do not mark a task done until its tests pass. Report failures honestly.

## Documentation

- Keep intent.md in sync when the user approves a scope change.
- Update this file when tech-stack or workflow decisions are made.
