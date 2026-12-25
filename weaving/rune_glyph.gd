class_name RuneGlyph
## The carved mark for each rune kind, as straight strokes in a unit box centred on 0 (each
## coordinate from -1 to 1), so weaving and the board can draw magic nodes as runes rather than
## orbs.

const _STROKES: Array = [
	# Water: a stave with two falling branches
	[
		[Vector2(0, -1), Vector2(0, 1)],
		[Vector2(0, -1), Vector2(0.6, -0.4)],
		[Vector2(0, -0.2), Vector2(0.6, 0.4)]
	],
	# Fire: a peak over a stave
	[
		[Vector2(-0.7, 0.1), Vector2(0, -1)],
		[Vector2(0, -1), Vector2(0.7, 0.1)],
		[Vector2(0, -0.4), Vector2(0, 1)]
	],
	# Wind: a zigzag across a stave
	[
		[Vector2(0, -1), Vector2(0, 1)],
		[Vector2(-0.6, -0.5), Vector2(0.6, 0.0)],
		[Vector2(0.6, 0.0), Vector2(-0.6, 0.5)]
	],
	# Stone: a diamond on a stave
	[
		[Vector2(0, -1), Vector2(0, 1)],
		[Vector2(0, -0.6), Vector2(0.5, 0)],
		[Vector2(0.5, 0), Vector2(0, 0.6)],
		[Vector2(0, 0.6), Vector2(-0.5, 0)],
		[Vector2(-0.5, 0), Vector2(0, -0.6)]
	],
]


## The strokes for `rune`, each a pair of end points
static func strokes(rune: RuneSet.Rune) -> Array:
	return _STROKES[rune]
