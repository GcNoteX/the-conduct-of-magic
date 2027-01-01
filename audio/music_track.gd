class_name MusicTrack
extends Resource

## One song, and who has to be credited for it

@export var stream: AudioStream
@export var title: String = ""
@export var author: String = ""
@export var licence: String = ""


func credit() -> String:
	return "“%s” by %s (%s)" % [title, author, licence]
