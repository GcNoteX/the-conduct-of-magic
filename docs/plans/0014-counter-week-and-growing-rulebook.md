# 0014: Counter refinements: a week of customers and a growing rulebook

**Status:** Draft. Built on the recommended answers while Gavin was away (he said to keep developing when he isn't chatting); the PR stays a draft until he approves this sheet. [Claude Doc](https://claude.ai/artifact/R3nkTipDHCEbtwc2qN4GYW)
**Design doc:** §5 Commissions, §6 Rules you inspect against ("Rules can change over time, the way they do in Papers, Please")
**PRs:** one, off main

## Goal
The counter has something new to check every day for a full week. Before this, the demo customers stopped after day 3 and the rulebook never changed. Now customers come on days 1 to 7, the rulebook gains a rule on day 4 and on day 6, and the counter tells you when a rule is new.

## Scope
**In:**
- **Rules that start on a day.** Each rule has a first day. The rulebook only lists and checks rules in force, and marks a rule "New today" on its first day. The status line says so when the day opens.
- **Forged IDs (day 4).** An adventurer ID carries the guild branch that issued it. A new rule lists the real branches; an ID from any other branch is a forgery.
- **Kingdom bans (day 6).** A new rule kind: a kingdom bans some enchantments for its residents, papers or not. The demo bans Kindle for Velmor residents.
- **Customers on days 4 to 7.** Three a day, mixing honest jobs with each kind of rule break, including the two new ones.
- **A line from each new customer.** The slip gains an optional remark, shown under their name: a hint about who they are, never the answer.
- **Queue count.** The customer's tag line says how many more are waiting.
- **Added after a playtest:** a refused customer answers back with a fixed line (`refused_remark` on the slip); the day-end tally counts how many calls agreed with the rulebook; an empty counter shows no blank papers and says when the demo's customers end.

**Out:**
- How you flag a problem (link fields, stamp only, checklist). Still open; this keeps Accept and Refuse.
- Refused customers coming back with proper papers, and a watch list.
- Money penalties for wrong calls. The end-of-day tally keeps marking calls right or wrong.
- Ward and the customers who ask for it (Elsa, Tomas, Jory, Mara) stay exactly as they are.
- The table side and the hand-over to it.

## Design questions for Gavin
| # | Question | Recommended answer (built) |
|---|---|---|
| 1 | When do new rules arrive? | Day 4 forged IDs, day 6 the Velmor Kindle ban. One new check every couple of days. |
| 2 | What makes an ID forged? | A guild branch not on the rulebook's list. Real ones: Astren Hall, Velmor Hall, Greywater Lodge. |
| 3 | Do IDs from before day 4 need a branch? | No. The branch check only applies from day 4, so the first three days are unchanged. |
| 4 | Does a ban beat a permit? | Yes. A Velmor resident can't buy Kindle from day 6 even with a valid permit. |

## Approach
`CounterRule` gains `from_day`. `Rulebook.problems()` skips rules not yet in force; `rules_on(day)` and `new_rules_on(day)` give the rules to list and the new ones. Two new rule Resources, `KnownBranchRule` and `KingdomBanRule`, go in the demo rulebook with `from_day` 4 and 6. `AdventurerId` gains `branch`; `CommissionSlip` gains `remark`. The counter lists only the rules in force, marks new ones, shows the remark and the queue count.

| Kind | Name | New / changed | Purpose |
|---|---|---|---|
| Resource | `CounterRule` | Changed | `from_day`, the first day the rule applies |
| Resource | `Rulebook` | Changed | Skips rules not yet in force; `rules_on`, `new_rules_on` |
| Resource | `KnownBranchRule` | New | IDs must come from a listed guild branch |
| Resource | `KingdomBanRule` | New | A kingdom bans enchantments for its residents |
| Resource | `AdventurerId` | Changed | `branch` |
| Resource | `CommissionSlip` | Changed | `remark`, `refused_remark` |
| Scene | `Counter` | Changed | Rules in force, "New today", remark, queue count |
| Resource | `visit_10` to `visit_21` | New | Customers on days 4 to 7 |

## Save data impact
None that breaks old saves. The new fields have defaults, and saves refer to visits and rules by path.

## Alternatives considered
- A separate rulebook per day: simpler to read, but every day repeats every rule, and a changed rule means editing many files.
- Random walk-ins after day 3 (as the bot does): more days, but nothing authored to check against new rules.

## Risks
- More customers means more money in play. The economy sim keeps its own list of visits, so its report is unchanged (checked: identical before and after).

## How to see it working
Run `day/day.tscn`, press F3 through the days, and check each day's customers against the rulebook. GUT tests in `tests/gut/test_counter_week.gd` cover rules in force by day, the two new rules, and each new customer's intended call; `test_customer_jobs.gd` already checks every job can be carved on its item.

## Steps
1. One PR with all of the above, plus the test report.
