@tool
class_name GrowthPage
extends WorkshopPage

## Sets up one reagent or essence beside a board that grows with it, and tells what the changes
## do before they're saved. ReagentPage and EssencePage fill in the settings.

const RIGHT_WIDTH := EnchantmentPage.RIGHT_WIDTH

var _panel: GrowthPanel
var _problems: ProblemList
var _name: LineEdit
var _impact: ImpactList
var _settings: VBoxContainer
var _facts: VBoxContainer
## What the settings were built from, so they aren't rebuilt under the mouse for nothing
var _built_from: String = ""
## While somebody types in one of the settings, they show what is true already
var _is_typing := false


func _build() -> void:
	var middle := WorkshopStyle.add_column(self)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel = GrowthPanel.new(_library)
	middle.add_child(_panel)
	_problems = ProblemList.new()
	_problems.custom_minimum_size.y = WorkshopStyle.px(ProblemList.HEIGHT)
	middle.add_child(_problems)
	var right := WorkshopStyle.add_column(self, 14)
	right.custom_minimum_size.x = WorkshopStyle.px(RIGHT_WIDTH)
	var card := WorkshopStyle.add_card(right, "", true)
	card.get_parent().size_flags_stretch_ratio = 2.6
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.add_theme_font_size_override("font_size", int(WorkshopStyle.px(26)))
	_name.text_changed.connect(_set_name)
	card.add_child(_name)
	_build_fields(card)
	_settings = WorkshopStyle.add_scroll(card, 10)
	var changes := WorkshopStyle.add_card(right, "What your changes do", true)
	var scroll := WorkshopStyle.add_scroll(changes)
	_impact = ImpactList.new()
	_impact.add_theme_constant_override("separation", int(WorkshopStyle.px(4)))
	scroll.add_child(_impact)
	var facts := WorkshopStyle.add_card(right, "Where it is used", true)
	facts.get_parent().size_flags_stretch_ratio = 0.9
	_facts = WorkshopStyle.add_scroll(facts, 4)


## Fields that are always there, above the ones that depend on the item
func _build_fields(_card: VBoxContainer) -> void:
	pass


func _fill_fields() -> void:
	pass


func _fill_settings() -> void:
	pass


func _fill_facts() -> void:
	pass


## Which board to start on
func _start_row() -> Array[StringName]:
	return []


func _start_essence() -> StringName:
	return &""


func _show_item(is_other: bool) -> void:
	if item == null:
		return
	if is_visible_in_tree():
		_runner.focus_on(null)
	_fill_field(_name, item.draft.display_name)
	_fill_fields()
	var now := ContentSignature.of(item.draft) + str(item.get_instance_id())
	if now != _built_from:
		_built_from = now
		if not _is_typing:
			CandlelitStyles.clear(_settings)
			_fill_settings()
	if is_other:
		_panel.start(_start_essence(), _start_row())
	else:
		_panel.refresh(true)
	_fill_reports()


func _fill_reports() -> void:
	_show_problems()
	_impact.show_impact(_runner.impact, _runner.is_busy())
	CandlelitStyles.clear(_facts)
	_fill_facts()


func _on_studied() -> void:
	if item != null:
		_fill_reports()


func _on_study_moved() -> void:
	if item != null and is_visible_in_tree():
		_impact.show_impact(_runner.impact, _runner.is_busy())
		_show_problems()


func _show_problems() -> void:
	_problems.show_state(ContentProblems.of(item, _library, _runner.study), item, _runner)


## A dropdown of the scripts that can do one job, such as the ways to grow
func _add_kind_picker(
	parent: Node, base: StringName, now: Resource, picked: Callable
) -> OptionButton:
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	var kinds := PlainWords.kinds_of(base)
	for i in kinds.size():
		out.add_item(PlainWords.of_part(kinds[i].name))
		if now != null and now.get_script() == kinds[i].script:
			out.select(i)
	if now == null:
		out.select(-1)
	out.item_selected.connect(func(index: int) -> void: picked.call(kinds[index].script))
	parent.add_child(out)
	return out


func _add_fact(text: String, colour: Color = CandlelitStyles.CREAM) -> void:
	WorkshopStyle.add_small(_facts, text, colour)


func _add_heading(parent: Node, text: String) -> Label:
	var out := CandlelitStyles.add_label(parent, text)
	out.add_theme_color_override("font_color", CandlelitStyles.GOLD)
	return out
