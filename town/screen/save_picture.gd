class_name SavePicture
extends Control

## A small picture of where the player was in a saved run: that part of the town map, as it
## looked then, with the player on it. It's drawn from the save, so saving never has to stop and
## take a photo of the screen.

const PLAYER_RADIUS := 20.0
## Screen pixels for each map unit
const ZOOM := 0.62

var town: TownDefinition
var file: TownSaveFile


func _init(new_town: TownDefinition, new_file: TownSaveFile) -> void:
	town = new_town
	file = new_file
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var at := file.position()
	var half := size / 2.0 / ZOOM
	var middle := at.clamp(half, (town.terrain.size - half).max(half))
	var corner := size / 2.0 - middle * ZOOM
	draw_texture_rect(town.map, Rect2(corner, town.terrain.size * ZOOM), false)
	var finished := file.finished()
	for patch in town.patches:
		if patch.is_shown(finished):
			var area := Rect2(corner + patch.area.position * ZOOM, patch.area.size * ZOOM)
			draw_texture_rect(patch.texture, area, false)
	var night := TownMap.NIGHT_COLOUR
	night.a *= TownClock.darkness(file.minutes())
	draw_rect(Rect2(Vector2.ZERO, size), night)
	MapPainter.pin(self, corner + at * ZOOM, PLAYER_RADIUS, town.player_face, CandlelitStyles.GOLD)
	draw_rect(Rect2(Vector2.ZERO, size), CandlelitStyles.INK, false, 4.0)
