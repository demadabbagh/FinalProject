# ERD: Forecasting, Recommendations & Smart Assistant

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §5.2, §5.10, §5.11.
> Owning modules: **FCS** (`FORECAST*`), **REC** (`RECOMMENDATION*`, `DECISION`, `PURCHASE_FOLLOW_UP`, `OUTCOME`), **AST** (`CHAT_*`, `PENDING_ACTION`).

```mermaid
%% render-size: 2400
erDiagram
    FORECAST_MODEL {
        uuid id PK
        uuid store_id FK "one model per store"
        string algorithm "lightgbm / moving_average / seasonal_naive"
        int version
        string status "not_enough_data / training / active / retired / failed"
        json metrics "backtesting accuracy vs baselines, incl. stock-out days"
        string trigger "monthly / dynamic"
        string file_path "nullable: trained model in Supabase Storage, in the store's own folder"
        datetime trained_at
    }
    FORECAST {
        uuid id PK
        uuid store_id FK
        uuid model_id FK
        uuid product_id FK
        date target_date "unique with store and product"
        decimal predicted_qty
        decimal lower_bound
        decimal upper_bound
        json basis "share of days with unknown availability, stock corrections, missing inputs"
        datetime created_at "last refresh"
    }
    RECOMMENDATION {
        uuid id PK
        uuid store_id FK
        string type "purchase / discount / pricing / promotion / stock_threshold / classification / product_status"
        uuid product_id FK "nullable"
        json payload "what / how much / when / which supplier..."
        string basis "rules / model"
        string confidence "uncertainty shown to the user"
        string status "open / decided / expired"
        datetime created_at
    }
    RECOMMENDATION_SCENARIO {
        uuid id PK
        uuid store_id FK
        uuid recommendation_id FK
        string scenario "keep_price / discount_x / return_to_supplier / promo_type..."
        decimal expected_units_sold
        decimal expected_units_returned
        decimal expected_revenue
        decimal expected_profit
        decimal expected_target_pct "nullable: effect on the sales target, from TGT"
        bool is_recommended
    }
    DECISION {
        uuid id PK
        uuid store_id FK
        uuid recommendation_id FK
        string action "accept / reject / modify / other_scenario"
        uuid chosen_scenario_id FK "nullable"
        json modifications
        string order_answer "nullable, purchases only: waiting / ordered / not_ordered"
        uuid decided_by FK
        datetime decided_at
        datetime applied_at "nullable: when the owning module applied the change"
    }
    PURCHASE_FOLLOW_UP {
        uuid id PK
        uuid store_id FK
        uuid decision_id FK "unique: an approved purchase recommendation"
        uuid product_id FK
        uuid supplier_id FK
        decimal ordered_qty "what the owner really ordered"
        date ordered_on
        date expected_on "from lead time and delivery days, editable"
        decimal received_qty "from the goods receipts"
        string status "on_the_way / received / closed_by_owner"
        uuid confirmed_by FK "the owner"
        datetime closed_at "nullable"
    }
    OUTCOME {
        uuid id PK
        uuid store_id FK
        uuid recommendation_id FK
        json actual_results "units sold / returned, profit..."
        decimal actual_profit "from FIN, nullable"
        datetime evaluated_at
    }
    CHAT_SESSION {
        uuid id PK
        uuid store_id FK
        uuid user_id FK
        string language "he / ar / en"
        datetime started_at
    }
    CHAT_MESSAGE {
        uuid id PK
        uuid store_id FK
        uuid chat_session_id FK
        string role "user / assistant"
        text content
        json attachments "tables / charts"
        datetime at
    }
    PENDING_ACTION {
        uuid id PK
        uuid store_id FK
        uuid chat_message_id FK
        string action_type "e.g. create_promotion, update_target"
        json parameters
        string status "awaiting_confirmation / confirmed / cancelled / executed"
        datetime confirmed_at
    }

    FORECAST_MODEL ||--o{ FORECAST : "produces"
    RECOMMENDATION ||--o{ RECOMMENDATION_SCENARIO : "compares"
    RECOMMENDATION ||--o| DECISION : "decided by owner"
    RECOMMENDATION_SCENARIO |o--o{ DECISION : "chosen in"
    DECISION ||--o| PURCHASE_FOLLOW_UP : "ordered as"
    RECOMMENDATION ||--o| OUTCOME : "evaluated as"
    CHAT_SESSION ||--|{ CHAT_MESSAGE : "contains"
    CHAT_MESSAGE ||--o| PENDING_ACTION : "proposes"
```

## Rules captured

- **One model per store**, trained only on that store's data. Its status is `not_enough_data` until there is enough history (cold start), and no forecast is shown before then.
- **Retraining** is monthly at first, then dynamic (accuracy, new data volume, pattern changes). If a training fails, its row is `failed` and the previous active model keeps working.
- **The trained model is a file** in Supabase Storage, in a folder of its own store. `file_path` is saved on the model row. The baselines need no file.
- **Refreshing forecasts:** after every successful sales import, the active model recalculates the coming days with the newest data, without training. Several events of one import lead to one refresh. Forecasts of days that already passed are kept, to measure the accuracy.
- **Stock-out days:** a day a product was out of stock is never used as "no demand", neither in LightGBM nor in the baselines. Days with **unknown** availability can be used, and the forecast states their share. Availability comes from INV ([03](03-inventory.md)).
- **Automatic stock corrections** are an extra indicator for the model (how often and by how much the recorded stock was too low). They are never read as a stock-out.
- **Corrected past data** is used by the next refresh with the same model, and by the next training. A large correction marks the model for retraining.
- **Purchase recommendations:** PUR calculates what, how much, when and from which supplier, and stores nothing. REC stores the result in `RECOMMENDATION` and follows it. REC has no purchase formula of its own.
- **Quantities on the way (`PURCHASE_FOLLOW_UP`):**
  - An approved recommendation is **not** an order. The row is created only when the owner confirms that the order was placed outside the system. It is a note about that order, not a purchase order: nothing is created or sent.
  - On the way = `ordered_qty − received_qty`, never below 0. REC gives it to PUR as an input of the calculation, so PUR still does not depend on REC.
  - `received_qty` is read again from the receipts of the same product and supplier since `ordered_on`, after every `GoodsReceived` or `StockRecalculated` event. With several open orders, the oldest is filled first.
  - Partial delivery: 50 ordered and 30 received leaves 20 on the way.
  - When `expected_on` passes, REC publishes `PurchaseDeliveryLate` and the owner gets an alert. Nothing is closed automatically: the owner enters a new date, or says that the rest will not arrive (`closed_by_owner`).
  - An approved recommendation without a confirmation (`order_answer = waiting`) stays "approved, not ordered yet". It does not count as on the way, and no second recommendation is created for the same need.
- **Profit in scenarios and outcomes** is calculated by FIN. REC has no profit formula of its own.
- **Sales-target suggestions are not here:** they belong to TGT ([09](09-targets-alerts-audit.md)).
- **Applying a decision:** after the owner approves, the module that owns the data makes the change (for example INV for a stock threshold, MD for a classification). Nothing is applied without approval.
- **Preferences ≠ success:** `DECISION` records preferences and `OUTCOME` records the actual results. The two are evaluated separately, so an accepted recommendation is not assumed to be a successful one. Learning is per store only.
- With little data, recommendations use `basis = rules` and show their uncertainty.
- The assistant runs an action **only** after `PENDING_ACTION.status = confirmed`.
