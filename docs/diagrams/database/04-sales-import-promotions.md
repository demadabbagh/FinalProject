# ERD: Sales, Imports & Promotions

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §6 (import batches, granularity, duplicates, POS API later), §5.5 (customer refunds) and §5.12 (promotions).
> Owning modules: **IMP** (`SALES_SOURCE`, `IMPORT_*`), **SAL** (`SALES_DAY`, `SALE_*`, `DAILY_SALES`, `REFUND`), **PRM** (`PROMOTION*`).

```mermaid
%% render-size: 2800
erDiagram
    SALES_SOURCE {
        uuid store_id PK, FK "one per store"
        string method "daily_files now / direct_pos later"
        date active_from
        uuid chosen_by FK "the owner"
    }
    IMPORT_JOB {
        uuid id PK
        uuid store_id FK
        string adapter "file now / pos_api later"
        string kind "sales_transactions / sales_daily / goods_receipts / promotions / price_list / products"
        string file_path "Supabase Storage, saved before processing"
        string file_hash "duplicate detection"
        date period_from
        date period_to
        string status "queued / running / waiting_user / stopped / cancelled / done / failed"
        string duplicate_decision "skip / replace / cancel"
        uuid uploaded_by FK
        datetime created_at
        datetime finished_at
    }
    IMPORT_BATCH {
        uuid id PK
        uuid store_id FK
        uuid import_job_id FK
        int sequence "date order inside the job"
        date day_from "full business days"
        date day_to
        string status "pending / running / succeeded / failed / cancelled"
        int attempts "3 automatic retries for temporary errors"
        string error_code "safe text for the owner, no technical details"
        int rows_ok
        int rows_failed
        datetime started_at
        datetime finished_at
    }
    SALES_DAY {
        uuid id PK
        uuid store_id FK
        date business_date "unique per store"
        string granularity "transactions / daily_totals"
        string amounts_basis "before_refunds / after_refunds"
        string source_type "file_import / pos_api"
        uuid source_ref "import batch, no foreign key"
        datetime recorded_at
    }
    SALE_TRANSACTION {
        uuid id PK
        uuid store_id FK
        uuid sales_day_id FK
        string pos_reference "receipt number"
        datetime sold_at "used for peak hours and basket analysis"
    }
    SALE_LINE {
        uuid id PK
        uuid store_id FK
        uuid sale_transaction_id FK
        uuid product_id FK
        string source_key "unique per store, e.g. receipt + line"
        decimal qty
        decimal unit_price_incl_vat
        decimal discount_amount
        decimal vat_rate "historical rate, 0 when exempt"
        decimal vat_amount "from the POS, otherwise calculated"
        string vat_source "pos / exemption / standard_rate"
        uuid promotion_id FK "nullable"
    }
    DAILY_SALES {
        uuid id PK
        uuid store_id FK
        uuid sales_day_id FK
        uuid product_id FK
        string source_key "unique per store: product + day"
        decimal qty
        decimal revenue_incl_vat
        decimal vat_rate "historical rate, 0 when exempt"
        decimal vat_amount "from the POS, otherwise calculated"
        string vat_source "pos / exemption / standard_rate"
    }
    REFUND {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        uuid sale_line_id FK "nullable: original sale, if known"
        date business_date
        decimal qty
        decimal amount_incl_vat "money returned to the customer"
        decimal vat_rate "historical rate, 0 when exempt"
        decimal vat_amount "from the POS, otherwise calculated"
        string vat_source "pos / exemption / standard_rate"
        string source_type "file_import / pos_api / manual"
        uuid source_ref "nullable, no foreign key"
        string source_key "unique per store, nullable for manual"
        uuid entered_by FK "nullable for imported"
        datetime removed_at "nullable: no longer in the sales data, not counted"
    }
    PROMOTION {
        uuid id PK
        uuid store_id FK
        string type "percent / special_price / multi_buy_price / buy_x_get_y / category / bundle / quantity_discount"
        json parameters "e.g. 3 for 10 ILS"
        date starts_on
        date ends_on
        string source_type "file_import / manual"
        uuid source_ref "nullable, no foreign key"
        string status "planned / active / finished"
    }
    PROMOTION_ITEM {
        uuid id PK
        uuid store_id FK
        uuid promotion_id FK
        uuid product_id FK "nullable"
        uuid category_id FK "nullable: category-wide"
    }

    IMPORT_JOB ||--|{ IMPORT_BATCH : "split into"
    SALES_DAY ||--o{ SALE_TRANSACTION : "has"
    SALES_DAY ||--o{ DAILY_SALES : "has"
    SALE_TRANSACTION ||--|{ SALE_LINE : "contains"
    SALE_LINE |o--o{ REFUND : "refunded by"
    PROMOTION ||--|{ PROMOTION_ITEM : "covers"
    PROMOTION |o--o{ SALE_LINE : "applied to"
```

## Rules captured

**Two ways for sales to arrive (IMP)**
- The owner chooses the method for each store (`SALES_SOURCE`): **daily files**, built now, or **direct sales from the POS**, later.
- The method only changes how the data arrives. Both end in the same SAL command that records sales, and in the same inventory engine. INV does not know which method was used; it only sees whether a sale has a time.
- With direct sales, each sale updates stock right away. A sale that arrives late uses the same past-day recalculation as a corrected file.

**Import run (IMP)**
- The original file is saved first, outside any transaction. The import runs in the background.
- A batch is one or more **full business days**. One day is never split between two batches.
- Batches of a store run **in date order, one at a time**. The job stops at the first failed batch (`status = stopped`) and continues from it after the fix. Jobs of different stores run in parallel.
- **One database transaction per batch:** sales, refunds, the stock deduction and `IMPORT_BATCH.status = succeeded` are saved together. If any part fails, the whole batch is rolled back, and `failed` is saved in a separate short transaction.
- **Retries:** temporary errors are retried automatically 3 times with a growing wait (backoff). Data or format errors wait for the user. Batches that succeeded are never run again.
- **Last successful import time** is the latest `finished_at` of a succeeded sales batch. It is shown with the stock figures.

**Source references (no foreign key to `IMPORT_BATCH`)**
- Sales, inventory and promotions do not depend on the import module, so they keep `source_type` and `source_ref` without a foreign key. Validity is ensured by:
  - the import batch row and the data are written in the same transaction;
  - the owning module rejects a source whose store is not the current store;
  - import rows are kept as long as the store's data is kept;
  - an automated test checks that every `source_ref` exists and belongs to the same store.
- **No duplicates:** `source_key` has a `UNIQUE (store_id, source_key)` constraint in the database. The key is built from the sale itself (receipt and line, or product and day), not from the file. A POS API adapter will therefore use the same keys and the same checks later.

**Sales (SAL)**
- Both **transaction-level** and **daily-total** sales are accepted. One day of a store has one granularity.
- `SALES_DAY` tells **zero** from **unknown**: a day with a row and no sales is a real zero. An open business day without a row is missing data.
- **Duplicate imports** are detected (`file_hash` or overlapping period), and the user chooses to skip, replace or cancel.
- **Replacing a day changes only what is different.** SAL compares the new data with the saved day by `source_key`:
  - equal rows are not touched; changed rows are updated, missing rows are removed and new rows are added, with the values before and after in the audit log;
  - if only a price or an amount changed, stock is not touched;
  - if quantities changed, INV recalculates the affected products from that day until now, inside the same batch transaction ([03](03-inventory.md)).
- A missing day that is imported after later days uses the same recalculation.
- Sales on a day or hour the store is closed raise an owner alert.

**VAT of a sale (SAL)**
- The VAT of every sale and refund is decided once, when it is recorded, in this order:
  1. `pos`: the actual VAT rate or amount in the POS file, when the file has it;
  2. `exemption`: no VAT, if the store or the product is exempt (`STORE.vat_exempt`, `STORE_PRODUCT.vat_exempt`);
  3. `standard_rate`: the `VAT_RATE` of the sale date.
- The result is saved on the row, so a later change of a rate or an exemption never changes past sales.
- A refund uses the VAT of its original sale when that sale is known.
- **With or without VAT:** the dashboard and the reports can show sales including or excluding VAT, with the VAT amount separately. It is a display choice: all three values come from the same row, and FIN always uses the value excluding VAT.

**Customer refunds (money)**
- SAL is the only source of refunded amounts. **Revenue = sales − refunds**, excluding VAT.
- Negative lines in a POS file are saved as refunds, not as negative sales.
- `SALES_DAY.amounts_basis` says whether the POS totals of that day are before or after refunds. If they are already after refunds, the day's refund rows (imported or manual) are kept for the returned goods, but are not subtracted from revenue again.
- A refund can be **entered manually** when the POS file has none. If a later import contains a matching refund (same product, day and amount), the user is asked, and it is counted once.
- **A replaced file no longer has a refund:** the row is kept with `removed_at`, and revenue is no longer reduced by it. A return that still waits for a decision is closed (`status = closed`), and opens again if a later file contains the refund. A return that was already decided stays, and the owner gets a conflict to review ([05](05-returns-losses.md)).
- If the owner confirms that the refund really happened, the **same row** counts again as a manual refund, so no second refund and no second return are created. A later file that contains it again (same `source_key`) does the same.
- What happened to the **goods** is in `CUSTOMER_RETURN` ([05](05-returns-losses.md)).

**Promotions (PRM)**
- Promotions are **imported from the POS or entered manually**. The system never applies them at checkout.
- PRM owns the data only. The analysis and recommendations come from REC and are shown inside the promotions screen.
