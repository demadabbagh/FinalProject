# Sequence: Forecast training and refresh (per store)

Related: FR-FCS-01 to FR-FCS-14, NFR-PRF-03, NFR-SEC-11. One model per store, never trained on pooled data.

- **Training** builds a new model: monthly at first, later also by dynamic triggers.
- **Refresh** uses the model that already exists: after every successful sales import.

## 1. Training

```mermaid
sequenceDiagram
    autonumber
    participant SCH as Celery Beat<br/>(scheduler)
    participant Q as Redis queue
    participant ML as Celery ML worker
    participant DB as PostgreSQL (RLS)
    participant ST as Supabase Storage<br/>(folder of store 7)
    participant SA as Super Admin<br/>dashboard

    Note over SCH: Monthly at first.<br/>Later also dynamic triggers:<br/>accuracy drop, enough new<br/>data, pattern change.
    SCH->>Q: Enqueue "train store 7"
    Q->>ML: Run training job
    rect rgb(235, 245, 255)
        Note over ML,DB: One short transaction, SET LOCAL app.current_store_id = 7
        ML->>DB: Load store 7 history only<br/>(sales, promotions, returns, store occasions,<br/>working days / closures)
        ML->>DB: Load availability history from Inventory<br/>(available / out of stock / unknown)<br/>and the log of automatic stock corrections
    end
    ML->>ML: Out-of-stock days: demand not observed,<br/>never used as zero demand<br/>Unknown days: used, and flagged<br/>Stock corrections: an extra indicator,<br/>never read as a stock-out
    ML->>ML: Enough usable history for the store?
    alt not enough data (cold start)
        ML->>DB: New transaction, same store context:<br/>FORECAST_MODEL.status = not_enough_data
        Note over ML,DB: No forecasts are shown.<br/>Rules-based recommendations continue.
    else enough data
        ML->>DB: New transaction, same store context:<br/>new FORECAST_MODEL row, status = training
        Note over ML,DB: No transaction stays open during the training.<br/>The previous model stays active meanwhile.
        ML->>ML: Train LightGBM + baselines<br/>(Moving Average, Seasonal Naive)
        ML->>ML: Backtest with time-based split<br/>(same stock-out handling for all methods)
        ML->>ST: Save the model file
        rect rgb(235, 245, 255)
            Note over ML,DB: One short transaction, SET LOCAL app.current_store_id = 7
            ML->>DB: Save metrics and file path,<br/>mark the best model active, the old one retired
            loop each product with enough own history
                ML->>DB: Write FORECAST rows (dynamic horizon)<br/>with their limits, e.g. share of unknown days
            end
        end
        Note over ML: New products without<br/>enough history get no<br/>forecast (rules meanwhile)
    end
    SA->>DB: Read training status / metrics (no business data)
```

## 2. Refresh after an import

```mermaid
sequenceDiagram
    autonumber
    participant W as Celery worker<br/>(event delivery)
    participant Q as Redis queue
    participant ML as Celery ML worker
    participant DB as PostgreSQL (RLS)
    participant ST as Supabase Storage<br/>(folder of store 7)

    Note over W: Sales of store 7<br/>were imported<br/>or corrected
    W->>DB: FCS marks: the forecasts of store 7 need a refresh
    W->>Q: Enqueue "refresh store 7"<br/>(several events, one job)
    Q->>ML: Run refresh job
    ML->>DB: SET LOCAL app.current_store_id = 7,<br/>read the active model and the newest history
    alt no active model (cold start)
        Note over ML,DB: Nothing to refresh. Rules continue.
    else active model
        ML->>ST: Load the model file<br/>(a baseline model has no file)
        ML->>ML: Forecast the coming days<br/>with the same model, no training
        ML->>DB: New transaction, same store context:<br/>replace the FORECAST rows of the coming days
        Note over ML,DB: Forecasts of past days are kept,<br/>to measure the accuracy.
    end
```

## Notes

- **Availability is stated only when the data proves it.** With daily totals, a product that was sold down to zero ran out at an unknown hour, so that day is unknown. Sale times (transaction files now, POS API later) give the exact hour.
- **Sales history is required. Stock history is optional, but always used when it exists and is reliable.**
- **A new store's imported past** has unknown availability. A forecast can still be given if the other data is sufficient, and its limits are shown to the user.
- **Losses are not demand.** From Returns & Losses, the model uses only customer returns. Shortages, recovered units, waste and goods sent back to a supplier change the stock, and reach the model only through the availability history. Their costs never do.
- **Backtesting** also tests the handling of stock-outs: known demand is hidden on simulated stock-out days, and the forecast is compared with it.
- **The model file belongs to one store.** Its path starts with the store's folder, and the worker checks that the folder is the one of the current store before it reads or writes a file. The same model also answers the questions of the pricing scenarios ([09](09-pricing-scenarios-flow.md)).
- **If a training fails,** its row is marked `failed`, the Super Admin sees it as a technical problem, and the previous model keeps working.
- **Store context:** `SET LOCAL` ends with its transaction, so every transaction of the job sets it again ([05](05-security-overview.md)).
- A frozen store is neither trained nor refreshed.
