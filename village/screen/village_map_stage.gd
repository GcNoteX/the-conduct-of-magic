class_name VillageMapStage
extends VillageStage

## The village in the evening, as one picture. Buildings that are open can be visited, and the
## shop is where the player goes home to sleep.

signal wants_to_visit(place: VillagePlace)
signal wants_to_sleep

const GOLD_AREA := Rect2(30, 996, 420, 60)
const NEW_OFFSET := Vector2(0, -26)
const NEW_SIZE := 28
const OUTLINE := 12

var _layer := Control.new()
var _gold: Label
var _art: ShopArt


func _init(art: ShopArt) -> void:
	super()
	_art = art
	add_picture(art.village)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	_gold = write_on(self, "", GOLD_AREA, 32, CandlelitStyles.BRIGHT_GOLD)
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_outline(_gold)


func refresh() -> void:
	_gold.text = session.run.summary()
	CandlelitStyles.clear(_layer)
	for place in session.village.places:
		# Somebody who only passes through isn't there at all on other days
		if place.every_days > 0 and not session.is_open(place):
			continue
		_add_building(place)
	var home := _add_thing(_art.shop_building, _art.shop_position)
	home.hint = "The shop. Go home and sleep."
	home.picked.connect(wants_to_sleep.emit)


func _add_building(place: VillagePlace) -> void:
	var thing := _add_thing(place.building, place.position)
	thing.set_meta(&"place", place)
	if not session.is_open(place):
		thing.set_dark(true)
		thing.hint = "%s. Not open yet." % place.display_name
		return
	thing.hint = place.display_name
	thing.picked.connect(wants_to_visit.emit.bind(place))
	if session.is_new(place):
		_outline(thing.add_note("New", Vector2(thing.size.x / 2.0, 0.0) + NEW_OFFSET, NEW_SIZE))


func _add_thing(texture: Texture2D, at: Vector2) -> VillageThing:
	var out := VillageThing.new(texture)
	out.position = at
	_layer.add_child(out)
	return out


func _outline(label: Label) -> void:
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.add_theme_color_override(&"font_outline_color", CandlelitStyles.INK)
