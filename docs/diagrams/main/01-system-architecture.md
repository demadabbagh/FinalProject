# System Architecture

The full picture: who uses the system, the main runtime components, and how they talk to each other.
Source of truth: [intent.md](../../../intent.md) and the Tech Stack section of [CLAUDE.md](../../../CLAUDE.md).

```mermaid
%% render-size: 3600
%%{init: {"flowchart": {"wrappingWidth": 320}}}%%
flowchart LR
    %% ---------- Actors ----------
    subgraph Actors["Users"]
        SA(["Super Admin"])
        OW(["Store Owner"])
        EM(["Employee"])
    end

    POSF[/"POS export files<br/>(CSV / Excel)"/]
    POSAPI[/"POS API<br/>(future)"/]

    %% ---------- Client ----------
    subgraph Client["Browser (desktop & mobile, responsive)"]
        SPA["React + TypeScript SPA (Vite)<br/>MUI · MUI X Charts<br/>react-i18next (HE / AR RTL · EN LTR)<br/>TanStack Query<br/>Camera barcode scanner"]
    end

    %% ---------- Server (Docker Compose) ----------
    subgraph Compose["Docker Compose (local now, cloud-ready)"]
        direction TB
        API["Django + DRF API<br/>Modular Monolith, 17 modules<br/>Auth (Django Auth + 2FA)<br/>Permission checks<br/>Tenant context (store_id)<br/>Audit logging"]
        REDIS[("Redis<br/>queue + cache")]
        BEAT["Celery Beat<br/>scheduler"]
        WORK["Celery workers<br/>imports (in batches) · reports (PDF / Excel)<br/>recurring expenses · alerts & periodic checks<br/>event delivery (outbox)<br/>recommendations"]
        MLW["Celery ML worker<br/>forecast training & inference<br/>(LightGBM + baselines)<br/>one model per store"]
        SIM["Simulator (separate tool)<br/>generated data, demo stores only"]
        AISL["AI Service Layer<br/>(separate resources)"]
        LLM["Ollama<br/>local LLM<br/>(vLLM later)"]
    end

    %% ---------- Supabase ----------
    subgraph Supa["Supabase (cloud)"]
        DB[("PostgreSQL<br/>single DB · store_id on every tenant table<br/>Row-Level Security")]
        ST[("Supabase Storage<br/>import files · exported reports")]
    end

    MAIL["Email<br/>(invitations & password recovery only)"]

    %% ---------- Flows ----------
    SA & OW & EM -->|HTTPS| SPA
    POSF -.->|uploaded by user| SPA
    SPA -->|"REST / JSON (HTTPS)"| API
    POSAPI -.->|future integration| API

    API -->|limited DB role + RLS| DB
    API --> ST
    API -->|enqueue jobs| REDIS
    API -->|cache| REDIS
    BEAT -->|scheduled jobs| REDIS
    REDIS --> WORK
    REDIS --> MLW
    WORK -->|limited DB role + RLS| DB
    WORK --> ST
    MLW -->|"limited DB role + RLS<br/>read history / write forecasts"| DB
    API -->|assistant requests| AISL
    AISL --> LLM
    AISL -->|"store-scoped, permission-checked data access"| API
    API -->|"demo screen (Super Admin)"| SIM
    SIM -->|"public interfaces of the modules"| API
    API --> MAIL
```

## Notes

- **Modular Monolith:** the API and the Celery workers run the same Django project, divided into 17 modules. Their dependencies are in [11-module-dependencies.md](11-module-dependencies.md).
- **Not a POS.** Sales come from POS export files now, imported at the end of each business day. A POS API adapter can be added later behind the same import layer, with the same validation, duplicate checks, sales recording and stock update.
- **Tenant isolation is enforced twice:**
  - in Django (tenant context and permission checks on every request);
  - in PostgreSQL (RLS policies on `store_id`).

  See [05-security-overview.md](05-security-overview.md).
- **Heavy work runs in the background** (Celery), so the API stays fast. This covers imports, training, large reports, recurring expenses, alerts and recommendations. Celery Beat starts the scheduled jobs, including the periodic checks behind time-based alerts (for example, near expiry).
- **Events between modules are stored in PostgreSQL before they are sent** (Transactional Outbox). Redis only carries the work. If Redis or a worker fails, Celery Beat finds the undelivered events and sends them again. See [13-reliable-events.md](13-reliable-events.md).
- Where each part runs is shown in [02-deployment.md](02-deployment.md).
- **The AI Service Layer runs on separate resources.** Load on the assistant must not slow down the rest of the system. It reads data only through store-scoped, permission-checked access.
- **The simulator is not one of the 17 modules.** It generates data, runs a demo store with and without recommendations, and compares the results (intent.md §2.4). It uses the same public interfaces as everyone else, and works only on demo stores.
- **Email** is used only for invitations and password recovery. Alerts are in-app only.
