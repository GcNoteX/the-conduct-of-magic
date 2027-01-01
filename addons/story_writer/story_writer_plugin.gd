@tool
extends EditorPlugin

## Shows the story tool (tools/story_writer) as a tab at the top of the editor. The tool is only
## loaded when the tab is opened for the first time.

const SCENE := "res://tools/story_writer/story_writer.tscn"

var _writer: StoryWriter


func _exit_tree() -> void:
	if _writer != null:
		_writer.queue_free()
		_writer = null


func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Story"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"Edit", &"EditorIcons")


func _make_visible(visible: bool) -> void:
	if visible and _writer == null:
		_writer = (load(SCENE) as PackedScene).instantiate()
		_writer.is_in_editor = true
		_writer.base_scale = EditorInterface.get_editor_scale()
		_writer.wants_game.connect(_on_game_wanted)
		_writer.saved.connect(_on_saved)
		EditorInterface.get_editor_main_screen().add_child(_writer)
	if _writer != null:
		_writer.visible = visible
		if visible and _writer.desk != null:
			_writer.look_outside()


## Asked when the editor closes
func _get_unsaved_status(for_scene: String) -> String:
	if for_scene.is_empty() and _writer != null and _writer.is_dirty():
		return (
			"Save the changes in the Story tab before closing? If not, they’re kept, and are there"
			+ " again next time."
		)
	return ""


## The editor saves, for instance before running the game
func _save_external_data() -> void:
	if _writer != null and _writer.is_dirty():
		_writer.save()


func _on_game_wanted(scene: String) -> void:
	EditorInterface.play_custom_scene(scene)


func _on_saved(paths: Array[String]) -> void:
	for path in paths:
		EditorInterface.get_resource_filesystem().update_file(path)
