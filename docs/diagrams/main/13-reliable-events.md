# Sequence: Reliable events between modules

How an update reaches the other modules even if the system fails right after saving (Transactional Outbox).
Related: NFR-REL-06, NFR-REL-07. It uses only PostgreSQL, Redis and Celery, which are already in the stack.

```mermaid
%% render-size: 3000
sequenceDiagram
    autonumber
    participant MOD as Module that<br/>changes data<br/>(for example INV)
    participant DB as PostgreSQL (RLS)
    participant Q as Redis queue
    participant W as Celery worker
    participant BEAT as Celery Beat
    participant SA as Super Admin<br/>(system health)

    rect rgb(235, 245, 255)
        Note over MOD,DB: One transaction
        MOD->>DB: Save the change
        MOD->>DB: Save OUTBOX_EVENT + one EVENT_DELIVERY<br/>(pending) per consumer
        MOD->>DB: Commit
    end
    MOD-->>Q: After the commit: "deliver now"

    Note over MOD,Q: A crash here loses only the message.<br/>The event is already in the database.
    loop Every minute
        BEAT->>Q: "Look for deliveries that are due" (store by store)
    end

    Q->>W: Deliver
    W->>DB: SET LOCAL app.current_store_id, lock the delivery row
    alt already done, or locked by another worker
        W-->>DB: Skip
    else pending
        rect rgb(235, 245, 255)
            Note over W,DB: One transaction
            W->>DB: The consumer does its work<br/>(reads the current data from the owning module)
            W->>DB: EVENT_DELIVERY = done
            W->>DB: Commit
        end
    end

    alt temporary error
        W->>DB: Roll back, set the next attempt<br/>(longer wait each time)
    else lasting error (bug or bad data)
        W->>DB: Roll back, status = failed
        DB-->>SA: Shown as a technical problem, no business data
        SA->>Q: Run again after the fix
    end
```

## Rules

- **All events between modules go through the outbox.** There is one path, so nobody has to decide which event is important. The only events handled differently are `SalesRecorded` and `SalesCorrected` for INV, which run inside the same transaction as the sales.
- **Nothing is lost.** An event is stored together with its change: both are saved, or neither. A delivery row stays until the consumer succeeds. Temporary errors are retried without giving up, with a growing wait up to a fixed maximum.
- **Nothing is applied twice.** There is one delivery row per event and consumer, and the consumer's work is committed together with `done`. If the worker crashes before the commit, neither is saved.
- **One consumer does not block another.** If alerts fail, finance and returns are still updated.
- **Order does not matter.** An event says *what changed* (store, products, days), not the new values. The consumer reads the current data from the owning module, so a late event gives the same result.
- **Heavy work is not done inside a delivery.** For example, FCS only marks its model for retraining, and the training job picks it up.
- **The user knows.** While a store has undelivered events, financial results say that some figures are being updated.

## Who reacts to what

| Event (from) | Consumers |
|---|---|
| `SalesRecorded`, `SalesCorrected` (SAL) | INV, in the same transaction. After saving: RET (closes pending returns and finds conflicts when a refund disappeared), FIN (cache), REC, FCS |
| `RefundRecorded` (SAL), from a file or entered manually | RET (opens a customer return that waits for a goods decision), FIN (cache) |
| `SalesHoursConflict` (SAL): sales on a closed day or hour | ALR |
| `StockRecalculated`, `NegativeStockFixed`, `CountSettled`, low stock, near expiry (INV). `StockRecalculated` is also sent when a missing or estimated cost is entered or confirmed | RET (loss values, shortages), FIN (cache), REC, FCS, ALR; INV itself for the target store of a transfer |
| Loss recorded or updated, `RefundConflictFound` (RET) | FIN (cache), REC, ALR |
| Labor cost recorded (EMP) | FIN (cache) |
| Incomplete product (MD), target behind (TGT), import stopped (IMP), support access requested (PLT) | ALR |

A consumer always depends on the module that sends the event, in the direction of [11-module-dependencies.md](11-module-dependencies.md). The outbox adds no dependency: modules only talk to KRN.

## What was not added

No message broker, no new service and no new library. If a module is separated one day, the same table can feed a broker without changing the modules.
