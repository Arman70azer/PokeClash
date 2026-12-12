class_name ExpeditionBiome
extends Resource
## Une zone d'expédition (Forêt, Désert…) : ses Pokémon, ses tuiles, ses décors et ses
## dresseurs. ZoneGenerator s'en sert pour tirer une carte au hasard. Un fichier .tres par
## zone dans data/expeditions. Les tuiles sont des cases de 16 × 16 du tileset
## assets/tilesets/tileset_wide.png (colonne, rangée).

const NONE := Vector2i(-1, -1)

@export var id: StringName
@export var name := ""
## Types des Pokémon sauvages et des dresseurs de la zone (un Pokémon compte s'il a l'un
## d'eux). Jamais affichés : le joueur découvre la zone sur place. Voir WildPokemon.species_for.
@export var types: Array[PokemonType.Type] = []
## Espèces ajoutées pour leur lore (Cacturne au désert), quel que soit leur type.
@export var extra_species: Array[StringName] = []
## Espèces des bons types qui ne collent pas au lieu (Porygon en forêt).
@export var excluded_species: Array[StringName] = []
## Couleur de la ligne de la zone chez le gardien (celle de son décor).
@export var color := Color.WHITE
## Phrase du gardien quand on choisit cette zone.
@export var description := ""

@export_group("Sol")
## Image des tuiles du sol, des chemins, des herbes et des détails (vide : le tileset).
@export var sheet: Texture2D
## Tuile de base, et quelques variantes mêlées au hasard.
@export var ground := Vector2i.ZERO
## Le sol de base est un motif de plusieurs tuiles (à partir de `ground`) répété sur la
## zone, comme la texture d'herbe des cartes 3D. De même pour les chemins, les couloirs,
## les rencontres et le liquide.
@export var ground_pattern := Vector2i.ONE
@export var ground_variants: Array[Vector2i] = []
@export_range(0.0, 1.0) var variant_density := 0.08
## Chemins qui relient l'entrée aux dresseurs (NONE : pas de chemin dessiné).
@export var path := NONE
@export var path_pattern := Vector2i.ONE
## Bords des chemins (tuiles à fond transparent, chemin en haut, à droite, en bas, à
## gauche) : posés sur le sol qui borde un chemin, pour une transition irrégulière (vide :
## bord net).
@export var path_fringe: Array[Vector2i] = []
## Sol des couloirs du labyrinthe, hors des clairières (NONE : le sol de base). Pour une
## lagune : des pontons entre des îlots.
@export var corridor := NONE
@export var corridor_pattern := Vector2i.ONE
## Clairières en îlots : les rencontres et les décors isolés n'y sont qu'en clairière.
@export var islands := false
## Plan bâti plutôt qu'organique (crypte, tour) : salles rectangulaires reliées par des
## couloirs droits, les rencontres dans les salles seulement.
@export var halls := false
## Hautes herbes (ou équivalent) : on y rencontre les Pokémon sauvages.
@export var encounter := Vector2i.ZERO
@export var encounter_pattern := Vector2i.ONE
## Hautes herbes en 3D, une par case (à la place de la tuile `encounter`).
@export var encounter_mesh: Mesh
## Teinte des hautes herbes en 3D (rouge au volcan, violet au cimetière…) : la couleur, et
## dans l'alpha la part de recoloration (0 : l'herbe telle quelle).
@export var encounter_tint := Color(1, 1, 1, 0)
## Luminosité des hautes herbes (1 : telle quelle ; plus : givre, herbe sèche).
@export var encounter_brightness := 1.0
## Animation d'un pas dans les rencontres : &"grass" (les herbes bougent et cachent les
## pieds), &"sand" (nuage de sable), ou vide.
@export var step_effect: StringName
## Particules d'un pas dans les herbes : &"leaf" (feuilles), &"dry_leaf" (feuilles
## sèches), &"ember" (braises), &"snow" (flocons), &"wisp" (feux follets).
@export var step_particle := &"leaf"
## Temps qu'il fait sur toute la zone : &"snow" (neige qui tombe), &"ash" (cendres qui
## tombent), &"leaves" (feuilles qui tombent des arbres en voletant), &"drips" (gouttes
## qui tombent du feuillage dans les mares), ou vide.
@export var weather: StringName
## Le liquide est de la lave animée (courants, croûte, bulles) qui éclaire le sol et les
## parois alentour ; les fissures de magma des textures pulsent ; des braises s'en élèvent.
@export var lava := false
## Part du sol couverte de plaques de neige (0 : aucune).
@export_range(0.0, 1.0) var ground_snow := 0.0
## Vent : force du balancement des hautes herbes et des décors qui plient
## (ExpeditionProp.sway), par rafales qui traversent la zone (0 : aucun).
@export_range(0.0, 4.0) var wind := 0.0
## Ombres de nuages qui glissent sur le sol et l'eau : de combien elles assombrissent
## (0 : aucune).
@export_range(0.0, 0.5) var cloud_shadows := 0.0
## Sous-bois : l'ombre du feuillage tombe sur le sol au pied des arbres (les murs), avec
## des taches de soleil ; de combien elle assombrit (0 : aucune).
@export_range(0.0, 0.5) var canopy := 0.0
## Part de cette ombre percée de petites trouées de lumière (0 : ombre pleine).
@export_range(0.0, 1.0) var canopy_holes := 0.0
## Rayons de soleil obliques qui traversent le feuillage et éclairent le sol des
## clairières, près des arbres : combien au plus (0 : aucun).
@export_range(0, 32) var sun_rays := 0
## Brume au ras du sol, en écharpes qui dérivent, plus épaisse au loin : sa densité
## (0 : aucune).
@export_range(0.0, 1.0) var mist := 0.0
## Couleur de la brume, et combien elle s'épaissit au-dessus des mares et sur leurs rives
## (0 : partout pareille).
@export var mist_color := Color(0.6, 0.56, 0.84)
@export_range(0.0, 1.0) var mist_pools := 0.0
## Ombres portées des falaises sur le sol (soleil haut, en haut à gauche) : de combien
## elles assombrissent (0 : aucune).
@export_range(0.0, 0.5) var cast_shadows := 0.0
## Air surchauffé : au loin, l'image ondule et des mirages miroitent sur le sol.
@export var heat_haze := false
## Neige qui scintille au soleil : part des pixels de neige qui brillent un instant.
@export_range(0.0, 1.0) var snow_sparkle := 0.0
## Chutes depuis le haut des falaises, près de la caméra : cailloux, paquets de neige,
## gouttes des glaçons ; et, dans les rafales, la neige soufflée des crêtes.
@export var cliff_falls := false
## Cimetière : part des tombes devant lesquelles brûle une bougie (flamme qui vacille, halo
## qui pulse au sol).
@export_range(0.0, 1.0) var candles := 0.0
## Toiles d'araignée au bout des murs.
@export var tomb_details := false
## Feuilles mortes qui glissent au sol, près de la caméra.
@export var ground_leaves := false
## La brume « respire » : elle s'épaissit et s'éclaircit lentement, par endroits.
@export_range(0.0, 1.0) var mist_breathe := 0.0
## Traînées de sable qui filent au ras du sol avec le vent : part du sol couverte (0 :
## aucune).
@export_range(0.0, 1.0) var sand_wind := 0.0
## Traces de pas dans le sable ou la cendre (hors des pontons et des herbes), effacées par
## les vagues près de l'eau et estompées ailleurs ; leur couleur (alpha : opacité).
@export var footprints := false
@export var footprint_color := Color(0.45, 0.33, 0.22, 0.4)
## Faune d'ambiance, hors d'atteinte (voir AmbientFauna) : &"wingull", &"magikarp",
## &"butterfly", &"slugma", &"magcargo", &"volcarona", &"pidgey", &"caterpie", &"weedle",
## &"poliwag", &"butterfree", &"dragonfly", &"exeggcute", &"fearow", &"diglett",
## &"sandshrew", &"tumbleweed".
@export var fauna: Array[StringName] = []
## Eau, lave… : infranchissable (NONE : aucun).
@export var liquid := NONE
@export var liquid_pattern := Vector2i.ONE
## Liquide qui borde la terre (eau peu profonde du lagon ; NONE : le liquide).
@export var shallow := NONE
@export var shallow_pattern := Vector2i.ONE
## Tous les murs sont du liquide (une mer autour des passages), sans décor.
@export var walls_liquid := false
## Part des passages transformée en mares, et des bords transformés en étendue liquide.
@export_range(0.0, 0.4) var pools := 0.0
@export_range(0.0, 1.0) var liquid_border := 0.0
## Petits détails à plat (fleurs, cailloux), tuiles à fond transparent.
@export var decor: Array[Vector2i] = []
@export_range(0.0, 0.3) var decor_density := 0.04

@export_group("Décors")
@export var props: Array[ExpeditionProp] = []
## Murs en falaises (plateaux) plutôt qu'en décors : la première, basse, borde les
## passages (elle ne cache pas ce qui est derrière) ; la seconde, haute, est au-delà de
## `cliff_clearance` rangées d'un passage.
@export var cliffs: Array[CliffStyle] = []
@export var cliff_clearance := 3
## Décors isolés posés dans les passages (part des cases libres).
@export_range(0.0, 0.2) var scatter_density := 0.03
## Décors isolés rangés en rangées dans chaque salle, de part et d'autre d'une allée
## centrale (les tombes d'un cimetière), au lieu d'être éparpillés.
@export var prop_rows := false

@export_group("Rencontres")
## Chance de rencontre à chaque pas dans les hautes herbes.
@export_range(0.0, 1.0) var encounter_rate := 0.12
## Dresseurs possibles : {"title": "Pêcheur", "sheet": "marin", "front": Vector2i(1, 2)},
## où « sheet » est un personnage de data/characters et « front » la case (rangée,
## colonne) de son sprite de combat dans « Trainers - Trainers (Front).png ».
@export var trainers: Array[Dictionary] = []


func props_for(walls: bool) -> Array[ExpeditionProp]:
	var found: Array[ExpeditionProp] = []
	for prop in props:
		if (walls and prop.walls) or (not walls and prop.scatter):
			found.append(prop)
	return found
