class_name InterfaceSounds
extends Node

## Gives every button in the game its sounds as soon as it appears, so screens don't have to.
## A press that already made a sound of its own, such as coins, doesn't click as well.

## The mouse has to have moved this shortly ago for a button under it to sound. Otherwise
## buttons that appear under a mouse that lies still would.
const MOVING_SECONDS := 0.1

var _since_moved := INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	_since_moved += delta


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and not motion.relative.is_zero_approx():
		_since_moved = 0.0


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node
		if not button.pressed.is_connected(_on_pressed):
			button.pressed.connect(_on_pressed)
			button.mouse_entered.connect(_on_hovered.bind(button))
		if button is OptionButton:
			var options: OptionButton = button
			options.item_selected.connect(_on_pressed.unbind(1))
	elif node is SettingsMenu:
		SoundPlayer.play(Sounds.PANEL_OPEN)
		node.tree_exiting.connect(SoundPlayer.play.bind(Sounds.PANEL_CLOSE))


func _on_hovered(button: BaseButton) -> void:
	if not button.disabled and _since_moved < MOVING_SECONDS:
		SoundPlayer.play(Sounds.BUTTON_HOVER)


## Waits for the rest of the press to happen, in case that sounds too
func _on_pressed() -> void:
	_sound_press.call_deferred()


func _sound_press() -> void:
	if not SoundPlayer.has_just_played():
		SoundPlayer.play(Sounds.BUTTON_PRESS)
