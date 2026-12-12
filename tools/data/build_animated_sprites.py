"""Sprites de combat animés de Pokémon Noir et Blanc, pour les espèces n°1 à 649.

Source : le dépôt officiel des sprites de PokeAPI (https://github.com/PokeAPI/sprites),
sprites/pokemon/versions/generation-v/black-white/animated/<n°>.gif (face) et
animated/back/<n°>.gif (dos). Les GIF sont téléchargés une fois dans
source_assets/pokeapi_sprites/ (front_<n°>.gif, back_<n°>.gif).

Pour chaque espèce, une planche assets/pokemon/battle/<espèce>.png :
- une case par image, de la taille du plus grand des deux GIF ; chaque image y est
  centrée en largeur et calée en bas (les pieds au milieu du bas de la case) ;
- d'abord les images de face, puis celles de dos, sans doublons, COLUMNS par ligne au
  plus (une planche reste sous la taille maximale d'une texture).
Puis les champs de sprites de data/pokemon/<espèce>.tres sont réécrits : battle_sheet,
front_region et back_region (première case de chaque bloc), animation_frame_offset
(largeur d'une case), animation_columns (cases par ligne), front_animation et back_animation (paires n° d'image, durée en ms ;
les images identiques qui se suivent sont fusionnées).

    python tools/data/build_animated_sprites.py
"""

import json
import os
import re
import sys
import urllib.request

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(ROOT, "source_assets", "pokeapi_sprites")
OUTPUT = "assets/pokemon/battle"
URL = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/versions/generation-v/black-white/animated/%s%d.gif"
LAST_DEX = 649
COLUMNS = 32
SIDES = [("front", ""), ("back", "back/")]
SPRITE_FIELDS = ["battle_sheet", "front_region", "back_region", "sheet_background_colors", "animation_frame_offset",
                 "animation_columns", "front_animation", "back_animation"]


def species_by_dex():
    index = json.load(open(os.path.join(ROOT, "data", "pokemon", "index.json"), encoding="utf-8"))
    found = {}
    for sid, entry in index.items():
        if entry["dex"] <= LAST_DEX:
            if entry["dex"] in found:
                sys.exit("n°%d en double : %s et %s" % (entry["dex"], found[entry["dex"]], sid))
            found[entry["dex"]] = sid
    return found


def download(dex):
    os.makedirs(SOURCE, exist_ok=True)
    for side, folder in SIDES:
        path = os.path.join(SOURCE, "%s_%d.gif" % (side, dex))
        if not os.path.exists(path):
            with urllib.request.urlopen(URL % (folder, dex)) as response:
                data = response.read()
            with open(path, "wb") as f:
                f.write(data)


def frames(path):
    """Images complètes du GIF (RGBA) et leur durée en ms."""
    gif = Image.open(path)
    result = []
    for i in range(gif.n_frames):
        gif.seek(i)
        result.append((gif.convert("RGBA"), int(gif.info.get("duration", 100)) or 100))
    return result


def build(dex, sid):
    sides = {side: frames(os.path.join(SOURCE, "%s_%d.gif" % (side, dex))) for side, _ in SIDES}
    width = max(img.width for side in sides.values() for img, _ in side)
    height = max(img.height for side in sides.values() for img, _ in side)
    rows = {}
    animations = {}
    for side, _ in SIDES:
        unique = []  # octets -> case
        cells = []
        sequence = []
        for img, duration in sides[side]:
            cell = Image.new("RGBA", (width, height), (0, 0, 0, 0))
            cell.paste(img, ((width - img.width) // 2, height - img.height))
            key = cell.tobytes()
            if key in unique:
                index = unique.index(key)
            else:
                unique.append(key)
                cells.append(cell)
                index = len(cells) - 1
            if sequence and sequence[-1][0] == index:
                sequence[-1][1] += duration
            else:
                sequence.append([index, duration])
        if len(sequence) > 1 and sequence[0][0] == sequence[-1][0]:
            # La boucle recommence sur la même image : une seule entrée.
            sequence[0][1] += sequence.pop()[1]
        rows[side] = cells
        animations[side] = sequence
    columns = min(COLUMNS, max(len(cells) for cells in rows.values()))
    lines = {side: (len(rows[side]) + columns - 1) // columns for side, _ in SIDES}
    top = {"front": 0, "back": lines["front"] * height}
    sheet = Image.new("RGBA", (columns * width, (lines["front"] + lines["back"]) * height), (0, 0, 0, 0))
    for side, _ in SIDES:
        for i, cell in enumerate(rows[side]):
            sheet.paste(cell, ((i % columns) * width, top[side] + (i // columns) * height))
    os.makedirs(os.path.join(ROOT, OUTPUT), exist_ok=True)
    sheet.save(os.path.join(ROOT, OUTPUT, sid + ".png"), optimize=True)
    write_species(sid, width, height, top["back"], columns, animations)
    return sum(len(cells) for cells in rows.values())


def write_species(sid, width, height, back_top, columns, animations):
    path = os.path.join(ROOT, "data", "pokemon", sid + ".tres")
    content = open(path, encoding="utf-8").read()
    lines = [l for l in content.split("\n") if l.split(" = ")[0] not in SPRITE_FIELDS]
    lines = [l for l in lines if not re.match(r'\[ext_resource type="Texture2D" path="res://assets/(Battle - Pokemon|pokemon/battle/)', l)]
    at = next(i for i, l in enumerate(lines) if l.startswith('[ext_resource type="Texture2D"') and 'id="icons"' in l)
    lines.insert(at + 1, '[ext_resource type="Texture2D" path="res://%s/%s.png" id="battle"]' % (OUTPUT, sid))

    def packed(sequence):
        return "PackedInt32Array(%s)" % ", ".join("%d, %d" % (i, d) for i, d in sequence)

    sprite = ['battle_sheet = ExtResource("battle")',
              "front_region = Rect2i(0, 0, %d, %d)" % (width, height),
              "back_region = Rect2i(0, %d, %d, %d)" % (back_top, width, height),
              "animation_frame_offset = Vector2i(%d, 0)" % width,
              "animation_columns = %d" % columns,
              "front_animation = " + packed(animations["front"]),
              "back_animation = " + packed(animations["back"])]
    at = next(i for i, l in enumerate(lines) if l.startswith("icon_sheet = "))
    lines[at:at] = sprite
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write("\n".join(lines))


def main():
    total = 0
    species = species_by_dex()
    for dex in range(1, LAST_DEX + 1):
        if dex not in species:
            sys.exit("n°%d absent de data/pokemon/index.json" % dex)
        download(dex)
        total += build(dex, species[dex])
    print("%d espèces, %d images, planches dans %s" % (len(species), total, OUTPUT))


if __name__ == "__main__":
    main()
