@tool
class_name WorkshopPage
extends HBoxContainer

## A page of the workshop that works on one thing at a time: the list on the left, and whatever
## the page adds beside it. Pages change drafts only through the undo history.

## The page shows another item now, or none
signal opened(item: WorkshopItem)
## Asks the workshop, which checks who uses it first
signal delete_asked(item: WorkshopItem)

var item: WorkshopItem

var _library: WorkshopLibrary
var _runner: StudyRunner
var _kind: WorkshopItem.Kind
var _list: ContentList
var _built := false


func _init(library: WorkshopLibrary, runner: StudyRunner, kind: WorkshopItem.Kind) -> void:
	_library = library
	_runner = runner
	_kind = kind


func _ready() -> void:
	add_theme_constant_override("separation", int(WorkshopStyle.px(18)))
	_list = ContentList.new(_library, _kind)
	add_child(_list)
	_list.picked.connect(open)
	_list.new_asked.connect(_add_new)
	_list.copy_asked.connect(_duplicate)
	_list.delete_asked.connect(func() -> void: delete_asked.emit(item))
	_build()
	_built = true
	_library.history.changed.connect(_on_changed)
	_runner.finished.connect(_on_studied)
	_runner.moved_on.connect(_on_study_moved)
	open_first()


func open(new_item: WorkshopItem) -> void:
	item = new_item
	_list.refresh(item)
	_show_item(true)
	opened.emit(item)


func open_first() -> void:
	var all := _library.of_kind(_kind)
	open(null if all.is_empty() else all[0])


## After a save, or a change made somewhere else
func refresh() -> void:
	if item == null or item.deleted:
		open_first()
		return
	_list.refresh(item)
	_show_item(false)


## Makes the parts of the page beside the list
func _build() -> void:
	pass


## Fills the page in. `is_other` is true when it was showing something else before.
func _show_item(_is_other: bool) -> void:
	pass


## Whether something is being drawn, and the rest of the page should wait
func _is_mid_stroke() -> bool:
	return false


func _on_studied() -> void:
	pass


func _on_study_moved() -> void:
	pass


## A fresh draft for the New button
func _make_draft() -> Resource:
	return null


func _add_new() -> void:
	var draft := _make_draft()
	draft.id = _library.free_id(_kind, "")
	open(_library.add(_kind, draft))


func _duplicate() -> void:
	var draft := item.draft.duplicate(true)
	draft.display_name = "%s copy" % item.title()
	draft.id = _library.free_id(_kind, draft.display_name)
	var copy := _library.add(_kind, draft)
	open(copy)


func _on_changed(changed: WorkshopItem) -> void:
	if changed.kind != _kind or _is_mid_stroke():
		return
	if item == null or item.deleted:
		open_first()
	elif changed == item:
		refresh()
	else:
		_list.refresh(item)


## Changes one setting of the draft in one undo step
func _change(field: StringName, value: Variant, label: String, joins: bool = false) -> void:
	if item == null or item.draft.get(field) == value:
		return
	_library.history.edit(
		item,
		label,
		func(draft: Resource) -> void: draft.set(field, value),
		String(field) if joins else ""
	)


## Names something new after what is typed, until it has a file
func _set_name(text: String) -> void:
	if item == null or item.draft.display_name == text:
		return
	var id := _library.free_id(_kind, text, item) if item.is_new() else item.draft.id as StringName
	_library.history.edit(
		item,
		"Name",
		func(draft: Resource) -> void:
			draft.display_name = text
			draft.id = id,
		"display_name"
	)


## Puts text in a box without moving the typing mark of the one being typed in
static func _fill_field(field: Control, text: String) -> void:
	if field.get(&"text") != text:
		field.set(&"text", text)
