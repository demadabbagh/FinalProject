# CLAUDE.md

Guidance for Claude when working in this repository.

## Project

Smart multi-tenant **web app** for supermarket management and decision support (final-year software engineering project). Read **[intent.md](intent.md)** before any task. It is the source of truth for scope and requirements.

## Golden Rules

1. **Stay in scope.** Implement only what intent.md describes. If something is missing, unclear or would add scope, **stop and ask** before building it.
2. **Never assume, always ask with options (mandatory).** Any decision related to the project idea, requirements, scope or behavior that is not already settled in intent.md **must** be asked to the team as a **multiple-choice question** (use AskUserQuestion) before acting. Never decide it on your own, never "fill the gap", and never pick a default silently. This keeps the work from drifting away from the core idea. After the team answers, update intent.md.
3. **Not a POS.** Never add cashier, checkout or discount-application features.
4. **Tenant isolation is non-negotiable.** Every query, API endpoint, report, export, ML model and assistant answer must be scoped to the current store, and checked against the user's permissions. No cross-store data leaks, ever.
5. **Deny by default.** Access requires (a) the service to be enabled for the store by the Super Admin, and (b) an explicit permission for the user (View / Add / Edit / Delete).
6. **Audit important actions.** Record who, what, when, and before/after values for create/update/delete, permission changes, imports, service activation and stock adjustments.
7. **One ML model per store.** Never train on pooled data from multiple stores.

## Communication

- Talk with the user in **Arabic (Levantine)**. Code, comments, commit messages and project docs are in **English**.

## Tech Stack

Decided with the team (2026-12-13). Do not add or swap major libraries without asking the team (with options).

| Area | Choice |
|---|---|
| Repo | **Monorepo**: `backend/`, `frontend/`, `ai/`, `docs/` |
| Backend | **Python + Django**, **Django REST Framework** |
| Auth | **Django Auth** (users, roles, fine-grained permissions, 2FA, invitations, lockout) |
| Database | **PostgreSQL on Supabase**, single DB, `store_id` on every tenant table + **RLS** policies |
| Supabase extras | **Storage** only (uploaded import files, exported reports). No Supabase Auth or Realtime |
| Background jobs | **Celery + Redis** (training, imports, recurring expenses, alerts, large reports). Redis is also the cache |
| Forecasting | **LightGBM** as the main model, compared with **Moving Average** and **Seasonal Naive** baselines via backtesting. No deep learning unless experiments prove a need |
| Smart assistant | **Ollama** to start, behind an independent **AI Service Layer** so it can move to **vLLM** later. Model chosen by testing on Hebrew, Arabic and English. Dev hardware: Apple Silicon Mac |
| Frontend | **React + TypeScript**, built with **Vite** (SPA) |
| UI | **MUI** (RTL), **MUI X Charts** |
| i18n / data | **react-i18next**, **TanStack Query** |
| Barcode | **ZXing** and **html5-qrcode**: try both on real devices, then choose |
| Reports export | Backend: **WeasyPrint** (PDF, RTL) + **openpyxl** (Excel), heavy ones via Celery |
| Python deps | **uv** (lock file) |
| Code quality | **Ruff + mypy** (Python), **ESLint + Prettier** (TS), run in pre-commit and CI |
| Testing | **pytest** (backend + AI), **Vitest** (React), **Playwright** (E2E), **Locust** (load) |
| CI | **GitHub Actions** (free plan). No merge unless all checks pass |
| Run / deploy | **Docker Compose** locally (Django, Celery, Redis, Ollama, frontend), cloud-ready with the same setup |

### Critical implementation rules
- **RLS with Django:** Django must connect with a **dedicated, limited DB role**, never `postgres` or the service role (they bypass RLS). On every request, set the current store in the DB session (for example, `SET LOCAL app.current_store_id`), and make RLS policies filter on it. Isolation is enforced in **both** app code and the database.
- **Performance matters, without trading away security:**
  - index `store_id` (and common filters);
  - optimize queries and avoid N+1;
  - paginate and batch-load;
  - cache with Redis;
  - run heavy work (imports, training, big reports) in Celery;
  - performance and security are load-tested.
- **AI isolation:** the AI Service Layer runs on separate resources. Load on the assistant must never slow down the rest of the system. It handles concurrent requests, respects tenant isolation, and is load-tested.

## Domain Notes

- Currency: ILS (₪) only.
- UI is trilingual: Hebrew, Arabic (RTL) and English (LTR). No hard-coded UI strings; use i18n from day one, and layouts must support RTL.
- Inventory is tracked **per batch** with expiry dates. Stock moves **FEFO**. COGS uses **Moving Weighted Average Cost**. Keep the two concerns separate.
- Quantities can be decimal (weighted items). Never assume integer quantities.
- Money: never use floating point for amounts. Store the VAT rate used on every transaction (rates change over time). Profit is always computed excluding VAT.
- The Super Admin has **no access** to store business data, except temporary, owner-approved and audit-logged support access.
- The system may **suggest** (thresholds, classifications, targets, recommendations), but never overrides a user's manual value without approval.
- The smart assistant runs actions only after explicit user confirmation, and only within the user's permissions.
- Security and privacy are by design. See intent.md §7.1.
- Core functions must never depend on an AI model being ready. When data is insufficient, fall back to rules and calculations and state the uncertainty; never show unsupported forecasts.
- Data import: CSV/Excel now. Keep the import layer behind an interface so a POS API adapter can be added later.
- Dev and test data comes from public datasets plus synthetic data. Keep generators reproducible (seeded).
- Payroll includes Israeli statutory deductions. Do not invent rules; flag anything unverified.

## Workflow

- **Git:** one **branch per feature**, merged through a pull request. Never commit directly to `main`.
- **The user makes all commits.** Claude never runs `git commit` or `git push`, and never opens PRs. When work is ready, tell the user which files changed and suggest a commit message.
- **Testing: everything must be tested.** Every feature ships with tests. Pay special attention to:
  - tenant isolation and permission checks,
  - financial and payroll calculations,
  - forecasting and recommendation logic,
  - import and parsing.
- Do not mark a task done until its tests pass. Report failures honestly.

## Documentation

- Keep intent.md in sync when the user approves a scope change.
- Update this file when tech-stack or workflow decisions are made.
