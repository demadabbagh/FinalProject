# ERD: Platform, Users & Permissions

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §3 (multi-tenancy, roles, permissions, support access).
> Owning module: **PLT**.

```mermaid
%% render-size: 2400
erDiagram
    USER {
        uuid id PK
        string email UK
        string full_name
        string password_hash "secure hashing"
        bool is_super_admin "platform operators"
        bool two_factor_enabled "optional, chosen by the user"
        string two_factor_secret "encrypted"
        int failed_login_count "lockout"
        datetime locked_until
        string preferred_language "he / ar / en"
        datetime created_at
    }
    STORE {
        uuid id PK
        uuid owner_user_id FK
        string name
        string status "active / frozen / deletion_requested"
        datetime frozen_at
        bool vat_exempt "whole store sells without VAT, default false"
        bool is_demo "set at creation: generated data only"
        datetime created_at
    }
    STORE_MEMBERSHIP {
        uuid id PK
        uuid store_id FK "separate membership per store"
        uuid user_id FK "nullable until the invitation is accepted"
        bool active
        datetime created_at
    }
    PERMISSION {
        uuid id PK
        uuid store_id FK
        uuid membership_id FK
        string function_code "from the Module Registry, e.g. inventory.batch"
        bool can_view
        bool can_add
        bool can_edit
        bool can_delete
    }
    INVITATION {
        uuid id PK
        uuid store_id FK "store the invitation is for"
        uuid membership_id FK "nullable: set for employee invitations"
        string email
        string role "owner / employee"
        string token_hash
        datetime expires_at
        datetime accepted_at
    }
    SUPPORT_ACCESS_GRANT {
        uuid id PK
        uuid store_id FK
        uuid admin_user_id FK "Super Admin"
        string scope "data needed for the issue"
        string reason
        string status "requested / active / rejected / revoked / expired"
        uuid approved_by FK "store owner"
        datetime approved_at
        datetime expires_at
        datetime revoked_at
    }

    USER ||--o{ STORE : "owns"
    STORE ||--o{ STORE_MEMBERSHIP : "has employees with a login"
    USER |o--o{ STORE_MEMBERSHIP : "logs in as"
    STORE_MEMBERSHIP ||--o{ PERMISSION : "granted"
    STORE ||--o{ INVITATION : "sends"
    STORE_MEMBERSHIP |o--o{ INVITATION : "invited as"
    STORE ||--o{ SUPPORT_ACCESS_GRANT : "access requested for"
    USER ||--o{ SUPPORT_ACCESS_GRANT : "requests"
```

## Rules captured

- **Account and permissions are separate from employee data.** `STORE_MEMBERSHIP` and `PERMISSION` say who can log in and do what. The employee's administrative and financial data is in `EMPLOYEE`, owned by EMP ([07](07-employees-labor-cost.md)).
- An employee **without a login** has an `EMPLOYEE` row and no membership, so they get no permissions and no alerts.
- The owner has full rights in their own stores, so owners need no membership or `PERMISSION` rows.
- **Shared definitions have their own function code** (`masterdata.shared_definition`), separate from the codes for the store's own products and suppliers. Without a `PERMISSION` row for it, an employee cannot edit a shared definition, so only the owner can by default. See [02](02-products-suppliers.md).
- Granting, changing and revoking permissions is audit-logged, including this special permission.
- An employee working in two of the owner's stores has **two memberships and two `EMPLOYEE` rows**, one per store.
- **All services are always on.** There is no `SERVICE` or `STORE_SERVICE` table. The list of modules and their function codes is the **Module Registry in the code**.
- 2FA is **optional**: each user chooses to enable it.
- **Closing a store** sets `status = frozen`; data is kept. Permanent deletion happens only when the owner requests it.
- **In a frozen store** (also after deletion was requested) the owner can only **view and export**. Nothing can be added or changed, employees have no access, and scheduled jobs (training, recurring expenses, periodic checks) skip the store. The owner can still ask to reactivate or permanently delete the store, and can answer or revoke a support access request. Updates that were already stored before the freeze are finished first, and expired report files are still deleted. The check is in [main/05](../main/05-security-overview.md).
- **VAT exemption of the whole store** is `STORE.vat_exempt`. Exemption of one product is in [02](02-products-suppliers.md), and the order of the rules is in [04](04-sales-import-promotions.md).
- **Rows without a store:** `USER` and `STORE` have no `store_id`. A user reads only their own `USER` row, the stores they own or belong to, and their own memberships (`app.current_user_id`). This is what the "my stores" list uses, before a store is chosen.
- **Demo stores** (`is_demo`) are created only by the simulator and hold generated data only. The flag is set when the store is created and never changes, so the simulator can never run on a real store.
