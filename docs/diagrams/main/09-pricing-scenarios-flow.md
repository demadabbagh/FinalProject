# Flow UC-09: Compare pricing / promotion scenarios

Actor: **Store Owner**. Promotion scenarios are shown inside the **promotions screen**. Related: FR-REC-03 to FR-REC-12, FR-PRM-03, FR-PRM-06.

```mermaid
flowchart TD
    A([Product needs a pricing or discount decision<br/>e.g. overstock or near expiry]) --> D{Enough data for<br/>a forecast?}
    D -- yes --> F[Demand from the forecast model]
    D -- no --> E[Demand from financial rules<br/>uncertainty will be shown]
    F --> B[Build scenarios]
    E --> B
    B --> S1[Keep current price]
    B --> S2[Promotions at different<br/>discount levels / promo types]
    B --> S3[Return remaining stock to supplier<br/>only if the supplier policy allows]
    S1 --> C
    S2 --> C
    S3 --> C[For each scenario compute:<br/>expected units sold and returned, revenue<br/>using cost, demand, stock,<br/>expiry dates, return credit]
    C --> FP[Ask Finance for the profit or loss<br/>of each scenario<br/>estimated or unknown cost is stated]
    FP --> G[Highlight financial differences<br/>mark recommended scenario]
    G --> H{Owner decision}
    H -- accept recommended --> I[Record DECISION]
    H -- pick other scenario --> I
    H -- modify --> I
    H -- reject --> I
    I --> J[System does NOT change POS prices<br/>or start promotions automatically]
    J --> K[Later: record actual OUTCOME]
    K --> L[Learn preferences separately<br/>from evaluating success]
    L --> M([Done])
```

## Notes

- **Who does what:** PRM owns the promotion data, REC builds and compares the scenarios, and FIN calculates their profit, so there is one profit formula in the system. FIN and PRM do not depend on REC.
- If a product has no known cost, the scenario shows expected units and revenue, and says that profit is not available.
