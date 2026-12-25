# 0013: Weaving, the mind's-eye board and the Lab

**Status:** Draft, waiting for Gavin's approval. Built on the recommended answers so it can be tried (Gavin, 2026-12-25: "assume that if I am not chatting to just continue developing").
**Design doc:** §7.4 Map layout (node arrangements, sealing), §7.8 Refining (to explore), §7.7 First prototype
**PRs:** one combined draft PR (see the test report)
**Review copy:** https://claude.ai/artifact/9oirfz9GL7Px9zXxANGLCS

## Goal
Play the whole enchanting loop in the game with the new art: take an item, weave its map (choose a resolution and place its magic nodes on the item's silhouette), inscribe it on a mind's-eye board, then hand it over. A Lab on the main menu gives a fixed, limited stock of materials and a few practice commissions to try it without playing a day.

## Scope
**In:**
- **Weaving step.** Opening an item that has no map yet shows the weaving screen: the item's silhouette, 3 resolutions, and cells you click to place magic nodes up to the item's cap. Suggest fills the free slots. Seal makes the map and opens inscribing. Re-weave is allowed until the first commit.
- **Maps from silhouettes.** The game builds the hex cells from the item's silhouette picture at the chosen resolution. Cells cut off from the main body are dropped, so there are no orphan clumps.
- **Mind's-eye board.** A new board skin (dark board, runic magic nodes) with the item's silhouette drawn under the cells. It is the table's default; the old skin stays in `art/placeholder/`. With art, the board snaps to 64, 32 or 16 px hexes so the pixel art stays crisp.
- **New items.** 56 items with silhouettes, colour icons, node caps and rune kinds, in `items/catalogue/`.
- **Lab.** A Lab button on the main menu: every catalogue item, every known enchantment, 4 of each of the 5 materials, Restock, Reset, and 4 practice commissions with Deliver. Nothing in the Lab is saved.

**Out:**
- Customer service and counter changes (the "Customer service mechanic" thread owns those). The Day's customers still bring the hand-painted weapons, so the Day only shows weaving once customers bring catalogue items.
- The loom and thread weaving rules (still being prototyped), build materials (dropped), condition cells, fragility, unsealing costs, cleaning, new materials.

## Design questions for Gavin
| # | Question | Recommended answer (built) |
|---|---|---|
| 1 | What does the player do when weaving? | Pick a resolution, then click cells to place magic nodes up to the item's cap. Suggest places nodes so the wanted enchantments have room. |
| 2 | Which resolutions? | Coarse, Even and Fine: 12, 15 and 18 cells along the item's longest side. All unlocked for now. |
| 3 | How many magic nodes? | Each item type has a base cap (4 to 7). Even adds 2 and Fine adds 4. |
| 4 | Can nodes touch? | No: magic nodes need a free cell between them. |
| 5 | Runes on woven nodes (for disenchanting)? | Each item type has one rune kind. Every woven node puts 1 of it on each of its lines and gives 1 back when freed. |
| 6 | When is the weave sealed? | Re-weave freely until the first enchantment is committed; after that it's sealed (§7.4). |
| 7 | What happens to the hand-painted maps? | They stay. Items with a fixed map and no silhouette skip weaving (the three weapons and the carved demo sword). |
| 8 | What's in the Lab? | Every catalogue item, every known enchantment, 4 of each material, Restock, Reset and 4 practice commissions. |

## Approach
A `Weaver` turns an item's silhouette into a `HexMapDefinition` at a chosen resolution: a cell is kept when at least 4 of 7 sample points lie inside the silhouette, then only the largest connected group is kept. The chosen magic nodes become `M` cells with runes from the item's rune kind. The woven map is stored on the `ItemInstance`, and `InscriptionBoard` uses it in place of the definition's fixed map. The map records where the silhouette sits, so `BoardView` draws the silhouette under the cells.

| Kind | Name | New / changed | Purpose |
|---|---|---|---|
| Resource | `WeaveResolution` (`weaving/`) | New | Name, cells along the longest side, extra nodes; 3 `.tres` files |
| Class | `Weaver` (`weaving/weaver.gd`) | New | Silhouette + resolution + node cells → map; Suggest; checks |
| Class | `WeavingScreen` (`weaving/weaving_screen.gd`) | New | The weaving UI over the board; signals `sealed(map)` and `message(text)` up to the table |
| Class | `RuneGlyph` | New | Rune strokes for the fallback node drawing |
| Class | `SuggestFit` (`weaving/suggest_fit.gd`) | New | Scores node spots by how many enchantments fit with every node near a magic node |
| Resource | `EnchantableItemDefinition` | Changed | Adds `silhouette`, `node_cap`, `weave_rune` |
| Resource | `ItemInstance` | Changed | Adds `woven_map`, `get_map()`, `needs_weaving()`, `can_reweave()` |
| Resource | `HexMapDefinition` | Changed | Adds `resolution_name`, `backdrop`, `backdrop_origin`, `backdrop_hex_size` |
| Resource | `BoardSkin` | Changed | Adds `mat_tint`, `backdrop_fill`, `backdrop_rim`, `backdrop_rim_width`, `placed_materials`, `line_outline_tint`, `line_outline_width` |
| Class | `InscriptionBoard`, `SolvabilityCheck`, `ItemThumbnail` | Changed | Read the item's map through `get_map()` |
| Class | `InscribingTable` | Changed | Weaving screen for unwoven items, Re-weave, mind's-eye skin by default, crisp hex sizes, board fitted beside the sidebar, `open_item()` |
| Class | `BoardView` | Changed | Draws a woven item's cells inside its silhouette (`SilhouetteBackdrop`, clipped) |
| Class | `OutlineBand`, `StripArt` (`inscribing/`) | New | Loops of outer edges; strips of art (outline, lines) drawn with mitred joins |
| Class | `PaletteLayout`, `CollapsibleSidebar` | Changed | `reserved_left()` so the board sits beside the sidebar |
| Art | `art/minds_eye/`, `art/items/` | New | Board skin and weaving sprites (weaving-screen thread); silhouettes and icons (silhouettes thread) |
| Scene + class | `Lab` (`lab/`), `LabSetup` | New | The Lab |
| Scene | `MainMenu` | Changed | Lab button |
| Tests | `tests/gut/test_weaving.gd`, `test_lab.gd` | New | Weaving rules, maps from silhouettes, Lab stock, restock, deliver |

## Save data impact
An item's woven map is saved with the item, inside the save. Older saves still load: their items have no woven map, so they use their fixed map.

## Alternatives considered
- **Pick from a few templates only** (§7.8's starting design). Little to decide; the weaving prototype found the biggest template usually wins unless capacity costs much more.
- **The loom (threads decide where nodes can go).** Still being prototyped; it only adds limits to hand placement.
- **Pre-baking a map per item per resolution in Python.** Every new item or resolution would need a re-bake.

## Risks
- Thin parts can vanish at Coarse; the silhouettes were drawn to survive it.
- `InscribingTable` is now over gdlint's 1000-line limit (disabled at the top of the file); splitting it is a follow-up.
- Suggest scores spots against the enchantments (`SuggestFit`, after the prototype thread's finding that even spreading does badly). It can take about a second on the biggest maps. For a customer's item, Suggest also carves the job on a copy of the item (`AutoCarver`) and retries with a little randomness, up to 12 layouts, keeping the one that carves the most.

## How to see it working
See the test report `docs/test-reports/2026-12-25-weaving-and-lab.md`.

## Steps
1. Weaver, data changes, weaving screen, Lab (code).
2. Mind's-eye board skin (`minds-eye-board-art`).
3. Item silhouettes and icons (`item-silhouettes`).
4. Combined branch, test report, one draft PR.
