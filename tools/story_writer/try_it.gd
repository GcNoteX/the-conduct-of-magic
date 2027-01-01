extends Node

## Starts the town with the player next to somebody from the story tool, holding what they ask
## for. Only for developers, and nothing is saved.

const TOWN_SCENE := "res://town/town.tscn"
const MAIN_MENU := "res://menus/main_menu.tscn"


func _ready() -> void:
	var thing := StoryTrial.read_plan()
	if not OS.is_debug_build() or thing == null:
		push_warning("There is nothing to try. Use “Try it in the game” in the story tool.")
		get_tree().change_scene_to_file.call_deferred(MAIN_MENU)
		return
	start(thing)
	await get_tree().process_frame
	StoryTrial.note_started()


## Opens the town for one quest, visitor, place or stall. The town in memory is changed to let
## them in, which is fine because this game is only for trying.
func start(thing: Resource) -> TownScreen:
	var screen := (load(TOWN_SCENE) as PackedScene).instantiate() as TownScreen
	screen.saves_progress = false
	var world := StoryWorld.new()
	world.town = screen.town
	if thing is QuestDefinition:
		thing.is_draft = false
	elif thing is VisitorNeed:
		_send_only(thing, world.town)
	var trial := StoryTrial.new(world, thing)
	add_child(screen)
	screen.start_with(trial.session.run)
	return screen


## Lets nobody else come by, so the one to try is there at once
func _send_only(visitor: VisitorNeed, town: TownDefinition) -> void:
	for stall in town.stalls:
		if visitor in stall.visitors:
			stall.visitors = [visitor]
