# ERD: Inventory

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §5.3 (opening count, batches, FEFO/FIFO, goods receipt, stock count, adjustments, negative stock, transfers), the cost method from §5.7 and historical costs from §6.
> Owning module: **INV**.

```mermaid
%% render-size: 3000
erDiagram
    INVENTORY_START {
        uuid store_id PK, FK "one per store"
        uuid stock_count_id FK "the opening count"
        string timing "before_opening / after_closing / exact_time"
        datetime started_at "sales before this time are never deducted"
        uuid confirmed_by FK
    }
    GOODS_RECEIPT {
        uuid id PK
        uuid store_id FK
        uuid supplier_id FK "required, manual or imported"
        datetime received_at
        string source_type "manual_barcode / file_import"
        uuid source_ref "nullable: import batch, no foreign key"
        string source_key "unique per store, nullable for manual"
        uuid received_by FK
    }
    BATCH {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        uuid goods_receipt_id FK "nullable: every origin except receipt"
        string origin "receipt / opening_count / transfer / count_correction / adjustment / customer_return"
        decimal qty_received "decimal: weighted items"
        decimal qty_remaining
        decimal unit_cost_excl_vat "cost at which it entered the stock, nullable"
        string cost_source "actual / estimated / unknown"
        decimal purchase_cost_excl_vat "original price paid to the supplier, never an average, nullable"
        uuid supplier_id FK "original supplier (SUPPLIER): opening count, transfer. A receipt has its own"
        date original_received_on "nullable: original receipt date, kept in a transfer. A receipt has its own"
        decimal vat_rate "historical rate"
        date expiry_date "nullable: products without expiry, or not known yet"
    }
    PRODUCT_COST {
        uuid store_id PK, FK
        uuid product_id PK, FK
        decimal avg_cost_excl_vat "moving weighted average, nullable"
        string cost_source "actual / estimated / unknown"
        decimal qty_on_hand
        datetime updated_at
    }
    HISTORICAL_COST {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        date valid_from
        date valid_to "before the inventory start"
        decimal unit_cost_excl_vat
        string cost_source "actual / estimated"
        uuid edited_by FK "nullable"
        datetime updated_at
    }
    STOCK_MOVEMENT {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        uuid batch_id FK "nullable: automatic correction units have no batch"
        string type "opening / receipt / sale / adjustment / auto_negative_fix / transfer_in / transfer_out / supplier_return / waste / customer_return / batch_change"
        decimal qty "+ in / - out"
        decimal unit_cost_excl_vat "moving average at that moment. Found units: cost of the shortage. Nullable"
        string cost_source "actual / estimated / unknown"
        string ref_table "no foreign key"
        uuid ref_id
        string source_key "sale line + batch, unique per store among rows in force"
        uuid recovers_movement_id FK "nullable: found units, the shortage they cancel"
        uuid user_id FK "nullable for automatic"
        datetime at
        datetime superseded_at "nullable: replaced by a recalculation, kept as history"
        uuid recalculation_id "nullable: same id in the audit log"
    }
    STOCK_COUNT {
        uuid id PK
        uuid store_id FK
        string type "opening / regular"
        uuid started_by FK
        datetime started_at
        datetime closed_at
    }
    STOCK_COUNT_LINE {
        uuid id PK
        uuid store_id FK
        uuid stock_count_id FK
        uuid product_id FK
        datetime counted_at "date and time of the count"
        decimal system_qty "quantity just before this count, nullable in the opening count"
        decimal counted_qty "quantity after, never recalculated"
        decimal matched_sales "units of that day sold since the previous count"
        string matched_source "sale_times / day_total / corrected_by_user"
        decimal unexplained_difference "shortage or surplus left after the sales"
        uuid batch_id FK "nullable: batch of the extra units, if the user knows it"
        uuid supplier_id FK "opening count only, optional"
        string status "waiting_sales / settled"
        date expiry_date "opening count: one line per expiry date"
        decimal unit_cost_excl_vat "opening count: nullable if unknown"
        bool applied
    }
    STOCK_ADJUSTMENT {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        decimal previous_qty
        decimal new_qty
        string reason "theft / missing / found / entry_error, empty for automatic"
        string note "nullable: free text"
        bool is_automatic "true for an automatic correction"
        uuid cost_confirmed_by FK "nullable: until then the cost is estimated"
        datetime superseded_at "nullable: automatic rows replaced by a recalculation"
        uuid stock_count_line_id FK "nullable"
        uuid shortage_count_line_id FK "nullable: entry error, the count shortage a user linked it to"
        uuid shortage_adjustment_id FK "nullable: entry error, the theft or missing record a user linked it to"
        uuid user_id FK "nullable for automatic"
        datetime at
    }
    STOCK_TRANSFER {
        uuid id PK
        uuid from_store_id FK
        uuid to_store_id FK "same owner only"
        uuid product_id FK "linked to both stores"
        decimal qty
        uuid user_id FK
        datetime at
    }
    STOCK_THRESHOLD {
        uuid id PK
        uuid store_id FK
        uuid product_id FK "nullable: store-wide"
        string kind "low_stock / near_expiry"
        decimal value
        string source "manual / suggested_approved"
        decimal suggested_value "system suggestion, never auto-applied"
        uuid approved_by FK
    }

    STOCK_COUNT ||--o| INVENTORY_START : "opening count starts"
    GOODS_RECEIPT |o--|{ BATCH : "creates"
    BATCH |o--o{ STOCK_MOVEMENT : "moves"
    STOCK_COUNT ||--|{ STOCK_COUNT_LINE : "contains"
    BATCH |o--o{ STOCK_COUNT_LINE : "extra units belong to"
    STOCK_COUNT_LINE |o--o| STOCK_ADJUSTMENT : "applied as"
    STOCK_COUNT_LINE |o--o{ STOCK_ADJUSTMENT : "shortage linked by a user"
    STOCK_ADJUSTMENT |o--o{ STOCK_ADJUSTMENT : "shortage linked by a user"
    STOCK_TRANSFER |o--|{ STOCK_MOVEMENT : "creates out + in"
    STOCK_MOVEMENT |o--o{ STOCK_MOVEMENT : "cancelled by found units"
```

## Rules captured

**Opening stock count (mandatory)**
- Inventory management in a store starts only when the opening count is confirmed. This creates `INVENTORY_START` and the first `BATCH` rows (`origin = opening_count`).
- Each line records the product, the counted quantity, the purchase cost if it is known, and the expiry date if the product has one. A product with two expiry dates has two lines. The supplier is optional: it only helps to find the purchase cost when goods are returned to that supplier (below).
- Receipt dates of opening batches are not invented. Without expiry dates, opening batches leave first (FIFO).
- **Sales from before `started_at` are never deducted**, because the counted stock already reflects them. They are still saved as sales.
- **Time of the count** (`timing`):
  - `before_opening`: `started_at` is the start of that business day, so the day's sales **are** deducted.
  - `after_closing`: `started_at` is the end of that business day, so the day's sales are **not** deducted. Deduction starts with the next business day.
  - `exact_time`: allowed only in a store that imports transactions with their times. A store that imports daily totals cannot choose it, because a daily total cannot be split at a point in the day.
- Before the opening count, stock screens say that the count is required. They never show a stock of zero.

**Stock movement**
- **Physical stock:** units are taken out by **FEFO** (earliest expiry first) for products with expiry, and by **FIFO** for products without.
- **No double deduction:** a sale movement carries a `source_key` derived from the sale line and the batch, unique per store among the rows in force (a partial unique index). Running the same import batch twice cannot deduct stock twice.
- A stock transfer is recorded directly (no approval), and updates both stores immediately:
  - the source store takes the units out by FEFO / FIFO;
  - the target store gets new `BATCH` rows with the **same expiry dates**, valued at the **source store's moving average cost**, and its own average cost is recalculated;
  - the **origin of the goods** is always copied to the new rows: original supplier, original purchase cost (`purchase_cost_excl_vat`), original receipt date and expiry date. It never changes the value of the stock. The target store reads its own row only, never the source store's data.
- **Origin is not returnability.** The origin is kept also when the target store does not work with that supplier, so `BATCH.supplier_id` points to the owner's `SUPPLIER` and not to `STORE_SUPPLIER`. If the goods can be returned is a separate question, answered by the returns policy of the store that holds them ([05](05-returns-losses.md)). A second transfer copies the same origin again, and what was unknown stays unknown.
- `STOCK_TRANSFER` is the only table that touches two stores. Its RLS policy must let both `from_store_id` and `to_store_id` see the row, and both stores must belong to the same owner.

**Automatic correction (sales above the recorded stock)**
- Example: 100 recorded, 120 sold. The system adds a correction movement of +20 (`auto_negative_fix`), deducts the full 120, and the stock is 0. Stock is never negative, and the import never stops because of it.
- The correction is a movement and a `STOCK_ADJUSTMENT` with `is_automatic = true`. It is **not** a `GOODS_RECEIPT` and creates no `BATCH`, so there is no invented receipt date or expiry date. It creates no expense and no debt to a supplier, and never changes the last actual purchase price.
- **Cost of the added units:** the current moving average cost; if there is none, the current purchase price; if there is none, unknown. The first two are marked `estimated`, because no receipt was recorded for these units. They leave with the sale, so the average cost of real stock does not change.
- The cost stops being an estimate when the owner confirms or edits it (`cost_confirmed_by`), or enters the missing receipt with its real date. The receipt triggers a recalculation (below), and the correction shrinks or disappears.
- It is audit-logged, and the owner gets an alert with the product and the quantity.
- The corrected quantity is the working stock. Later receipts and sales are recorded normally, and no new count is required.

**Regular stock count, at any time**
- The line keeps the quantity before and after the count, and its date and time. From that moment the stock is the counted quantity.
- The same rule decides every count: how many of that day's units were sold **before** it, since the previous count of that day if there was one (`matched_sales`). Only the source of this number differs:
  - **sales with times** (`sale_times`): the units sold before `counted_at`. A sale that arrives late takes its place by its own time;
  - **daily totals** (`day_total`): `matched_sales = min(sales of the day not matched yet, quantity before − quantity counted)`, never below 0. The rest of the day's sales are deducted after the count.
- `unexplained_difference = quantity counted − (quantity before − matched_sales)`. Below 0 is a shortage, above 0 a surplus.
- Example: 100 before, 70 counted at 14:00, 50 sold that day. 30 were sold before the count, nothing is unexplained, 20 are deducted after it, and the stock is 50. If only 20 were sold that day: all 20 are matched, 10 are a shortage, and the stock is 70.
- Until that day's sales are imported, the line is `waiting_sales`. The difference is not a loss yet.
- With daily totals the match is the most likely explanation, not a proof. The differences are kept, and a permitted user can correct `matched_sales` (`corrected_by_user`, audit-logged). The stock is then recalculated.
- To set a quantity that was counted, use a count, even for one product. A manual adjustment outside a count only adds or removes units for a reason, so it has no match to make.
- The **opening** count has no quantity before it to match with, so it keeps its own rule (`INVENTORY_START.timing`).

**Several counts of the same product in one day**
- The counts split the day into parts, in time order. The quantity before each count is the previous counted quantity, plus and minus everything recorded between the two counts: receipts, waste, returns, transfers and manual adjustments, each by the time it really happened.
- The day's sales are shared between the counts in time order, and what is left is deducted after the last count. The parts always add up to exactly the day's sales, so **no unit is deducted twice and none is skipped**.
- Example: 100 in the morning, 80 counted at 11:00, 30 received at 12:00, 5 thrown away at 13:00, 90 counted at 16:00.

| Sold that day | Count at 11:00 (before: 100) | Count at 16:00 (before: 80 + 30 − 5 = 105) | Deducted after 16:00 | Stock |
|---|---|---|---|---|
| 50 | 20 sold | 15 sold | 15 | 75 |
| 30 | 20 sold | 10 sold, 5 are a shortage | 0 | 90 |

- **A record entered after a count:** if the product was already counted that day, the user says whether the receipt, waste or adjustment happened before or after that count. Before it: the count already reflects it, so the counted quantity does not change, only the difference.
- With sale times, each count gets the sales between the previous count and its own time.
- A match corrected by a user is taken out of the day's sales first (it can never be more than them), and the rest is shared between the other counts.
- Each count keeps its own line, difference and shortage. All of them wait until that day's sales are imported.

**Manual adjustments outside a count: the reason decides the financial effect**
- The user picks the reason from a list. Damaged or expired goods are not an adjustment: they are recorded as waste ([05](05-returns-losses.md)).

| Adjustment | Reason | Effect on profit |
|---|---|---|
| Units taken out | `theft` / `missing` | A loss at the moving average cost, recorded by RET |
| Units taken out | `entry_error` | None. It corrects the recorded quantity, and stays in the log |
| Units added | `found` | Cancels earlier recorded shortages of the same product (count, theft or missing), oldest first, up to their quantity. Anything beyond that is information only |
| Units added | `entry_error` | None. It corrects the recorded quantity, and earlier losses stay. **Only** if a permitted user confirms that it belongs to an earlier shortage and links it to that record, it cancels this shortage |

- **The link of an entry error** is chosen when the adjustment is saved. The user picks the original shortage: a count line (`shortage_count_line_id`) or a theft or missing record (`shortage_adjustment_id`).
  - It cancels at most the units of that shortage that were not recovered yet, checked under the product lock. The rest only corrects the stock. So nothing is recovered twice, and never more than is still missing.
  - The original shortage is never edited. The link, the user and the time are in the audit log.
- INV publishes `StockAdjusted`, and RET records the loss or the recovery. INV does not know RET.
- A count line that is applied as an adjustment (`stock_count_line_id`) follows the count rules, not this table, so its shortage is recorded once.
- The units follow the same batch and cost rules as a count difference (below). Added units without a known batch get a `BATCH` row with `origin = adjustment`.

**Batches of a count difference (automatic)**
- The system settles every difference by itself. The user never has to step in, and all services keep working with the counted quantity.
- **Fewer units than recorded:** they are taken out by FEFO / FIFO, like a sale. So the batches are the same whether these units turn out to be sales or a shortage.
- **More units than recorded:**
  - if the matching batch is known (the user named it in the count, `batch_id`), they are added to it;
  - otherwise they are a **separate correction quantity**: their own `BATCH` row with `origin = count_correction`, without a goods receipt, and with an empty expiry date until someone enters it. The system never guesses the batch or the date.
- Extra units are not a purchase: they create no receipt, expense or debt to a supplier, and have no `purchase_cost_excl_vat`.
- **Units that were recorded as missing before** (extra units of a count, or of a manual adjustment with the reason `found`):
  - INV matches them with the earlier shortage movements of the product that were not cancelled yet, oldest first, while the product is locked. An `entry_error` is matched only with the shortage that a user linked, and without a link it is matched with nothing. `recovers_movement_id` links each found quantity to its shortage. The total can never be more than the shortage, so **no unit is recovered twice**, also when two users work at the same time.
  - They return to stock at the **cost of that shortage**, not at today's average, and the average is recalculated. RET cancels the loss with the same value ([05](05-returns-losses.md)), so their cost is not counted twice when they are sold.
- **Extra units beyond that**, and an entry error without a link, enter at the current average cost, so the average does not change. If there is no average, the current purchase price is used as an estimate; if there is none, the cost is unknown.
- In a product with expiry, units without a date leave after the batches that have one, and the stock screen shows that their date is missing.
- **Later changes:** a permitted user can move units between batches (`batch_change`, one movement out and one in, so the total stays the same) and enter or correct expiry dates. It applies from that moment on, is audit-logged, and a recalculation keeps it.
- If the difference itself changes after a recalculation, for example when late sales explain part of it, the correction quantity follows it.

**Batch of a restocked customer return**
- The POS does not say which batch a returned item came from. If the employee knows the batch (`CUSTOMER_RETURN.batch_id`), the units go back to it.
- Otherwise they get their own `BATCH` row with `origin = customer_return`, without a goods receipt and with an empty expiry date. The date can be entered later, like any correction quantity.

**Original purchase cost of goods sent back to a supplier**
- INV answers this for RET, which records the return, and for the return scenario of REC. So the rule is in one place. The current purchase price and the last order's price are **never** used here.

| Step | When | Result |
|---|---|---|
| 1 | The user knows the batch | Its `purchase_cost_excl_vat`: **actual** |
| 2 | The batch is not known | INV lists the possible batches: same product, supplier and expiry date, received before the return. The user can choose one, and step 1 applies |
| 3 | The user cannot tell, and every possible batch has a recorded cost and quantity | Average of their purchase costs, weighted by `qty_received`: **estimated**. Example: 100 units at ₪5 and 50 at ₪8 give ₪6 |
| 4 | No possible batch, or one of them has no recorded cost or quantity | **Unknown**. The missing batch or value is named |

- **A batch that is finished in the records is still a possible batch**, because FEFO / FIFO is only an assumption about which units were sold. This is also why the average uses the quantity received, a recorded fact, and not the quantity left.
- **No expiry date** (not known, or the product has none): the possible batches are those of the same product and supplier that had stock at the time of the return, or at the time of the sale for a customer return whose sale day is known. The result says that the date was not used.
- **Opening count:** a batch is found by the search only if its supplier was recorded. The user can always choose it.
- **Goods from another store** are found by the search like any batch, because the original supplier, cost, receipt date and expiry date came with them. "Received before the return" then uses the original receipt date.
- Batches with `origin` = `count_correction`, `adjustment` or `customer_return` were never bought as such. They are not possible batches, and goods taken from them count as "batch not known".
- **Which units leave the stock** (a return from stock): the units of the chosen batch. If the batch is not known, or the records show fewer units left in it, the rest is taken from the possible batches, and then by FEFO / FIFO. This keeps the quantities right, but it proves nothing about the cost, so the steps above still decide the cost.
- If the user chooses the batch later, or a cost, supplier or expiry date is entered or corrected, the result is calculated again. A cost that a user entered for the return itself is never replaced.
- The stock still leaves at the **moving average cost**, like every movement. The original purchase cost is information next to it, and FIN explains the gap ([06](06-finance-vat.md)).

**Changes to a past day (recalculation)**
- **When:** sales of a past day are replaced or corrected, a missing day is imported late, or another stock record is entered or edited with a past date. This includes **correcting the purchase cost of a past receipt**: the quantities stay, but the average cost and the COGS after it change. Flow: [main/12](../main/12-past-sales-correction.md).
- **What:** only the products whose quantity or purchase cost changed, from the first changed day until now. Other products and earlier days are not touched. Changes before the inventory start never change stock.
- INV replays the movements of these products in time order:

| Recorded facts: never change | Calculated: replaced |
|---|---|
| Receipts and their real cost (as last corrected by a user), opening count | Which batches each sale came from (FEFO / FIFO) |
| Counted quantities, a match corrected by a user, and the difference (+/-) of each manual adjustment outside a count | Count differences and the movements they create |
| Quantity of transfers, waste, supplier returns and restocked customer returns, their batch if a user chose it, and units moved between batches by a user | Average cost, COGS, and the cost of these movements |
| Original purchase cost of a batch (as last corrected by a user), and the shortage a user linked an entry error to | Which earlier shortage the found units cancel, and their cost |
| A cost confirmed by the owner | Automatic corrections |

- Units that a recorded fact took from a batch on a later date are kept for it: a recalculated sale cannot use them.
- Within a day, daily totals are deducted after that day's receipts, as in a normal end-of-day import.
- The old calculated rows are not deleted. They get `superseded_at`, and every calculation reads only the rows in force. New rows carry the same `recalculation_id` as the audit log entry, which keeps the totals before and after.
- It runs in the **same transaction** as the changed sales, in the store's import order, so nobody sees half a result. Afterwards a `StockRecalculated` event updates the other modules.
- **Transfers:** if the transferred units changed (their average cost, or the origin data that was copied), the same recalculation then runs for that product in the target store, from the transfer date (same owner, with the target store's context).

**Several operations at the same time**
- Every operation that changes stock (import batch, receipt, count, adjustment, waste, return, transfer, recalculation) first **locks the products it changes**: `SELECT ... FOR UPDATE` on their `PRODUCT_COST` rows. The row is created when a product is first counted or moved.
- Quantities and costs are read **only after the lock**, and the lock is kept until the transaction ends. An operation that arrives in the meantime waits, and then works on the new values. So a receipt entered during a recalculation is never lost and never overwritten.
- **Fixed order, so operations never block each other in a circle:** first the record being changed (sales day, count, return), then the products, sorted by store and product.
- Only the products involved are locked. Other products, and all screens that only read, keep working.
- **Waiting is limited.** If a user's action cannot get the lock within a few seconds, nothing is saved and the user is asked to try again. Background jobs treat it as a temporary error and retry.
- **Two people correct the same record:** the save includes the value the user saw. If it changed in the meantime, nothing is saved and the new value is shown.
- **The database is the last guard:** `BATCH.qty_remaining` can never be below 0 (`CHECK`), and source keys are unique. An automated test checks that the stock equals the sum of the movements in force.

**Cost**
- **Financial cost** is separate from physical movement: `PRODUCT_COST.avg_cost_excl_vat` is a **moving weighted average**, recalculated on every new batch.
- Each outgoing `STOCK_MOVEMENT` stores the moving average cost **at that moment**, so past COGS and losses stay correct when the average changes later. Only a recalculation of a past day replaces it.
- Every cost says where it comes from: **actual**, **estimated** or **unknown**. An unknown cost is empty, never 0.
- **Last actual purchase price** per product and supplier is read from the latest `BATCH` of a goods receipt. INV gives the **effective current price** to everyone who needs it: the price in `SUPPLIER_PRICE` if there is one, otherwise the last actual price.
- **Historical sales** (before the inventory start) have no stock movements. Their cost comes from `HISTORICAL_COST`:
  - `actual` when the real historical cost was provided, for example from old goods receipts. Old receipts give a cost only; they never create batches or stock;
  - otherwise `estimated`, filled with the current purchase cost, and editable by the owner.
- Editing a historical cost changes **only** results of that past period. It never changes `PRODUCT_COST`, `BATCH` or actual receipts.
- When a missing cost is entered, only movements whose cost was unknown or estimated are updated. The actual costs of receipts are never changed.

**Availability history (used by forecasting)**
- For every product and business day, derived from the movements when it is asked for, so a recalculated past is always reflected. A state is given **only when the data proves it**:

| State | With daily totals | With sale times (transactions now, POS API later) |
|---|---|---|
| **available** | Stock was left at the end of the day, even if all the sales came before that day's receipts | Stock never reached zero in business hours |
| **out of stock** | No stock and no receipt the whole day, and no sales | Stock reached zero in business hours; the hour is kept |
| **unknown** | Anything else, for example sold down to zero at an unknown hour | Only when times are missing |

- Days before the inventory start, and days whose sales were not imported, are always unknown.
- **An automatic correction never decides the state.** It settles a gap between the recorded stock and the sales; it does not prove that the product ran out. On that day the product was being sold, so the day counts as available. The following days use the corrected stock with the normal rules, and no period becomes unknown because of the correction.
- INV also gives forecasting the **log of corrections** (product, day, quantity) as an extra indicator.

**Thresholds**
- Stock thresholds belong to Inventory. The system may suggest values, but it **never changes a manual threshold** without approval.
- INV checks its own conditions and publishes events (low stock, batch near expiry). Near expiry is checked by a **periodic job**, because it depends on time and not on a new transaction.
