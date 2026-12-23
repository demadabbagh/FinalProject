# ERD: Employees, Attendance, Shifts & Labor Cost

> Version 5 (2026-12-23), matches the dependency study (version 6) and all team decisions up to that date. Covers intent.md §5.9. This is **not a payroll system**: it records what employees cost the store, and calculates no pay.
> Owning module: **EMP**.

```mermaid
%% render-size: 2400
erDiagram
    EMPLOYEE {
        uuid id PK
        uuid store_id FK "separate record per store"
        uuid membership_id FK "nullable: employees without a login"
        string full_name
        bool active
    }
    ATTENDANCE {
        uuid id PK
        uuid store_id FK
        uuid employee_id FK
        datetime clock_in
        datetime clock_out
        string source "clock / manual"
        uuid edited_by FK "nullable"
    }
    SHIFT {
        uuid id PK
        uuid store_id FK
        uuid employee_id FK
        datetime starts_at
        datetime ends_at
    }
    LABOR_COST_PERIOD {
        uuid id PK
        uuid store_id FK
        date period_start "periods of a store cannot overlap"
        date period_end
        string method "per_employee / total"
        uuid created_by FK
    }
    EMPLOYEE_COST {
        uuid id PK
        uuid store_id FK
        uuid labor_cost_period_id FK "unique with employee_id"
        uuid employee_id FK
        decimal amount "cost to the store, encrypted"
        uuid recorded_by FK
    }

    EMPLOYEE ||--o{ ATTENDANCE : "records"
    EMPLOYEE ||--o{ SHIFT : "scheduled in"
    LABOR_COST_PERIOD ||--o{ EMPLOYEE_COST : "recorded per employee"
    EMPLOYEE ||--o{ EMPLOYEE_COST : "costs"
```

## Rules captured

- **Account and employee are separate.** Login, membership and permissions are in PLT ([01](01-stores-users-permissions.md)). An employee can exist **without a login**; the owner enters their hours.
- **No ID number and no bank details are stored.** They were only needed for payroll, which is out of scope.
- **Shift scheduling** takes the store's working hours and closures into account.
- **Labor cost has two methods, one per period:**

| `method` | Who records it | Where it is |
|---|---|---|
| `per_employee` | The owner records the cost of each employee | `EMPLOYEE_COST` rows (EMP), summed for FIN |
| `total` | The owner enters one total in the store's expenses | One `EXPENSE` row (FIN) that points to this period |

- **No double counting:**
  - a database constraint prevents two overlapping periods in the same store, so a day never has both methods;
  - `EMPLOYEE_COST` rows are accepted only when the method is `per_employee`, and a total expense only when it is `total`;
  - if the method of a period is changed, FIN counts only the current method. The change needs confirmation and is audit-logged.
- **Zero and unknown are different:** an employee with a recorded cost of 0 is zero. An active employee without a row is missing data, and the profit result says so.
- EMP never writes to Finance. FIN reads the **sum** per period, not the cost of a single employee.
- In a report shorter than the period, FIN spreads the sum evenly over the calendar days of the period and says so ([06](06-finance-vat.md)).
- Employee costs are **sensitive**, so they are encrypted at rest and need their own permission to be seen.
- Hours from attendance are for management and reports. The system **never turns hours into pay**.
