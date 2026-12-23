# Flow UC-03: Import sales file

Actor: **Owner / permitted employee**, at the end of each business day. Related: FR-DAT-01, FR-DAT-02, FR-DAT-04, FR-DAT-05, FR-DAT-07 to FR-DAT-15, FR-INV-03, FR-INV-07, FR-INV-10 to FR-INV-16, FR-RET-03, FR-RET-06, FR-RET-09, FR-RET-13, FR-FIN-21, FR-FCS-13, NFR-REL-06, NFR-REL-08.

```mermaid
%% render-size: 3600
%%{init: {"flowchart": {"wrappingWidth": 340, "rankSpacing": 32, "nodeSpacing": 45}}}%%
flowchart TD
    A([User uploads CSV / Excel from POS]) --> B["Save original file in Supabase Storage<br/>create IMPORT_JOB<br/>(outside any transaction)"]
    B --> C[Background job: validate file<br/>detect granularity:<br/>transactions or daily totals]
    C --> D{Valid file?}
    D -- no --> E([Show errors, nothing imported])
    D -- yes --> F{Same file or overlapping<br/>period already imported?}
    F -- yes --> G{User decision}
    G -- cancel --> H([Import cancelled])
    G -- "skip / replace" --> K
    F -- no --> K["Split into batches of<br/>full business days, in date order<br/>(one import at a time per store)"]
    K --> NB[Take the next batch]

    subgraph TX["One database transaction per batch"]
        direction TB
        R0["Replace mode only: compare with the saved day,<br/>change only the rows that are different"]
        R0 --> L{"For each row:<br/>product known in this store?"}
        L -- no --> M[Link the owner's definition<br/>or create an incomplete product]
        L -- yes --> N
        M --> N["Record sale or refund<br/>VAT: from the file, else exemption,<br/>else the rate of the sale date<br/>promotion link, unique source key"]
        N --> RF{Sale or refund?}
        RF -- "refund: goods wait for<br/>a decision (UC-07)" --> Z
        RF -- sale --> S{Sale after the<br/>inventory start?}
        S -- "no, or no opening count yet" --> Z[No stock deduction]
        S -- yes --> PD{"Replaced day, later days<br/>or a count already recorded?"}
        PD -- yes --> RC["Recalculate the affected products<br/>from this day until now<br/>(same FEFO / FIFO, count matching<br/>and automatic correction)"]
        PD -- no --> O[Take units out of stock<br/>FEFO if expiry, else FIFO]
        O --> P{Sold qty > recorded stock?}
        P -- yes --> Q[Automatic correction:<br/>add the missing units, deduct the full sale,<br/>stock ends at 0]
        P -- no --> EV
        Q --> EV
        RC --> EV
        Z --> EV[Store events for the other modules]
        EV --> U["Mark batch as succeeded<br/>(its time is now the last successful import)"]
    end

    NB --> R0
    U --> OK{Transaction saved?}
    OK -- yes --> MORE{More batches?}
    MORE -- yes --> NB
    MORE -- no --> W["Import summary<br/>+ audit log"]
    W --> AL([Sales & stock updated<br/>alerts, forecast refresh and<br/>other updates run after saving])

    OK -- "no: rolled back" --> ERR{Temporary error?}
    ERR -- "yes, fewer than 3 retries" --> WAIT[Wait longer each time] --> R0
    ERR -- "yes, after 3 retries" --> STOP
    ERR -- "no: data or format error" --> STOP["Stop at this batch<br/>earlier batches stay saved<br/>alert owner with a clear reason"]
    STOP --> FIX([Owner fixes the cause<br/>and retries from this batch])
    FIX --> NB
```

## Notes

- **Skip** imports only the days that were not imported before. **Replace** compares the repeated days with what was saved, and changes only the rows that are different.
- **A past day that changes** (replaced, or imported late) recalculates the affected products from that day on: [12-past-sales-correction.md](12-past-sales-correction.md). This is decided **before** any unit is taken out, so a late day is never compared with today's stock, and no false automatic correction or alert is created.
- **Last successful import time** moves forward with every batch that succeeds, even if the import stops later, because the stock already includes that batch.
- **Counts made during the day**, one or several, are matched with that day's sales, so the same units are not deducted twice ([database/03](../database/03-inventory.md)).
- **Working while an import runs:** a batch locks the products it changes until it is saved. A receipt, count or waste entered for one of them waits a moment and then uses the new stock. Nothing is overwritten.
- **Nothing is counted twice.** A batch that succeeded is never run again, and the unique source key of every sale and stock movement blocks duplicates in the database.
- **Why date order:** FEFO depends on the order of days. Running a later day before a failed one would take units out of the wrong batch.
- **Stores do not wait for each other:** files of different stores run in parallel. Inside one store, imports run one at a time.
- **Sales before the opening count** (a new store's history) are saved for analysis, forecasting and finance. They never change stock, and no past stock, receipt date or expiry date is invented for them.
- **Daily totals on the day of the opening count:** the count is recorded as before opening (that day's sales are deducted) or after closing (they are not). An exact time during the day is only for stores whose files have sale times.
- **Alerts after saving:** unknown product, sale on a closed day or hour, units added by an automatic correction (product and quantity), a decided return whose refund is no longer in the replaced file, import stopped. The message to the owner has no technical or sensitive details.
- **Refunds in the file** are saved in Sales, and open a pending customer return (UC-07). They never change stock by themselves: the stock changes only when someone decides what happens to the goods.
- **VAT:** the actual VAT data in the file is used when it exists. Otherwise the store or product exemption, and then the standard rate of the sale date ([database/04](../database/04-sales-import-promotions.md)).
- **Forecasts** of the store are refreshed once after the import, with the same trained model ([07](07-forecast-training-sequence.md)).
- **POS API later:** only the first steps change (an adapter receives the data instead of a file). Everything inside the transaction stays the same.
