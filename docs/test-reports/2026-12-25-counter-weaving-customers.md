# Test report: Customers bring items to weave

**Date:** 2026-12-25
**Planning sheet:** Not macro work. A content follow-up to [0014](../plans/0014-counter-week-and-growing-rulebook.md), on top of plan 0013 (weaving and the Lab).
**PR:** see the PR this report is in

## Branches

| Branch | Contains | Test here? |
|---|---|---|
| `counter-catalogue-customers` | This change, plus everything in `enchanting-loop-lab` (PR #51) and `claude/counter-refinements` (PR #50) | Yes |

It is stacked on both PRs because it needs the catalogue items from #51 and the day 4 to 7 customers from #50. Review it after those two.

## What to test

### A normal day runs counter, weave, inscribe, collect
**Branch:** `counter-catalogue-customers`
**Scene to run:** `res://day/day.tscn` (start a new game)

Five of the day 4 to 7 customers now bring catalogue items that need weaving:
- Day 4: Hana (Glow, lantern) and Corin (Keen, axe)
- Day 5: Lise (Kindle, staff) and Nim (Bastion, round shield)
- Day 7: Ivo (Keen, bow)

The other customers keep the hand-painted weapons, so both kinds show up.

How to test:
1. Press F3 through to day 4, or play days 1 to 3.
2. Accept Hana and Corin. Refuse Dace.
3. At the table, open Hana's lantern. It opens on the weaving screen.
4. Weave it (Suggest nodes, then Seal the weave), then carve Glow and commit it.
5. Do the same for Corin's axe with Keen.
6. End the day, start day 5, and hand both items back at the counter.

Acceptance criteria:
- [ ] On the counter, the slip and "On the counter" card show the catalogue item's name and icon (for example, Lantern).
- [ ] An accepted catalogue item opens on the weaving screen at the table, not straight on the board.
- [ ] After sealing the weave, the item opens on the board and the commission card still shows the customer's enchantments.
- [ ] Once the job is carved and committed, the customer collects the item the next day and pays in full.
- [ ] Days 5 and 7 behave the same with the staff, round shield and bow.
- [ ] Customers with hand-painted weapons (for example, Dace, Pell and Gil) still open straight on the board.

## Known gaps
- The bot and the test helpers weave at Even resolution, with the nodes the weaver suggests. They don't drive the weaving screen.
- Ward customers (Elsa, Tomas, Jory, Mara) are unchanged.
