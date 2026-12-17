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
            BEAT["Scheduler<br/>Celery Beat"]
            RD[("Redis<br/>queue + cache")]
            WK["Worker<br/>Celery: imports, reports,<br/>recurring expenses, alerts,<br/>periodic checks, event delivery,<br/>recommendations"]
            ML["ML worker<br/>Celery: forecast training<br/>& inference"]
            subgraph AIRES["Separate resources"]
                AIS["AI Service Layer"]
                OL["Ollama<br/>local LLM (vLLM later)"]
            end
        end
    end

    subgraph SB["Supabase (managed cloud)"]
        PG[("PostgreSQL<br/>RLS · limited DB role")]
        STG[("Storage<br/>import files · exported reports")]
    end

    MAIL["Email provider<br/>(invitations, password recovery)<br/>provider not decided yet"]

    subgraph CI["GitHub"]
        GHA["GitHub Actions<br/>lint · type check<br/>module boundaries · tests<br/>no merge unless all checks pass"]
    end

    BR -->|HTTPS| FE
    BR -->|"HTTPS · REST / JSON"| API
    API --> RD
    BEAT --> RD
    RD --> WK
    RD --> ML
    API --> AIS
    AIS --> OL
    AIS -->|"data only through the API<br/>(store-scoped, permission-checked)"| API
    API --> PG
    WK --> PG
    ML --> PG
    API --> STG
    WK --> STG
    API --> MAIL
```

## Notes

- **One application:** the API, the worker and the ML worker are built from the same Django project (Modular Monolith) and deployed together.
- **One Compose setup** runs locally now. The same setup moves to the cloud later. The cloud provider is an open question (intent.md §10).
- **The AI Service Layer and Ollama get their own resources**, so load on the assistant never slows down the API or the workers.
- **Supabase** hosts the database and file storage only. Supabase Auth and Realtime are not used.
- **Backups:** regular backups with tested restore are required (intent.md §7.1). How they are done depends on the hosting decision.
