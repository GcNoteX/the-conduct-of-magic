class_name SoundEffect
extends Resource

## One short sound: its takes, how loud it is, and how often it may be heard. SoundPlayer plays
## it. Open res://tools/sound_board/sound_board.tscn to hear every one and change these by ear.

## Which volume slider it follows
@export_enum("SFX", "Interface", "Ambience") var bus: String = "SFX"
## Different recordings of the same thing. One is picked each time, never the same twice in a row.
@export var takes: Array[AudioStream] = []
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var volume_db: float = -12.0
## Each play is up to this much louder or quieter
@export_range(0.0, 6.0, 0.1, "suffix:dB") var volume_variation_db: float = 0.0
## Each play is up to this much higher or lower
@export_range(0.0, 6.0, 0.05, "suffix:semitones") var pitch_variation: float = 0.0
## Asking again sooner than this does nothing
@export_range(0.0, 5.0, 0.01, "suffix:s") var cooldown: float = 0.05
## How many can be heard at once. One more makes the oldest give way.
@export_range(1, 8) var most_at_once: int = 2
## How much quieter the music gets while this plays. Only for moments that matter.
@export_range(0.0, 12.0, 0.5, "suffix:dB") var ducks_music_db: float = 0.0
## Moved up or down to fit the song that's playing. For sounds with notes in them.
@export var follows_song: bool = false
