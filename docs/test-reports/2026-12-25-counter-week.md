# Test report: Counter refinements, a week of customers and a growing rulebook

**Date:** 2026-12-25
**Planning sheet:** [0014](../plans/0014-counter-week-and-growing-rulebook.md) (draft, awaiting approval)
**PR:** see the PR this report is in

## Branches

| Branch | Contains | Test here? |
|---|---|---|
| `claude/counter-refinements` | Everything below | Yes |

One feature, so the feature branch is the combined branch.

## What to test

### A week at the counter
**Branch:** `claude/counter-refinements`
**Scene to run:** `res://day/day.tscn` (the main scene; start a new game)

How to test:
1. Play the counter on days 1 to 3 as before. Nothing about those customers or rules has changed.
2. Press F3 twice to end each day and confirm the tally, until day 4.
3. On day 4, read the rulebook and serve Hana, Corin and Dace.
4. Carry on to days 5, 6 and 7 and serve everyone, checking their papers against the rulebook.
5. At each day's end, check the tally's ✓ and ✗ against your calls.

Right calls, for checking (accept ✓ / refuse ✗):
- Day 4: Hana ✓, Corin ✓, Dace ✗ (ID from Northmarch Hall, a forgery)
- Day 5: Lise ✓, Pell ✗ (ID ran out on day 4), Nim ✓
- Day 6: Teo ✗ (Kindle is banned in Velmor, permit or not), Ada ✓, Gil ✗ (permit only valid in Velmor)
- Day 7: Rosa ✗ (no ID or permit for Kindle, and banned), Ivo ✓, Bea ✗ (ID says Bea Lorne)

Acceptance criteria:
- [ ] Days 1 to 3 have the same customers and the same four rules as before.
- [ ] Customers come every day from 1 to 7, and the counter is empty from day 8.
- [ ] When no one is waiting, the counter shows no blank papers, only "No one is waiting."
- [ ] Once day 7's customers are served, and on every day after, it also says "No more customers come in this demo after day 7."
- [ ] On day 4 the status line says "New in the rulebook today: rule 5.", and rule 5 is shown in orange with "New today:".
- [ ] On day 5, rule 5 is listed in normal text and nothing is marked new.
- [ ] On day 6 rule 6 (the Velmor ban) is marked new the same way.
- [ ] Adventurer IDs from day 4 on show a Branch line; IDs on days 1 to 3 show "Branch: none".
- [ ] Each customer from day 4 on has a quoted line under their name.
- [ ] While more customers are queued, the tag line reads "A new commission · N more waiting", and the count drops by one each time you serve someone.
- [ ] Following the right calls above gives all ✓ in each day's tally.
- [ ] Refusing a customer from day 4 on adds their quoted reply to the status line (for example Dace: "...Fine. There are other shops.").
- [ ] The day-end tally's counter line reads "At the counter: N of M calls agreed with the rulebook."
- [ ] Accepted jobs from days 4 to 7 reach the inscribing table and can be carved.

## Known gaps
- No penalty yet for a wrong call beyond the tally's ✗.
- No way to point at the problem on the papers; you only accept or refuse.
- Ward customers (Elsa, Tomas, Jory, Mara) are untouched while Gavin decides on Ward, so Ward still doesn't fit their dagger and short sword.
- Placeholder figure for every customer; no portraits.
