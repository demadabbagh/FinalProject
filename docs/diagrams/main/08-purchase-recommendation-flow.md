# Flow UC-08: Decide on a purchase recommendation

Actor: **Store Owner**, in the **purchases screen**. Related: FR-PUR-01 to FR-PUR-08, FR-PRD-05, FR-PRD-08, FR-REC-02, FR-REC-07, FR-REC-09.

```mermaid
%% render-size: 3600
%%{init: {"flowchart": {"wrappingWidth": 340, "rankSpacing": 32, "nodeSpacing": 45}}}%%
flowchart TD
    A([Background job or the owner<br/>asks for recommendations]) --> RQ[REC asks PUR for the calculation,<br/>and gives it the quantities<br/>that are already on the way]
    RQ --> B

    subgraph PUR["PUR: calculates, stores nothing"]
        B{"Product discontinued,<br/>or no opening count yet?"}
        B -- yes --> X(["No recommendation<br/>(the reason is shown)"])
        B -- no --> C{Forecast available<br/>for this product?}
        C -- yes --> D[Use forecast demand]
        C -- no --> E[Use rules: stock vs threshold,<br/>shelf life, supply schedule]
        D --> F[Compute what, how much, when<br/>and from which supplier:<br/>need − stock − quantity on the way,<br/>current purchase price, lead time, delivery days]
        E --> F
        F --> G[Attach basis and uncertainty]
    end

    G --> SV

    subgraph REC["REC: stores, follows, learns"]
        SV[Store RECOMMENDATION]
        SV --> H[Purchases screen shows<br/>the calculation and the recommendation]
        H --> I{Owner decision}
        I -- accept --> J["Record DECISION<br/>shown as: approved, not ordered yet<br/>(not on the way, no second recommendation)"]
        I -- modify --> K[Owner edits qty / supplier / date] --> J
        I -- reject --> R[Record DECISION: rejected]
        J --> CF{"Owner confirms the order<br/>was placed, outside the system?"}
        CF -- "not yet" --> J
        CF -- "will not order" --> M
        CF -- yes --> OW["Record PURCHASE_FOLLOW_UP:<br/>quantity, supplier, expected date<br/>= on the way"]
        OW --> GR{"What happened<br/>to the delivery?"}
        GR -- "part arrived<br/>(30 of 50)" --> PT[Only the rest, 20,<br/>stays on the way] --> GR
        GR -- "expected date passed" --> LT["Alert the owner: the supplier is late<br/>the quantity stays on the way"]
        LT --> LD{Owner's answer}
        LD -- "new date" --> GR
        LD -- "will not arrive" --> CL[Close the rest]
        GR -- "all arrived" --> M
        CL --> M
        R --> M[Later: compare with actual outcome:<br/>sales, stock-outs, waste, profit from FIN]
        M --> N[Record OUTCOME and learn per store only<br/>approval is not counted as success]
    end

    N --> O([Done])
```

## Notes

- **One direction only:** REC uses PUR. PUR does not know that REC exists, so there is no cycle. The quantity on the way is an **input** that REC gives to the calculation. If REC is not available, the purchases screen still shows the calculation, and says that quantities on the way are not included.
- **Approval is not an order.** Only a separate confirmation by the owner puts a quantity on the way. The system creates and sends no purchase order: it only remembers what the owner said was ordered.
- **Receipts close the order by themselves:** every goods receipt of the same product and supplier lowers the quantity on the way, the oldest order first. If a past receipt is corrected, the quantity is calculated again.
- **A late supplier is never treated as a cancelled order.** Until the owner answers, the quantity stays on the way, and the recommendation says that it depends on a late delivery.
- **Current purchase price:** the price the owner entered or imported, otherwise the last actual price from the goods receipts. The screen shows both. If the owner changes it, the calculation runs again.
- **Before the opening count** there is no stock quantity to calculate with, so there is no purchase recommendation yet. Everything that does not need stock works as usual.
