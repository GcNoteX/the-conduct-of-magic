shader_type canvas_item;

// A woven item's silhouette under its cells: the art's alpha, cut at half, filled flat with a
// rim of `rim_px` pixels along its edge. The texture is resized to the exact pixels it covers,
// so every edge pixel lands on a screen pixel.

uniform vec4 fill_color : source_color = vec4(0.07, 0.06, 0.15, 1.0);
uniform vec4 rim_color : source_color = vec4(0.18, 0.16, 0.38, 1.0);
uniform int rim_px = 2;
// The art paints openings (a lantern's windows, a key's hole) darkest, seams between parts a
// little darker than its body (about 0.057 against 0.096), and ridges lighter. Openings are
// filled with recess_color, seams drawn faintly in seam_color and ridges in rim_color.
uniform vec4 recess_color : source_color = vec4(0.03, 0.03, 0.07, 1.0);
uniform vec4 seam_color : source_color = vec4(0.1, 0.09, 0.22, 1.0);
uniform float recess_below = 0.05;
// Halfway between a seam and the body, so a thin seam keeps an even width once resized
uniform float seam_below = 0.077;
uniform float ridge_above = 0.3;

// Whether a texture pixel is inside: the alpha around it, averaged over 3x3 pixels, is at least
// half. Averaging smooths away single-pixel bumps and notches along the edge. TEXTURE can't be
// passed to a function, so these are macros.
#define ALPHA(uv) (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0))) ? texture(TEXTURE, uv).a : 0.0)
#define INSIDE(uv) ((ALPHA(uv) + ALPHA(uv + vec2(px.x, 0.0)) + ALPHA(uv - vec2(px.x, 0.0)) + ALPHA(uv + vec2(0.0, px.y)) + ALPHA(uv - vec2(0.0, px.y)) + ALPHA(uv + px) + ALPHA(uv - px) + ALPHA(uv + vec2(px.x, -px.y)) + ALPHA(uv + vec2(-px.x, px.y))) >= 4.5)

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (!INSIDE(UV)) {
		discard;
	}
	bool edge = false;
	for (int i = 1; i <= rim_px; i++) {
		float d = float(i);
		edge = edge || !INSIDE(UV + vec2(px.x * d, 0.0));
		edge = edge || !INSIDE(UV - vec2(px.x * d, 0.0));
		edge = edge || !INSIDE(UV + vec2(0.0, px.y * d));
		edge = edge || !INSIDE(UV - vec2(0.0, px.y * d));
	}
	float lum = dot(texture(TEXTURE, UV).rgb, vec3(0.3, 0.59, 0.11));
	if (edge || lum > ridge_above) {
		COLOR = rim_color;
	} else if (lum < recess_below) {
		COLOR = recess_color;
	} else if (lum < seam_below) {
		COLOR = seam_color;
	} else {
		COLOR = fill_color;
	}
}
