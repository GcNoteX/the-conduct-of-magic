class_name MusicTrack
extends Resource

## One song, and who has to be credited for it

@export var stream: AudioStream
@export var title: String = ""
@export var author: String = ""
@export var licence: String = ""
## Seconds of silence at the start of the file, which are left out
@export_range(0.0, 5.0, 0.01) var starts_at: float = 0.0
## How many semitones sounds with notes in them move to fit this song (see SoundEffect)
@export_range(-6, 6) var sounds_shift: int = 0


func credit() -> String:
	return "“%s” by %s (%s)" % [title, author, licence]
