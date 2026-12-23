# Database overview

> **Status: version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date.** Table and column names may change during design.

The full model, showing entities and relationships only. Columns are listed in the per-area diagrams:

| Area | File | Owning modules |
|---|---|---|
| Platform, users & permissions | [01-stores-users-permissions.md](../database/01-stores-users-permissions.md) | PLT |
| Products, suppliers & store settings | [02-products-suppliers.md](../database/02-products-suppliers.md) | MD |
| Inventory | [03-inventory.md](../database/03-inventory.md) | INV |
| Sales, imports & promotions | [04-sales-import-promotions.md](../database/04-sales-import-promotions.md) | SAL, IMP, PRM |
| Returns & losses | [05-returns-losses.md](../database/05-returns-losses.md) | RET |
| Finance & VAT | [06-finance-vat.md](../database/06-finance-vat.md) | FIN, KRN |
| Employees, attendance, shifts & labor cost | [07-employees-labor-cost.md](../database/07-employees-labor-cost.md) | EMP |
| Forecasting, recommendations & assistant | [08-forecasting-recommendations-assistant.md](../database/08-forecasting-recommendations-assistant.md) | FCS, REC, AST |
| Targets, report files, alerts & audit | [09-targets-alerts-audit.md](../database/09-targets-alerts-audit.md) | TGT, RPT, ALR, KRN |

**Rules for every table:**
- Every tenant table has a `store_id` column, protected by RLS. The exceptions are:
  - **central reference tables** (`CATALOG_PRODUCT`, `CLASSIFICATION_RULE`, `HOLIDAY`, `VAT_RATE`) have no store and are read-only to stores;
  - **shared definitions** (`PRODUCT`, `SUPPLIER`, `CATEGORY`) carry `owner_id`, and are shared only between the stores of that owner;
  - **`USER` and `STORE`** are the user and the store themselves. A user reads only their own row, and the stores they own or belong to;
  - **`STOCK_TRANSFER`** belongs to two stores of the same owner (`from_store_id`, `to_store_id`), and both can read it.
- Each table has **one owning module**. Foreign keys between modules follow the dependency direction of [11-module-dependencies.md](11-module-dependencies.md), so there are no circular links.
- There is no `SERVICE` or `STORE_SERVICE` table: the Module Registry is in the code.

## 1. Areas map (start here)

Each box is one area of the database. The number under each name is its file in `database/`. An arrow **A → B** means tables in area B point to tables in area A (the label names the link). Only links that exist in the area diagrams are drawn.

Not drawn, because it applies everywhere: every area's tables belong to a **STORE** (`store_id`), and actions record the **USER** who made them (`user_id`).

```mermaid
%% render-size: 2400
flowchart TB
    PLT["Platform, users & permissions<br/>(database/01)"]
    PRD["Products, suppliers & store settings<br/>(database/02)"]
    SAL["Sales, imports & promotions<br/>(database/04)"]
    EMP["Employees, shifts & labor cost<br/>(database/07)"]
    INV["Inventory<br/>(database/03)"]
    RET["Returns & losses<br/>(database/05)"]
    AI["Forecasting, recommendations & assistant<br/>(database/08)"]
    FIN["Finance & VAT<br/>(database/06)"]
    TGT["Targets, report files, alerts & audit<br/>(database/09)"]

    PLT -->|"owner"| PRD
    PLT -->|"membership"| EMP
    PLT -->|"membership, user"| TGT
    PRD -->|"product, supplier"| INV
    PRD -->|"product, category"| SAL
    PRD -->|"product, supplier"| RET
    PRD -->|"product, supplier"| AI
    SAL -->|"refund"| RET
    INV -->|"batch, count line, adjustment"| RET
    EMP -->|"labor cost period"| FIN
```

## 2. Full ERD (all tables)

To keep it readable, two kinds of lines are left out:
- `STORE → table` for tables whose only link to the store is `store_id` (the rule above). Tables with no other link appear on their own.
- `USER → table` for columns that only record **who did something** (`user_id`, `received_by`, `decided_by`, `approved_by` and similar). Every one of them points to `USER`.

Per-store tables point to `STORE_PRODUCT` and `STORE_SUPPLIER` (product or supplier **in this store**), not directly to the shared definition. One exception: the original supplier of a batch and the supplier of a return point to `SUPPLIER`, because goods from another store keep their origin.

```mermaid
%% render-size: 7000
erDiagram
    %% Platform
    USER ||--o{ STORE : "owns"
    STORE ||--o{ STORE_MEMBERSHIP : "has employees with a login"
    USER |o--o{ STORE_MEMBERSHIP : "logs in as"
    STORE_MEMBERSHIP ||--o{ PERMISSION : "granted"
    STORE_MEMBERSHIP |o--o{ INVITATION : "invited as"
    USER ||--o{ SUPPORT_ACCESS_GRANT : "requests (Super Admin)"

    %% Products & suppliers
    USER ||--o{ PRODUCT : "defines (owner)"
    USER ||--o{ SUPPLIER : "defines (owner)"
    USER ||--o{ CATEGORY : "defines (owner)"
    CATEGORY |o--o{ CATEGORY : "parent of"
    CATEGORY |o--o{ PRODUCT : "groups"
    CATALOG_PRODUCT |o--o{ PRODUCT : "source of"
    PRODUCT ||--o{ STORE_PRODUCT : "sold in store as"
    SUPPLIER ||--o{ STORE_SUPPLIER : "supplies store as"
    STORE_PRODUCT ||--o{ PRODUCT_SUPPLIER : "supplied via"
    STORE_SUPPLIER ||--o{ PRODUCT_SUPPLIER : "supplies"
    PRODUCT_SUPPLIER ||--o{ SUPPLIER_PRICE : "priced in"
    HOLIDAY |o--o{ STORE_OCCASION : "selected as"

    %% Inventory
    STOCK_COUNT ||--o| INVENTORY_START : "opening count starts"
    STORE_SUPPLIER ||--o{ GOODS_RECEIPT : "delivers"
    GOODS_RECEIPT |o--|{ BATCH : "creates"
    STORE_PRODUCT ||--o{ BATCH : "stocked in"
    SUPPLIER |o--o{ BATCH : "original supplier of"
    STORE_PRODUCT ||--o| PRODUCT_COST : "has avg cost"
    STORE_PRODUCT ||--o{ HISTORICAL_COST : "past cost"
    BATCH |o--o{ STOCK_MOVEMENT : "moves"
    STORE_PRODUCT ||--o{ STOCK_MOVEMENT : "moves"
    STOCK_MOVEMENT |o--o{ STOCK_MOVEMENT : "cancelled by found units"
    STOCK_COUNT ||--|{ STOCK_COUNT_LINE : "contains"
    BATCH |o--o{ STOCK_COUNT_LINE : "extra units belong to"
    STORE_PRODUCT ||--o{ STOCK_COUNT_LINE : "counted in"
    STORE_SUPPLIER |o--o{ STOCK_COUNT_LINE : "supplier in the opening count"
    STORE_PRODUCT ||--o{ STOCK_TRANSFER : "transferred in"
    STORE ||--o{ STOCK_TRANSFER : "from / to store (same owner)"
    STOCK_COUNT_LINE |o--o| STOCK_ADJUSTMENT : "applied as"
    STOCK_COUNT_LINE |o--o{ STOCK_ADJUSTMENT : "shortage linked by a user"
    STOCK_ADJUSTMENT |o--o{ STOCK_ADJUSTMENT : "shortage linked by a user"
    STOCK_TRANSFER |o--|{ STOCK_MOVEMENT : "creates out + in"
    STORE_PRODUCT ||--o{ STOCK_ADJUSTMENT : "adjusted by"
    STORE_PRODUCT |o--o{ STOCK_THRESHOLD : "threshold for"

    %% Imports, sales & promotions
    STORE ||--o| SALES_SOURCE : "receives sales by"
    IMPORT_JOB ||--|{ IMPORT_BATCH : "split into"
    SALES_DAY ||--o{ SALE_TRANSACTION : "has"
    SALES_DAY ||--o{ DAILY_SALES : "has"
    SALE_TRANSACTION ||--|{ SALE_LINE : "contains"
    STORE_PRODUCT ||--o{ SALE_LINE : "sold in"
    STORE_PRODUCT ||--o{ DAILY_SALES : "summarised in"
    STORE_PRODUCT ||--o{ REFUND : "refunded in"
    SALE_LINE |o--o{ REFUND : "refunded by"
    PROMOTION ||--|{ PROMOTION_ITEM : "covers"
    STORE_PRODUCT |o--o{ PROMOTION_ITEM : "promoted in"
    CATEGORY |o--o{ PROMOTION_ITEM : "promoted in (category-wide)"
    PROMOTION |o--o{ SALE_LINE : "applied to"

    %% Returns & losses
    STORE_PRODUCT ||--o{ CUSTOMER_RETURN : "returned by customer"
    REFUND |o--o| CUSTOMER_RETURN : "opens"
    STORE_PRODUCT ||--o{ LOSS_RECORD : "lost as"
    BATCH |o--o{ LOSS_RECORD : "from"
    STOCK_COUNT_LINE |o--o{ LOSS_RECORD : "shortage recorded as"
    BATCH |o--o{ CUSTOMER_RETURN : "restocked to"
    CUSTOMER_RETURN |o--o| LOSS_RECORD : "may become"
    STOCK_ADJUSTMENT |o--o{ LOSS_RECORD : "loss or recovery recorded as"
    LOSS_RECORD |o--o{ LOSS_RECORD : "cancelled by recovery"
    SUPPLIER |o--o{ LOSS_RECORD : "goods sent back to"

    %% Employees
    STORE_MEMBERSHIP |o--o| EMPLOYEE : "account of"
    EMPLOYEE ||--o{ ATTENDANCE : "records"
    EMPLOYEE ||--o{ SHIFT : "scheduled in"
    LABOR_COST_PERIOD ||--o{ EMPLOYEE_COST : "recorded per employee"
    EMPLOYEE ||--o{ EMPLOYEE_COST : "costs"

    %% Finance
    EXPENSE_CATEGORY ||--o{ EXPENSE : "groups"
    EXPENSE_CATEGORY ||--o{ RECURRING_EXPENSE : "groups"
    RECURRING_EXPENSE |o--o{ EXPENSE : "generates"
    LABOR_COST_PERIOD |o--o| EXPENSE : "or recorded as one total"

    %% AI & recommendations
    FORECAST_MODEL ||--o{ FORECAST : "produces"
    STORE_PRODUCT ||--o{ FORECAST : "forecast for"
    RECOMMENDATION ||--o{ RECOMMENDATION_SCENARIO : "compares"
    RECOMMENDATION ||--o| DECISION : "decided by owner"
    RECOMMENDATION_SCENARIO |o--o{ DECISION : "chosen in"
    DECISION ||--o| PURCHASE_FOLLOW_UP : "ordered as"
    STORE_PRODUCT ||--o{ PURCHASE_FOLLOW_UP : "on the way"
    STORE_SUPPLIER ||--o{ PURCHASE_FOLLOW_UP : "delivers"
    STORE_PRODUCT |o--o{ RECOMMENDATION : "about"
    RECOMMENDATION ||--o| OUTCOME : "evaluated as"
    CHAT_SESSION ||--|{ CHAT_MESSAGE : "contains"
    CHAT_MESSAGE ||--o| PENDING_ACTION : "proposes"

    %% Targets, alerts
    ALERT ||--|{ ALERT_RECIPIENT : "delivered to"
    OUTBOX_EVENT ||--o{ EVENT_DELIVERY : "one per consumer"
    STORE_MEMBERSHIP ||--o{ ALERT_SUBSCRIPTION : "subscribes"

    %% Tables linked only to STORE (store_id), central reference tables, or no foreign key (audit log)
    AUDIT_LOG
    CLASSIFICATION_RULE
    REPORT_EXPORT
    SALES_TARGET
    STORE_CLOSURE
    STORE_HOURS
    VAT_RATE
```
