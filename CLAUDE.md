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
| Development database | **Local PostgreSQL in Docker** for each developer, with the same roles and RLS. Supabase is the shared environment for joint tests and demos, and the final system |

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

Decided with the team (2026-12-30). The team has two people. Work is split **by task**: each one takes the next free issue.

### Phases
Work goes phase by phase. Each phase is a GitHub **milestone**, includes backend, screens and tests, and ends with a demo and a tag on `main`. Do not start a new phase before the team closes the current one.

| Phase | Content |
|---|---|
| 0. Foundation | Project structure, Docker, CI, module boundaries, KRN |
| 1. Users, permissions and stores | PLT, app shell in three languages, base of the alerts (ALR) |
| 2. Products and suppliers | MD |
| 3. Sales, import and inventory | SAL, PRM, IMP, INV, data generator |
| 4. Returns, employees, finance and reports | RET, EMP, FIN, RPT |
| 5. Forecasting, purchasing and recommendations | FCS, PUR, TGT, REC, simulation |
| 6. Smart assistant and alerts | AST, AI Service Layer, the rest of ALR |
| 7. Quality, documents and delivery | Load and security tests, deployment, simulator demo screen, academic documents |

- **Alerts:** the base is built in phase 1, and every phase adds its own alert types.
- **Simulator:** data generator in phase 3, simulation in phase 5, demo screen in phase 7.

### Issues and board (mandatory)
Every piece of work has a GitHub issue. The [board](https://github.com/users/Alishabany565/projects/2) shows its status: **To do → In progress → In review → Done** (In review means that the PR is open and waits for the CI checks). The assignee is the person who works on it. Do all of this without being reminded:

1. **Before starting:** run `scripts/issue.sh list` to see who works on what. Never take an issue that belongs to the other team member.
2. **When starting an issue, first of all:** run `scripts/issue.sh start <number>`, before the plan and before any file changes. It sets In progress and the assignee. If it warns about an unfinished dependency, tell the user before going on.
3. **Plan, approval, code:** read the issue and its references, show the user a short plan (what, which files, open decisions as options), and write code only after the user approves it.
4. **Before saying it is ready:** go over every "Done when" point. Tick it in the issue only if it was really checked, and say honestly what is still open.
5. **When the user opened the PR:** run `scripts/issue.sh review <number>`. The PR text has `Closes #<number>`, or `Part of #<number>` while it has open sub-issues.
6. **After the merge** the issue closes by itself, and the next `start` or `list` moves it to Done.
7. **If work stops:** run `scripts/issue.sh todo <number>` and write in the issue what is done and what is left.

**Sub-issues.** When work on an issue shows something that was not planned:
- **Needed to finish this issue** → a **sub-issue** of it. Show it to the user, create it, then run `scripts/issue.sh sub <parent> <number>`. Title: `[<parent id>.<n>] Name`, for example `[P3-05.1] Lock order for transfers`. It has its own status, assignee, branch and PR.
- **Useful, but this issue can be finished without it** → a normal new issue in the right phase.
- **Not in intent.md** → stop and ask the team first (Golden Rule 1).
- **A parent closes only after all its sub-issues are closed.** While one is open, the parent's PR says `Part of #<number>` and not `Closes`. If the parent is closed too early, the workflow `keep-parent-open.yml` opens it again.
- When the last sub-issue closes, go over the "Done when" points of the parent again. Closing it is then done by its own PR, or by the user if nothing is left to change.

New issues:
- Written in **English**, with the sections of [.github/ISSUE_TEMPLATE/task.md](.github/ISSUE_TEMPLATE/task.md): what we are building, scope, done when, depends on, references.
- Title: `[P<phase>-<number>] Name`, with the next free number of the phase. Never reuse or change a number. Bugs: `[BUG] Name`.
- One `type:` label (setup, feature, security, test, research, docs, release, bug), the `module:` / `area:` labels, and the milestone.
- Show a new issue to the user before creating it, then put it on the board with `scripts/issue.sh add <number>`.
- The repository is **public**: no secrets, personal details or real store data in issues.

### Code
- **Git:** one short **branch per issue** from `main`, named `<type>/<id>-<short-name>` (for example `feature/P3-05-inventory-engine`), merged through a pull request. Never commit directly to `main`.
- **Merging a PR:** its author checks it and merges it. No approval of the other team member is needed. Before the user merges, Claude reports these three points, with the real results:
  1. **Tests:** all checks pass (in CI, or locally until P0-05 is done). Never weaken, skip or delete a test to make them pass.
  2. **Conflicts:** the branch is up to date with `main`, has no conflicts, and the tests pass on the combined code.
  3. **Nothing approved has changed:** decisions in intent.md, and features, APIs and tests that are already on `main`, work as before. If the PR changes one of them, name it and get the user's approval first.
- **The user makes all commits.** Claude never runs `git commit` or `git push`, and never opens PRs. When work is ready, tell the user which files changed and suggest a branch name and a commit message. Creating issues and changing their status is allowed, as described above.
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
