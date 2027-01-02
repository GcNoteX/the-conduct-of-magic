@abstract class_name TableStage
extends VillageStage

## Talking to somebody across a table: they are on the left, and what it is about lies on the
## right, seen from above

signal left

const VIEW_AT := Vector2(54, 104)
const PERSON_AT := Vector2(338, 880)
const PERSON_SCALE := 1.3
## The wall they are seen through
const PERSON_ROOM := 590.0
const BUBBLE_AT := Vector2(100, 838)
const BUBBLE_SCALE := 0.8
## Inside the bubble, whose point is at the top
const WORDS := Rect2(36, 74, 548, 196)
const WORDS_SIZE := 33
const PLAQUE := Rect2(8, 6, 250, 104)
const PLAQUE_SIZE := 38

var art: ShopArt

var _person := VisitorView.new()
var _view: TextureRect
var _bubble: TextureRect
var _speech: Label
## What lies on the table
var _table := Control.new()


func _init(new_art: ShopArt) -> void:
	super()
	art = new_art
	_view = add_picture(art.table_window, VIEW_AT)
	_person.position = PERSON_AT
	add_child(_person)
	add_picture(art.table_front)
	_bubble = add_picture(art.bubble, BUBBLE_AT)
	_bubble.flip_v = true
	_bubble.scale = Vector2.ONE * BUBBLE_SCALE
	_speech = write_on(_bubble, "", WORDS, WORDS_SIZE)
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_table)


## Somebody wide is drawn smaller, so they can be seen whole
func _fit_person() -> void:
	_person.scale = Vector2.ONE * minf(PERSON_SCALE, PERSON_ROOM / _person.width())


func _say(text: String) -> void:
	_speech.text = CandlelitStyles.spoken(text)
	_person.talk()


func _add_plaque(texture: Texture2D, at: Vector2, text: String) -> VillageThing:
	var out := _lay(texture, at)
	write_on(out, text, PLAQUE, PLAQUE_SIZE, Color.WHITE)
	return out


## Puts something on the table, with its middle here
func _lay(texture: Texture2D, middle: Vector2, by: float = 1.0) -> VillageThing:
	var out := VillageThing.new(texture)
	out.show_texture(texture, by)
	out.position = middle - out.size / 2.0
	_table.add_child(out)
	return out
