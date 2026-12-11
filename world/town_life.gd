class_name TownLife
extends Node3D
## Vie d'ambiance d'une ville (carte GameMap) : des Pokémon de ville hors d'atteinte, de la
## fumée aux cheminées, des feuilles qui tombent des arbres et des fleurs qui ondulent au
## bord des chemins. Purement décorative : rien ne bloque une case, et chaque ordinateur
## l'anime de son côté (comme AmbientFauna dans les expéditions). À placer sous la carte.
##
## Les places se trouvent toutes seules, d'après le décor : un rayon lancé du ciel sur
## chaque case donne le dessus de ce qui s'y trouve (toit, muret, eau), et les cases que
## l'on peut atteindre à pied depuis les cases de départ de la carte sont écartées.
## - pidove : picore sur un toit, un réverbère ou un muret ; s'envole quand on s'approche,
##   puis revient se poser ailleurs un peu plus tard.
## - purrloin : dort sur un toit (« z ») ; se réveille et se tourne quand on passe près.
## - patrat : sort de derrière un arbre en se glissant de côté, regarde à droite et à
##   gauche, puis s'y cache et ressort plus loin.
## - wingull : tourne en larges cercles au large, au-dessus de la pleine mer, loin du
##   quai ; son ombre glisse sur l'eau. De temps en temps, il part tourner un peu plus loin.
## - ducklett : nage le long du quai en laissant des ronds dans l'eau, bien sorti de
##   l'eau, avec un petit sillage d'écume.

const TILE := GameConfig.TILE
const SPRITE_LIFT := 2.0
## Au-dessus du sol le plus proche que l'on peut atteindre, à partir de quand un dessus de
## décor est une perche (toit, muret).
const PERCH_RISE := 20.0
## Distance (en unités) à laquelle le joueur fait s'envoler un Poichigeon ou réveille
## Chacripan.
const SHY_DISTANCE := 3.0 * TILE
## Les Pokémon et les effets ne vivent qu'autour de ce qu'on voit.
const VIEW_RADIUS := 260.0
## Les Goélise tournent au large : à au moins tant de cases du quai.
const OFFSHORE_CELLS := 6
const OFFSHORE_STEP := 32.0
## Couaneton : part du corps hors de l'eau, et son sillage d'écume.
const DUCKLETT_REVEAL := 0.85
const WAKE := [[".a.aaa.a.", "..aaaaa.."], ["a.aaa.a..", ".aaaaa..."]]
const WAKE_COLORS := {"a": Color(0.94, 0.98, 1.0)}

const FEATHER_COLORS := [Color(0.92, 0.92, 0.9), Color(0.62, 0.62, 0.66)]
const WATER_RING := Color(0.85, 0.95, 1.0)
const LEAF_COLORS := [[Color8(184, 232, 112), Color8(104, 160, 72)], [Color8(208, 240, 136), Color8(128, 184, 80)]]
const ZZZ := [["aaa", ".a.", "aaa"]]
const ZZZ_COLORS := {"a": Color(0.42, 0.5, 0.78)}
## Touffe de fleurs du bord des chemins (deux variantes de couleur).
const FLOWER := [[".a...", "aba.a", ".a.ab", "cdc.a", ".c.c."]]
const FLOWER_COLORS := [
	{"a": Color8(248, 136, 152), "b": Color8(255, 232, 120), "c": Color8(88, 160, 72), "d": Color8(120, 192, 88)},
	{"a": Color8(255, 240, 248), "b": Color8(255, 216, 96), "c": Color8(88, 160, 72), "d": Color8(120, 192, 88)},
]

@export var pidoves := 3
@export var patrats := 2
@export var wingulls := 3
@export var purrloin := true
@export var ducklett := true
@export var falling_leaves := true
## Cases autour desquelles chercher une cheminée (le point le plus haut du décor).
@export var chimneys: Array[Vector2i] = []
## Cases (hors des chemins) où pousse une touffe de fleurs.
@export var flower_cells: Array[Vector2i] = []

## Un Pokémon : ses nœuds et son état.
class Critter:
	var kind: StringName
	var root: Node3D
	var sprite: MeshInstance3D
	var material: ShaderMaterial
	var quad: QuadMesh
	var shadow: MeshInstance3D
	var sheet_size := Vector2.ONE
	var size := Vector2.ONE  # largeur, hauteur utile (sans les lignes vides)
	var top := 0.0
	var flipped := false
	var reveal := 1.0
	var altitude := 0.0
	var slide := 0.0
	var state := &"idle"
	var timer := 0.0
	var phase := 0.0
	var spot: Variant  # perche ou cachette occupée
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 0.0
	var center := Vector3.ZERO
	var angle := 0.0
	var radius := 0.0
	var heading := 1.0  # Couaneton : 1 vers `to`, -1 vers `from`

var _map: GameMap
var _ready_scan := false
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _critters: Array[Critter] = []
var _reachable := {}  # case -> vrai
var _rect := Rect2i()
## Perches : dessus des toits et des murets.
var _perches: Array[Vector3] = []
## Haut des réverbères (Poichigeon seulement).
var _posts: Array[Vector3] = []
## Pleine mer, loin de tout ce que l'on atteint à pied : là où tournent les Goélise.
var _offshore: Array[Vector3] = []
var _water: Array[Vector3] = []
var _swim: Array[Vector3] = []  # extrémités du trajet de Couaneton
var _trees: Array[Vector3] = []
var _chimney_tops: Array[Vector3] = []
var _busy := {}
var _leaf_timer := 1.0
var _smoke_timer := 0.5
var _leaves := 0


func _ready() -> void:
	_map = _find_map()
	_rng.seed = hash(name)


func _find_map() -> GameMap:
	var node := get_parent()
	while node != null and not node is GameMap:
		node = node.get_parent()
	return node as GameMap


## Vrai une fois les places trouvées et les Pokémon posés.
func is_ready() -> bool:
	return _ready_scan


func critters() -> Array[Critter]:
	return _critters


## Perches : dessus des toits et des murets, puis haut des réverbères.
func perches() -> Array[Vector3]:
	return _perches + _posts


func reachable(cell: Vector2i) -> bool:
	return _reachable.has(cell)


func _physics_process(_delta: float) -> void:
	# Les rayons ont besoin que les volumes du décor soient enregistrés : on cherche les
	# places au premier pas de physique où la carte est affichée.
	if _ready_scan or _map == null or not is_visible_in_tree():
		return
	_ready_scan = true
	set_physics_process(false)
	scan()


## Trouve les places et pose les Pokémon (appelé tout seul ; public pour les tests).
func scan() -> void:
	_ready_scan = true
	_find_rect()
	_find_reachable()
	_find_tops()
	_find_port_objects()
	_find_trees()
	_find_chimneys()
	_add_flowers()
	for i in pidoves:
		_add_critter(&"pidove")
	if purrloin:
		_add_critter(&"purrloin")
	for i in patrats:
		_add_critter(&"patrat")
	for i in wingulls:
		_add_critter(&"wingull")
	if ducklett:
		_add_critter(&"ducklett")


# --- Places ---------------------------------------------------------------------------------

func _find_rect() -> void:
	for zone in _map.zones():
		if zone is TownBackdrop:
			continue
		var g: MapGrid = zone.grid()
		if g != null:
			_rect = g.rect() if not _rect.has_area() else _rect.merge(g.rect())


## Cases que l'on atteint à pied depuis les cases de départ.
func _find_reachable() -> void:
	var todo: Array[Vector2i] = []
	for c in _map.spawn_cells:
		if not _reachable.has(c):
			_reachable[c] = true
			todo.append(c)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not _reachable.has(n) and _rect.has_point(n) and _map.can_move(c, n):
				_reachable[n] = true
				todo.append(n)


func _ray_down(x: float, z: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 800, z), Vector3(x, -300, z), MapMaterials.VISION_LAYER)
	return space.intersect_ray(query)


## Hauteur du sol atteignable le plus proche (à 2 cases au plus), ou null.
func _near_ground(cell: Vector2i) -> Variant:
	for r in range(1, 3):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := cell + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and _reachable.has(n):
					return _map.height(n)
	return null


## Dessus des toits et des murets (perches), et l'eau.
func _find_tops() -> void:
	var taken := {}
	for y in range(_rect.position.y, _rect.end.y):
		for x in range(_rect.position.x, _rect.end.x):
			var cell := Vector2i(x, y)
			if _reachable.has(cell):
				continue
			var cx := x * TILE + TILE / 2.0
			var cz := y * TILE + TILE / 2.0
			var hit := _ray_down(cx, cz)
			if hit.is_empty():
				continue
			var top: float = (hit["position"] as Vector3).y
			var ground: Variant = _near_ground(cell)
			if ground == null:
				continue
			var body := hit["collider"] as Node
			var owner_node := body.get_parent() if body != null else null
			if owner_node is MapObject3D and (owner_node as MapObject3D).water_glint > 0.0:
				_water.append(Vector3(cx, top, cz))
				continue
			if top - float(ground) < PERCH_RISE:
				continue
			# Dessus plat : les quatre côtés de la case sont à la même hauteur.
			var flat := true
			for o in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, -5), Vector2(0, 5)]:
				var side := _ray_down(cx + o.x, cz + o.y)
				if side.is_empty() or absf((side["position"] as Vector3).y - top) > 1.5:
					flat = false
					break
			if not flat:
				continue
			# Vu en plongée, ce qui est en hauteur s'affiche plus haut à l'écran, devant les
			# cases au nord : aucune ne doit être atteignable, sinon il aurait l'air d'être
			# sur le chemin.
			var over := false
			var shift := ceili((top - float(ground)) * 0.71 / TILE) + 1
			for k in range(1, shift + 1):
				if _reachable.has(cell + Vector2i(0, -k)):
					over = true
					break
			if over:
				continue
			# Des perches espacées (pas deux cases voisines).
			var crowded := false
			for d in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
				if taken.has(cell + d):
					crowded = true
			if crowded:
				continue
			taken[cell] = true
			_perches.append(Vector3(cx, top, cz).round())
	# Trajet de Couaneton : la plus longue file d'eau d'est en ouest.
	var water_at := {}
	for w in _water:
		water_at[Vector2i(int(w.x), int(w.z))] = true
	var rows := {}
	for w in _water:
		# Bien en vue : de l'eau aussi devant lui, au sud (pas contre un bateau ou un ponton).
		if not water_at.has(Vector2i(int(w.x), int(w.z) + TILE)):
			continue
		var key := int(w.z)
		if not rows.has(key):
			rows[key] = []
		rows[key].append(w)
	var best: Array = []
	for key in rows:
		var row: Array = rows[key]
		row.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
		var run: Array = [row[0]]
		for i in range(1, row.size()):
			if (row[i] as Vector3).x - (run[-1] as Vector3).x <= TILE + 0.5:
				run.append(row[i])
			else:
				if run.size() > best.size():
					best = run
				run = [row[i]]
		if run.size() > best.size():
			best = run
	if best.size() >= 4:
		_swim.append(best[0])
		_swim.append(best[-1])


## Réverbères où se posent les Poichigeon, et pleine mer (d'après l'eau du port, qui
## s'étend au-delà des quais).
func _find_port_objects() -> void:
	for node in _map.find_children("*", "MapObject3D", true, false):
		var obj := node as MapObject3D
		if String(obj.name).begins_with("Lamppost"):
			_posts.append(_top_of(obj).round())
		elif obj.water_glint > 0.0:
			var box := obj.global_transform * obj.get_aabb()
			var z := box.position.z + OFFSHORE_STEP / 2.0
			while z < box.end.z:
				var x := box.position.x + OFFSHORE_STEP / 2.0
				while x < box.end.x:
					var hit := _ray_down(x, z)
					var body := hit.get("collider") as Node
					if body != null and body.get_parent() == obj and _far_from_land(x, z):
						_offshore.append(Vector3(x, (hit["position"] as Vector3).y, z))
					x += OFFSHORE_STEP
				z += OFFSHORE_STEP


## Vrai si aucune case atteignable n'est à moins de OFFSHORE_CELLS cases.
func _far_from_land(x: float, z: float) -> bool:
	var center := Vector2i(floori(x / TILE), floori(z / TILE))
	for dy in range(-OFFSHORE_CELLS, OFFSHORE_CELLS + 1):
		for dx in range(-OFFSHORE_CELLS, OFFSHORE_CELLS + 1):
			if _reachable.has(center + Vector2i(dx, dy)):
				return false
	return true


## Haut du milieu d'un objet (dessus de sa boîte englobante).
func _top_of(obj: MeshInstance3D) -> Vector3:
	var box := obj.global_transform * obj.get_aabb()
	return Vector3(box.get_center().x, box.end.y, box.get_center().z)


func _find_trees() -> void:
	for node in _map.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta(&"tree"):
			_trees.append((node as Node3D).global_position)


func _find_chimneys() -> void:
	for cell in chimneys:
		var best := Vector3(0, -INF, 0)
		for sy in range(-12, 13, 2):
			for sx in range(-12, 13, 2):
				var x := cell.x * TILE + TILE / 2.0 + sx
				var z := cell.y * TILE + TILE / 2.0 + sy
				var hit := _ray_down(x, z)
				if not hit.is_empty() and (hit["position"] as Vector3).y > best.y:
					best = hit["position"]
		if best.y > -INF:
			_chimney_tops.append(best.round())


func _add_flowers() -> void:
	for i in flower_cells.size():
		var cell := flower_cells[i]
		var colors: Dictionary = FLOWER_COLORS[i % FLOWER_COLORS.size()]
		var sprite := LifeSprites.quad_sprite(LifeSprites.art(FLOWER, colors), Vector2(5, 5))
		var mat := (sprite.mesh as QuadMesh).material as ShaderMaterial
		mat.set_shader_parameter("region", Vector4(0, 0, 1, 1))
		mat.set_shader_parameter("wind_strength", 1.4)
		mat.set_shader_parameter("depth_shift", 0.5)
		sprite.name = "Flower%d" % i
		# Sur le sol de la case (même hors d'atteinte), sinon sur le dessus du décor.
		var y := _map.height(cell)
		if _map.zone_at(cell) == null:
			var hit := _ray_down(cell.x * TILE + TILE / 2.0, cell.y * TILE + TILE / 2.0)
			if not hit.is_empty():
				y = (hit["position"] as Vector3).y
		# Un peu décalée dans sa case, pour ne pas faire une rangée trop régulière.
		sprite.position = Vector3(cell.x * TILE + 4.0 + _rng.randi_range(0, 8), y, cell.y * TILE + 6.0 + _rng.randi_range(0, 6))
		add_child(sprite)


# --- Pokémon --------------------------------------------------------------------------------

func _add_critter(kind: StringName) -> void:
	var species := kind
	var icon := LifeSprites.icon(species)
	if icon.is_empty():
		return
	var c := Critter.new()
	c.kind = kind
	var texture: Texture2D = icon[0]
	c.sheet_size = texture.get_size()
	c.top = icon[2]
	c.size = Vector2(texture.get_width(), texture.get_height() - icon[2] - icon[1])
	c.root = Node3D.new()
	c.root.name = "%s%d" % [String(kind).capitalize(), _critters.size()]
	add_child(c.root)
	c.sprite = LifeSprites.quad_sprite(texture, c.size)
	c.quad = c.sprite.mesh as QuadMesh
	c.material = c.quad.material as ShaderMaterial
	c.root.add_child(c.sprite)
	c.shadow = LifeSprites.shadow(Vector2i(13, 4) if kind != &"wingull" else Vector2i(15, 5), 0.25)
	c.shadow.visible = false
	c.root.add_child(c.shadow)
	c.phase = _rng.randf() * TAU
	c.timer = _rng.randf_range(0.5, 4.0)
	c.flipped = _rng.randf() < 0.5
	var placed := true
	match kind:
		&"pidove", &"purrloin":
			placed = _take_perch(c, _free_perches(null, kind == &"pidove"))
			c.state = &"sleep" if kind == &"purrloin" else &"perch"
		&"patrat":
			c.state = &"hidden"
			c.timer = _rng.randf_range(0.5, 6.0)
			c.sprite.visible = false
		&"wingull":
			placed = not _offshore.is_empty()
			if placed:
				c.center = _offshore[_rng.randi_range(0, _offshore.size() - 1)]
				c.radius = _rng.randf_range(36.0, 60.0)
				c.angle = _rng.randf() * TAU
				c.timer = _rng.randf_range(15.0, 25.0)
				c.state = &"circle"
				c.shadow.visible = true
		&"ducklett":
			placed = _swim.size() == 2
			if placed:
				c.from = _swim[0]
				c.to = _swim[1]
				c.t = _rng.randf()
				c.reveal = DUCKLETT_REVEAL
				c.state = &"swim"
				_add_wake(c)
	if not placed:
		c.root.queue_free()
		return
	_set_region(c)
	_critters.append(c)


func _set_region(c: Critter) -> void:
	var rows := roundf(c.size.y * c.reveal)
	c.quad.size = Vector2(c.size.x, rows)
	c.quad.center_offset = Vector3(0, rows / 2.0, 0)
	c.material.set_shader_parameter("region", LifeSprites.region(c.sheet_size, 0, Vector2(c.size.x, rows), c.flipped, c.top, rows))
	c.sprite.position = Vector3(floorf(c.slide), SPRITE_LIFT + floorf(c.altitude), 0)


func _set_fade(c: Critter, shown: float) -> void:
	c.material.set_shader_parameter("fade_amount", 1.0 - clampf(shown, 0.0, 1.0))


func _free_perches(avoid: Variant, posts := true) -> Array[Vector3]:
	var free: Array[Vector3] = []
	var focus: Variant = _view_focus()
	for p in (_perches + _posts if posts else _perches):
		if _busy.has(p):
			continue
		if avoid is Vector3 and Vector2(p.x - avoid.x, p.z - avoid.z).length() < SHY_DISTANCE * 1.7:
			continue
		if focus is Vector3 and Vector2(p.x - focus.x, p.z - focus.z).length() > VIEW_RADIUS * 1.5:
			continue
		free.append(p)
	return free


func _take_perch(c: Critter, free: Array[Vector3]) -> bool:
	if free.is_empty():
		return false
	var p: Vector3 = free[_rng.randi_range(0, free.size() - 1)]
	if c.spot != null:
		_busy.erase(c.spot)
	c.spot = p
	_busy[p] = true
	c.root.position = p
	return true


## Point du sol au centre de l'écran (null sans caméra).
func _view_focus() -> Variant:
	var player := _local_player()
	return LifeSprites.view_focus(self, player.position.y if player != null else 0.0)


func _local_player() -> Node3D:
	var world := Game.world
	if world == null:
		return null
	var p := world.local_player()
	return p if p != null and p.map_id == _map.map_id else null


func _player_near(at: Vector3, distance: float) -> bool:
	var p := _local_player()
	return p != null and Vector2(p.position.x - at.x, p.position.z - at.z).length() < distance


func _process(delta: float) -> void:
	if not _ready_scan or not is_visible_in_tree():
		return
	_time += delta
	for c in _critters:
		match c.kind:
			&"pidove":
				_pidove(c, delta)
			&"purrloin":
				_purrloin(c, delta)
			&"patrat":
				_patrat(c, delta)
			&"wingull":
				_wingull(c, delta)
			&"ducklett":
				_ducklett(c, delta)
	_effects(delta)


## Poichigeon : picore et tourne la tête ; s'envole si l'on approche, revient plus tard.
func _pidove(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"perch":
			if _player_near(c.root.position, SHY_DISTANCE):
				_dust(c.root.position + Vector3(0, 4, 0), 4, FEATHER_COLORS)
				var p := _local_player()
				var away := Vector2(c.root.position.x - p.position.x, c.root.position.z - p.position.z)
				c.flipped = away.x > 0.0
				c.from = c.root.position
				c.to = c.from + Vector3(signf(away.x + 0.01) * 110.0, 0, -40.0)
				c.t = 0.0
				c.state = &"flee"
				_busy.erase(c.spot)
				c.spot = null
				_set_region(c)
				return
			# Picore : la tête baisse d'un pixel, deux fois de suite.
			var peck := fmod(_time + c.phase, 3.0)
			c.altitude = -1.0 if (peck > 2.4 and peck < 2.55) or (peck > 2.7 and peck < 2.85) else 0.0
			if c.timer <= 0.0:
				c.timer = _rng.randf_range(1.5, 4.0)
				c.flipped = not c.flipped
			_set_region(c)
		&"flee":
			c.t += delta / 1.6
			c.root.position = c.from.lerp(c.to, c.t)
			c.altitude = floorf(70.0 * c.t + absf(sin(_time * 14.0)) * 2.0)
			_set_fade(c, 1.0 - maxf(0.0, c.t - 0.6) / 0.4)
			_set_region(c)
			if c.t >= 1.0:
				c.state = &"away"
				c.sprite.visible = false
				c.timer = _rng.randf_range(20.0, 40.0)
		&"away":
			if c.timer > 0.0:
				return
			var p := _local_player()
			var free := _free_perches(p.position if p != null else null)
			if free.is_empty():
				c.timer = 5.0
				return
			_take_perch(c, free)
			c.to = c.root.position
			c.flipped = _rng.randf() < 0.5
			c.from = c.to + Vector3(-110.0 if c.flipped else 110.0, 0, -40.0)
			c.t = 0.0
			c.state = &"land"
			c.sprite.visible = true
		&"land":
			c.t = minf(1.0, c.t + delta / 1.8)
			c.root.position = c.from.lerp(c.to, c.t)
			c.altitude = floorf(70.0 * (1.0 - c.t) + absf(sin(_time * 12.0)) * 2.0 * (1.0 - c.t))
			_set_fade(c, c.t / 0.4)
			_set_region(c)
			if c.t >= 1.0:
				c.state = &"perch"
				c.altitude = 0.0
				c.timer = _rng.randf_range(1.0, 3.0)
				_set_region(c)


## Goélise : de larges cercles au large ; de temps en temps, il glisse vers un autre coin
## de la pleine mer.
func _wingull(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.timer <= 0.0:
		c.timer = _rng.randf_range(15.0, 25.0)
		c.to = _offshore[_rng.randi_range(0, _offshore.size() - 1)]
	# Le centre du cercle dérive doucement vers sa nouvelle place.
	if c.to != Vector3.ZERO:
		c.center = c.center.move_toward(c.to, delta * 12.0)
	c.angle += delta * 0.55
	c.root.position = c.center + Vector3(cos(c.angle) * c.radius, 0, sin(c.angle) * c.radius * 0.6)
	c.altitude = floorf(56.0 + sin(_time * 0.8 + c.phase) * 4.0)
	c.flipped = -sin(c.angle) > 0.0
	_set_region(c)


## Chacripan : dort sur un toit ; se réveille quand on passe près, puis se rendort.
func _purrloin(c: Critter, delta: float) -> void:
	c.timer -= delta
	var near := _player_near(c.root.position, SHY_DISTANCE)
	match c.state:
		&"sleep":
			if near:
				c.state = &"awake"
				c.t = 0.0
				c.timer = 4.0
				var p := _local_player()
				c.flipped = p.position.x > c.root.position.x
				return
			if c.timer <= 0.0:
				c.timer = 1.8
				_zzz(c.root.position + Vector3(4 if c.flipped else -4, SPRITE_LIFT + c.size.y - 2.0, 0))
		&"awake":
			# Un petit bond, puis il reste à regarder.
			c.t += delta
			c.altitude = floorf(maxf(0.0, sin(minf(c.t / 0.35, 1.0) * PI) * 3.0))
			_set_region(c)
			if near:
				c.timer = 4.0
			elif c.timer <= 0.0:
				c.state = &"sleep"
				c.timer = 1.0


## Ratentif : sort de derrière un arbre en se glissant de côté, regarde, puis s'y cache.
func _patrat(c: Critter, delta: float) -> void:
	c.timer -= delta
	match c.state:
		&"hidden":
			if c.timer > 0.0:
				return
			var focus: Variant = _view_focus()
			var free: Array[Vector3] = []
			for tree in _trees:
				if _busy.has(tree):
					continue
				if focus is Vector3 and Vector2(tree.x - focus.x, tree.z - focus.z).length() > VIEW_RADIUS:
					continue
				free.append(tree)
			if free.is_empty():
				c.timer = 3.0
				return
			var tree: Vector3 = free[_rng.randi_range(0, free.size() - 1)]
			_busy[tree] = true
			c.spot = tree
			# Il sort du côté gauche ou droit du tronc, sans quitter les cases de l'arbre.
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			c.flipped = side > 0.0
			c.root.position = tree + Vector3(side * 10.0, 0, 0)
			c.from = Vector3(-side * 8.0, 0, 0)
			c.t = 0.0
			c.state = &"in"
			c.sprite.visible = true
			c.shadow.visible = true
		&"in", &"out":
			c.t = minf(1.0, c.t + delta / 0.8)
			var shown := c.t if c.state == &"in" else 1.0 - c.t
			c.slide = c.from.x * (1.0 - shown)
			_set_fade(c, shown)
			c.shadow.visible = shown > 0.5
			_set_region(c)
			if c.t >= 1.0:
				if c.state == &"in":
					c.state = &"look"
					c.timer = _rng.randf_range(2.0, 3.5)
				else:
					c.state = &"hidden"
					c.sprite.visible = false
					c.shadow.visible = false
					_busy.erase(c.spot)
					c.spot = null
					c.timer = _rng.randf_range(4.0, 10.0)
		&"look":
			if fmod(c.timer, 0.9) < delta:
				c.flipped = not c.flipped
				_set_region(c)
			if c.timer <= 0.0 or _player_near(c.root.position, SHY_DISTANCE * 0.7):
				c.state = &"out"
				c.flipped = c.from.x < 0.0
				c.t = 0.0


## Couaneton : nage d'un bout à l'autre du quai, en laissant des ronds.
func _ducklett(c: Critter, delta: float) -> void:
	c.timer -= delta
	if c.state == &"swim":
		c.t += delta * 7.0 / maxf(c.from.distance_to(c.to), 1.0) * c.heading
		if c.t >= 1.0 or c.t <= 0.0:
			c.t = clampf(c.t, 0.0, 1.0)
			c.heading = -c.heading
			c.state = &"rest"
			c.timer = _rng.randf_range(1.5, 4.0)
		elif c.timer <= 0.0:
			c.timer = 0.7
			LifeSprites.ripple(self, c.root.position, WATER_RING)
	elif c.timer <= 0.0:
		c.state = &"swim"
		c.timer = 0.3
	c.flipped = (c.to.x - c.from.x) * c.heading > 0.0
	c.root.position = c.from.lerp(c.to, c.t).floor()
	c.altitude = -1.0 if fmod(_time + c.phase, 1.2) < 0.6 else 0.0
	_set_region(c)
	# Le sillage bat au rythme de la nage, et reste à l'arrière.
	var wake := c.root.get_node_or_null("Wake") as Sprite3D
	if wake != null:
		wake.frame = 0 if fmod(_time, 0.5) < 0.25 or c.state != &"swim" else 1
		wake.flip_h = c.flipped
		wake.position.x = 2.0 if c.flipped else -2.0


## Écume autour de Couaneton, à la surface de l'eau.
func _add_wake(c: Critter) -> void:
	var wake := LifeSprites.billboard(LifeSprites.art(WAKE, WAKE_COLORS))
	wake.name = "Wake"
	wake.hframes = WAKE.size()
	wake.position = Vector3(0, 1.5, 1.0)
	c.root.add_child(wake)


# --- Effets ---------------------------------------------------------------------------------

func _effects(delta: float) -> void:
	var focus: Variant = _view_focus()
	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = _rng.randf_range(0.9, 1.6)
		for top in _chimney_tops:
			if focus is Vector3 and Vector2(top.x - focus.x, top.z - focus.z).length() < VIEW_RADIUS * 1.5:
				_smoke(top)
	if falling_leaves and not _trees.is_empty():
		_leaf_timer -= delta
		if _leaf_timer <= 0.0:
			_leaf_timer = _rng.randf_range(1.2, 3.0)
			_falling_leaf(focus)


## Bouffée de fumée, qui dérive avec le vent.
func _smoke(top: Vector3) -> void:
	LifeSprites.smoke_puff(self, top + Vector3(_rng.randf_range(-1, 1), 3, 0), _rng.randf_range(16.0, 24.0),
		_rng.randf_range(2.4, 3.2), 8.0)


func _zzz(at: Vector3) -> void:
	var z := LifeSprites.billboard(LifeSprites.art(ZZZ, ZZZ_COLORS))
	z.name = "Zzz"
	z.position = at
	add_child(z)
	var tween := z.create_tween()
	tween.tween_method(func(t: float) -> void:
		z.position = (at + Vector3(t * 3.0, t * 8.0, 0)).floor(), 0.0, 1.0, 1.4)
	tween.tween_callback(z.queue_free)


func _falling_leaf(focus: Variant) -> void:
	if _leaves >= 8:
		return
	var near: Array[Vector3] = []
	for tree in _trees:
		if focus == null or Vector2(tree.x - focus.x, tree.z - focus.z).length() < VIEW_RADIUS * 0.9:
			near.append(tree)
	if near.is_empty():
		return
	var tree: Vector3 = near[_rng.randi_range(0, near.size() - 1)]
	var colors: Array = LEAF_COLORS[_rng.randi_range(0, LEAF_COLORS.size() - 1)]
	var leaf := LifeSprites.billboard(LifeSprites.leaf(colors, 0))
	leaf.name = "Leaf"
	var start := tree + Vector3(_rng.randf_range(-20, 20), _rng.randf_range(26, 40), _rng.randf_range(-2, 8))
	leaf.position = start
	add_child(leaf)
	_leaves += 1
	var drop := start.y - tree.y - 1.0
	var fall := drop / 9.0
	var phase := _rng.randf() * TAU
	var tween := leaf.create_tween()
	tween.tween_method(func(t: float) -> void:
		var time := t * fall
		var wave := sin(time * 2.2 + phase)
		leaf.position = Vector3(start.x + wave * 6.0, start.y - drop * t, start.z + time * 0.8).floor()
		leaf.texture = LifeSprites.leaf(colors, 0 if absf(wave) < 0.75 else 1)
		, 0.0, 1.0, fall)
	tween.tween_interval(2.0)
	tween.tween_callback(func() -> void:
		_leaves -= 1
		leaf.queue_free())


func _dust(at: Vector3, grains: int, colors: Array) -> void:
	for i in grains:
		var grain := LifeSprites.billboard(LifeSprites.drop_texture(colors[i % colors.size()]))
		grain.position = at
		add_child(grain)
		var angle := TAU * i / grains + _rng.randf() * 0.5
		var out := Vector3(cos(angle) * 7.0, 0, sin(angle) * 4.0)
		var tween := grain.create_tween()
		tween.tween_method(func(t: float) -> void:
			grain.position = (at + out * t + Vector3(0, 6.0 * 4.0 * t * (1.0 - t) - t * 6.0, 0)).floor(), 0.0, 1.0, 0.6)
		tween.tween_callback(grain.queue_free)

