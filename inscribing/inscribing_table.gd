# gdlint: disable=max-file-lines
# The table wires every side panel to the board; splitting it into parts is a follow-up (0013).
class_name InscribingTable
extends Control

## The inscribing (carving) side of the day: pick an item, plan enchantments, lines and materials
## on its hex map, then commit. Plans are drafts kept on each item, so switching items and coming
## back keeps them. The Day above it opens it with the player and owns the clock.
## In Disenchant mode the same table plans cuts, dissolves and pull-outs on the item's committed
## carvings (see DisenchantBoard), with the runes in a bar above the board and the plan on the
## right.

## The two palette layouts (sheet 0004), switched with the Palette dropdown
enum Layout { SIDEBAR, QUICK_PALETTE }

const CARVE_HELP := (
	"Drag an enchantment onto the item (R rotates it), or click it to hold it. "
	+ "Press on a node and drag through cells to draw a line; move back to undo. "
	+ "Drag a material onto a node. Right click removes planned things. "
	+ "Commit when every node shows a tick."
)
const DISENCHANT_HELP := (
	"Double-click a material to dissolve it for runes. Click a line to plan cutting it: it costs "
	+ "the runes shown on it. A node gives runes back when its last line is cut. Click an "
	+ "enchantment node to pull it out once all its lines are cut. Right click undoes the last step."
)
const CARVE_LEGEND := (
	"[b]Reading the board[/b]\n"
	+ "Empty nodes show what they need: Fl flame, Wa water, So soft, Ha hard, Sh shiny, "
	+ "any for any material. A gold number means that tier or higher.\n"
	+ "Filled nodes show their material's progress, like 1/2 lines, with a red ring "
	+ "until it's met and a green ring and tick after.\n"
	+ "Hover a node for the details."
)
const DISENCHANT_LEGEND := (
	"[b]Reading the board[/b]\n"
	+ "Each committed line shows what cutting it costs: [color=#4aa3ff]water[/color], "
	+ "[color=#ff7a3d]fire[/color], [color=#bfeccb]wind[/color] and "
	+ "[color=#b49a74]stone[/color] runes. Planned cuts show their step number, red when "
	+ "you can't afford them. A green ring marks a node that pays out in the plan. "
	+ "Nodes show their names: M4 is magic node 4, Keen B is Keen's second node.\n"
	+ "Hover a node or line for its runes."
)
## How much of the workbench shows around the leather mat, in pixels
const MAT_INSET := 18
## Hex sizes the board snaps to when drawn with art, largest first: whole multiples of the art's
## own size keep its pixels crisp. A map too big for the smallest is drawn at the size that fits.
const ART_HEX_SIZES: Array[float] = [64.0, 32.0, 16.0]
## Space kept between the item and the edge of the board area, in pixels
const BOARD_MARGIN := 40.0
## How big item icons are drawn in the item picker
const ITEM_ICON_SIZE := 28
const LAYOUT_NAMES: Array[String] = ["Sidebar", "Quick palette (hold Space)"]
const COUNTER_THEME := preload("res://ui/main_theme.tres")

## Dev tool: prints whether carved items can be disenchanted. Tick Enabled on it to use it.
@export var solvability_check: SolvabilityCheck
## The art the board is drawn with (sheet 0006)
@export var board_skin: BoardSkin = preload("res://art/minds_eye/board_skin.tres")
## Draw the board with board_skin's art; untick to compare with the flat drawing
## The stones you can rush-order at the table; none hides the Supplier button
@export var supplier_catalogue: SupplierCatalogue
## Rush orders at the table cost the catalogue price times this, rounded up
@export var supplier_markup: float = 1.5
@export var use_art: bool = true:
	set(value):
		use_art = value
		if _view:
			_view.skin = board_skin if use_art else null
			_apply_mat_tint()

var player: Player
var board: InscriptionBoard
## The board's disenchant rules while in Disenchant mode, otherwise null
var disenchant: DisenchantBoard
## Materials always listed first, even at zero, so rows don't jump around as they run out
var material_order: Array[EnchantmentMaterialDefinition] = []

var _view: BoardView
var _board_area: BoardDropArea
var _item_picker: OptionButton
var _layout_picker: OptionButton
var _layout: PaletteLayout
var _overlay: Control
var _item_label: RichTextLabel
var _tooltip: PanelContainer
var _tooltip_label: RichTextLabel
var _message_label: Label
var _commit_button: Button
var _carve_button: Button
var _disenchant_button: Button
var _rune_bar: RuneBar
var _plan_panel: DisenchantPlanPanel
var _legend: RichTextLabel
## The Disenchant-mode key to node names, above the board
var _name_key: Label
var _overview: ItemOverview
## Each item's commission, so the table doesn't scan every commission ever taken on each refresh.
## Rebuilt when the commissions change: a new one is added or old ones are dropped.
var _commission_of_item: Dictionary[ItemInstance, Commission] = {}
var _commissions_indexed: int = -1
var _last_commission_indexed: Commission = null
var _commission_card: CommissionCard
var _supplier_button: Button
## A dimmer over the table holding the supplier while it is open
var _supplier_popup: PanelContainer
var _supplier: SupplierPanel
## The weaving step, over the board while the open item has no map yet (plan 0013)
var _weaving: WeavingScreen
## The item being woven, while the weaving screen is up
var _weaving_item: ItemInstance = null
var _reweave_button: Button
var _mat: NinePatchRect


func _ready() -> void:
	_build_ui()
	_supplier_button.visible = supplier_catalogue != null
	_build_overview()
	_set_layout(Layout.SIDEBAR)


func _process(_delta: float) -> void:
	if _tooltip.visible:
		_place_tooltip()


## Starts the table on this player's items, opening the first one
func open(p: Player, shown_materials: Array[EnchantmentMaterialDefinition]) -> void:
	player = p
	_commissions_indexed = -1
	material_order = shown_materials
	board = null
	_view.board = null
	_refresh_items()
	# Opening an item fits its saved carvings to the enchantments' current shapes. Doing it for
	# every item now hands any extra planned materials back to the player, and the item overview
	# then shows each item as it will open.
	for inst in player.items:
		if inst.enchantment_graph_state and inst.get_map():
			InscriptionBoard.new(inst, player)
	if not player.items.is_empty():
		_item_picker.select(0)
		_open_item(0)
	else:
		_refresh_all()
	if solvability_check:
		solvability_check.check_items(player.items, player)


## Called when the table becomes the active side again: picks up items that arrived meanwhile
func resume() -> void:
	if player == null:
		return
	if board != null and board.item not in player.items:
		board = null
		_view.board = null
		disenchant = null
		_view.disenchant = null
	if is_weaving() and _weaving_item not in player.items:
		_close_weaving()
	_refresh_items()
	if board == null and not is_weaving() and not player.items.is_empty():
		_item_picker.select(0)
		_open_item(0)
	else:
		_refresh_all()


## Called before the table is frozen: puts down whatever the player is holding
func suspend() -> void:
	close_supplier()
	_view.cancel()
	get_viewport().gui_cancel_drag()
	_tooltip.visible = false


## Opens the supplier over the table, at the rush-order markup
func open_supplier() -> void:
	if player == null or supplier_catalogue == null:
		return
	_supplier.open(
		player,
		supplier_catalogue,
		supplier_markup,
		"Rush order (+%d%%)" % roundi((supplier_markup - 1.0) * 100.0)
	)
	_supplier_popup.visible = true


func close_supplier() -> void:
	if _supplier_popup:
		_supplier_popup.visible = false


## Buys one stone at the table's price; returns whether the player could afford it
func buy(m: EnchantmentMaterialDefinition) -> bool:
	if _supplier.player == null:
		_supplier.open(player, supplier_catalogue, supplier_markup, "")
	return _supplier.buy(m)


func _on_supplier_purchased(_m: EnchantmentMaterialDefinition, _price: int) -> void:
	_refresh_cards()
	_refresh_commit()


#
# ── Actions ──────────────────────────────────────
#
func _open_item(index: int) -> void:
	var inst := player.items[index]
	if inst.needs_weaving():
		_start_weaving(inst)
		return
	_close_weaving()
	board = InscriptionBoard.new(inst, player)
	_view.board = board
	disenchant = DisenchantBoard.new(board) if is_disenchanting() else null
	_view.disenchant = disenchant
	_fit_board()
	_view.held_enchantment = null
	_refresh_all()
	if board.get_cells().is_empty():
		_set_message("This item's map has no cells. Paint its map scene and press Bake.")


## Shows the weaving screen for `inst`, starting from `previous` when it's being re-woven
func _start_weaving(inst: ItemInstance, previous: HexMapDefinition = null) -> void:
	_view.cancel()
	board = null
	_view.board = null
	disenchant = null
	_view.disenchant = null
	_weaving_item = inst
	_weaving.visible = true
	_overlay.visible = false  # The palette has nothing to place while weaving
	_legend.visible = false  # It explains the board; the weaving panel has its own help
	var commission := _commission_for(inst)
	var wanted := commission.visit.slip.enchantments if commission else player.known_enchantments
	# Suggest checks its layout by carving the customer's job with the materials the player knows
	var materials: Array[EnchantmentMaterialDefinition] = []
	if commission:
		materials = player.materials_in_order(material_order)
	_weaving.open(inst.definition as EnchantableItemDefinition, wanted, previous, materials)
	_refresh_all()
	_set_message("Weave the %s before inscribing it." % _item_name(inst).to_lower())


func _close_weaving() -> void:
	_weaving_item = null
	_weaving.visible = false
	_overlay.visible = true
	_legend.visible = true


## Opens the player's item at `index`, as picking it in the item list does
func open_item_at(index: int) -> void:
	_item_picker.select(index)
	_on_item_picked(index)


## The item open on the table, being woven or inscribed; null when none is
func open_item() -> ItemInstance:
	return board.item if board else _weaving_item


func is_weaving() -> bool:
	return _weaving_item != null


func _on_weave_sealed(map: HexMapDefinition) -> void:
	var inst := _weaving_item
	inst.woven_map = map
	_open_item(player.items.find(inst))
	_set_message("Woven at %s. Now inscribe it." % map.resolution_name)


## Takes the open item's weave apart so it can be woven again. Only allowed before anything is
## committed on it; planned enchantments and their materials go back to the player.
func reweave() -> void:
	if board == null or not board.item.can_reweave():
		return
	var inst := board.item
	if inst.enchantment_graph_state:
		var held := inst.enchantment_graph_state.drop_plans()
		for m in held:
			player.add_material(m, held[m])
		inst.enchantment_graph_state = null
	var previous := inst.woven_map
	inst.woven_map = null
	_start_weaving(inst, previous)


func _on_item_picked(index: int) -> void:
	_open_item(index)
	if solvability_check:
		solvability_check.check_item(player.items[index], player)


func is_disenchanting() -> bool:
	return _disenchant_button.button_pressed


func _set_disenchanting(on: bool) -> void:
	_disenchant_button.set_pressed_no_signal(on)
	_carve_button.set_pressed_no_signal(not on)
	_view.held_enchantment = null
	disenchant = DisenchantBoard.new(board) if on and board else null
	_view.disenchant = disenchant
	if on and disenchant == null:
		_set_message("Weave and carve this item before disenchanting it.")
	elif on and disenchant.carvings().is_empty():
		_set_message(
			"Nothing is carved on this item yet. Commit a carving first, or pick the carved sword."
		)
	elif on:
		_set_message(
			"Plan how to take carvings out. Dissolve a material first: you start with no runes."
		)
	else:
		_set_message("Carving. Your disenchant plan stays on the item.")
	_refresh_all()


## Click-to-hold, kept as a fallback to dragging
func _hold_enchantment(e: Enchantment) -> void:
	if is_disenchanting():
		_set_message("Switch to Carve to place enchantments")
		return
	_view.held_rotation = 0
	_view.held_enchantment = e
	_set_message(
		(
			"Click the item to place %s. Scroll or press R to rotate, right click to put it down."
			% e.enchantment_name
		)
	)


func _on_card_pressed(payload: Resource) -> void:
	if payload is Enchantment:
		_hold_enchantment(payload)
	elif is_disenchanting():
		_set_message(
			(
				"Double-click %s to dissolve it"
				% InscriptionBoard.material_name(payload as EnchantmentMaterialDefinition)
			)
		)
	elif _is_used_up(payload):
		_set_message(_used_up_message(payload))
	else:
		_set_message("Drag the material onto an enchantment node.")


## Whether `payload` is a material the player has none of
func _is_used_up(payload: Resource) -> bool:
	var m := payload as EnchantmentMaterialDefinition
	return m != null and player.get_material_count(m) == 0


func _used_up_message(payload: Resource) -> String:
	return "No %s left" % InscriptionBoard.material_name(payload as EnchantmentMaterialDefinition)


func _on_card_drag_started(payload: Resource) -> void:
	if is_disenchanting():
		_on_card_pressed(payload)
		return
	if _is_used_up(payload):
		_set_message(_used_up_message(payload))
		return
	_view.held_enchantment = null
	if _layout:
		_layout.on_drag_started()
	if payload is Enchantment:
		_view.held_rotation = 0
		_set_message(
			(
				"Drop %s onto the item. Press R or scroll to rotate it while dragging."
				% (payload as Enchantment).enchantment_name
			)
		)
	else:
		_set_message(
			(
				"Drop %s onto an enchantment node. Green rings show the nodes that accept it."
				% InscriptionBoard.material_name(payload as EnchantmentMaterialDefinition)
			)
		)


## Tab is taken here, before the GUI sees it, so it never moves focus between controls
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.keycode != KEY_TAB:
		return
	get_viewport().set_input_as_handled()
	if _layout and not _overview.visible:
		_layout.handle_key(key)


func _unhandled_key_input(event: InputEvent) -> void:
	if _supplier_popup.visible and event.is_action_pressed(&"ui_cancel"):
		close_supplier()
		get_viewport().set_input_as_handled()
		return
	if _handle_overview_key(event as InputEventKey):
		return
	if _layout and _layout.handle_key(event as InputEventKey):
		get_viewport().set_input_as_handled()


func _set_layout(which: Layout) -> void:
	if _layout:
		_layout.queue_free()
	match which:
		Layout.QUICK_PALETTE:
			_layout = QuickPalette.new()
		_:
			_layout = CollapsibleSidebar.new()
	_overlay.add_child(_layout)
	_layout_picker.select(which)
	_refresh_cards()
	_fit_board()


## Plans dissolving `m` (a double-click on its card)
func _on_material_activated(m: EnchantmentMaterialDefinition) -> void:
	if not is_disenchanting():
		_set_message("Drag materials onto enchantment nodes. Dissolving is for Disenchant mode.")
		return
	if disenchant == null:
		return
	var err := disenchant.plan_dissolve(m)
	if err != "":
		_set_message(err)
		return
	_set_message(
		(
			"Planned: dissolve %s for %s. It's held by this item until you commit or undo."
			% [InscriptionBoard.material_name(m), RuneSet.copy_of(m.dissolve_runes).describe()]
		)
	)
	_on_board_changed()


func _on_undo_pressed() -> void:
	if disenchant == null:
		return
	var undone := disenchant.undo_last()
	if undone:
		_set_message("Undid: %s" % disenchant.describe_step(undone))
	_on_board_changed()


func _on_commit_pressed() -> void:
	if is_disenchanting():
		_commit_disenchant()
		return
	var err := board.check_commit()
	if err != "":
		_set_message(err)
		return
	var done := board.commit()
	var names: Array[String] = []
	for p in done:
		names.append(p.enchantment.enchantment_name)
	_set_message("Committed %s. The materials are used up." % ", ".join(names))
	_view.queue_redraw()
	_refresh_all()


func _commit_disenchant() -> void:
	var err := disenchant.check_commit()
	if err != "":
		_set_message(err)
		return
	var done := disenchant.commit()
	var names: Array[String] = []
	for p in done:
		names.append(p.enchantment.enchantment_name)
	_set_message(
		(
			(
				"Pulled out %s. %s cells are free again, the dissolved materials are used up and "
				% [" and ".join(names), "Its" if names.size() == 1 else "Their"]
			)
			+ "leftover runes disperse."
		)
	)
	_on_board_changed()


#
# ── Refreshing ───────────────────────────────────
#
func _refresh_all() -> void:
	_refresh_items()
	_refresh_cards()
	_refresh_item_panel()
	_refresh_commit()
	_refresh_mode()
	_on_hovered("")


func _refresh_mode() -> void:
	var on := is_disenchanting()
	_rune_bar.visible = on
	_name_key.visible = on
	_name_key.text = _name_key_text()
	_plan_panel.visible = on
	var texts := [DISENCHANT_LEGEND, DISENCHANT_HELP] if on else [CARVE_LEGEND, CARVE_HELP]
	_legend.text = "%s\n\n[b]Working[/b]\n%s" % texts
	if on and disenchant:
		_rune_bar.show_runes(disenchant.runes())
		_plan_panel.show_plan(disenchant)


func _refresh_items() -> void:
	_item_picker.clear()
	for inst in player.items:
		var carved := inst.carved_effects() != "nothing"
		var commission := _commission_for(inst)
		var for_whom := " for %s" % commission.visit.slip.customer_name if commission else ""
		var label := _item_name(inst) + for_whom + ("  (carved)" if carved else "")
		var icon := inst.definition.inventory_sprite_normal if inst.definition else null
		if icon:
			_item_picker.add_icon_item(icon, label)
		else:
			_item_picker.add_item(label)
	var open_item := board.item if board else _weaving_item
	var open_index := player.items.find(open_item) if open_item else -1
	if open_index >= 0:
		_item_picker.select(open_index)


func _refresh_cards() -> void:
	if _layout == null or player == null:
		return
	var on := is_disenchanting()
	var enchantment_cards: Array[PaletteCard] = []
	for e in player.known_enchantments:
		var card := _card(
			e, e.enchantment_name, "%d nodes" % e.nodes.size(), _enchantment_tooltip(e), on
		)
		card.draggable = not on
		enchantment_cards.append(card)
	var material_cards: Array[PaletteCard] = []
	for m in player.materials_in_order(material_order):
		var count := player.get_material_count(m)
		var planned := board.planned_count(m) if board else 0
		var sub := "×%d" % count
		if planned > 0:
			sub += "  (+%d planned here)" % planned
		var card := _card(
			m, InscriptionBoard.material_name(m), sub, _material_tooltip(m), count == 0
		)
		card.draggable = not on and count > 0
		material_cards.append(card)
	_layout.set_cards(enchantment_cards, material_cards)


func _card(
	payload: Resource, title: String, sub: String, tip: String, dimmed := false
) -> PaletteCard:
	var card := PaletteCard.new(payload, title, sub, tip, dimmed)
	card.drag_started.connect(_on_card_drag_started)
	card.pressed.connect(_on_card_pressed)
	card.double_clicked.connect(_on_card_double_clicked)
	return card


func _on_card_double_clicked(payload: Resource) -> void:
	if payload is EnchantmentMaterialDefinition:
		_on_material_activated(payload)


func _refresh_item_panel() -> void:
	var open_item := board.item if board else _weaving_item
	_commission_card.show_commission(_commission_for(open_item) if open_item else null)
	_commit_button.visible = board != null
	_reweave_button.visible = board != null and board.item.can_reweave()
	if is_weaving():
		_item_label.text = (
			(
				"[b]%s[/b]\nNot woven yet. Choose a resolution, place its magic nodes and seal "
				+ "the weave to start inscribing."
			)
			% _item_name(_weaving_item)
		)
		return
	if board == null:
		_item_label.text = (
			"[i]No items yet. A customer's item comes here when you accept it at the counter.[/i]"
			if player != null and player.items.is_empty()
			else ""
		)
		return
	var text := "[b]%s[/b]\n" % _item_name(board.item)
	text += "Carved: %s\n" % board.item.carved_effects()
	var drafts: Array[String] = []
	for p in board.state.placements:
		if not p.committed:
			drafts.append(
				(
					"%s (%s)"
					% [
						p.enchantment.enchantment_name,
						"active" if board.is_placement_active(p) else "not active yet"
					]
				)
			)
	text += "Planned: %s" % (", ".join(drafts) if not drafts.is_empty() else "nothing")
	var steps := board.state.disenchant_plan.size()
	if steps > 0:
		text += "\nDisenchant plan: %d step%s" % [steps, "" if steps == 1 else "s"]
	_item_label.text = text


func _refresh_commit() -> void:
	if board == null:
		return
	_commit_button.modulate = Color.WHITE
	if is_disenchanting():
		_refresh_disenchant_commit()
		return
	var candidates := board.commit_candidates()
	var inactive := board.inactive_drafts()
	_commit_button.disabled = candidates.is_empty() or not inactive.is_empty()
	_commit_button.disabled = _commit_button.disabled or not board.dead_lines().is_empty()
	if not board.dead_lines().is_empty():
		_commit_button.text = "Commit (unconnected magic nodes)"
	elif not inactive.is_empty():
		_commit_button.text = "Commit (%s not active)" % inactive[0].enchantment.enchantment_name
	elif candidates.is_empty():
		_commit_button.text = "Commit (nothing planned)"
	else:
		var names: Array[String] = []
		for p in candidates:
			names.append(p.enchantment.enchantment_name)
		_commit_button.text = "Commit " + ", ".join(names)


func _refresh_disenchant_commit() -> void:
	var err := disenchant.check_commit()
	var blocked := disenchant.first_blocked()
	_commit_button.disabled = err != ""
	if blocked >= 0:
		_commit_button.text = "Commit (step %d can't be done)" % (blocked + 1)
		_commit_button.modulate = Color(1, 0.45, 0.45)
	elif disenchant.state.disenchant_plan.is_empty():
		_commit_button.text = "Commit (nothing planned)"
	elif disenchant.planned_pull_outs().is_empty():
		_commit_button.text = "Commit (pull out an enchantment)"
	elif err != "":
		_commit_button.text = "Commit (finish every enchantment you cut)"
	else:
		var names: Array[String] = []
		for p in disenchant.planned_pull_outs():
			names.append(p.enchantment.enchantment_name)
		_commit_button.text = "Commit: pull out " + ", ".join(names)


## Shows the node's (or in Disenchant mode, the line's) details in a tooltip that follows the mouse
func _on_hovered(key: String) -> void:
	if board and disenchant and key != "":
		var tip := _disenchant_tooltip(key)
		if tip != "":
			_show_tooltip(tip)
			return
	if board == null or key == "" or not board.has_node(key):
		_tooltip.visible = false
		return
	var text := ""
	if board.is_magic(key):
		text = "[b]Magic node[/b]\n"
		if board.is_node_committed(key):
			text += "Part of a committed carving."
		elif board.is_dead(key):
			text += "Not chained to an enchantment node. Connect or remove it before committing."
		else:
			text += "Chained to an enchantment."
		text += "\nLines: %d" % board.line_count(key)
	else:
		var p := board.node_placement(key)
		var def := board.node_definition(key)
		text = (
			"[b]%s node[/b]%s\n"
			% [p.enchantment.enchantment_name, " (committed)" if p.committed else ""]
		)
		text += "Needs: %s\n" % def.describe_requirements()
		text += (
			"Lines drawn to it: %d\nMagic nodes reached: %d\n"
			% [board.line_count(key), board.reachable_magic_nodes(key).size()]
		)
		var mat := board.node_material(key)
		if mat == null:
			text += "Material: none yet. Drag one here from the list."
		else:
			text += "Material: %s\nTo activate:\n" % InscriptionBoard.material_name(mat)
			for c in board.condition_status(key):
				text += (
					"%s %s (%s)\n"
					% [
						"[color=#7ee08a]✓[/color]" if c[1] else "[color=#f06060]✗[/color]",
						c[0],
						c[2]
					]
				)
	_show_tooltip(text)


func _show_tooltip(text: String) -> void:
	_tooltip_label.text = text.strip_edges()
	_tooltip.visible = true
	_tooltip.reset_size()
	_place_tooltip()


## The runes of a committed line or node, or "" to fall back to the carving tooltip
func _disenchant_tooltip(key: String) -> String:
	if disenchant.has_edge(key):
		var ends := disenchant.edge_ends(key)
		var text := (
			"[b]Line %s[/b] (part of %s)\n"
			% [disenchant.edge_name(key), disenchant.carving_name(disenchant.edge_placement(key))]
		)
		text += "Cutting costs %s\n" % disenchant.edge_cost(key).describe()
		for n in ends:
			text += (
				"  %s puts %s on it\n"
				% [disenchant.node_label(n), disenchant.node_edge_runes(n).describe()]
			)
		var step := disenchant.planned_step_of_edge(key)
		text += (
			"Planned as step %d. Right click undoes the last step." % (step + 1)
			if step >= 0
			else "Click to plan cutting it."
		)
		return text
	if not board.has_node(key) or disenchant.node_edges(key).is_empty():
		return ""
	var text := "[b]%s[/b]\n" % disenchant.node_name(key)
	text += "Puts %s on each of its lines\n" % disenchant.node_edge_runes(key).describe()
	text += (
		"Gives back %s when its last line is cut\n" % disenchant.node_harvest_runes(key).describe()
	)
	text += "Committed lines: %d" % disenchant.node_edges(key).size()
	var p := board.node_placement(key)
	if p:
		text += (
			"\nClick to pull %s out once all %d lines of its chain are planned cut."
			% [disenchant.carving_name(p), disenchant.chain(p).size()]
		)
	return text


func _place_tooltip() -> void:
	var at := get_global_mouse_position() + Vector2(20, 20)
	var limit := get_viewport_rect().size - _tooltip.size
	_tooltip.position = at.clamp(Vector2.ZERO, limit.max(Vector2.ZERO))


func _on_board_changed() -> void:
	_view.queue_redraw()
	_refresh_all()


func _set_message(t: String) -> void:
	_message_label.text = t


#
# ── Helpers ──────────────────────────────────────
#
## The open commission this item was left for, or null for the player's own items
func _commission_for(inst: ItemInstance) -> Commission:
	var last: Commission = player.commissions.back() if not player.commissions.is_empty() else null
	if _commissions_indexed != player.commissions.size() or _last_commission_indexed != last:
		_commission_of_item.clear()
		for c in player.commissions:
			if not c.collected:
				_commission_of_item[c.item] = c
		_commissions_indexed = player.commissions.size()
		_last_commission_indexed = last
	var c: Commission = _commission_of_item.get(inst)
	return c if c != null and not c.collected else null


func _item_name(inst: ItemInstance) -> String:
	return InscriptionBoard.item_name(inst)


## "Labels: M4 = magic node 4 · Keen B = Keen's second node", naming one of this item's carvings
func _name_key_text() -> String:
	var example := "Keen"
	if disenchant and not disenchant.carvings().is_empty():
		example = disenchant.carving_name(disenchant.carvings().back())
	return "Labels: M4 = magic node 4 · %s B = %s's second node" % [example, example]


func _enchantment_tooltip(e: Enchantment) -> String:
	var t := "%s: %s\n" % [e.enchantment_name, e.effect_description]
	for i in e.nodes.size():
		t += "Node %d accepts %s\n" % [i + 1, e.nodes[i].describe_requirements()]
	return t


func _material_tooltip(m: EnchantmentMaterialDefinition) -> String:
	var attrs: Array[String] = []
	for a in m.material_attributes:
		attrs.append(EnchantmentMaterialDefinition.MATERIAL_ATTRIBUTES.keys()[a])
	var conds: Array[String] = []
	for c in m.activation_conditions:
		if c:
			conds.append(c.describe())
	return (
		"Tier %d · %s\nActivates with: %s"
		% [m.tier, ", ".join(attrs), ", ".join(conds) if not conds.is_empty() else "nothing needed"]
	)


func _fit_board() -> void:
	if board == null or _board_area == null:
		return
	var left := _layout.reserved_left() if _layout else 0.0
	var area := _board_area.size - Vector2(left, 0.0)
	var unit := _view.unit_size()
	var drawn := _view.drawn_unit_size()
	if unit.x <= 0 or unit.y <= 0 or area.x <= 0 or area.y <= 0:
		return
	var fit := minf(area.x / unit.x, area.y / unit.y)
	_view.hex_size = clampf(fit, 8.0, 48.0)
	if use_art and board_skin:
		# Fit the silhouette too, with a margin, unless that would shrink the cells below the
		# art's own size; then only the cells have to fit
		var room := area - Vector2(BOARD_MARGIN, BOARD_MARGIN) * 2.0
		var fit_drawn := minf(room.x / drawn.x, room.y / drawn.y)
		var target := (
			fit_drawn if fit_drawn >= BoardSkin.ART_HEX_SIZE else minf(fit, BoardSkin.ART_HEX_SIZE)
		)
		_view.hex_size = fit
		for s in ART_HEX_SIZES:
			if s <= target:
				_view.hex_size = s
				break
	_view.position = Vector2(left, 0.0) + area / 2.0


#
# ── Item overview ────────────────────────────────
#
## The Items button beside the item picker, and the overview over the board
func _build_overview() -> void:
	var button := Button.new()
	button.text = ItemOverview.OPEN_TEXT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_open_overview)
	_item_picker.get_parent().add_child(button)
	_overview = ItemOverview.new()
	_overview.item_chosen.connect(_on_overview_item_chosen)
	_overview.close_requested.connect(_overview.close)
	add_child(_overview)


func _open_overview() -> void:
	var names: Array[String] = []
	for inst in player.items:
		names.append(_item_name(inst))
	_tooltip.visible = false
	_overview.open(player.items, names)


## Opens the chosen item the same way the item picker does
func _on_overview_item_chosen(index: int) -> void:
	_overview.close()
	_item_picker.select(index)
	_on_item_picked(index)


func _handle_overview_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if event.keycode != ItemOverview.OPEN_KEY:
		return false
	_open_overview()
	get_viewport().set_input_as_handled()
	return true


#
# ── UI construction ──────────────────────────────
#
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # Let board clicks reach the BoardView
	var bg := TextureRect.new()
	bg.texture = WorkshopPalette.WORKBENCH
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var board_column := VBoxContainer.new()
	board_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_column.add_theme_constant_override("separation", 0)
	board_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(board_column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	board_column.add_child(top)
	var modes := ButtonGroup.new()
	_carve_button = _mode_button(top, "Carve", modes)
	_disenchant_button = _mode_button(top, "Disenchant", modes)
	_carve_button.button_pressed = true
	_carve_button.pressed.connect(_set_disenchanting.bind(false))
	_disenchant_button.pressed.connect(_set_disenchanting.bind(true))
	var gap := Control.new()
	gap.custom_minimum_size.x = 24
	top.add_child(gap)
	_rune_bar = RuneBar.new()
	top.add_child(_rune_bar)
	_name_key = Label.new()
	_name_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_name_key)
	var board_stack := Control.new()  # The board, with the palette layout on top of it
	board_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_column.add_child(board_stack)
	var mat := NinePatchRect.new()  # The leather mat the item lies on
	_mat = mat
	mat.texture = WorkshopPalette.LEATHER_MAT
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		mat.set_patch_margin(side, WorkshopPalette.LEATHER_MAT_MARGIN)
	mat.set_anchors_preset(Control.PRESET_FULL_RECT)
	mat.offset_left = MAT_INSET
	mat.offset_top = MAT_INSET
	mat.offset_right = -MAT_INSET
	mat.offset_bottom = -MAT_INSET
	mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_stack.add_child(mat)
	_board_area = BoardDropArea.new()
	_board_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_area.resized.connect(_fit_board)
	board_stack.add_child(_board_area)
	_view = BoardView.new()
	_view.skin = board_skin if use_art else null
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # The board art is pixel art
	_board_area.view = _view
	_view.message.connect(_set_message)
	_view.changed.connect(_on_board_changed)
	_view.hovered.connect(_on_hovered)
	_board_area.add_child(_view)
	_weaving = WeavingScreen.new()
	_weaving.visible = false
	_weaving.sealed.connect(_on_weave_sealed)
	if board_skin:
		_weaving.node_tiles = board_skin.magic_nodes
	_weaving.message.connect(_set_message)
	board_stack.add_child(_weaving)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_stack.add_child(_overlay)

	var right := _panel(root, 400)
	_item_picker = _picker(right, "Item")
	_item_picker.item_selected.connect(_on_item_picked)
	_item_picker.add_theme_constant_override("icon_max_width", ITEM_ICON_SIZE)
	_item_picker.get_popup().add_theme_constant_override("icon_max_width", ITEM_ICON_SIZE)
	_commission_card = CommissionCard.new()
	_commission_card.visible = false
	right.add_child(_commission_card)
	_item_label = _rich(right, 130)
	_commit_button = Button.new()
	_commit_button.custom_minimum_size.y = 44
	_commit_button.clip_text = true
	_commit_button.focus_mode = Control.FOCUS_NONE
	_commit_button.pressed.connect(_on_commit_pressed)
	right.add_child(_commit_button)
	_reweave_button = Button.new()
	_reweave_button.text = "Re-weave (until the first commit)"
	_reweave_button.focus_mode = Control.FOCUS_NONE
	_reweave_button.pressed.connect(reweave)
	right.add_child(_reweave_button)
	_supplier_button = Button.new()
	_supplier_button.text = "Supplier (rush order)"
	_supplier_button.focus_mode = Control.FOCUS_NONE
	_supplier_button.pressed.connect(open_supplier)
	right.add_child(_supplier_button)
	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.custom_minimum_size.y = 60
	_message_label.theme_type_variation = UiStyles.TAG_LABEL
	right.add_child(_message_label)
	_plan_panel = DisenchantPlanPanel.new()
	_plan_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_plan_panel.undo_requested.connect(_on_undo_pressed)
	right.add_child(_plan_panel)
	_legend = _rich(right, 200)
	_legend.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout_picker = _picker(right, "Palette")
	for n in LAYOUT_NAMES:
		_layout_picker.add_item(n)
	_layout_picker.item_selected.connect(func(i: int): _set_layout(i as Layout))

	_build_supplier_popup()
	_apply_mat_tint()

	_tooltip = PanelContainer.new()
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.top_level = true
	_tooltip.visible = false
	_tooltip.theme_type_variation = UiStyles.DARK_TOOLTIP_PANEL
	_tooltip_label = RichTextLabel.new()
	_tooltip_label.bbcode_enabled = true
	_tooltip_label.fit_content = true
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)
	add_child(_tooltip)


func _build_supplier_popup() -> void:
	_supplier_popup = PanelContainer.new()
	_supplier_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_supplier_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(0, 0, 0, 0.6)
	_supplier_popup.add_theme_stylebox_override("panel", dim)
	_supplier_popup.theme = COUNTER_THEME
	_supplier_popup.visible = false
	add_child(_supplier_popup)
	var centre := CenterContainer.new()
	_supplier_popup.add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 600
	box.add_theme_constant_override("separation", 12)
	centre.add_child(box)
	_supplier = SupplierPanel.new()
	_supplier.message.connect(_set_message)
	_supplier.purchased.connect(_on_supplier_purchased)
	box.add_child(_supplier)
	var close := Button.new()
	close.text = "Close (Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_supplier)
	box.add_child(close)


func _apply_mat_tint() -> void:
	if _mat:
		_mat.self_modulate = board_skin.mat_tint if use_art and board_skin else Color.WHITE


func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v


func _picker(parent: Control, title: String) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = title
	row.add_child(l)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.focus_mode = Control.FOCUS_NONE
	# Sized by the panel, not by its longest entry, so a long item name doesn't widen the panel
	picker.fit_to_longest_item = false
	picker.clip_text = true
	row.add_child(picker)
	return picker


func _mode_button(parent: Control, text: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = Vector2(120, 36)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _rich(parent: Control, height: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = false
	r.custom_minimum_size.y = height
	parent.add_child(r)
	return r
