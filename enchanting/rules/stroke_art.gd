@tool
class_name StrokeArt
extends Resource

## Drawn lines: each stroke is a list of points with its own width, measured in threads

@export var strokes: Array[PackedVector2Array] = []
@export var widths: PackedFloat32Array = []
