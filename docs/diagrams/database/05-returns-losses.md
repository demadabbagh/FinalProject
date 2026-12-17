# ERD: Returns & Losses

> Version 3, matches the approved dependency study (version 5, 2026-12-17). Covers intent.md §5.5.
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
        string decision "pending / restock / waste / return_to_supplier"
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
        string type "supplier_return / waste / customer_return / count_shortage"
        uuid product_id FK
        uuid batch_id FK "nullable"
        uuid supplier_id FK "for supplier_return"
        decimal qty
        decimal cost_excl_vat "qty x moving average cost, nullable"
        string cost_source "actual / estimated / unknown"
        decimal credit_amount "supplier credit: credit % x batch purchase price"
        decimal net_loss "cost - credit"
        uuid customer_return_id FK "nullable"
        uuid stock_count_line_id FK "nullable"
        uuid user_id FK
        datetime at
    }

    CUSTOMER_RETURN |o--o| LOSS_RECORD : "may become"
```

## Rules captured

- **Four loss types:**
  - return to supplier (credit according to the supplier policy: accepts?, credit %, window, max qty);
  - waste (no credit);
  - customer return;
  - stock-count shortage: only the part of the count difference that the day's sales do not explain. Nothing is recorded while the count line is `waiting_sales` ([03](03-inventory.md)).
- **Customer returns** wait for an employee decision: back to stock, waste, or return to supplier.
  - A refund recorded by SAL opens a `CUSTOMER_RETURN` with `decision = pending`.
  - Back to stock: no loss record.
  - Waste or return to supplier: one `LOSS_RECORD` with `type = customer_return`, linked through `customer_return_id`. What happened to it is `CUSTOMER_RETURN.decision`.
- **Loss value** uses the **moving weighted average cost** (the same method as COGS). The supplier credit is computed from the **batch purchase price**, according to the supplier policy.
- The financial loss is calculated for every loss type.
- Several counts of a product in one day give one shortage record per count, each for its own unexplained part.
- **After a past day is recalculated** (`StockRecalculated` event), RET updates the **cost** of the affected loss records and the quantity of count shortages. What people recorded (quantity lost, batch, decision) never changes. The update is audit-logged.

## Money and cost of a customer return

The refunded **money** belongs to SAL (`REFUND`), and the **goods** belong to RET. Each amount is counted once:

| Step | Revenue (SAL) | Cost of goods sold (INV) | Loss (RET) |
|---|---|---|---|
| Original sale | + price | + cost | – |
| Refund, goods decision still pending | − refund | no change | – |
| Back to stock | − refund | − cost (goods return to stock at their cost) | – |
| Waste | − refund | − cost | + cost |
| Return to supplier | − refund | − cost | + cost − supplier credit |

- The table is for days whose POS totals are **before refunds**. If the totals are already **after refunds** (`SALES_DAY.amounts_basis`), the refunded units, money and cost are already netted: back to stock needs no further movement, and waste only takes the unit out of stock as a loss.
- `LOSS_RECORD` never includes the refunded amount. It holds only the cost of the goods.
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
   - **The return was a mistake:** it is cancelled. RET removes the loss and INV reverses the goods movement in one transaction, with the past-day recalculation.
   - **Both are right** (for example, goods exchanged without money): it stays as it is, with a note (`conflict_note`).
- Until the review, the profit result of that day names the conflict, so it is never shown as complete.
- If a later file contains the refund again, the conflict closes by itself.
- If only the **quantity** of the refund changed, the same alert and review are used.
- Every step is audit-logged.
- On a day whose POS totals are already after refunds (`SALES_DAY.amounts_basis`), the refund row was never subtracted separately, so the effect on revenue is shown as 0.
