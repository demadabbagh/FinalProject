# ERD: Returns & Losses

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §5.5.
> Owning module: **RET**.

```mermaid
%% render-size: 2400
erDiagram
    CUSTOMER_RETURN {
        uuid id PK
        uuid store_id FK
        uuid product_id FK
        uuid refund_id FK "SAL refund, nullable"
        decimal qty
        datetime returned_at
        string status "pending / decided / closed / cancelled"
        string decision "nullable while pending: restock / waste / return_to_supplier"
        uuid batch_id FK "nullable: batch, if the employee knows it"
        uuid decided_by FK
        datetime decided_at
        string refund_conflict "nullable: refund_removed / quantity_changed"
        string conflict_resolution "nullable: refund_restored / return_cancelled / kept"
        uuid conflict_resolved_by FK "nullable"
        datetime conflict_resolved_at
        string conflict_note "nullable: why both are right"
    }
    LOSS_RECORD {
        uuid id PK
        uuid store_id FK
        string type "supplier_return / waste / customer_return / count_shortage / stock_adjustment / shortage_recovery"
        uuid product_id FK
        uuid batch_id FK "nullable"
        uuid supplier_id FK "nullable: goods sent back to a supplier (SUPPLIER)"
        decimal qty
        decimal cost_excl_vat "stock cost: qty x moving average, nullable. Recovery: minus the original loss"
        string cost_source "actual / estimated / unknown"
        date expiry_date "sent to supplier: date on the goods, nullable"
        decimal purchase_cost_excl_vat "sent to supplier: qty x original purchase cost, nullable"
        string purchase_cost_source "actual / estimated / unknown"
        json purchase_cost_basis "chosen batch, possible batches, or entered by a user"
        decimal expected_compensation "sent to supplier: policy % x purchase cost, nullable"
        decimal actual_compensation "what the supplier really gave, 0 allowed, nullable until recorded"
        uuid compensation_by FK "nullable: who recorded it"
        datetime compensation_at "nullable"
        string compensation_source "actual / estimated / unknown"
        decimal net_loss "sent to supplier: purchase cost - compensation. Others: cost. Nullable"
        uuid customer_return_id FK "nullable"
        uuid stock_count_line_id FK "nullable"
        uuid stock_adjustment_id FK "nullable: manual adjustment outside a count"
        uuid recovers_loss_id FK "required for a recovery: the original loss"
        uuid user_id FK
        datetime at
    }

    CUSTOMER_RETURN |o--o| LOSS_RECORD : "may become"
    LOSS_RECORD |o--o{ LOSS_RECORD : "cancelled by recovery"
```

## Rules captured

- **Five loss types:**
  - return to supplier (compensation according to the supplier policy: accepts?, compensation %, window, max qty);
  - waste (no compensation);
  - customer return;
  - stock-count shortage: only the part of the count difference that the day's sales do not explain. Nothing is recorded while the count line is `waiting_sales` ([03](03-inventory.md));
  - manual stock adjustment outside a count, only when the reason is theft or missing units. An entry error is not a loss.
- **Units found again (`shortage_recovery`):** extra units, in a settled count or in a manual adjustment with the reason `found`, cancel earlier shortages (`count_shortage`, `stock_adjustment`) of the same product, whatever the reason of the shortage was.
  - Oldest shortage first, and never more units than were recorded as missing. Extra units beyond that create no record here: the inventory report shows them as information.
  - **An entry error that adds units** creates no recovery by itself, and the earlier loss stays. Only when a permitted user confirmed that it belongs to an earlier shortage and linked it to that record ([03](03-inventory.md)), RET saves a recovery of that shortage, with the same rules.
  - The recovery is a **negative loss** on the day the units were found. It never changes the original record or the results of its day.
  - Each recovery row points to the loss it cancels (`recovers_loss_id`). A find that covers two shortages gives two rows.
  - Its value is the **value of the original loss**, and the units return to stock at the same cost. So a recovery is never bigger than the loss. If the original cost was estimated or unknown, so is the recovery.
  - **Never twice:** INV matches found units with shortages while the product is locked ([03](03-inventory.md)), and RET saves what INV matched. The pair (count line or adjustment that found the units, original loss) is unique in the database, so an event that arrives twice changes nothing.
  - Example: 10 units at ₪5 were recorded as missing (loss 50) and found a month later, when the average was ₪6 (loss −50, back to stock at ₪5), and then sold (cost of goods sold 50). The total cost is 50, once.
  - After a recalculation the matching is done again, so a recovery never cancels more than the shortage that is still in force.
- **Customer returns** wait for an employee decision: back to stock, waste, or return to supplier.
  - A refund recorded by SAL opens a `CUSTOMER_RETURN` with `status = pending`. After the decision it is `decided`.
  - `closed`: the refund disappeared from a replaced file before any decision. If a later file contains it again, the return is `pending` again.
  - `cancelled`: the return was decided, and the owner then said it was a mistake (below).
  - Only `pending` returns, and conflicts that were not reviewed, count as missing data.
  - Back to stock: no loss record. The units go to the batch the employee chose, otherwise to a separate quantity without an expiry date ([03](03-inventory.md)).
  - Waste or return to supplier: one `LOSS_RECORD` with `type = customer_return`, linked through `customer_return_id`. What happened to it is `CUSTOMER_RETURN.decision`.
- **Loss value** uses the **moving weighted average cost** (the same method as COGS). Goods sent back to a supplier also have an original purchase cost and a compensation (next section).
- The financial loss is calculated for every loss type.
- Several counts of a product in one day give one shortage record per count, each for its own unexplained part.
- **After a past day is recalculated** (`StockRecalculated` event), RET updates the **cost** of the affected loss records and the quantity of count shortages. What people recorded (quantity lost, batch, decision) never changes. The update is audit-logged.
- Losses, recoveries and supplier returns are never demand: FCS reads only customer returns from RET, to correct the sales history.

## Goods sent back to a supplier

This covers `supplier_return` (from stock) and a customer return with the decision `return_to_supplier`. Three amounts are kept apart, and each one has its own source:

| Amount | Actual | Estimated | Unknown |
|---|---|---|---|
| **Original purchase cost** | The batch is known, or a user entered the cost, for example from an old invoice | Weighted average of the possible batches | Not enough data |
| **Compensation** | A permitted user recorded what the supplier really gave (`actual_compensation`), also if it is 0 | Policy % × original purchase cost | No purchase cost or no policy %, and nothing was recorded |
| **Net loss** = purchase cost − compensation | Both are actual | At least one is estimated, none is unknown | One of them is unknown |

- **The cost comes from INV**, by the steps in [03](03-inventory.md): known batch, possible batches the user can choose from, weighted average, unknown. The current purchase price and the last order's price are never used. `purchase_cost_basis` keeps the batches, quantities and costs behind the value, so every number can be explained.
- `batch_id` is filled only when a user chose the batch. It is never filled from a guess.
- **A return from stock has one row per batch:** goods from two known batches give two rows. A customer return has one row.
- **Compensation recorded later** replaces the estimate on the same row, also in a later month. The return keeps its date, and the audit log keeps the old value. No second record is created.
- **Origin and returnability are separate.** Where the goods came from is in the batch, also after a store transfer ([03](03-inventory.md)). If they can be returned comes only from the policy between **this** store and the supplier (`STORE_SUPPLIER`).
- **When it is not known if the return is accepted**, the screen says what is missing, and the user can still record the return:
  - the window counts days after receipt, and the batch is not known. For goods from another store, the days count from the original receipt date;
  - this store has no returns policy with the supplier, for example for goods from another store. Without a policy there is no estimate either, so the compensation is unknown until it is recorded.
- **Recording a return is not an acceptance by the supplier**, and an estimated compensation is not guaranteed. The screen says so.
- **In the profit:** the goods leave the stock at the moving average cost, so FIN needs both costs ([06](06-finance-vat.md)). Example: average ₪6, original cost ₪5, compensation ₪4. Net loss 1, cost method difference 1, together 2.

## Money and cost of a customer return

The refunded **money** belongs to SAL (`REFUND`), and the **goods** belong to RET. Each amount is counted once:

| Step | Revenue (SAL) | Cost of goods sold (INV) | Loss (RET) |
|---|---|---|---|
| Original sale | + price | + cost | – |
| Refund, goods decision still pending | − refund | no change | – |
| Back to stock | − refund | − cost (goods return to stock at their cost) | – |
| Waste | − refund | − cost | + cost |
| Return to supplier | − refund | − cost | + cost − compensation |

- The table is for days whose POS totals are **before refunds**. If the totals are already **after refunds** (`SALES_DAY.amounts_basis`), the refunded units, money and cost are already netted: back to stock needs no further movement, and waste only takes the unit out of stock as a loss.
- "Cost" in this table is the stock cost (moving average). For a return to a supplier, the loss column is shown in two parts: the net loss, and the cost method difference.
- `LOSS_RECORD` never includes the refunded amount. It holds only the cost of the goods and the compensation.
- The cost used is the cost of the original sale when it is known, otherwise the current moving average cost.
- Pending returns, and returns with a refund conflict that was not reviewed, are listed by name as missing data in the profit result.

## When the refund of a decided return disappears

A sales file is replaced, and the refund behind a return that was already decided is no longer in it. The goods were handled, but the money is not in the sales any more.

1. **Detect:** after `SalesCorrected`, RET finds these returns and sets `refund_conflict`. The goods decision, the stock and the loss record **do not change**.
2. **Alert:** the owner gets an in-app alert (`refund_conflict`), one per replaced day, with the list of returns: product, quantity, date and refunded amount.
3. **Show the financial effect.** Each figure comes from the module that owns it, and only FIN shows profit. Example: an item sold for ₪50 that cost ₪30 (excl. VAT), refunded, and put back in stock:

| | Revenue | Cost of goods sold | Profit |
|---|---|---|---|
| Before the replacement | 50 − 50 = 0 | 30 − 30 = 0 | 0 |
| **Now, until the review** | **50** | **0** | **50, too high** |
| The refund did happen | 50 − 50 = 0 | 30 − 30 = 0 | 0 |
| The return was a mistake | 50 | 30 | 20 |

4. **Review:** the owner, or a permitted employee, chooses:
   - **The refund really happened:** SAL counts it again, as a manual refund.
   - **The return was a mistake:** it is cancelled (`status = cancelled`). RET removes the loss and INV reverses the goods movement in one transaction, with the past-day recalculation.
   - **Both are right** (for example, goods exchanged without money): it stays as it is, with a note (`conflict_note`).
- Until the review, the profit result of that day names the conflict, so it is never shown as complete.
- If a later file contains the refund again, the conflict closes by itself.
- If only the **quantity** of the refund changed, the same alert and review are used.
- Every step is audit-logged.
- On a day whose POS totals are already after refunds (`SALES_DAY.amounts_basis`), the refund row was never subtracted separately, so the effect on revenue is shown as 0.
