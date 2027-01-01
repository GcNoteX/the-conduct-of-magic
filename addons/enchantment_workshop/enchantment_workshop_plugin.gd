@tool
extends EditorPlugin

## Shows the enchantment workshop as a tab beside 2D, 3D and Script. The workshop itself is an
## ordinary scene (tools/enchantment_workshop), made the first time the tab is opened.

const SCENE := "res://tools/enchantment_workshop/enchantment_workshop.tscn"
const ICON := "res://addons/enchantment_workshop/icon.svg"

var _holder: Control
## Untyped, so the editor can start before it has read the workshop's own scripts
var _workshop: Control


func _enter_tree() -> void:
	# Not a container: the workshop's size must never push the editor's window wider
	_holder = Control.new()
	_holder.clip_contents = true
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holder.hide()
	EditorInterface.get_editor_main_screen().add_child(_holder)


func _exit_tree() -> void:
	_holder.queue_free()
	_workshop = null


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Enchantments"


func _get_plugin_icon() -> Texture2D:
	# The very first time the project opens, the picture hasn't been read yet
	if ResourceLoader.exists(ICON):
		return load(ICON)
	return EditorInterface.get_base_control().get_theme_icon(&"Node", &"EditorIcons")


func _make_visible(visible: bool) -> void:
	_holder.visible = visible
	if not visible:
		return
	if _workshop == null:
		_open.call_deferred()
	else:
		_workshop.read_files()


func _get_unsaved_status(for_scene: String) -> String:
	if not for_scene.is_empty() or _workshop == null or not _workshop.has_changes():
		return ""
	return (
		"The Enchantments tab has changes that aren’t saved."
		+ " They are kept, and will be there next time."
	)


func _open() -> void:
	_workshop = (load(SCENE) as PackedScene).instantiate()
	_workshop.is_in_editor = true
	_workshop.screen_scale = EditorInterface.get_editor_scale()
	_workshop.play_asked.connect(EditorInterface.play_custom_scene)
	_workshop.story_asked.connect(EditorInterface.set_main_screen_editor.bind("Story"))
	_workshop.files_saved.connect(_on_files_saved)
	_holder.add_child(_workshop)


func _on_files_saved(files: Array[String]) -> void:
	var file_system := EditorInterface.get_resource_filesystem()
	for file in files:
		file_system.update_file(file)
