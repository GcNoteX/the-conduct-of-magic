class_name TownNotice
extends PanelContainer

## A sheet with a title, some words and a few buttons, for starting and winning a run

var _box: VBoxContainer


func _ready() -> void:
	theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	custom_minimum_size.x = 760
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	add_child(_box)


## `choices` maps the text of each button to what it does. The first one is the main one.
func open(title: String, words: String, choices: Dictionary[String, Callable]) -> void:
	CandlelitStyles.clear(_box)
	CandlelitStyles.add_label(_box, title, CandlelitStyles.INK_HEADING_LABEL)
	CandlelitStyles.add_text(_box, words, CandlelitStyles.INK_LABEL)
	var variation := CandlelitStyles.GOLD_BUTTON
	for text in choices:
		var button := CandlelitStyles.add_button(_box, text, choices[text], variation)
		button.custom_minimum_size.y = 56
		variation = CandlelitStyles.INK_BUTTON
