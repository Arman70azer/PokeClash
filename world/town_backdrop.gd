class_name TownBackdrop
extends ExpeditionZone
## Ce qui entoure la ville, pour qu'on n'en voie jamais le bord : une forêt épaisse côté
## terre, et la mer qui prolonge celle du port côté large. Rien n'y est praticable.
## Les trous des grands modèles (une case de leur rectangle où il n'y a rien) sont
## comblés de même, une fois les volumes du décor prêts (premier pas de physique).
##
## Se construit d'après les autres zones de la carte (qui doivent être placées avant ce
## nœud) : tout ce qui n'est couvert ni par une zone ni par l'eau du port, sur `margin`
## cases autour, devient forêt ou mer. La mer commence à l'est de `coast_x` (et, au sud
## de la ville, à l'est de `south_coast_x`) ; ailleurs, c'est la forêt.

const TREES_FROM := "res://data/expeditions/foret.tres"
const GRASS := Vector2i(1, 211)
## L'herbe du modèle de la ville (surface « grass01ax ») : remplace celle du tileset, calée
## sur le monde comme dans le modèle (un motif tous les 64 pixels).
const TOWN_GRASS := preload("res://assets/maps/accumula_town/Accumula Town_texture_0020.png")
const SEA_TEXTURE := preload("res://assets/maps/port/sea.png")
## Comme la surface « sea » du port : une répétition de la texture toutes les 32 unités,
## même hauteur et même courant, pour que les deux eaux se raccordent sans couture.
const SEA_SCALE := 32.0
const SEA_Y := -19.7
const SEA_SCROLL := Vector2(0.03, 0.012)
## Sous le bord de la ville, la forêt et la mer débordent de SKIRT cases : vu en plongée,
## un bord plus haut que ce qui l'entoure laisserait sinon voir un liseré noir.
const SKIRT := 2

## Cases ajoutées tout autour de la ville (assez pour remplir l'écran au bord).
@export var margin := 16
## Première colonne de mer, au nord et au milieu de la carte.
@export var coast_x := 32
## Au sud de `south_from_y` : la mer commence à cette colonne.
@export var south_coast_x := 24
@export var south_from_y := 16
@export_range(0.0, 1.0) var water_glint := 0.25

var _covered: Array[Rect2i] = []
## Eau du port (le pourtour ne passe jamais dessous : même hauteur que sa mer).
var _port_water: Array[Rect2i] = []
## Rectangles des grands modèles (MapZone) : leurs trous se cherchent au rayon.
var _models: Array[Rect2i] = []
## Cases de la ville où il n'y a rien : comblées comme le reste.
var _holes := {}
var _holes_checked := false


func _ready() -> void:
	build(_make_layout())
	_build_sea()


func _physics_process(_delta: float) -> void:
	if _holes_checked:
		return
	_holes_checked = true
	set_physics_process(false)
	fill_holes()


## Cherche les trous des grands modèles et, s'il y en a, reconstruit le pourtour avec eux.
func fill_holes() -> void:
	_holes_checked = true
	var space := get_world_3d().direct_space_state
	for r in _models:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var cell := Vector2i(x, y)
				if _covered_by_other(cell, r):
					continue
				var c := Vector3(x * TILE + TILE / 2.0, 0, y * TILE + TILE / 2.0)
				var query := PhysicsRayQueryParameters3D.create(c + Vector3(0, 800, 0), c - Vector3(0, 300, 0), MapMaterials.VISION_LAYER)
				if space.intersect_ray(query).is_empty():
					_holes[cell] = true
	if _holes.is_empty():
		return
	build(_make_layout())
	_build_sea()
	# Les nouveaux matériaux reprennent les ombres des nuages de la carte.
	var map := get_parent() as GameMap
	if map != null and map.cloud_shadows > 0.0:
		map.set_cloud_shadows(map.cloud_shadows)


## Vrai si une autre zone que celle de `own` couvre la case (sol en tuiles sans volume).
func _covered_by_other(cell: Vector2i, own: Rect2i) -> bool:
	for r in _covered:
		if r != own and r.has_point(cell):
			return true
	return false


func holes() -> Array:
	return _holes.keys()


func _make_layout() -> ZoneLayout:
	var map := get_parent()
	var bounds := Rect2i()
	_covered.clear()
	_models.clear()
	_port_water.clear()
	for node in map.get_children():
		if node == self or not node.has_method("grid"):
			continue
		var g: MapGrid = node.grid()
		if g == null:
			continue
		_covered.append(g.rect())
		if node is MapZone:
			_models.append(g.rect())
		bounds = g.rect() if not bounds.has_area() else bounds.merge(g.rect())
	# L'eau du port déborde des quais : elle compte comme couverte.
	for node in map.find_children("*", "MapObject3D", true, false):
		var obj := node as MapObject3D
		if obj.water_glint > 0.0:
			var box := obj.global_transform * obj.get_aabb()
			var water := Rect2i(Vector2i(ceili(box.position.x / TILE), ceili(box.position.z / TILE)),
				Vector2i(floori(box.end.x / TILE), floori(box.end.z / TILE)) - Vector2i(ceili(box.position.x / TILE), ceili(box.position.z / TILE)))
			_covered.append(water)
			_port_water.append(water)
			bounds = bounds.merge(water)
	bounds = bounds.grow(margin)
	var layout := ZoneLayout.new()
	layout.origin = bounds.position
	layout.size = bounds.size
	layout.ground_art[GRASS] = TOWN_GRASS
	var reserved := {}
	for y in bounds.size.y:
		for x in bounds.size.x:
			var local := Vector2i(x, y)
			var cell := bounds.position + local
			if is_covered(cell) or is_sea(cell):
				reserved[local] = true
				# Sous le bord de la ville : de l'herbe (sans arbres), un peu plus bas.
				if is_covered(cell) and not _in_port_water(cell) and _near(cell, false):
					layout.ground[local] = GRASS
			else:
				layout.ground[local] = GRASS
	ZoneGenerator.new().fill_walls(load(TREES_FROM), layout, reserved, 31)
	return layout


## Case occupée par la ville (une zone ou l'eau du port), hors de ses trous.
func is_covered(cell: Vector2i) -> bool:
	if _holes.has(cell):
		return false
	for r in _covered:
		if r.has_point(cell):
			return true
	return false


func _in_port_water(cell: Vector2i) -> bool:
	for r in _port_water:
		if r.has_point(cell):
			return true
	return false


## Vrai si une case de forêt (sea : de mer) est à SKIRT cases au plus.
func _near(cell: Vector2i, sea: bool) -> bool:
	for dy in range(-SKIRT, SKIRT + 1):
		for dx in range(-SKIRT, SKIRT + 1):
			var n := cell + Vector2i(dx, dy)
			if is_covered(n):
				continue
			if is_sea(n) == sea:
				return true
	return false


## Case de mer (hors de la ville).
func is_sea(cell: Vector2i) -> bool:
	if is_covered(cell):
		return false
	return cell.x >= coast_x or (cell.y >= south_from_y and cell.x >= south_coast_x)


## La mer : une seule nappe faite des cases de mer, dont la texture se raccorde à celle du
## port (mêmes coordonnées de texture d'après la position dans le monde).
func _build_sea() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for y in layout.size.y:
		for x in layout.size.x:
			var cell := layout.origin + Vector2i(x, y)
			var under := is_covered(cell) and not _in_port_water(cell) and _near(cell, true)
			if not is_sea(cell) and not under:
				continue
			var corners := [Vector2(cell.x, cell.y), Vector2(cell.x + 1, cell.y), Vector2(cell.x + 1, cell.y + 1), Vector2(cell.x, cell.y + 1)]
			for i in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = corners[i] * TILE
				st.set_uv(Vector2(p.x / SEA_SCALE, p.y / SEA_SCALE + 1.0))
				st.add_vertex(Vector3(p.x, SEA_Y, p.y))
			count += 1
	if count == 0:
		return
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = MapMaterials.SHADER
	mat.set_shader_parameter("albedo_tex", SEA_TEXTURE)
	mat.set_shader_parameter("uv_scroll", SEA_SCROLL)
	mat.set_shader_parameter("water_glint", water_glint)
	sea.set_surface_override_material(0, mat)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
