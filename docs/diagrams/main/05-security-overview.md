# Security & Multi-Tenancy

How every request is protected, and how store data is kept isolated.
Source: [intent.md §3, §7.1](../../../intent.md) and [CLAUDE.md](../../../CLAUDE.md).

## 1. Request protection layers

Every API request passes all of these layers, in order. Failing any layer stops the request.

```mermaid
flowchart TB
    R(["Incoming request"]) --> TLS["1. HTTPS / TLS<br/>encryption in transit"]
    TLS --> AUTH{"2. Authenticated?<br/>valid session"}
    AUTH -- no --> D401(["401 Unauthorized"])
    AUTH -- yes --> TFA{"User enabled 2FA<br/>and has not completed it<br/>in this session?"}
    TFA -- yes --> D2FA(["Ask for 2FA code"])
    TFA -- no --> ROLE{"3. Role?"}

    ROLE -- "Super Admin" --> SAQ{"Platform endpoint?<br/>(stores, health,<br/>reference data, demo stores)"}
    SAQ -- yes --> OKSA["Allowed<br/>(no store business data)"]
    SAQ -- "no: store data" --> GRANT{"Active support-access grant<br/>approved by the owner,<br/>not expired, not revoked,<br/>and within its scope?"}
    GRANT -- no --> D403A(["403 Forbidden"])
    GRANT -- yes --> SALOG["Audit-log this support access<br/>(every access, always)"]
    SALOG --> CTX

    ROLE -- "Owner / Employee" --> MEMBER{"4. Belongs to the<br/>requested store?"}
    MEMBER -- no --> D403B(["403 Forbidden"])
    MEMBER -- yes --> FRZ{"Store frozen?"}
    FRZ -- yes --> FRO{"Owner, and only<br/>view or export?"}
    FRO -- no --> D403F(["403 Forbidden<br/>(store is frozen)"])
    FRO -- yes --> CTX
    FRZ -- no --> PERM{"5. Owner?<br/>or employee with explicit<br/>View / Add / Edit / Delete<br/>permission for this function?"}
    PERM -- no --> D403D(["403 Forbidden<br/>(deny by default)"])
    PERM -- yes --> CTX["6. Set tenant context<br/>SET LOCAL app.current_store_id"]

    CTX --> RLS["7. PostgreSQL RLS<br/>rows filtered by store_id<br/>(limited DB role, never postgres / service role)"]
    RLS --> ACT["Execute action"]
    ACT --> AUD{"Important operation?"}
    AUD -- yes --> LOG["8. Write audit log<br/>who · what · when · before · after"]
    AUD -- no --> RESP(["Response"])
    LOG --> RESP
```

> **How layers 4 to 7 run in the database:** the transaction starts with `SET LOCAL app.current_store_id` for the store in the request. So the membership and permission checks (layers 4 and 5) already read only that store's rows through RLS. If a check fails, the transaction is rolled back. Background workers (imports, reports, training, scheduled jobs) set the same store context at the start of every job.

> **Frozen store:** the owner can only view and export, and employees have no access. Scheduled jobs skip the store. A support access grant to a frozen store is also view only.

> **No activation layer:** all services are always on for every store. The permission check asks the Module Registry in the code (`is_enabled`), which always returns true for now. Adding activation later would change only that function.

> **Calls between modules** stay inside the same transaction and the same store context, so RLS also applies when one module asks another for data. The module that owns the data checks the permission.

> **Stored events** ([13](13-reliable-events.md)) carry `store_id` and are protected by the same RLS. They hold ids and dates only, never business values, and each one is handled with the context of its own store. The Super Admin sees only technical information about deliveries that failed.

## 2. Data isolation model

```mermaid
flowchart LR
    subgraph OwnerA["Owner A"]
        S1["Store 1"]
        S2["Store 2"]
    end
    subgraph OwnerB["Owner B"]
        S3["Store 3"]
    end

    subgraph DB["PostgreSQL (single database)"]
        T1["Tenant rows store_id = 1"]
        T2["Tenant rows store_id = 2"]
        T3["Tenant rows store_id = 3"]
        DEF["Shared definitions, owner A<br/>(products, suppliers, categories)"]
        REF["Central reference data<br/>(catalog, classification lists,<br/>holiday calendar, VAT rates),<br/>read-only to stores"]
    end

    subgraph Models["AI models (per store)"]
        M1["Model store 1"]
        M2["Model store 2"]
        M3["Model store 3"]
    end

    S1 --> T1 --> M1
    S2 --> T2 --> M2
    S3 --> T3 --> M3
    S1 & S2 -.->|only definitions linked to the store| DEF
    S1 & S2 & S3 -.->|read| REF

    S1 <-.->|"cross-store dashboard (read, same owner only)<br/>stock transfers"| S2
    S2 x--x|"never"| S3
```

- Stock, sales, prices and AI models are **always per store**.
- An owner can compare and aggregate **only their own stores**. The cross-store dashboard belongs to RPT: it reads each store separately, with that store's own context, and only then puts the results side by side.
- **Demo stores** hold generated data only, so the Super Admin may see them. The simulator refuses to run on any other store.
- **Shared definitions:** the basic definitions of products, suppliers and categories are shared between the stores of one owner. Their rows carry `owner_id` instead of `store_id`.
  - RLS lets a session see them only for the owner of the current store. An employee sees only definitions **linked to their store**.
  - They hold no commercial data. Prices, supply terms, stock and sales are in per-store tables.
  - An employee never learns from them which other stores sell a product.
  - **Editing them is for the owner only by default.** An employee needs a special permission, separate from the permission to edit their store's data. Every edit is audit-logged.
- Data is **never pooled** across stores for AI training.

## 3. Super Admin support access

```mermaid
stateDiagram-v2
    [*] --> Requested: Super Admin requests access<br/>(scope + reason), owner notified in-app
    Requested --> Rejected: Owner rejects
    Requested --> Active: Owner approves
    Active --> Revoked: Owner revokes early
    Active --> Expired: Time limit reached
    Rejected --> [*]
    Revoked --> [*]
    Expired --> [*]

    note right of Active
        Temporary and limited to the approved scope.
        Every access is audit-logged.
    end note
```

## 4. Other security controls

| Control | Where |
|---|---|
| Password hashing | Django Auth |
| Password recovery | Email link with a one-time, expiring token. Same response whether or not the email exists. All sessions are invalidated after the reset |
| Two-factor authentication (2FA) | Django Auth. Optional: each user chooses to enable it |
| Session management and protection | Django sessions (secure cookies) |
| Repeated login attempts | Rate limiting / lockout. Failed passwords **and** failed 2FA codes both count. The counter resets only after a fully successful login |
| Encryption in transit | HTTPS / TLS everywhere |
| Encryption at rest of sensitive data | Employee costs. The employee's ID number and bank details are not stored at all |
| Server-side permission enforcement | Django (layers 4–5 above) |
| Database-level isolation | PostgreSQL RLS (layer 7) |
| AI isolation | Per-store models, plus an assistant limited to the user's permissions |
| Backups | Regular backups, with tested restore |
| Audit log | All important operations (layer 8) |
