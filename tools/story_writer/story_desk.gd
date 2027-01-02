@tool
class_name StoryDesk
extends RefCounted

## What every part of the story tool shares: the document, the list of problems, and ways to ask
## the main screen to go somewhere or to show something on top

## Show something where it can be changed, with a certain field in view
signal wants_to_go(home: Resource, thing: Resource, property: StringName)
## Show something on the map
signal wants_map(thing: Resource)
## Lay a sheet over everything, such as a list to pick from. Null takes it away.
signal wants_sheet(sheet: Control)
signal problems_changed
## Tell the writer something in a line at the bottom
signal told(text: String)

var document: StoryDocument
var maker: StoryMaker
var shop_maker: StoryShopMaker
var checker: StoryChecker
var problems: Array[StoryProblem] = []


func _init(new_document: StoryDocument) -> void:
	document = new_document
	maker = StoryMaker.new(document)
	shop_maker = StoryShopMaker.new(maker)
	checker = StoryChecker.new(document.world)
	document.changed.connect(_follow_world)


func world() -> StoryWorld:
	return document.world


## Reads the whole story through again
func check() -> void:
	problems = checker.check()
	problems_changed.emit()


func problems_of(thing: Resource, property: StringName) -> Array[StoryProblem]:
	return problems.filter(
		func(p: StoryProblem) -> bool: return p.thing == thing and p.property == property
	)


func problems_in(home: Resource) -> Array[StoryProblem]:
	return problems.filter(func(p: StoryProblem) -> bool: return p.home == home)


func go_to(home: Resource, thing: Resource = null, property: StringName = &"") -> void:
	wants_to_go.emit(home, thing if thing != null else home, property)


func close_sheet() -> void:
	wants_sheet.emit(null)


## Everything is another copy once the files are read again
func _follow_world() -> void:
	if checker.world != document.world:
		checker = StoryChecker.new(document.world)
		problems.clear()
