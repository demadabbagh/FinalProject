# ERD: Products, Suppliers & Store Settings

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §3.1 (shared definitions) and §4 (products, categories, units, status, classification, suppliers, prices, working hours, holidays).
> Owning module: **MD**.

```mermaid
%% render-size: 2800
erDiagram
    CATALOG_PRODUCT {
        uuid id PK
        string barcode UK
        string name
        string category_name
    }
    CLASSIFICATION_RULE {
        uuid id PK
        string match_key "barcode or category"
        string classification "basic / secondary"
    }
    CATEGORY {
        uuid id PK
        uuid owner_id FK "shared by the owner's stores"
        uuid parent_id FK "nullable: sub-categories"
        string name
    }
    PRODUCT {
        uuid id PK
        uuid owner_id FK "shared by the owner's stores"
        string barcode "standard barcode, unique per owner, nullable"
        string name
        uuid category_id FK "nullable until completed"
        uuid catalog_product_id FK "nullable"
        string unit_type "piece / weight"
        bool has_expiry "false for cleaning supplies, bags, batteries..."
    }
    SUPPLIER {
        uuid id PK
        uuid owner_id FK "shared by the owner's stores"
        string name
    }
    STORE_PRODUCT {
        uuid id PK
        uuid store_id FK
        uuid product_id FK "unique with store_id"
        string pos_code "code in this store's POS file, unique per store"
        string status "active / discontinued / seasonal"
        string classification "basic / secondary / unclassified"
        bool is_incomplete "auto-created from sales import"
        decimal selling_price_incl_vat "from the POS"
        bool vat_exempt "product sold without VAT in this store, default false"
    }
    STORE_SUPPLIER {
        uuid id PK
        uuid store_id FK
        uuid supplier_id FK "unique with store_id"
        int lead_time_days
        string delivery_days "e.g. SUN,WED"
        bool accepts_returns
        decimal return_compensation_pct "% of the original purchase cost"
        string return_window_type "days_before_expiry / days_after_receipt"
        int return_window_days
        decimal return_max_qty "max returnable quantity"
    }
    PRODUCT_SUPPLIER {
        uuid store_id PK, FK
        uuid product_id PK, FK
        uuid supplier_id PK, FK
    }
    SUPPLIER_PRICE {
        uuid id PK
        uuid store_id FK
        uuid supplier_id FK
        uuid product_id FK
        decimal price_excl_vat "current purchase price"
        string source "manual / price_list"
        date valid_from
        uuid set_by FK
    }
    STORE_HOURS {
        uuid id PK
        uuid store_id FK
        int weekday
        time opens_at
        time closes_at
    }
    STORE_CLOSURE {
        uuid id PK
        uuid store_id FK
        date date
        string reason "holiday, renovation..."
    }
    HOLIDAY {
        uuid id PK
        string name
        string community "muslim / jewish / christian / public / season"
        date date_from
        date date_to
    }
    STORE_OCCASION {
        uuid id PK
        uuid store_id FK
        uuid holiday_id FK "nullable: local occasion"
        string custom_name
        date date_from
        date date_to
    }

    CATEGORY |o--o{ CATEGORY : "parent of"
    CATEGORY |o--o{ PRODUCT : "groups"
    CATALOG_PRODUCT |o--o{ PRODUCT : "source of"
    PRODUCT ||--o{ STORE_PRODUCT : "sold in store as"
    SUPPLIER ||--o{ STORE_SUPPLIER : "supplies store as"
    STORE_PRODUCT ||--o{ PRODUCT_SUPPLIER : "supplied via"
    STORE_SUPPLIER ||--o{ PRODUCT_SUPPLIER : "supplies"
    PRODUCT_SUPPLIER ||--o{ SUPPLIER_PRICE : "priced in"
    HOLIDAY |o--o{ STORE_OCCASION : "selected as"
```

## Three kinds of rows

| Kind | Tables | Who can see them |
|---|---|---|
| **Central** (no owner, no store) | `CATALOG_PRODUCT`, `CLASSIFICATION_RULE`, `HOLIDAY` | Every store, read-only. Managed by the Super Admin |
| **Shared definitions** (`owner_id`) | `PRODUCT`, `SUPPLIER`, `CATEGORY` | Only the same owner. An employee sees a definition only when it is linked to their store (one exception for suppliers, below) |
| **Per store** (`store_id`) | All the others | Only that store |

## Rules captured

- **Defined once, sold where the owner chooses.** The owner defines a product once. A `STORE_PRODUCT` row means "this store sells it". The same goes for `SUPPLIER` and `STORE_SUPPLIER`.
- **Everything commercial stays per store:** status, classification, selling price, VAT exemption, purchase price, lead time, delivery days and returns policy.
- **The database keeps stores apart.** Per-store tables in every module point to a product with `(store_id, product_id)`, which must exist in `STORE_PRODUCT`. A store can never use a product that is not linked to it. Suppliers work the same way with `STORE_SUPPLIER`.
  - **One exception:** the original supplier of a batch, and the supplier of a return, point to `SUPPLIER` of the same owner. Goods that came from another store keep their supplier even if this store does not work with it ([03](03-inventory.md)). The store sees only the supplier's name, not the terms, prices or policy of another store.
- **Sharing never reveals another store.** An employee cannot see which other stores sell a product, nor any of their data.
- **Matching a product in a POS file:**
  1. by `pos_code` in this store;
  2. otherwise by standard barcode among the owner's definitions: the existing definition is linked to the store;
  3. otherwise a new product is created with `is_incomplete = true`, and the owner is alerted.
- **Store-internal codes are never matched across stores** (for example, scale codes for weighted items), because the same code can mean a different product in each store. They are kept in `pos_code` only.
- **Purchase prices:**
  - `SUPPLIER_PRICE` holds the **current purchase price** that the owner entered or imported from a price list.
  - The **last actual purchase price** is not stored here. It is read from the goods receipts ([03](03-inventory.md)).
  - If no current price was entered, the last actual price is used as the current price.
  - Changing the current price never changes past receipts or past costs. A later receipt never replaces a price the owner entered.
  - Goods sent back to a supplier use neither of these prices, only the original purchase cost of their batch ([03](03-inventory.md)).
- **VAT exemption:** a product is exempt in a store when `STORE_PRODUCT.vat_exempt` or `STORE.vat_exempt` ([01](01-stores-users-permissions.md)) is set. It is used only when the POS file has no VAT data of its own ([04](04-sales-import-promotions.md)), and when a purchase price is entered including VAT. Changing it is audit-logged and never changes the VAT already saved on past rows.
- **Discontinued** products get no purchase recommendations.
- **Closed days** (`STORE_HOURS`, `STORE_CLOSURE`) are not treated as zero-sales days in forecasting, and are not reported as missing sales data.

## Who may edit what

| Action | Tables | Who |
|---|---|---|
| Add a new product or supplier | `PRODUCT` / `SUPPLIER`, with its `STORE_PRODUCT` / `STORE_SUPPLIER` row | Owner, or an employee with the **Add** permission for products or suppliers |
| Edit the store's own data (status, classification, prices, VAT exemption, supply terms, returns policy) | The per-store tables | Owner, or an employee with the **Edit** permission in that store |
| Edit a **shared definition** (name, barcode, category, unit...) | `PRODUCT`, `SUPPLIER`, `CATEGORY` | **Owner only by default**, or an employee who was given the special permission `masterdata.shared_definition` |

- The two edit permissions are **separate**. Permission to edit the store's data never includes shared definitions.
- The special permission covers only definitions **linked to the employee's store**. It never shows them another store's data.
- The rule is the same from every entry point: screens, file import and the assistant. An import by a user without the special permission can add new products, but leaves existing definitions unchanged.
- Every edit, of store data or of a shared definition, is written to `AUDIT_LOG` with the values before and after.
