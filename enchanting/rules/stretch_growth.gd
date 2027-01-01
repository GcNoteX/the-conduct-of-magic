@tool
class_name StretchGrowth
extends GrowthPattern

## Stretches every row by plain nodes to the left and right

@export var length: int = 2


func grow(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]:
	var first: Dictionary[int, int] = {}
	var last: Dictionary[int, int] = {}
	for cell in nodes:
		first[cell.y] = mini(first.get(cell.y, cell.x), cell.x)
		last[cell.y] = maxi(last.get(cell.y, cell.x), cell.x)
	var out: Dictionary[Vector2i, NodeType] = {}
	for row in first:
		for step in range(1, length + 1):
			out[Vector2i(first[row] - step, row)] = plain
			out[Vector2i(last[row] + step, row)] = plain
	return out
