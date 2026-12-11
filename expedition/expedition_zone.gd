class_name ExpeditionZone
extends Node3D
## Zone affichée d'après un plan (ZoneLayout) plutôt que d'après des calques peints à la
## main : le sol est composé en une seule image à partir des tuiles, les décors sont des
## modèles 3D ou des sprites debout (comme les arbres de TileZone), les murs peuvent être
## des falaises. Un pas dans les rencontres s'anime (on_step) : les hautes herbes bougent
## et cachent les pieds, le sable vole. Sert aux zones d'expédition générées au hasard et
## au passage qui y mène depuis Accumula.

const TILE := GameConfig.TILE
## Animation des herbes et du sable, en secondes.
const RUSTLE_TIME := 0.35
const PUFF_TIME := 0.4
## Herbe devant les pieds : hauteur (elle couvre le bas des jambes) et départ, un peu au
## sud des pieds, en unités.
const FRONT_GRASS_HEIGHT := 18.0
const FRONT_GRASS_SOUTH := 3.0
## Avancée vers la caméra (et autant vers le haut : même place à l'écran) des effets
## posés sur un personnage, pour qu'ils passent devant son sprite, dessiné debout.
const OVER_SHIFT := 12.0
## Particules d'un pas : côté et force de chacune (les feuilles jaillissent de part et
## d'autre du personnage, hors de sa silhouette).
const LEAVES: Array[float] = [-1.0, -0.55, 0.55, 1.0]
const PUFFS: Array[float] = [-1.0, 0.0, 1.0]
## Neige : nombre de flocons sur la zone, hauteur d'où ils tombent (en unités) et durée
## de leur chute (en secondes).
const SNOW_FLAKES := 1500
const SNOW_HEIGHT := 160.0
const SNOW_FALL_TIME := 6.0
## Cendres : nombre de flocons et durée de leur chute (plus lente que la neige).
const ASH_FLAKES := 700
const ASH_FALL_TIME := 10.0
## Lave : braises qui s'en élèvent (au plus), force de sa lueur et portée en cases.
const LAVA_SHADER := preload("res://shaders/lava.gdshader")
const LAVA_EMBERS := 90
const LAVA_GLOW := 0.3
const LAVA_GLOW_REACH := 3
## Air brûlant qui fait onduler la lave (voir shaders/heat.gdshader), à cette hauteur
## au-dessus d'elle ; panaches de fumée au-dessus des grandes coulées : nombre au plus et
## écart minimal entre eux (en cases).
const HEAT_SHADER := preload("res://shaders/heat.gdshader")
const HEAT_LIFT := 1.0
const LAVA_PLUMES := 5
const PLUME_SPACING := 7
## Profondeur (en cases) sur laquelle la rive de la lave peut serpenter.
const LAVA_SHORE_DEPTH := 3
## Hauteur de la nappe au-dessus du sol (assez pour qu'il ne passe jamais devant).
const LAVA_LIFT := 0.6
## Traces de pas : durée de vie d'une empreinte (secondes) loin de l'eau et au bord de
## l'eau (où les vagues l'effacent), nombre d'empreintes au plus, hauteur au-dessus du sol
## (sous la nappe d'eau : les vagues passent dessus).
const PRINT_LIFE := 12.0
const PRINT_WASHED := 3.0
const MAX_PRINTS := 60
const PRINT_LIFT := 0.3
## Vent : écart du haut des hautes herbes, en unités, pour un vent de force 1.
const GRASS_WIND := 1.6
## Ombre du feuillage : jusqu'à combien de cases des arbres elle s'étend.
const CANOPY_REACH := 3
const TREE_REACH := 6
## Rayons de soleil (voir shaders/sun_ray.gdshader) : à combien de cases des arbres ils
## tombent, l'écart minimal entre deux (en cases), leur taille (largeur, hauteur) et leur
## intensité ; taille de la tache au sol.
const SUN_RAY_SHADER := preload("res://shaders/sun_ray.gdshader")
const SUN_RAY_DISTANCE := Vector2i(2, 4)
const SUN_RAY_SPACING := 9
const SUN_RAY_SIZE := Vector2(18.0, 96.0)
const SUN_RAY_STRENGTH := 0.2
const SUN_POOL_SIZE := Vector2(30.0, 14.0)
## Brume (voir shaders/mist.gdshader) : deux nappes, au ras du sol et un peu plus haut,
## qui dérivent à des vitesses différentes (l'écart donne de la profondeur).
## Ombres portées (désert) : direction de l'ombre au sol, en unités par unité de hauteur
## (soleil en haut à gauche), et hauteur qui vaut 1 dans le masque.
const CAST_DIR := Vector2(0.45, 0.6)
const CAST_SCALE := 64.0
## Air du désert (voir shaders/desert_air.gdshader et heat.gdshader) : hauteur de la nappe.
const DESERT_AIR_SHADER := preload("res://shaders/desert_air.gdshader")
const SNOW_WIND_COLOR := Color(0.6, 0.72, 0.96)
const DESERT_AIR_LIFT := 1.0
const MIST_SHADER := preload("res://shaders/mist.gdshader")
## Brume plus épaisse au-dessus des mares, et jusqu'à combien de cases de leurs rives.
const MIST_POOL_REACH := 3
const MIST_LAYERS := [[1.5, 1.0, Vector2(3.0, 0.8), 46.0], [11.0, 0.6, Vector2(-2.0, 0.5), 64.0]]
## Halo de la lave (voir shaders/lava_halo.gdshader) : hauteur de la nappe de lueur,
## portée (en cases) et intensité.
const LAVA_HALO_SHADER := preload("res://shaders/lava_halo.gdshader")
const LAVA_HALO_LIFT := 10.0
const LAVA_HALO_REACH := 4
const LAVA_HALO_STRENGTH := 0.16
## Eau animée (voir shaders/water.gdshader) : profondeur (en cases) du masque de rive.
const WATER_SHADER := preload("res://shaders/water.gdshader")
const WATER_SHORE_DEPTH := 4
## Ajouté à la hauteur du pied d'une paroi dans UV2 : la marque d'une paroi pour le
## shader (voir map_zone.gdshaderinc).
const WALL_MARK := 10000.0

## Hauteur du sol de la zone.
@export var ground_height := 0.0

var layout: ZoneLayout
var _grid: MapGrid
## Images des tuiles en RGBA8, préparées une seule fois par image (le tileset fait 13 Mo :
## le relire depuis la carte graphique à chaque zone coûte cher).
static var _sheet_images := {}
static var _particles := {}  # nom -> texture de particule (feuille, sable, flocon…)
static var _tinted := {}  # [modèle, teinte] -> copie du modèle aux herbes recolorées
static var _windy := {}  # [modèle, vent, nuages] -> copie du modèle qui plie au vent
## Hautes herbes en 3D : leurs exemplaires, et la case (du monde) de chacun.
var _grass: MultiMesh
var _shaded_grass: Mesh
var _grass_index := {}
## Herbe dessinée devant les pieds de chaque marcheur qui est dedans (id -> nœud).
var _fronts := {}
## Traces de pas : les empreintes laissées (les plus anciennes d'abord), et la dernière
## case de chaque marcheur (id -> case du monde).
var _prints: Array[Node3D] = []
var _last_cells := {}
static var _print_textures := {}  # couleur -> texture


## Construit la zone (à appeler avant ou pendant l'entrée dans l'arbre).
func build(p_layout: ZoneLayout) -> void:
	layout = p_layout
	_grid = null
	_masks.clear()
	# Les nœuds d'une construction précédente partent tout de suite : les nouveaux gardent
	# leur nom (Floor, Props…).
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shaded_grass = null
	_tree_distances = {}
	_cliff_heights = {}
	grid()
	_build_ground()
	_build_props()
	_build_cliffs()
	_build_lava()
	_build_water()
	_build_fauna()
	_build_weather()
	_build_sun_rays()
	_build_mist()
	_build_desert_air()


## Grille de déplacement (voir GameMap.zones).
func grid() -> MapGrid:
	if _grid == null and layout != null:
		_grid = _make_grid()
	return _grid


## Vrai si cette case du monde est dans les hautes herbes.
func is_encounter(cell: Vector2i) -> bool:
	return layout != null and layout.encounter.has(layout.to_local(cell))


func _make_grid() -> MapGrid:
	var g := MapGrid.new()
	g.origin = layout.origin
	g.size = layout.size
	g.heights.resize(layout.size.x * layout.size.y)
	g.heights.fill(ground_height)
	g.flags.resize(layout.size.x * layout.size.y)
	for cell: Vector2i in layout.walkable:
		var f := MapGrid.STANDABLE
		if layout.walkable.has(cell + Vector2i.RIGHT):
			f |= MapGrid.EAST
		if layout.walkable.has(cell + Vector2i.DOWN):
			f |= MapGrid.SOUTH
		g.flags[cell.y * layout.size.x + cell.x] = f
	return g


static func _sheet_image(texture: Texture2D) -> Image:
	if not _sheet_images.has(texture):
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		_sheet_images[texture] = image
	return _sheet_images[texture]


func _build_ground() -> void:
	var sheet := _sheet_image(layout.sheet if layout.sheet != null else TileZone.TILESHEET)
	var image := Image.create(layout.size.x * TILE, layout.size.y * TILE, false, Image.FORMAT_RGBA8)
	for cell: Vector2i in layout.ground:
		var tile: Vector2i = layout.ground[cell]
		image.blit_rect(sheet, Rect2i(tile * TILE, Vector2i(TILE, TILE)), cell * TILE)
	_paint_ground_art(image)
	for cell: Vector2i in layout.fringe:
		for tile: Vector2i in layout.fringe[cell]:
			image.blend_rect(sheet, Rect2i(tile * TILE, Vector2i(TILE, TILE)), cell * TILE)
	for cell: Vector2i in layout.overlay:
		var tile: Vector2i = layout.overlay[cell]
		image.blend_rect(sheet, Rect2i(tile * TILE, Vector2i(TILE, TILE)), cell * TILE)
	var size := Vector2(layout.size * TILE)
	var plane := PlaneMesh.new()
	plane.size = size
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(layout.origin.x * TILE + size.x / 2.0, ground_height, layout.origin.y * TILE + size.y / 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = MapMaterials.SHADER
	mat.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("snow_amount", layout.biome.ground_snow)
	mat.set_shader_parameter("snow_sparkle", layout.biome.snow_sparkle)
	mat.set_shader_parameter("cloud_amount", layout.biome.cloud_shadows)
	_set_canopy(mat)
	_set_cast(mat)
	_set_lava_light(mat)
	floor_mesh.set_surface_override_material(0, mat)
	add_child(floor_mesh)


## Cases dont la tuile a une texture de remplacement (ZoneLayout.ground_art) : chacune
## reçoit le carré de la texture qui correspond à sa place dans le monde, pour se raccorder
## sans couture à la même texture posée ailleurs (le modèle de la ville).
func _paint_ground_art(image: Image) -> void:
	var arts := {}
	for tile: Vector2i in layout.ground_art:
		var texture: Texture2D = layout.ground_art[tile]
		if _sheet_images.has(texture) or texture.get_image() != null:  # null : sans rendu
			arts[tile] = _sheet_image(texture)
	if arts.is_empty():
		return
	for cell: Vector2i in layout.ground:
		var art: Image = arts.get(layout.ground[cell])
		if art == null:
			continue
		# Texture de taille multiple de TILE : chaque case en est un carré entier.
		var world := (layout.origin + cell) * TILE
		var from := Vector2i(posmod(world.x, art.get_width()), posmod(world.y, art.get_height()))
		image.blit_rect(art, Rect2i(from, Vector2i(TILE, TILE)), cell * TILE)


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	# Décors 3D : un seul MultiMesh par modèle, quel que soit leur nombre (une zone de
	# forêt compte des centaines d'arbres).
	var models := {}  # [modèle, teinte, luminosité, taille] -> positions
	for entry in layout.props:
		var prop: ExpeditionProp = entry["prop"]
		var cell: Vector2i = layout.to_world(entry["cell"])
		if prop.mesh != null:
			var at := Vector3((cell.x + prop.footprint.x / 2.0) * TILE, ground_height, (cell.y + prop.footprint.y / 2.0) * TILE)
			models.get_or_add([prop.mesh, prop.tint, prop.brightness, prop.model_scale, prop.sway], []).append(at)
			if prop.effect == &"smoke":
				props.add_child(_smoke(at + Vector3(0, 6.0 * prop.model_scale, 0)))
			continue
		var sprite := TileZone.standing_sprite(Rect2(prop.region), prop.sheet)
		if prop.sway > 0.0 and layout.biome.wind > 0.0:
			((sprite.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("wind_strength", prop.sway * layout.biome.wind)
		# Pied du sprite : au milieu du bas de son emprise.
		sprite.position = Vector3((cell.x + prop.footprint.x / 2.0) * TILE, ground_height,
			(cell.y + prop.footprint.y) * TILE - 3.0)
		props.add_child(sprite)
	for key: Array in models:
		var mesh := _outdoor_mesh(_tinted_mesh(key[0], key[1], key[2]), key[4] * (1.0 if layout.biome.wind > 0.0 else 0.0))
		props.add_child(_repeated(mesh, models[key], true, key[3]))
	_grass = null
	_grass_index.clear()
	if layout.encounter_mesh != null:
		var positions := []
		for local: Vector2i in layout.encounter:
			var cell := layout.to_world(local)
			_grass_index[cell] = positions.size()
			positions.append(_cell_center(cell))
		var node := _repeated(_grass_mesh(), positions, true)
		node.name = "Grass"
		_grass = node.multimesh
		props.add_child(node)


func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * TILE, ground_height, (cell.y + 0.5) * TILE)


## Hautes herbes de la zone, recolorées selon sa teinte ; elles ondulent au vent, et
## l'ombre du feuillage tombe dessus (une copie propre à la zone, qui a son masque).
func _grass_mesh() -> Mesh:
	if _shaded_grass != null:
		return _shaded_grass
	var mesh := _tinted_mesh(layout.encounter_mesh, layout.biome.encounter_tint, layout.biome.encounter_brightness)
	mesh = _outdoor_mesh(mesh, GRASS_WIND * layout.biome.wind)
	if layout.biome.canopy > 0.0 or layout.biome.cast_shadows > 0.0:
		var copy := mesh.duplicate() as ArrayMesh
		for i in copy.get_surface_count():
			var mat := mesh.surface_get_material(i) as ShaderMaterial
			if mat == null:
				continue
			mat = mat.duplicate() as ShaderMaterial
			_set_canopy(mat)
			_set_cast(mat)
			copy.surface_set_material(i, mat)
		mesh = copy
	_shaded_grass = mesh
	return mesh


## Ombres portées des falaises (voir shaders/clouds.gdshaderinc) sur un matériau du sol.
func _set_cast(mat: ShaderMaterial) -> void:
	if layout.biome.cast_shadows <= 0.0 or layout.cliffs.is_empty():
		return
	var image := Image.create(layout.size.x, layout.size.y, false, Image.FORMAT_L8)
	for cell: Vector2i in cliff_heights():
		image.set_pixelv(cell, Color.WHITE * minf(1.0, cliff_heights()[cell] / CAST_SCALE))
	mat.set_shader_parameter("cast_amount", layout.biome.cast_shadows)
	mat.set_shader_parameter("cast_mask", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("cast_rect", _zone_rect())
	mat.set_shader_parameter("cast_dir", CAST_DIR)
	mat.set_shader_parameter("cast_scale", CAST_SCALE)


## Hauteur du dessus de chaque case de falaise (case locale -> unités). Calculée une fois.
var _cliff_heights := {}
func cliff_heights() -> Dictionary:
	if not _cliff_heights.is_empty() or layout.cliffs.is_empty():
		return _cliff_heights
	for y in layout.size.y:
		for x in layout.size.x:
			var cell := Vector2i(x, y)
			if not layout.walkable.has(cell) and not layout.is_exit_lane(cell) and not layout.scattered.has(cell) \
					and not layout.liquid.has(cell):
				_cliff_heights[cell] = _cliff_style(cell).height
	return _cliff_heights


## L'ombre du feuillage (voir shaders/clouds.gdshaderinc) sur un matériau de la zone.
func _set_canopy(mat: ShaderMaterial) -> void:
	if layout.biome.canopy <= 0.0:
		return
	mat.set_shader_parameter("canopy_amount", layout.biome.canopy)
	mat.set_shader_parameter("canopy_holes", layout.biome.canopy_holes)
	mat.set_shader_parameter("canopy_mask", _canopy_mask())
	mat.set_shader_parameter("canopy_rect", _zone_rect())


## Une case par texel : 1 sous les arbres (les murs et les arbres éparpillés), puis
## décroissant sur CANOPY_REACH cases autour. Les souches et les troncs couchés n'ont pas
## de feuillage.
func _canopy_mask() -> Texture2D:
	if _masks.has(&"canopy"):
		return _masks[&"canopy"]
	var distance := _tree_distance()
	var image := Image.create(layout.size.x, layout.size.y, false, Image.FORMAT_L8)
	for cell: Vector2i in distance:
		if distance[cell] > CANOPY_REACH:
			continue
		image.set_pixelv(cell, Color.WHITE * (1.0 - float(distance[cell]) / float(CANOPY_REACH + 1)))
	_masks[&"canopy"] = ImageTexture.create_from_image(image)
	return _masks[&"canopy"]


## Distance (en cases, jusqu'à TREE_REACH) de chaque case au plus proche arbre : les murs
## et les décors qui plient au vent (les souches et les troncs couchés n'ont pas de
## feuillage). Calculée une fois.
var _tree_distances := {}
func _tree_distance() -> Dictionary:
	if not _tree_distances.is_empty():
		return _tree_distances
	var trees := {}
	for entry in layout.props:
		var prop: ExpeditionProp = entry["prop"]
		if prop.sway > 0.0:
			for dy in prop.footprint.y:
				for dx in prop.footprint.x:
					trees[(entry["cell"] as Vector2i) + Vector2i(dx, dy)] = true
	var distance := {}
	var queue: Array[Vector2i] = []
	for y in layout.size.y:
		for x in layout.size.x:
			var cell := Vector2i(x, y)
			if trees.has(cell) or (not layout.walkable.has(cell) and not layout.scattered.has(cell) \
					and not layout.liquid.has(cell) and not layout.is_exit_lane(cell)):
				distance[cell] = 0
				queue.append(cell)
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if distance[cell] >= TREE_REACH:
			continue
		for dir in ZoneGenerator.DIRS:
			var next: Vector2i = cell + dir
			if layout.in_bounds(next) and not distance.has(next):
				distance[next] = distance[cell] + 1
				queue.append(next)
	_tree_distances = distance
	return distance


## Modèle sous le ciel de la zone : il plie au vent de `sway` unités en haut (0 : rigide)
## et les ombres des nuages passent dessus. Une copie par réglage, partagée ; le modèle
## tel quel s'il n'y a ni vent ni nuages.
func _outdoor_mesh(model: Mesh, sway: float) -> Mesh:
	var clouds := layout.biome.cloud_shadows
	if sway <= 0.0 and clouds <= 0.0:
		return model
	var key := [model, sway, clouds]
	if not _windy.has(key):
		var box := model.get_aabb()
		var copy := model.duplicate() as ArrayMesh
		for i in copy.get_surface_count():
			# Les matériaux du modèle reçu (la copie peut reprendre ceux d'origine).
			var mat := model.surface_get_material(i) as ShaderMaterial
			if mat == null:
				continue
			mat = mat.duplicate() as ShaderMaterial
			mat.set_shader_parameter("wind_strength", sway)
			mat.set_shader_parameter("wind_base", box.position.y)
			mat.set_shader_parameter("wind_height", maxf(box.size.y, 1.0))
			mat.set_shader_parameter("cloud_amount", clouds)
			copy.surface_set_material(i, mat)
		_windy[key] = copy
	return _windy[key]


## Modèle aux matériaux recolorés (une copie par teinte, partagée), ou tel quel.
static func _tinted_mesh(model: Mesh, tint: Color, bright: float) -> Mesh:
	var shaded := MapMaterials.shaded(model)
	if tint.a <= 0.0 and bright == 1.0:
		return shaded
	var key := [model, tint, bright]
	if not _tinted.has(key):
		var copy := shaded.duplicate() as ArrayMesh
		for i in copy.get_surface_count():
			var mat := copy.surface_get_material(i) as ShaderMaterial
			if mat == null:
				continue
			mat = mat.duplicate() as ShaderMaterial
			mat.set_shader_parameter("tint_color", Color(tint.r, tint.g, tint.b))
			mat.set_shader_parameter("tint_amount", tint.a)
			mat.set_shader_parameter("brightness", bright)
			copy.surface_set_material(i, mat)
		_tinted[key] = copy
	return _tinted[key]


## Exemplaires d'un modèle 3D posés aux positions données (`ready` : le modèle porte
## déjà ses matériaux ; `size` : leur taille).
static func _repeated(model: Mesh, positions: Array, ready := false, size := 1.0) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = model if ready else MapMaterials.shaded(model)
	multimesh.instance_count = positions.size()
	for i in positions.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), positions[i]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	return node


# --- Falaises -------------------------------------------------------------------------------

## Murs en falaises : un seul maillage (une surface par texture). Chaque case de mur a son
## dessus, et une paroi sur chaque côté qui donne sur plus bas qu'elle.
func _build_cliffs() -> void:
	if layout.cliffs.is_empty():
		return
	var styles := {}  # case locale -> style
	for y in layout.size.y:
		for x in layout.size.x:
			var cell := Vector2i(x, y)
			# Décors éparpillés : posés sur le sol, pas sur un bloc de falaise ; le liquide
			# (lave) reste au niveau du sol.
			if not layout.walkable.has(cell) and not layout.is_exit_lane(cell) and not layout.scattered.has(cell) 					and not layout.liquid.has(cell):
				styles[cell] = _cliff_style(cell)
	var tools := {}  # texture -> SurfaceTool
	for cell: Vector2i in styles:
		var style: CliffStyle = styles[cell]
		var corner := Vector3((layout.origin.x + cell.x) * TILE, ground_height, (layout.origin.y + cell.y) * TILE)
		var h := style.height
		# Dessus : la texture se répète à un pixel par unité.
		var top: Array = [corner + Vector3(0, h, 0), corner + Vector3(TILE, h, 0),
			corner + Vector3(TILE, h, TILE), corner + Vector3(0, h, TILE)]
		var size := Vector2(style.top.get_size())
		_quad(tools, style.top, top, Color.WHITE, top.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z) / size))
		for dir in ZoneGenerator.DIRS:
			var next: Vector2i = cell + dir
			if not layout.in_bounds(next):
				continue
			var low := (styles[next] as CliffStyle).height if styles.has(next) else 0.0
			if low < h:
				_wall(tools, style, corner, dir, low, h)
	var mesh := ArrayMesh.new()
	for texture: Texture2D in tools:
		var st: SurfaceTool = tools[texture]
		st.commit(mesh)
		var mat := ShaderMaterial.new()
		mat.shader = MapMaterials.SHADER
		mat.set_shader_parameter("albedo_tex", texture)
		mat.set_shader_parameter("snow_amount", layout.biome.ground_snow)
		mat.set_shader_parameter("snow_sparkle", layout.biome.snow_sparkle)
		mat.set_shader_parameter("cloud_amount", layout.biome.cloud_shadows)
		_set_lava_light(mat)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var node := MeshInstance3D.new()
	node.name = "Cliffs"
	node.mesh = mesh
	add_child(node)


## Falaise basse près des passages (rien de caché derrière elle), haute au-delà.
func _cliff_style(cell: Vector2i) -> CliffStyle:
	if layout.cliffs.size() == 1:
		return layout.cliffs[0]
	for dy in range(1, layout.cliff_clearance + 1):
		for dx in range(-1, 2):
			var near := cell + Vector2i(dx, -dy)
			if layout.walkable.has(near) or layout.is_exit_lane(near):
				return layout.cliffs[0]
	return layout.cliffs[1]


## Paroi d'un côté de la case, de `low` à `high` : les bandes du style, rognées.
func _wall(tools: Dictionary, style: CliffStyle, corner: Vector3, dir: Vector2i, low: float, high: float) -> void:
	var a: Vector3
	var b: Vector3
	match dir:
		Vector2i.DOWN:
			a = corner + Vector3(0, 0, TILE)
			b = corner + Vector3(TILE, 0, TILE)
		Vector2i.UP:
			a = corner + Vector3(TILE, 0, 0)
			b = corner
		Vector2i.LEFT:
			a = corner
			b = corner + Vector3(0, 0, TILE)
		_:
			a = corner + Vector3(TILE, 0, TILE)
			b = corner + Vector3(TILE, 0, 0)
	# Ombrage peint : la face vers la caméra plus claire que les côtés.
	var shade := Color(0.92, 0.92, 0.92) if dir == Vector2i.DOWN else Color(0.75, 0.75, 0.78)
	# Le long de la paroi, la texture se répète à un pixel par unité.
	var along := func(p: Vector3) -> float: return p.x if dir.y != 0 else p.z
	var bottom := 0.0
	for i in style.bands.size():
		var top := bottom + style.band_heights[i]
		var from := maxf(bottom, low)
		var to := minf(top, high)
		if to > from:
			var size := Vector2(style.bands[i].get_size())
			var span := top - bottom if style.stretch_bands else size.y
			var v_top := (top - to) / span
			var v_bottom := (top - from) / span
			var u_a: float = along.call(a) / size.x
			var u_b: float = along.call(b) / size.x
			_quad(tools, style.bands[i], [a + Vector3(0, to, 0), b + Vector3(0, to, 0), b + Vector3(0, from, 0),
				a + Vector3(0, from, 0)], shade, [Vector2(u_a, v_top), Vector2(u_b, v_top), Vector2(u_b, v_bottom), Vector2(u_a, v_bottom)],
				Vector2(a.y + high, a.y + low + WALL_MARK))
		bottom = top


## Un quadrilatère texturé (coins dans l'ordre), ajouté à la surface de sa texture.
## `wall` : sur une paroi, hauteurs du haut et du pied (+ WALL_MARK) dans le monde, pour la
## neige (voir map_zone.gdshaderinc) ; zéro ailleurs.
static func _quad(tools: Dictionary, texture: Texture2D, corners: Array, shade: Color,
		uvs: Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], wall := Vector2.ZERO) -> void:
	if not tools.has(texture):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[texture] = st
	var tool: SurfaceTool = tools[texture]
	for k in [0, 1, 2, 0, 2, 3]:
		tool.set_color(shade)
		tool.set_uv(uvs[k])
		tool.set_uv2(wall)
		tool.add_vertex(corners[k])


# --- Pas dans les rencontres ----------------------------------------------------------------

## Un personnage (joueur) avance sur cette case du monde, en `step_time` secondes : les
## herbes bougent et cachent ses pieds, ou le sable vole, comme dans les jeux.
func on_step(walker: Node3D, cell: Vector2i, step_time := 0.2) -> void:
	if layout == null or not is_inside_tree():
		return
	if layout.biome.footprints:
		# Les empreintes apparaissent quand le pied se pose, à la fin du pas.
		if step_time > 0.0:
			create_tween().tween_callback(_footprint.bind(walker, cell)).set_delay(step_time)
		else:
			_footprint(walker, cell)
	var inside := layout.encounter.has(layout.to_local(cell))
	match layout.step_effect:
		&"grass":
			_show_front_grass(walker, cell if inside else null, step_time)
			if inside:
				_rustle(cell)
				for i in LEAVES.size():
					_particle(layout.biome.step_particle, cell, LEAVES[i])
		&"sand":
			if inside:
				for i in PUFFS.size():
					_particle(&"sand", cell, PUFFS[i])


## Deux empreintes dans le sable de la case, dans le sens de la marche ; elles s'estompent,
## plus vite au bord de l'eau, où les vagues passent dessus.
func _footprint(walker: Node3D, cell: Vector2i) -> void:
	if not is_instance_valid(walker):
		return
	var id := walker.get_instance_id()
	var last: Variant = _last_cells.get(id)
	_last_cells[id] = cell
	var local := layout.to_local(cell)
	if not layout.walkable.has(local) or layout.docks.has(local) or layout.encounter.has(local) or layout.is_exit_lane(local):
		return
	var dir := Vector2i.DOWN
	if last != null and (cell - (last as Vector2i)).length_squared() == 1:
		dir = cell - (last as Vector2i)
	var print_node := MeshInstance3D.new()
	print_node.name = "Footprint"
	var plane := PlaneMesh.new()
	plane.size = Vector2(TILE, TILE)
	print_node.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _footprint_texture(layout.biome.footprint_color)
	print_node.material_override = mat
	print_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_node.position = _cell_center(cell) + Vector3(0, PRINT_LIFT, 0)
	# La texture montre une marche vers le bas de l'écran (+z) : tournée vers `dir`.
	print_node.rotation.y = atan2(float(dir.x), float(dir.y))
	add_child(print_node)
	_prints.append(print_node)
	while _prints.size() > MAX_PRINTS:
		var old: Node3D = _prints.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var near_water := false
	if not layout.water.is_empty():
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				near_water = near_water or layout.liquid.has(local + Vector2i(dx, dy))
	var life := PRINT_WASHED if near_water else PRINT_LIFE
	var tween := print_node.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, life * 0.5).set_delay(life * 0.5)
	tween.tween_callback(func() -> void:
		_prints.erase(print_node)
		print_node.queue_free())


## Deux empreintes ovales (pied gauche puis pied droit, en marchant vers le bas), de la
## couleur des traces de la zone (sable foncé, cendre noire…).
static func _footprint_texture(ink: Color) -> Texture2D:
	if not _print_textures.has(ink):
		var image := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
		for foot: Vector2i in [Vector2i(5, 3), Vector2i(9, 10)]:
			for y in 3:
				for x in 2:
					image.set_pixelv(foot + Vector2i(x, y), ink)
		_print_textures[ink] = ImageTexture.create_from_image(image)
	return _print_textures[ink]


## L'herbe devant les pieds du marcheur (null : il n'est plus dans l'herbe). Elle apparaît
## à mi-pas, quand il entre dans la case.
func _show_front_grass(walker: Node3D, cell: Variant, step_time: float) -> void:
	for id in _fronts.keys():
		if not is_instance_id_valid(id):
			(_fronts[id] as Node).queue_free()
			_fronts.erase(id)
	var front: MeshInstance3D = _fronts.get(walker.get_instance_id())
	if cell == null:
		if front != null:
			front.visible = false
		return
	if front == null:
		front = _front_grass_node()
		_fronts[walker.get_instance_id()] = front
		add_child(front)
	front.visible = false
	var rest := _cell_center(cell) + Vector3(0, OVER_SHIFT + FRONT_GRASS_HEIGHT / 2.0, FRONT_GRASS_SOUTH + OVER_SHIFT)
	front.position = rest
	# Elle apparaît à mi-pas, quand il entre dans la case, en s'agitant.
	var tween := create_tween()
	tween.tween_callback(func(): front.visible = true).set_delay(step_time * 0.5)
	tween.tween_method(func(t: float) -> void:
		var swing := sin(t * TAU * 2.0) * (1.0 - t)
		front.position = rest + Vector3(swing * 2.0, 0, 0)
		front.scale = Vector3(1.0 + 0.15 * absf(swing), 1.0 + 0.2 * (1.0 - t), 1.0)
		, 0.0, 1.0, RUSTLE_TIME)


func _front_grass_node() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(TILE, FRONT_GRASS_HEIGHT)
	var node := MeshInstance3D.new()
	node.name = "FrontGrass"
	node.mesh = quad
	# La texture de la touffe d'herbe (sa première couche).
	node.material_override = _grass_mesh().surface_get_material(0)
	return node


## La touffe tremble : elle s'écarte de part et d'autre puis se remet en place.
func _rustle(cell: Vector2i) -> void:
	if _grass == null or not _grass_index.has(cell):
		return
	var index: int = _grass_index[cell]
	var center := _cell_center(cell)
	var shake := func(t: float) -> void:
		var swing := sin(t * TAU * 2.0) * (1.0 - t)
		var basis := Basis.from_scale(Vector3(1.0 + 0.12 * absf(swing), 1.0, 1.0 + 0.12 * absf(swing)))
		_grass.set_instance_transform(index, Transform3D(basis, center + Vector3(swing * 1.5, 0, 0)))
	create_tween().tween_method(shake, 0.0, 1.0, RUSTLE_TIME)


## Une petite particule qui jaillit du pied ; `side` : de -1 (à gauche) à 1 (à droite).
## Feuilles et flocons montent puis retombent en s'écartant, le sable s'étale, les
## braises et les feux follets s'élèvent en flottant.
func _particle(kind: StringName, cell: Vector2i, side: float) -> void:
	var sprite := Sprite3D.new()
	sprite.texture = _particle_texture(kind)
	sprite.pixel_size = 1.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var start := _cell_center(cell) + Vector3(side * 5.0, 2.0 + OVER_SHIFT, 4.0 + OVER_SHIFT)
	sprite.position = start
	add_child(sprite)
	var rising := kind == &"ember" or kind == &"wisp"
	var time := PUFF_TIME
	var rise := 3.0
	var drift := Vector3(side * 8.0, 0, 0)
	if kind == &"sand":
		pass
	elif rising:
		time = RUSTLE_TIME + 0.45
		rise = 20.0 - 4.0 * absf(side)
		drift = Vector3(side * 5.0, 0, 0)
	else:
		time = RUSTLE_TIME + 0.15
		rise = 14.0 - 5.0 * absf(side)
		drift = Vector3(side * 9.0, 0, 0)
	var tween := create_tween().set_parallel()
	tween.tween_method(func(t: float) -> void:
		if rising:
			# Elles montent en ondulant.
			sprite.position = start + drift * t + Vector3(sin(t * TAU * 1.5) * 1.5, rise * t, 0)
		else:
			sprite.position = start + drift * t + Vector3(0, rise * 4.0 * t * (1.0 - t), 0)
		if kind == &"sand":
			sprite.scale = Vector3.ONE * (1.0 + t)
		, 0.0, 1.0, time)
	tween.tween_property(sprite, "modulate:a", 0.0, time).set_delay(time * 0.4)
	tween.chain().tween_callback(sprite.queue_free)


## Petites textures dessinées une fois : feuille verte ou sèche, bouffée de sable, braise,
## flocon, feu follet.
static func _particle_texture(kind: StringName) -> Texture2D:
	if not _particles.has(kind):
		var rows: PackedStringArray
		var colors := {}
		match kind:
			&"sand":
				rows = PackedStringArray([".aab.", "aaabb", "abbb.", ".bb.."])
				colors = {"a": Color8(248, 224, 160), "b": Color8(216, 176, 112)}
			&"dry_leaf":
				rows = PackedStringArray([".aa.", "aabb", ".bb.", "..b."])
				colors = {"a": Color8(224, 176, 96), "b": Color8(152, 96, 48)}
			&"ember":
				rows = PackedStringArray([".a.", "aba", ".a."])
				colors = {"a": Color8(255, 120, 40), "b": Color8(255, 232, 120)}
			&"snow":
				rows = PackedStringArray([".a.", "aba", ".a."])
				colors = {"a": Color8(208, 228, 255), "b": Color8(255, 255, 255)}
			&"wisp":
				rows = PackedStringArray([".aa.", "abba", "abba", ".aa."])
				colors = {"a": Color8(168, 96, 232, 200), "b": Color8(236, 208, 255)}
			_:
				rows = PackedStringArray([".aa.", "aabb", ".bb.", "..b."])
				colors = {"a": Color8(184, 240, 128), "b": Color8(88, 168, 72)}
		var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var key := rows[y][x]
				image.set_pixel(x, y, colors[key] if colors.has(key) else Color(0, 0, 0, 0))
		_particles[kind] = ImageTexture.create_from_image(image)
	return _particles[kind]


# --- Temps qu'il fait -----------------------------------------------------------------------

## Neige ou cendres : des flocons tombent doucement sur toute la zone, en dérivant avec le
## vent (la cendre plus lente et plus clairsemée).
func _build_weather() -> void:
	if layout.biome.weather != &"snow" and layout.biome.weather != &"ash":
		return
	var ash := layout.biome.weather == &"ash"
	var fall := ASH_FALL_TIME if ash else SNOW_FALL_TIME
	var size := Vector2(layout.size * TILE)
	var flakes := CPUParticles3D.new()
	flakes.name = "Ash" if ash else "Snow"
	flakes.mesh = _particle_quad(2.0)
	flakes.amount = ASH_FLAKES if ash else SNOW_FLAKES
	flakes.lifetime = fall
	flakes.preprocess = fall
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(size.x / 2.0, 1.0, size.y / 2.0)
	flakes.direction = Vector3(0.3, -1.0, 0.1)
	flakes.spread = 18.0 if ash else 12.0
	flakes.gravity = Vector3.ZERO
	flakes.initial_velocity_min = SNOW_HEIGHT / fall * 0.8
	flakes.initial_velocity_max = SNOW_HEIGHT / fall * 1.2
	flakes.color = Color(0.36, 0.33, 0.33, 0.85) if ash else Color(1, 1, 1, 0.9)
	flakes.scale_amount_min = 0.6
	flakes.scale_amount_max = 1.3
	flakes.position = Vector3(layout.origin.x * TILE + size.x / 2.0, ground_height + SNOW_HEIGHT, layout.origin.y * TILE + size.y / 2.0)
	flakes.visibility_aabb = AABB(Vector3(-size.x / 2.0, -SNOW_HEIGHT - 8.0, -size.y / 2.0), Vector3(size.x, SNOW_HEIGHT + 16.0, size.y))
	add_child(flakes)


## Petit carré toujours face à l'écran, de la couleur de sa particule.
static func _particle_quad(side: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(side, side)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	return quad


# --- Lave -----------------------------------------------------------------------------------

## Nappe de lave animée sur les cases de liquide (voir shaders/lava.gdshader), et les
## braises qui s'en élèvent.
func _build_lava() -> void:
	if not layout.biome.lava or layout.liquid.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var embers := PackedVector3Array()
	var y := ground_height + LAVA_LIFT
	for local: Vector2i in layout.liquid:
		var cell := layout.to_world(local)
		var x0 := cell.x * TILE
		var z0 := cell.y * TILE
		var corners := [Vector3(x0, y, z0), Vector3(x0 + TILE, y, z0), Vector3(x0 + TILE, y, z0 + TILE), Vector3(x0, y, z0 + TILE)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(corners[k])
		if (local.x * 7 + local.y * 13) % 5 == 0:
			embers.append(_cell_center(cell) + Vector3(0, 1.0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = LAVA_SHADER
	mat.set_shader_parameter("zone_rect", _zone_rect())
	var shore := _shore_mask(LAVA_SHORE_DEPTH)
	mat.set_shader_parameter("shore", shore)
	var node := MeshInstance3D.new()
	node.name = "Lava"
	node.mesh = st.commit()
	node.material_override = mat
	add_child(node)
	var heat_mat := ShaderMaterial.new()
	heat_mat.shader = HEAT_SHADER
	heat_mat.set_shader_parameter("shore", shore)
	heat_mat.set_shader_parameter("zone_rect", _zone_rect())
	var heat := MeshInstance3D.new()
	heat.name = "Heat"
	heat.mesh = node.mesh
	heat.material_override = heat_mat
	heat.position.y = HEAT_LIFT
	heat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(heat)
	# Halo : la lueur de la lave dans l'air, sur ses rives et ce qui s'y trouve.
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = LAVA_HALO_SHADER
	halo_mat.set_shader_parameter("glow_mask", _lava_mask(LAVA_HALO_REACH))
	halo_mat.set_shader_parameter("glow_rect", _zone_rect())
	halo_mat.set_shader_parameter("strength", LAVA_HALO_STRENGTH)
	var halo := _zone_plane("LavaHalo", halo_mat, LAVA_HALO_LIFT)
	add_child(halo)
	for cell in _plume_cells():
		var plume := _smoke(_cell_center(layout.to_world(cell)) + Vector3(0, 2.0, 0))
		plume.name = "Plume"
		plume.amount = 18
		add_child(plume)
	if embers.is_empty():
		return
	var sparks := CPUParticles3D.new()
	sparks.name = "Embers"
	sparks.mesh = _particle_quad(1.5)
	sparks.amount = mini(LAVA_EMBERS, embers.size() * 4)
	sparks.lifetime = 2.4
	sparks.preprocess = 2.4
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	sparks.emission_points = embers
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 25.0
	sparks.gravity = Vector3(0, 4.0, 0)
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 20.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.62, 0.2, 1.0))
	ramp.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	ramp.add_point(0.4, Color(1.0, 0.5, 0.1, 1.0))
	sparks.color_ramp = ramp
	var size := Vector2(layout.size * TILE)
	sparks.visibility_aabb = AABB(Vector3(layout.origin.x * TILE, ground_height - 8.0, layout.origin.y * TILE), Vector3(size.x, 120.0, size.y))
	sparks.local_coords = false
	add_child(sparks)


## Cases au cœur des coulées (de la lave tout autour), écartées les unes des autres : là
## montent les panaches de fumée.
func _plume_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(layout.liquid.keys())
	cells.sort()
	var chosen: Array[Vector2i] = []
	for cell in cells:
		if chosen.size() >= LAVA_PLUMES:
			break
		var deep := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				deep = deep and layout.liquid.has(cell + Vector2i(dx, dy))
		if deep and chosen.all(func(c: Vector2i) -> bool: return maxi(absi(c.x - cell.x), absi(c.y - cell.y)) >= PLUME_SPACING):
			chosen.append(cell)
	return chosen


## Lueur de la lave et fissures qui pulsent, sur un matériau du sol ou des falaises.
func _set_lava_light(mat: ShaderMaterial) -> void:
	if not layout.biome.lava:
		return
	mat.set_shader_parameter("magma_pulse", 1.0)
	if layout.liquid.is_empty():
		return
	mat.set_shader_parameter("lava_glow", LAVA_GLOW)
	mat.set_shader_parameter("glow_mask", _lava_mask(LAVA_GLOW_REACH))
	mat.set_shader_parameter("glow_rect", _zone_rect())


## Coin de la zone dans le monde (x, z) et sa taille, en unités.
func _zone_rect() -> Vector4:
	return Vector4(layout.origin.x * TILE, layout.origin.y * TILE, layout.size.x * TILE, layout.size.y * TILE)


## Une case par texel : 1 sur le liquide (lave, eau), puis décroissant sur `reach` cases autour (0 :
## la lave seule). Calculée une fois par portée.
var _masks := {}
func _lava_mask(reach: int) -> Texture2D:
	if _masks.has(reach):
		return _masks[reach]
	var distance := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in layout.liquid:
		distance[cell] = 0
		queue.append(cell)
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if distance[cell] >= reach:
			continue
		for dir in ZoneGenerator.DIRS:
			var next: Vector2i = cell + dir
			if layout.in_bounds(next) and not distance.has(next):
				distance[next] = distance[cell] + 1
				queue.append(next)
	var image := Image.create(layout.size.x, layout.size.y, false, Image.FORMAT_L8)
	for cell: Vector2i in distance:
		image.set_pixelv(cell, Color.WHITE * (1.0 - float(distance[cell]) / float(reach + 1)))
	_masks[reach] = ImageTexture.create_from_image(image)
	return _masks[reach]


## Une case par texel : profondeur dans le liquide, de 0 hors de lui à 1 à `reach` cases
## du bord (1 / reach sur la case du bord) ; la rive dessinée par le shader peut ainsi
## serpenter sur plusieurs cases.
func _shore_mask(reach: int) -> Texture2D:
	var depth := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in layout.liquid:
		for dir in ZoneGenerator.DIRS:
			if not layout.liquid.has(cell + dir):
				depth[cell] = 1
				queue.append(cell)
				break
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for dir in ZoneGenerator.DIRS:
			var next: Vector2i = cell + dir
			if layout.liquid.has(next) and not depth.has(next):
				depth[next] = depth[cell] + 1
				queue.append(next)
	var image := Image.create(layout.size.x, layout.size.y, false, Image.FORMAT_L8)
	for cell: Vector2i in layout.liquid:
		var d: int = depth.get(cell, reach)
		image.set_pixelv(cell, Color.WHITE * minf(1.0, float(d) / reach))
	return ImageTexture.create_from_image(image)


# --- Eau ------------------------------------------------------------------------------------

## Eau animée sur les cases de liquide (voir shaders/water.gdshader), qui déborde d'une case
## sur la rive : la marée des mares et le ressac de la mer y montent puis se retirent.
func _build_water() -> void:
	if layout.water.is_empty() or layout.liquid.is_empty():
		return
	var cells := {}
	for cell: Vector2i in layout.liquid:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var next := cell + Vector2i(dx, dy)
				if layout.in_bounds(next):
					cells[next] = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := ground_height + LAVA_LIFT
	for local: Vector2i in cells:
		var cell := layout.to_world(local)
		var x0 := cell.x * TILE
		var z0 := cell.y * TILE
		var corners := [Vector3(x0, y, z0), Vector3(x0 + TILE, y, z0), Vector3(x0 + TILE, y, z0 + TILE), Vector3(x0, y, z0 + TILE)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(corners[k])
	var docks := Image.create(layout.size.x, layout.size.y, false, Image.FORMAT_L8)
	for cell: Vector2i in layout.docks:
		docks.set_pixelv(cell, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("shore", _shore_mask(WATER_SHORE_DEPTH))
	mat.set_shader_parameter("edge", 0.5 / WATER_SHORE_DEPTH)
	mat.set_shader_parameter("docks", ImageTexture.create_from_image(docks))
	mat.set_shader_parameter("zone_rect", _zone_rect())
	mat.set_shader_parameter("kind", 1 if layout.water == &"sea" else 0)
	mat.set_shader_parameter("cloud_amount", layout.biome.cloud_shadows)
	var deep := _pattern_texture(layout.water_tile, layout.water_pattern)
	mat.set_shader_parameter("deep_tex", deep)
	mat.set_shader_parameter("deep_size", Vector2(deep.get_size()))
	if layout.shallow_tile != ExpeditionBiome.NONE:
		var shallow := _pattern_texture(layout.shallow_tile, layout.shallow_pattern)
		mat.set_shader_parameter("shallow_tex", shallow)
		mat.set_shader_parameter("shallow_size", Vector2(shallow.get_size()))
		mat.set_shader_parameter("has_shallow", true)
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = st.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Lumière -------------------------------------------------------------------------------

## Rayons de soleil obliques au bord des clairières, là où le feuillage s'ouvre : chacun
## tombe sur une case libre à quelques cases des arbres, et pose une tache de lumière au
## sol. Toujours les mêmes pour une zone donnée.
func _build_sun_rays() -> void:
	if layout.biome.sun_rays <= 0:
		return
	var distance := _tree_distance()
	var spots: Array[Vector2i] = []
	for cell: Vector2i in layout.walkable:
		var d: int = distance.get(cell, TREE_REACH + 1)
		if d >= SUN_RAY_DISTANCE.x and d <= SUN_RAY_DISTANCE.y and not layout.is_exit_lane(cell) and cell != layout.entry:
			spots.append(cell)
	spots.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([layout.origin, layout.size, &"sun"])
	var chosen: Array[Vector2i] = []
	for attempt in spots.size():
		if chosen.size() >= layout.biome.sun_rays or spots.is_empty():
			break
		var cell: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
		if chosen.all(func(other: Vector2i) -> bool: return (other - cell).length() >= SUN_RAY_SPACING):
			chosen.append(cell)
	for cell in chosen:
		var at := _cell_center(layout.to_world(cell))
		var phase := rng.randf() * TAU
		var quad := QuadMesh.new()
		quad.size = SUN_RAY_SIZE
		quad.center_offset = Vector3(0, SUN_RAY_SIZE.y / 2.0, 0)
		var mat := _sun_material(SUN_RAY_SIZE, phase, false)
		mat.set_shader_parameter("size", SUN_RAY_SIZE)
		var ray := MeshInstance3D.new()
		ray.name = "SunRay"
		ray.mesh = quad
		ray.material_override = mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.extra_cull_margin = SUN_RAY_SIZE.y
		ray.position = at
		add_child(ray, true)
		var plane := PlaneMesh.new()
		plane.size = SUN_POOL_SIZE
		var pool := MeshInstance3D.new()
		pool.name = "SunPool"
		pool.mesh = plane
		pool.material_override = _sun_material(SUN_POOL_SIZE, phase, true)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.position = at + Vector3(0, PRINT_LIFT + 0.1, 0)
		add_child(pool, true)


func _sun_material(size: Vector2, phase: float, pool: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SUN_RAY_SHADER
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("pool", pool)
	mat.set_shader_parameter("strength", SUN_RAY_STRENGTH)
	return mat


## Brume au ras du sol : deux nappes qui couvrent la zone et dérivent (ou seulement les
## mares, avec `mist_pools`).
func _build_mist() -> void:
	if layout.biome.mist <= 0.0 and (layout.biome.mist_pools <= 0.0 or layout.liquid.is_empty()):
		return
	for i in MIST_LAYERS.size():
		var layer: Array = MIST_LAYERS[i]
		var mat := ShaderMaterial.new()
		mat.shader = MIST_SHADER
		mat.set_shader_parameter("density", layout.biome.mist * float(layer[1]))
		mat.set_shader_parameter("drift", layer[2])
		mat.set_shader_parameter("scale", layer[3])
		mat.set_shader_parameter("mist_color", layout.biome.mist_color)
		mat.set_shader_parameter("breathe", layout.biome.mist_breathe)
		if layout.biome.mist_pools > 0.0 and not layout.liquid.is_empty():
			mat.set_shader_parameter("pool_mask", _lava_mask(MIST_POOL_REACH))
			mat.set_shader_parameter("pool_boost", layout.biome.mist_pools)
			mat.set_shader_parameter("zone_rect", _zone_rect())
		add_child(_zone_plane("Mist", mat, float(layer[0])), true)


## Désert : bouffées de vent au ras du sol (en montagne aussi, bleutées) et mirages au
## loin (une nappe), et l'air qui ondule au loin (une nappe qui relit l'écran, voir
## shaders/heat.gdshader).
func _build_desert_air() -> void:
	if layout.biome.sand_wind <= 0.0 and not layout.biome.heat_haze:
		return
	var mat := ShaderMaterial.new()
	mat.shader = DESERT_AIR_SHADER
	mat.set_shader_parameter("sand_amount", layout.biome.sand_wind)
	mat.set_shader_parameter("sand_opacity", 0.75 if layout.biome.sand_wind > 0.0 else 0.0)
	mat.set_shader_parameter("mirage_opacity", 0.3 if layout.biome.heat_haze else 0.0)
	var snowy := layout.biome.ground_snow > 0.0
	if snowy:
		# Montagne : les mêmes bouffées de vent, en bleu glacé (lisibles sur la neige).
		mat.set_shader_parameter("sand_color", SNOW_WIND_COLOR)
	add_child(_zone_plane("SnowWind" if snowy else "DesertAir", mat, DESERT_AIR_LIFT))
	if layout.biome.heat_haze:
		var heat := ShaderMaterial.new()
		heat.shader = HEAT_SHADER
		heat.set_shader_parameter("use_shore", false)
		heat.set_shader_parameter("zone_rect", _zone_rect())
		add_child(_zone_plane("HeatHaze", heat, DESERT_AIR_LIFT + 0.5))


## Nappe horizontale qui couvre toute la zone, à `lift` au-dessus du sol.
func _zone_plane(node_name: String, mat: Material, lift: float) -> MeshInstance3D:
	var size := Vector2(layout.size * TILE)
	var plane := PlaneMesh.new()
	plane.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = plane
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(layout.origin.x * TILE + size.x / 2.0, ground_height + lift, layout.origin.y * TILE + size.y / 2.0)
	return node


## Faune d'ambiance de la zone (voir AmbientFauna).
func _build_fauna() -> void:
	if layout.biome.fauna.is_empty():
		return
	var fauna := AmbientFauna.new()
	fauna.name = "Fauna"
	fauna.cliff_heights = cliff_heights()
	fauna.setup(layout, ground_height)
	add_child(fauna)


## Un motif de tuiles de la planche de la zone (`base` et ses voisines sur `pattern`
## cases), en une texture.
func _pattern_texture(base: Vector2i, pattern: Vector2i) -> Texture2D:
	var sheet := _sheet_image(layout.sheet if layout.sheet != null else TileZone.TILESHEET)
	var image := Image.create(pattern.x * TILE, pattern.y * TILE, false, Image.FORMAT_RGBA8)
	image.blit_rect(sheet, Rect2i(base * TILE, pattern * TILE), Vector2i.ZERO)
	return ImageTexture.create_from_image(image)


## Fumée d'une fumerolle : des bouffées grises qui montent en grossissant.
static func _smoke(at: Vector3) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.mesh = _particle_quad(5.0)
	smoke.amount = 12
	smoke.lifetime = 3.2
	smoke.preprocess = 3.2
	smoke.position = at
	smoke.direction = Vector3(0.15, 1, 0)
	smoke.spread = 12.0
	smoke.gravity = Vector3(1.5, 2.0, 0)
	smoke.initial_velocity_min = 6.0
	smoke.initial_velocity_max = 10.0
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.2))
	smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.45, 0.42, 0.42, 0.75))
	ramp.set_color(1, Color(0.3, 0.28, 0.3, 0.0))
	smoke.color_ramp = ramp
	return smoke
