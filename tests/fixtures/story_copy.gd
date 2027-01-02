class_name StoryCopy
extends RefCounted

## A copy of the town's story files in the user folder, for tests that change and save them

const FOLDER := "user://story_test/content"
const KINDS: Array[String] = ["", "people", "visitors", "quests", "stalls", "goods"]


## Makes a fresh copy and opens it
static func open() -> StoryDocument:
	make()
	var out := StoryDocument.new(StoryFiles.new(FOLDER))
	out.load_all()
	return out


static func make() -> void:
	StoryUnsaved.forget(FOLDER)
	for kind in KINDS:
		var from := StoryFiles.TOWN_FOLDER.path_join(kind)
		var to := FOLDER.path_join(kind)
		DirAccess.make_dir_recursive_absolute(to)
		for old in DirAccess.get_files_at(to):
			DirAccess.remove_absolute(to.path_join(old))
		for file in DirAccess.get_files_at(from):
			var text := FileAccess.get_file_as_string(from.path_join(file))
			for story_kind in KINDS.slice(1):
				text = text.replace(
					"%s/%s/" % [StoryFiles.TOWN_FOLDER, story_kind], "%s/%s/" % [FOLDER, story_kind]
				)
			text = text.replace(StoryFiles.TOWN_FOLDER + "/terrain.tres", FOLDER + "/terrain.tres")
			var copy := FileAccess.open(to.path_join(file), FileAccess.WRITE)
			copy.store_string(text)
