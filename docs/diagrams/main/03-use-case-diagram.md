# Use Case Diagram

Actors and the main use cases (UC-01 … UC-14) from the [SRS](../../SRS.docx), chapter 4.
Mermaid has no native UML use-case notation, so actors are drawn as people-shaped nodes and use cases as rounded ovals inside the system boundary.

```mermaid
flowchart LR
    SA(["👤 Super Admin"])
    OW(["👤 Store Owner"])
    EM(["👤 Employee<br/>(with permission)"])
    POS[["POS system<br/>(external, via files)"]]

    subgraph SYS["Smart Supermarket Management System"]
        direction TB
        UC01(["UC-01 Open a new store"])
        UC02(["UC-02 Add employee & set permissions"])
        UC03(["UC-03 Import sales file"])
        UC04(["UC-04 Receive goods by barcode"])
        UC05(["UC-05 Stock count (opening & regular)"])
        UC06(["UC-06 Transfer stock between stores"])
        UC07(["UC-07 Handle customer return & refund"])
        UC08(["UC-08 Decide on purchase recommendation"])
        UC09(["UC-09 Compare pricing / promotion scenarios"])
        UC10(["UC-10 Set sales target"])
        UC11(["UC-11 Ask the smart assistant & confirm action"])
        UC12(["UC-12 Attendance, shifts & labor cost"])
        UC13(["UC-13 Super Admin support access"])
        UC14(["UC-14 Generate & export report"])
    end

    SA --- UC01
    SA --- UC13

    OW --- UC02
    OW --- UC03
    OW --- UC04
    OW --- UC05
    OW --- UC06
    OW --- UC07
    OW --- UC08
    OW --- UC09
    OW --- UC10
    OW --- UC11
    OW --- UC12
    OW --- UC13
    OW --- UC14

    EM --- UC03
    EM --- UC04
    EM --- UC05
    EM --- UC07
    EM --- UC11
    EM --- UC12
    EM --- UC14

    POS -.->|export files| UC03
    UC03 -.->|"creates pending customer returns"| UC07
```

## Actor summary

| Actor | Use cases |
|---|---|
| Super Admin | UC-01, UC-13 (requests access) |
| Store Owner | All store use cases (full rights in their own stores): UC-02 to UC-12, UC-13 (approves / revokes), UC-14 |
| Employee | Only what the owner granted: UC-03, UC-04, UC-05, UC-07, UC-11, UC-12 (clock in/out), UC-14 |
| POS system | External source of sales, refunds and promotions (files now, API later) |

Only the use cases that make the project different have their own diagram: UC-03 ([06](06-import-sales-flow.md)), UC-08 ([08](08-purchase-recommendation-flow.md)), UC-09 ([09](09-pricing-scenarios-flow.md)), UC-11 ([10](10-smart-assistant-sequence.md)), and UC-13 as a state diagram in [05](05-security-overview.md). The others are fully described in the SRS, and their rules are in the `database/` files. The full list is in the [diagrams README](../README.md).
