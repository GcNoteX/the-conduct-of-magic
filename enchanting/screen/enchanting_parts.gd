class_name EnchantingParts
extends RefCounted

## Everything on the enchanting screen, for an EnchantingLayout to arrange. The parts are made once
## and only move when the layout changes, so nothing the player did is lost.

var view := BindingView.new()
var tools := BoardTools.new()
var tray := ReagentTray.new()
var shelf := ShapeShelf.new()
var recipes := RecipeShelf.new()
var title := Label.new()
var time := Label.new()
## What somebody asked for, if anyone did
var brief := Label.new()
## What is special about this material
var essence := Label.new()
## What just happened, or what to do next
var message := Label.new()
## What the item will have
var outcome := Label.new()
var help := HBoxContainer.new()
var enchant: Button
var put_away: Button
var actions := HBoxContainer.new()


func _init() -> void:
	for label: Label in [title, brief, essence, message, outcome]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Explains traits such as Heated on whatever mentions them
func explain_traits(rules: Array[TraitRule]) -> void:
	for label: Label in [brief, essence, outcome]:
		label.tooltip_text = TraitWords.explain_all(rules)
		label.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE if rules.is_empty() else Control.MOUSE_FILTER_PASS
		)


func all() -> Array[Control]:
	return [
		view,
		tools,
		tray,
		shelf,
		recipes,
		title,
		time,
		brief,
		essence,
		message,
		outcome,
		help,
		actions,
	]


## Gives the words dark ink, for lying on parchment, or light again
func set_on_paper(on_paper: bool) -> void:
	title.theme_type_variation = (
		CandlelitStyles.INK_HEADING_LABEL if on_paper else CandlelitStyles.TITLE_LABEL
	)
	time.theme_type_variation = title.theme_type_variation
	brief.theme_type_variation = CandlelitStyles.INK_LABEL if on_paper else &""
	outcome.theme_type_variation = brief.theme_type_variation
	essence.theme_type_variation = (
		CandlelitStyles.INK_SOFT_LABEL if on_paper else CandlelitStyles.SOFT_LABEL
	)
	message.theme_type_variation = &""
	var heading := CandlelitStyles.INK_HEADING_LABEL if on_paper else CandlelitStyles.HEADING_LABEL
	tray.heading_style = heading
	recipes.heading_style = heading
