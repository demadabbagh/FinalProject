# Flow: Correct the sales of a past day

What happens when the sales of a past day change after later days were already recorded.
Related: UC-03, UC-07, FR-DAT-05, FR-DAT-06, FR-INV-12 to FR-INV-14, FR-INV-16, FR-RET-09, FR-RET-11, FR-RET-14, FR-RET-15, FR-RET-18, NFR-REL-06, NFR-REL-08.

```mermaid
%% render-size: 3600
%%{init: {"flowchart": {"wrappingWidth": 360, "rankSpacing": 34, "nodeSpacing": 40}}}%%
flowchart TD
    A(["A past day changes:<br/>sales replaced or corrected,<br/>a missing day imported late,<br/>a forgotten receipt entered,<br/>or the cost of a receipt corrected"]) --> B

    subgraph TX["One database transaction"]
        direction TB
        B["Lock the changed day or record, compare it with<br/>what was saved (by source key), keep every row that did not change"]
        B --> C{"Did a quantity or a<br/>purchase cost change?"}
        C -- "no: only a sales amount" --> SAVE["Save the change<br/>stock and costs are not touched"]
        C -- yes --> D{After the<br/>inventory start?}
        D -- "no: the opening count<br/>already reflects it" --> SAVE
        D -- yes --> E["Lock only the affected products,<br/>then read them from the first changed day until now"]
        SAVE --> J["Audit log<br/>+ store the event SalesCorrected<br/>if the sales changed"]
        E --> F["Keep the recorded facts:<br/>receipts, counted quantities, manual adjustments,<br/>transfers, waste, supplier returns<br/>(with the corrected value, if one was corrected)"]
        F --> G["Replay in time order and recalculate:<br/>batches of each sale (FEFO / FIFO),<br/>average cost, COGS, count differences,<br/>recovered shortages, automatic corrections"]
        G --> H["Mark the old calculated rows as replaced<br/>(kept as history) and save the new ones"]
        H --> I["Audit log: who, why, before and after<br/>+ store the event StockRecalculated,<br/>and SalesCorrected if the sales changed"]
    end

    I --> K([Saved, locks released])
    J --> K
    K --> R1["RET: loss values, count shortages,<br/>recoveries, returns whose refund disappeared"]
    K --> R2["FIN: clears its cache,<br/>profit is recalculated on request"]
    K --> R3["REC: refreshes open recommendations<br/>and outcomes"]
    K --> R4["FCS: refreshes the forecasts if the sales changed,<br/>uses the corrected history in the next training"]
    K --> R5["ALR: opens or closes alerts"]
    K --> R6["INV: same recalculation in the target store<br/>if the cost or origin of transferred units changed"]
```

## Notes

- **Example:** Monday's file is replaced, and milk changes from 30 to 50 units. Tuesday's and Wednesday's milk sales may now come from a newer batch, the average cost after Wednesday's receipt is different, and so is the profit of these days. Bread did not change, so nothing about bread is touched.
- **Correcting a purchase cost:** a receipt was entered with ₪50 instead of ₪5. No quantity changes, but the average cost, the cost of goods sold and the profit since that receipt were wrong, so they are recalculated. The old cost stays in the audit log. If goods of that receipt were sent back to the supplier, their original purchase cost and an estimated compensation change too. A compensation that was really received does not.
- **Facts win.** If 5 units of a batch were returned to the supplier on Thursday, a recalculated sale of Tuesday cannot use these 5 units. If that leaves too few units for the sales, an automatic correction covers the rest, as in any import.
- **A count ends the effect on the quantity.** After a count, the stock is what was counted. Only the count difference changes, and the cost may still change. With several counts in one day, the day's sales are shared between them again.
- **Work continues during a recalculation.** Only the affected products are locked. A receipt, count or waste entered for one of them waits, and is then saved on top of the new values. Two corrections of the same day run one after the other. Screens keep reading the previous saved state until the new one is complete.
- **A decided return whose refund disappeared** stays as it is, and the owner gets an alert with the financial effect and a review ([database/05](../database/05-returns-losses.md)).
- **Availability history and profit are not stored**, so they need no update: they are read from the rows in force.
- **Nothing is applied halfway.** If a step fails, everything is rolled back and the previous data stays. The import then follows its normal retry rules ([06](06-import-sales-flow.md)).
- **Speed:** the work grows with the number of changed products, not with the size of the store. It runs in the background, in the store's import order.
- The rules and columns are in [database/03](../database/03-inventory.md).
