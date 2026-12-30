# Deployment

Where each part of the system runs. The [system architecture](01-system-architecture.md) shows what the parts do; this diagram shows where they are deployed.
Source: the Tech Stack section of [CLAUDE.md](../../../CLAUDE.md) and [intent.md §10](../../../intent.md).

```mermaid
flowchart TB
    subgraph Devices["User devices"]
        BR["Browser<br/>desktop & mobile"]
    end

    subgraph Host["Server host: local machine now · cloud provider not decided yet"]
        subgraph DC["Docker Compose"]
            FE["Frontend<br/>React SPA (Vite build)"]
            API["API<br/>Django + DRF"]
            AAPI["Assistant API<br/>same Django image,<br/>own container"]
            SIM["Simulator<br/>separate tool,<br/>demo stores only"]
            BEAT["Scheduler<br/>Celery Beat"]
            RD[("Redis<br/>queue + cache")]
            WK["Worker<br/>Celery: imports, reports,<br/>recurring expenses, alerts,<br/>periodic checks, event delivery,<br/>recommendations, file clean-up"]
            ML["ML worker<br/>Celery: forecast training<br/>& refresh"]
            subgraph AIRES["Separate resources"]
                AIS["AI Service Layer"]
                OL["Ollama<br/>local LLM (vLLM later)"]
            end
        end
    end

    subgraph SB["Supabase (managed cloud)"]
        PG[("PostgreSQL<br/>RLS · limited DB role")]
        STG[("Storage<br/>one folder per store:<br/>import files · exported reports<br/>trained models")]
    end

    MAIL["Email provider<br/>(invitations, password recovery)<br/>provider not decided yet"]

    subgraph CI["GitHub"]
        GHA["GitHub Actions<br/>lint · type check<br/>module boundaries · tests<br/>no merge unless all checks pass"]
    end

    BR -->|HTTPS| FE
    BR -->|"HTTPS · REST / JSON"| API
    BR -->|"HTTPS · assistant requests"| AAPI
    API --> RD
    AAPI --> RD
    BEAT --> RD
    RD --> WK
    RD --> ML
    AAPI --> AIS
    AIS --> OL
    AIS -->|"data only through<br/>the Assistant API<br/>(store-scoped,<br/>permission-checked)"| AAPI
    API -->|"demo screen"| SIM
    SIM -->|"public interfaces"| API
    API --> PG
    AAPI --> PG
    WK --> PG
    ML --> PG
    API --> STG
    WK --> STG
    ML -->|"trained models"| STG
    API --> MAIL
```

## Notes

- **One application:** the API, the Assistant API, the worker and the ML worker are built from the same Django project (Modular Monolith) and deployed together.
- **One Compose setup** runs locally now. The same setup moves to the cloud later. The cloud provider is an open question (intent.md §10).
- **The Assistant API has its own container, and the AI Service Layer and Ollama get their own resources**, so load on the assistant never slows down the API or the workers. The Assistant API answers fewer questions at the same time than it has workers, so a data request of the AI layer always finds a free one.
- **The simulator** is a separate tool in its own backend folder, not one of the 17 modules. It is started from the Super Admin's demo screen, and works only on demo stores.
- **Supabase** hosts the database and file storage only. Supabase Auth and Realtime are not used.
- **Development:** each developer runs their own PostgreSQL in Docker Compose, with the same roles and RLS policies. Supabase is the shared environment for joint tests and demos, and the final system. The diagram shows the shared and final setup.
- **Backups:** regular backups with tested restore are required (intent.md §7.1). How they are done depends on the hosting decision.
