class_name TownSaves
extends RefCounted

## Reads and writes the town prototype's own save file, apart from the shop game's

const PATH := "user://saves/town_run.tres"


static func exists(path: String = PATH) -> bool:
	return FileAccess.file_exists(path)


## The saved run, or null if there is none or it can't be used
static func read(path: String = PATH) -> TownRun:
	if not exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	for marker in SaveManager.UNSAFE_SAVE_MARKERS:
		if text.contains(marker):
			push_warning("Refusing to load %s: it isn't a plain save file." % path)
			return null
	var run := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as TownRun
	if run == null or run.format_version != TownRun.FORMAT_VERSION:
		push_warning("The town save at %s can't be read or is from another version." % path)
		return null
	return run


static func write(run: TownRun, path: String = PATH) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err == OK:
		err = ResourceSaver.save(run, path)
	if err != OK:
		push_warning("Couldn't save the town run to %s (error %d)." % [path, err])
	return err
