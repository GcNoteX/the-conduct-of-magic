# Test report: Playable build (everything open, in one checkout)

**Date:** 2026-12-30
**Planning sheet:** No new code. It combines [0013](../plans/0013-weaving-and-lab.md) and [0014](../plans/0014-counter-week-and-growing-rulebook.md), both still drafts.
**PR:** see the PR this report is in

## Branches

| Branch | Contains | Test here? |
|---|---|---|
| `playable-build` | Everything below, merged onto `main` | Yes |
| `counter-catalogue-customers` (PR #52) | Day 4 to 7 customers bring catalogue items to weave | No |
| `enchanting-loop-lab` (PR #51) | Weaving, the mind's-eye board, the Lab, item silhouettes | No |
| `claude/counter-refinements` (PR #50) | A week of customers and a growing rulebook | No |
| `minds-eye-board-art` | One art-script fix not yet in #51 | No |

#52 was built on older copies of #51 and #50. This branch brings in #51's last 20 rounds of art fixes and the one missing art commit. Every merge was clean; no code was written.

## What to test

### Quick play-through
**Branch:** `playable-build`
**Scene to run:** the game (F5). Splash, title, then the main menu.

How to test:
1. **Lab** on the main menu: the free sandbox for weaving and inscribing, with limited materials and a New customer button. Not saved.
2. **New game**: days 1 to 3 at the counter and the inscribing table, as before.
3. Press F3 to skip to day 4. Hana (lantern) and Corin (axe) bring catalogue items that open on the weaving screen at the table. Weave (Suggest nodes, Seal), inscribe, commit, end the day, and hand them back on day 5.
4. Carry on to day 7. No new customers come after day 7.

Acceptance criteria:
- [ ] The game starts and the main menu offers New game, Lab and the rest.
- [ ] The Lab's weaving, board and practice commissions work as in the 0013 report (`2026-12-25-weaving-and-lab.md`).
- [ ] Days 1 to 7 work as in the counter reports (`2026-12-25-counter-week.md`, `2026-12-25-counter-weaving-customers.md`).
- [ ] The board looks like the latest mind's-eye art: lit silhouette, cells clipped inside it, green ring on committed sockets.

## Known gaps
- Ward customers (Elsa, Tomas, Jory, Mara) are unchanged while Ward is undecided, so Ward still doesn't fit their dagger and short sword (3 pending GUT tests).
- Days 1 to 3 customers and some later ones bring the older hand-painted weapons, which skip weaving.
- No customers after day 7.
