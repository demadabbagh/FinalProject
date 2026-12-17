# Sequence: Smart assistant question & confirmed action

Related: UC-11, FR-AST-01 to FR-AST-05, NFR-PRF-04. Actor: the owner or a permitted employee; the assistant can never read or do more than that user.

```mermaid
sequenceDiagram
    autonumber
    actor U as Owner / permitted employee
    participant FE as React SPA
    participant API as Django API
    participant AI as AI Service Layer (separate resources)
    participant LLM as Ollama (local LLM)
    participant DB as PostgreSQL (RLS)

    U->>FE: "What were my top products last week?" (he / ar / en)
    FE->>API: POST /api/stores/7/assistant/messages
    API->>API: Auth, store membership, permissions
    API->>AI: Question + store_id + user permission set
    AI->>LLM: Interpret question into a data request
    LLM-->>AI: Intent: top products, last 7 days
    AI->>API: Data request (scoped to store 7, user's permissions)
    API->>DB: Query (tenant context + RLS)
    DB-->>API: Rows
    API-->>AI: Permitted data only<br/>(data the user may not see is left out,<br/>and the answer says so)
    Note over API,AI: Financial figures keep their completeness:<br/>missing data, estimated costs, result name
    AI->>LLM: Compose answer in the user's language
    LLM-->>AI: Answer
    AI-->>API: Text + table/chart spec
    API->>DB: Save CHAT_MESSAGE
    API-->>FE: Answer with table and chart

    U->>FE: "Create a 20% promotion on product X next week"
    FE->>API: POST message
    API->>AI: Request
    AI-->>API: Proposed action (create_promotion, parameters)
    API->>API: User has permission for promotions/add?
    alt no permission
        API-->>FE: Refused: not permitted
    else permitted
        API->>DB: Save PENDING_ACTION (awaiting_confirmation)
        API-->>FE: "Confirm: create promotion ... ?"
        alt user cancels
            U->>FE: Cancel
            FE->>API: POST /pending-actions/{id}/cancel
            API->>DB: PENDING_ACTION cancelled
        else user confirms
            U->>FE: Confirm
            FE->>API: POST /pending-actions/{id}/confirm
            API->>DB: Execute via normal service (same checks as UI, re-checked now)
            API->>DB: PENDING_ACTION executed + AUDIT_LOG
            API-->>FE: Done
        end
    end
```

> **Incomplete figures:** the assistant uses the result name it receives from Finance (for example «الربح حسب البيانات المتوفرة»), and names the missing data. It never calls an incomplete or estimated result "net profit".

> If the AI layer is overloaded, only the assistant slows down. The rest of the API is unaffected (separate resources).
