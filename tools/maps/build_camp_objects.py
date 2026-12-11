"""Construit les objets 3D du camp des expéditions (Accumula, nord-ouest) : panneau
indicateur, arche de départ, tentes, feu de camp, torches, bancs, tableau des
destinations, abri à provisions et barrière.

Usage, depuis le dossier du projet :
    python tools/maps/build_camp_objects.py
puis importer les nouveaux fichiers (godot --headless --import --path .).

Rendu net, façon DS : chaque face est peinte à sa taille à l'écran, un texel pour un
pixel. La caméra plonge à 45° : un mur de h unités fait 0,71 h pixels de haut, le dessus
d'une boîte de profondeur d fait 0,71 d pixels. Chaque face reçoit donc sa propre petite
image, dessinée à ces dimensions (motif de la matière, contour sombre d'un pixel, liseré
clair en haut), et toutes les images d'un objet sont rangées dans une seule texture.
Pas de dégradé : l'ombrage reste celui, à plat, des couleurs de sommets.

Chaque objet est écrit dans assets/mapobjects/camp/<nom>/<nom>.obj, avec son .mtl et sa
texture. Origine : milieu de son emprise, au niveau du sol (voir ExpeditionProp). Les
flammes ne sont pas dans les modèles : expedition/gate_zone.gd les anime.
"""

import math
import os

from PIL import Image

from port_mesh import Mesh, c5, remove_stale_textures

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "mapobjects", "camp")
HEADER = "Objet du camp des expéditions. Généré par tools/maps/build_camp_objects.py : modifier ce script plutôt que ce fichier."

# Direction « vers le bas de l'écran » dans le monde, pour une caméra plongeant à 45°.
S = math.sqrt(0.5)
SCREEN_DOWN = (0.0, -S, S)
ATLAS_WIDTH = 128


# --- Matières : motif peint à la taille de la face --------------------------------------

def darker(color, k):
    return (round(color[0] * k), round(color[1] * k), round(color[2] * k), 255)


class Matter:
    """Une matière : `paint(img)` dessine son motif sur l'image de la face ; `edge` est la
    couleur du contour, `light` celle du liseré sous le bord haut (None : aucun)."""

    def __init__(self, base, paint=None, edge=None, light=None):
        self.base = base
        self.paint_fn = paint
        self.edge = edge or darker(base, 0.75)
        self.light = light

    def image(self, w, h):
        img = Image.new("RGBA", (w, h), self.base)
        if self.paint_fn:
            self.paint_fn(img)
        return img


def _h(img, x0, x1, y, col):
    for x in range(max(0, x0), min(img.width, x1)):
        if 0 <= y < img.height:
            img.putpixel((x, y), col)


def _v(img, x, y0, y1, col):
    for y in range(max(0, y0), min(img.height, y1)):
        if 0 <= x < img.width:
            img.putpixel((x, y), col)


def _rect(img, x0, y0, x1, y1, col):
    for y in range(y0, y1):
        _h(img, x0, x1, y, col)


def planks(dark, light, step=4):
    """Planches horizontales : joint sombre, reflet clair dessous."""
    def paint(img):
        for y in range(step, img.height, step):
            _h(img, 0, img.width, y, dark)
            _h(img, 0, img.width, y + 1, light)
    return paint


def grain(dark, light, step=3):
    """Fibres verticales (poteaux)."""
    def paint(img):
        for x in range(1, img.width - 1, step):
            _v(img, x, 1, img.height - 1, dark if (x // step) % 2 else light)
    return paint


def grain_h(dark, light, step=3):
    """Fibres horizontales (rondin couché)."""
    def paint(img):
        for y in range(1, img.height - 1, step):
            _h(img, 1, img.width - 1, y, dark if (y // step) % 2 else light)
    return paint


def rings(ring, core):
    """Bout de rondin : cernes concentriques."""
    def paint(img):
        w, h = img.size
        cx, cy = (w - 1) / 2, (h - 1) / 2
        for y in range(h):
            for x in range(w):
                d = max(abs(x - cx) / max(cx, 0.5), abs(y - cy) / max(cy, 0.5))
                if 0.3 < d < 0.6:
                    img.putpixel((x, y), ring)
                elif d <= 0.3:
                    img.putpixel((x, y), core)
    return paint


def tiles(dark, light, row=3):
    """Toit de tuiles : rangées, ombre sous chaque rangée, joints décalés."""
    def paint(img):
        for i, y in enumerate(range(0, img.height, row)):
            _h(img, 0, img.width, y + row - 1, dark)
            _h(img, 0, img.width, y, light)
            for x in range((i % 2) * 3, img.width, 6):
                _v(img, x, y, y + row - 1, dark)
    return paint


def canvas(dark, stripe, door=None):
    """Toile de tente : bande claire à mi-hauteur ; `door` : ouverture au milieu du bas."""
    def paint(img):
        w, h = img.size
        band = h * 5 // 9
        _rect(img, 0, band, w, band + max(2, h // 7), stripe)
        _h(img, 0, w, band - 1, dark)
        if door:
            top = h // 3
            for y in range(top, h):
                half = (y - top) * w // (3 * max(1, h - top)) + 1
                _h(img, w // 2 - half, w // 2 + half, y, door)
                if 0 <= w // 2 - half - 1:
                    img.putpixel((w // 2 - half - 1, y), dark)
                if w // 2 + half < w:
                    img.putpixel((w // 2 + half, y), dark)
    return paint


def stone_paint(light, dark):
    def paint(img):
        w, h = img.size
        _h(img, 1, max(2, w // 2), 1, light)
        _h(img, 1, w - 1, h - 2, dark)
    return paint


def board_paint(img):
    """Tableau : liège, carte de la région et affichettes punaisées."""
    w, h = img.size
    _rect(img, 2, 2, w // 2 - 1, h - 2, c5(28, 27, 23))
    _rect(img, 3, 3, w // 2 - 2, h - 3, c5(13, 21, 11))
    _rect(img, w // 2 - 7, 3, w // 2 - 2, 7, c5(9, 18, 25))
    _rect(img, 5, h - 7, 8, h - 4, c5(22, 18, 11))
    for (x, y) in ((5, 5), (7, 6), (9, 7), (11, 8)):
        if x < w // 2 - 2 and y < h - 3:
            img.putpixel((x, y), c5(24, 8, 7))
    notes = [c5(28, 28, 27), c5(28, 25, 15), c5(22, 26, 28), c5(28, 21, 20)]
    i = 0
    for y0 in range(2, h - 6, 8):
        for x0 in range(w // 2 + 1, w - 6, 8):
            _rect(img, x0, y0, x0 + 6, y0 + 6, notes[i % len(notes)])
            _h(img, x0 + 1, x0 + 5, y0 + 2, c5(12, 12, 14))
            _h(img, x0 + 1, x0 + 4, y0 + 4, c5(18, 18, 20))
            img.putpixel((x0 + 3, y0), c5(24, 8, 7))
            i += 1


def sign_paint(img):
    """Enseigne du camp : cartouche clair, montagne enneigée et sentier rouge."""
    w, h = img.size
    _rect(img, 2, 1, w - 2, h - 1, c5(27, 25, 19))
    cx = w // 2
    for x in range(cx - 7, cx + 8):
        _v(img, x, 1 + abs(x - cx) * (h - 3) // 8, h - 1, c5(12, 17, 13))
    for x in range(cx - 2, cx + 3):
        top = 1 + abs(x - cx) * (h - 3) // 8
        _v(img, x, top, top + 2, c5(29, 29, 29))
    for x in range(cx - 6, cx + 7, 2):
        img.putpixel((x, h - 2), c5(24, 8, 7))


def arrow_paint(img):
    """Panneau indicateur : une tente orange et une flèche vers la gauche."""
    w, h = img.size
    tx = w - 7
    for y in range(1, h - 1):
        half = (y - 1) * 3 // max(1, h - 2)
        _h(img, tx - half, tx + half + 1, y, c5(25, 13, 7))
    _v(img, tx, h // 2, h - 1, c5(9, 7, 6))
    y = h // 2
    _h(img, 3, tx - 5, y, c5(12, 9, 6))
    for i in range(1, 3):
        _v(img, 3 + i, y - i, y + i + 1, c5(12, 9, 6))


def rope_paint(img):
    for x in range(img.width):
        img.putpixel((x, x % img.height), c5(19, 16, 10))


# Palette relevée dans les textures du modèle d'Accumula (bois clair des bancs, brique
# sourde des toits, gris chauds de la pierre, bleu des auvents) : couleurs douces, et des
# contours d'un ton plus sombre seulement, jamais noirs, comme dans la ville.
WOOD = Matter(c5(23, 20, 15), planks(c5(19, 16, 11), c5(26, 24, 20)), c5(17, 14, 10), c5(26, 24, 20))
POST = Matter(c5(17, 12, 8), grain(c5(14, 9, 6), c5(19, 14, 10)), c5(12, 8, 5), c5(20, 15, 11))
LOG = Matter(c5(17, 12, 8), grain_h(c5(14, 9, 6), c5(19, 14, 10)), c5(12, 8, 5), c5(20, 15, 11))
LOG_END = Matter(c5(24, 20, 14), rings(c5(19, 15, 10), c5(22, 18, 12)), c5(14, 10, 6))
ROOF = Matter(c5(18, 9, 8), tiles(c5(14, 6, 5), c5(20, 12, 11)), c5(13, 5, 4))
STONE = Matter(c5(21, 20, 19), stone_paint(c5(24, 24, 24), c5(17, 15, 13)), c5(15, 13, 11))
IRON = Matter(c5(11, 12, 15), None, c5(8, 9, 11), c5(15, 15, 16))
EMBER = Matter(c5(20, 8, 5), None, c5(15, 6, 4))
ROPE = Matter(c5(24, 21, 15), rope_paint, c5(18, 15, 10))
SACK = Matter(c5(25, 23, 18), None, c5(19, 17, 13), c5(27, 26, 22))
BOARD = Matter(c5(21, 16, 10), board_paint, c5(14, 10, 6))
SIGN = Matter(c5(19, 14, 9), sign_paint, c5(13, 9, 5))
ARROW = Matter(c5(25, 22, 16), arrow_paint, c5(17, 14, 10), c5(27, 25, 20))


def canvas_matters(base, dark, stripe):
    return (Matter(base, canvas(dark, stripe), dark, None),
            Matter(base, canvas(dark, stripe, c5(9, 7, 6)), dark, None))


# --- Modèle : faces peintes, rangées dans une texture -------------------------------------

def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _normal(points):
    a, b, c = points[0], points[1], points[2]
    u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
    return (-n[0], -n[1], -n[2])


class Model:
    def __init__(self):
        self.faces = []  # (points, matter)

    def poly(self, matter, points):
        """Polygone convexe, sommets dans le sens des aiguilles d'une montre vu de
        l'extérieur (comme port_mesh)."""
        self.faces.append((list(points), matter))

    def box(self, matter, x0, y0, z0, x1, y1, z1, faces=None, skip=()):
        """Boîte alignée sur les axes (sans dessous) ; `faces` donne une matière par face
        (top, front, back, left, right)."""
        f = faces or {}
        pts = {
            "top": [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)],
            "front": [(x0, y1, z1), (x1, y1, z1), (x1, y0, z1), (x0, y0, z1)],
            "back": [(x1, y1, z0), (x0, y1, z0), (x0, y0, z0), (x1, y0, z0)],
            "left": [(x0, y1, z0), (x0, y1, z1), (x0, y0, z1), (x0, y0, z0)],
            "right": [(x1, y1, z1), (x1, y1, z0), (x1, y0, z0), (x1, y0, z1)],
        }
        for name, p in pts.items():
            if name not in skip:
                self.poly(f.get(name, matter), p)

    def merge(self, other, fn=None):
        for points, matter in other.faces:
            self.faces.append(([fn(*p) for p in points] if fn else points, matter))

    def build(self, width=ATLAS_WIDTH):
        """Peint chaque face, range les images dans une texture de `width` pixels de large
        et renvoie (Mesh, image)."""
        painted = []
        for points, matter in self.faces:
            n = _normal(points)
            length = math.sqrt(_dot(n, n)) or 1.0
            # Axe horizontal de l'image : X, sauf pour les faces de côté (tournées vers ±X).
            axis = (0.0, 0.0, -1.0 if n[0] > 0 else 1.0) if abs(n[0]) / length > 0.95 else (1.0, 0.0, 0.0)
            proj = [(_dot(p, axis), _dot(p, SCREEN_DOWN)) for p in points]
            u0 = min(p[0] for p in proj)
            v0 = min(p[1] for p in proj)
            w = max(1, math.ceil(max(p[0] for p in proj) - u0 - 1e-6))
            h = max(1, math.ceil(max(p[1] for p in proj) - v0 - 1e-6))
            local = [(p[0] - u0, p[1] - v0) for p in proj]
            img = matter.image(w, h)
            _outline(img, local, matter)
            painted.append((points, local, img))
        # Rangement en étagères, avec une marge d'un pixel recopiée du bord.
        order = sorted(range(len(painted)), key=lambda i: -painted[i][2].height)
        places = {}
        x = y = 1
        shelf = 0
        for i in order:
            img = painted[i][2]
            if x + img.width + 1 > width:
                x, y = 1, y + shelf + 2
                shelf = 0
            places[i] = (x, y)
            x += img.width + 2
            shelf = max(shelf, img.height)
        height = y + shelf + 1
        atlas = Image.new("RGBA", (width, height), (0, 0, 0, 255))
        for i, (points, local, img) in enumerate(painted):
            ax, ay = places[i]
            padded = Image.new("RGBA", (img.width + 2, img.height + 2))
            padded.paste(img.resize((img.width + 2, img.height + 2), Image.NEAREST), (0, 0))
            padded.paste(img, (1, 1))
            atlas.paste(padded, (ax - 1, ay - 1))
        mesh = Mesh()
        for i, (points, local, img) in enumerate(painted):
            ax, ay = places[i]
            uvs = [((ax + u) / width, (ay + v) / height) for (u, v) in local]
            mesh.poly("atlas", points, uvs)
        return mesh, atlas


def _outline(img, local, matter):
    """Contour sombre le long des arêtes de la face, liseré clair sous l'arête du haut."""
    w, h = img.size
    pts = [(min(w - 1, max(0, int(math.floor(u)))), min(h - 1, max(0, int(math.floor(v))))) for (u, v) in local]
    if matter.light is not None and h > 2:
        _h(img, 0, w, 1, matter.light)
    for i in range(len(pts)):
        _line(img, pts[i], pts[(i + 1) % len(pts)], matter.edge)


def _line(img, a, b, col):
    (x0, y0), (x1, y1) = a, b
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        img.putpixel((x0, y0), col)
        if (x0, y0) == (x1, y1):
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def rotate_y(angle):
    c, s = math.cos(angle), math.sin(angle)
    return lambda x, y, z: (x * c - z * s, y, x * s + z * c)


def post(m, x, z, height, half=3.0):
    """Poteau carré, fibres verticales, bout de rondin dessus."""
    m.box(POST, x - half, 0, z - half, x + half, height, z + half, {"top": LOG_END})


def log_x(m, x0, x1, y0, y1, z0, z1):
    """Rondin couché selon X : fibres horizontales, cernes aux deux bouts."""
    m.box(LOG, x0, y0, z0, x1, y1, z1, {"left": LOG_END, "right": LOG_END})


# --- Objets --------------------------------------------------------------------------------

def gate():
    """Arche de départ (trois cases sur une) : deux poteaux sur socle, une poutre, une
    traverse et l'enseigne du camp au-dessus de la tête du gardien."""
    m = Model()
    for x in (-17, 17):
        m.box(STONE, x - 5, 0, -5, x + 5, 4, 5)
        post(m, x, 0, 60, 3)
        for y0 in (50, 36):
            m.box(ROPE, x - 3.6, y0, -3.6, x + 3.6, y0 + 2.5, 3.6, skip=("top",))
    log_x(m, -27, 27, 54, 61, -3.5, 3.5)
    m.box(WOOD, -21, 38, -2, 21, 42, 2)
    m.box(WOOD, -17, 41, 2, 17, 54, 4, {"front": SIGN})
    return m


def camp_sign():
    """Panneau indicateur (une case), face à l'écran, sur son poteau."""
    m = Model()
    post(m, 0, -1, 24, 1.5)
    m.box(WOOD, -12, 13, 0.5, 12, 27, 2.5, {"front": ARROW})
    return m


def tent(base, dark, stripe):
    """Tente canadienne (deux cases sur deux), l'ouverture tournée vers l'écran."""
    side, front = canvas_matters(base, dark, stripe)
    m = Model()
    w, d, h = 13.0, 12.0, 20.0
    m.poly(side, [(w, 0, -d), (w, 0, d), (0, h, d), (0, h, -d)])
    m.poly(side, [(-w, 0, d), (-w, 0, -d), (0, h, -d), (0, h, d)])
    m.poly(front, [(-w, 0, d), (0, h, d), (w, 0, d)])
    m.poly(side, [(w, 0, -d), (0, h, -d), (-w, 0, -d)])
    m.box(POST, -1, 0, d, 1, h + 3, d + 2)
    for (x, z) in ((-w - 2, d), (w + 2, d)):
        m.box(ROPE, x - 1, 0, z - 1, x + 1, 2, z + 1)
    return m


def campfire():
    """Feu de camp (une case) : cercle de pierres et bûches croisées sur des braises."""
    m = Model()
    m.box(EMBER, -3.5, 0, -3, 3.5, 0.5, 3)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        x, z = round(math.cos(a) * 6.5), round(math.sin(a) * 5.5)
        m.box(STONE, x - 1.8, 0, z - 1.5, x + 1.8, 3, z + 1.5)
    for angle in (0.6, -0.6):
        part = Model()
        log_x(part, -5.5, 5.5, 1, 3.5, -1.2, 1.2)
        m.merge(part, rotate_y(angle))
    return m


def torch():
    """Torche plantée (une case) : poteau et corbeille de fer ; la flamme est animée."""
    m = Model()
    m.box(STONE, -3, 0, -3, 3, 2, 3)
    post(m, 0, 0, 24, 1.5)
    m.box(IRON, -3, 24, -3, 3, 29, 3, {"top": EMBER})
    return m


def bench():
    """Banc de rondin (trois cases sur une), sur deux cales."""
    m = Model()
    for x in (-15, 15):
        m.box(WOOD, x - 2, 0, -2.5, x + 2, 3, 2.5)
    log_x(m, -21, 21, 3, 9, -3.5, 3.5)
    return m


def board():
    """Tableau des destinations (trois cases sur une), sous un petit toit."""
    m = Model()
    for x in (-19, 19):
        post(m, x, 0, 38, 2)
    m.box(WOOD, -18, 10, -1, 18, 34, 1, {"front": BOARD})
    m.poly(ROOF, [(-23, 43, -1), (23, 43, -1), (23, 37, 6), (-23, 37, 6)])
    m.poly(ROOF, [(23, 43, -1), (-23, 43, -1), (-23, 37, -7), (23, 37, -7)])
    return m


def shelter():
    """Abri à provisions (trois cases sur deux) : quatre poteaux, toit en pente vers
    l'écran, une étagère et des sacs au fond."""
    m = Model()
    w, d = 22.0, 13.0
    for x in (-w + 2, w - 2):
        post(m, x, -d + 2, 32, 1.8)
        post(m, x, d - 2, 25, 1.8)
    m.poly(ROOF, [(-w - 2, 34, -d - 2), (w + 2, 34, -d - 2), (w + 2, 25, d + 3), (-w - 2, 25, d + 3)])
    m.box(WOOD, -w - 2, 23, d + 2, w + 2, 25.5, d + 3.5)
    m.box(WOOD, -w + 3, 12, -d + 1, w - 3, 14, -d + 7)
    for x in (-12, -3, 8):
        m.box(SACK, x - 3, 14, -d + 1.5, x + 3, 20, -d + 6)
    return m


def crate_paint(img):
    """Caisse : planches, croix de renfort."""
    w, h = img.size
    for y in range(3, h - 1, 3):
        _h(img, 1, w - 1, y, c5(20, 15, 9))
    _v(img, 2, 1, h - 1, c5(19, 14, 8))
    _v(img, w - 3, 1, h - 1, c5(19, 14, 8))


CRATE = Matter(c5(24, 19, 12), crate_paint, c5(17, 13, 8), c5(26, 22, 16))
BARREL = Matter(c5(5, 17, 23), planks(c5(3, 13, 19), c5(8, 20, 26), 3), c5(2, 11, 16), c5(8, 20, 26))


def supplies():
    """Provisions (une case) : deux caisses empilées et un tonneau bleu."""
    m = Model()
    m.box(CRATE, -7, 0, -6, 3, 9, 4)
    m.box(CRATE, -6, 9, -5, 1, 15, 2)
    m.box(BARREL, 2, 0, 1, 7, 8, 6, {"top": Matter(c5(17, 12, 8), None, c5(12, 8, 5))})
    return m


def fence():
    """Barrière (une case) : un piquet à tête pointue, deux lisses."""
    m = Model()
    m.box(POST, -2, 0, -2, 2, 13, 2, skip=("top",))
    m.poly(POST, [(-2, 13, 2), (2, 13, 2), (0, 16, 0)])
    m.poly(POST, [(2, 13, -2), (-2, 13, -2), (0, 16, 0)])
    m.poly(POST, [(-2, 13, -2), (-2, 13, 2), (0, 16, 0)])
    m.poly(POST, [(2, 13, 2), (2, 13, -2), (0, 16, 0)])
    for y in (4, 9):
        m.box(WOOD, -8, y, -1, 8, y + 3, 1)
    return m


def fence_v():
    """Barrière nord-sud (bord ouest du camp) : les lisses suivent Z."""
    m = _fence_post()
    for y in (4, 9):
        m.box(WOOD, -1, y, -8, 1, y + 3, 8)
    return m


def fence_corner():
    """Angle sud-ouest : lisses vers l'est et vers le nord seulement."""
    m = _fence_post()
    for y in (4, 9):
        m.box(WOOD, 0, y, -1, 8, y + 3, 1)
        m.box(WOOD, -1, y, -8, 1, y + 3, 0)
    return m


def _fence_post():
    m = Model()
    m.box(POST, -2, 0, -2, 2, 13, 2, skip=("top",))
    m.poly(POST, [(-2, 13, 2), (2, 13, 2), (0, 16, 0)])
    m.poly(POST, [(2, 13, -2), (-2, 13, -2), (0, 16, 0)])
    m.poly(POST, [(-2, 13, -2), (-2, 13, 2), (0, 16, 0)])
    m.poly(POST, [(2, 13, 2), (2, 13, -2), (0, 16, 0)])
    return m


OBJECTS = {
    "camp_gate": gate,
    "camp_sign": camp_sign,
    "tent_red": lambda: tent(c5(23, 12, 8), c5(17, 8, 5), c5(26, 24, 20)),
    "tent_blue": lambda: tent(c5(5, 18, 24), c5(2, 13, 19), c5(24, 24, 24)),
    "campfire": campfire,
    "torch": torch,
    "log_bench": bench,
    "notice_board": board,
    "supply_shelter": shelter,
    "fence": fence,
    "fence_v": fence_v,
    "fence_corner": fence_corner,
    "supplies": supplies,
}


def main():
    for name, build in OBJECTS.items():
        mesh, atlas = build().build()
        folder = os.path.join(OUT, name)
        remove_stale_textures(folder, {"atlas.png"})  # les anciennes, une par matière
        mesh.write(folder, name, {"atlas": atlas}, HEADER)
    print("Camp écrit dans", OUT)


if __name__ == "__main__":
    main()
