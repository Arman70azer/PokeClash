"""Construit l'intérieur du phare du port : deux pièces (aucun intérieur des jeux n'est un
phare). La coque est dessinée pour lui ; les meubles sont repris des intérieurs des
jeux (les mêmes que dans les maisons de la ville) et des objets du port.

- assets/maps/lighthouse_keeper/ : la salle du gardien, au pied de la tour. Murs crème
  unis sur un soubassement bleu (les couleurs de la tour), plancher clair, hublot et
  carte marine ; cuisine, réfrigérateur, bibliothèque, plante, lit, bureau et
  ordinateur ; tonneaux et caisses du port. Un escalier
  monte le long du mur de droite vers la lanterne.
- assets/maps/lighthouse_lantern/ : la salle de la lanterne, en haut, grande. Un
  parapet, puis des vitres tout autour, sur le ciel et la mer ; au milieu, la grande
  lampe et sa lentille à prismes, derrière une rambarde de laiton ; un banc face à la
  mer, une longue-vue, des tonneaux et la trappe de l'escalier.

Même rendu que les objets du camp et du port (voir build_camp_objects.py) : chaque face
est peinte à sa taille à l'écran, un texel pour un pixel, avec la palette d'Accumula.
Le modèle est à l'échelle du jeu (16 unités par case), sol à la hauteur 0 ; on calcule
ensuite sa grille sans agrandissement :

    python tools/maps/build_lighthouse_interior.py
    godot --headless --path . --import
    godot --headless -s res://tools/maps/bake_map_grid.gd -- res://assets/maps/lighthouse_keeper/lighthouse_keeper.obj res://assets/maps/lighthouse_keeper/lighthouse_keeper_grid.tres
    (de même pour lighthouse_lantern)

Les cases (entrée, escalier, trappe) sont reprises dans tools/maps/build_interior_scenes.py.
"""

import math
import os
import shutil

from build_camp_objects import (POST, WOOD, Matter, Model, _h, _normal, _rect, _v, planks)
from port_mesh import c5, remove_stale_textures, write_texture_import

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HEADER = "Intérieur du phare du port. Généré par tools/maps/build_lighthouse_interior.py : modifier ce script plutôt que ce fichier."
ATLAS = 512
S = math.sqrt(0.5)


# --- Peintres --------------------------------------------------------------------------------

def floor_planks(img):
    """Plancher des jeux : larges lames claires, un joint net tous les 8 pixels, joints
    de bout réguliers, décalés d'une lame sur l'autre."""
    w, h = img.size
    seam = c5(21, 17, 12)
    for i, y in enumerate(range(0, h, 8)):
        _h(img, 0, w, y, seam)
        for x in range(16 + (i % 2) * 24, w, 48):
            _v(img, x, y, y + 8, seam)


def grating(img):
    """Sol de la lanterne : grandes dalles de tôle, une par case, joint net et reflet
    clair sous chaque joint."""
    w, h = img.size
    rows = [round(k * 16 * S) for k in range(0, int(h / (16 * S)) + 2)]
    for y in rows:
        _h(img, 0, w, y, c5(17, 18, 21))
        _h(img, 0, w, y + 1, c5(26, 27, 28))
    for x in range(0, w, 16):
        _v(img, x, 0, h, c5(17, 18, 21))


def ellipse_fill(img, colors_by_ring):
    """Disque (une ellipse dans l'image : un cercle une fois posé en plongée). Anneaux du
    bord vers le centre : [(rayon relatif, couleur)...]."""
    w, h = img.size
    cx, cy = (w - 1) / 2, (h - 1) / 2
    for y in range(h):
        for x in range(w):
            d = math.hypot((x - cx) / (w / 2), (y - cy) / (h / 2))
            for r, col in colors_by_ring:
                if d <= r:
                    color = col
            if d <= colors_by_ring[0][0]:
                img.putpixel((x, y), color)


def porthole(img):
    """Hublot : cerclage de laiton, ciel et mer derrière la vitre."""
    w, h = img.size
    img.paste((0, 0, 0, 0), (0, 0, w, h))
    ellipse_fill(img, [(1.0, c5(17, 12, 4)), (0.92, c5(27, 22, 9)), (0.72, c5(20, 26, 30))])
    cx, cy = (w - 1) / 2, (h - 1) / 2
    for y in range(h):
        for x in range(w):
            d = math.hypot((x - cx) / (w / 2), (y - cy) / (h / 2))
            if d <= 0.72 and y > cy + 1:
                img.putpixel((x, y), c5(8, 15, 24) if (x + y) % 5 else c5(14, 21, 28))
    img.putpixel((int(cx) - 2, int(cy) - 2), c5(31, 31, 31))


def chart(img):
    """Carte marine encadrée : mer, côte, route en pointillés et rose des vents."""
    w, h = img.size
    _rect(img, 2, 2, w - 2, h - 2, c5(12, 20, 26))
    for y in range(2, h - 2):
        coast = 2 + (w // 3) + int(3 * math.sin(y * 0.9))
        _h(img, 2, coast, y, c5(27, 25, 18))
        if coast < w - 2:
            img.putpixel((coast, y), c5(19, 16, 10))
    for i, x in enumerate(range(w // 2, w - 4, 3)):
        img.putpixel((x, h // 2 + (i % 2)), c5(24, 8, 7))
    _rect(img, w - 7, 3, w - 4, 6, c5(28, 28, 27))
    img.putpixel((w - 6, 4), c5(24, 8, 7))


def journal(img):
    """Journal de bord ouvert : deux pages et des lignes d'écriture."""
    w, h = img.size
    _rect(img, 0, 0, w, h, c5(28, 27, 22))
    _v(img, w // 2, 0, h, c5(18, 15, 10))
    for y in range(1, h - 1, 2):
        _h(img, 1, w // 2 - 1, y, c5(17, 17, 20))
        _h(img, w // 2 + 2, w - 1, y, c5(17, 17, 20))


def glass_panes(img):
    """Vitres de la lanterne, en aplats : ciel, horizon, mer ; montant tous les
    24 pixels et un reflet en biais par vitre."""
    w, h = img.size
    horizon = h * 3 // 5
    _rect(img, 0, 0, w, horizon, c5(23, 28, 31))
    _rect(img, 0, horizon, w, h, c5(9, 17, 26))
    _h(img, 0, w, horizon, c5(29, 31, 31))
    for x0 in range(0, w, 24):
        for k in range(min(5, horizon - 2)):
            if x0 + 6 + k < w:
                img.putpixel((x0 + 6 + k, 2 + k), c5(31, 31, 31))
                if x0 + 8 + k < w:
                    img.putpixel((x0 + 8 + k, 2 + k), c5(31, 31, 31))
        _v(img, x0, 0, h, c5(12, 15, 20))


def lens(img):
    """Lentille de la lampe : anneaux de prismes de verre (reflets clairs, bleutés,
    dorés), lumière chaude au milieu, montants de laiton sur les bords."""
    w, h = img.size
    mid = h // 2
    for y in range(h):
        band = (y - mid) % 4
        far = abs(y - mid) / max(1, mid)
        if band == 0:
            col = c5(31, 31, 28)
        elif band == 1:
            col = c5(24, 28, 29) if far > 0.3 else c5(31, 30, 22)
        elif band == 2:
            col = c5(21, 25, 27) if far > 0.3 else c5(30, 27, 15)
        else:
            col = c5(27, 26, 18)
        _h(img, 0, w, y, col)
    _rect(img, w // 2 - 2, mid - 2, w // 2 + 2, mid + 3, c5(31, 31, 29))
    _v(img, 0, 0, h, c5(17, 12, 4))
    _v(img, w - 1, 0, h, c5(17, 12, 4))


def hatch(img):
    """Trappe ouverte : marches qui s'enfoncent dans le noir."""
    w, h = img.size
    _rect(img, 0, 0, w, h, c5(2, 2, 3))
    for i, y in enumerate(range(h - 3, 1, -3)):
        shade = max(3, 16 - i * 4)
        _h(img, 2, w - 2, y, c5(shade, shade - 2, shade - 4))


def doorway(img):
    """Passage sombre au haut de l'escalier."""
    w, h = img.size
    _rect(img, 0, 0, w, h, c5(2, 2, 3))


# --- Matières ------------------------------------------------------------------------------

# Comme dans les intérieurs des jeux : de grands aplats nets, peu de motif, un contour
# d'un ton plus sombre.
WALL = Matter(c5(29, 28, 26), None, c5(23, 22, 20), c5(31, 30, 29))
TRIM = Matter(c5(13, 17, 23), None, c5(9, 12, 17), c5(18, 22, 27))
BASE = Matter(c5(12, 17, 23), None, c5(8, 11, 16), c5(18, 22, 27))
FLOOR = Matter(c5(26, 22, 16), floor_planks, c5(19, 15, 10))
SLAB = Matter(c5(18, 17, 16), None, c5(13, 12, 11), c5(22, 21, 20))
PORTHOLE = Matter((0, 0, 0, 0), porthole, (0, 0, 0, 0))
CHART = Matter(c5(17, 12, 8), chart, c5(12, 8, 5))
DARK_WOOD = Matter(c5(17, 12, 8), planks(c5(14, 9, 6), c5(19, 14, 10), 5), c5(12, 8, 5), c5(20, 15, 11))
BRASS = Matter(c5(26, 21, 9), None, c5(18, 13, 5), c5(29, 26, 15))
STEP = Matter(c5(23, 20, 15), planks(c5(19, 16, 11), c5(26, 24, 20), 3), c5(17, 14, 10), c5(26, 24, 20))
DOORWAY = Matter(c5(2, 2, 3), doorway, c5(2, 2, 3))
IRON = Matter(c5(11, 12, 15), None, c5(8, 9, 11), c5(15, 15, 16))
GRATING = Matter(c5(22, 23, 25), grating, c5(16, 17, 19))
GLASS = Matter(c5(22, 27, 30), glass_panes, c5(10, 13, 19))
LENS = Matter(c5(30, 29, 21), lens, c5(17, 12, 4))
CAP = Matter(c5(12, 13, 16), None, c5(8, 9, 11), c5(17, 18, 20))
HATCH = Matter(c5(2, 2, 3), hatch, c5(12, 12, 14))
PARAPET = WALL


# --- Outils de construction ---------------------------------------------------------------------

def wall(m, matter, a, b, y0, y1, inside):
    """Mur vertical de a = (x, z) à b, de y0 à y1, tourné vers le point `inside`."""
    pts = [(a[0], y1, a[1]), (b[0], y1, b[1]), (b[0], y0, b[1]), (a[0], y0, a[1])]
    n = _normal(pts)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    if n[0] * (inside[0] - mid[0]) + n[2] * (inside[1] - mid[1]) < 0:
        pts.reverse()
    m.poly(matter, pts)


def plate(m, matter, x0, z0, x1, z1, y):
    """Surface horizontale (sol, tapis, dessus) de x0, z0 à x1, z1 à la hauteur y."""
    m.poly(matter, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)])


def decal(m, matter, x0, y0, x1, y1, z):
    """Image posée à plat contre un mur du fond (face vers +z)."""
    m.poly(matter, [(x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z)])


def room_walls(m, outline, inside, base_height, height, upper=WALL, lower=BASE):
    """Murs d'une pièce le long d'une ligne brisée : soubassement, puis mur."""
    for a, b in zip(outline, outline[1:]):
        wall(m, lower, a, b, 0, base_height, inside)
        wall(m, upper, a, b, base_height, height - 6, inside)
        wall(m, TRIM, a, b, height - 6, height, inside)


def octagon(m, matter, cx, cz, radius, y0, y1, top=None):
    """Prisme à huit pans (lentille, chapeau de la lampe)."""
    pts = [(cx + radius * math.cos(math.pi / 8 + i * math.pi / 4), cz + radius * math.sin(math.pi / 8 + i * math.pi / 4))
           for i in range(8)]
    for a, b in zip(pts, pts[1:] + pts[:1]):
        wall(m, matter, b, a, y0, y1, (cx + 1000 * ((a[0] + b[0]) / 2 - cx), cz + 1000 * ((a[1] + b[1]) / 2 - cz)))
    if top is not None:
        m.poly(top, [(x, y1, z) for x, z in reversed(pts)])


# --- Salle du gardien ------------------------------------------------------------------------

def keeper_room():
    """Pièce de x -80 à 80, z -144 à 0 (cases -5 à 4, -9 à -1), entrée en (0, 0) dans
    un renfoncement de deux cases. Coin du fond à gauche coupé en biais."""
    m = Model()
    H = 64
    inside = (0, -70)
    # Sol, tapis d'entrée et tranche du plancher (vue de face, en bas de l'écran).
    m.poly(FLOOR, [(-80, 0, -112), (-48, 0, -144), (80, 0, -144), (80, 0, 0), (-80, 0, 0)])
    plate(m, FLOOR, -16, 0, 16, 16, 0)
    plate(m, Matter(c5(24, 8, 7), None, c5(17, 5, 4), c5(27, 13, 11)), -14, 2, 14, 14, 0.3)
    wall(m, SLAB, (-80, 0), (-16, 0), -10, 0, (0, 100))
    wall(m, SLAB, (16, 0), (80, 0), -10, 0, (0, 100))
    wall(m, SLAB, (-16, 16), (16, 16), -10, 0, (0, 100))
    wall(m, SLAB, (-16, 0), (-16, 16), -10, 0, (-100, 8))
    wall(m, SLAB, (16, 0), (16, 16), -10, 0, (100, 8))
    room_walls(m, [(-80, 0), (-80, -112), (-48, -144), (80, -144), (80, 0)], inside, 16, H)

    # Escalier le long du mur de droite (x 48 à 80) : du pied (z -48) au haut du mur du
    # fond, 16 marches de 6 sur 4 ; il s'enfonce dans un passage sombre.
    for i in range(16):
        z1 = -48 - 6 * i
        y = 4 * (i + 1)
        m.box(STEP, 48, y - 4, z1 - 6, 80, y, z1, {"front": DARK_WOOD, "left": DARK_WOOD})
    stringer = [(48, 4, -48), (48, 64, -144), (48, 0, -144), (48, 0, -48)]
    if _normal(stringer)[0] > 0:
        stringer.reverse()
    m.poly(DARK_WOOD, stringer)
    decal(m, DOORWAY, 48, 36, 80, H, -143.6)
    # Rampe côté pièce : poteaux et main courante en pente.
    for i in range(0, 17, 4):
        z = -48 - 6 * i
        m.box(POST, 46, 4 * i, z - 2, 49, 4 * i + 16, z)
    m.poly(DARK_WOOD, [(46, 16, -48), (46, 80, -144), (46, 77, -144), (46, 13, -48)])
    m.poly(DARK_WOOD, [(49, 16, -48), (46, 16, -48), (46, 80, -144), (49, 80, -144)])

    # Hublot et carte marine sur le mur du fond, au-dessus des meubles.
    decal(m, PORTHOLE, 1, 42, 17, 56, -143.6)
    decal(m, CHART, 22, 40, 46, 56, -143.6)
    return m


# --- Salle de la lanterne ----------------------------------------------------------------------

def lantern_room():
    """Grande salle de x -112 à 112, z -160 à 0 (cases -7 à 6, -10 à -1), coins du fond
    coupés. Lampe au milieu (cases -3 à 2, -8 à -3 avec sa rambarde), trappe en (5, -2)
    et (6, -2)."""
    m = Model()
    inside = (0, -80)
    outline = [(-112, 0), (-112, -112), (-64, -160), (64, -160), (112, -112), (112, 0)]
    m.poly(GRATING, [(-112, 0, -112), (-64, 0, -160), (64, 0, -160), (112, 0, -112), (112, 0, 0), (-112, 0, 0)])
    wall(m, SLAB, (-112, 0), (112, 0), -10, 0, (0, 100))
    # Parapet, vitres tout autour, puis la poutre du haut.
    for a, b in zip(outline, outline[1:]):
        wall(m, BASE, a, b, 0, 8, inside)
        wall(m, PARAPET, a, b, 8, 22, inside)
        wall(m, GLASS, a, b, 22, 60, inside)
        wall(m, CAP, a, b, 60, 66, inside)
    # La lampe : socle de fonte cerclé de laiton, grande lentille à prismes, chapeau.
    cx, cz = 0, -80
    m.box(IRON, cx - 22, 0, cz - 22, cx + 22, 8, cz + 22)
    m.box(BRASS, cx - 23, 8, cz - 23, cx + 23, 11, cz + 23)
    octagon(m, BRASS, cx, cz, 21, 11, 14, top=BRASS)
    octagon(m, LENS, cx, cz, 20, 14, 58)
    octagon(m, BRASS, cx, cz, 21, 58, 61, top=CAP)
    octagon(m, CAP, cx, cz, 15, 61, 69, top=CAP)
    m.box(BRASS, cx - 2, 69, cz - 2, cx + 2, 74, cz + 2)
    # Rambarde de laiton autour de la lampe.
    x0, x1, z0, z1 = -36, 36, -116, -44
    posts = [(x0, z0), (x1, z0), (x0, z1), (x1, z1), (0, z1), (0, z0), (x0, cz), (x1, cz)]
    for x, z in posts:
        m.box(BRASS, x - 1, 0, z - 1, x + 1, 13, z + 1)
    for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
        lo = (min(a[0], b[0]) - 1, min(a[1], b[1]) - 1)
        hi = (max(a[0], b[0]) + 1, max(a[1], b[1]) + 1)
        m.box(BRASS, lo[0], 12, lo[1], hi[0], 14, hi[1])
    # Trappe de l'escalier (x 80 à 112, z -32 à -16), rambarde au fond.
    plate(m, HATCH, 80, -32, 112, -16, 0.3)
    m.box(IRON, 80, 12, -32, 112, 14, -30)
    for x in (80, 95, 110):
        m.box(IRON, x, 0, -32, x + 2, 12, -30)
    # Longue-vue sur son trépied, tournée vers la vitre en biais du fond à gauche.
    tx, tz = -72, -136
    for dx, dz in ((-4, 3), (4, 3), (0, -4)):
        m.poly(DARK_WOOD, [(tx, 14, tz), (tx + dx, 0, tz + dz), (tx + dx + 1, 0, tz + dz)])
    m.box(BRASS, tx - 6, 14, tz - 6, tx + 4, 18, tz - 2)
    m.box(IRON, tx - 7, 14.5, tz - 5.5, tx - 6, 17.5, tz - 2.5)
    # Banc le long de la vitre de gauche, pour regarder la mer.
    m.box(WOOD, -110, 8, -84, -96, 11, -52)
    for z in (-82, -56):
        m.box(DARK_WOOD, -108, 0, z, -98, 8, z + 2)
    return m


# --- Meubles repris des intérieurs des jeux et des objets du port ---------------------------------

MAPS = os.path.join(ROOT, "assets", "maps")
PORT = os.path.join(ROOT, "assets", "mapobjects", "port")


def read_obj(path):
    """Sommets (position, couleur), coordonnées de texture et faces par matériau d'un .obj,
    et la texture de chaque matériau d'après son .mtl."""
    verts, uvs, faces = [], [], []
    material, mtl = None, None
    for line in open(path, encoding="utf-8", errors="ignore"):
        t = line.split()
        if not t:
            continue
        if t[0] == "v":
            vals = list(map(float, t[1:]))
            verts.append((tuple(vals[:3]), tuple(vals[3:6]) if len(vals) >= 6 else (1.0, 1.0, 1.0)))
        elif t[0] == "vt":
            uvs.append((float(t[1]), float(t[2])))
        elif t[0] == "mtllib":
            mtl = os.path.join(os.path.dirname(path), " ".join(t[1:]))
        elif t[0] == "usemtl":
            material = t[1]
        elif t[0] == "f":
            faces.append((material, [(int(c.split("/")[0]) - 1, int(c.split("/")[1]) - 1) for c in t[1:]]))
    textures, current = {}, None
    for line in open(mtl, encoding="utf-8", errors="ignore"):
        if line.startswith("newmtl "):
            current = line.split()[1]
        elif line.startswith("map_Kd "):
            textures[current] = os.path.join(os.path.dirname(path), line[len("map_Kd "):].strip())
    return verts, uvs, faces, textures


_SOURCES = {}


def piece(source, materials, at, turns=0, lift=0.3):
    """Meuble pris dans un modèle : les faces de ses matériaux (le meuble et son ombre
    « kage »), tourné de `turns` quarts de tour, le coin (x min, z min) de son emprise
    posé en `at` = (x, z), le bas à `lift` au-dessus du sol. Renvoie une liste de
    (matériau, texture, points, uvs, couleur)."""
    if source not in _SOURCES:
        _SOURCES[source] = read_obj(source)
    verts, uvs, faces, textures = _SOURCES[source]
    chosen = [(m, f) for m, f in faces if m in materials]
    assert chosen, (source, materials)

    def turn(p):
        x, y, z = p
        for _ in range(turns % 4):
            x, z = -z, x
        return (x, y, z)
    pts = [turn(verts[v][0]) for _, f in chosen for v, _ in f]
    x0 = min(p[0] for p in pts)
    y0 = min(p[1] for p in pts)
    z0 = min(p[2] for p in pts)
    tag = os.path.basename(os.path.dirname(source))
    out = []
    for m, f in chosen:
        points = [tuple(a + b for a, b in zip(turn(verts[v][0]), (at[0] - x0, lift - y0, at[1] - z0))) for v, _ in f]
        tex_uvs = [(uvs[t][0], 1.0 - uvs[t][1]) for _, t in f]
        color = tuple(sum(verts[v][1][k] for v, _ in f) / len(f) for k in range(3))
        out.append(("%s_%s" % (tag, m), textures[m], points, tex_uvs, color))
    return out


def size_of(source, materials, turns=0):
    """Emprise (largeur x, profondeur z) d'un meuble une fois tourné."""
    faces = piece(source, materials, (0, 0), turns)
    xs = [p[0] for f in faces for p in f[2]]
    zs = [p[2] for f in faces for p in f[2]]
    return max(xs) - min(xs), max(zs) - min(zs)


def write(folder, model, pieces=()):
    mesh, atlas = model.build(ATLAS)
    out = os.path.join(ROOT, "assets", "maps", folder)
    os.makedirs(out, exist_ok=True)
    faces = [f for p in pieces for f in p]
    files = {m: m + "_" + os.path.basename(t).replace(" ", "_") for m, t, *_ in faces}
    remove_stale_textures(out, {"atlas.png", *files.values()})  # meubles retirés
    textures = {"atlas": atlas}
    for material, texture, points, uvs, color in faces:
        name = files[material]
        if material not in textures:
            shutil.copy(texture, os.path.join(out, name))
            write_texture_import(os.path.join(out, name))
            textures[material] = name
        mesh.poly(material, points, uvs, shade=1.0, tint=color)
    mesh.write(out, folder, textures, HEADER)
    print("écrit", out, atlas.size)


def _src(folder):
    return os.path.join(MAPS, folder, folder + ".obj")


def _port(name):
    return os.path.join(PORT, name, name + ".obj")


def keeper_furniture():
    """Meubles des intérieurs des jeux (les mêmes que dans les maisons de la ville) et
    objets du port. Coins (x min, z min) des emprises, en unités."""
    return [
        # Réfrigérateur et cuisine (évier, plaques) contre le mur du fond, bibliothèque.
        piece(_src("nacrene_warehouse_interior"), ["lambert2_4", "in40_kage_3"], (-42, -144)),
        piece(_src("aspertia_building_7"), ["lambert2_4", "in40_kage_4"], (-19, -144), turns=1),
        piece(_src("lentimas_house_6"), ["fh_bshelf_1", "_lambert3"], (22, -144)),
        # Plante dans le coin du fond, lit le long du mur de gauche, bureau et ordinateur.
        piece(_src("nuvema_house_2_2f"), ["lambert2_3", "lambert3"], (-66, -128)),
        piece(_src("nacrene_warehouse_interior"), ["lambert2_2", "h_kage"], (-80, -102), turns=3),
        piece(_src("lentimas_house_6"), ["pc_desk01", "pc_desk01_pc", "desk_book01", "desk_book02", "in40_kage_6"],
              (-80, -66)),
        # Le port : tonneaux et caisses au pied de l'escalier.
        piece(_port("barrels"), ["atlas"], (63, -31)),
        piece(_port("crates"), ["atlas"], (64, -15)),
    ]


def lantern_furniture():
    return [
        piece(_port("barrels"), ["atlas"], (94, -96)),
        piece(_port("barrels"), ["atlas"], (94, -78)),
        piece(_src("nuvema_house_2_2f"), ["lambert2_3", "lambert3"], (-108, -36)),
    ]


def main():
    write("lighthouse_keeper", keeper_room(), keeper_furniture())
    write("lighthouse_lantern", lantern_room(), lantern_furniture())


if __name__ == "__main__":
    main()
