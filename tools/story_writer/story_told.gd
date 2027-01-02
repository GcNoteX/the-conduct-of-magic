@tool
class_name StoryTold
extends PanelContainer

## The line at the bottom that tells the writer what just happened. While the town starts in a
## window of its own it stays until the town is there.

const SECONDS := 5.0
## For long ones, which take longer to read
const SECONDS_PER_LETTER := 0.06
const POLL_SECONDS := 0.25
const MOST_WAIT := 40.0
const STARTING := "Starting the town…"
const STARTED := "The town is open in its own window. Nothing you do there is saved."
const NOT_STARTED := "The town hasn’t opened. Godot’s Output may say why."

var _words: Label
var _until: Timer
var _poll: Timer
var _waited := 0.0


func _ready() -> void:
	theme_type_variation = CandlelitStyles.SLIP_PANEL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_words = StoryLook.label(self, "", CandlelitStyles.INK_LABEL)
	_until = Timer.new()
	_until.one_shot = true
	_until.timeout.connect(hide)
	add_child(_until)
	_poll = Timer.new()
	_poll.timeout.connect(_look_for_town)
	add_child(_poll)
	hide()


func tell(text: String) -> void:
	_words.text = text
	show()
	reset_size()
	_until.start(maxf(SECONDS, text.length() * SECONDS_PER_LETTER))


func wait_for_town() -> void:
	tell(STARTING)
	_until.stop()
	_waited = 0.0
	_poll.start(POLL_SECONDS)


func is_waiting() -> bool:
	return not _poll.is_stopped()


func _look_for_town() -> void:
	_waited += POLL_SECONDS
	if StoryTrial.has_started():
		_poll.stop()
		tell(STARTED)
	elif _waited > MOST_WAIT:
		_poll.stop()
		tell(NOT_STARTED)
	elif not visible or _words.text != STARTING:
		# Something else was told in between
		_words.text = STARTING
		show()
