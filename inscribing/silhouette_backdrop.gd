class_name SilhouetteBackdrop
extends Node2D
## Draws an item's silhouette crisp at any size: the art is resized once to the exact pixels it
## covers, then backdrop.gdshader cuts its alpha at half and fills it flat with a rim, so every
## edge pixel lands on a screen pixel. Openings the art paints dark are drawn darker than the
## fill, seams between parts as faint lighter lines, and ridges in the rim colour. The board and
## the weaving screen draw silhouettes with it.

const SHADER := preload("res://inscribing/backdrop.gdshader")
## How much darker than the fill an opening in the item is drawn
const RECESS_DARKEN := 0.65
## How far from the fill towards the rim colour a seam between parts is drawn
const SEAM_MIX := 0.25

var _source: Texture2D = null
var _rect := Rect2()
var _resized: ImageTexture = null
var _resized_from: Texture2D = null
var _resized_size := Vector2i.ZERO


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER


## Shows `tex` filling `rect` (in the parent's pixels), filled with `fill` and rimmed with `rim`
## `rim_px` pixels wide. A null `tex` hides it.
func show_silhouette(tex: Texture2D, rect: Rect2, fill: Color, rim: Color, rim_px: int) -> void:
	_source = tex
	_rect = Rect2(rect.position.round(), rect.size.round())
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("fill_color", fill)
	mat.set_shader_parameter("rim_color", rim)
	# Openings are a darker shade of the fill (and as clear as it, when the fill is clear)
	var recess := fill.darkened(RECESS_DARKEN)
	recess.a = fill.a
	mat.set_shader_parameter("recess_color", recess)
	var seam := fill.lerp(rim, SEAM_MIX)
	seam.a = fill.a
	mat.set_shader_parameter("seam_color", seam)
	mat.set_shader_parameter("rim_px", maxi(1, rim_px))
	queue_redraw()


func _draw() -> void:
	var size := Vector2i(_rect.size)
	if _source == null or size.x <= 0 or size.y <= 0:
		return
	# Stretching the art by an odd amount would make uneven steps along its edge
	if _resized_from != _source or _resized_size != size:
		var img := _source.get_image()
		if img.is_compressed():
			img.decompress()
		# Clear pixels are black; resizing would blend that into a dark fringe inside the edge
		img.fix_alpha_edges()
		img.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		_resized = ImageTexture.create_from_image(img)
		_resized_from = _source
		_resized_size = size
	draw_texture_rect(_resized, _rect, false)
