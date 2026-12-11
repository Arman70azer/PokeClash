"""Repeint un maillage (port_mesh.Mesh) pour un rendu net façon DS, accordé à la ville.

Utilisé par tools/maps/build_port_objects.py ; même principe que les objets du camp
(tools/maps/build_camp_objects.py) :

- chaque face reçoit sa propre image, à sa taille à l'écran : un texel pour un pixel,
  caméra plongeant à 45° (un mur de h unités fait 0,71 h pixels de haut). L'image est
  tirée de la texture d'origine de la face, lue à travers ses coordonnées : le dessin
  (fenêtres, coque, nervures) reste le même, mais ne scintille plus et ne bave plus ;
- les couleurs sont adoucies vers la palette d'Accumula (moins saturées, un peu plus
  claires) ;
- les faces planes assez grandes ont un contour d'un pixel, d'un ton plus sombre
  seulement ; les surfaces arrondies (coques, cylindres) et les petites facettes n'en
  ont pas, pour ne pas les rayer ;
- toutes les images d'un objet sont rangées dans une seule texture (« atlas »).
"""

import colorsys
import math

from PIL import Image

from port_mesh import Mesh

S = math.sqrt(0.5)
SCREEN_DOWN = (0.0, -S, S)
# Adoucissement des couleurs : saturation gardée, éclaircissement (vers la ville).
SATURATION = 0.72
LIFT = 0.04
# Taille minimale (pixels) d'une face pour recevoir un contour.
OUTLINE_MIN = (5, 4)


def soften(color):
    r, g, b, a = color
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    s *= SATURATION
    v = min(1.0, v * (1 - LIFT) + LIFT)
    r, g, b = colorsys.hsv_to_rgb(h, s, v)
    return (round(r * 255), round(g * 255), round(b * 255), a)


def soften_image(img):
    """Image entière adoucie (textures du sol du port, de la mer)."""
    out = img.convert("RGBA")
    out.putdata([soften(c) for c in out.getdata()])
    return out


def soften_tint(tint):
    """Teinte de sommets (multiplie la texture) : rapprochée du gris, comme les couleurs."""
    mean = sum(tint) / 3
    return tuple(mean + (t - mean) * SATURATION for t in tint)


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _normal(points):
    a, b, c = points[0], points[1], points[2]
    u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
    return (-(u[1] * v[2] - u[2] * v[1]), -(u[2] * v[0] - u[0] * v[2]), -(u[0] * v[1] - u[1] * v[0]))


def _affine(screen, uvs):
    """Application affine écran -> UV, d'après trois sommets non alignés (None : aucune)."""
    n = len(screen)
    for i in range(n):
        for j in range(i + 1, n):
            for k in range(j + 1, n):
                (x0, y0), (x1, y1), (x2, y2) = screen[i], screen[j], screen[k]
                det = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
                if abs(det) < 1e-4:
                    continue
                (u0, v0), (u1, v1), (u2, v2) = uvs[i], uvs[j], uvs[k]

                def solve(a0, a1, a2):
                    ax = ((a1 - a0) * (y2 - y0) - (a2 - a0) * (y1 - y0)) / det
                    ay = ((a2 - a0) * (x1 - x0) - (a1 - a0) * (x2 - x0)) / det
                    return ax, ay, a0 - ax * x0 - ay * y0
                return solve(u0, u1, u2), solve(v0, v1, v2)
    return None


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


def _face_image(points, uvs, texture, outline):
    n = _normal(points)
    length = math.sqrt(_dot(n, n)) or 1.0
    axis = (0.0, 0.0, -1.0 if n[0] > 0 else 1.0) if abs(n[0]) / length > 0.95 else (1.0, 0.0, 0.0)
    proj = [(_dot(p, axis), _dot(p, SCREEN_DOWN)) for p in points]
    u0 = min(p[0] for p in proj)
    v0 = min(p[1] for p in proj)
    w = max(1, math.ceil(max(p[0] for p in proj) - u0 - 1e-6))
    h = max(1, math.ceil(max(p[1] for p in proj) - v0 - 1e-6))
    local = [(p[0] - u0, p[1] - v0) for p in proj]
    tw, th = texture.size
    pixels = texture.load()
    img = Image.new("RGBA", (w, h))
    out = img.load()
    mapping = _affine(local, uvs)
    for y in range(h):
        for x in range(w):
            if mapping is None:
                u, v = uvs[0]
            else:
                (au, bu, cu), (av, bv, cv) = mapping
                u = au * (x + 0.5) + bu * (y + 0.5) + cu
                v = av * (x + 0.5) + bv * (y + 0.5) + cv
            out[x, y] = soften(pixels[int(math.floor(u * tw)) % tw, int(math.floor(v * th)) % th])
    if outline and w >= OUTLINE_MIN[0] and h >= OUTLINE_MIN[1]:
        opaque = [c for c in img.getdata() if c[3] > 127]
        if opaque and len(opaque) == w * h:
            mean = [sum(c[i] for c in opaque) / len(opaque) for i in range(3)]
            edge = (round(mean[0] * 0.75), round(mean[1] * 0.75), round(mean[2] * 0.75), 255)
            pts = [(min(w - 1, max(0, int(math.floor(a)))), min(h - 1, max(0, int(math.floor(b))))) for a, b in local]
            for i in range(len(pts)):
                _line(img, pts[i], pts[(i + 1) % len(pts)], edge)
    return local, img


def paint(mesh, textures, smooth=()):
    """Repeint `mesh` ; `textures` : matériau -> image PIL ; `smooth` : matériaux sans
    contour (coques…). Les faces marquées « smooth » (cylindres) n'en ont pas non plus.
    Renvoie (Mesh au seul matériau « atlas », image de l'atlas)."""
    faces = []
    for material, polys in mesh.faces.items():
        texture = textures[material].convert("RGBA")
        for poly in polys:
            outline = material not in smooth and not poly.get("smooth")
            local, img = _face_image(poly["points"], poly["uvs"], texture, outline)
            faces.append((poly, local, img))
    widest = max(img.width for _, _, img in faces) + 2
    width = 128
    while width < widest:
        width *= 2
    order = sorted(range(len(faces)), key=lambda i: -faces[i][2].height)
    places = {}
    x = y = 1
    shelf = 0
    for i in order:
        img = faces[i][2]
        if x + img.width + 1 > width:
            x, y = 1, y + shelf + 2
            shelf = 0
        places[i] = (x, y)
        x += img.width + 2
        shelf = max(shelf, img.height)
    height = y + shelf + 1
    atlas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    for i, (_, _, img) in enumerate(faces):
        ax, ay = places[i]
        atlas.paste(img.resize((img.width + 2, img.height + 2), Image.NEAREST), (ax - 1, ay - 1))
        atlas.paste(img, (ax, ay))
    out = Mesh()
    for i, (poly, local, img) in enumerate(faces):
        ax, ay = places[i]
        uvs = [((ax + u) / width, (ay + v) / height) for (u, v) in local]
        out.poly("atlas", poly["points"], uvs, poly["shade"], soften_tint(poly["tint"]))
    return out, atlas
