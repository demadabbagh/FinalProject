# ERD: Finance & VAT

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §5.7.
> Owning modules: **FIN**, except `VAT_RATE`, which is in the shared kernel (**KRN**).

```mermaid
%% render-size: 2400
erDiagram
    VAT_RATE {
        uuid id PK
        decimal rate
        date valid_from
        date valid_to "nullable"
    }
    EXPENSE_CATEGORY {
        uuid id PK
        uuid store_id FK
        string name "rent, electricity, labor..."
        bool is_labor "built-in category for labor cost"
    }
    EXPENSE {
        uuid id PK
        uuid store_id FK
        uuid category_id FK
        date date "the only day, when there is no period"
        date period_start "nullable: cost of a whole period"
        date period_end "nullable"
        decimal amount_excl_vat
        decimal vat_rate "historical rate"
        decimal vat_amount
        decimal amount_incl_vat
        bool vat_exempt "expenses not subject to VAT"
        bool vat_deductible "input VAT"
        string source "manual / recurring"
        uuid recurring_expense_id FK "nullable"
        uuid labor_cost_period_id FK "unique, only for a total labor cost"
    }
    RECURRING_EXPENSE {
        uuid id PK
        uuid store_id FK
        uuid category_id FK
        decimal amount_excl_vat
        bool vat_exempt "copied to each generated expense"
        bool vat_deductible "copied to each generated expense"
        string frequency "monthly..."
        date next_run_on
        bool active
    }

    EXPENSE_CATEGORY ||--o{ EXPENSE : "groups"
    EXPENSE_CATEGORY ||--o{ RECURRING_EXPENSE : "groups"
    RECURRING_EXPENSE |o--o{ EXPENSE : "generates"
```

## Profit and loss (excluding VAT)

| Line | Source |
|---|---|
| **Revenue** | SAL: sales (transaction lines or daily totals) − customer refunds |
| **Cost of goods sold** | INV: sale movements × the moving average cost at the time of the sale, minus the cost of goods returned by customers. For sales before the inventory start: `HISTORICAL_COST` |
| **Operating expenses** | FIN: manual and recurring expenses |
| **Labor cost** | One method per period: EMP (sum of the cost per employee) **or** FIN (the total entered as an expense) |
| **Losses** | RET: `LOSS_RECORD.net_loss`. Moving average cost, and for goods sent back to a supplier: original purchase cost − compensation. Includes theft and missing units from manual adjustments, minus shortages that were found again |
| **Cost method difference** | RET, only for goods sent back to a supplier: stock cost (moving average) − original purchase cost. Can be positive or negative |

Only FIN calculates profit. The other modules give it their figures, and never calculate a profit themselves.

## Rules captured

- Currency is **ILS only**. Money is stored as **decimal**, never float.
- Every VAT-relevant amount keeps the **incl. VAT**, **excl. VAT** and **VAT amount** values, plus the **historical rate** used.
- **VAT of sales** comes from SAL, already decided per row: POS data first, then exemptions, then the standard rate ([04](04-sales-import-promotions.md)). FIN never guesses a rate.
- **Showing sales with or without VAT** is a display choice in the dashboard and the reports, with the VAT amount separately. Profit is always calculated from the values excluding VAT, so the choice never changes it.
- **Every unit that leaves the stock has one place in the result:** a sale in COGS; waste, supplier returns, shortages, theft and missing units in losses; a transfer moves its cost to the other store; an entry error has no effect. A test checks this for every movement type.
- **Goods sent back to a supplier** ([05](05-returns-losses.md)):
  - The goods leave the stock at the moving average cost, but the net loss uses the original purchase cost. The cost method difference closes the gap: **net loss + difference = stock cost − compensation**. So the total cost of all goods stays equal to what was paid for them, minus what suppliers gave back.
  - Example: average ₪6, original cost ₪5, compensation ₪4. Net loss 1 + difference 1 = 2, and 6 − 4 = 2.
  - **Unknown original cost:** the two lines cannot be separated. The profit uses stock cost − compensation as one amount, shown as "supplier returns, original cost not known", and the net loss stays unknown.
  - **What names the result:** if the stock cost, the original purchase cost or the compensation is **estimated**, the result is «الربح التقديري». If one of them is **unknown**, the result is based on available data, and the return and the missing value are named. The rule is the same for all of them, also when the actual compensation is recorded and the original cost changes only the split between the two lines.
  - When the actual compensation is recorded, the profit of the day of the return is updated.
- Recurring expenses (for example, rent) are generated automatically by a scheduled background job. Each one takes the VAT settings of its recurring expense, and the VAT rate of its own date.
- **Labor cost is never counted twice:**
  - a labor expense must point to a `LABOR_COST_PERIOD` ([07](07-employees-labor-cost.md)), whose `method` is either `per_employee` or `total`;
  - FIN counts only the method of that period. Periods of a store cannot overlap.
- **Period costs are spread evenly over calendar days:**
  - an expense with `period_start` and `period_end` (rent, and any recurring or labor expense) belongs to all the days of that period. Labor cost uses the dates of its `LABOR_COST_PERIOD`;
  - a report takes `amount × days of the period inside the report ÷ days of the period`. Example: ₪6,000 rent for a 30-day month is ₪200 a day, and ₪1,400 in a 7-day report;
  - the result **states which costs were spread**. The share is calculated when the report is requested and is never stored, so a report of the full period always shows the exact amount;
  - an expense without a period stays on its `date`.
- A recurring expense is created at the **start** of the period it covers, so reports during the period already include its share.
- **Profit results are not stored.** They are calculated on request, so they are up to date as soon as missing data arrives or a past day is corrected. Only a cache has to be cleared, by the same events.
- **One moment in time:** a financial result reads sales, stock costs and losses from the same database snapshot (one read-only `REPEATABLE READ` transaction). It never mixes new sales with old costs while a past day is being recalculated. The cache key holds a version that the same events increase, so a result calculated before a change cannot be shown after it.
- **While updates are still running** (events of this store that were not delivered yet, read from the KRN outbox), the result says that some figures are being updated.

## Incomplete and estimated results

Every financial result carries: the value, its name, the missing items, the estimated items, the costs that were spread, and how much of the revenue the profit covers.

| Situation | Name shown |
|---|---|
| Some data is missing | Profit based on available data («الربح حسب البيانات المتوفرة») |
| Estimated costs were used | Estimated profit («الربح التقديري») |
| All required data is complete | Net profit («صافي الربح») |
| Missing **and** estimated | Both are stated |

- **Zero, unknown and estimated are different.** A real zero is shown as ₪0. An unknown value is shown as "not available".
- **Missing items that can be detected**, each reported by the module that owns the data:
  - SAL: business days with no imported sales;
  - INV: sold products with no known cost, and counts still waiting for that day's sales;
  - EMP: periods with active employees and no labor cost;
  - RET: customer returns still waiting for a decision, returns whose refund disappeared from the sales data and were not reviewed, and goods sent back to a supplier whose original purchase cost or compensation is unknown ([05](05-returns-losses.md)).
- **A product with no cost at all:** its revenue and cost are left out of the profit, and its sales stay in total revenue. The owner sees the product names and the reason, can enter the cost, and the result is recalculated.
- **Units added by an automatic stock correction** have no recorded receipt. Their cost is estimated, so the result is named «الربح التقديري» and lists the product and quantity until the owner confirms the cost. They count once, as cost of goods sold, and never as a purchase expense.
- **Unrecorded expenses and losses cannot be detected.** The result says it is based on recorded data, and the system never guesses.
- The same result object is used by reports, exported files, the assistant and every screen.
