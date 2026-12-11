"""Écrit les 7 zones d'expédition (data/expeditions/<id>.tres) : tuiles et décors du
tileset assets/tilesets/tileset_wide.png, type, dresseurs. Modifier ce script plutôt
que les fichiers, puis le relancer :
    python tools/data/build_expedition_biomes.py

Tuiles : (colonne, rangée) de cases de 16 × 16. Décors : zone en pixels du tileset
(mesurée sur l'image) et emprise en cases. Les tombes (GRAVES), absentes du tileset, sont
dessinées par tools/maps/build_graves.py dans leur propre image.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "data", "expeditions")

# Types (ordre de PokemonType.Type).
WATER, FIRE, GRASS, BUG, GROUND, ROCK, GHOST = 2, 1, 4, 11, 8, 12, 13

# Décors : zone (x, y, largeur, hauteur) en pixels, emprise (cases).
PROPS = {
    "tree_green": ((10, 16, 44, 48), (2, 2)),
    "tree_dark": ((74, 16, 44, 48), (2, 2)),
    "tree_round": ((12, 65, 40, 47), (2, 2)),
    "tree_bushy": ((72, 65, 48, 47), (2, 2)),
    "palm": ((9, 112, 46, 48), (2, 2)),
    "tree_snow": ((75, 113, 41, 47), (2, 2)),
    "tree_deep": ((14, 160, 37, 48), (2, 2)),
    "tree_olive": ((75, 160, 41, 48), (2, 2)),
    "tree_teal": ((14, 209, 36, 47), (2, 2)),
    "tree_yellow": ((80, 209, 32, 47), (2, 2)),
    "pine_snow": ((14, 259, 36, 45), (2, 2)),
    "tree_wide": ((72, 272, 47, 48), (2, 2)),
    "tree_red": ((8, 320, 47, 48), (2, 2)),
    "tree_mixed": ((8, 384, 47, 48), (2, 2)),
    "pine_green": ((70, 400, 52, 48), (2, 2)),
    "palm_dark": ((13, 445, 38, 51), (2, 2)),
    "pine_light": ((75, 464, 41, 48), (2, 2)),
    "tree_speckle": ((12, 506, 41, 54), (2, 2)),
    "rock_grey": ((1, 897, 31, 31), (2, 2)),
    "rock_small": ((32, 897, 16, 15), (1, 1)),
    "rock_brown": ((96, 945, 32, 31), (2, 2)),
    "rock_tiny": ((112, 977, 16, 15), (1, 1)),
    "bush_water": ((97, 996, 30, 28), (2, 2)),
    "mound_brown": ((1, 7136, 47, 48), (3, 2)),
    "boulder_grey": ((64, 7185, 15, 15), (1, 1)),
    "rock_olive": ((112, 7200, 16, 16), (1, 1)),
    "boulder_brown": ((112, 7217, 16, 15), (1, 1)),
    "boulder_speckle": ((113, 7233, 14, 14), (1, 1)),
    "cypress_dark": ((0, 7297, 16, 15), (1, 1)),
    "cypress_dark2": ((16, 7303, 16, 25), (1, 1)),
    "rock_stack_olive": ((97, 7296, 31, 32), (2, 1)),
    "mound_grey": ((1, 8768, 47, 48), (3, 2)),
    "mound_tan": ((1, 9184, 47, 48), (3, 2)),
    "mound_sand": ((1, 9280, 47, 48), (3, 2)),
    "mound_red": ((1, 9328, 47, 48), (3, 2)),
    "mound_snow": ((1, 9424, 47, 48), (3, 2)),
    "boulder_big": ((97, 9553, 31, 31), (2, 2)),
    "boulder_light": ((97, 9586, 14, 14), (1, 1)),
    "shrub_dark": ((80, 9633, 16, 15), (1, 1)),
    "shrub_dark_tall": ((96, 9639, 16, 25), (1, 1)),
    "stump_dead": ((80, 2899, 24, 45), (1, 1)),
    "pillar": ((130, 2816, 30, 64), (2, 1)),
    "pillar_broken": ((194, 2832, 30, 48), (2, 1)),
    "pillar_broken2": ((226, 2832, 30, 48), (2, 1)),
    "monument": ((80, 2850, 22, 30), (1, 1)),
    "statue": ((32, 2836, 30, 76), (2, 1)),
    "menhir": ((32, 2944, 24, 32), (2, 1)),
    "cypress": ((0, 9905, 16, 15), (1, 1)),
    "cypress2": ((16, 9911, 16, 25), (1, 1)),
    "small_tree": ((80, 10708, 17, 24), (1, 1)),
    "fern": ((64, 10641, 16, 13), (1, 1)),
    "grass_clump": ((112, 10743, 16, 25), (1, 1)),
    "bush_round": ((97, 9523, 30, 18), (2, 1)),
}

# Tombes : zone dans GRAVES_SHEET (voir LAYOUT dans tools/maps/build_graves.py), emprise.
GRAVES_SHEET = "res://assets/tilesets/graves.png"
GRAVES = {
    "grave_round": ((0, 4, 16, 20), (1, 1)),
    "grave_cross": ((16, 0, 16, 24), (1, 1)),
    "grave_double": ((32, 4, 28, 20), (2, 1)),
    "grave_broken": ((60, 8, 16, 16), (1, 1)),
}


# Décors en 3D : modèle (origine au milieu de l'emprise), emprise. Kit de la forêt écrit par
# tools/maps/build_forest_kit.py.
FOREST = "res://assets/maps/lostlorn_forest/"
MODELS = {
    "forest_tree_light": (FOREST + "forest_tree_light.obj", (2, 2)),
    "forest_tree_dark": (FOREST + "forest_tree_dark.obj", (2, 2)),
    "forest_stump": (FOREST + "forest_stump.obj", (3, 3)),
    "hollow_stump": ("res://assets/mapobjects/stump_2/stump_2.obj", (3, 3)),
    "fallen_log": ("res://assets/mapobjects/dead_tree_01/dead_tree_01.obj", (6, 2)),
    "leaning_log": ("res://assets/mapobjects/dead_tree_02/dead_tree_02.obj", (6, 2)),
    # Lagune : palmier et rocher découpés dans Humilau City (tools/maps/build_expedition_kits.py).
    "lagoon_palm": ("res://assets/maps/humilau_city/lagoon_palm.obj", (2, 2)),
    "lagoon_rock": ("res://assets/maps/humilau_city/lagoon_rock.obj", (2, 2)),
    # Montagne : grands glaçons.
    "icicle_big": ("res://assets/mapobjects/big_icicle_1/big_icicle_1.obj", (5, 5)),
    "icicle": ("res://assets/mapobjects/big_icicle_2/big_icicle_2.obj", (3, 3)),
    "icicle_small": ("res://assets/mapobjects/big_icicle_3/big_icicle_3.obj", (3, 3)),
    "celestial_tomb": ("res://assets/maps/celestial_tower_area_1/celestial_tomb.obj", (4, 2)),
    # Volcan : modèles d'ailleurs recolorés (voir le volcan dans BIOMES).
    "obsidian": ("res://assets/mapobjects/big_icicle_3/big_icicle_3.obj", (2, 2)),
    "obsidian_big": ("res://assets/mapobjects/big_icicle_2/big_icicle_2.obj", (2, 2)),
    "charred_tree": (FOREST + "forest_tree_dark.obj", (2, 2)),
    "basalt_rock": ("res://assets/maps/humilau_city/lagoon_rock.obj", (2, 2)),
    "fumarole": ("res://assets/maps/humilau_city/lagoon_rock.obj", (1, 1)),
}


# Falaises : hauteur, texture du dessus, bandes de la paroi de bas en haut (texture,
# hauteur), et si les bandes sont étirées (sinon : un pixel par unité, répété). Celles du
# désert viennent de Desert Resort (Noir 2 / Blanc 2 ; les parties grises des plateaux
# repeintes en ocre), celles de la montagne de Victory Road (Noir 2 / Blanc 2, la roche
# rouge repeinte en roche froide), sous la neige des Sinjoh Ruins (HeartGold / SoulSilver).
# Les textures repeintes sont écrites par tools/maps/build_expedition_kits.py.
DESERT = "res://assets/maps/desert_resort/"
DESERT_TEX = DESERT + "Desert Resort Area 2_texture_%s.png"
CELESTIAL = "res://assets/maps/celestial_tower_area_1/"
CELESTIAL_TEX = CELESTIAL + "Celestial Tower Area 1_texture_%s.png"
VICTORY = "res://assets/maps/victory_road/"
VICTORY_TEX = VICTORY + "Victory Road_texture_%s.png"
HUMILAU = "res://assets/maps/humilau_city/"
VOLCANO = "res://assets/maps/volcano/"
CLIFFS = {
    # Corniche basse (gake) : bord des passages.
    "desert_low": (16, DESERT_TEX % "0009", [(DESERT_TEX % "0003", 12), (DESERT_TEX % "0066", 4)]),
    # Grand plateau (ga_s) : au-delà.
    "desert_high": (48, DESERT + "desert_cliff_high_top.png", [(DESERT + "desert_cliff_band_low.png", 16),
                                                               (DESERT_TEX % "0006", 28),
                                                               (DESERT + "desert_cliff_band_rim.png", 4)]),
    # Terrasse basse : pavés de roche froide sur une paroi grise.
    "mountain_low": (16, VICTORY + "mountain_cliff_low_top.png", [(VICTORY + "mountain_cliff_low_wall.png", 16)], False),
    # Sommets : grande paroi de roche grise, coiffée de neige.
    "mountain_high": (48, "res://assets/maps/sinjoh_ruins/grass01gs.png", [(VICTORY + "mountain_cliff_high_wall.png", 48)], False),
    # Grands murs à arcades de la Tour Céleste (chaque arcade montrée en entier), au dessus
    # noir comme les murs des donjons vus d'en haut : le plan se lit d'un coup d'œil.
    "celestial_high": (64, CELESTIAL_TEX % "0004", [(CELESTIAL_TEX % "0009", 64)], True),
    # Volcan (tools/maps/build_expedition_kits.py) : basalte veiné de magma.
    "volcano_low": (16, VOLCANO + "volcano_cliff_low_top.png", [(VOLCANO + "volcano_cliff_low_wall.png", 16)], False),
    "volcano_high": (44, VOLCANO + "volcano_cliff_high_top.png", [(VOLCANO + "volcano_cliff_high_wall.png", 44)], False),
}


def prop(name, weight=1.0, walls=True, scatter=True, **look):
    """Décor : nom (dans PROPS, GRAVES ou MODELS), chance, murs, passages ; `look` pour un
    modèle 3D : tint (r, g, b, part), brightness, scale, footprint, effect ("smoke"),
    sway (plie au vent : amplitude en haut du modèle, ou du sprite en pixels), hideout
    (souche creuse d'où sort la faune : distance du centre à son ouverture, vers l'écran),
    perch (buisson d'où dépasse la faune : hauteur du haut du feuillage)."""
    return (name, weight, walls, scatter, look)


BIOMES = [
    {
        "id": "foret", "name": "Forêt", "type": BUG,
        "description": "Une forêt touffue où grouillent les Pokémon Insecte.", "step_effect": "grass",
        # Sol et herbes de Lostlorn Forest (planche forest_ground.png, voir build_forest_kit.py).
        "sheet": FOREST + "forest_ground.png", "ground": (0, 0), "pattern": (4, 4), "variants": [],
        "path": None, "encounter": (0, 0), "encounter_mesh": FOREST + "forest_tall_grass.obj",
        "decor": [(4, 0), (4, 1), (4, 2), (4, 3)], "decor_density": 0.08,
        # Les arbres plient au vent avec les herbes ; l'ombre de leur feuillage tombe à leur
        # pied, avec des taches de soleil, et des feuilles s'en détachent.
        "props": [prop("forest_tree_light", 3, sway=1.6), prop("forest_tree_dark", 2, sway=1.6),
                  prop("forest_stump", 1, walls=False), prop("hollow_stump", 1, walls=False, hideout=16),
                  prop("fallen_log", 1, walls=False), prop("leaning_log", 1, walls=False)],
        # Rayons de soleil obliques au bord des clairières.
        "wind": 0.7, "canopy": 0.32, "weather": "leaves", "sun_rays": 10,
        # Traces d'herbe foulée, et la faune, hors d'atteinte : Roucool qui traversent le
        # ciel, Chenipan et Aspicot qui sortent la tête des souches, papillons sur les herbes.
        "footprints": True, "footprint_color": (0.16, 0.26, 0.1, 0.32),
        "fauna": ["pidgey", "pidgey", "caterpie", "weedle",
                  "butterfly", "butterfly", "butterfly", "butterfly", "butterfly"],
        "trainers": [("Chasseur d'insectes", "chasseur_insectes", (0, 9)), ("Scout", "gamin", (4, 3)),
                     ("Pique-niqueuse", "fillette", (1, 9))],
    },
    {
        "id": "jungle", "name": "Jungle", "type": GRASS,
        "description": "Une jungle humide, royaume des Pokémon Plante.",
        # Planche jungle_ground.png (voir build_expedition_kits.py) : herbe, chemin de terre
        # aux bords effilochés, mares d'un vert sombre bordées d'eau claire. Hautes herbes
        # de Lostlorn Forest, d'un vert un peu plus profond.
        "sheet": "res://assets/maps/jungle/jungle_ground.png", "ground": (0, 0), "variants": [],
        "path": (1, 0), "path_fringe": [(0, 1), (1, 1), (2, 1), (3, 1)], "encounter": (7, 0),
        "encounter_mesh": FOREST + "forest_tall_grass.obj", "encounter_tint": (0.2, 0.5, 0.26, 0.45), "step_effect": "grass",
        "liquid": (2, 0), "shallow": (3, 0), "pools": 0.06,
        "decor": [(4, 0), (5, 0), (6, 0)], "decor_density": 0.06,
        # Palmiers, arbres et fougères plient au vent (en pixels, en haut du sprite).
        "props": [prop("palm", 3, sway=3), prop("palm_dark", 3, sway=3), prop("tree_bushy", 2, sway=2),
                  prop("tree_speckle", 2, sway=2), prop("tree_teal", 1, sway=2), prop("fern", 1, sway=2),
                  prop("grass_clump", 2, sway=1.5), prop("bush_round", 1, sway=1, perch=15)],
        # Sous-bois humide : ombre du feuillage légère et trouée de lumière (pleine et
        # sombre, elle ressemblait aux mares), quelques rayons de soleil, brume verte
        # seulement sur les mares, gouttes qui tombent dans l'eau, traces dans la boue.
        "wind": 0.8, "canopy": 0.08, "canopy_holes": 0.2, "sun_rays": 5, "weather": "drips",
        "mist": 0.0, "mist_color": (0.62, 0.78, 0.66), "mist_pools": 0.26,
        "footprints": True, "footprint_color": (0.22, 0.15, 0.08, 0.45),
        # Faune, hors d'atteinte : Ptitard qui nagent dans les mares, Papilusion qui volent
        # haut, libellules qui rasent l'eau, Noeunoeuf qui dépassent des buissons.
        "fauna": ["poliwag", "poliwag", "poliwag", "butterfree", "butterfree",
                  "dragonfly", "dragonfly", "dragonfly", "dragonfly", "exeggcute", "exeggcute"],
        "trainers": [("Jardinière", "fleuriste", (1, 7)), ("Ranger", "ouvrier", (4, 3)),
                     ("Ninja", "ecolier", (2, 7))],
    },
    {
        "id": "aquatique", "name": "Lagune", "type": WATER,
        "description": "Une lagune semée d'îlots, idéale pour les Pokémon Eau.",
        # Humilau City (planche lagoon_ground.png, voir build_expedition_kits.py) : îlots de sable
        # reliés par des pontons au milieu de la mer, eau claire le long des rivages ; hautes
        # herbes de Lostlorn Forest sur les îlots.
        "sheet": HUMILAU + "lagoon_ground.png", "ground": (0, 0), "variants": [], "path": None,
        "corridor": (2, 0), "corridor_pattern": (2, 2), "islands": True,
        # Hautes herbes vert olive, comme les herbes des dunes, plutôt que vert forêt.
        "encounter": (0, 0), "encounter_mesh": FOREST + "forest_tall_grass.obj", "step_effect": "grass",
        "encounter_tint": (0.72, 0.76, 0.4, 0.78), "encounter_brightness": 1.2,
        "liquid": (4, 0), "liquid_pattern": (2, 2), "shallow": (6, 0), "shallow_pattern": (2, 2), "walls_liquid": True,
        "decor": [], "decor_density": 0.0,
        "props": [prop("lagoon_palm", 3, walls=False, sway=3.0), prop("lagoon_rock", 1, walls=False)],
        "scatter_density": 0.03,
        # Brise de mer (palmiers et herbes), ombres de nuages, traces dans le sable, et la
        # faune, hors d'atteinte : Goélise qui tournent dans le ciel, Magicarpe qui sautent
        # hors de l'eau, papillons autour des herbes.
        "wind": 1.0, "cloud_shadows": 0.16, "footprints": True,
        "fauna": ["wingull", "wingull", "wingull", "wingull", "magikarp", "magikarp", "magikarp",
                  "butterfly", "butterfly", "butterfly", "butterfly", "butterfly", "butterfly"],
        "trainers": [("Pêcheur", "marin", (1, 2)), ("Nageur", "gamin", (3, 9)), ("Marin", "marin", (4, 2))],
    },
    {
        "id": "volcan", "name": "Volcan", "type": FIRE,
        "description": "Les flancs d'un volcan, où vivent les Pokémon Feu.",
        # Basalte fissuré de magma, chemins de cendre, falaises de basalte veinées de lave
        # (planches de assets/maps/volcano, voir build_expedition_kits.py) ; lave animée.
        # Hautes herbes rouges, d'où s'échappent des braises ; il tombe des cendres.
        "sheet": VOLCANO + "volcano_ground.png", "ground": (0, 0), "pattern": (2, 2), "variants": [],
        "path": (2, 0), "path_pattern": (2, 2), "path_fringe": [(0, 3), (1, 3), (2, 3), (3, 3)], "encounter": (6, 0),
        "encounter_mesh": FOREST + "forest_tall_grass.obj", "encounter_tint": (0.36, 0.16, 0.12, 0.92),
        "encounter_brightness": 0.34,
        "step_effect": "grass", "step_particle": "ember", "weather": "ash", "lava": True,
        # Traces sombres dans la cendre, ombres de la fumée qui glissent au sol, et la faune,
        # hors d'atteinte : Limagma et Colhomard qui émergent de la lave, Pyrax qui plane
        # au-dessus du cœur des coulées.
        "footprints": True, "footprint_color": (0.08, 0.05, 0.06, 0.6), "cloud_shadows": 0.14,
        "fauna": ["slugma", "slugma", "slugma", "magcargo", "volcarona"],
        # Sous la lave : le basalte (la rive irrégulière de la nappe le laisse voir).
        "liquid": (0, 0), "liquid_pattern": (2, 2), "pools": 0.07, "liquid_border": 0.35,
        "cliffs": ["volcano_low", "volcano_high"],
        "decor": [(0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (5, 2), (6, 2), (7, 2)], "decor_density": 0.035,
        # Pics d'obsidienne (glaçons noircis), arbres calcinés, rochers de basalte et
        # fumerolles qui fument.
        "props": [prop("obsidian", 3, walls=False, tint=(0.3, 0.14, 0.42, 1.0), brightness=0.26, scale=0.9),
                  prop("obsidian_big", 1, walls=False, tint=(0.34, 0.12, 0.36, 1.0), brightness=0.24, scale=0.75),
                  prop("charred_tree", 2, walls=False, tint=(0.2, 0.13, 0.1, 1.0), brightness=0.42, scale=0.8),
                  prop("basalt_rock", 2, walls=False, tint=(0.32, 0.22, 0.22, 1.0), brightness=0.42),
                  prop("fumarole", 2, walls=False, tint=(0.36, 0.3, 0.28, 1.0), brightness=0.45, scale=0.55, effect="smoke")],
        "trainers": [("Cracheur de feu", "chef", (5, 8)), ("Motard", "ouvrier", (5, 9)),
                     ("Karatéka", "ouvrier", (1, 5))],
    },
    {
        "id": "desert", "name": "Désert", "type": GROUND,
        "description": "Des dunes brûlantes, terrain des Pokémon Sol.",
        # Sable et falaises de Desert Resort (planche desert_ground.png, voir build_desert_kit.py).
        "sheet": DESERT + "desert_ground.png", "ground": (0, 0), "variants": [(1, 0)], "variant_density": 0.1,
        # Hautes herbes sèches, brunes, qui perdent des feuilles mortes.
        "path": None, "encounter": (2, 0), "encounter_mesh": FOREST + "forest_tall_grass.obj",
        "encounter_tint": (0.86, 0.62, 0.3, 0.85), "encounter_brightness": 1.35, "step_effect": "grass", "step_particle": "dry_leaf",
        "cliffs": ["desert_low", "desert_high"],
        "decor": [], "decor_density": 0.0,
        "props": [prop("boulder_big", 2, walls=False), prop("rock_olive", 1, walls=False),
                  prop("rock_stack_olive", 1, walls=False), prop("stump_dead", 1, walls=False),
                  prop("boulder_light", 1, walls=False)],
        # Soleil écrasant : ombres portées des plateaux, air qui ondule et mirages au loin ;
        # vent de sable (traînées au ras du sol, herbes sèches qui plient, boules d'herbe
        # qui roulent) ; traces de pas que le vent efface. Faune hors d'atteinte : Rapasdepic
        # qui tournoient haut, Taupiqueur qui sortent de trous au sommet des plateaux,
        # Sabelette qui émergent du sable loin du joueur et s'y renfoncent s'il approche.
        "cast_shadows": 0.24, "heat_haze": True, "sand_wind": 0.45, "wind": 0.7,
        "footprints": True, "footprint_color": (0.66, 0.46, 0.24, 0.45),
        "fauna": ["fearow", "fearow", "diglett", "diglett", "diglett", "sandshrew", "sandshrew",
                  "tumbleweed", "tumbleweed", "tumbleweed"],
        "trainers": [("Ruinomane", "collectionneur", (1, 6)), ("Montagnard", "ouvrier", (1, 0)),
                     ("Fermier", "rentier", (6, 0))],
    },
    {
        "id": "montagne", "name": "Montagne", "type": ROCK,
        "description": "Des pentes rocailleuses peuplées de Pokémon Roche.",
        # Victory Road (planche mountain_ground.png, voir build_expedition_kits.py) repeinte en
        # roche froide : pavés gris, chemins de neige tassée ; terrasses grises et sommets enneigés ;
        # grands glaçons et rochers dans les clairières.
        "sheet": VICTORY + "mountain_ground.png", "ground": (0, 0), "pattern": (2, 2), "variants": [],
        "path": (2, 0), "path_pattern": (2, 2), "encounter": (4, 0), "encounter_pattern": (2, 2),
        # Hautes herbes givrées, flocons à chaque pas, et la neige tombe sur toute la zone.
        "encounter_mesh": FOREST + "forest_tall_grass.obj", "encounter_tint": (0.8, 0.9, 1.0, 0.85), "encounter_brightness": 1.9, "step_effect": "grass",
        "step_particle": "snow", "weather": "snow", "ground_snow": 0.72, "cliffs": ["mountain_low", "mountain_high"],
        # Montagne vivante : rafales qui soufflent la neige à l'horizontale et la soulèvent des
        # crêtes, herbes givrées qui plient ; ombres des terrasses, neige qui scintille, brume
        # froide au ras du sol ; cailloux, paquets de neige et gouttes qui tombent des falaises ;
        # traces dans la neige. Faune hors d'atteinte, de type Glace : Cadoizo très haut, Obalie
        # qui roulent sur les terrasses, Sorbébé qui sortent en flottant des fissures des parois.
        "wind": 0.45, "cast_shadows": 0.14, "snow_sparkle": 0.25, "cliff_falls": True, "sand_wind": 0.2,
        "mist": 0.08, "mist_color": (0.66, 0.74, 0.9),
        "footprints": True, "footprint_color": (0.52, 0.62, 0.8, 0.5),
        "fauna": ["delibird", "delibird", "spheal", "spheal", "spheal", "vanillite", "vanillite"],
        "decor": [], "decor_density": 0.0,
        "props": [prop("icicle", 2, walls=False), prop("icicle_small", 2, walls=False),
                  prop("icicle_big", 1, walls=False), prop("boulder_grey", 2, walls=False),
                  prop("boulder_big", 1, walls=False)],
        "trainers": [("Montagnard", "ouvrier", (1, 0)), ("Skieuse", "lyceenne", (4, 11)),
                     ("Karatéka", "gamin", (1, 5))],
    },
    {
        "id": "cimetiere", "name": "Cimetière", "type": GHOST,
        "description": "Un vieux cimetière en ruine, hanté par les Pokémon Spectre.",
        # Tour Céleste (planche cemetery_ground.png, voir build_expedition_kits.py) : salles
        # pavées de blanc reliées par des couloirs droits pavés de gris ; dans chaque salle,
        # les tombes doubles de la tour en rangées de part et d'autre d'une allée, et les
        # dalles ornées des rencontres entre elles ; murets et grands murs à arcades.
        "sheet": CELESTIAL + "cemetery_ground.png", "ground": (0, 0), "pattern": (4, 2), "variants": [],
        "path": None, "corridor": (4, 0), "corridor_pattern": (4, 1),
        "encounter": (8, 0), "encounter_pattern": (2, 2), "halls": True, "prop_rows": True,
        # Hautes herbes violettes, d'où montent des feux follets.
        "encounter_mesh": FOREST + "forest_tall_grass.obj", "encounter_tint": (0.54, 0.36, 0.76, 0.82), "encounter_brightness": 0.95, "step_effect": "grass",
        "step_particle": "wisp",
        # Brume lilas au ras du sol, plus épaisse au fond des salles.
        "mist": 0.5,
        # Cimetière vivant : bougies devant des tombes (flamme qui vacille, halo chaud qui pulse),
        # ombres des grands murs, brume qui respire, feux follets, feuilles mortes qui glissent ;
        # toiles d'araignée, traces de pas sombres. Faune Spectre hors
        # d'atteinte : Fantominus qui traversent les murs en fondu, Feuforêve au-dessus des
        # tombes, Nosferapti qui traversent le haut de l'écran.
        "candles": 0.35, "tomb_details": True, "ground_leaves": True, "mist_breathe": 0.35,
        "cast_shadows": 0.2,
        "footprints": True, "footprint_color": (0.3, 0.24, 0.4, 0.35),
        "fauna": ["gastly", "gastly", "misdreavus", "misdreavus", "zubat", "zubat", "wisp", "wisp", "wisp", "wisp"],
        "cliffs": ["celestial_high"],
        "decor": [], "decor_density": 0.0,
        "props": [prop("celestial_tomb", 1, walls=False)],
        "trainers": [("Médium", "grand_mere", (6, 7)), ("Sage", "grand_pere", (6, 3)),
                     ("Mystimaniac", "collectionneur", (4, 4))],
    },
]

FRONT_SHEET = "res://assets/Trainers - Trainers (Front).png"


def v(t):
    return "Vector2i(%d, %d)" % t if t else "Vector2i(-1, -1)"


def write(biome):
    lines = ['[gd_resource type="Resource" script_class="ExpeditionBiome" format=3]', "",
             '[ext_resource type="Script" path="res://expedition/expedition_biome.gd" id="biome"]',
             '[ext_resource type="Script" path="res://expedition/expedition_prop.gd" id="prop"]']
    if any(name in GRAVES for name, *_ in biome["props"]):
        lines.append('[ext_resource type="Texture2D" path="%s" id="graves"]' % GRAVES_SHEET)
    for name, *_ in biome["props"]:
        if name in MODELS:
            lines.append('[ext_resource type="ArrayMesh" path="%s" id="m_%s"]' % (MODELS[name][0], name))
    if biome.get("sheet"):
        lines.append('[ext_resource type="Texture2D" path="%s" id="sheet"]' % biome["sheet"])
    if biome.get("encounter_mesh"):
        lines.append('[ext_resource type="ArrayMesh" path="%s" id="encounter_mesh"]' % biome["encounter_mesh"])
    cliff_textures = []
    for name in biome.get("cliffs", []):
        height, top, bands = CLIFFS[name][:3]
        for path in [top] + [b[0] for b in bands]:
            if path not in cliff_textures:
                cliff_textures.append(path)
    if cliff_textures:
        lines.append('[ext_resource type="Script" path="res://expedition/cliff_style.gd" id="cliff"]')
    for i, path in enumerate(cliff_textures):
        lines.append('[ext_resource type="Texture2D" path="%s" id="c%d"]' % (path, i))
    lines.append("")
    for name in biome.get("cliffs", []):
        height, top, bands = CLIFFS[name][:3]
        stretch = CLIFFS[name][3] if len(CLIFFS[name]) > 3 else True
        lines += ['[sub_resource type="Resource" id="%s"]' % name, 'script = ExtResource("cliff")',
                  "height = %g" % height, 'top = ExtResource("c%d")' % cliff_textures.index(top),
                  'bands = Array[Texture2D]([%s])' % ", ".join('ExtResource("c%d")' % cliff_textures.index(b[0]) for b in bands),
                  "band_heights = PackedFloat32Array(%s)" % ", ".join("%g" % b[1] for b in bands)]
        if not stretch:
            lines.append("stretch_bands = false")
        lines.append("")
    for i, (name, weight, walls, scatter, look) in enumerate(biome["props"]):
        if name in MODELS:
            region, footprint = (0, 0, 0, 0), look.get("footprint", MODELS[name][1])
        else:
            region, footprint = GRAVES[name] if name in GRAVES else PROPS[name]
        lines += ['[sub_resource type="Resource" id="p%d"]' % i, 'script = ExtResource("prop")',
                  "region = Rect2i(%d, %d, %d, %d)" % region, "footprint = Vector2i(%d, %d)" % footprint,
                  "weight = %g" % weight]
        if name in GRAVES:
            lines.append('sheet = ExtResource("graves")')
        if name in MODELS:
            lines.append('mesh = ExtResource("m_%s")' % name)
        if not walls:
            lines.append("walls = false")
        if not scatter:
            lines.append("scatter = false")
        if "tint" in look:
            lines.append("tint = Color(%g, %g, %g, %g)" % look["tint"])
        if "brightness" in look:
            lines.append("brightness = %g" % look["brightness"])
        if "scale" in look:
            lines.append("model_scale = %g" % look["scale"])
        if "effect" in look:
            lines.append('effect = &"%s"' % look["effect"])
        if "perch" in look:
            lines.append("perch = %g" % look["perch"])
        if "hideout" in look:
            lines.append("hideout = %g" % look["hideout"])
        if "sway" in look:
            lines.append("sway = %g" % look["sway"])
        lines.append("")
    trainers = ", ".join('{"front": Vector2i(%d, %d), "sheet": "%s", "title": "%s"}' % (f[0], f[1], s, t.replace('"', '\\"'))
                         for t, s, f in biome["trainers"])
    lines += ["[resource]", 'script = ExtResource("biome")', 'id = &"%s"' % biome["id"], 'name = "%s"' % biome["name"],
              "type = %d" % biome["type"], 'description = "%s"' % biome["description"],
              "ground = %s" % v(biome["ground"]),
              "ground_pattern = %s" % v(biome.get("pattern", (1, 1))),
              "path_pattern = %s" % v(biome.get("path_pattern", (1, 1))),
              "corridor = %s" % v(biome.get("corridor")),
              "corridor_pattern = %s" % v(biome.get("corridor_pattern", (1, 1))),
              "islands = %s" % ("true" if biome.get("islands") else "false"),
              "halls = %s" % ("true" if biome.get("halls") else "false"),
              "prop_rows = %s" % ("true" if biome.get("prop_rows") else "false"),
              "encounter_pattern = %s" % v(biome.get("encounter_pattern", (1, 1))),
              "liquid_pattern = %s" % v(biome.get("liquid_pattern", (1, 1))),
              "shallow = %s" % v(biome.get("shallow")),
              "shallow_pattern = %s" % v(biome.get("shallow_pattern", (1, 1))),
              "walls_liquid = %s" % ("true" if biome.get("walls_liquid") else "false"),
              "scatter_density = %g" % biome.get("scatter_density", 0.03),
              "ground_variants = Array[Vector2i]([%s])" % ", ".join(v(t) for t in biome["variants"]),
              "variant_density = %g" % biome.get("variant_density", 0.08),
              "path = %s" % v(biome.get("path")), "encounter = %s" % v(biome["encounter"]),
              "path_fringe = Array[Vector2i]([%s])" % ", ".join(v(t) for t in biome.get("path_fringe", [])),
              "liquid = %s" % v(biome.get("liquid")), "pools = %g" % biome.get("pools", 0.0),
              "liquid_border = %g" % biome.get("liquid_border", 0.0),
              "decor = Array[Vector2i]([%s])" % ", ".join(v(t) for t in biome["decor"]),
              "decor_density = %g" % biome["decor_density"],
              'props = Array[ExtResource("prop")]([%s])' % ", ".join('SubResource("p%d")' % i for i in range(len(biome["props"]))),
              "trainers = Array[Dictionary]([%s])" % trainers]
    if biome.get("sheet"):
        lines.append('sheet = ExtResource("sheet")')
    if biome.get("encounter_mesh"):
        lines.append('encounter_mesh = ExtResource("encounter_mesh")')
    if biome.get("step_effect"):
        lines.append('step_effect = &"%s"' % biome["step_effect"])
    if biome.get("encounter_tint"):
        lines.append("encounter_tint = Color(%g, %g, %g, %g)" % biome["encounter_tint"])
    if biome.get("encounter_brightness"):
        lines.append("encounter_brightness = %g" % biome["encounter_brightness"])
    if biome.get("step_particle"):
        lines.append('step_particle = &"%s"' % biome["step_particle"])
    if biome.get("weather"):
        lines.append('weather = &"%s"' % biome["weather"])
    if biome.get("lava"):
        lines.append("lava = true")
    if biome.get("ground_snow"):
        lines.append("ground_snow = %g" % biome["ground_snow"])
    if biome.get("wind"):
        lines.append("wind = %g" % biome["wind"])
    if biome.get("sun_rays"):
        lines.append("sun_rays = %d" % biome["sun_rays"])
    if biome.get("mist"):
        lines.append("mist = %g" % biome["mist"])
    if biome.get("mist_color"):
        lines.append("mist_color = Color(%g, %g, %g, 1)" % biome["mist_color"])
    if biome.get("cast_shadows"):
        lines.append("cast_shadows = %g" % biome["cast_shadows"])
    if biome.get("heat_haze"):
        lines.append("heat_haze = true")
    if biome.get("snow_sparkle"):
        lines.append("snow_sparkle = %g" % biome["snow_sparkle"])
    if biome.get("cliff_falls"):
        lines.append("cliff_falls = true")
    if biome.get("candles"):
        lines.append("candles = %g" % biome["candles"])
    if biome.get("tomb_details"):
        lines.append("tomb_details = true")
    if biome.get("ground_leaves"):
        lines.append("ground_leaves = true")
    if biome.get("mist_breathe"):
        lines.append("mist_breathe = %g" % biome["mist_breathe"])
    if biome.get("sand_wind"):
        lines.append("sand_wind = %g" % biome["sand_wind"])
    if biome.get("mist_pools"):
        lines.append("mist_pools = %g" % biome["mist_pools"])
    if biome.get("canopy"):
        lines.append("canopy = %g" % biome["canopy"])
    if biome.get("canopy_holes"):
        lines.append("canopy_holes = %g" % biome["canopy_holes"])
    if biome.get("cloud_shadows"):
        lines.append("cloud_shadows = %g" % biome["cloud_shadows"])
    if biome.get("footprints"):
        lines.append("footprints = true")
    if biome.get("footprint_color"):
        lines.append("footprint_color = Color(%g, %g, %g, %g)" % biome["footprint_color"])
    if biome.get("fauna"):
        lines.append("fauna = Array[StringName]([%s])" % ", ".join('&"%s"' % f for f in biome["fauna"]))
    if biome.get("cliffs"):
        lines.append('cliffs = Array[ExtResource("cliff")]([%s])' % ", ".join('SubResource("%s")' % n for n in biome["cliffs"]))
    with open(os.path.join(OUT, biome["id"] + ".tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for b in BIOMES:
        write(b)
    print("%d zones écrites dans data/expeditions" % len(BIOMES))
