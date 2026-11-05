# Decisions and open questions (VP Finance)

Decisions taken about the spec, and questions still waiting for an answer.
When the spec and code disagree, the spec wins; these entries fill the spec's gaps.

## Decisions

### D1. Refunds and discounts (decided 2026-11-04)
Question: should a refund be entered as negative income or as an expense?
Decision: a refund is an *Income* transaction on a contra-revenue account
(e.g. "iGV Refunds & Returns"). Money leaves the selected location and net revenue goes down
(Dr contra account / Cr location). The mobile UI labels it "Refund / Discount" and the payer
field "Refunded to". Discounts that are only a price reduction (no cash returned) will be
handled in the Exchange module by lowering the expected amount.

### D2. Spending collected money (decided 2026-11-04)
An expense paid from money a member collected uses payment source `MEMBER_HELD` (reduces
Member-held funds); an expense paid from an advance uses `MEMBER_ADVANCE` (reduces Member
advances). They are separate balances.

### D3. No book overdraft (decided with the user)
Bank 1, Bank 2, Petty Cash, member-held funds, advances and amounts owed can never go below zero
(enforced by `TreasuryGuard`).

### D4. Mobile app ID (decided 2026-11-05)
App ID org.aiesec.finbardo (to confirm with the supervisor before any store release; it can never change after publishing).

## Open questions

### Q1. National Committee payments
Which specific accounts do per-product royalties and fixed payments post to, and can they be paid in installments?

### Q2. "Related event" (spec §4.3)
What is an event? The field is not implemented until this is defined.
