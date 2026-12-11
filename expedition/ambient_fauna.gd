class_name AmbientFauna
extends Node3D
## Faune d'ambiance d'une zone d'expédition (voir ExpeditionBiome.fauna) : des Pokémon
## (leur icône de menu) hors d'atteinte, dans le ciel, dans l'eau ou dans la lave, et des
## papillons qui vivent leur vie, chacun à sa façon, avec son ombre au sol. Purement
## décorative : on ne les rencontre pas et ils ne bloquent rien ; chaque ordinateur les
## anime de son côté. Sur la lave, des bulles crèvent aussi de temps en temps en projetant
## des gouttes incandescentes ; en forêt (ExpeditionBiome.weather &"leaves"), des feuilles
## se détachent des arbres et tombent en voletant ; dans la jungle (&"drips"), des
## gouttes tombent du feuillage dans les mares.
##
## - wingull : tourne dans le ciel en larges cercles, et change de coin de temps en temps ;
##   son ombre glisse au sol, loin en dessous.
## - magikarp : saute hors de l'eau, en arc, avec une gerbe d'éclaboussures au départ et à
##   l'arrivée, puis replonge et réapparaît ailleurs.
## - butterfly : volette autour des hautes herbes en battant des ailes.
## - slugma, magcargo : émergent lentement de la lave, entourés d'un bourrelet de lave en
##   fusion qui ondule, se laissent porter par le courant (à la vitesse des plaques de
##   croûte) en s'enfonçant et ressortant doucement, puis s'y enfoncent et réapparaissent
##   ailleurs.
## - volcarona : plane au-dessus du cœur des coulées, loin des rives, en semant des braises.
## - pidgey : traverse le ciel d'un bord à l'autre de la zone, en alternant battements
##   d'ailes et vol plané ; son ombre glisse au sol.
## - caterpie, weedle : sortent de l'ombre d'une souche creuse (ExpeditionProp.hideout),
##   regardent autour d'eux et y reculent ; ou descendent d'un arbre au bout d'un fil de
##   soie, s'y balancent, puis remontent.
## - poliwag : remonte à la surface d'une mare, nage en laissant des rides, puis replonge.
## - butterfree : plane haut au-dessus de la jungle en battant des ailes.
## - dragonfly : libellule qui fait du surplace au-dessus de l'eau et de la rive, file d'un
##   trait et touche parfois l'eau.
## - exeggcute : se dresse derrière un buisson (ExpeditionProp.perch) jusqu'à en dépasser,
##   regarde autour de lui et se cache.

const SPRITE_SHADER := preload("res://shaders/pixel_sprite.gdshader")
const SHADOW_SHADER := preload("res://shaders/pixel_sprite_shadow.gdshader")
const TILE := GameConfig.TILE
## Au-dessus du sol (et de la nappe d'eau) : l'ombre et le sprite.
const SHADOW_LIFT := 0.8
const SPRITE_LIFT := 2.0
## Papillon : deux images (ailes ouvertes, ailes levées) de 11 × 7 pixels. o : contour,
## c : aile, b : corps.
const BUTTERFLY := [
	[".ooo...ooo.", "occco.occco", "occccbcccco", ".occcbccco.", "..occbcco..", ".occo.occo.", ".oo.....oo."],
	["....o.o....", "....oco....", "....cbc....", "....cbc....", "....obo....", ".....b.....", "..........."],
]
const BUTTERFLY_SIZE := Vector2i(11, 7)
const BUTTERFLY_COLORS := [Color(0.96, 0.96, 0.92), Color(0.98, 0.9, 0.55), Color(0.72, 0.86, 0.98)]
## Éclaboussures : couleurs des gouttes et du rond, dans l'eau et dans la lave.
const WATER_DROPS := [Color(0.9, 0.97, 1.0), Color(0.9, 0.97, 1.0)]
const WATER_RING := Color(0.85, 0.95, 1.0)
const LAVA_DROPS := [Color(1.0, 0.66, 0.24), Color(0.92, 0.32, 0.08)]
const LAVA_RING := Color(0.86, 0.36, 0.1)
## Bulles de lave qui crèvent : intervalle entre deux, en secondes.
const LAVA_BURSTS := Vector2(0.8, 2.5)
## Courant de la lave, en unités par seconde : celui des plaques de croûte (voir
## shaders/lava.gdshader : vitesse 0,6 × (1,6 ; 0,7)).
const LAVA_FLOW := Vector3(0.96, 0.0, 0.42)
## Émergence (Limagma) : durée de la montée et de la descente, en secondes.
const RISE_TIME := 2.2
const SINK_TIME := 2.6
## Bourrelet de lave autour d'un animal qui en sort : couleurs (bord, lave, reflet).
const COLLAR := [Color(0.5, 0.12, 0.04), Color(0.82, 0.32, 0.07), Color(0.98, 0.6, 0.18)]
## Roucool : altitude et vitesse (unités par seconde), et de combien il dépasse la zone
## avant de faire demi-tour hors de vue.
const PIDGEY_ALTITUDE := 58.0
const PIDGEY_SPEED := 46.0
const PIDGEY_MARGIN := 80.0
## Fil de soie (Chenipan, Aspicot) : hauteur où il s'accroche sous le feuillage, et
## jusqu'où l'animal descend ; durées de la descente et de la remontée.
const THREAD_TOP := 42.0
const THREAD_LOW := 14.0
const THREAD_TIME := 2.6
const THREAD_COLOR := Color(0.92, 0.94, 0.9, 0.85)
## Souche creuse : durées de la sortie et du retour, de combien l'animal avance hors de
## l'ombre, et la couleur qu'il prend au fond de la souche.
const PEEK_TIME := 1.4
const PEEK_CRAWL := 8.0
const PEEK_DARK := Color(0.2, 0.22, 0.16)
## Jungle. Ptitard : part du corps qui dépasse de l'eau, vitesse de nage, intervalle entre
## deux rides de sillage, temps de montée et de plongée.
const POLIWAG_REVEAL := 0.55
const POLIWAG_SPEED := 7.0
const POLIWAG_WAKE := 0.7
const POLIWAG_DIVE := 0.8
## Papilusion : altitude, vitesse.
const BUTTERFREE_ALTITUDE := 44.0
const BUTTERFREE_SPEED := 14.0
## Libellule : 9 × 3 pixels, deux images (ailes, battement) ; o : aile, b : corps,
## h : tête. Altitude au-dessus de l'eau, vitesse de ses élans.
const DRAGONFLY := [[".oo.oo...", "bbbbbbbbh", ".oo.oo..."], ["..o..o...", "bbbbbbbbh", "..o..o..."]]
const DRAGONFLY_SIZE := Vector2i(9, 3)
const DRAGONFLY_COLORS := [Color(0.2, 0.58, 0.66), Color(0.78, 0.26, 0.2), Color(0.36, 0.62, 0.24)]
const DRAGONFLY_ALTITUDE := 7.0
const DRAGONFLY_SPEED := 90.0
## Noeunoeuf : durée de la sortie et du retour derrière le buisson.
const PERCH_TIME := 1.1
## Gouttes qui tombent du feuillage dans les mares : intervalle, hauteur de chute.
const DRIP_EVERY := Vector2(0.15, 0.55)
const DRIP_HEIGHT := 36.0
## Feuilles qui tombent : intervalle entre deux, vitesse de chute, combien au plus à la
## fois, et leurs couleurs (clair, foncé).
const LEAF_EVERY := Vector2(0.25, 0.7)
const LEAF_FALL := 9.0
const MAX_LEAVES := 24
## Les feuilles ne tombent que des arbres proches du point que regarde la caméra.
const LEAF_VIEW := 240.0
const LEAF_COLORS := [[Color8(208, 240, 136), Color8(128, 184, 80)], [Color8(184, 232, 112), Color8(104, 160, 72)],
	[Color8(240, 224, 120), Color8(184, 144, 56)]]

## Désert (Rapasdepic : voir SOAR_ALTITUDE).
## Taupiqueur : durées de la sortie et du retour (vifs), couleur du trou.
const DIGLETT_RISE := 0.35
const DIGLETT_SINK := 0.25
const HOLE_COLORS := [Color(0.24, 0.15, 0.1), Color(0.42, 0.28, 0.18)]
## De combien (en pixels) Taupiqueur et Sabelette restent enfoncés dans leur trou.
const SINK_DEPTH := {&"diglett": 3.0, &"sandshrew": 2.0}
## Sabelette : petit monticule de sable remué autour de lui.
const MOUND_COLORS := [Color(0.7, 0.5, 0.28), Color(0.86, 0.68, 0.42)]
## Sabelette : durées de la sortie et du retour, et à quelle distance (en cases) du point
## que regarde la caméra il reste ; il se renfonce si on approche plus près.
const SANDSHREW_RISE := 0.7
const SANDSHREW_SINK := 0.5
const SANDSHREW_FAR := 7.0
const SANDSHREW_SHY := 5.0
## Poussière soulevée : couleurs des grains.
const DUST_COLORS := [Color(0.94, 0.82, 0.56), Color(0.78, 0.6, 0.36)]
## Boule d'herbe : 9 × 9 pixels (o : brindille), quatre images (elle tourne d'un quart),
## vitesse au vent, hauteur des rebonds, et à quelle distance (en cases) du point que
## regarde la caméra elle peut apparaître ou disparaître sans qu'on la voie.
const TUMBLEWEED := ["..o.oo...", ".oo.o.oo.", "o..ooo..o", "oo.o.o.oo", "o.oo.oo.o", ".o.o.o.o.", "o..ooo..o", ".oo.o.oo.", "...oo.o.."]
const TUMBLEWEED_COLORS := [Color8(176, 128, 72), Color8(120, 84, 48)]
const TUMBLEWEED_SPEED := 34.0
const TUMBLEWEED_BOUNCE := 5.0
const TUMBLEWEED_UNSEEN := 11.0

## Montagne. Rapaces : altitude de leurs cercles, selon l'espèce.
const SOAR_ALTITUDE := {&"fearow": 76.0, &"delibird": 72.0}
## Obalie : vitesse quand il roule, et à quelle distance (en cases) du point que regarde
## la caméra il peut apparaître ou disparaître.
const SPHEAL_SPEED := 22.0
const SPHEAL_UNSEEN := 9.0
## Sorbébé : durée des fondus (apparition, départ), glissement de côté pendant ce temps
## (unités), vitesse de sa boucle.
const VANILLITE_FADE := 0.9
const VANILLITE_SLIDE := 14.0
const VANILLITE_LOOP := 0.8
## Fissures (o : fond, x : bord) sur les parois d'au moins CREVICE_MIN_HEIGHT, espacées
## d'au moins CREVICE_SPACING cases, dessinées CREVICE_OUT unités devant la paroi.
const CREVICE := [".x..", ".ox.", "xoo.", ".oox", "..ox", ".xo.", "xoo.", ".ox.", "..x."]
const CREVICE_COLORS := [Color(0.2, 0.22, 0.32), Color(0.42, 0.46, 0.56)]
const CREVICE_MIN_HEIGHT := 40.0
const CREVICE_SPACING := 4
const CREVICE_OUT := 4.0
## Rafales de neige : tous les combien (secondes), et sur quelle distance de part et d'autre
## du point que regarde la caméra la neige file.
const GUST_EVERY := Vector2(9.0, 20.0)
const GUST_REACH := 240.0
## Chutes du haut des falaises : tous les combien (secondes), gravité, couleurs.
const FALL_EVERY := Vector2(3.0, 7.0)
const FALL_GRAVITY := 260.0
const SNOW_COLORS := [Color(0.94, 0.97, 1.0), Color(0.66, 0.78, 1.0)]
const PEBBLE_COLORS := [Color(0.55, 0.56, 0.6), Color(0.36, 0.37, 0.43)]
const DRIP_COLOR := Color(0.7, 0.86, 1.0)

## Cimetière. Fantominus : longueur et durée de son passage le long d'un mur, altitude.
const GASTLY_PATH := 72.0
const GASTLY_TIME := Vector2(6.0, 9.0)
const GASTLY_ALTITUDE := 26.0
## Feuforêve : altitude au-dessus des tombes ; durée des fondus des spectres.
const MISDREAVUS_ALTITUDE := 22.0
const GHOST_FADE := 1.0
## Feux follets : deux images (a : bord, b : flamme, c : cœur), bleus (lisibles sur les
## herbes violettes), vitesse, altitude.
const WISP := [["..a..", ".aba.", "abbba", "abcba", ".aba.", "..a.."], [".a...", ".ab..", "abba.", "abcba", ".aba.", "..a.."]]
const WISP_SIZE := Vector2i(5, 6)
const WISP_COLORS := [Color(0.32, 0.46, 0.94), Color(0.62, 0.8, 1.0), Color(0.96, 1.0, 1.0)]
const WISP_SPEED := 6.0
const WISP_ALTITUDE := 13.0
## Cases cachées derrière un grand mur, vu de la caméra.
const WALL_SHADE_CELLS := 4
## Bougie : deux images (la flamme penche), couleurs (a : flamme, b : cœur, c : cire,
## d : cire dans l'ombre), halo au sol (taille, couleur ajoutée au sol).
const CANDLE := [[".a.", "aba", ".b.", "ccc", "ccd", "ccd", "ccd", "ddd"], ["..a", ".ab", ".b.", "ccc", "ccd", "ccd", "ccd", "ddd"]]
const CANDLE_COLORS := [Color(1.0, 0.6, 0.2), Color(1.0, 0.94, 0.6), Color(0.92, 0.9, 0.84), Color(0.68, 0.64, 0.72)]
const CANDLE_GLOW_SIZE := Vector2i(40, 26)
const CANDLE_GLOW := Color(0.34, 0.21, 0.13)
## Toile d'araignée dans le coin haut gauche d'un bout de mur.
const COBWEB := ["aaaaaaaa", "aa.a..a.", "a.a..a..", "aa.aa...", "a..a....", "a.a.....", "aa......", "a......."]
const COBWEB_COLOR := Color(0.82, 0.82, 0.9)
## Feuilles mortes au sol : tous les combien (secondes), couleurs.
const GROUND_LEAF_EVERY := Vector2(2.5, 6.0)
const GROUND_LEAF_COLORS := [[Color8(176, 124, 80), Color8(116, 76, 52)], [Color8(156, 104, 72), Color8(100, 64, 48)]]

var _layout: ZoneLayout
var _ground := 0.0
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _critters: Array[Critter] = []
## Cases (locales) : sable libre, plages (sable au bord de l'eau), eau à quelques cases
## de la côte, hautes herbes.
var _sand := {}
var _sand_list: Array[Vector2i] = []
var _beach: Array[Vector2i] = []
var _water: Array[Vector2i] = []
var _grass: Array[Vector2i] = []
## Cœur des coulées : les cases les plus loin des rives.
var _core: Array[Vector2i] = []
## Forêt : ouvertures des souches creuses (au sol) et pied, côté écran, des arbres qui
## bordent les clairières ; cachettes occupées.
var _hideouts: Array[Vector3] = []
var _trees: Array[Vector3] = []
## Jungle : pied des buissons d'où dépassent les Noeunoeuf (y : haut du feuillage).
var _perches: Array[Vector3] = []
var _drip_timer := 0.3
var _busy := {}
var _burst_timer := 1.0
var _leaf_timer := 0.5
var _leaves := 0
## Désert : hauteur du dessus de chaque case de falaise (case locale -> unités), donnée par
## la zone, et les dessus de plateaux où creusent les Taupiqueur.
var cliff_heights := {}
var _tops: Array[Vector3] = []
var _top_cells := {}  # case locale -> dessus du plateau (monde)
var _rims: Array[Vector3] = []
var _crevices: Array[Vector3] = []
var _gust_timer := 3.0
var _fall_timer := 1.0
var _tombs: Array[Vector3] = []
var _candles: Array = []  # [bougie, matériau du halo, phase]
var _ground_leaf_timer := 1.0
static var _wisps: Texture2D
static var _butterflies := {}  # couleur -> texture


## Un animal : ses nœuds (racine au sol, sprite, ombre) et son état.
class Critter:
	var kind: StringName
	var root: Node3D
	var sprite: MeshInstance3D
	var material: ShaderMaterial
	var shadow: MeshInstance3D
	var region := Rect2()
	var sheet_size := Vector2.ONE
	var quad: QuadMesh
	## Pixels vides sous les pieds de l'icône, et part de l'animal hors de la lave (1 :
	## en entier ; on ne voit que le haut de l'image).
	var feet := 0.0
	var reveal := 1.0
	var base_altitude := 0.0
	## Bourrelet de lave (Limagma) et l'instant où l'animal est sorti.
	var collar: MeshInstance3D
	var collar_material: ShaderMaterial
	var since := 0.0
	var home := Vector3.ZERO
	var target := Vector3.ZERO
	var center := Vector3.ZERO
	var radius := 0.0
	var angle := 0.0
	var speed := 0.0
	var altitude := 0.0
	var state := &"idle"
	var timer := 0.0
	var phase := 0.0
	var direction := 1.0
	var flipped := false
	## Balancement au bout du fil (pixels, de côté), le fil lui-même, et la cachette
	## occupée (souche ou arbre).
	var swing := 0.0
	var thread: MeshInstance3D
	var thread_quad: QuadMesh
	var spot: Variant
	var from_above := false


## Peuple la zone d'après `layout.biome.fauna`.
func setup(layout: ZoneLayout, ground_height: float) -> void:
	_layout = layout
	_ground = ground_height
	_rng.seed = hash([layout.origin, layout.size, layout.biome.fauna])
	_find_places()
	_add_crevices()
	if layout.biome.candles > 0.0 or layout.biome.tomb_details:
		_add_tomb_details()
	for kind in layout.biome.fauna:
		var critter := _spawn(kind)
		if critter != null:
			_critters.append(critter)


func critter_count() -> int:
	return _critters.size()


func _process(delta: float) -> void:
	_time += delta
	if _layout.biome.weather == &"leaves" and not _trees.is_empty():
		_leaf_timer -= delta
		if _leaf_timer <= 0.0:
			_leaf_timer = _rng.randf_range(LEAF_EVERY.x, LEAF_EVERY.y)
			if _leaves < MAX_LEAVES:
				_falling_leaf()
	if _layout.biome.weather == &"drips" and not _layout.liquid.is_empty():
		_drip_timer -= delta
		if _drip_timer <= 0.0:
			_drip_timer = _rng.randf_range(DRIP_EVERY.x, DRIP_EVERY.y)
			_drip()
	if _layout.biome.lava and not _water.is_empty():
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = _rng.randf_range(LAVA_BURSTS.x, LAVA_BURSTS.y)
			_splash(_center(_pick(_water)) + Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5)), true)
	if not _candles.is_empty():
		_flicker_candles()
	if _layout.biome.ground_leaves:
		_ground_leaf_timer -= delta
		if _ground_leaf_timer <= 0.0:
			_ground_leaf_timer = _rng.randf_range(GROUND_LEAF_EVERY.x, GROUND_LEAF_EVERY.y)
			_ground_leaf()
	if _layout.biome.cliff_falls:
		_fall_timer -= delta
		if _fall_timer <= 0.0:
			_fall_timer = _rng.randf_range(FALL_EVERY.x, FALL_EVERY.y)
			_cliff_fall()
		if _layout.biome.weather == &"snow" and _layout.biome.wind > 0.0:
			_gust_timer -= delta
			if _gust_timer <= 0.0:
				_gust_timer = _rng.randf_range(GUST_EVERY.x, GUST_EVERY.y)
				_gust()
	for critter in _critters:
		match critter.kind:
			&"wingull":
				_fly(critter, delta)
			&"slugma", &"magcargo":
				_emerge(critter, delta)
			&"volcarona":
				_hover(critter, delta)
			&"magikarp":
				_leap(critter, delta)
			&"butterfly":
				_flutter(critter, delta)
			&"pidgey", &"zubat":
				_cross(critter, delta)
			&"gastly":
				_haunt(critter, delta)
			&"misdreavus":
				_hover_tomb(critter, delta)
			&"wisp":
				_wander_wisp(critter, delta)
			&"caterpie", &"weedle":
				_peek(critter, delta)
			&"poliwag":
				_swim(critter, delta)
			&"butterfree":
				_glide(critter, delta)
			&"dragonfly":
				_dart(critter, delta)
			&"exeggcute":
				_bob(critter, delta)
			&"fearow", &"delibird":
				_fly(critter, delta)
			&"spheal":
				_tumble(critter, delta)
			&"vanillite":
				_float_out(critter, delta)
			&"diglett":
				_dig(critter, delta)
			&"sandshrew":
				_burrow(critter, delta)
			&"tumbleweed":
				_roll(critter, delta)
		_place(critter)


# --- Lieux ----------------------------------------------------------------------------------

func _find_places() -> void:
	var taken := {_layout.entry: true}
	for trainer in _layout.trainers:
		taken[trainer["cell"]] = true
	for cell: Vector2i in _layout.walkable:
		if _layout.docks.has(cell) or _layout.encounter.has(cell) or _layout.is_exit_lane(cell) or taken.has(cell):
			continue
		_sand[cell] = true
	_sand_list.assign(_sand.keys())
	_sand_list.sort()
	for cell: Vector2i in _sand_list:
		for dir in ZoneGenerator.DIRS:
			if _layout.liquid.has(cell + dir):
				_beach.append(cell)
				break
	# Eau à 2 à 4 cases de la terre : assez au large, mais près des îles (visible).
	var distance := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in _layout.liquid:
		for dir in ZoneGenerator.DIRS:
			if _layout.walkable.has(cell + dir):
				distance[cell] = 1
				queue.append(cell)
				break
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for dir in ZoneGenerator.DIRS:
			var next: Vector2i = cell + dir
			if _layout.liquid.has(next) and not distance.has(next) and not _layout.docks.has(next):
				distance[next] = distance[cell] + 1
				queue.append(next)
	var deepest := 0
	for cell: Vector2i in distance:
		deepest = maxi(deepest, distance[cell])
		if distance[cell] >= 2 and distance[cell] <= 4:
			_water.append(cell)
	for cell: Vector2i in distance:
		if distance[cell] >= maxi(1, deepest - 1):
			_core.append(cell)
	_core.sort()
	# Rivières étroites : toute la lave (ou l'eau) près de la rive fait l'affaire.
	if _water.is_empty():
		_water.assign(distance.keys())
	_grass.assign(_layout.encounter.keys())
	_find_trees()
	_find_tops()
	_find_rims()
	_find_tombs()
	_beach.sort()
	_water.sort()
	_grass.sort()


## Forêt : les souches creuses, et les arbres (décors qui plient au vent) dont le pied
## donne, côté écran, sur une case libre ; jungle : les buissons perchoirs.
func _find_trees() -> void:
	for entry in _layout.props:
		var prop: ExpeditionProp = entry["prop"]
		var cell: Vector2i = entry["cell"]
		var world := _layout.to_world(cell)
		if prop.perch > 0.0:
			# Buisson (sprite) : son pied est au bas de son emprise ; on ne garde que ceux
			# qu'on voit de face, au bord d'une case libre.
			for dx in prop.footprint.x:
				var front := cell + Vector2i(dx, prop.footprint.y)
				if _layout.walkable.has(front) and not _layout.is_exit_lane(front):
					_perches.append(Vector3((world.x + prop.footprint.x / 2.0) * TILE, _ground + prop.perch,
						(world.y + prop.footprint.y) * TILE - 3.0))
					break
		if prop.mesh == null:
			continue
		var center := Vector3((world.x + prop.footprint.x / 2.0) * TILE, _ground, (world.y + prop.footprint.y / 2.0) * TILE)
		if prop.hideout > 0.0:
			_hideouts.append(center + Vector3(0, 0, prop.hideout))
		elif prop.sway > 0.0:
			for dx in prop.footprint.x:
				var front := cell + Vector2i(dx, prop.footprint.y)
				if _layout.walkable.has(front) and not _layout.is_exit_lane(front):
					_trees.append(Vector3(center.x, _ground, (world.y + prop.footprint.y) * TILE - 4.0))
					break


## Centre d'une case locale, dans le monde, au niveau du sol.
func _center(local: Vector2i) -> Vector3:
	var cell := _layout.to_world(local)
	return Vector3((cell.x + 0.5) * TILE, _ground, (cell.y + 0.5) * TILE)


func _pick(cells: Array[Vector2i]) -> Variant:
	return null if cells.is_empty() else cells[_rng.randi_range(0, cells.size() - 1)]


# --- Création -------------------------------------------------------------------------------

func _spawn(kind: StringName) -> Critter:
	var critter := Critter.new()
	critter.kind = kind
	var start: Variant
	match kind:
		&"wingull":
			start = _pick(_beach) if not _beach.is_empty() else _pick(_water)
		&"magikarp", &"slugma", &"magcargo":
			start = _pick(_water)
		&"volcarona":
			start = _pick(_core)
		&"pidgey", &"caterpie", &"weedle", &"exeggcute":
			start = _pick(_sand_list) if not _sand_list.is_empty() else _pick(_grass)
		&"poliwag":
			start = _pick(_water)
		&"butterfree":
			start = _pick(_grass) if not _grass.is_empty() else _pick(_sand_list)
		&"dragonfly":
			start = _pick(_beach) if not _beach.is_empty() else _pick(_water)
		&"butterfly":
			start = _pick(_grass) if not _grass.is_empty() else _pick(_sand_list)
		&"fearow", &"sandshrew", &"tumbleweed", &"delibird":
			start = _pick(_sand_list)
		&"spheal":
			start = _pick(_sand_list) if not _top_cells.is_empty() else null
		&"zubat", &"wisp":
			start = _pick(_sand_list)
		&"gastly":
			start = _pick(_sand_list) if not _rims.is_empty() else null
		&"misdreavus":
			start = _pick(_sand_list) if not _tombs.is_empty() else null
		&"vanillite":
			start = _pick(_sand_list) if not _crevices.is_empty() else null
		&"diglett":
			start = _pick(_sand_list) if not _tops.is_empty() else null
	if start == null:
		return null
	var texture: Texture2D
	var feet := 0.0
	if kind == &"butterfly":
		texture = _butterfly_texture(BUTTERFLY_COLORS[_rng.randi_range(0, BUTTERFLY_COLORS.size() - 1)])
		critter.region = Rect2(Vector2.ZERO, BUTTERFLY_SIZE)
	elif kind == &"dragonfly":
		texture = _dragonfly_texture(DRAGONFLY_COLORS[_rng.randi_range(0, DRAGONFLY_COLORS.size() - 1)])
		critter.region = Rect2(Vector2.ZERO, DRAGONFLY_SIZE)
	elif kind == &"wisp":
		texture = _wisp_texture()
		critter.region = Rect2(Vector2.ZERO, WISP_SIZE)
	elif kind == &"tumbleweed":
		texture = _tumbleweed_texture()
		critter.region = Rect2(0, 0, 9, 9)
	else:
		var icon := LifeSprites.icon(kind)
		if icon.is_empty():
			return null
		texture = icon[0]
		feet = icon[1]
		# Sans les lignes vides du haut : la part qui sort de l'eau (`reveal`) se compte sur
		# le corps de l'animal.
		critter.region = Rect2(0, icon[2], texture.get_width(), texture.get_height() - icon[2])
	critter.sheet_size = texture.get_size()
	critter.feet = feet
	critter.root = Node3D.new()
	critter.root.name = "%s%d" % [String(kind).capitalize(), get_child_count()]
	add_child(critter.root)
	var quad := QuadMesh.new()
	critter.quad = quad
	critter.material = ShaderMaterial.new()
	critter.material.shader = SPRITE_SHADER
	critter.material.set_shader_parameter("sheet", texture)
	critter.material.set_shader_parameter("depth_shift", 2.0)
	quad.material = critter.material
	critter.sprite = MeshInstance3D.new()
	critter.sprite.mesh = quad
	critter.sprite.extra_cull_margin = 64.0
	critter.sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	critter.root.add_child(critter.sprite)
	var shadow_size: Vector2i = {&"wingull": Vector2i(15, 5), &"butterfly": Vector2i(7, 3), &"magikarp": Vector2i(11, 3),
		&"dragonfly": Vector2i(5, 2), &"butterfree": Vector2i(13, 4), &"tumbleweed": Vector2i(9, 3),
		&"sandshrew": Vector2i(11, 3)}.get(kind, Vector2i(15, 5))
	critter.shadow = LifeSprites.shadow(shadow_size, 0.22 if kind in [&"wingull", &"fearow", &"delibird"] else 0.3)
	critter.root.add_child(critter.shadow)
	critter.home = _center(start)
	critter.root.position = critter.home
	critter.target = critter.home
	critter.phase = _rng.randf() * TAU
	critter.timer = _rng.randf_range(0.5, 3.0)
	match kind:
		&"wingull":
			critter.center = critter.home
			critter.radius = _rng.randf_range(70.0, 150.0)
			critter.angle = _rng.randf() * TAU
			critter.speed = _rng.randf_range(0.22, 0.38) * (1.0 if _rng.randf() < 0.5 else -1.0)
			critter.base_altitude = 62.0
			critter.timer = _rng.randf_range(10.0, 20.0)
		&"fearow", &"delibird":
			# Comme des vautours : très haut, en grands cercles lents.
			critter.center = critter.home
			critter.radius = _rng.randf_range(90.0, 170.0)
			critter.angle = _rng.randf() * TAU
			critter.speed = _rng.randf_range(0.14, 0.22) * (1.0 if _rng.randf() < 0.5 else -1.0)
			critter.base_altitude = SOAR_ALTITUDE[kind] + _rng.randf_range(-6.0, 6.0)
			critter.timer = _rng.randf_range(14.0, 26.0)
		&"diglett", &"sandshrew":
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 5.0)
			critter.reveal = 0.0
			critter.sprite.visible = false
			critter.shadow.visible = false
			_add_hole(critter, HOLE_COLORS if kind == &"diglett" else MOUND_COLORS)
			# Le bas du corps dans le trou (ou le sable) : le bord du trou passe devant.
			critter.altitude = -SINK_DEPTH[kind]
		&"gastly", &"misdreavus", &"wisp":
			critter.material.set_shader_parameter("fade_min", Vector3(-1.0e9, -1.0e9, -1.0e9))
			critter.material.set_shader_parameter("fade_max", Vector3(1.0e9, 1.0e9, 1.0e9))
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 5.0)
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"spheal", &"vanillite":
			if kind == &"vanillite":
				# Fondu : la boîte de fondu couvre tout le monde, seul `fade_amount` compte.
				critter.material.set_shader_parameter("fade_min", Vector3(-1.0e9, -1.0e9, -1.0e9))
				critter.material.set_shader_parameter("fade_max", Vector3(1.0e9, 1.0e9, 1.0e9))
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 5.0)
			critter.phase = _rng.randf() * TAU
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"tumbleweed":
			critter.state = &"away"
			critter.timer = _rng.randf_range(0.5, 6.0)
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"slugma", &"magcargo":
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 6.0)
			critter.reveal = 0.0
			critter.sprite.visible = false
			critter.shadow.visible = false
			_add_collar(critter, texture)
		&"volcarona":
			critter.base_altitude = 30.0
		&"magikarp":
			critter.state = &"hidden"
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"butterfly":
			critter.altitude = 12.0
			critter.home += Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
			critter.root.position = critter.home
		&"pidgey", &"zubat":
			critter.state = &"away"
			critter.timer = _rng.randf_range(1.0, 10.0)
			critter.base_altitude = PIDGEY_ALTITUDE + _rng.randf_range(-6.0, 6.0)
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"poliwag", &"exeggcute":
			if kind == &"exeggcute" and _perches.is_empty():
				critter.root.queue_free()
				return null
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 5.0)
			critter.reveal = 0.0
			critter.sprite.visible = false
			critter.shadow.visible = false
		&"butterfree":
			critter.base_altitude = BUTTERFREE_ALTITUDE + _rng.randf_range(-4.0, 4.0)
		&"dragonfly":
			critter.state = &"hover"
			critter.altitude = DRAGONFLY_ALTITUDE
		&"caterpie", &"weedle":
			if _hideouts.is_empty() and _trees.is_empty():
				critter.root.queue_free()
				return null
			critter.state = &"hidden"
			critter.timer = _rng.randf_range(0.5, 5.0)
			critter.sprite.visible = false
			critter.shadow.visible = false
			_add_thread(critter)
	_set_region(critter, 0)
	return critter




static func _butterfly_texture(color: Color) -> Texture2D:
	if _butterflies.has(color):
		return _butterflies[color]
	var image := Image.create(BUTTERFLY_SIZE.x * BUTTERFLY.size(), BUTTERFLY_SIZE.y, false, Image.FORMAT_RGBA8)
	var colors := {"o": color.darkened(0.45), "c": color, "b": Color(0.25, 0.22, 0.25)}
	for frame in BUTTERFLY.size():
		var rows: Array = BUTTERFLY[frame]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if colors.has(row[x]):
					image.set_pixel(frame * BUTTERFLY_SIZE.x + x, y, colors[row[x]])
	_butterflies[color] = ImageTexture.create_from_image(image)
	return _butterflies[color]




## Image `frame` de la planche, retournée si l'animal regarde à droite (les icônes
## regardent à gauche) ; seulement son haut s'il sort à peine de la lave ou d'une souche
## (`reveal`), ou seulement son bas s'il descend du feuillage (`from_above`).
func _set_region(critter: Critter, frame: int) -> void:
	var r := critter.region
	var full := r.size.y - critter.feet
	var rows := roundf(full * critter.reveal)
	critter.quad.size = Vector2(r.size.x, rows)
	critter.quad.center_offset = Vector3(0, rows / 2.0, 0)
	var x := r.position.x + frame * r.size.x
	var y := r.position.y + (full - rows if critter.from_above else 0.0)
	var region := Vector4(x / critter.sheet_size.x, y / critter.sheet_size.y,
		r.size.x / critter.sheet_size.x, rows / critter.sheet_size.y)
	if critter.flipped:
		region = Vector4(region.x + region.z, region.y, -region.z, region.w)
	critter.material.set_shader_parameter("region", region)


func _place(critter: Critter) -> void:
	critter.sprite.position = Vector3(floorf(critter.swing), SPRITE_LIFT + critter.altitude, 0)


func _face(critter: Critter, dx: float) -> void:
	if absf(dx) < 0.01:
		return
	var right := dx > 0.0
	if right != critter.flipped:
		critter.flipped = right
		_set_region(critter, 0)


# --- Comportements --------------------------------------------------------------------------

## Goélise : grands cercles dans le ciel ; de temps en temps, il part tourner ailleurs.
func _fly(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.timer <= 0.0:
		c.timer = _rng.randf_range(12.0, 24.0)
		var spot: Variant = _pick(_beach) if not _beach.is_empty() else _pick(_water)
		if spot == null:
			spot = _pick(_sand_list)
		if spot != null:
			c.target = _center(spot)
	c.center = c.center.move_toward(c.target, 12.0 * delta)
	var before := c.root.position
	c.angle += c.speed * delta
	c.root.position = c.center + Vector3(cos(c.angle) * c.radius, 0, sin(c.angle) * c.radius * 0.6)
	c.root.position.y = _ground
	_face(c, c.root.position.x - before.x)
	# Battements d'ailes : il monte un peu à chaque coup, puis plane.
	c.altitude = c.base_altitude + sin(_time * 0.7 + c.phase) * 6.0 + absf(sin(_time * 5.0 + c.phase)) * 1.5


## Magicarpe : caché sous l'eau, il saute en arc puis replonge, et réapparaît ailleurs.
func _leap(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer <= 0.0:
				var spot: Variant = _pick(_water)
				if spot == null:
					c.timer = 5.0
					return
				c.home = _center(spot) + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
				c.direction = 1.0 if _rng.randf() < 0.5 else -1.0
				c.flipped = c.direction > 0.0
				_set_region(c, 0)
				c.root.position = c.home
				c.state = &"jump"
				c.timer = 1.0
				c.sprite.visible = true
				c.shadow.visible = true
				_splash(c.home)
		&"jump":
			var t := 1.0 - c.timer
			c.root.position = c.home + Vector3(c.direction * 20.0 * t, 0, 0)
			c.altitude = floorf(24.0 * 4.0 * t * (1.0 - t))
			if c.timer <= 0.0:
				_splash(c.root.position)
				c.state = &"hidden"
				c.timer = _rng.randf_range(3.0, 8.0)
				c.sprite.visible = false
				c.shadow.visible = false
				c.altitude = 0.0


## Limagma, Colhomard : émerge lentement de la lave dans son bourrelet de lave en fusion,
## se laisse porter par le courant en s'enfonçant et ressortant doucement, puis s'y enfonce
## et réapparaît ailleurs.
func _emerge(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.state != &"hidden":
		# Porté par le courant, pixel par pixel, comme les plaques de croûte.
		c.root.position = c.home + (LAVA_FLOW * (_time - c.since)).floor()
		_set_collar_frame(c, int(_time * 3.0 + c.phase) % 2)
	match c.state:
		&"hidden":
			if c.timer <= 0.0:
				c.home = (_center(_pick(_water)) + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))).floor()
				c.since = _time
				c.root.position = c.home
				# Il regarde dans le sens du courant, ou à contre-courant.
				c.flipped = _rng.randf() < 0.6
				c.state = &"rise"
				c.timer = RISE_TIME
				c.reveal = 0.0
				_set_region(c, 0)
				c.sprite.visible = true
				c.collar.visible = true
				_splash(c.home, true, 4)
		&"rise":
			c.reveal = smoothstep(0.0, 1.0, 1.0 - c.timer / RISE_TIME)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"stay"
				c.timer = _rng.randf_range(4.0, 7.0)
		&"stay":
			# Il s'enfonce d'un ou deux pixels et ressort, au rythme lent de la lave.
			c.reveal = 1.0 - 0.09 * (0.5 + 0.5 * sin((_time - c.since) * 1.3 + c.phase))
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"sink"
				c.timer = SINK_TIME
		&"sink":
			c.reveal = 0.91 * smoothstep(0.0, 1.0, c.timer / SINK_TIME)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"hidden"
				c.timer = _rng.randf_range(5.0, 12.0)
				c.sprite.visible = false
				c.collar.visible = false
				LifeSprites.ripple(self, c.root.position, LAVA_RING)


## Bourrelet de lave en fusion autour du corps d'un animal qui sort de la lave : un ovale
## aplati, un peu plus large que le bas de son corps, dessiné devant lui ; ses reflets
## ondulent (deux images).
func _add_collar(c: Critter, icon: Texture2D) -> void:
	var width := 16
	var image := icon.get_image()
	if image != null:
		var low := int(image.get_height() - 1 - c.feet)
		var left := image.get_width()
		var right := -1
		for y in range(maxi(0, low - 3), low + 1):
			for x in image.get_width():
				if image.get_pixel(x, y).a > 0.5:
					left = mini(left, x)
					right = maxi(right, x)
		if right >= left:
			width = right - left + 5
	var texture := _collar_texture(width)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, COLLAR_HEIGHT)
	c.collar_material = ShaderMaterial.new()
	c.collar_material.shader = SPRITE_SHADER
	c.collar_material.set_shader_parameter("sheet", texture)
	# Devant le bas du corps (le sprite est décalé de 2 vers la caméra).
	c.collar_material.set_shader_parameter("depth_shift", 3.0)
	c.collar_material.set_shader_parameter("upright_depth", false)
	quad.material = c.collar_material
	c.collar = MeshInstance3D.new()
	c.collar.mesh = quad
	c.collar.extra_cull_margin = 64.0
	c.collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.collar.position = Vector3(0, SPRITE_LIFT, 0)
	c.collar.visible = false
	c.root.add_child(c.collar)
	_set_collar_frame(c, 0)


func _set_collar_frame(c: Critter, frame: int) -> void:
	c.collar_material.set_shader_parameter("region", Vector4(frame * 0.5, 0.0, 0.5, 1.0))


const COLLAR_HEIGHT := 5
static var _collars := {}  # largeur -> texture (deux images côte à côte)
static func _collar_texture(width: int) -> Texture2D:
	if _collars.has(width):
		return _collars[width]
	var image := Image.create(width * 2, COLLAR_HEIGHT, false, Image.FORMAT_RGBA8)
	var half := Vector2(width, COLLAR_HEIGHT) / 2.0
	for frame in 2:
		for y in COLLAR_HEIGHT:
			for x in width:
				var d := ((Vector2(x + 0.5, y + 0.5) - half) / half).length_squared()
				if d > 1.0:
					continue
				var color: Color = COLLAR[0] if d > 0.55 else COLLAR[1]
				# Reflets sur le haut du bourrelet, qui se décalent d'une image à l'autre.
				if y == 1 and d <= 0.55 and (x + frame * 2) % 4 == 0:
					color = COLLAR[2]
				image.set_pixel(frame * width + x, y, color)
	_collars[width] = ImageTexture.create_from_image(image)
	return _collars[width]


## Pyrax : plane au-dessus du cœur des coulées, loin des rives, d'un point à l'autre, en
## semant des braises.
func _hover(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.timer <= 0.0:
		c.timer = _rng.randf_range(4.0, 9.0)
		for attempt in 8:
			var spot := _center(_pick(_core)) + Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-8, 8))
			if spot.distance_to(c.home) < 10.0 * TILE:
				c.target = spot
				break
	var before := c.root.position
	c.root.position = c.root.position.move_toward(c.target, 9.0 * delta)
	_face(c, c.root.position.x - before.x)
	c.altitude = floorf(c.base_altitude + sin(_time * 1.4 + c.phase) * 4.0 + absf(sin(_time * 6.0 + c.phase)) * 1.5)
	if _rng.randf() < delta * 2.5:
		_falling_ember(c.root.position + Vector3(_rng.randf_range(-6, 6), SPRITE_LIFT + c.altitude, 0))


## Une braise tombe du Pyrax et s'éteint avant le sol.
func _falling_ember(at: Vector3) -> void:
	var ember := LifeSprites.billboard(LifeSprites.drop_texture(LAVA_DROPS[_rng.randi_range(0, 1)]))
	ember.position = at
	add_child(ember)
	var tween := ember.create_tween()
	tween.tween_property(ember, "position", at + Vector3(_rng.randf_range(-4, 4), -18.0, 0), 1.2)
	tween.tween_callback(ember.queue_free)


## Papillon : volette autour de son coin d'herbes, en battant des ailes.
func _flutter(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.timer <= 0.0:
		c.timer = _rng.randf_range(0.5, 1.4)
		c.target = c.home + Vector3(_rng.randf_range(-26, 26), 0, _rng.randf_range(-20, 20))
	var before := c.root.position
	c.root.position = c.root.position.move_toward(c.target, (12.0 + 6.0 * sin(_time * 4.0 + c.phase)) * delta)
	if absf(c.root.position.x - before.x) > 0.02:
		c.flipped = c.root.position.x > before.x
	c.altitude = floorf(11.0 + sin(_time * 2.6 + c.phase) * 4.0 + sin(_time * 7.0 + c.phase) * 1.5)
	_set_region(c, int(_time * 8.0 + c.phase) % 2)


## Gerbe d'éclaboussures : des gouttes qui jaillissent en cercle puis retombent, et un rond
## qui s'élargit ; claires dans l'eau, incandescentes dans la lave.
func _splash(at: Vector3, lava := false, drops := 8) -> void:
	LifeSprites.ripple(self, at, LAVA_RING if lava else WATER_RING)
	var colors: Array = LAVA_DROPS if lava else WATER_DROPS
	for i in drops:
		var drop := LifeSprites.billboard(LifeSprites.drop_texture(colors[i % 2]))
		drop.position = at + Vector3(0, 2.0, 0)
		add_child(drop)
		var angle := TAU * i / drops
		var out := Vector3(cos(angle) * 8.0, 0, sin(angle) * 5.0) * (0.7 + 0.3 * (i % 2))
		var tween := drop.create_tween().set_parallel()
		tween.tween_method(func(t: float) -> void:
			drop.position = at + out * t + Vector3(0, 2.0 + 10.0 * 4.0 * t * (1.0 - t), 0), 0.0, 1.0, 0.55)
		tween.chain().tween_callback(drop.queue_free)










# --- Forêt ----------------------------------------------------------------------------------

## Roucool : hors de vue, il attend ; puis il traverse la zone d'un bord à l'autre, en
## légère diagonale, battant des ailes puis planant.
func _cross(c: Critter, delta: float) -> void:
	c.timer -= delta
	var left := _layout.origin.x * TILE - PIDGEY_MARGIN
	var right := (_layout.origin.x + _layout.size.x) * TILE + PIDGEY_MARGIN
	match c.state:
		&"away":
			if c.timer <= 0.0:
				c.direction = 1.0 if _rng.randf() < 0.5 else -1.0
				var top := _layout.origin.y * TILE
				var z := top + _rng.randf_range(0.15, 0.85) * _layout.size.y * TILE
				c.root.position = Vector3(left if c.direction > 0.0 else right, _ground, z)
				# Il dérive un peu vers le haut ou le bas de l'écran.
				c.speed = _rng.randf_range(-0.18, 0.18)
				c.flipped = c.direction > 0.0
				_set_region(c, 0)
				c.state = &"fly"
				c.sprite.visible = true
				c.shadow.visible = true
		&"fly":
			c.root.position += Vector3(c.direction, 0, c.speed).normalized() * PIDGEY_SPEED * delta
			# Trois battements, puis il plane en perdant un peu d'altitude.
			var cycle := fmod(_time + c.phase, 2.4)
			var flap := absf(sin(cycle * TAU * 1.25)) * 3.0 if cycle < 1.2 else 0.0
			c.altitude = floorf(c.base_altitude + flap - maxf(0.0, cycle - 1.2) * 2.0)
			var x := c.root.position.x
			if (c.direction > 0.0 and x > right) or (c.direction < 0.0 and x < left):
				c.state = &"away"
				c.timer = _rng.randf_range(8.0, 20.0)
				c.sprite.visible = false
				c.shadow.visible = false


## Chenipan, Aspicot : sortent d'une cachette, regardent à gauche et à droite, puis y
## retournent et en choisissent une autre. Souche creuse : il avance hors de l'ombre de
## l'ouverture, en s'éclairant ; arbre : il descend au bout de son fil, s'y balance et
## remonte.
func _peek(c: Critter, delta: float) -> void:
	c.timer -= delta
	if String(c.state).begins_with("thread"):
		# Il se balance d'autant plus qu'il est bas (le fil est plus long).
		var depth := clampf((THREAD_TOP - c.altitude) / (THREAD_TOP - THREAD_LOW), 0.0, 1.0)
		c.swing = sin((_time - c.since) * 1.7 + c.phase) * 2.5 * depth
		_set_thread(c)
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var free_holes: Array[Vector3] = []
			for hole in _hideouts:
				if not _busy.has(hole):
					free_holes.append(hole)
			var free_trees: Array[Vector3] = []
			for tree in _trees:
				if not _busy.has(tree):
					free_trees.append(tree)
			if free_holes.is_empty() and free_trees.is_empty():
				c.timer = 3.0
				return
			var use_hole := not free_holes.is_empty() and (free_trees.is_empty() or _rng.randf() < 0.5)
			c.spot = free_holes[_rng.randi_range(0, free_holes.size() - 1)] if use_hole \
				else free_trees[_rng.randi_range(0, free_trees.size() - 1)]
			_busy[c.spot] = c
			c.since = _time
			c.flipped = _rng.randf() < 0.5
			c.sprite.visible = true
			if use_hole:
				c.from_above = false
				c.altitude = 0.0
				c.reveal = 1.0
				_crawl(c, 0.0)
				c.state = &"peek_up"
				c.timer = PEEK_TIME
			else:
				c.root.position = c.spot
				c.altitude = THREAD_TOP
				c.reveal = 0.0
				c.from_above = true
				c.state = &"thread_down"
				c.timer = THREAD_TIME
				c.thread.visible = true
				c.shadow.visible = true
				_set_thread(c)
			_set_region(c, 0)
		&"peek_up":
			_crawl(c, smoothstep(0.0, 1.0, 1.0 - c.timer / PEEK_TIME))
			if c.timer <= 0.0:
				c.state = &"peek"
				c.timer = _rng.randf_range(3.0, 6.0)
				c.direction = _rng.randf_range(0.8, 1.8)
		&"peek":
			_look_around(c, delta)
			# Il respire : il se dresse d'un pixel et se tasse.
			c.altitude = floorf(0.5 + 0.5 * sin((_time - c.since) * 2.2))
			if c.timer <= 0.0:
				c.state = &"peek_down"
				c.timer = PEEK_TIME
		&"peek_down":
			_crawl(c, smoothstep(0.0, 1.0, c.timer / PEEK_TIME))
			if c.timer <= 0.0:
				_hide(c)
		&"thread_down":
			c.altitude = floorf(lerpf(THREAD_TOP, THREAD_LOW, smoothstep(0.0, 1.0, 1.0 - c.timer / THREAD_TIME)))
			_leave_foliage(c)
			if c.timer <= 0.0:
				c.state = &"thread_hang"
				c.timer = _rng.randf_range(3.0, 6.0)
				c.direction = _rng.randf_range(0.8, 1.8)
		&"thread_hang":
			_look_around(c, delta)
			# Le fil s'étire et se rétracte un peu.
			c.altitude = floorf(THREAD_LOW + 1.5 * sin((_time - c.since) * 1.1))
			if c.timer <= 0.0:
				c.state = &"thread_up"
				c.timer = THREAD_TIME
		&"thread_up":
			c.altitude = floorf(lerpf(THREAD_LOW, THREAD_TOP, smoothstep(0.0, 1.0, 1.0 - c.timer / THREAD_TIME)))
			_leave_foliage(c)
			if c.timer <= 0.0:
				_hide(c)


## Dans l'ouverture de la souche : `out` de 0 (au fond, dans l'ombre) à 1 (au bord, au
## jour). Il avance pixel par pixel, en ondulant.
func _crawl(c: Critter, out: float) -> void:
	var hole: Vector3 = c.spot
	c.root.position = (hole + Vector3(0, 0, PEEK_CRAWL * (out - 1.0))).floor()
	c.altitude = floorf(absf(sin(out * PI * 3.0)) * 1.2)
	c.material.set_shader_parameter("tint", PEEK_DARK.lerp(Color.WHITE, out))


## Au bout du fil, près du feuillage : on ne voit que le bas de l'animal, le haut est
## encore caché dans les feuilles (au-dessus de THREAD_TOP).
func _leave_foliage(c: Critter) -> void:
	var full := c.region.size.y - c.feet
	c.reveal = clampf((THREAD_TOP - c.altitude) / full, 0.0, 1.0)
	_set_region(c, 0)


## Il tourne la tête de temps en temps.
func _look_around(c: Critter, delta: float) -> void:
	c.direction -= delta
	if c.direction <= 0.0:
		c.direction = _rng.randf_range(0.8, 1.8)
		c.flipped = not c.flipped
		_set_region(c, 0)


func _hide(c: Critter) -> void:
	_busy.erase(c.spot)
	c.state = &"hidden"
	c.timer = _rng.randf_range(4.0, 10.0)
	c.sprite.visible = false
	c.shadow.visible = false
	c.thread.visible = false
	c.swing = 0.0
	c.altitude = 0.0
	c.material.set_shader_parameter("tint", Color.WHITE)


## Fil de soie : une colonne d'un pixel, du feuillage jusqu'à la tête de l'animal.
func _add_thread(c: Critter) -> void:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(THREAD_COLOR)
	c.thread_quad = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = SPRITE_SHADER
	mat.set_shader_parameter("sheet", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("depth_shift", 2.0)
	mat.set_shader_parameter("region", Vector4(0, 0, 1, 1))
	c.thread_quad.material = mat
	c.thread = MeshInstance3D.new()
	c.thread.mesh = c.thread_quad
	c.thread.extra_cull_margin = 64.0
	c.thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.thread.visible = false
	c.root.add_child(c.thread)


func _set_thread(c: Critter) -> void:
	var head := SPRITE_LIFT + c.altitude + c.quad.size.y - 2.0
	var top := SPRITE_LIFT + THREAD_TOP + 4.0
	var length := maxf(top - head, 0.0)
	c.thread_quad.size = Vector2(1, length)
	c.thread_quad.center_offset = Vector3(0, length / 2.0, 0)
	c.thread.position = Vector3(floorf(c.swing * 0.5), head, 0)


## Une feuille se détache d'un arbre au bord d'une clairière, près de ce que regarde la
## caméra, tombe en se balançant et en tournoyant, reste un moment au sol et s'efface.
func _falling_leaf() -> void:
	var near: Array[Vector3] = []
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	for tree in _trees:
		if focus == null or Vector2(tree.x - focus.x, tree.z - focus.z).length() < LEAF_VIEW:
			near.append(tree)
	if near.is_empty():
		return
	var tree: Vector3 = near[_rng.randi_range(0, near.size() - 1)]
	var colors: Array = LEAF_COLORS[_rng.randi_range(0, LEAF_COLORS.size() - 1)]
	var leaf := Sprite3D.new()
	leaf.name = "Leaf"
	leaf.texture = LifeSprites.leaf(colors, 0)
	leaf.pixel_size = 1.0
	leaf.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	leaf.shaded = false
	leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var start := tree + Vector3(_rng.randf_range(-14, 14), _rng.randf_range(30, 46), _rng.randf_range(-2, 10))
	leaf.position = start
	add_child(leaf)
	_leaves += 1
	var drop := start.y - _ground - 1.0
	var fall := drop / LEAF_FALL
	var phase := _rng.randf() * TAU
	var tween := leaf.create_tween()
	tween.tween_method(func(t: float) -> void:
		var time := t * fall
		var wave := sin(time * 2.2 + phase)
		# Elle se balance de part et d'autre, et tourne sur elle-même au bout de chaque
		# balancement.
		leaf.position = Vector3(start.x + wave * 6.0, start.y - drop * t, start.z + time * 0.8).floor()
		leaf.texture = LifeSprites.leaf(colors, 0 if absf(wave) < 0.75 else 1)
		, 0.0, 1.0, fall)
	tween.tween_callback(func() -> void: leaf.texture = LifeSprites.leaf(colors, 0))
	tween.tween_property(leaf, "modulate:a", 0.0, 1.2).set_delay(2.5)
	tween.tween_callback(func() -> void:
		_leaves -= 1
		leaf.queue_free())






# --- Jungle ---------------------------------------------------------------------------------

## Ptitard : remonte à la surface d'une mare dans une ride, nage d'un point à l'autre de
## l'eau en laissant des rides derrière lui (seul le haut de son corps dépasse), puis
## replonge et réapparaît ailleurs.
func _swim(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer <= 0.0:
				var spot: Variant = _pick(_water)
				if spot == null:
					c.timer = 5.0
					return
				c.home = _center(spot).floor()
				c.root.position = c.home
				c.target = c.home
				c.flipped = _rng.randf() < 0.5
				c.state = &"surface"
				c.timer = POLIWAG_DIVE
				c.sprite.visible = true
				LifeSprites.ripple(self, c.home, WATER_RING)
		&"surface":
			c.reveal = POLIWAG_REVEAL * smoothstep(0.0, 1.0, 1.0 - c.timer / POLIWAG_DIVE)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"swim"
				c.timer = _rng.randf_range(4.0, 9.0)
				c.speed = 0.0
		&"swim":
			if c.root.position.distance_to(c.target) < 1.0:
				# Un autre point de la mare, pas trop loin, toujours dans l'eau.
				for attempt in 6:
					var next := c.root.position + Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-28, 28))
					if _layout.liquid.has(_layout.to_local(Vector2i(floori(next.x / TILE), floori(next.z / TILE)))):
						c.target = next.floor()
						break
			var before := c.root.position
			c.root.position = c.root.position.move_toward(c.target, POLIWAG_SPEED * delta)
			_face(c, c.root.position.x - before.x)
			# Il ondule à la surface, et laisse des rides derrière lui.
			c.reveal = POLIWAG_REVEAL - 0.05 * (0.5 + 0.5 * sin(_time * 3.0 + c.phase))
			_set_region(c, 0)
			c.speed -= delta
			if c.speed <= 0.0:
				c.speed = POLIWAG_WAKE
				LifeSprites.ripple(self, c.root.position.floor(), WATER_RING)
			if c.timer <= 0.0:
				c.state = &"dive"
				c.timer = POLIWAG_DIVE
		&"dive":
			c.reveal = POLIWAG_REVEAL * smoothstep(0.0, 1.0, c.timer / POLIWAG_DIVE)
			_set_region(c, 0)
			if c.timer <= 0.0:
				LifeSprites.ripple(self, c.root.position.floor(), WATER_RING)
				c.state = &"hidden"
				c.timer = _rng.randf_range(3.0, 8.0)
				c.sprite.visible = false


## Papilusion : plane haut, lentement, d'un point à l'autre de son coin de jungle, en
## battant des ailes ; son ombre glisse au sol.
func _glide(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.timer <= 0.0 or c.root.position.distance_to(c.target) < 2.0:
		c.timer = _rng.randf_range(3.0, 7.0)
		c.target = c.home + Vector3(_rng.randf_range(-120, 120), 0, _rng.randf_range(-80, 80))
	var before := c.root.position
	c.root.position = c.root.position.move_toward(c.target, BUTTERFREE_SPEED * delta)
	_face(c, c.root.position.x - before.x)
	# Battements : il monte d'un coup d'ailes et redescend en planant.
	c.altitude = floorf(c.base_altitude + sin(_time * 0.9 + c.phase) * 5.0 + absf(sin(_time * 4.5 + c.phase)) * 2.5)


## Libellule : fait du surplace au-dessus de l'eau ou de la rive en vibrant, puis file
## d'un trait un peu plus loin ; au bout de son élan, elle touche parfois l'eau.
func _dart(c: Critter, delta: float) -> void:
	c.timer -= delta
	_set_region(c, int(_time * 24.0 + c.phase) % 2)
	match c.state:
		&"hover":
			c.altitude = floorf(DRAGONFLY_ALTITUDE + sin(_time * 5.0 + c.phase) * 1.2)
			c.swing = sin(_time * 9.0 + c.phase) * 0.8
			if c.timer <= 0.0:
				c.timer = _rng.randf_range(0.5, 1.8)
				for attempt in 8:
					var angle := _rng.randf() * TAU
					var next := c.root.position + Vector3(cos(angle), 0, sin(angle) * 0.7) * _rng.randf_range(16.0, 44.0)
					var cell := _layout.to_local(Vector2i(floori(next.x / TILE), floori(next.z / TILE)))
					# Elle reste au-dessus de l'eau ou de la rive, près de son coin.
					if (_layout.liquid.has(cell) or _beach.has(cell)) and next.distance_to(c.home) < 8.0 * TILE:
						c.target = next.floor()
						c.state = &"dart"
						break
		&"dart":
			c.swing = 0.0
			var before := c.root.position
			c.root.position = c.root.position.move_toward(c.target, DRAGONFLY_SPEED * delta)
			_face(c, c.root.position.x - before.x)
			if c.root.position.distance_to(c.target) < 0.5:
				c.state = &"hover"
				var cell := _layout.to_local(Vector2i(floori(c.target.x / TILE), floori(c.target.z / TILE)))
				if _layout.liquid.has(cell) and _rng.randf() < 0.3:
					LifeSprites.ripple(self, c.target, WATER_RING)


## Noeunoeuf : derrière un buisson, il se dresse jusqu'à dépasser du feuillage, regarde
## à gauche et à droite, puis se cache et va derrière un autre buisson.
func _bob(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var free: Array[Vector3] = []
			for perch in _perches:
				if not _busy.has(perch):
					free.append(perch)
			if free.is_empty():
				c.timer = 3.0
				return
			c.spot = free[_rng.randi_range(0, free.size() - 1)]
			_busy[c.spot] = c
			var perch: Vector3 = c.spot
			# Juste derrière le buisson : le feuillage cache le bas de son corps.
			c.root.position = Vector3(perch.x + _rng.randf_range(-4, 4), _ground, perch.z - 4.0).floor()
			c.altitude = 0.0
			c.reveal = 0.0
			c.since = _time
			c.flipped = _rng.randf() < 0.5
			c.state = &"rise"
			c.timer = PERCH_TIME
			c.sprite.visible = true
		&"rise":
			c.reveal = smoothstep(0.0, 1.0, 1.0 - c.timer / PERCH_TIME)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"stay"
				c.timer = _rng.randf_range(3.0, 6.0)
				c.direction = _rng.randf_range(0.8, 1.8)
		&"stay":
			_look_around(c, delta)
			c.altitude = floorf(0.5 + 0.5 * sin((_time - c.since) * 2.6))
			if c.timer <= 0.0:
				c.state = &"sink"
				c.timer = PERCH_TIME
		&"sink":
			c.reveal = smoothstep(0.0, 1.0, c.timer / PERCH_TIME)
			_set_region(c, 0)
			if c.timer <= 0.0:
				_busy.erase(c.spot)
				c.state = &"hidden"
				c.timer = _rng.randf_range(4.0, 10.0)
				c.sprite.visible = false
				c.altitude = 0.0


## Une goutte tombe du feuillage dans une mare, près de ce que regarde la caméra, et y
## fait un petit rond.
func _drip() -> void:
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	var cells: Array = _layout.liquid.keys()
	for attempt in 12:
		var cell: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
		var center := _center(cell)
		if focus != null and Vector2(center.x - focus.x, center.z - focus.z).length() >= LEAF_VIEW:
			continue
		var at := (center + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))).floor()
		var drop := LifeSprites.billboard(LifeSprites.drop_texture(WATER_DROPS[0]))
		drop.name = "Drip"
		drop.scale = Vector3(0.5, 1.0, 1.0)
		drop.position = at + Vector3(0, DRIP_HEIGHT, 0)
		add_child(drop, true)
		var tween := drop.create_tween()
		tween.tween_property(drop, "position", at + Vector3(0, 1.0, 0), 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(func() -> void:
			LifeSprites.ripple(self, at, WATER_RING)
			drop.queue_free())
		return


static var _dragonflies := {}  # couleur -> texture
static func _dragonfly_texture(color: Color) -> Texture2D:
	if _dragonflies.has(color):
		return _dragonflies[color]
	var image := Image.create(DRAGONFLY_SIZE.x * DRAGONFLY.size(), DRAGONFLY_SIZE.y, false, Image.FORMAT_RGBA8)
	var colors := {"o": Color(0.86, 0.95, 1.0), "b": color, "h": color.darkened(0.4)}
	for frame in DRAGONFLY.size():
		var rows: Array = DRAGONFLY[frame]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if colors.has(row[x]):
					image.set_pixel(frame * DRAGONFLY_SIZE.x + x, y, colors[row[x]])
	_dragonflies[color] = ImageTexture.create_from_image(image)
	return _dragonflies[color]


# --- Désert ---------------------------------------------------------------------------------

## Désert : dessus des plateaux qu'on voit (aucun plateau plus haut juste devant), près
## des cases libres : là où les Taupiqueur creusent leurs trous.
func _find_tops() -> void:
	for cell: Vector2i in cliff_heights:
		var height: float = cliff_heights[cell]
		var front := cell + Vector2i.DOWN
		if cliff_heights.get(front, 0.0) > height:
			continue
		# Au milieu d'un plateau, pas sur une avancée d'une case.
		var inside := true
		for dir in ZoneGenerator.DIRS:
			inside = inside and cliff_heights.get(cell + dir, 0.0) >= height - 0.5
		if not inside:
			continue
		var near := false
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				near = near or _layout.walkable.has(cell + Vector2i(dx, dy))
		if near:
			_tops.append(_center(cell) + Vector3(0, height, 0))
			_top_cells[cell] = _center(cell) + Vector3(0, height, 0)
	_tops.sort()


## Vrai si la case (monde) est loin du point que regarde la caméra (ou s'il n'y a pas de
## caméra) : on peut y faire apparaître ou disparaître quelque chose sans qu'on le voie.
func _far_from_view(at: Vector3, cells: float) -> bool:
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	if focus == null:
		return true
	var f: Vector3 = focus
	return Vector2(at.x - f.x, at.z - f.z).length() > cells * TILE


## Taupiqueur : un trou s'ouvre au sommet d'un plateau dans un nuage de poussière, il en
## jaillit, regarde autour de lui, y replonge d'un coup ; le trou se referme, et il
## ressort un peu plus loin.
func _dig(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0 or _tops.is_empty():
				return
			# Souvent tout près du trou précédent, parfois sur un autre plateau.
			var spot: Vector3 = _tops[_rng.randi_range(0, _tops.size() - 1)]
			if c.spot != null and _rng.randf() < 0.6:
				var last: Vector3 = c.spot
				for attempt in 8:
					var other: Vector3 = _tops[_rng.randi_range(0, _tops.size() - 1)]
					if other.distance_to(last) < 3.0 * TILE and other != last:
						spot = other
						break
			if _busy.has(spot):
				c.timer = 0.5
				return
			_busy.erase(c.spot)
			_busy[spot] = c
			c.spot = spot
			c.root.position = (spot + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-3, 3))).floor()
			c.flipped = _rng.randf() < 0.5
			c.reveal = 0.0
			c.state = &"rise"
			c.timer = DIGLETT_RISE
			c.sprite.visible = true
			c.collar.visible = true
			_dust(c.root.position, 6)
		&"rise":
			c.reveal = smoothstep(0.0, 1.0, 1.0 - c.timer / DIGLETT_RISE)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"stay"
				c.timer = _rng.randf_range(1.2, 2.8)
				c.direction = _rng.randf_range(0.5, 1.2)
				c.since = _time
		&"stay":
			_look_around(c, delta)
			c.reveal = 1.0 - 0.08 * (0.5 + 0.5 * sin((_time - c.since) * 5.0))
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"sink"
				c.timer = DIGLETT_SINK
		&"sink":
			c.reveal = smoothstep(0.0, 1.0, c.timer / DIGLETT_SINK)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.sprite.visible = false
				c.state = &"empty"
				c.timer = 0.7
		&"empty":
			if c.timer <= 0.0:
				c.collar.visible = false
				c.state = &"hidden"
				c.timer = _rng.randf_range(1.5, 5.0)


## Sabelette : loin du joueur, il sort du sable dans un nuage de poussière, regarde autour
## de lui, puis s'y renfonce ; si on approche, il s'y renfonce aussitôt.
func _burrow(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			for attempt in 10:
				var spot: Variant = _pick(_sand_list)
				if spot == null:
					break
				var at := _center(spot)
				if _far_from_view(at, SANDSHREW_FAR) and not _beach.has(spot):
					c.root.position = (at + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))).floor()
					c.flipped = _rng.randf() < 0.5
					c.reveal = 0.0
					c.state = &"rise"
					c.timer = SANDSHREW_RISE
					c.sprite.visible = true
					c.collar.visible = true
					_dust(c.root.position, 5)
					return
			c.timer = 2.0
		&"rise":
			c.reveal = smoothstep(0.0, 1.0, 1.0 - c.timer / SANDSHREW_RISE)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.state = &"stay"
				c.timer = _rng.randf_range(2.5, 5.0)
				c.direction = _rng.randf_range(0.8, 1.6)
				c.shadow.visible = true
		&"stay":
			_look_around(c, delta)
			if c.timer <= 0.0 or not _far_from_view(c.root.position, SANDSHREW_SHY):
				c.state = &"sink"
				c.timer = SANDSHREW_SINK
				c.shadow.visible = false
				_dust(c.root.position, 4)
		&"sink":
			c.reveal = smoothstep(0.0, 1.0, c.timer / SANDSHREW_SINK)
			_set_region(c, 0)
			if c.timer <= 0.0:
				c.sprite.visible = false
				c.collar.visible = false
				c.state = &"hidden"
				c.timer = _rng.randf_range(4.0, 9.0)


## Boule d'herbe : poussée par le vent, elle roule et rebondit sur le sable, plus vite
## dans les rafales ; un obstacle l'arrête, elle repart avec la rafale suivante dans une
## autre direction libre. Elle n'apparaît et ne disparaît que hors de vue.
func _roll(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"away":
			if c.timer > 0.0:
				return
			c.timer = 1.0
			for attempt in 10:
				var spot: Variant = _pick(_sand_list)
				if spot == null:
					return
				var at := _center(spot)
				if _far_from_view(at, TUMBLEWEED_UNSEEN) and _free_ahead(at, Vector3.RIGHT, 3):
					c.root.position = at.floor()
					c.direction = 1.0
					c.target = Vector3.RIGHT
					c.speed = 0.0
					c.altitude = 0.0
					c.state = &"roll"
					c.timer = _rng.randf_range(6.0, 14.0)
					c.sprite.visible = true
					c.shadow.visible = true
					return
		&"roll":
			var gust := 0.6 + 0.4 * sin(_time * 1.2 - c.root.position.x * 0.01)
			c.speed = move_toward(c.speed, TUMBLEWEED_SPEED * gust, 30.0 * delta)
			if not _free_ahead(c.root.position, c.target, 1):
				# Arrêtée par un obstacle : elle se pose.
				c.state = &"rest"
				c.timer = _rng.randf_range(1.0, 2.5)
				c.speed = 0.0
				return
			c.root.position += c.target * c.speed * delta
			c.phase += c.speed * delta
			# Rebonds : de plus en plus bas entre deux grands bonds.
			c.altitude = floorf(absf(sin(c.phase / 7.0)) * TUMBLEWEED_BOUNCE * (0.5 + 0.5 * absf(sin(c.phase / 23.0))))
			_set_region(c, int(c.phase / 5.0) % 4)
			if c.timer <= 0.0:
				c.state = &"rest"
				c.timer = _rng.randf_range(1.5, 3.0)
		&"rest":
			c.altitude = move_toward(c.altitude, 0.0, 20.0 * delta)
			if c.timer > 0.0:
				return
			# La rafale suivante la pousse dans une direction libre, ou bien elle attend
			# d'être hors de vue pour disparaître.
			for dir in [Vector3(1, 0, 0), Vector3(1, 0, 0.5), Vector3(1, 0, -0.5), Vector3(0.3, 0, 1), Vector3(0.3, 0, -1)]:
				var heading: Vector3 = (dir as Vector3).normalized()
				if _free_ahead(c.root.position, heading, 2):
					c.target = heading
					c.state = &"roll"
					c.timer = _rng.randf_range(4.0, 10.0)
					return
			if _far_from_view(c.root.position, TUMBLEWEED_UNSEEN):
				c.state = &"away"
				c.timer = _rng.randf_range(2.0, 6.0)
				c.sprite.visible = false
				c.shadow.visible = false
			else:
				c.timer = 1.0


## Vrai si les `cells` cases devant `at`, dans la direction `heading`, sont libres (sol ou
## herbes, pas un plateau ni un décor).
func _free_ahead(at: Vector3, heading: Vector3, cells: int) -> bool:
	for k in range(1, cells + 1):
		var p := at + heading * (k * TILE * 0.75)
		var cell := _layout.to_local(Vector2i(floori(p.x / TILE), floori(p.z / TILE)))
		if not _layout.walkable.has(cell) or _layout.is_exit_lane(cell):
			return false
	return true


## Nuage de poussière : des grains de sable qui jaillissent en cercle et retombent.
func _dust(at: Vector3, grains: int, colors: Array = DUST_COLORS) -> void:
	for i in grains:
		var grain := LifeSprites.billboard(LifeSprites.drop_texture(colors[i % colors.size()]))
		grain.position = at + Vector3(0, 1.0, 0)
		add_child(grain)
		var angle := TAU * i / grains + _rng.randf() * 0.5
		var out := Vector3(cos(angle) * 7.0, 0, sin(angle) * 4.0)
		var tween := grain.create_tween()
		tween.tween_method(func(t: float) -> void:
			grain.position = (at + out * t + Vector3(0, 1.0 + 6.0 * 4.0 * t * (1.0 - t), 0)).floor(), 0.0, 1.0, 0.45)
		tween.tween_callback(grain.queue_free)


## Trou au sommet d'un plateau (Taupiqueur) ou petit monticule de sable (Sabelette) : un
## ovale à plat sous l'animal, son fond derrière lui et son bord avant devant, qui cache
## le bas de son corps.
func _add_hole(c: Critter, colors: Array) -> void:
	var width := 18 if c.kind == &"diglett" else 15
	c.collar = _hole_part(colors, width, false)
	c.collar.position = Vector3(0, SPRITE_LIFT, 0)
	c.collar.visible = false
	c.root.add_child(c.collar)
	c.collar.add_child(_hole_part(colors, width, true))


## Fond du trou (tout l'ovale, derrière l'animal) ou son bord avant (le bas de l'ovale,
## devant lui).
func _hole_part(colors: Array, width: int, lip: bool) -> MeshInstance3D:
	var key := [colors, width, lip]
	if not _holes.has(key):
		var image := Image.create(width, HOLE_HEIGHT, false, Image.FORMAT_RGBA8)
		var half := Vector2(width, HOLE_HEIGHT) / 2.0
		for y in HOLE_HEIGHT:
			if lip and y < HOLE_HEIGHT - 2:
				continue
			for x in width:
				var d := ((Vector2(x + 0.5, y + 0.5) - half) / half).length_squared()
				if d <= 1.0:
					image.set_pixel(x, y, colors[0] if d < 0.45 and not lip else colors[1])
		_holes[key] = ImageTexture.create_from_image(image)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, HOLE_HEIGHT)
	var mat := ShaderMaterial.new()
	mat.shader = SPRITE_SHADER
	mat.set_shader_parameter("sheet", _holes[key])
	mat.set_shader_parameter("region", Vector4(0, 0, 1, 1))
	# L'animal est décalé de 2 vers la caméra : le fond passe derrière, le bord devant.
	mat.set_shader_parameter("depth_shift", 3.0 if lip else 1.0)
	mat.set_shader_parameter("upright_depth", false)
	quad.material = mat
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.extra_cull_margin = 64.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
const HOLE_HEIGHT := 6
static var _holes := {}  # couleurs -> texture


static var _tumbleweeds := {}  # couleurs -> texture (quatre images côte à côte)
static func _tumbleweed_texture() -> Texture2D:
	if _tumbleweeds.has(0):
		return _tumbleweeds[0]
	var frame := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		var row: String = TUMBLEWEED[y]
		for x in 9:
			if row[x] == "o":
				frame.set_pixel(x, y, TUMBLEWEED_COLORS[(x + y) % 2])
	var sheet := Image.create(36, 9, false, Image.FORMAT_RGBA8)
	for k in 4:
		sheet.blit_rect(frame, Rect2i(0, 0, 9, 9), Vector2i(k * 9, 0))
		frame.rotate_90(CLOCKWISE)
	_tumbleweeds[0] = ImageTexture.create_from_image(sheet)
	return _tumbleweeds[0]


# --- Montagne -------------------------------------------------------------------------------

## Montagne : le bord avant des falaises qui donnent sur une case libre (d'où tombent
## cailloux, neige et gouttes) et, sur les hautes parois, les fissures des Sorbébé.
func _find_rims() -> void:
	var last_x := {}  # rangée -> x de la dernière fissure
	var cells: Array = cliff_heights.keys()
	cells.sort()
	for cell: Vector2i in cells:
		var front := cell + Vector2i.DOWN
		if not _layout.walkable.has(front) or _layout.is_exit_lane(front):
			continue
		var height: float = cliff_heights[cell]
		var world := _layout.to_world(cell)
		var rim := Vector3((world.x + 0.5) * TILE, _ground + height, (world.y + 1) * TILE + 1.0)
		_rims.append(rim)
		if _layout.biome.fauna.has(&"vanillite") and height >= CREVICE_MIN_HEIGHT and cell.x - int(last_x.get(cell.y, -99)) >= CREVICE_SPACING \
				and _rng.randf() < 0.5:
			last_x[cell.y] = cell.x
			_crevices.append(Vector3(rim.x + _rng.randf_range(-4, 4), _ground + floorf(height * 0.55), rim.z).floor())


## Fissures des parois : une fente sombre, dessinée sur la paroi.
func _add_crevices() -> void:
	for at in _crevices:
		var crack := Sprite3D.new()
		crack.name = "Crevice"
		crack.texture = _crevice_texture()
		crack.pixel_size = 1.0
		crack.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		crack.shaded = false
		crack.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		crack.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		# Un peu en avant de la paroi : penché vers la caméra, le bas ne rentre pas dedans.
		crack.position = at + Vector3(0, 0, CREVICE_OUT)
		add_child(crack, true)


static var _crevice_tex: Texture2D
static func _crevice_texture() -> Texture2D:
	if _crevice_tex == null:
		var image := Image.create(CREVICE[0].length(), CREVICE.size(), false, Image.FORMAT_RGBA8)
		for y in CREVICE.size():
			var row: String = CREVICE[y]
			for x in row.length():
				if row[x] != ".":
					image.set_pixel(x, y, CREVICE_COLORS[0] if row[x] == "o" else CREVICE_COLORS[1])
		_crevice_tex = ImageTexture.create_from_image(image)
	return _crevice_tex


## Obalie : posé sur une terrasse, il regarde autour de lui, puis roule de quelques cases
## le long de la terrasse en rebondissant, et se pose plus loin.
func _tumble(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0 or _top_cells.is_empty():
				return
			c.timer = 1.0
			var cells: Array = _top_cells.keys()
			for attempt in 8:
				var cell: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
				var at: Vector3 = _top_cells[cell]
				if _far_from_view(at, SPHEAL_UNSEEN) and not _busy.has(cell):
					_busy[cell] = c
					c.spot = cell
					c.root.position = at
					c.flipped = _rng.randf() < 0.5
					c.state = &"sit"
					c.timer = _rng.randf_range(2.0, 5.0)
					c.direction = _rng.randf_range(0.8, 1.6)
					c.phase = 0.0
					c.speed = _rng.randi_range(3, 6)
					c.sprite.visible = true
					c.shadow.visible = true
					_set_region(c, 0)
					return
		&"sit":
			_look_around(c, delta)
			c.altitude = 0.0
			if c.timer > 0.0:
				return
			# Après quelques roulades, il disparaît s'il est hors de vue (il ira ailleurs).
			if c.speed <= 0.0 and _far_from_view(c.root.position, SPHEAL_UNSEEN):
				_busy.erase(c.spot)
				c.state = &"hidden"
				c.timer = _rng.randf_range(3.0, 8.0)
				c.sprite.visible = false
				c.shadow.visible = false
				return
			var cell: Vector2i = c.spot
			var height: float = cliff_heights[cell]
			var dir := Vector2i.RIGHT if _rng.randf() < 0.5 else Vector2i.LEFT
			var steps := 0
			for k in range(1, _rng.randi_range(2, 5) + 1):
				var next := cell + dir * k
				if not _top_cells.has(next) or absf(float(cliff_heights[next]) - height) > 0.5 or _busy.has(next):
					break
				steps = k
			c.timer = _rng.randf_range(1.5, 4.0)
			if steps == 0:
				return
			_busy.erase(c.spot)
			c.spot = cell + dir * steps
			_busy[c.spot] = c
			c.target = _top_cells[c.spot]
			c.state = &"roll"
			c.speed -= 1.0
		&"roll":
			var before := c.root.position
			c.root.position = c.root.position.move_toward(c.target, SPHEAL_SPEED * delta)
			c.phase += absf(c.root.position.x - before.x)
			# Il roule : il se retourne à chaque demi-tour, et rebondit sur les cailloux.
			var flip := int(c.phase / 6.0) % 2 == 0
			if flip != c.flipped:
				c.flipped = flip
				_set_region(c, 0)
			c.altitude = floorf(absf(sin(c.phase / 6.0 * PI)) * 3.0)
			if c.root.position.is_equal_approx(c.target):
				c.state = &"sit"
				c.altitude = 0.0
				c.timer = _rng.randf_range(2.0, 5.0)
				_dust(c.root.position, 3, SNOW_COLORS)


## Sorbébé : il apparaît en fondu devant une fissure de paroi, en glissant de côté, flotte
## doucement en boucle devant la paroi, bien au-dessus du sol, en se balançant, puis s'en
## va en glissant de côté et en s'effaçant (fondu en trame de pixels).
func _float_out(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var free: Array[Vector3] = []
			for at in _crevices:
				if not _busy.has(at):
					free.append(at)
			if free.is_empty():
				c.timer = 3.0
				return
			c.spot = free[_rng.randi_range(0, free.size() - 1)]
			_busy[c.spot] = c
			c.since = _time
			# Il arrive par la gauche ou par la droite.
			c.direction = -1.0 if _rng.randf() < 0.5 else 1.0
			c.state = &"out"
			c.timer = _rng.randf_range(4.0, 8.0)
			_set_fade(c, 0.0)
			c.sprite.visible = true
		&"out", &"leave":
			var t := _time - c.since
			var before := c.root.position
			var fly := _float_path(c, t)
			var shown := 1.0
			if c.state == &"out":
				var k := minf(1.0, t / VANILLITE_FADE)
				shown = k
				fly.x += c.direction * VANILLITE_SLIDE * (1.0 - smoothstep(0.0, 1.0, k))
				if c.timer <= 0.0:
					# Il repart du côté où il allait.
					c.state = &"leave"
					c.angle = _time
					c.speed = signf(cos(t * VANILLITE_LOOP + c.phase)) if cos(t * VANILLITE_LOOP + c.phase) != 0.0 else 1.0
			else:
				var k := minf(1.0, (_time - c.angle) / VANILLITE_FADE)
				shown = 1.0 - k
				fly.x += c.speed * VANILLITE_SLIDE * smoothstep(0.0, 1.0, k)
				if k >= 1.0:
					_busy.erase(c.spot)
					c.state = &"hidden"
					c.timer = _rng.randf_range(4.0, 10.0)
					c.sprite.visible = false
					c.shadow.visible = false
					return
			_set_fade(c, shown)
			c.root.position = Vector3(floorf(fly.x), _ground, floorf(fly.z))
			# Il flotte : un léger balancement d'un pixel.
			c.altitude = floorf(fly.y - _ground - SPRITE_LIFT + sin(_time * 2.2 + c.phase))
			_face(c, c.root.position.x - before.x)


## Boucle en huit devant la fissure, toujours bien en avant de la paroi.
func _float_path(c: Critter, t: float) -> Vector3:
	var crevice: Vector3 = c.spot
	return crevice + Vector3(sin(t * VANILLITE_LOOP + c.phase) * 16.0, sin(t * VANILLITE_LOOP * 2.0 + c.phase) * 3.0,
		CREVICE_OUT + 9.0 + 3.0 * sin(t * 0.6))


## Part visible du sprite (0 : effacé, 1 : plein), en trame de pixels (voir
## sprite_fade_discard dans shaders/pixel_sprite.gdshaderinc) ; l'ombre ne se montre qu'à
## moitié apparu.
func _set_fade(c: Critter, shown: float, shadow := true) -> void:
	c.material.set_shader_parameter("fade_amount", 1.0 - shown)
	c.shadow.visible = shadow and shown >= 0.5


## Rafale : la neige file à l'horizontale à travers l'écran, et des crêtes proches s'envole
## une poudrerie.
func _gust() -> void:
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	if focus == null:
		return
	var f: Vector3 = focus
	for i in _rng.randi_range(14, 22):
		# Un petit trait couché par le vent : blanc devant, bleuté derrière (lisible sur la
		# neige comme sur la roche).
		var flake := LifeSprites.billboard(LifeSprites.drop_texture(SNOW_COLORS[0]))
		flake.texture = _streak_texture()
		var start := Vector3(f.x - GUST_REACH + _rng.randf_range(-60, 60), _ground + _rng.randf_range(3, 44),
			f.z + _rng.randf_range(-200, 150))
		flake.position = start.floor()
		add_child(flake)
		var wobble := _rng.randf() * TAU
		var tween := flake.create_tween()
		tween.tween_method(func(t: float) -> void:
			flake.position = (start + Vector3(t * GUST_REACH * 2.0, sin(t * 9.0 + wobble) * 3.0 - t * 6.0, 0)).floor(),
			0.0, 1.0, _rng.randf_range(2.0, 3.0))
		tween.tween_callback(flake.queue_free)
	var near: Array[Vector3] = []
	for rim in _rims:
		if Vector2(rim.x - f.x, rim.z - f.z).length() < LEAF_VIEW:
			near.append(rim)
	for k in mini(2, near.size()):
		var rim: Vector3 = near[_rng.randi_range(0, near.size() - 1)]
		for i in 4:
			var flake := LifeSprites.billboard(LifeSprites.drop_texture(SNOW_COLORS[i % 2]))
			var start := rim + Vector3(_rng.randf_range(-6, 6), 1.0, -_rng.randf_range(1, 8))
			flake.position = start.floor()
			add_child(flake)
			var drift := Vector3(_rng.randf_range(30, 60), _rng.randf_range(8, 18), 0)
			var tween := flake.create_tween()
			tween.tween_interval(i * 0.08)
			tween.tween_method(func(t: float) -> void:
				flake.position = (start + drift * t).floor(), 0.0, 1.0, _rng.randf_range(0.9, 1.4))
			tween.tween_callback(flake.queue_free)


## Une chute du haut d'une falaise, près de la caméra : quelques cailloux qui rebondissent,
## un paquet de neige qui s'écrase, ou une goutte qui fait un rond au sol.
func _cliff_fall() -> void:
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	if focus == null or _rims.is_empty():
		return
	var f: Vector3 = focus
	var near: Array[Vector3] = []
	for rim in _rims:
		if Vector2(rim.x - f.x, rim.z - f.z).length() < LEAF_VIEW:
			near.append(rim)
	if near.is_empty():
		return
	var rim: Vector3 = near[_rng.randi_range(0, near.size() - 1)] + Vector3(_rng.randf_range(-6, 6), 0, 0)
	var ground := Vector3(rim.x, _ground, rim.z + 2.0)
	var roll := _rng.randf()
	var colors: Array = PEBBLE_COLORS if roll < 0.15 else (SNOW_COLORS if roll < 0.6 else [DRIP_COLOR])
	var count := 1 if colors.size() == 1 else _rng.randi_range(1, 2)
	var fall := sqrt(2.0 * (rim.y - _ground) / FALL_GRAVITY)
	for i in count:
		var bit := LifeSprites.billboard(LifeSprites.drop_texture(colors[i % colors.size()]))
		var start := rim + Vector3(_rng.randf_range(-2, 2), 0, 0)
		bit.position = start.floor()
		add_child(bit)
		var tween := bit.create_tween()
		tween.tween_interval(i * 0.06)
		tween.tween_method(func(t: float) -> void:
			bit.position = Vector3(start.x, start.y - 0.5 * FALL_GRAVITY * t * t, start.z + t * 3.0).floor(), 0.0, fall, fall)
		if colors == PEBBLE_COLORS:
			# Un petit rebond en avant, puis il s'arrête.
			var landed := Vector3(start.x, _ground + 1.0, start.z + fall * 3.0)
			var hop := Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(2, 5))
			tween.tween_method(func(t: float) -> void:
				bit.position = (landed + hop * t + Vector3(0, 4.0 * 4.0 * t * (1.0 - t), 0)).floor(), 0.0, 1.0, 0.3)
			tween.tween_interval(0.6)
		tween.tween_callback(bit.queue_free)
	var land := get_tree().create_timer(fall) if is_inside_tree() else null
	if land != null:
		land.timeout.connect(func() -> void:
			if colors == SNOW_COLORS:
				_dust(ground, 3, SNOW_COLORS)
			elif colors.size() == 1:
				LifeSprites.ripple(self, ground, WATER_RING))


static var _streak: Texture2D
static func _streak_texture() -> Texture2D:
	if _streak == null:
		var image := Image.create(6, 1, false, Image.FORMAT_RGBA8)
		for x in 6:
			image.set_pixel(x, 0, Color(0.5, 0.64, 0.95) if x < 3 else SNOW_COLORS[0])
		_streak = ImageTexture.create_from_image(image)
	return _streak


# --- Cimetière ------------------------------------------------------------------------------

## Tombes (décors 3D qui ne plient pas au vent et ne cachent rien) : le milieu de leur
## façade, au sol, quand elle donne sur une case libre.
func _find_tombs() -> void:
	for entry in _layout.props:
		var prop: ExpeditionProp = entry["prop"]
		if prop.mesh == null or prop.sway > 0.0 or prop.hideout > 0.0:
			continue
		var cell: Vector2i = entry["cell"]
		var front := cell + Vector2i(prop.footprint.x / 2, prop.footprint.y)
		# Sur le dallage : dans les hautes herbes, la bougie serait cachée.
		if not _layout.walkable.has(front) or _layout.is_exit_lane(front) or _layout.encounter.has(front):
			continue
		var world := _layout.to_world(cell)
		_tombs.append(Vector3((world.x + prop.footprint.x / 2.0) * TILE, _ground, (world.y + prop.footprint.y) * TILE))
	_tombs.sort()


## Devant des tombes, une bougie (flamme qui vacille, halo chaud au sol) ; au bout des
## grands murs, une toile d'araignée dans le coin.
func _add_tomb_details() -> void:
	for front in _tombs:
		var roll := _rng.randf()
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var at := front + Vector3(side * _rng.randf_range(6, 18), 0, 3.0)
		if roll < _layout.biome.candles:
			_add_candle(at.floor())
	if not _layout.biome.tomb_details:
		return
	# Bouts de murs : une case de paroi qui donne sur une case libre, sans paroi de même
	# façade à gauche (ou à droite).
	for cell: Vector2i in cliff_heights:
		var front := cell + Vector2i.DOWN
		if not _layout.walkable.has(front) or _layout.is_exit_lane(front) or _rng.randf() > 0.5:
			continue
		for dir in [-1, 1]:
			var next: Vector2i = cell + Vector2i(dir, 0)
			if cliff_heights.has(next) and _layout.walkable.has(next + Vector2i.DOWN):
				continue
			var world := _layout.to_world(cell)
			var web := _static_sprite(COBWEB, [COBWEB_COLOR])
			web.name = "Cobweb"
			web.flip_h = dir > 0
			var x: float = (world.x + (0.0 if dir < 0 else 1.0)) * TILE - dir * 4.0
			web.position = Vector3(x, _ground + floorf(float(cliff_heights[cell]) * 0.72), (world.y + 1) * TILE + 3.0)
			add_child(web, true)


## Bougie : un sprite de deux images (la flamme penche d'un côté puis de l'autre) et un
## halo chaud posé à plat au sol, qui vacille et pulse lentement.
func _add_candle(at: Vector3) -> void:
	var rows: Array = []
	for y in CANDLE[0].size():
		rows.append(CANDLE[0][y] + CANDLE[1][y])
	var candle := _static_sprite(rows, CANDLE_COLORS)
	candle.name = "Candle"
	candle.hframes = 2
	candle.position = at + Vector3(0, CANDLE[0].size() / 2.0, 0)
	add_child(candle, true)
	var plane := PlaneMesh.new()
	plane.size = Vector2(CANDLE_GLOW_SIZE)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _glow_texture()
	mat.albedo_color = CANDLE_GLOW
	var glow := MeshInstance3D.new()
	glow.name = "CandleGlow"
	glow.mesh = plane
	glow.material_override = mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = at + Vector3(0, 0.6, 0)
	add_child(glow, true)
	_candles.append([candle, mat, _rng.randf() * TAU])


## Vacillement des bougies : la flamme change d'image et le halo d'intensité par à-coups
## (huit fois par seconde), sur une lente pulsation.
func _flicker_candles() -> void:
	var tick := int(_time * 8.0)
	for entry in _candles:
		var candle: Sprite3D = entry[0]
		var mat: StandardMaterial3D = entry[1]
		var phase: float = entry[2]
		var noise := fmod(sin(float(tick) * 12.9898 + phase * 78.233) * 43758.5453, 1.0)
		candle.frame = 1 if absf(noise) > 0.6 else 0
		var strength := 0.8 + 0.2 * sin(_time * 0.8 + phase) - 0.12 * absf(noise)
		mat.albedo_color = Color(CANDLE_GLOW.r * strength, CANDLE_GLOW.g * strength, CANDLE_GLOW.b * strength, 1.0)


## Halo : trois anneaux en marches, du plus vif au plus pâle.
static var _glow: Texture2D
static func _glow_texture() -> Texture2D:
	if _glow == null:
		var size := CANDLE_GLOW_SIZE
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		var half := Vector2(size) / 2.0
		for y in size.y:
			for x in size.x:
				var d := ((Vector2(x + 0.5, y + 0.5) - half) / half).length()
				var v := 1.0 if d < 0.3 else (0.55 if d < 0.6 else (0.25 if d < 1.0 else 0.0))
				image.set_pixel(x, y, Color(v, v, v, 1.0))
		_glow = ImageTexture.create_from_image(image)
	return _glow


## Petit sprite fixe, face à l'écran, dessiné d'après des lignes de caractères (une lettre
## par couleur : a, b, c... dans l'ordre de `colors`).
func _static_sprite(rows: Array, colors: Array) -> Sprite3D:
	var key := [rows, colors]
	if not _statics.has(key):
		var width := 0
		for row: String in rows:
			width = maxi(width, row.length())
		var image := Image.create(width, rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				var k := "abcdefgh".find(row[x])
				if k >= 0 and k < colors.size():
					image.set_pixel(x, y, colors[k])
		_statics[key] = ImageTexture.create_from_image(image)
	var sprite := Sprite3D.new()
	sprite.texture = _statics[key]
	sprite.pixel_size = 1.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return sprite
static var _statics := {}


## Fantominus : il apparaît en fondu le long d'un grand mur, comme s'il en sortait, le
## longe en flottant au-dessus des têtes, et s'efface comme s'il y rentrait.
func _haunt(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0 or _rims.is_empty():
				return
			var rim: Vector3 = _rims[_rng.randi_range(0, _rims.size() - 1)]
			c.direction = -1.0 if _rng.randf() < 0.5 else 1.0
			c.home = Vector3(rim.x - c.direction * GASTLY_PATH / 2.0, _ground, rim.z + 6.0)
			c.flipped = c.direction > 0.0
			_set_region(c, 0)
			c.since = _time
			c.speed = _rng.randf_range(GASTLY_TIME.x, GASTLY_TIME.y)
			c.state = &"drift"
			c.sprite.visible = true
		&"drift":
			var k := (_time - c.since) / c.speed
			if k >= 1.0:
				c.state = &"hidden"
				c.timer = _rng.randf_range(4.0, 10.0)
				c.sprite.visible = false
				return
			c.root.position = (c.home + Vector3(c.direction * GASTLY_PATH * k, 0, 0)).floor()
			c.altitude = floorf(GASTLY_ALTITUDE + sin(_time * 1.8 + c.phase) * 2.0)
			_set_fade(c, minf(1.0, minf(k, 1.0 - k) / 0.2), false)


## Feuforêve : apparaît en fondu au-dessus d'une tombe, y flotte en se balançant et en
## regardant autour d'elle, puis s'efface et va hanter une autre tombe.
func _hover_tomb(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var free: Array[Vector3] = []
			for tomb in _tombs:
				if not _busy.has(tomb):
					free.append(tomb)
			if free.is_empty():
				c.timer = 3.0
				return
			c.spot = free[_rng.randi_range(0, free.size() - 1)]
			_busy[c.spot] = c
			c.home = c.spot
			c.home.z -= 10.0
			c.since = _time
			c.timer = _rng.randf_range(5.0, 9.0)
			c.state = &"in"
			c.sprite.visible = true
		&"in", &"stay", &"out":
			var t := _time - c.since
			c.root.position = (c.home + Vector3(sin(t * 0.7 + c.phase) * 6.0, 0, 0)).floor()
			c.altitude = floorf(MISDREAVUS_ALTITUDE + sin(t * 1.6 + c.phase) * 2.0)
			if c.state == &"in":
				_set_fade(c, minf(1.0, t / GHOST_FADE))
				if t >= GHOST_FADE:
					c.state = &"stay"
			elif c.state == &"stay":
				_look_around(c, delta)
				if c.timer <= 0.0:
					c.state = &"out"
					c.angle = _time
			else:
				var k := (_time - c.angle) / GHOST_FADE
				_set_fade(c, maxf(0.0, 1.0 - k))
				if k >= 1.0:
					_busy.erase(c.spot)
					c.state = &"hidden"
					c.timer = _rng.randf_range(3.0, 8.0)
					c.sprite.visible = false
					c.shadow.visible = false


## Feu follet : apparaît en fondu entre les tombes, dérive lentement en vacillant, puis
## s'efface et réapparaît ailleurs.
func _wander_wisp(c: Critter, delta: float) -> void:
	c.timer -= delta
	_set_region(c, int(_time * 5.0 + c.phase) % 2)
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var spot: Variant = _pick(_sand_list)
			if spot == null:
				c.timer = 3.0
				return
			# Près de ce que regarde la caméra (sinon on ne les verrait presque jamais), devant
			# une tombe de préférence.
			var near: Array[Vector3] = []
			var focus: Variant = LifeSprites.view_focus(self, _ground)
			for tomb in _tombs:
				if focus == null or Vector2(tomb.x - (focus as Vector3).x, tomb.z - (focus as Vector3).z).length() < LEAF_VIEW:
					near.append(tomb)
			if not _free_at(_center(spot)):
				c.timer = 0.3
				return
			c.home = _center(spot)
			if not near.is_empty() and _rng.randf() < 0.8:
				for attempt in 6:
					var at := near[_rng.randi_range(0, near.size() - 1)] + Vector3(_rng.randf_range(-24, 24), 0, _rng.randf_range(2, 10))
					if _free_at(at):
						c.home = at
						break
			c.root.position = c.home.floor()
			c.target = c.home
			c.since = _time
			c.speed = _rng.randf_range(5.0, 9.0)
			c.state = &"drift"
			c.sprite.visible = true
		&"drift":
			var t := _time - c.since
			if c.root.position.distance_to(c.target) < 1.0:
				# Il reste au-dessus des cases libres (sinon un mur le cacherait).
				for attempt in 6:
					var next := c.home + Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-10, 10))
					if _free_at(next):
						c.target = next
						break
			c.root.position = c.root.position.move_toward(c.target, WISP_SPEED * delta)
			c.altitude = floorf(WISP_ALTITUDE + sin(t * 2.0 + c.phase) * 3.0)
			var k := minf(t / GHOST_FADE, (c.speed - t) / GHOST_FADE)
			_set_fade(c, clampf(k, 0.0, 1.0), false)
			if t >= c.speed:
				c.state = &"hidden"
				c.timer = _rng.randf_range(2.0, 6.0)
				c.sprite.visible = false


## Une feuille morte glisse sur le dallage près de la caméra, poussée par un souffle, en
## sautillant et en se retournant, puis s'arrête et disparaît.
func _ground_leaf() -> void:
	var focus: Variant = LifeSprites.view_focus(self, _ground)
	if focus == null or _sand_list.is_empty():
		return
	var f: Vector3 = focus
	for attempt in 8:
		var at := _center(_sand_list[_rng.randi_range(0, _sand_list.size() - 1)])
		var run := _rng.randf_range(36.0, 80.0)
		# Visible du début à la fin de sa glissade (pas derrière un grand mur).
		if Vector2(at.x - f.x, at.z - f.z).length() > LEAF_VIEW or not _free_at(at) or not _free_at(at + Vector3(run, 0, 0)):
			continue
		var colors: Array = GROUND_LEAF_COLORS[_rng.randi_range(0, GROUND_LEAF_COLORS.size() - 1)]
		var leaf := Sprite3D.new()
		leaf.name = "DeadLeaf"
		leaf.texture = LifeSprites.leaf(colors, 0)
		leaf.pixel_size = 1.0
		leaf.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		leaf.shaded = false
		leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		leaf.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		var start := at + Vector3(_rng.randf_range(-8, 8), 1.5, _rng.randf_range(-6, 6))
		leaf.position = start.floor()
		add_child(leaf, true)
		var time := _rng.randf_range(2.5, 4.5)
		var tween := leaf.create_tween()
		tween.tween_method(func(t: float) -> void:
			var eased := 1.0 - (1.0 - t) * (1.0 - t)
			var hop := absf(sin(t * 9.0)) * 2.0 * (1.0 - t)
			leaf.position = (start + Vector3(run * eased, hop, sin(t * 4.0) * 2.0)).floor()
			leaf.texture = LifeSprites.leaf(colors, int(t * 10.0) % 2), 0.0, 1.0, time)
		tween.tween_interval(1.5)
		tween.tween_callback(leaf.queue_free)
		return


static func _wisp_texture() -> Texture2D:
	if _wisps == null:
		var image := Image.create(WISP_SIZE.x * WISP.size(), WISP_SIZE.y, false, Image.FORMAT_RGBA8)
		for frame in WISP.size():
			var rows: Array = WISP[frame]
			for y in rows.size():
				var row: String = rows[y]
				for x in row.length():
					var k := "abc".find(row[x])
					if k >= 0:
						image.set_pixel(frame * WISP_SIZE.x + x, y, WISP_COLORS[k])
		_wisps = ImageTexture.create_from_image(image)
	return _wisps


## Vrai si le point (monde) est au-dessus d'une case libre, sans mur juste devant (côté
## caméra) : le haut d'un grand mur cache ce qui est derrière lui sur plusieurs cases.
func _free_at(at: Vector3) -> bool:
	var cell := _layout.to_local(Vector2i(floori(at.x / TILE), floori(at.z / TILE)))
	if not _layout.walkable.has(cell):
		return false
	for dy in range(1, WALL_SHADE_CELLS + 1):
		if cliff_heights.has(cell + Vector2i(0, dy)):
			return false
	return true
