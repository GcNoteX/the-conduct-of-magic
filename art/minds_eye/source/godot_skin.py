"""Mind's-eye BoardSkin art for the game (art/minds_eye/), drawn pixel by pixel for ART_HEX_SIZE 32, pointy-top.

Every slope is a fixed rhythm: hex edges step 2-2-2-1 (28 px across 16 rows, the true 30 degree edge, so cells
tile exactly), rune strokes are vertical, 1:1 or 2:1. No blur, gradients, alpha fades or dither: glows are solid
stepped bands. python3 godot_skin.py out_dir"""
import os
import sys
import numpy as np
from PIL import Image

OUT = sys.argv[1]
os.makedirs(os.path.join(OUT, 'weaving'), exist_ok=True)


def hx(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)] + [255], np.uint8)


CLEAR = np.zeros(4, np.uint8)
# one family: night indigo body, lavender light from the top left
VOID, DEEP, BODY, BODY2, MESH, MESH_HI, LIP, RIM = (hx(c) for c in (
    '#04030a', '#0a0816', '#110e24', '#1a1636', '#241f4c', '#3a3478', '#6a62c0', '#a49cf0'))   # cells a step darker than the nodes' frames
PLATE, DARK = hx('#07060e'), hx('#03020a')
EL = {   # dark .. light; each element differs in lightness as well as hue
    'water': [hx(c) for c in ('#0e2448', '#1e4e9a', '#4a8ae8', '#9cc6ff', '#eef6ff')],   # lifted so it holds its own in greyscale
    'fire': [hx(c) for c in ('#2e0a08', '#7a1e10', '#d4401e', '#ff7a48', '#ffe0cc')],
    'wind': [hx(c) for c in ('#0a2a24', '#1e6a58', '#46c4a0', '#b0ffe4', '#f6fffb')],
    'stone': [hx(c) for c in ('#2a1e0a', '#6a4c1c', '#c8a050', '#fff0a8', '#fffdf0')],
}
GOLD = [hx(c) for c in ('#2a1606', '#6a3c10', '#c8841e', '#ffd36a', '#fff6d0')]
HW = [2, 4, 6, 7, 9, 11, 13, 14, 16, 18, 20, 21, 23, 25, 27, 28]   # half-widths of the top 16 rows: 2-2-2-1


def hex_mask(w=56, h=64, inset=0, ox=0, oy=0, W=None, H=None):
    """A pointy hex of the game's size (56x64 at hex 32), inset by whole pixels, on a W x H canvas at (ox, oy)."""
    W, H = W or w, H or h
    m = np.zeros((H, W), bool)
    cx = ox + w // 2
    for y in range(h):
        yy = y if y < 32 else h - 1 - y
        if yy < 16:
            hw = HW[yy]
        else:
            hw = 28
        m[oy + y, cx - hw:cx + hw] = True
    for _ in range(inset):
        m = erode(m)
    return m


def erode(m):
    e = m.copy()
    e[1:] &= m[:-1]; e[:-1] &= m[1:]; e[:, 1:] &= m[:, :-1]; e[:, :-1] &= m[:, 1:]
    e[0] = e[-1] = False; e[:, 0] = e[:, -1] = False
    return e


def edge(m):
    return m & ~erode(m)


def lit_side(m, img_shape=None):
    """Edge pixels facing the top-left light (their outside neighbour is up or left)."""
    e = edge(m)
    up = np.zeros_like(m); up[1:] = ~m[:-1]; up[0] = True
    lf = np.zeros_like(m); lf[:, 1:] = ~m[:, :-1]; lf[:, 0] = True
    return e & (up | lf), e & ~(up | lf)


def canvas(w, h):
    return np.zeros((h, w, 4), np.uint8)


def save(img, name):
    Image.fromarray(img, 'RGBA').save(os.path.join(OUT, name))


def line(x0, y0, x1, y1):
    pts = []
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            return pts
        e2 = 2 * err
        if e2 >= dy:
            err += dy; x0 += sx
        if e2 <= dx:
            err += dx; y0 += sy


# ------------------------------------------------------------------ cell: quiet, carved into the dark body
def cell():
    img = canvas(56, 64)
    m = hex_mask()
    img[m] = BODY
    img[edge(m) | edge(erode(m))] = MESH   # one even 2 px ring (a whole game pixel at 2x), the same colour on all six edges
    save(img, 'cell.png')


# ------------------------------------------------------------------ outline strip: the item's lit rim
def outline():
    img = canvas(64, 12)
    rows = [MESH_HI] * 4 + [None] * 8   # one quiet band: about 2 px on screen, no dark doubling
    for y, c in enumerate(rows):
        if c is not None:
            img[y] = c
    save(img, 'outline.png')


# ------------------------------------------------------------------ rune glyphs: original, strokes vertical, 1:1 or 2:1
RUNES = {
    'water': [((0, -8), (0, 8)), ((-5, -7), (0, -2)), ((0, -2), (5, -7)), ((-5, -1), (0, 4)), ((0, 4), (5, -1))],
    'fire': [((0, 8), (0, -8)), ((0, -8), (-5, -3)), ((0, -8), (5, -3)), ((0, -2), (-5, 3)), ((0, -2), (5, 3))],
    'wind': [((0, -8), (0, 8)), ((0, -8), (6, -5)), ((6, -5), (0, -2)), ((0, 2), (4, 6))],
    'stone': [((0, -8), (0, 8)), ((0, -4), (5, 1)), ((5, 1), (5, 8)), ((0, -4), (-5, 1)), ((-5, 1), (-5, 8))],
}


def carve_glyph(img, cx, cy, strokes, rp, k=2):
    """A rune cut 2 px wide: soft light pooled round it (one solid band), a dark chisel wall up-left, a lit lip
    down-right, a floor a step darker than the lip, bright stroke ends."""
    g = set()
    for a, b in strokes:
        for x, y in line(cx + a[0] * k, cy + a[1] * k, cx + b[0] * k, cy + b[1] * k):
            vert = abs(b[1] - a[1]) >= abs(b[0] - a[0])
            g.add((x, y)); g.add((x + 1, y) if vert else (x, y + 1))
    for (x, y) in g:
        for dx, dy in ((-1, 0), (0, -1), (-1, -1)):
            if (x + dx, y + dy) not in g:
                img[y + dy, x + dx] = DARK
    for (x, y) in g:
        if (x, y + 1) not in g:
            img[y + 1, x] = rp[3]
        elif (x + 1, y) not in g:
            img[y, x + 1] = rp[3]
    for (x, y) in g:
        img[y, x] = rp[2]


def plate(img, m, rp):
    """A recessed plate: dark floor, one solid band of the element's deep colour inside the wall, a lit lip
    up-left and a dark lip down-right."""
    img[m] = rp[0]                        # a floor tinted by the element, so the plate reads as set in, not punched out
    img[edge(m)] = rp[2]                  # frame ring, even on all six edges
    img[edge(erode(m))] = rp[1]           # a second, deeper ring: the frame is a whole 2 px game pixel wide


def magic_nodes():
    sheet = canvas(224, 64)
    for i, el in enumerate(('water', 'fire', 'wind', 'stone')):
        img = canvas(56, 64)
        cellm = hex_mask()
        img[cellm] = BODY
        m = hex_mask(inset=4)
        plate(img, m, EL[el])
        carve_glyph(img, 28, 32, RUNES[el], EL[el])
        sheet[:, i * 56:(i + 1) * 56] = img
    save(sheet, 'magic_nodes.png')


def big_magic_node():
    """The two-cell well: one long plate across both cells, a fire rune at each end joined by a carved channel,
    an ember pool in the middle drawn as solid stepped bands."""
    img = canvas(112, 64)
    m = hex_mask(ox=0, W=112, H=64) | hex_mask(ox=56, W=112, H=64)
    img[m] = BODY
    p = m.copy()
    for _ in range(4):
        p = erode(p)
    rp = EL['fire']
    plate(img, p, rp)
    for x0 in (24, 88):   # a full-size fire rune in each cell, joined by one groove of the same 2 px weight
        carve_glyph(img, x0, 32, RUNES['fire'], rp, k=2)
    g = [(x, 32) for x in range(38, 75)] + [(x, 33) for x in range(38, 75)]
    for x, y in g:
        img[y, x] = rp[2]   # the same 2 px weight as the rune strokes, no extra lips
    save(img, 'big_magic_node.png')


# ------------------------------------------------------------------ sockets
def ring_socket(img, cx, cy, r_out, r_in, lip, metal):
    yy, xx = np.mgrid[0:img.shape[0], 0:img.shape[1]]
    d = np.hypot(xx - cx + 0.5, yy - cy + 0.5)
    img[d <= r_out] = DARK
    img[(d <= r_out - 1)] = metal[1]
    up = (xx - cx) + (yy - cy) < 0
    band = (d <= r_out - 1) & (d > r_out - 3)
    img[band & up] = metal[3]; img[band & ~up] = metal[1]
    img[(d <= r_out - 3) & (d > r_in)] = metal[2]
    img[(d <= r_in + 1) & (d > r_in)] = metal[0]
    hole = d <= r_in
    img[hole] = PLATE
    img[hole & (d > r_in - 2) & up] = DARK            # the recess: shadow under the top-left wall
    img[hole & (d > r_in - 2) & ~up] = hx('#1e1a3a')   # faint light on the far wall
    import math
    for k in range(0):   # no studs: they vanish when the socket is drawn small
        a = k * math.pi / 4 + math.pi / 8
        x, y = int(round(cx - 0.5 + (r_out - 2.5) * math.cos(a))), int(round(cy - 0.5 + (r_out - 2.5) * math.sin(a)))
        img[y:y + 2, x:x + 2] = metal[4]; img[y + 1, x + 1] = metal[2]


def socket():
    img = canvas(48, 48)
    ring_socket(img, 24, 24, 23, 15, LIP, [hx(c) for c in ('#1a1640', '#3a3478', '#6a62c0', '#a49cf0', '#e6e2ff')])
    save(img, 'enchantment_socket.png')


def big_socket():
    """Four cells (two rows, the lower one offset right) carved as one plate, with a large ring socket in the middle."""
    img = canvas(144, 120)
    m = np.zeros((120, 144), bool)
    for ox, oy in ((0, 4), (55, 4), (28, 52), (83, 52)):
        m |= hex_mask(ox=ox, oy=oy, W=144, H=120)
    img[m] = BODY
    p = m.copy()
    for _ in range(4):
        p = erode(p)
    plate(img, p, [hx(c) for c in ('#1c1846', '#3a3478', '#6a62c0', '#a49cf0', '#e6e2ff')])
    ring_socket(img, 70, 60, 30, 20, LIP, [hx(c) for c in ('#1a1640', '#3a3478', '#6a62c0', '#a49cf0', '#e6e2ff')])
    save(img, 'big_enchantment_socket.png')


# ------------------------------------------------------------------ line: a carved groove, pale so the tints colour it
def line_strip():
    img = canvas(64, 16)
    rows = [None] * 4 + [hx('#e0e0ec')] * 8 + [None] * 4   # one flat pale stroke: the tints colour it, no drop shadow
    for y, c in enumerate(rows):
        if c is not None:
            img[y] = c

    save(img, 'line.png')


# ------------------------------------------------------------------ weaving sprites (56x64)
def res_button(n, name):
    """A resolution button: a hex holding n x n smaller hexes, outlines only, so coarse to fine reads at a glance."""
    img = canvas(56, 64)
    m = hex_mask()
    img[m] = BODY
    lit, dk = lit_side(m); img[lit] = LIP; img[dk] = DEEP
    inner = hex_mask(inset=5)
    s = {1: 28, 2: 14, 3: 10}[n]
    for r in range(-4, 5):
        for q in range(-4, 5):
            cx, cy = 28 + q * s + (s // 2 if r % 2 else 0), 32 + r * int(s * 0.87)
            sub = small_hex(cx, cy, s)
            for (x, y) in sub:
                if 0 <= x < 56 and 0 <= y < 64 and inner[y, x]:
                    img[y, x] = RIM
    save(img, f'weaving/resolution_{name}.png')


def small_hex(cx, cy, s):
    """Outline of a pointy hex s px wide, edges at 2:1."""
    w = s // 2; q = w // 2
    vs = [(cx, cy - w - q // 2), (cx + w, cy - q), (cx + w, cy + q), (cx, cy + w + q // 2), (cx - w, cy + q), (cx - w, cy - q)]
    pts = []
    for a, b in zip(vs, vs[1:] + vs[:1]):
        pts += line(*a, *b)
    return pts


def weaving_node():
    """A placed magic node at weaving time: a blank carved plate with a lit bead, before it has a rune."""
    img = canvas(56, 64)
    img[hex_mask()] = BODY
    rp = [hx(c) for c in ('#1c1846', '#4a4294', '#9c94ec', '#d6d2ff', '#ffffff')]
    plate(img, hex_mask(inset=4), rp)
    yy, xx = np.mgrid[0:64, 0:56]
    d = np.hypot(xx - 27.5, yy - 31.5)
    img[d <= 7] = rp[2]
    img[(d <= 7) & ((xx - 28) + (yy - 32) < 0)] = rp[3]
    img[d <= 2.5] = rp[4]
    img[(d > 7) & (d <= 8)] = DARK
    save(img, 'weaving/node_placed.png')


def hover(name, col, mark):
    """Hover marker: a 2 px ring of corner brackets round the cell, with a + (allowed) or x (blocked) at the centre."""
    img = canvas(56, 64)
    m = hex_mask()
    e = edge(m) | edge(erode(m))
    yy, xx = np.mgrid[0:64, 0:56]
    corners = np.zeros_like(m)
    for (cx, cy) in ((28, 0), (55, 16), (55, 47), (28, 63), (0, 47), (0, 16)):
        corners |= (np.abs(xx - cx) <= 9) & (np.abs(yy - cy) <= 9)
    img[e & corners] = col
    if mark == '+':
        img[31:33, 22:34] = col; img[26:38, 27:29] = col
    else:
        for t in range(-5, 6):
            img[32 + t, 28 + t] = col; img[32 + t, 27 + t] = col
            img[32 + t, 28 - t] = col; img[32 + t, 27 - t] = col
    save(img, f'weaving/hover_{name}.png')


# ------------------------------------------------------------------ placed materials (art/minds_eye/materials/<id>.png, 40x40)
def _poly(vs, w=40, h=40):
    from PIL import ImageDraw
    im = Image.new('1', (w, h), 0)
    ImageDraw.Draw(im).polygon(vs, fill=1)
    return np.array(im)


def _disc(cx, cy, r, w=40, h=40):
    yy, xx = np.mgrid[0:h, 0:w]
    return (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r + r * 0.8


def _grow(m):
    g = m.copy()
    g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
    return g


def _ramp(hue, s=0.8, v=0.74):
    import colorsys
    def c(sat, val):
        return np.array([int(x * 255) for x in colorsys.hsv_to_rgb(hue, sat, val)] + [255], np.uint8)
    return [c(min(1, s + 0.1), 0.24), c(s, v), c(s * 0.6, min(1, v + 0.18)), c(0.15, 1.0)]   # outline, glass, inner facet, glint


VALUE = {'yellow_stone': 0.86, 'fire_stone': 0.86, 'red_stone': 0.78}   # warm glass needs more light or it turns brown


MATERIALS = {   # id: (hue, body mask, inner facet mask, glint pixels)
    'fire_stone': (0.05, lambda: _poly([(20, 5), (30, 15), (30, 25), (20, 35), (10, 25), (10, 15)]),
                   lambda: _poly([(20, 11), (25, 16), (25, 24), (20, 29), (15, 24), (15, 16)]),
                   [(13, y) for y in range(15, 22)] + [(14, 14)]),
    'water_stone': (0.58, lambda: _poly([(20, 5), (27, 19), (13, 19)]) | _disc(20, 25, 9),
                    lambda: _disc(19, 26, 5) | _poly([(19, 13), (22, 20), (16, 20)]),
                    [(15, y) for y in range(22, 27)] + [(16, 21)]),
    'red_stone': (0.97, lambda: _disc(20, 21, 12), lambda: _disc(18, 19, 7),
                  [(13, y) for y in range(16, 21)] + [(14, 15), (15, 14)]),
    'blue_stone': (0.65, lambda: _poly([(20, 3), (27, 10), (27, 30), (20, 37), (13, 30), (13, 10)]),
                   lambda: _poly([(20, 8), (23, 11), (23, 29), (20, 32), (17, 29), (17, 11)]),
                   [(15, y) for y in range(12, 20)]),
    'yellow_stone': (0.13, lambda: _poly([(15, 6), (25, 6), (33, 14), (33, 26), (25, 34), (15, 34), (7, 26), (7, 14)]),
                     lambda: _poly([(17, 12), (23, 12), (27, 16), (27, 24), (23, 28), (17, 28), (13, 24), (13, 16)]),
                     [(10, y) for y in range(15, 22)] + [(11, 14), (12, 13)]),
}


def materials():
    """A placed material in the mind's eye: its silhouette as flat tinted glass in its own hue (outline, glass,
    one lighter inner facet, a glint), with three motes lifting off the top edge as if it is being consumed."""
    os.makedirs(os.path.join(OUT, 'materials'), exist_ok=True)
    for mid, (hue, body, facet, glint) in MATERIALS.items():
        rp = _ramp(hue, v=VALUE.get(mid, 0.74))
        img = canvas(40, 40)
        b = body()
        img[_grow(b) & ~b] = rp[0]
        img[b] = rp[1]
        img[facet() & b] = rp[2]
        e = b & ~erode(b)
        far = e & np.roll(np.roll(~b, -1, 0), -1, 1)   # light passing through: a lit inner edge on the far (lower-right) side
        img[far] = rp[2]
        for x, y in glint:
            img[y, x] = rp[3]
        ys = np.nonzero(b.any(1))[0]
        top = ys.min()
        xs = np.nonzero(b[top + 3])[0]
        cx = (xs.min() + xs.max()) // 2
        for dx, dy, sz in ((-5, -3, 2), (4, -5, 1), (-1, -7, 1)):   # motes: square, solid, the glass's light tone
            y0 = max(0, top + dy)
            img[y0:y0 + sz, cx + dx:cx + dx + sz] = rp[2]
        save(img, f'materials/{mid}.png')


TRES = '''[gd_resource type="Resource" script_class="BoardSkin" format=3]

[ext_resource type="Script" uid="uid://flm0xtg7q61t" path="res://inscribing/board_skin.gd" id="1_skin"]
[ext_resource type="Texture2D" path="res://art/minds_eye/cell.png" id="2_cell"]
[ext_resource type="Texture2D" path="res://art/minds_eye/outline.png" id="3_outline"]
[ext_resource type="Texture2D" path="res://art/minds_eye/magic_nodes.png" id="4_magic"]
[ext_resource type="Texture2D" path="res://art/minds_eye/big_magic_node.png" id="5_well"]
[ext_resource type="Texture2D" path="res://art/minds_eye/enchantment_socket.png" id="6_socket"]
[ext_resource type="Texture2D" path="res://art/minds_eye/big_enchantment_socket.png" id="7_big"]
[ext_resource type="Texture2D" path="res://art/minds_eye/line.png" id="8_line"]
{mat_ext}
{atlases}
[resource]
script = ExtResource("1_skin")
mat_tint = Color(0.16, 0.14, 0.3, 1)
cell = ExtResource("2_cell")
cell_tint = Color(1, 1, 1, 1)
outline = ExtResource("3_outline")
outline_tint = Color(1, 1, 1, 1)
outline_width = 0.2
magic_nodes = Array[Texture2D]([SubResource("AtlasTexture_water"), SubResource("AtlasTexture_fire"), SubResource("AtlasTexture_wind"), SubResource("AtlasTexture_stone")])
big_magic_node = ExtResource("5_well")
magic_taken_tint = Color(1, 0.92, 0.72, 1)
magic_dead_tint = Color(0.45, 0.45, 0.55, 1)
enchantment_node = ExtResource("6_socket")
big_enchantment_node = ExtResource("7_big")
enchantment_node_radius = 0.75
enchantment_drafted_tint = Color(0.8, 0.78, 0.95, 1)
placed_materials = Dictionary[StringName, Texture2D]({{{mat_dict}}})
line = ExtResource("8_line")
line_fixed_tint = Color(0.62, 0.56, 0.95, 1)
line_drafted_tint = Color(0.66, 0.92, 1, 1)
line_taken_tint = Color(1, 0.84, 0.52, 1)
line_dead_tint = Color(0.4, 0.4, 0.5, 1)
fixed_line_width = 0.28
drawn_line_width = 0.24
'''


def write_tres():
    """board_skin.tres, so a regenerate keeps every texture, tint and width in one place."""
    ids = list(MATERIALS)
    mat_ext = '\n'.join(f'[ext_resource type="Texture2D" path="res://art/minds_eye/materials/{m}.png" id="{9 + i}_{m}"]' for i, m in enumerate(ids))
    atl = ''
    for i, el in enumerate(('water', 'fire', 'wind', 'stone')):
        atl += f'\n[sub_resource type="AtlasTexture" id="AtlasTexture_{el}"]\natlas = ExtResource("4_magic")\nregion = Rect2({i * 56}, 0, 56, 64)\n'
    md = ', '.join(f'&"{m}": ExtResource("{9 + i}_{m}")' for i, m in enumerate(ids))
    open(os.path.join(OUT, 'board_skin.tres'), 'w').write(TRES.format(mat_ext=mat_ext, atlases=atl, mat_dict=md))


if __name__ == '__main__':
    cell(); outline(); magic_nodes(); big_magic_node(); socket(); big_socket(); line_strip()
    for n, nm in ((1, 'coarse'), (2, 'even'), (3, 'fine')):
        res_button(n, nm)
    weaving_node()
    hover('allowed', hx('#a8ecff'), '+')
    hover('blocked', hx('#ff8a98'), 'x')
    materials()
    write_tres()
    print(sorted(os.listdir(OUT)), sorted(os.listdir(os.path.join(OUT, 'weaving'))))
