class_name StripArt
extends RefCounted
## Draws a strip of art along a path of points, like a board line or the outline round an item:
## one textured quad per segment, mitred where segments meet so the joins have no gaps, lumps or
## notches. The art's top edge runs along the path's left side, and it repeats along the path,
## so the canvas needs texture repeat on.


## Draws `tex` along `points` on `canvas`, `width` pixels wide and centred on the path. A
## `closed` path also joins its last point to its first. Pixel art stays even along the strip
## because each segment starts the repeat where the one before it ended.
static func draw_path(
	canvas: CanvasItem,
	points: PackedVector2Array,
	tex: Texture2D,
	width: float,
	tint: Color,
	closed: bool = false,
) -> void:
	var count := points.size()
	if count < 2:
		return
	var segments := count if closed else count - 1
	var tile_length := tex.get_width() * width / tex.get_height()
	var u := 0.0
	for i in segments:
		var a := points[i]
		var b := points[(i + 1) % count]
		var left := _left(a, b)
		var at_a := left
		var at_b := left
		if closed or i > 0:
			at_a = _mitre(_left(points[(i - 1 + count) % count], a), left)
		if closed or i < segments - 1:
			at_b = _mitre(left, _left(b, points[(i + 2) % count]))
		var half := width / 2.0
		var u_end := u + a.distance_to(b) / tile_length
		canvas.draw_polygon(
			PackedVector2Array(
				[a + at_a * half, b + at_b * half, b - at_b * half, a - at_a * half]
			),
			PackedColorArray([tint]),
			PackedVector2Array(
				[Vector2(u, 0), Vector2(u_end, 0), Vector2(u_end, 1), Vector2(u, 1)]
			),
			tex
		)
		u = fmod(u_end, 1.0)


## The unit normal to the left of the way a→b runs (up, for a path running right on screen)
static func _left(a: Vector2, b: Vector2) -> Vector2:
	return (b - a).orthogonal().normalized()


## The offset from a corner that lies one unit to the left of both segments meeting there
static func _mitre(left_1: Vector2, left_2: Vector2) -> Vector2:
	return (left_1 + left_2) / (1.0 + left_1.dot(left_2))
