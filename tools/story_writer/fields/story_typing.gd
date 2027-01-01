@tool
class_name StoryTyping
extends RefCounted

## Small help while typing, shared by every text field

const BEFORE_OPENING := " \n\t(“‘—"
## Words that start with something left out, which takes the other quote
const SHORTENED: Array[String] = ["tis", "twas", "em", "til", "cause", "round"]


## Turns straight quotes into the curly ones the game uses. Every letter stays where it was.
static func curl_quotes(words: String) -> String:
	if not ("'" in words or '"' in words or "‘" in words):
		return words
	var out := words
	for i in out.length():
		if out[i] == "'":
			out[i] = "‘" if i == 0 or out[i - 1] in BEFORE_OPENING else "’"
		elif out[i] == '"':
			out[i] = "“" if i == 0 or out[i - 1] in BEFORE_OPENING else "”"
	for word in SHORTENED:
		for ending: String in [" ", ",", ".", "!", "?"]:
			out = out.replace("‘%s%s" % [word, ending], "’%s%s" % [word, ending])
	return out


## Takes Ctrl+Z and Ctrl+Y for the whole tool, so a text field doesn't undo on its own. Returns
## whether it was one of them.
static func undo_or_redo(event: InputEvent, document: StoryDocument) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or not key.is_command_or_control_pressed():
		return false
	if key.keycode == KEY_Y or (key.keycode == KEY_Z and key.shift_pressed):
		document.redo()
		return true
	if key.keycode == KEY_Z:
		document.undo()
		return true
	return false
