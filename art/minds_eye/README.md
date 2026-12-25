# Mind's-eye board art

The inscribing board's BoardSkin (`board_skin.tres`) and the weaving screen's sprites, drawn for
`BoardSkin.ART_HEX_SIZE` 32, pointy-top. Every PNG, and `board_skin.tres` itself (including
`mat_tint` and `placed_materials`), is made by `source/godot_skin.py`
(`python3 source/godot_skin.py art/minds_eye`), pixel by pixel. Edit the script, not the .tres. There is no blur, gradient,
noise or alpha fade. Hex edges step in a 2-2-2-1 rhythm (the true 30 degree edge), so cells tile
exactly. Rune strokes are vertical, 1:1 or 2:1.

| File | Size | What |
| --- | --- | --- |
| cell.png | 56x64 | one item cell: quiet, dark body with a 2 px ring (a whole game pixel when drawn 1:1 under a 2x UI) |
| outline.png | 64x12 | the item's rim, top edge facing out, repeats |
| magic_nodes.png | 224x64 | four carved rune plates (element-tinted floor, 2 px frame), in RuneSet order: water, fire, wind, stone |
| big_magic_node.png | 112x64 | two-cell node: a fire rune in each cell joined by one groove |
| enchantment_socket.png | 48x48 | a ring socket a material sits in |
| big_enchantment_socket.png | 144x120 | 2x2 node: four cells as one plate with a large ring socket |
| line.png | 64x16 | a flat pale groove (no shadow) so the skin's tints colour it; repeats |
| materials/<id>.png | 40x40 | a material once placed on the board: a flat glassy silhouette with a glint and three motes rising off it (fire_stone, water_stone, red_stone, blue_stone, yellow_stone) |
| weaving/resolution_*.png | 56x64 | coarse, even, fine buttons |
| weaving/node_placed.png | 56x64 | a magic node placed while weaving (blank plate, lit bead) |
| weaving/hover_allowed.png, hover_blocked.png | 56x64 | cell markers for a placement that is allowed or blocked |

The art is pixel art, so it reads best drawn at a whole-number scale with nearest filtering.
