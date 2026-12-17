# Flow UC-08: Decide on a purchase recommendation

Actor: **Store Owner**, in the **purchases screen**. Related: FR-PUR-01 to FR-PUR-05, FR-PRD-05, FR-PRD-08, FR-REC-02, FR-REC-07, FR-REC-09.

```mermaid
%% render-size: 2400
%%{init: {"flowchart": {"wrappingWidth": 340, "rankSpacing": 32, "nodeSpacing": 45}}}%%
flowchart TD
    A([Background job or the owner<br/>asks for recommendations]) --> RQ[REC asks PUR for the calculation]
    RQ --> B

    subgraph PUR["PUR: calculates, stores nothing"]
        B{"Product discontinued,<br/>or no opening count yet?"}
        B -- yes --> X(["No recommendation<br/>(the reason is shown)"])
        B -- no --> C{Forecast available<br/>for this product?}
        C -- yes --> D[Use forecast demand]
        C -- no --> E[Use rules: stock vs threshold,<br/>shelf life, supply schedule]
        D --> F[Compute what, how much, when<br/>and from which supplier:<br/>current purchase price, lead time, delivery days]
        E --> F
        F --> G[Attach basis and uncertainty]
    end

    G --> SV

    subgraph REC["REC: stores, follows, learns"]
        SV[Store RECOMMENDATION]
        SV --> H[Purchases screen shows<br/>the calculation and the recommendation]
        H --> I{Owner decision}
        I -- accept --> J[Record DECISION]
        I -- modify --> K[Owner edits qty / supplier / date] --> J
        I -- reject --> R[Record DECISION: rejected]
        J --> L[Owner places the order<br/>outside the system]
        L --> M[Later: compare with actual outcome:<br/>sales, stock-outs, waste, profit from FIN]
        R --> M
        M --> N[Record OUTCOME and learn per store only<br/>approval is not counted as success]
    end

    N --> O([Done])
```

## Notes

- **One direction only:** REC uses PUR. PUR does not know that REC exists, so there is no cycle. If REC is not available, the purchases screen still shows the calculation.
- **Current purchase price:** the price the owner entered or imported, otherwise the last actual price from the goods receipts. The screen shows both. If the owner changes it, the calculation runs again.
- **Before the opening count** there is no stock quantity to calculate with, so there is no purchase recommendation yet. Everything that does not need stock works as usual.
