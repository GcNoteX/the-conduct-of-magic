# Test report: Weaving, the mind's-eye board and the Lab

**Date:** 2026-12-25
**Planning sheet:** [0013](../plans/0013-weaving-and-lab.md) (draft, waiting for approval)
**PR:** the draft PR from `enchanting-loop-lab`

## Branches

| Branch | Contains | Test here? |
|---|---|---|
| `enchanting-loop-lab` | Everything below | Yes |
| `weaving-and-lab` | The code: weaving, the board changes, the Lab | Only if testing it alone (it already includes both art branches, because the code points at their files) |
| `minds-eye-board-art` | The mind's-eye board skin, weaving sprites and placed-material art | No, art only |
| `item-silhouettes` | The 56 item silhouettes and icons | No, art only |

## What to test

### The Lab
**Branch:** `enchanting-loop-lab`
**Scene to run:** the game (F5), then **Lab** on the main menu. Or run `res://lab/lab.tscn` (F6).

How to test:
1. Press **Lab**. The table opens on the Chest's weaving screen, with "Lab" and your money in the bar at the top.
2. Open the Materials tab: 4 of each of the 5 materials.
3. Place a few materials on any planned enchantment, then press **Restock materials**: counts go back up to 4.
4. Press **New customer**: a made-up customer brings a random item and asks for one or two enchantments, and their item opens on the weaving screen. The bar says who, what and the pay.
5. Press **Reset the Lab**: everything starts over.

Acceptance criteria:
- [ ] The Lab opens from the main menu, and **Main menu** goes back.
- [ ] The stock is limited (4 of each) and Restock fills it back up.
- [ ] Every New customer job can be done: Suggest at Even leaves room for all their enchantments.
- [ ] Nothing in the Lab touches your saved run.

### Weaving
**Scene to run:** the Lab

How to test:
1. On the Chest's weaving screen, switch between **Coarse**, **Even** and **Fine**. The cells change size over the silhouette, and the node cap changes (6, 8, 10 for the Chest).
2. Click cells to place magic nodes. A cell next to a node shows the blocked marker and says why. Click a node again to remove it.
3. Press **Suggest nodes**: it places nodes so the customer's enchantments (or, for a plain item, every enchantment you know) have room. Then press **Seal the weave**. The mind's-eye board opens with the chest's silhouette under the cells.
4. Press **Re-weave** in the right panel: you're back on the weaving screen with the same resolution and nodes.
5. Commit an enchantment on a woven item: **Re-weave** disappears.
6. Try the Lute and the Chalice at Coarse: thin parts stay connected to the body.
7. Open "Sword" from a New customer who wants Keen or Kindle (or press New customer until one brings a sword), then press **Suggest nodes** at Even. Suggest tries layouts until the job fits with its lines, and if it can't, the message says how many of the enchantments it found room for and to try a finer resolution.

Acceptance criteria:
- [ ] Every catalogue item can be woven at all three resolutions, with no loose clumps of cells.
- [ ] Nodes can't touch and can't go past the cap; the message says why.
- [ ] Sealing opens inscribing on the woven map, and the silhouette lines up with the cells.
- [ ] Re-weave works until the first commit, and gives back any planned materials.
- [ ] For a customer's item, Suggest's layout leaves room to carve the whole job, or says it couldn't.

### The mind's-eye board
**Scene to run:** the Lab, or the test bench `res://test_bench/test_bench.tscn`

How to test:
1. Seal any weave and look at the board: dark cells, runic magic nodes in the item's rune colour, crisp pixels.
2. Collapse and reopen the left sidebar: the board sits beside it, not under it.
3. On the test bench, the hand-painted weapons and the carved sword still work with the new skin (carve, commit, disenchant).

Acceptance criteria:
- [ ] Board art is crisp, not smeared. On woven items the silhouette has a clean 2 px rim and its cells are drawn inside it, like a grid ruled into an outline, so the item's shape reads at a glance; on the old weapons the outline band around the cells joins cleanly at every corner.
- [ ] Openings and seams the art paints show: a lantern's windows, a key's hole, a barrel's hoops. The edge has no dark speckle under the rim.
- [ ] A filled enchantment socket is about as big as a magic node, its ring turns green once committed, and gold lines have a thin dark edge.
- [ ] Switching between weaving and carving, the left and right panels keep their widths, and the right panel's width doesn't change from item to item.
- [ ] The old weapons still carve and disenchant as before.

### Practice commissions and delivering
**Scene to run:** the Lab

How to test:
1. Pick an item marked "for" a customer, for example "Kite shield for Elsa Marrow". The commission card shows what they want.
2. Weave it, inscribe one of the two enchantments and commit.
3. Press **Deliver to the customer**. The bar says what they paid and what was missing, and the item leaves the list.
4. Pick a plain catalogue item: Deliver is greyed out.

Acceptance criteria:
- [ ] Deliver pays the share of the offer for what was done, as at the counter.
- [ ] Deliver only works on practice commissions.

## Known gaps
- The Day's customers still bring the hand-painted weapons, so the Day only shows weaving once customers bring catalogue items. The counter belongs to the "Customer service mechanic" work.
- Suggest can take about a second on the biggest items at Fine, and up to about two seconds on a thin item when the job won't fit.
- At Coarse and Even, thin weapons (sword, wand, spear, mace, warhammer) often can't hold Ward or Bastion; Fine usually can. Which items should take which enchantments is a design question.
- `InscribingTable` is over the 1000-line lint limit (disabled with a note); splitting it is a follow-up.
