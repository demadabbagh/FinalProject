# Sequence: Forecast model training (per store)

Related: FR-FCS-01 to FR-FCS-12, NFR-PRF-03. One model per store, never trained on pooled data.

```mermaid
sequenceDiagram
    autonumber
    participant SCH as Celery Beat (scheduler)
    participant Q as Redis queue
    participant ML as Celery ML worker
    participant DB as PostgreSQL (RLS)
    participant SA as Super Admin dashboard

    Note over SCH: Monthly at first.<br/>Later also dynamic triggers:<br/>accuracy drop, enough new data,<br/>sales-pattern change.
    SCH->>Q: Enqueue "train store 7"
    Q->>ML: Run training job
    ML->>DB: SET LOCAL app.current_store_id = 7
    ML->>DB: Load store 7 history only<br/>(sales, promotions, returns, store occasions,<br/>working days / closures)
    ML->>DB: Load availability history from Inventory<br/>(available / out of stock / unknown)<br/>and the log of automatic stock corrections
    ML->>ML: Out-of-stock days: demand not observed,<br/>never used as zero demand<br/>Unknown days: used, and flagged<br/>Stock corrections: an extra indicator,<br/>never read as a stock-out
    ML->>ML: Enough usable history for the store?
    alt not enough data (cold start)
        ML->>DB: FORECAST_MODEL.status = not_enough_data
        Note over ML,DB: No forecasts are shown.<br/>Rules-based recommendations continue.
    else enough data
        ML->>DB: FORECAST_MODEL.status = training
        ML->>ML: Train LightGBM + baselines<br/>(Moving Average, Seasonal Naive)
        ML->>ML: Backtest with time-based split<br/>(same stock-out handling for all methods)
        ML->>DB: Save metrics, mark best model active
        loop each product with enough own history
            ML->>DB: Write FORECAST rows (dynamic horizon)<br/>with their limits, e.g. share of unknown days
        end
        Note over ML: New products without enough history<br/>get no forecast (rules meanwhile)
    end
    SA->>DB: Read training status / metrics (no business data)
```

## Notes

- **Availability is stated only when the data proves it.** With daily totals, a product that was sold down to zero ran out at an unknown hour, so that day is unknown. Sale times (transaction files now, POS API later) give the exact hour.
- **Sales history is required. Stock history is optional, but always used when it exists and is reliable.**
- **A new store's imported past** has unknown availability. A forecast can still be given if the other data is sufficient, and its limits are shown to the user.
- **Backtesting** also tests the handling of stock-outs: known demand is hidden on simulated stock-out days, and the forecast is compared with it.
