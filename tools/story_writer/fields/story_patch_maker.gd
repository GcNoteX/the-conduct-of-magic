@tool
class_name StoryPatchMaker
extends RefCounted

## Asks which picture to lay on the map once something is done, or until then, and puts it in the
## middle of the map to be dragged into place


static func open(desk: StoryDesk, mark: StringName, at: Vector2 = Vector2.INF) -> void:
	var where := at if at.is_finite() else desk.world().town.terrain.size / 2.0
	var name := StoryMarks.words_of(mark)
	var answers: Dictionary[String, Callable] = {}
	if mark == &"":
		_pick_picture(desk, mark, false, where)
		return
	answers["Never mind"] = func() -> void: pass
	answers["Goes away then"] = _pick_picture.bind(desk, mark, true, where)
	answers["Appears then"] = _pick_picture.bind(desk, mark, false, where)
	StoryAsk.choose(
		desk, "A picture on the map", "What happens to it once “%s” is done?" % name, answers
	)


## For a picture that isn't about a mark yet: asks which one first
static func ask_when(desk: StoryDesk, at: Vector2) -> void:
	StoryMarkView.open_list(
		desk,
		"When does the picture come or go?",
		"It’s always there",
		func(mark: StringName) -> void: open(desk, mark, at)
	)


static func _pick_picture(desk: StoryDesk, mark: StringName, is_until: bool, at: Vector2) -> void:
	var picker := StoryPicker.new(desk, "Which picture?")
	picker.is_large = true
	var paths := StoryPictures.find("")
	for is_for_map: bool in [true, false]:
		picker.heading = "For the map" if is_for_map else "Everything else"
		for path in paths:
			if StoryPictures.is_for_map(path) == is_for_map:
				picker.add_option(StoryWorld.file_words(path), path, load(path))
	picker.picked.connect(
		func(path: String) -> void:
			desk.wants_map.emit(desk.maker.add_patch(load(path), at, mark, is_until))
	)
	desk.wants_sheet.emit(picker)
