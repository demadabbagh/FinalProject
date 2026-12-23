# Project Intent: Smart Supermarket Management Platform

> This is the source of truth for **what** we are building and **why**.
> Any feature, design or code that is not covered here must be confirmed with the team before work starts.
>
> **Rule:** any question related to the project idea, requirements or scope must be asked to the team as a **multiple-choice question**, never decided independently. Each answer is recorded in this file.

## 1. Vision

A smart, data-driven **web app** that helps supermarket owners run their business and make better managerial, financial and commercial decisions. It works from analysis, forecasts and recommendations instead of guesswork.

The platform is **not a POS (cashier) system**. It imports sales data from external POS systems, allows manual entry of extra data, and on top of that provides analysis, forecasting, inventory and purchasing management, sales targets, financial calculations, employee management, reports and smart recommendations.

## 2. Objectives

- Increase profits.
- Reduce financial losses.
- Improve inventory and purchasing management.
- Reduce returns to suppliers (החזרות) and expired stock.
- Improve sales performance.
- Improve financial and commercial planning.
- Support decisions with data instead of guesswork.

### 2.1 Target Market
- **Small and medium supermarkets**: single-owner shops or owners with a few branches, without data analysts or expensive ERP systems.

### 2.2 Differentiators
- **Not a POS replacement**: a smart layer on top of any existing POS. The store changes nothing in how it sells.
- **One model per store**: forecasts and recommendations are personalized per store, with data and AI models fully isolated.
- **Continuous learning** from the store's data, the owner's decisions, and the actual outcomes of those decisions.
- **Financial scenario comparison**: explained recommendations that show the alternatives and the ₪ impact of each decision. The final decision always stays with the owner.
- **Useful from day one**, even before there is enough data to train the AI.
- **One integrated system**: inventory, purchasing, sales, returns, finance, sales targets and reports in one place.
- **Per-store customization** of permissions, thresholds, targets, forecasts and recommendations.
- **Built for the local market**: Hebrew, Arabic and English; holidays of all communities; Israeli VAT rules.

### 2.3 Success Criteria (KPIs)
- Demand and sales **forecast accuracy** compared with traditional forecasting methods (baselines).
- Lower **quantity and value** of waste and supplier returns.
- Fewer **stock-outs** and less **overstock**.
- Higher **profit** and lower financial losses.
- Better **quality of recommendations** and management decisions.
- **Model improvement over time** as data accumulates and the model is retrained.
- Measured with test data and simulation, comparing store management **with vs. without** the system's recommendations under equal conditions.
- **Target values are set later**, from actual data and experiments. No success percentages are assumed in advance.

### 2.4 Validation Approach
- **Backtesting:** train and test the AI models on historical data with a **time-based split**, and compare accuracy with traditional methods.
- **Simulation:** a **virtual supermarket** built from realistic public and generated data, used to exercise every feature and to simulate decisions with and without the system's recommendations. Compare profit and losses, returns, waste, stock-outs and forecast accuracy.
- If no suitable historical data is available, validation relies on the **simulator**.
- The simulator exists in **two forms**:
  - a **development and testing tool** (data generation and simulation runs, not visible to users);
  - a **Super Admin demo screen** that creates a demo store, runs the simulation, and shows the with/without comparison (used in the final presentation).
- The simulator is a **separate tool**, not one of the 17 modules. It uses only the public interfaces of the modules, and works **only on demo stores** with generated data.
- A **field test** with a real supermarket is a bonus if one becomes available. Project success and delivery do **not** depend on it.

### 2.5 Day-One Usefulness (Cold Start Principle)
- The system must be **usable and useful from day one**, without requiring enough history to train AI.
- Management, finance, reports, inventory, purchasing and employee functions run on **conventional logic and calculations**.
- **Initial recommendations** come from financial rules, central reference lists, product attributes and whatever data is available, and they **state their limitations**.
- As data accumulates, the store's model is trained and forecasts and recommendations improve gradually, learning from the owner's decisions and their actual outcomes.
- The system must **never present forecasts that the data does not support**.
- Core functions must **never be blocked** because an AI model is not ready.
- **Inventory management starts with a mandatory opening stock count** (see 5.3). Everything that does not need stock quantities (sales analysis, forecasting from imported history, finance, targets, employees) works before it.

## 3. Platform Model

### 3.1 Multi-tenant SaaS
- The platform serves **many supermarkets**.
- A store owner can own **more than one store**.
- **Every store's data is fully isolated**: sales, inventory and batches, purchase and selling prices, supply terms, expenses and finance, employees, permissions, AI models, forecasts, recommendations, targets, alert thresholds and classifications.
- A store owner sees only their own stores. Employees see only what they are granted.
- An owner with several stores gets a **cross-store dashboard** that compares and aggregates their stores. The stores' underlying data stays separate. The dashboard is part of Reporting (5.8).
- **Shared definitions between one owner's stores:** the basic definitions of **products and suppliers** are shared.
  - The owner defines a product once and chooses which of their stores sell it.
  - This supports comparing stores and transferring stock between them.
  - Everything else stays per store (see the isolation list above).
  - Sharing a definition never gives an employee access to another store's data.
  - Definitions are never shared between different owners.
  - Only the owner edits shared definitions by default (see 3.4).
- An employee who works in more than one of the owner's stores is treated **separately in each store** (attendance, shifts, labor cost, permissions).
- **Onboarding:** the Super Admin creates the store and the owner account and sends an invitation. There is no self-registration.
- **Store closure:** the store's data is **frozen**, not deleted. It can be reactivated with our (platform) approval if the owner returns. The owner can **request permanent deletion**.
  - While a store is frozen, the owner can only **view and export** its data. Nothing can be added or changed, employees have no access, and the automatic jobs of that store stop.
  - The owner can still ask to reactivate or permanently delete the store, and can answer or revoke a support access request (see 3.5).

### 3.2 Roles

| Role | Description |
|---|---|
| **Super Admin** (platform operators, i.e. us; several accounts, all with the same full admin rights) | Manages store accounts. Monitors system health, general technical statistics and AI model training status. Manages central reference data (product basic/secondary classification lists, the holiday calendar). **No direct access to stores' commercial or financial data** (see 3.5). |
| **Store Owner** | Has full permissions inside their stores. Manages employees and their permissions. |
| **Employee** | Has only the permissions the store owner grants. No fixed job role. |

### 3.3 Services and architecture
- **All 13 services in section 5 are always on for every store.** They have equal priority, work together and use each other's data. There is no activation or deactivation per store, and there are **no payments and no subscription plans**.
- The system is a **Modular Monolith** of **17 modules**: the 13 services, plus the shared kernel, platform & identity, master data, and import.
- Every table and every business rule has **one owning module**. Other modules use it through its interface. Dependencies go in one direction, with **no circular dependencies**.
- Modules can be separated or customized later without a rebuild. They do not all have to be equally easy to separate: the core modules stay connected to keep the data consistent.
- A **Module Registry in the code** lists the modules. Its `is_enabled` check always returns true for now, and there are no service tables in the database.
- Module list, dependencies and table ownership: [docs/diagrams/main/11-module-dependencies.md](docs/diagrams/main/11-module-dependencies.md).

### 3.4 Employee permissions
- Fine-grained, **per employee and per store**: View / Add / Edit / Delete for each function.
- The owner can grant, change and revoke permissions at any time.
- An employee cannot reach any function or data they were not explicitly granted (deny by default).
- **Store data and shared definitions have separate permissions:**
  - With the permissions the owner grants, an employee can add new products and suppliers, and edit the data of **their own store** (status, classification, prices, supply terms and so on).
  - Editing a **definition shared between the owner's stores** (for example, a product's name, barcode, category or unit) is for the **owner only by default**. The owner can give a specific employee a **special permission** for it.
  - Permission to edit the store's data never includes permission to edit shared definitions.
  - Every edit, of store data or of a shared definition, is audit-logged.
- Not every employee needs a login: some employees exist **only for attendance, shifts and labor cost**, and the owner enters their hours.

### 3.5 Super Admin support access
- Access to a store's data for technical support requires the **owner's approval**.
- Access is **temporary**, limited to the data the problem needs, **revocable** by the owner, and **every access is audit-logged**.

## 4. Core Data Model Notes

- **Products** are identified by **barcode**, entered manually **or scanned with the device camera** in the browser.
- **Product sources:** a **central product catalog** managed by the Super Admin (barcode, name, category) that stores pick from, plus **file import** and **manual entry**.
- **Unknown product in a sales import:** the system **creates it automatically** from the file's data (name, barcode, price), marks it incomplete, and **alerts the owner** to fill in the rest (category, supplier and so on). If another store of the same owner already defined the same standard barcode, that definition is used instead of creating a second one.
- **Categories:** hierarchical (categories and sub-categories).
- **Product status:** active / discontinued / seasonal. The owner sets it manually, and the system also detects and **suggests** status changes (for example, stopped selling, seasonal pattern) for the owner to approve. Discontinued products get no purchase recommendations.
- **Store working days and hours:** set by the owner, including exceptional closures (holidays, renovations). The system alerts when sales data contradicts them. Closed days are **not** treated as zero-sales days in forecasting, and they are respected in shift scheduling.
- **VAT exemption** is set in two places, both "taxable" by default: for the **whole store** (for example, a store in Eilat), and for **each product in each store**. How it is used: see 5.7.
- **Units:** by piece and **by weight** (decimal quantities, for example cheeses and deli meats). No fresh produce for now.
- **Suppliers:** a product can be supplied by **several suppliers**. Per store and supplier we store **lead time** and **delivery days**.
- **Supplier returns policy** (per store and supplier): whether returns are accepted, compensation % of the original purchase cost, return window (for example, X days before expiry or within X days of receipt), and maximum returnable quantity. How the compensation is calculated: see 5.5.
- **Three prices are kept apart:**
  - **Last actual purchase price:** taken from the goods receipts and shown to the owner automatically.
  - **Current purchase price** (per store and supplier): what the supplier asks now. It is the last actual price unless the owner enters or edits a different one, or imports the supplier's price list.
  - **Selling price** to the customer: comes from the **POS data**.
- **Purchase calculations and recommendations use the current purchase price.** Changing it never changes past receipts or past actual calculations. A later receipt never silently replaces a price the owner entered; the system shows the difference.
- **Batches:** every received batch keeps its own purchase cost, quantity, receipt date and expiry date.
- **Basic / secondary classification:**
  - The Super Admin maintains central reference lists.
  - New store products are auto-classified from these lists. Items that cannot be matched stay **unclassified** until there is enough information.
  - As data accumulates, the system **suggests** reclassifications per store.
  - The owner can edit classifications individually or in bulk, without affecting the central lists or other stores.

## 5. Functional Requirements (Modules)

All modules below have **equal priority** and are all required for final delivery.

### 5.1 Sales Analysis
- Analyze sales data.
- Best-selling and worst-selling products.
- Compare sales performance across periods.
- Profit per product and per category (calculated by Financial Calculations, shown in the sales screens).
- Peak hours and days (from transaction-level data).
- Products bought together (basket analysis).
- Dead stock: items not sold for a period (calculated by Inventory Management, shown in the sales screens).

### 5.2 Demand Forecasting
- Forecast future demand and quantities **per store and per product**.
- Inputs: historical sales, **stock availability history**, **discounts and promotions**, returns, **day of week**, **holidays and seasons**.
- **Stock availability:** every product-day is **available**, **out of stock** or **unknown**.
  - A state is given only when the data proves it. Otherwise the day is **unknown**; the system never assumes that the product was available all day. For example, with daily totals, a product that was sold and ended the day at zero ran out at an unknown hour, so the day is unknown.
  - When sale times exist (transaction-level data now, the POS API later), they show when the product ran out.
  - An **automatic stock correction** (see 5.3) is not proof that the product ran out. By itself it never makes a day or a period unknown or out of stock. The log of corrections is used as an **extra indicator** in forecasting.
  - No sales while a product was out of stock is never read as "no demand".
  - Sales history is required. Stock history is always used when it exists and is reliable.
  - Without stock history (for example, a new store's past sales) availability stays **unknown**. A forecast can still be given if the other data is sufficient, and its limits are stated.
  - Backtesting must test how stock-outs and unknown days are handled.
- **Holidays:** a central calendar (maintained by the Super Admin) of Muslim, Jewish and Christian holidays, public occasions and seasons relevant to the Israeli market. The owner selects which occasions are relevant to the store and can add local occasions. The model learns each occasion's effect, including the periods before and after it, per store and per product. Until there is enough data, no uplift or drop percentages are assumed.
- **Forecast horizon is dynamic** per product. It depends on product nature, basic/secondary classification, sales velocity, shelf life, supply schedule, the quantity and quality of history, seasonality and demand stability. The user can choose a horizon within the limits the data and model performance allow. The purpose differs: purchasing and inventory versus monthly and yearly planning and targets.
- **One independent model per store**, trained only on that store's data. Data is never pooled across stores.
- **Cold start:** forecasting is **unavailable** until the store has enough historical data. The same applies **per product**: a new product in an existing store gets no forecast until it has enough history of its own, and is handled by basic rules meanwhile.
- **Retraining:** monthly at first (using new and historical sales, returns, promotions and other factors). Later it becomes **dynamic**, triggered by model accuracy and performance, the amount of new data, and changes in sales patterns. The model keeps learning for as long as the store uses the platform.
- **Refreshing forecasts:** after every successful sales import, the store's forecasts are recalculated in the background with the newest data and the **same trained model**. This is not a new training.
- The **trained model is saved** as a file of its own store, separate from every other store.

### 5.3 Inventory Management
- Track current stock quantities. Reduce stock-outs and prevent overstock.
- **Opening stock count (mandatory):** inventory management in a store starts only after it. It records:
  - the products actually present, and their quantities;
  - the purchase costs that are available;
  - batches and expiry dates, for products that have expiry;
  - the supplier of each batch, if it is known (**optional**). It helps later to find the original purchase cost when goods are returned to the supplier (see 5.5).
- The opening count is best done while the store is closed. It sets a clear **inventory start time**. Sales from before that time are already reflected in the counted stock, so they are **never deducted** from it.
- **Time of the opening count:**
  - A store that imports **daily totals** (no sale times) records the count as **before opening** or **after closing** of a business day. Before opening: that day's sales are deducted from the stock. After closing: they are not, and deduction starts with the next business day.
  - An **exact time during the day** is allowed only in stores that import transactions with their times.
- **Last successful import time is always shown** to the owner with the stock, because stock during the day does not include sales that were not imported yet.
- **Expiry dates are tracked per batch.** Expiry is **optional**: products without an expiry date (for example, cleaning supplies, bags, batteries) are marked as such.
- **Stock movement follows FEFO** (First Expired, First Out) for products with expiry, and **FIFO** for products without expiry. Batches are always kept for costing.
- **Goods receipt** (supplier, batches, expiry, purchase cost) is either **imported from a file** or entered **manually by barcode**:
  - the **supplier is required** for every receipt, manual or imported. Quantities on the way (see 5.4) and the original purchase cost of returned goods (see 5.5) depend on it;
  - the employee scans the product's barcode with the camera, or types it;
  - then enters the quantity, expiry date and purchase cost for that batch.
- **Physical stock count (ספירת מלאי):** record actual counted quantities, compare them with system quantities, and compute the differences.
  - A regular count is allowed **at any time**, before, during or after business hours. The system records the quantity before and after the count, with its date and time.
  - **Stores with daily totals:** when that day's sales are imported, the system **matches the count difference with those sales**, so the same units are never deducted twice. Example: 100 recorded, 70 counted at 14:00, 50 sold that day. 30 of the 50 explain the difference, only the other 20 are deducted after the count, and the stock is 50.
  - Only the part of a difference that sales do not explain is a shortage or a surplus. Until that day's sales are imported, the difference is shown as waiting, not as a loss.
  - The log of differences is kept, and a permitted user can **correct** the match.
  - **Several counts of the same product in one day** are supported. Each count starts from the previous one, plus or minus the receipts, waste, returns, transfers and adjustments between them, and the day's sales are shared between the counts in time order. No unit is ever deducted twice.
  - A receipt, waste or adjustment entered after a count on the same day is marked as having happened **before or after** that count.
  - **Batches of a count difference** are handled automatically, and the user is never forced to step in:
    - missing units are taken out by FEFO / FIFO;
    - extra units are added to the matching batch if it is known; otherwise they are kept as a **separate correction quantity**, with no invented receipt or expiry date;
    - a permitted user can change how the units are divided between batches, and the expiry dates, later. All services keep working normally in the meantime.
  - **Stores that receive sales directly (later):** the count is handled by the time order of the sales, including sales that arrive late.
- **Manual stock adjustments**, during a count or outside one, by the owner or a permitted employee. Every adjustment records: reason, previous qty, new qty, date, and user. Full history is kept.
  - The reason is chosen from a list. When units are **taken out** outside a count:
    - **theft or missing units** are a financial loss (see 5.5);
    - an **entry error** is not a loss: it corrects the recorded quantity and does not change the profit.
  - When units are **added** because of an **entry error**, the stock is corrected, and no earlier shortage is cancelled automatically (see 5.5).
- **Negative stock (automatic correction):** when imported sales exceed the recorded quantity, the system adds the missing units as a **stock correction** and deducts the full sale. Example: 100 recorded and 120 sold; the system adds 20, deducts 120, and the stock is 0. Stock never goes negative, and the sales import never stops because of it.
  - The correction is **not a purchase or a receipt**: no receipt date, expiry date, purchase expense or debt to a supplier is created.
  - The added units are valued at the product's current average cost, or at the current purchase price if there is no average. This cost is an **estimate** until the owner confirms it, edits it, or enters the missing receipt. If no cost is known, it stays unknown.
  - The correction is audit-logged, and the owner gets an **alert** with the product and the quantity added.
  - The corrected quantity becomes the working stock. All services continue normally with it, and the owner is **not required to do a new count**.
- **Correcting past sales:** when the sales of a past day are replaced or corrected, or a missing day is imported late, every later stock movement that is affected is **recalculated** from that day on: which batches the units came from (FEFO/FIFO), the average cost, the cost of goods sold, the automatic corrections, the count differences and the availability history.
  - **Recorded facts never change:** receipts, counted quantities, manual adjustments, transfers, waste and supplier returns stay as they were entered.
  - Products and days that are not affected are not touched.
  - Nothing is counted twice, the previous calculated values are kept as history, and every correction is audit-logged.
  - The same recalculation is used when another stock record is entered with a past date, for example a receipt that was forgotten, or when the **purchase cost of a past receipt is corrected** (the quantities stay, but the average cost, the cost of goods sold and the profit change).
- **Several operations at the same time:** stock stays correct when users, imports and recalculations work together. Operations on the same product are applied one after the other, so nothing is lost or overwritten, and other products are not blocked. If a user has to wait too long, nothing is saved and they are asked to try again. If two users correct the same record, the second one sees the new value before saving.
- **Stock transfer between stores of the same owner:** recorded directly. Stock updates in both stores immediately, with no approval workflow. Transferred units keep their expiry dates and enter the target store at the **source store's moving weighted average cost**; the target store's average cost is then updated.
  - **The origin of the goods is always kept:** the original supplier, original purchase cost, original receipt date and expiry date of each batch are saved with the transferred units, whether or not the target store works with that supplier. What was not known in the source store stays unknown; nothing is invented. The target store never reads the data of the source store.
  - **Origin and returnability are separate.** Knowing where the goods came from does not mean that they can be returned. That depends on the returns policy between the store that holds the goods and the supplier (see 5.5).

### 5.4 Purchase Management
- Recommend **what** to order, **how much**, **when**, and **from which supplier** (based on price, lead time and delivery days).
- Avoid over- and under-ordering.
- The calculation uses the **current purchase price** (see section 4).
- Purchase recommendations are part of this service for the user and are shown **inside the purchases screen**. Purchase Management calculates them; Smart Recommendations stores them, follows the owner's decision and learns from the outcome.
- **Recommendation only.** The system does not create or send purchase orders.
- **Quantities on the way**, so the same goods are not recommended twice:
  - **Approving a recommendation does not mean that the goods were ordered.** The owner confirms separately that the order was placed (outside the system), with the quantity, supplier and expected date. Only then is the quantity **on the way**, and it is subtracted from the next recommendations.
  - Until the owner confirms, the recommendation is shown as "approved, not ordered yet". It is not counted as on the way, and no second recommendation is created for the same need.
  - **Partial delivery:** goods receipts reduce the quantity on the way. If 30 of 50 units arrived, the other 20 are still on the way.
  - **Late supplier:** when the expected date passes, the owner gets an alert. The system never assumes that the order was cancelled: the quantity stays on the way until it arrives, or until the owner enters a new date or says that it will not arrive.

### 5.5 Returns & Losses (החזרות)
- Recorded loss types:
  - **Return to supplier** (with full or partial compensation according to the supplier's policy).
  - **Waste / disposal** (expired or damaged, no compensation).
  - **Customer returns** (from POS data). For each one, the employee decides: **back to stock**, **waste**, or **return to supplier**.
  - **Stock-count shortages** (theft or errors), after the count difference is matched with the day's sales (see 5.3).
  - **Units taken out by a manual adjustment** because of theft or missing units (see 5.3).
- **Units that are found again:** extra units, in a count or in a manual adjustment with the reason "found", cancel **earlier recorded shortages of the same product**, up to the number of units that were recorded as missing. So the same units are never counted both as a loss and as cost of goods sold. Extra units beyond that are shown as information and do not change the profit.
  - The rule is the same for every kind of recorded shortage: a count shortage, theft, or missing units that were recorded manually.
  - The recovery is recorded on the **day the units were found**. It never changes the original loss record or the results of its day.
  - Every recovery is **linked to the original loss record**, oldest shortage first. The same missing units can never be recovered twice, and never more units than are still missing.
  - **Units added because of an entry error** do not cancel an earlier shortage by themselves. They cancel one only when a user with the permission **confirms** that the increase really belongs to it and **links** it to the original shortage record. The recovery then follows the same rules. Without this link, the stock is corrected and the earlier loss stays.
  - A recovery has the **value of the original loss**, and the units return to stock at that same cost. Example: 10 units were recorded as missing at ₪5 (loss ₪50) and found when the average cost was ₪6. The recovery is ₪50, not ₪60. If the cost of the original loss was estimated or unknown, so is the recovery.
- **Customer refunds (money):**
  - Refunded amounts are imported from the POS with the sales data when they are available. If the POS does not provide them, they can be **entered manually**, and the system prevents counting them again if they are imported later.
  - **Sales** is the source of revenue and refunded amounts. **Returns & Losses** owns the state of the returned goods (back to stock, or waste and loss).
  - A refund reduces revenue **once**. A loss record holds only the **cost** of the goods, never the refunded amount.
  - Cost of the returned goods: their cost of goods sold is reversed. Back to stock returns the cost to the stock; waste counts it **once** as a loss.
- **Batch of returned goods:** the POS does not say which batch a returned item came from. If the employee knows the batch, they choose it. Otherwise the units are kept as a separate quantity without an invented expiry date, and the date can be added later (the same rule as extra units in a count, see 5.3).
- A return that still waits for a decision is **closed** when its refund disappears from a replaced sales file, and opens again if a later file contains the refund.
- **Refund that disappears after the decision:** when a replaced sales file no longer contains the refund of a return that was already decided, the return stays as it is and the owner gets an **alert about the conflict**. It shows the return, the refunded amount, and the **financial effect** on revenue, cost and profit. The owner reviews it and chooses: the refund really happened (it counts again), the return was a mistake (it is cancelled), or both are right. Until then, the financial result names the conflict as missing data.
- Goals: reduce products that expire before sale, reduce returns to suppliers, and **calculate the financial losses** from each loss type.
- **Loss value:** lost units are valued at the **moving weighted average cost** (the same method as COGS). The only exception is goods sent back to a supplier, below.
- **Goods sent back to a supplier** (from stock, or returned by a customer) have three separate amounts, and each one says whether it is **actual, estimated or undetermined**:
  1. **Original purchase cost:** what the store paid for these units.
  2. **Compensation from the supplier:** calculated from the supplier's policy, and shown as **estimated** until a permitted user records what the supplier **really gave**. Then it is actual, even if it is lower than expected or zero.
  3. **Net loss** = original purchase cost − compensation.
- **Finding the original purchase cost.** Goods sent back are often from old, expired batches, so the current purchase price and the price of the last order are **never** used. The steps, in this order:
  1. **The batch is known:** its own purchase cost, as an actual value.
  2. **The batch is not known:** the system looks for possible batches with the same product, supplier and expiry date. If the expiry date is not known, or the product has none, it looks for batches of the same product and supplier that were in stock at the time of the return (for a customer return: at the time of the sale, if it is known), and says that the date was not used.
  3. **Possible batches were found:** they are shown to the user, who can choose the right one if they recognize it.
  4. **The user cannot tell:** the average purchase cost of the possible batches, weighted by the quantities **received**, as an **estimated** value. Example: 100 units at ₪5 and 50 units at ₪8 give ₪6.
  5. **Not enough data** (no possible batch, or one of them has no recorded cost or quantity): the cost stays **undetermined**, and the system names what is missing. No value is invented.
  - A batch from the opening count is a possible batch only if its supplier was recorded. The user can still choose it.
  - Units without a purchase of their own (extra units of a count or an adjustment, restocked customer returns) are never a purchase batch.
  - The batch or the cost can be entered later. The estimate is then replaced, and the change is audit-logged.
- **Compensation recorded later:** the actual amount replaces the estimate **on the same return**, also when it arrives in a later month. The old estimate stays in the audit log.
- **Not knowing if a return is still accepted does not block recording it.** Examples: the return window counts from the receipt day and the batch is not known, or the goods came from another store and this store has no returns policy with their supplier. The screen says what is not known. Recording a return never means that the supplier will accept it, or that the compensation is guaranteed.

### 5.6 Sales Targets
- Monthly and yearly targets at the **whole-store level**.
- The **system suggests** realistic targets (based on forecasts). The owner reviews, edits and approves them.
- **Before forecasting is available** (new store): the owner can set targets manually, **or** take a simple suggestion based on the data available so far (for example, the recent average), shown with its uncertainty and editable.
- Track achievement % and compare actual sales with targets.
- Targets are set and tracked **excluding VAT**, like profit.

### 5.7 Financial Calculations
- Revenue, expenses, costs, profit and loss, profit margins.
- **COGS method:** **Moving Weighted Average Cost**, updated on every new batch receipt. Financial costing is kept **separate** from physical stock movement (which is FEFO).
- Expenses include **cost of goods** and **operating expenses** (rent, labor, electricity and others). Operating expenses have **categories** and support **recurring expenses** (for example, rent is added automatically every month).
- **Labor cost** comes from one of two methods (see 5.9), and is never counted twice for the same period.
- **Costs of a period in shorter reports:** a cost recorded for a whole period (labor, rent and similar) is **spread evenly over the calendar days** of that period. For example, a rent of ₪6,000 for a 30-day month counts as ₪200 a day. The report **states that the cost is spread**. An expense that belongs to one date stays on that date.
- Currency: **ILS (₪) only**.
- **VAT (מע״מ):**
  - Every VAT-relevant amount (purchases, sales, expenses, returns, reports) shows three values: **incl. VAT**, **excl. VAT**, and **VAT amount**.
  - Entering one price computes the other and the VAT amount automatically.
  - Daily, monthly, yearly and custom reports show both incl. and excl. VAT.
  - Profit and loss are computed **excluding** output VAT and deductible input VAT, taking into account VAT-exempt transactions and expenses not subject to VAT.
  - VAT rates are updatable, and the **historical rate is stored on every transaction**.
  - **Which VAT is used for a sale:** (1) the actual VAT data from the POS, when the file has it; (2) otherwise no VAT, if the store or the product is exempt (see section 4); (3) otherwise the VAT rate of the sale date. Changing an exemption never changes the VAT already saved on past transactions.
  - **Showing sales with or without VAT:** the owner can switch between the two in the dashboard and in the reports, and can see the VAT amount separately. The switch changes only how sales are **shown**. It never changes the actual profit, which is always calculated excluding VAT.
- **Incomplete data:** the system always calculates with the data it has, and lists **by name** every missing item it can detect, with the period it belongs to (for example, business days with no imported sales).
  - **Zero, unknown and estimated** values are always shown differently. An unknown value is never replaced with zero.
  - The same rule applies in reports, the smart assistant and every screen that shows financial results.
- **Names of the profit result:**

  | Situation | Name shown to the user |
  |---|---|
  | Some data is missing | Profit based on available data («الربح حسب البيانات المتوفرة») |
  | Estimated costs were used | Estimated profit («الربح التقديري») |
  | All required data is complete | Net profit («صافي الربح») |

  If the result is both incomplete and estimated, both are stated.
- **Which purchase cost is used** for sold goods (goods sent back to a supplier have their own rule, see 5.5):
  1. the **actual cost**, when it is known;
  2. otherwise the **current purchase cost as an estimate**, which the owner can edit;
  3. if there is no cost at all, the product's revenue and cost are **left out of the profit calculation**, but its sales stay in total sales and revenue. The owner sees which products were left out and why, can enter the missing cost, and the result is recalculated.
- **Units added by an automatic stock correction** (see 5.3) have no recorded receipt, so their cost is shown as **estimated**, with the product and quantity, until the owner confirms it.
- **Cost method difference (goods sent back to a supplier):** stock leaves at the moving average cost, and the net loss is calculated from the original purchase cost. The gap between the two is shown as a **separate line**, so the profit stays exact. Example: average cost ₪6, original cost ₪5, compensation ₪4. The net loss is ₪1, the cost method difference is ₪1, and the profit is lower by ₪2.
  - If the original purchase cost is undetermined, the cost at which the units left the stock still counts in the profit, and the net loss is shown as undetermined.
  - If the purchase cost or the compensation is **estimated**, the profit or loss that results from it is **estimated** too. If one of them is **undetermined**, the result says that data is missing and names it.
- When some figures are still being updated after a change, the financial result says so.
- The result always states **which part of the revenue the profit covers**, so it is never confused with total revenue.
- **Unrecorded expenses and losses:** results are based on recorded data. The system reports the gaps it can detect, and never guesses that an unrecorded expense or loss exists.

### 5.8 Reporting
- Sales, financial, inventory and purchasing, returns and losses, sales-target and employee reports.
- Shown **in-app** (interactive tables and charts), and exportable to **PDF** and **Excel**.
- **Large reports** are prepared in the background. The user who asked gets an in-app alert when the file is ready. The generated file is deleted automatically after **7 days**. Only the file is deleted: the record of the request and the original data stay.
- **Who can download a report file:**
  - The **owner** can download every report file of their stores, also when an employee asked for it.
  - An **employee** (also one who manages the store: there is no separate manager role, see 3.2) can download a file, their own or one that someone else asked for, only if they have permission to view **every section** in it. If one permission is missing, they do not see the file at all.
  - A file that compares several stores is for the **owner only**, like the cross-store dashboard.
  - The store and the permissions are checked again at **every download**.
- Every financial figure follows the incomplete-data rules in 5.7, in the app and in the exported file.
- The **cross-store dashboard** (see 3.1) belongs to this service. It asks for the figures of each store separately and shows them side by side, for the owner only.

### 5.9 Employee Management (Attendance, Shifts & Labor Cost)
- **This is not a payroll system.** It manages employees and records what they **cost the store**, for the profit and loss calculation.
- **Employee records**, with or without a login account. The system does **not** keep the employee's ID number or bank details.
- **Attendance:** employees with a login clock in and out. The owner can enter or correct hours manually (required for employees without a login).
- **Shift scheduling** (סידור עבודה).
- **Labor cost** can be recorded in two ways:
  1. **per employee**: the owner records the cost of each employee for a period, and the costs are summed for the financial calculations;
  2. **as a total**: the owner enters the total labor cost of the period directly in the store's expenses.
- **No double counting:** for each period the store uses one of the two methods. The system prevents counting labor cost twice for the same period.
- Labor cost flows into the store's profit and loss and financial reports.
- The system does **not** calculate pay, overtime, legal entitlements, payroll taxes or deductions, and does not issue payslips.

### 5.10 Smart Recommendations
- **Purchase**, **discount** (for example, near expiry or overstock) and **pricing** recommendations.
- The owner can **accept, reject or modify** each recommendation. The system **tracks the outcome** afterwards and learns from it.
- Purchase recommendations are calculated by Purchase Management (5.4). Profit figures in scenarios use the calculations of Financial Calculations (5.7), not a second formula.
- **Pricing and discount recommendations are scenario-based**, not fixed rules. For each product the system compares scenarios:
  - keep selling at the current price;
  - run promotions at different discount levels;
  - return remaining stock to the supplier.

  Each scenario considers purchase cost, forecast demand, stock, expiry dates and the expected compensation from the supplier (from the original purchase cost of the batches in stock, see 5.5). For each scenario the system shows expected units sold and returned, revenue, and profit or loss, highlights the financial differences, and recommends the best one.
- The owner can accept, reject, modify, or **pick a different scenario**. The final decision is always theirs.
- The system records recommendations, decisions and actual outcomes, and uses them to improve forecasts and recommendations and to learn the owner's preferences.
- **Preferences ≠ success:** learning the owner's preferences is kept **separate** from evaluating outcomes. An owner's decision is not assumed to be optimal; the system judges actual results and keeps suggesting the best option.
- Learning and personalization are per store only.
- With insufficient data, the system falls back to financial calculations and basic rules, and **states its uncertainty**.
- After the owner approves a change (for example, a new stock threshold), the **service that owns the data applies it**. Nothing is applied without approval.
- The system **never changes prices or runs promotions automatically**.

### 5.11 Smart Assistant (Chat)
- The owner asks natural-language questions about their data and gets answers **with tables and charts**, in **Hebrew, Arabic and English**.
- It can also **perform actions** (for example, record a promotion or adjust a target) **only after explicit user confirmation**.
- Respects tenant isolation and the user's permissions (it cannot read or do anything the user couldn't).
- Questions to the assistant run **separately from the rest of the system**, so a slow or busy assistant never slows down the other screens.
- Answers with financial figures follow the incomplete-data rules in 5.7: they say when a result is incomplete or estimated, and what is missing.
- Will most likely run on a **locally hosted model**, not an external AI API.

### 5.12 Promotions & Discounts (data)
- Supported promotion types:
  - percentage discount;
  - special price for a period;
  - multi-buy fixed price (for example, 3 for ₪10);
  - buy X get Y;
  - category-wide promotions;
  - bundles of different products;
  - quantity-based discounts.
- Promotions are **imported from the POS** and can also be **recorded and planned manually**.
- The system compares promotion types, analyzes their financial viability and expected impact (sales, profit, stock, returns, targets), shows the alternatives, and recommends the best one. The analysis and recommendations are shown **inside the promotions screen**. The final decision stays with the owner.
- Used to analyze promotion impact on sales, profit, inventory and returns, to feed forecasting, and to recommend future promotions.
- The system **does not apply** discounts at sale time; that stays the POS's job.

### 5.13 Alerts
- **In-app only**, for example low stock, batch near expiry, sales target behind schedule, a failed import, a late supplier, or a report that is ready.
- Each service detects the problems of its own area. **Periodic checks** cover conditions that depend on time, such as an approaching expiry date. Alerts are not lost, and the same open problem does not create repeated alerts.
- **Recipients:** by default the owner gets all alerts, and employees get the alerts related to their permissions. The owner can customize which alert types each employee receives, but an employee never gets an alert containing data they are not permitted to see. The alert about a ready report goes only to the user who asked for it.
- **Thresholds:** set manually by the owner at first (with suggested starting values based on product attributes, supply schedule and shelf life). Once there is enough data, the system suggests dynamic thresholds per product. The owner approves or edits them. **The system never changes a manual threshold without the owner's approval.**

## 6. Data

- **No real supermarket data is available right now.**
- Development and testing use **public datasets** plus **realistic synthetic data** to fill gaps and exercise every feature.
- The system must be designed to accept **real data in the future**.
- **Sales import granularity:** both **transaction-level** (each receipt with items and time) and **daily aggregates per product** are accepted.
- **Import methods:** file upload (CSV/Excel) now. At the **end of each business day** the owner imports the POS sales file, which updates sales, stock, calculations and every service that uses them.
- **Two ways for sales to arrive**, and the owner chooses the one that fits **each store**:
  1. **Daily sales files** (built now);
  2. **Direct sales from the POS** (later): every sale arrives with its date and time, and stock is updated right away.

  Both use the same architecture and the **same inventory engine**, with no duplicated business logic.
- **POS API integration later:** every sale will arrive automatically. It is **not built now**, but the architecture is ready for it: an **adapter** per source, with the same validation, duplicate prevention, sales recording and stock update for files and API.
- **How a sales import runs:**
  - The original file is saved first, and the import runs in the background.
  - It is split into **batches of full business days**, processed in date order. Sales and their stock deduction are saved together for each batch: if any part fails, the whole batch is rolled back.
  - The status of every batch is saved. The import **stops at the first failed batch** and continues from it after the problem is fixed. Batches that succeeded are never repeated, and no sale or stock deduction is ever recorded twice.
  - **Temporary errors** are retried automatically **3 times**, with a growing wait between attempts. If it still fails, the owner is told and can retry manually. **Data or file-format errors** are not retried until the cause is fixed.
  - The owner sees the import status and the reason for a failure, without technical or sensitive details.
  - Files of different stores can be processed **in parallel**; within a store, order is kept.
- **Historical sales of a new store** are used for analysis, forecasting and finance:
  - past stock quantities, receipt dates and expiry dates are **never invented**, and the quantity sold is never assumed to be the whole stock;
  - the **actual historical cost** is used when it exists; otherwise the current purchase cost is used as an **estimate the owner can edit**, and the results are shown as estimated;
  - editing an estimated historical cost never changes the cost of current stock or of actual receipts.
- Manual entry is supported for additional data (products, suppliers, goods receipts, returns, customer refunds, expenses, promotions and so on).
- **Duplicate imports:** the system detects a file or period that was already imported and **asks the user** whether to skip, replace or cancel.
- **Editing historical data** is always allowed for users with the right permission, and every change is audit-logged. There is no period locking. Changes that affect stock trigger the recalculation in 5.3.

## 7. Cross-cutting Requirements

- **Platform:** **Web app** (runs in the browser), **fully responsive** (desktop and mobile).
- **UI languages:** Hebrew, Arabic (both RTL) and English (LTR), switchable by the user.
- **Audit log** for all important operations: data create/update/delete, permission changes, imports, stock adjustments and Super Admin support access (who, what, when, before and after).
- **Reliable updates between services:** when one service saves a change, the others (finance, recommendations, alerts, returns and so on) are always updated, even if the system fails right after saving. Every update is stored until it is done, retried after temporary errors, and never applied twice.
- **Testing:** everything must be tested.

### 7.1 Security & Privacy (by design, from day one)
- Full tenant data isolation, including AI data and models, and files (imported files, exported reports, trained models).
- Server-side permission enforcement.
- Secure password hashing. Password recovery by email.
- Two-factor authentication (2FA), **optional**: each user chooses whether to enable it.
- Encryption in transit, and encryption of sensitive data at rest (for example employee costs).
- Session management and protection.
- Protection against repeated login attempts (rate limiting / lockout).
- Temporary, approved, logged Super Admin support access (see 3.5).
- Regular backups, with tested restore.

## 8. Out of Scope

- POS / cashier functionality (selling, receipts, applying discounts at checkout).
- Customer management (CRM, loyalty cards, points).
- Official accounting (tax invoices, VAT or income-tax filings).
- Online sales or an e-commerce storefront.
- Payments or billing for the platform itself.
- Creating or sending purchase orders to suppliers. (The owner only records that an order was placed, see 5.4.)
- Email or SMS **alerts** (email is used only for account flows such as invitations and password recovery).
- Pooling data across stores for AI training.
- Sales targets per category, product or supplier (store-level only).
- Payroll: calculating pay, overtime, legal entitlements, payroll taxes or deductions, and issuing payslips. Only the labor cost to the store is recorded (see 5.9).
- Activating or deactivating services per store (for now; see 3.3).
- Direct POS API connection (for now; the architecture is ready for it, see section 6).
- Fresh produce sold by weight (for now).
- Self-registration of stores.

## 9. Project Constraints

- **Team:** 2 people.
- **Timeline:** about 6 months (final delivery around June 2027).
- **Academic deliverables:** requirements document (SRS), design document, prototype, final presentation and project book.
- **Tech stack:** decided. See CLAUDE.md, "Tech Stack".

## 10. Open Questions

- Final cloud hosting provider (the system runs locally with Docker Compose for now and is cloud-ready).
- Specific local LLM model (chosen by testing on Hebrew, Arabic and English).
- Barcode library (ZXing vs. html5-qrcode, chosen after device testing).
- Minimum data threshold for enabling forecasting (cold start).
- Exact rules for dynamic retraining and dynamic forecast horizon.
