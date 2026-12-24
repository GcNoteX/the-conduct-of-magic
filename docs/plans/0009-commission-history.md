# 0009: Keep 28 days of collected commissions

**Status:** Approved (2026-12-24)
**Design doc:** none; this follows the long bot playtest finding that saves keep every commission ever taken. Gavin chose 28 days on 2026-12-24.
**PRs:** this one

## Goal
Saves stop growing forever. At the start of each day, commissions that were collected more than 28 days ago are dropped, so the player keeps about a month of history.

## Scope
**In:**
- Record the day each commission is collected.
- Drop collected commissions older than 28 days when a new day starts, before the autosave.
- Older saves load as before. Their already-collected commissions are treated as collected on the day after they were accepted.

**Out:**
- Uncollected commissions are never dropped, however old.
- No ledger, history screen or calendar notes; this only keeps the data so they stay possible.
- No change to today's end-of-day summary.

## Design questions for Gavin
None beyond the 28 days, which he chose.

## Approach
`Commission.collect()` records the day it is collected. When `Day.start_next_day()` begins a new day, it asks the player to drop collected commissions whose collection day is more than 28 days back. Then it autosaves as now. The 28 days is a constant on `Player`, so it is easy to change later.

| Kind | Name | New / changed | Purpose |
|---|---|---|---|
| Resource | `Commission` | Changed | New `collected_day`; `collect()` takes the day and sets it |
| Resource | `Player` | Changed | New `forget_old_commissions(today)` and a `COMMISSION_HISTORY_DAYS := 28` constant |
| Class | `Day` | Changed | Calls it in `start_next_day()` and when loading a save |
| Class | `Counter` | Changed | Passes the day number to `collect()` |

## Save data impact
`Commission` gains `collected_day`, saved with it. Saves stay at format version 1: a save without the field loads, and its collected commissions are treated as collected the day after they were accepted, so they drop out within 28 days of loading. Saves get smaller once old commissions drop.

## Alternatives considered
- **Prune when saving** instead of at the start of a day: the save would differ from the game in memory until the next load. Pruning at the start of a day keeps the two the same.
- **Keep a count of days instead of the collection day**: dates are simpler to test and make a later ledger easier.

## Risks
- Something that later wants a longer history (a yearly ledger, reputation) would need the limit raised. Old data dropped before then can't come back.
- An item must not be dropped while the player still holds it. Only collected commissions are dropped, and collecting already takes the item from the player, so this holds.

## How to see it working
A GUT test plays 40 days of collections and checks that only the last 28 days of collected commissions remain, that uncollected ones stay, and that a save and load keeps `collected_day`. The bot playtest's end-of-run "Commissions kept" column drops from thousands to under about 100.

## Steps
1. One PR: the fields, the pruning, the tests, and this sheet as `docs/plans/0009-commission-history.md`.
