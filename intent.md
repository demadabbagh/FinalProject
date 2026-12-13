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
- **Per-store customization** of services, permissions, forecasts and recommendations.
- **Built for the local market**: Hebrew, Arabic and English; holidays of all communities; Israeli VAT and payroll rules.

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
- A **field test** with a real supermarket is a bonus if one becomes available. Project success and delivery do **not** depend on it.

### 2.5 Day-One Usefulness (Cold Start Principle)
- The system must be **usable and useful from day one**, without requiring enough history to train AI.
- Management, finance, reports, inventory, purchasing and employee functions run on **conventional logic and calculations**.
- **Initial recommendations** come from financial rules, central reference lists, product attributes and whatever data is available, and they **state their limitations**.
- As data accumulates, the store's model is trained and forecasts and recommendations improve gradually, learning from the owner's decisions and their actual outcomes.
- The system must **never present forecasts that the data does not support**.
- Core functions must **never be blocked** because an AI model is not ready.

## 3. Platform Model

### 3.1 Multi-tenant SaaS
- The platform serves **many supermarkets**.
- A store owner can own **more than one store**.
- **Every store's data is fully isolated**: products, sales, inventory, employees, permissions, AI models, alert thresholds, classifications.
- A store owner sees only their own stores. Employees see only what they are granted.
- An owner with several stores gets a **cross-store dashboard** that compares and aggregates their stores. The stores' underlying data stays separate.
- **Sharing definitions across an owner's stores is the owner's choice**: suppliers, products and similar definitions can be copied or shared between their stores. Stock, sales, prices and AI models always stay per store.
- An employee who works in more than one of the owner's stores is treated **separately in each store** (attendance, payroll, permissions).
- **Onboarding:** the Super Admin creates the store and the owner account and sends an invitation. There is no self-registration.
- **Store closure:** the store's data is **frozen**, not deleted. It can be reactivated with our (platform) approval if the owner returns. The owner can **request permanent deletion**.

### 3.2 Roles

| Role | Description |
|---|---|
| **Super Admin** (platform operators, i.e. us; several accounts, all with the same full admin rights) | Manages store accounts and service activation. Monitors system health, general technical statistics and AI model training status. Manages central reference data (product basic/secondary classification lists, the holiday calendar). **No direct access to stores' commercial or financial data** (see 3.5). |
| **Store Owner** | Has full permissions inside their stores, within the services enabled for each store. Manages employees and their permissions. |
| **Employee** | Has only the permissions the store owner grants. No fixed job role. |

### 3.3 Service activation
- The Super Admin enables or disables services **manually** per store. There are **no payments and no subscription plans**.
- Activation is at the **main service (module)** level, and dependencies are enforced (for example, a module that needs Demand Forecasting cannot be on while forecasting is off).
- A store owner **cannot** grant employees access to a service that is not enabled for that store.

### 3.4 Employee permissions
- Fine-grained, **per employee and per store**: View / Add / Edit / Delete for each function within the enabled services.
- The owner can grant, change and revoke permissions at any time.
- An employee cannot reach any function or data they were not explicitly granted (deny by default).
- Not every employee needs a login: some employees exist **only for attendance and payroll**, and the owner enters their hours.

### 3.5 Super Admin support access
- Access to a store's data for technical support requires the **owner's approval**.
- Access is **temporary**, limited to the data the problem needs, **revocable** by the owner, and **every access is audit-logged**.

## 4. Core Data Model Notes

- **Products** are identified by **barcode**, entered manually **or scanned with the device camera** in the browser.
- **Product sources:** a **central product catalog** managed by the Super Admin (barcode, name, category) that stores pick from, plus **file import** and **manual entry**.
- **Unknown product in a sales import:** the system **creates it automatically** from the file's data (name, barcode, price), marks it incomplete, and **alerts the owner** to fill in the rest (category, supplier and so on).
- **Categories:** hierarchical (categories and sub-categories).
- **Product status:** active / discontinued / seasonal. The owner sets it manually, and the system also detects and **suggests** status changes (for example, stopped selling, seasonal pattern) for the owner to approve. Discontinued products get no purchase recommendations.
- **Store working days and hours:** set by the owner, including exceptional closures (holidays, renovations). The system alerts when sales data contradicts them. Closed days are **not** treated as zero-sales days in forecasting, and they are respected in shift scheduling.
- **Units:** by piece and **by weight** (decimal quantities, for example cheeses and deli meats). No fresh produce for now.
- **Suppliers:** a product can be supplied by **several suppliers**. Per supplier we store **lead time** and **delivery days**.
- **Supplier returns policy:** whether returns are accepted, credit % of the purchase price, return window (for example, X days before expiry or within X days of receipt), and maximum returnable quantity.
- **Supplier purchase prices:** from a supplier **price list** (entered or imported) when one exists, otherwise the **last receipt price**.
- **Batches:** every received batch keeps its own purchase cost, quantity, receipt date and expiry date.
- **Selling price** comes from the **POS data**.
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
- Profit per product and per category.
- Peak hours and days (from transaction-level data).
- Products bought together (basket analysis).
- Dead stock (items not sold for a period).

### 5.2 Demand Forecasting
- Forecast future demand and quantities **per store and per product**.
- Inputs: historical sales, **discounts and promotions**, **day of week**, **holidays and seasons**.
- **Holidays:** a central calendar (maintained by the Super Admin) of Muslim, Jewish and Christian holidays, public occasions and seasons relevant to the Israeli market. The owner selects which occasions are relevant to the store and can add local occasions. The model learns each occasion's effect, including the periods before and after it, per store and per product. Until there is enough data, no uplift or drop percentages are assumed.
- **Forecast horizon is dynamic** per product. It depends on product nature, basic/secondary classification, sales velocity, shelf life, supply schedule, the quantity and quality of history, seasonality and demand stability. The user can choose a horizon within the limits the data and model performance allow. The purpose differs: purchasing and inventory versus monthly and yearly planning and targets.
- **One independent model per store**, trained only on that store's data. Data is never pooled across stores.
- **Cold start:** forecasting is **unavailable** until the store has enough historical data. The same applies **per product**: a new product in an existing store gets no forecast until it has enough history of its own, and is handled by basic rules meanwhile.
- **Retraining:** monthly at first (using new and historical sales, returns, promotions and other factors). Later it becomes **dynamic**, triggered by model accuracy and performance, the amount of new data, and changes in sales patterns. The model keeps learning for as long as the store uses the platform.

### 5.3 Inventory Management
- Track current stock quantities. Reduce stock-outs and prevent overstock.
- **Expiry dates are tracked per batch.** Expiry is **optional**: products without an expiry date (for example, cleaning supplies, bags, batteries) are marked as such.
- **Stock movement follows FEFO** (First Expired, First Out) for products with expiry, and **FIFO** for products without expiry. Batches are always kept for costing.
- **Goods receipt** (batches, expiry, purchase cost) is either **imported from a file** or entered **manually by barcode**:
  - the employee scans the product's barcode with the camera, or types it;
  - then enters the quantity, expiry date and purchase cost for that batch.
- **Physical stock count (ספירת מלאי):** record actual counted quantities, compare them with system quantities, and compute the differences.
- **Manual stock adjustments**, during a count or outside one, by the owner or a permitted employee. Every adjustment records: reason, previous qty, new qty, date, and user. Full history is kept.
- **Negative stock:** when imported sales exceed the recorded quantity (for example, 10 in stock and 13 sold), the system automatically raises the recorded quantity to cover the sale, so stock ends at 0 and never goes negative. This is an audit-logged automatic adjustment, and the owner gets an **alert to review and correct** it.
- **Stock transfer between stores of the same owner:** recorded directly. Stock updates in both stores immediately, with no approval workflow.

### 5.4 Purchase Management
- Recommend **what** to order, **how much**, **when**, and **from which supplier** (based on price, lead time and delivery days).
- Avoid over- and under-ordering.
- **Recommendation only.** The system does not create or send purchase orders.

### 5.5 Returns & Losses (החזרות)
- Recorded loss types:
  - **Return to supplier** (with full or partial credit according to the supplier's policy).
  - **Waste / disposal** (expired or damaged, no credit).
  - **Customer returns** (from POS data). For each one, the employee decides: **back to stock**, **waste**, or **return to supplier**.
  - **Stock-count shortages** (theft or errors).
- Goals: reduce products that expire before sale, reduce returns to suppliers, and **calculate the financial losses** from each loss type.

### 5.6 Sales Targets
- Monthly and yearly targets at the **whole-store level**.
- The **system suggests** realistic targets (based on forecasts). The owner reviews, edits and approves them.
- **Before forecasting is available** (new store): the owner can set targets manually, **or** take a simple suggestion based on the data available so far (for example, the recent average), shown with its uncertainty and editable.
- Track achievement % and compare actual sales with targets.

### 5.7 Financial Calculations
- Revenue, expenses, costs, profit and loss, profit margins.
- **COGS method:** **Moving Weighted Average Cost**, updated on every new batch receipt. Financial costing is kept **separate** from physical stock movement (which is FEFO).
- Expenses include **cost of goods** and **operating expenses** (rent, salaries, electricity and others). Operating expenses have **categories** and support **recurring expenses** (for example, rent is added automatically every month). Salaries come from payroll.
- Currency: **ILS (₪) only**.
- **VAT (מע״מ):**
  - Every VAT-relevant amount (purchases, sales, expenses, returns, reports) shows three values: **incl. VAT**, **excl. VAT**, and **VAT amount**.
  - Entering one price computes the other and the VAT amount automatically.
  - Daily, monthly, yearly and custom reports show both incl. and excl. VAT.
  - Profit and loss are computed **excluding** output VAT and deductible input VAT, taking into account VAT-exempt transactions and expenses not subject to VAT.
  - VAT rates are updatable, and the **historical rate is stored on every transaction**.

### 5.8 Reporting
- Sales, financial, inventory and purchasing, returns and losses, sales-target and employee reports.
- Shown **in-app** (interactive tables and charts), and exportable to **PDF** and **Excel**.

### 5.9 Employee Management (Attendance, Shifts & Payroll)
- **Attendance:** employees with a login clock in and out. The owner can enter or correct hours manually (required for employees without a login).
- **Shift scheduling** (סידור עבודה).
- **Payroll calculation**, for **hourly and monthly** employees, configurable per employee:
  - base pay, hours worked, overtime, work on the weekly rest day and holidays, travel allowance, bonuses, deductions and other entitlements;
  - statutory deductions (income tax, Bituach Leumi, pension and similar);
  - shows **gross (ברוטו)**, deductions, **net (נטו)**, and **total employer cost**.
- Employee costs flow into the store's expenses and financial reports.
- Purpose: manage salaries and operating costs. It does **not** replace an official payroll system or a certified accountant.
- ⚠️ High complexity: Israeli payroll rules must be researched and validated. Payslip generation is **not** in scope.

### 5.10 Smart Recommendations
- **Purchase**, **discount** (for example, near expiry or overstock) and **pricing** recommendations.
- The owner can **accept, reject or modify** each recommendation. The system **tracks the outcome** afterwards and learns from it.
- **Pricing and discount recommendations are scenario-based**, not fixed rules. For each product the system compares scenarios:
  - keep selling at the current price;
  - run promotions at different discount levels;
  - return remaining stock to the supplier.

  Each scenario considers purchase cost, forecast demand, stock, expiry dates and return credit. For each scenario the system shows expected units sold and returned, revenue, and profit or loss, highlights the financial differences, and recommends the best one.
- The owner can accept, reject, modify, or **pick a different scenario**. The final decision is always theirs.
- The system records recommendations, decisions and actual outcomes, and uses them to improve forecasts and recommendations and to learn the owner's preferences.
- **Preferences ≠ success:** learning the owner's preferences is kept **separate** from evaluating outcomes. An owner's decision is not assumed to be optimal; the system judges actual results and keeps suggesting the best option.
- Learning and personalization are per store only.
- With insufficient data, the system falls back to financial calculations and basic rules, and **states its uncertainty**.
- The system **never changes prices or runs promotions automatically**.

### 5.11 Smart Assistant (Chat)
- The owner asks natural-language questions about their data and gets answers **with tables and charts**, in **Hebrew, Arabic and English**.
- It can also **perform actions** (for example, record a promotion or adjust a target) **only after explicit user confirmation**.
- Respects tenant isolation and the user's permissions (it cannot read or do anything the user couldn't).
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
- The system compares promotion types, analyzes their financial viability and expected impact (sales, profit, stock, returns, targets), shows the alternatives, and recommends the best one. The final decision stays with the owner.
- Used to analyze promotion impact on sales, profit, inventory and returns, to feed forecasting, and to recommend future promotions.
- The system **does not apply** discounts at sale time; that stays the POS's job.

### 5.13 Alerts
- **In-app only**, for example low stock, batch near expiry, or sales target behind schedule.
- **Recipients:** by default the owner gets all alerts, and employees get the alerts related to their permissions. The owner can customize which alert types each employee receives, but an employee never gets an alert containing data they are not permitted to see.
- **Thresholds:** set manually by the owner at first (with suggested starting values based on product attributes, supply schedule and shelf life). Once there is enough data, the system suggests dynamic thresholds per product. The owner approves or edits them. **The system never changes a manual threshold without the owner's approval.**

## 6. Data

- **No real supermarket data is available right now.**
- Development and testing use **public datasets** plus **realistic synthetic data** to fill gaps and exercise every feature.
- The system must be designed to accept **real data in the future**.
- **Sales import granularity:** both **transaction-level** (each receipt with items and time) and **daily aggregates per product** are accepted.
- **Import methods:** file upload (CSV/Excel) now, with an architecture ready for **POS API integration** later.
- Manual entry is supported for additional data (products, suppliers, goods receipts, returns, expenses, promotions and so on).
- **Duplicate imports:** the system detects a file or period that was already imported and **asks the user** whether to skip, replace or cancel.
- **Editing historical data** is always allowed for users with the right permission, and every change is audit-logged. There is no period locking.

## 7. Cross-cutting Requirements

- **Platform:** **Web app** (runs in the browser), **fully responsive** (desktop and mobile).
- **UI languages:** Hebrew, Arabic (both RTL) and English (LTR), switchable by the user.
- **Audit log** for all important operations: data create/update/delete, permission changes, imports, service activation, stock adjustments and Super Admin support access (who, what, when, before and after).
- **Testing:** everything must be tested.

### 7.1 Security & Privacy (by design, from day one)
- Full tenant data isolation, including AI data and models.
- Server-side permission enforcement.
- Secure password hashing. Password recovery by email.
- Two-factor authentication (2FA).
- Encryption in transit, and encryption of sensitive data at rest (for example salaries, ID numbers, bank details).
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
- Creating or sending purchase orders to suppliers.
- Email or SMS **alerts** (email is used only for account flows such as invitations and password recovery).
- Pooling data across stores for AI training.
- Sales targets per category, product or supplier (store-level only).
- Payslip generation.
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
- Dependency map between services (which module requires which).
- Payroll rules scope and validation source.
