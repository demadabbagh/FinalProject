# ERD: Sales Targets, Alerts, Audit Log & Events

> Version 3, matches the approved dependency study (version 5, 2026-12-17). Covers intent.md §5.6, §5.13, §7.
> Owning modules: **TGT** (`SALES_TARGET`), **ALR** (`ALERT*`), **KRN** (`AUDIT_LOG`, `OUTBOX_EVENT`, `EVENT_DELIVERY`).

```mermaid
%% render-size: 2400
erDiagram
    SALES_TARGET {
        uuid id PK
        uuid store_id FK "whole-store level only"
        string period_type "monthly / yearly"
        date period_start
        decimal target_amount_excl_vat
        decimal suggested_amount_excl_vat
        string suggestion_basis "forecast / recent_average / none"
        string status "suggested / approved"
        decimal behind_alert_pct "alert when progress falls behind the expected pace by more than this"
        uuid approved_by FK
    }
    ALERT {
        uuid id PK
        uuid store_id FK
        string alert_type "low_stock / near_expiry / target_behind / negative_stock_fix / refund_conflict / incomplete_product / sales_vs_hours_conflict / import_failed / support_access_request..."
        json payload
        string required_permission "function needed to see it"
        string dedupe_key "one open alert per condition and store"
        datetime created_at
        datetime resolved_at "nullable: the condition is over"
    }
    ALERT_SUBSCRIPTION {
        uuid id PK
        uuid store_id FK
        uuid membership_id FK "employee with a login"
        string alert_type
        bool enabled
    }
    ALERT_RECIPIENT {
        uuid store_id FK
        uuid alert_id PK, FK
        uuid user_id PK, FK
        datetime read_at
    }
    AUDIT_LOG {
        uuid id PK
        uuid store_id "nullable for platform actions, no foreign key"
        uuid user_id "nullable for automatic actions, no foreign key"
        string action "create / update / delete / import / permission_change / stock_adjustment / support_access..."
        string entity
        uuid entity_id
        json before
        json after
        datetime at
    }
    OUTBOX_EVENT {
        uuid id PK
        uuid store_id "no foreign key"
        string event_type "SalesRecorded / StockRecalculated / ..."
        json payload "ids and dates only, no business values"
        datetime created_at
    }
    EVENT_DELIVERY {
        uuid id PK
        uuid store_id "no foreign key"
        uuid event_id FK "unique with consumer"
        string consumer "module that must react"
        string status "pending / done / failed"
        int attempts
        datetime next_attempt_at
        string last_error "technical, no business data"
        datetime done_at
    }

    ALERT ||--|{ ALERT_RECIPIENT : "delivered to"
    OUTBOX_EVENT ||--o{ EVENT_DELIVERY : "one per consumer"
```

## Rules captured

- Targets are **store-level only** and **excluding VAT**, like profit. The system suggests a target and the owner approves. Before forecasting is available, the owner sets the target manually, or takes a simple suggestion based on the recent average. TGT owns the suggestion and the condition for "behind schedule".
- **Alerts are in-app only.**
  - By default the owner gets all alerts, and employees get the alerts their permissions allow.
  - The owner can customize which alert types each employee gets.
  - An employee never gets an alert containing data they cannot see.
- **Who detects, who delivers:** each module checks the conditions of its own area and publishes an event. ALR only chooses the recipients by their permissions and delivers the alert.
- **Nothing lost, nothing repeated:**
  - every event is stored until ALR has handled it (the outbox, below);
  - periodic checks in the owning modules cover conditions that depend on time (near expiry, target behind), and publish again any open condition whose alert was missed;
  - `dedupe_key` is unique per store while the alert is open, so the same problem creates one alert. A new alert is created only if the problem was resolved and came back.
- **Stock thresholds** are in Inventory: `STOCK_THRESHOLD` ([03](03-inventory.md)).
- **Events (outbox):** an event is saved in the same transaction as the change that caused it, with one `EVENT_DELIVERY` row per consumer. A row stays until the consumer finished its work. How it works: [main/13](../main/13-reliable-events.md).
- **Audit log:** append-only (who, what, when, before, after). It belongs to the kernel, which depends on no module, so it keeps the store and user ids without a foreign key. RLS still filters it by `store_id`.
