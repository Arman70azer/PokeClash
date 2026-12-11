"""Kits des zones d'expédition autres que la forêt (voir build_forest_kit.py) : planches de
tuiles du sol (cases de 16 × 16) et décors 3D, tirés des cartes de Noir 2 / Blanc 2 et
HeartGold / SoulSilver rangées dans assets/maps et source_assets/maps.

    python tools/maps/build_expedition_kits.py

- Désert (Desert Resort) : assets/maps/desert_resort/desert_ground.png ; dessus et bandes
  grises des grands plateaux repeints dans les tons chauds de leurs parois
  (desert_cliff_*.png).
- Montagne (Victory Road, neige des Sinjoh Ruins) : assets/maps/victory_road/
  mountain_ground.png et mountain_cliff_*.png, la roche rouge repeinte en roche froide
  gris bleuté ; grands glaçons convertis (assets/mapobjects/big_icicle_*).
- Jungle (tuiles du tileset) : assets/maps/jungle/jungle_ground.png : herbe, chemin de
  terre et ses lisières, mare d'un vert sombre et son eau claire le long des rives.
- Lagune (Humilau City) : assets/maps/humilau_city/lagoon_ground.png ; palmier et rocher
  découpés dans la carte (lagoon_palm.obj, lagoon_rock.obj).
- Cimetière (Celestial Tower, Noir 2 / Blanc 2) : assets/maps/celestial_tower_area_1/
  cemetery_ground.png ; tombe double découpée dans la tour (celestial_tomb.obj).
- Volcan : assets/maps/volcano/ : basalte, cendre, lave et fissures de magma, recolorés
  depuis Victory Road ; falaises de basalte veinées de magma (volcano_cliff_*.png).
Les autres falaises (cimetière) utilisent directement les textures des cartes (voir build_expedition_biomes.py).

    python tools/maps/build_expedition_kits.py volcano   # une seule zone
"""
import os
import sys
import tempfile

import random

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_forest_kit as kit  # noqa: E402
import dae_to_obj  # noqa: E402

ROOT = kit.ROOT
MAPS = os.path.join(ROOT, "assets", "maps")


def texture(folder, prefix, number):
    return Image.open(os.path.join(MAPS, folder, "%s_texture_%s.png" % (prefix, number))).convert("RGBA")


def sheet(path, size, blocks):
    """Écrit une planche : `blocks` = [((colonne, rangée), image)], chaque image collée à sa
    case (une image de 32 × 32 couvre 2 × 2 cases)."""
    out = Image.new("RGBA", (size[0] * 16, size[1] * 16), (0, 0, 0, 0))
    for (x, y), image in blocks:
        out.alpha_composite(image, (x * 16, y * 16))
    out.save(path)
    print("écrit", os.path.relpath(path, ROOT))


def desert():
    def t(n):
        return texture("desert_resort", "Desert Resort Area 2", n)
    # Sable, sable ridé, sable orange des rencontres.
    sheet(os.path.join(MAPS, "desert_resort", "desert_ground.png"), (3, 1),
          [((0, 0), t("0011").crop((0, 0, 16, 16))), ((1, 0), t("00010").crop((0, 0, 16, 16))),
           ((2, 0), t("0045").crop((0, 0, 16, 16)))])
    # Les grands plateaux ont un dessus de pavés gris et deux bandes grises qui jurent avec
    # le sable et leurs parois ocre : on les repeint dans les tons de la paroi principale.
    warm = palette_of(t("0006"), 5)
    for name, number in (("high_top", "0002"), ("band_low", "0005"), ("band_rim", "0007")):
        path = os.path.join(MAPS, "desert_resort", "desert_cliff_%s.png" % name)
        recolor(t(number), warm).save(path)
        print("écrit", os.path.relpath(path, ROOT))


def mountain():
    def t(n):
        return texture("victory_road", "Victory Road", n)
    cobble = t("0016")                       # pavés rouges, 32 × 32
    tuft = t("0003")                         # touffe de plantes, 16 × 16
    rough = cobble.copy()
    for x in (0, 16):
        for y in (0, 16):
            rough.alpha_composite(tuft, (x, y))
    # Sol (2 × 2 cases), chemin de sable (2 × 2), rencontres : pavés et touffes (2 × 2).
    # La roche rouge de Victory Road perce la neige en taches orange vif : on la repeint en
    # roche froide, gris bleuté, que la neige recouvre naturellement.
    sheet(os.path.join(MAPS, "victory_road", "mountain_ground.png"), (6, 2),
          [((0, 0), recolor(cobble, COLD_ROCK)), ((2, 0), recolor(t("0013"), COLD_SAND)),
           ((4, 0), recolor(rough, COLD_ROCK))])
    for name, number, palette in (("low_top", "0016", COLD_ROCK), ("low_wall", "0007", COLD_WALL),
                                  ("high_wall", "0017", COLD_WALL)):
        path = os.path.join(MAPS, "victory_road", "mountain_cliff_%s.png" % name)
        recolor(t(number), palette, 1.1).save(path)
        print("écrit", os.path.relpath(path, ROOT))
    for i in (1, 2, 3):
        folder = "big_icicle_%d" % i
        dae_to_obj.main(os.path.join(ROOT, "source_assets", "mapobjects", folder, "bigicicle_0%d.dae" % i), folder,
                        os.path.join(ROOT, "assets", "mapobjects", folder))


# Roche froide de la montagne (sol, dessus des terrasses), parois, chemins de neige tassée.
COLD_ROCK = [(70, 76, 94), (92, 99, 116), (116, 123, 140), (142, 149, 164), (172, 178, 190)]
COLD_WALL = [(96, 102, 120), (120, 126, 144), (144, 150, 166), (170, 176, 190), (198, 204, 214)]
COLD_SAND = [(150, 158, 174), (170, 177, 191), (190, 196, 208)]

# Jungle : eau de mare, vert sombre ; eau claire des rives, qui tire vers l'herbe.
POND = [(24, 66, 66), (32, 84, 78), (42, 102, 88), (60, 124, 100), (88, 148, 116)]
POND_SHALLOW = [(48, 104, 84), (60, 120, 90), (74, 134, 96), (92, 148, 104), (118, 164, 116)]
# Chemin de terre, brun chaud, un peu plus sombre que l'herbe.
JUNGLE_DIRT = [(70, 70, 46), (84, 82, 54), (98, 94, 62), (114, 108, 72)]


def jungle():
    """Planche de la jungle (8 × 2 cases), tirée du tileset : herbe (0, 0), chemin (1, 0),
    mare (2, 0), eau claire des rives (3, 0), plantes (4..6, 0), rencontres (7, 0) ;
    lisières du chemin (0..3, 1 : haut, droite, bas, gauche)."""
    tiles = Image.open(os.path.join(ROOT, "assets", "tilesets", "tileset_wide.png")).convert("RGBA")

    def t(x, y):
        return tiles.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16))
    rng = random.Random(11)
    dirt = recolor(t(7, 277), JUNGLE_DIRT)
    water = t(1, 440)
    dirt2 = Image.new("RGBA", (32, 32))
    for x in (0, 16):
        for y in (0, 16):
            dirt2.paste(dirt, (x, y))
    blocks = [((0, 0), t(4, 214)), ((1, 0), dirt), ((2, 0), recolor(water, POND)),
              ((3, 0), recolor(water, POND_SHALLOW)), ((4, 0), t(3, 670)), ((5, 0), t(3, 672)),
              ((6, 0), t(4, 672)), ((7, 0), t(3, 664))]
    for i, (dx, dy) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
        blocks.append(((i, 1), fringe(dirt2, rng, dx, dy)))
    out = os.path.join(MAPS, "jungle")
    os.makedirs(out, exist_ok=True)
    sheet(os.path.join(out, "jungle_ground.png"), (8, 2), blocks)


# Décors découpés dans Humilau City : couches, carré (x0, z0, x1, z1), hauteur du sol.
LAGOON_PIECES = {
    "lagoon_palm": (["ki04ax", "ki04bx", "ki04c", "ki04dx"], (24, 664, 72, 712), -78.0),
    "lagoon_rock": (["rock01_lm1"], (-184, 656, -136, 696), -78.0),
}


def lagoon():
    def t(n):
        return texture("humilau_city", "Humilau City", n)
    # Sable (1 case), ponton (2 × 2), mer (2 × 2), eau claire du lagon (2 × 2). La mer et
    # surtout l'eau claire (cyan presque fluo) sont adoucies : moins saturées, et l'eau
    # claire tire vers la mer, pour un rivage en dégradé plutôt qu'en liseré criard.
    sea = t("0001")
    sheet(os.path.join(MAPS, "humilau_city", "lagoon_ground.png"), (8, 2),
          [((0, 0), t("0070")), ((2, 0), t("0018")), ((4, 0), kit.soften(sea, (0.95, 0.95, 0.92), 0.2)),
           ((6, 0), kit.soften(blend(t("0014"), sea, 0.2), (0.95, 0.9, 0.9), 0.3))])
    with tempfile.TemporaryDirectory() as tmp:
        dae_to_obj.main(os.path.join(ROOT, "source_assets", "maps", "humilau_city", "Humilau City.dae"), "humilau", tmp)
        verts, uvs, faces = kit.read_obj(os.path.join(tmp, "humilau.obj"))
        textures = kit.read_mtl(os.path.join(tmp, "humilau.mtl"))
    for name, (layers, box, floor) in LAGOON_PIECES.items():
        pieces = kit.extract(verts, uvs, faces, layers, box, 1.0, floor)
        kit.write_obj(os.path.join(MAPS, "humilau_city", name + ".obj"), pieces, textures,
                      "Découpé dans Humilau City par tools/maps/build_expedition_kits.py")
        print(name, sum(len(p) for p in pieces.values()), "triangles")


# Tombe double (dalle et deux stèles, avec son ombre) découpée dans la Tour Céleste :
# carré (x0, z0, x1, z1), hauteur du sol sous les tombes.
TOMB_BOX = (-80, -84, -16, -50)
TOMB_FLOOR = 0.8


def cemetery():
    def t(n):
        return texture("celestial_tower_area_1", "Celestial Tower Area 1", n)
    # Pavés blancs (4 × 2 cases), allée de pavés gris (4 × 1), dalles ornées des rencontres (2 × 2).
    sheet(os.path.join(MAPS, "celestial_tower_area_1", "cemetery_ground.png"), (10, 2),
          [((0, 0), t("0007")), ((4, 0), t("0006")), ((8, 0), t("0008"))])
    folder = os.path.join(MAPS, "celestial_tower_area_1")
    with tempfile.TemporaryDirectory() as tmp:
        dae_to_obj.main(os.path.join(ROOT, "source_assets", "maps", "celestial_tower_area_1", "Celestial Tower Area 1.dae"),
                        "celestial", tmp)
        verts, uvs, faces = kit.read_obj(os.path.join(tmp, "celestial.obj"))
        textures = kit.read_mtl(os.path.join(tmp, "celestial.mtl"))
    pieces = kit.extract(verts, uvs, faces, ["tomb02_tomb02", "h_kage"], TOMB_BOX, 1.0, TOMB_FLOOR)
    kit.write_obj(os.path.join(folder, "celestial_tomb.obj"), pieces, textures,
                  "Découpé dans Celestial Tower Area 1 par tools/maps/build_expedition_kits.py")
    print("celestial_tomb", sum(len(p) for p in pieces.values()), "triangles")


# --- Volcan -------------------------------------------------------------------------------

# Palettes du plus sombre au plus clair : basalte (noir chaud), cendre, lave.
BASALT = [(14, 10, 16), (30, 22, 28), (50, 36, 40), (74, 52, 52), (104, 74, 66)]
BASALT_DARK = [(10, 7, 12), (22, 16, 22), (38, 27, 32), (58, 41, 42), (82, 58, 54)]
ASH = [(46, 42, 44), (66, 61, 62), (88, 82, 80), (110, 104, 98), (134, 127, 118)]
# Basalte poudré de cendre (chemins) : les mêmes pavés, plus clairs et plus gris.
DUSTED = [(26, 20, 23), (42, 34, 36), (60, 51, 50), (78, 69, 64), (96, 87, 79)]
# Sol sobre, à la manière des jeux : peu de tons, proches les uns des autres. Terre
# volcanique (sol) et cendre tassée (chemins), de la même famille.
SOIL = [(46, 36, 40), (56, 44, 47), (66, 52, 54)]
ASH_PATH = [(64, 55, 56), (74, 64, 63), (84, 74, 71)]
# Parois des falaises : de l'ombre au pied jusqu'au rebord, qui rejoint le ton du sol.
CLIFF = [(24, 18, 23), (34, 26, 31), (46, 36, 40), (58, 46, 49), (70, 56, 58)]
LAVA = [(120, 20, 8), (190, 46, 10), (236, 96, 18), (255, 160, 40), (255, 222, 110)]
# Fissures de magma : bord sombre, lueur, cœur (le shader fait pulser ces couleurs).
CRACK_EDGE = (28, 8, 6, 255)
CRACK_GLOW = (236, 92, 22, 255)
CRACK_CORE = (255, 200, 72, 255)


def recolor(image, palette, gamma=1.0):
    """L'image en niveaux de la palette : sa luminosité (étirée) choisit la couleur, la
    transparence est gardée."""
    a = np.asarray(image.convert("RGBA")).astype(np.float32)
    luma = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    lo, hi = np.percentile(luma, 3), np.percentile(luma, 97)
    t = np.clip((luma - lo) / max(hi - lo, 1.0), 0.0, 1.0) ** gamma
    steps = np.linspace(0.0, 1.0, len(palette))
    out = np.zeros_like(a)
    for c in range(3):
        out[..., c] = np.interp(t, steps, [p[c] for p in palette])
    out[..., 3] = a[..., 3]
    return Image.fromarray(out.astype(np.uint8), "RGBA").copy()


def blend(image, other, amount):
    """`image` mêlée à `other` (même taille), pour une part `amount`."""
    return Image.blend(image.convert("RGBA"), other.convert("RGBA").resize(image.size), amount)


def palette_of(image, count):
    """`count` couleurs d'une image, de la plus sombre à la plus claire (quantiles de
    luminosité) : pour repeindre une texture dans les tons d'une autre."""
    a = np.asarray(image.convert("RGBA")).reshape(-1, 4)
    a = a[a[:, 3] > 0][:, :3].astype(np.float32)
    luma = a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    order = a[np.argsort(luma)]
    picks = []
    for q in np.linspace(0.05, 0.95, count):
        i = int(q * (len(order) - 1))
        lo, hi = max(0, i - len(order) // 20), min(len(order), i + len(order) // 20 + 1)
        picks.append(tuple(int(c) for c in order[lo:hi].mean(0)))
    return picks


def crack(image, rng, start, length, wrap=True, direction=None, branch=0.12, core=0.35):
    """Fissure de magma qui serpente depuis `start` (et se ramifie parfois) ; `wrap` : elle
    passe d'un bord à l'autre (texture répétée), sinon elle s'arrête au bord."""
    w, h = image.size
    px = image.load()
    dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    d = direction if direction is not None else rng.randrange(8)
    x, y = start
    cells = []
    for _ in range(length):
        cells.append((x, y))
        if rng.random() < 0.35:
            d = (d + rng.choice((-1, 1))) % 8
        x, y = x + dirs[d][0], y + dirs[d][1]
        if wrap:
            x, y = x % w, y % h
        elif not (1 <= x < w - 1 and 1 <= y < h - 1):
            break
        if rng.random() < branch:
            crack(image, rng, (x, y), length // 3, wrap, (d + rng.choice((-2, 2))) % 8, 0.0, core)
    for x, y in cells:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = (x + dx) % w, (y + dy) % h
            if px[nx, ny][:3] not in (CRACK_GLOW[:3], CRACK_CORE[:3]) and (wrap or (0 <= x + dx < w and 0 <= y + dy < h)):
                px[nx, ny] = CRACK_EDGE
    for x, y in cells:
        px[x, y] = CRACK_CORE if rng.random() < core else CRACK_GLOW


def speckle(image, rng, palette, count, size=1):
    """Grains épars (cendre, éclats) de la palette."""
    px = image.load()
    w, h = image.size
    for _ in range(count):
        x, y = rng.randrange(w), rng.randrange(h)
        color = rng.choice(palette) + (255,)
        for dx in range(size):
            for dy in range(size):
                px[(x + dx) % w, (y + dy) % h] = color


def overlay(rng, kind):
    """Détail à fond transparent de 16 × 16 posé sur le sol."""
    tile = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = tile.load()
    if kind == "crack":
        crack(tile, rng, (rng.randrange(5, 11), rng.randrange(5, 11)), rng.randrange(5, 9), wrap=False, branch=0.0)
    elif kind == "pebbles":
        for _ in range(rng.randrange(2, 4)):
            x, y = rng.randrange(2, 11), rng.randrange(2, 11)
            shape = [".ab.", "abbc", "bbcc", ".cc."]
            colors = {"a": (92, 76, 72), "b": (74, 60, 60), "c": (38, 29, 33)}
            for dy, row in enumerate(shape):
                for dx, k in enumerate(row):
                    if k != ".":
                        px[x + dx, y + dy] = colors[k] + (255,)
    elif kind == "ash":
        cx, cy = rng.randrange(5, 11), rng.randrange(5, 11)
        for y in range(16):
            for x in range(16):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d < 4.5 + rng.random() * 1.5:
                    px[x, y] = ASH_PATH[0 if d > 3.5 else 1] + (255,)
    elif kind == "ember":
        for _ in range(rng.randrange(2, 4)):
            x, y = rng.randrange(3, 13), rng.randrange(3, 13)
            px[x, y] = CRACK_CORE
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px[x + dx, y + dy] = CRACK_GLOW
    return tile


def fringe(path, rng, dx, dy):
    """Bord de chemin à fond transparent : sur le côté (dx, dy) de la case, une bande de
    1 à 6 pixels aux contours irréguliers, prise dans la texture du chemin."""
    tile = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    src = path.load()
    px = tile.load()
    depth = [rng.randint(2, 5) for _ in range(16)]
    for _ in range(2):
        depth = [max(1, min(6, round((depth[i - 1] + depth[i] * 2 + depth[(i + 1) % 16]) / 4 + rng.uniform(-0.8, 0.8))))
                 for i in range(16)]
    for i in range(16):
        for k in range(depth[i]):
            x, y = {(0, -1): (i, k), (0, 1): (i, 15 - k), (-1, 0): (k, i), (1, 0): (15 - k, i)}[(dx, dy)]
            # Grains épars au bout de la bande.
            if k == depth[i] - 1 and rng.random() < 0.4:
                continue
            px[x, y] = src[(x + 16 * (dx == 1)) % 32, (y + 16 * (dy == 1)) % 32]
    return tile


def volcano():
    out = os.path.join(MAPS, "volcano")
    os.makedirs(out, exist_ok=True)
    rng = random.Random(7)

    def vr(n):
        return texture("victory_road", "Victory Road", n)
    # Sol : la terre fine de Victory Road, en terre volcanique à trois tons ; chemins :
    # la même terre en cendre tassée, plus claire (même grain : la transition reste douce).
    basalt = recolor(vr("0013"), SOIL)
    ash = recolor(vr("0013"), ASH_PATH)
    # Lave (sous la nappe animée, et si le shader manque).
    lava = recolor(vr("0004").crop((0, 0, 32, 32)), LAVA)
    # Rencontres (si les herbes 3D manquent) : basalte sombre parsemé de braises.
    dark = recolor(vr("0016").crop((0, 0, 16, 16)), BASALT_DARK)
    blocks = [((0, 0), basalt), ((2, 0), ash), ((4, 0), lava), ((6, 0), dark)]
    # Lisières des chemins (haut, droite, bas, gauche) : la cendre déborde sur le basalte
    # voisin, en bord irrégulier, avec les pixels mêmes du chemin.
    for i, (dx, dy) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
        blocks.append(((i, 3), fringe(ash, rng, dx, dy)))
    kinds = ["pebbles", "pebbles", "pebbles", "crack", "ash", "pebbles", "ash", "crack"]
    for i, kind in enumerate(kinds):
        blocks.append(((i, 2), overlay(rng, kind)))
    sheet(os.path.join(out, "volcano_ground.png"), (8, 4), blocks)

    # Falaises, dans la famille du sol : dessus de la même terre (les hauteurs plus
    # sombres et presque unies, pour éviter le moiré au loin), parois de roche à strates
    # de Victory Road en cinq tons proches, sans veines de magma (la lueur de la lave
    # suffit à les réchauffer).
    low_top = recolor(vr("0013"), SOIL)
    high_top = recolor(vr("0013"), [(42, 33, 37), (46, 36, 40), (50, 39, 43)])
    low_wall = recolor(vr("0007"), CLIFF, 1.1)
    high_wall = recolor(vr("0017"), CLIFF, 1.1)
    for name, image in (("low_top", low_top), ("high_top", high_top), ("low_wall", low_wall), ("high_wall", high_wall)):
        path = os.path.join(out, "volcano_cliff_%s.png" % name)
        image.save(path)
        print("écrit", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    kits = {"desert": desert, "mountain": mountain, "lagoon": lagoon, "cemetery": cemetery, "volcano": volcano,
            "jungle": jungle}
    for name in sys.argv[1:] or kits:
        kits[name]()
