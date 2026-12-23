# Module dependencies

How the system is divided into modules, which module needs which, and which module owns each table.
Source: [intent.md §3.3](../../../intent.md), and the team's decisions D1 to D53 in the dependency study (2026-12-17 to 2026-12-23).

- **Modular Monolith:** one application and one database, divided into **17 modules**: the 13 services, plus KRN, PLT, MD and IMP.
- **All 13 services are always on** for every store, with equal priority. "Optional" below never means less important. It only describes what happens when data is missing.

## 1. Dependency diagram

An arrow goes from the module that **needs** something to the module that **owns** it. Drawn arrows are the **required** dependencies. **Optional** ones are written inside each box. Everything points to a lower layer, or to an earlier module in the same layer, so there is no cycle.

Not drawn, to keep it readable:
- every module uses **KRN** and **PLT**;
- PRM, SAL, INV, RET, FCS, PUR, REC and IMP also require **MD**.

```mermaid
%% render-size: 2800
%%{init: {"flowchart": {"wrappingWidth": 300, "rankSpacing": 45, "nodeSpacing": 35}}}%%
flowchart TB
    subgraph L5["Layer 5: entry & consumers"]
        direction LR
        IMP["<b>IMP</b> Import<br/>optional: SAL, INV, PRM"]
        RPT["<b>RPT</b> Reporting<br/>optional: 9 modules"]
        ALR["<b>ALR</b> Alerts<br/>optional: events of 8 modules"]
        AST["<b>AST</b> Smart Assistant<br/>optional: all modules"]
    end
    subgraph L4["Layer 4: planning & intelligence"]
        direction LR
        REC["<b>REC</b> Smart Recommendations<br/>optional: FCS, PUR, TGT, FIN, PRM, RET"]
        FIN["<b>FIN</b> Financial Calculations<br/>optional: SAL, INV, RET, EMP"]
        TGT["<b>TGT</b> Sales Targets<br/>optional: FCS"]
        PUR["<b>PUR</b> Purchase Management<br/>optional: FCS, SAL"]
        FCS["<b>FCS</b> Demand Forecasting<br/>optional: INV, PRM, RET"]
    end
    subgraph L3["Layer 3: operations"]
        RET["<b>RET</b> Returns & Losses<br/>optional: SAL (refunds)"]
        INV["<b>INV</b> Inventory Management<br/>optional: SAL (sales events)"]
    end
    subgraph L2["Layer 2: facts"]
        direction LR
        SAL["<b>SAL</b> Sales Analysis<br/>optional: PRM"]
        PRM["<b>PRM</b> Promotions & Discounts"]
        EMP["<b>EMP</b> Employee Management<br/>optional: MD"]
    end
    subgraph L1["Layer 1: foundation"]
        direction LR
        MD["<b>MD</b> Master Data"]
        PLT["<b>PLT</b> Platform, users & permissions"]
    end
    KRN["Layer 0: <b>KRN</b> Shared kernel"]

    L5 ~~~ L4
    REC --> INV
    REC --> SAL
    PUR --> INV
    TGT --> SAL
    FCS --> SAL
    RET --> INV
    FIN ~~~ RET
    INV ~~~ SAL
    INV ~~~ EMP
    L2 ~~~ L1
    MD --> PLT
    L1 ~~~ KRN
```

## 2. The 13 services

| # | Service (intent.md) | Module | What it gives the others or the user |
|---|---|---|---|
| 1 | Sales Analysis (§5.1) | SAL | Sales, revenue and refunds; which days are missing |
| 2 | Demand Forecasting (§5.2) | FCS | Expected demand, or "not enough data" |
| 3 | Inventory Management (§5.3) | INV | Stock, batches, costs, availability history, dead stock |
| 4 | Purchase Management (§5.4) | PUR | What to order, how much, when, from whom |
| 5 | Returns & Losses (§5.5) | RET | State of returned goods, losses |
| 6 | Sales Targets (§5.6) | TGT | Targets, achievement, suggested targets |
| 7 | Financial Calculations (§5.7) | FIN | Profit and loss, margins, expenses |
| 8 | Reporting (§5.8) | RPT | Reports in the app, PDF and Excel, and the dashboard that compares the owner's stores |
| 9 | Employee Management (§5.9) | EMP | Employees, attendance, shifts, labor cost |
| 10 | Smart Recommendations (§5.10) | REC | Recommendations, scenarios, decisions, outcomes, learning |
| 11 | Smart Assistant (§5.11) | AST | Answers and confirmed actions in three languages |
| 12 | Promotions & Discounts (§5.12) | PRM | Promotion and discount data |
| 13 | Alerts (§5.13) | ALR | In-app alerts to the right people |

## 3. Dependency matrix

A row depends on a column. **H** = required (hard), **S** = optional (soft), empty = no dependency. Rows and columns are in layer order, so every letter is below the diagonal: this proves that there is no cycle.

| ↓ depends on → | PLT | MD | PRM | SAL | EMP | INV | RET | FCS | PUR | TGT | FIN | REC | IMP | RPT |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **MD** | H |  |  |  |  |  |  |  |  |  |  |  |  |  |
| **PRM** |  | H |  |  |  |  |  |  |  |  |  |  |  |  |
| **SAL** |  | H | S |  |  |  |  |  |  |  |  |  |  |  |
| **EMP** | H | S |  |  |  |  |  |  |  |  |  |  |  |  |
| **INV** |  | H |  | S |  |  |  |  |  |  |  |  |  |  |
| **RET** |  | H |  | S |  | H |  |  |  |  |  |  |  |  |
| **FCS** |  | H | S | H |  | S | S |  |  |  |  |  |  |  |
| **PUR** |  | H |  | S |  | H |  | S |  |  |  |  |  |  |
| **TGT** |  |  |  | H |  |  |  | S |  |  |  |  |  |  |
| **FIN** |  |  |  | S | S | S | S |  |  |  |  |  |  |  |
| **REC** |  | H | S | H |  | H | S | S | S | S | S |  |  |  |
| **IMP** |  | H | S | S |  | S |  |  |  |  |  |  |  |  |
| **RPT** |  |  |  | S | S | S | S | S | S | S | S | S |  |  |
| **ALR** | H | S |  | S |  | S | S |  |  | S |  | S | S | S |
| **AST** | H | S | S | S | S | S | S | S | S | S | S | S | S | S |

Between the business modules there are **14 required** and **23 optional** dependencies (not counting PLT, RPT, ALR and AST). No module has a required dependency on FCS, REC, RPT, ALR or AST, which keeps the system useful from day one.

## 4. Why each dependency exists

Nature: **D** = data, **Svc** = a calculation or command, **Evt** = event. KRN and PLT are used by all, and are listed only where more than permissions is needed.

| From | To | Type | Nature | Why | If the other side is missing or has no data |
|---|---|---|---|---|---|
| MD | PLT | H | D | Every definition belongs to an owner or a store | Nothing works (foundation) |
| PRM | MD | H | D | A promotion covers products or categories | No promotion can be defined |
| SAL | MD | H | D | A sale line points to a product | Sales cannot be saved |
| SAL | PRM | S | D | Link a sale line to the promotion applied | Sales are saved without the link |
| EMP | PLT | H | D | Link an employee to their membership and account | An employee without a login (allowed) |
| EMP | MD | S | D | Shift scheduling respects working hours and closures | Shifts are planned without the store calendar |
| INV | MD | H | D | A batch is of a product, from a supplier | No batch can be created |
| INV | SAL | S | Evt | Deduct stock when sales are recorded, and recalculate when past sales are corrected, in the same transaction | Stock is managed manually |
| RET | INV | H | D + Svc + Evt | A loss takes units out of a batch, a restock puts them back. Loss values follow a recalculation, shortages follow a settled count, and theft or missing units follow a manual adjustment. INV also gives the original purchase cost of goods sent back to a supplier, and the earlier shortage that found units cancel | No loss can be recorded |
| RET | MD | H | D | The supplier's returns policy (compensation %) | No supplier return decision |
| RET | SAL | S | D + Svc + Evt | A customer refund (money) opens a return that waits for a goods decision. A refund that disappears after the decision opens a conflict for the owner, and SAL counts it again if the owner confirms it | Customer returns are recorded without the refund link |
| FCS | SAL | H | D | Sales history is the basis of the forecast | "Not enough data" |
| FCS | MD | H | D | Products, store calendar, holidays | No training |
| FCS | INV | S | D | Availability history: stock-out vs low demand, and the log of automatic corrections | Availability is "unknown", stated, lower confidence |
| FCS | PRM | S | D | Effect of promotions on demand | Less accurate, stated |
| FCS | RET | S | D | Correct demand with returns | Less accurate, stated |
| PUR | INV | H | D | Current stock, batches, effective purchase price | No purchase recommendation |
| PUR | MD | H | D | Suppliers, lead time, delivery days, product status | No purchase recommendation |
| PUR | FCS | S | Svc | Expected demand | Rules: threshold and supply schedule |
| PUR | SAL | S | D | Recent sales velocity | Rules based on stock only |
| TGT | SAL | H | D | Actual sales for the achievement % | A target cannot be tracked |
| TGT | FCS | S | Svc | Suggested target | Suggestion from the recent average, or manual entry |
| FIN | SAL | S | D | Revenue, refunds, and which days are missing | Calculates the rest and names the missing revenue |
| FIN | INV | S | D | Cost of goods sold, with its source (actual / estimated / unknown) | Names the products without a cost |
| FIN | RET | S | D | Losses, and the cost method difference of goods sent back to a supplier, each with its source (actual / estimated / unknown) | Losses line shows "not available" |
| FIN | EMP | S | D | Labor cost per period and its recording method | Names the missing period, or uses the total entered as an expense |
| REC | INV | H | D + Evt | Stock, expiry, cost, and the original purchase cost for the return scenario. Goods receipts lower the quantities on the way | No recommendations |
| REC | MD | H | D | Product, supplier, policy | No recommendations |
| REC | SAL | H | D | Sales velocity and effect | No recommendations |
| REC | FCS | S | Svc | Expected demand in each scenario | Financial rules, uncertainty stated |
| REC | PRM | S | D | Promotion history for impact analysis | No promotion analysis |
| REC | RET | S | D | Loss history | Evaluation without past losses |
| REC | PUR | S | Svc | Result of the purchase calculation. REC gives the quantities on the way as an input (one direction only) | No purchase recommendations, the rest works |
| REC | TGT | S | D | Effect of a promotion or price scenario on the sales target (intent.md §5.12) | Scenarios are shown without the effect on the target |
| REC | FIN | S | Svc | Profit of each scenario and of the actual outcome, without a second formula | Scenarios show units and revenue, profit "not available" |
| IMP | MD | H | Svc | Create an incomplete product, update prices | No import |
| IMP | SAL | S | Svc | Deliver sales and refunds | This file type is not available |
| IMP | INV | S | Svc | Deliver goods receipts | This file type is not available |
| IMP | PRM | S | Svc | Deliver promotions | This file type is not available |
| ALR | PLT | H | D + Evt | Recipients and permissions. A support access request is shown to the owner | No alerts |
| ALR | INV / SAL / TGT / MD / RET / REC / IMP / RPT | S | Evt | Source of alerts | No alerts from that source |
| AST | PLT | H | D | The user's permissions | No assistant |
| AST | all modules | S | Svc | Tools registered in the tool registry | "Not available" for that data |
| RPT | SAL / EMP / INV / RET / FCS / PUR / TGT / FIN / REC | S | D | Figures from the owning module | Section "not available", or shown with its completeness |

## 5. How modules talk

- **Direct calls** (public queries and commands) when the result is needed now.
- **Events** for side effects: alerts, refreshing recommendations, retraining, loss values, clearing the finance cache. They run after the data is saved, and are never lost: KRN stores each event in the same transaction as the change (Transactional Outbox) and delivers it until it succeeds. See [13-reliable-events.md](13-reliable-events.md).
- **One exception:** INV reacts to `SalesRecorded` and `SalesCorrected` **inside** the same transaction as the sales, for each import batch. If the stock deduction fails, the sales are rolled back too.
- **Screens combine modules in the frontend.** For example, the sales screen asks SAL for sales, FIN for profit and INV for dead stock; the purchases screen asks PUR for the calculation, and REC for the recommendation and the quantities on the way; the promotions screen asks PRM for the data and REC for the analysis. All of them use **batch queries** (a list of products in one call).
- **Cross-store dashboard (RPT):** RPT asks the owning modules for the figures of each store separately, with that store's context, and shows them side by side. It calculates no business figure, and only the owner sees it.
- **Large reports (RPT):** a background job writes the file, `REPORT_EXPORT` keeps the request, and an event tells ALR to alert the user who asked. RPT asks PLT for the current permissions at every download: the owner can open every file of the store, an employee only files whose every section they may view.
- **One place for two rules that several modules need:** the original purchase cost of returned goods, and the matching of found units with earlier shortages, are both in INV, because INV owns batches and costs. RET, FIN, REC and RPT only read the result, in the existing direction, so no dependency was added.
- **Simulator (outside the 17 modules):** a separate tool in its own folder. It uses only the public interfaces, no module imports it, and it runs only on demo stores.
- **Module Registry** (in the code): each module registers its name, its function codes for permissions (shared definitions have their own code, separate from the store's own data), and its tools for the assistant. `is_enabled` always returns true for now.

## 6. Table ownership

Only the owning module reads or writes its tables directly.

| Module | Tables |
|---|---|
| KRN | `VAT_RATE`, `AUDIT_LOG`, `OUTBOX_EVENT`, `EVENT_DELIVERY` |
| PLT | `USER`, `STORE`, `STORE_MEMBERSHIP`, `PERMISSION`, `INVITATION`, `SUPPORT_ACCESS_GRANT` |
| MD | `CATALOG_PRODUCT`, `CLASSIFICATION_RULE`, `HOLIDAY`, `CATEGORY`, `PRODUCT`, `SUPPLIER`, `STORE_PRODUCT`, `STORE_SUPPLIER`, `PRODUCT_SUPPLIER`, `SUPPLIER_PRICE`, `STORE_HOURS`, `STORE_CLOSURE`, `STORE_OCCASION` |
| PRM | `PROMOTION`, `PROMOTION_ITEM` |
| SAL | `SALES_DAY`, `SALE_TRANSACTION`, `SALE_LINE`, `DAILY_SALES`, `REFUND` |
| EMP | `EMPLOYEE`, `ATTENDANCE`, `SHIFT`, `LABOR_COST_PERIOD`, `EMPLOYEE_COST` |
| INV | `INVENTORY_START`, `GOODS_RECEIPT`, `BATCH`, `PRODUCT_COST`, `HISTORICAL_COST`, `STOCK_MOVEMENT`, `STOCK_COUNT`, `STOCK_COUNT_LINE`, `STOCK_ADJUSTMENT`, `STOCK_TRANSFER`, `STOCK_THRESHOLD` |
| RET | `CUSTOMER_RETURN`, `LOSS_RECORD` |
| FCS | `FORECAST_MODEL`, `FORECAST` |
| PUR | none: it calculates and stores nothing |
| TGT | `SALES_TARGET` |
| FIN | `EXPENSE_CATEGORY`, `EXPENSE`, `RECURRING_EXPENSE` |
| REC | `RECOMMENDATION`, `RECOMMENDATION_SCENARIO`, `DECISION`, `PURCHASE_FOLLOW_UP`, `OUTCOME` |
| IMP | `SALES_SOURCE`, `IMPORT_JOB`, `IMPORT_BATCH` |
| RPT | `REPORT_EXPORT` (requests and files only: every figure is read from the owning modules) |
| ALR | `ALERT`, `ALERT_SUBSCRIPTION`, `ALERT_RECIPIENT` |
| AST | `CHAT_SESSION`, `CHAT_MESSAGE`, `PENDING_ACTION` |

**Foreign keys between modules** go only in the dependency direction. Where a key would go against it, the row keeps an id without a foreign key:

| Link | Why there is no foreign key | How it stays valid |
|---|---|---|
| Sales, receipts, promotions → import batch (`source_ref`) | IMP depends on these modules, not the other way around | Written in the same transaction, the store is checked by the owning module, and an automated test checks every reference |
| `STOCK_MOVEMENT` → the row that caused it (`ref_table`, `ref_id`) | INV does not know RET | Written in the same transaction as its cause |
| `AUDIT_LOG` → store, user and entity | KRN depends on no module | Written by the server only, append-only |
| `OUTBOX_EVENT`, `EVENT_DELIVERY` → store | KRN depends on no module. Consumers register by name when the application starts | Written by the server only, in the same transaction as the change |

## 7. Automated checks

| Tool | What it checks |
|---|---|
| **Import Linter** | Imports between modules: layers, no import of another module's models, PUR never imports REC, no module imports the simulator |
| **pytest** | What Import Linter cannot see: direction of foreign keys, one owner per table, `source_ref` validity, store isolation of every interface, security, transactions, recalculation, concurrent stock operations, event delivery and integration |

Each rule is checked in one tool only.
