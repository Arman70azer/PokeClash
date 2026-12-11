class_name GateZone
extends ExpeditionZone
## Le camp des expéditions, au nord-ouest d'Accumula. Au bout de la rue du haut, entre deux
## réverbères, un chemin de terre bordé de barrières mène au camp ; un panneau l'indique.
## Le chemin entre dans une clairière : tentes, feu de camp et bancs de rondins, abri à
## provisions, tableau des destinations.
## Au nord, une arche de rondins encadrée de deux torches ouvre sur le sentier qui
## s'enfonce dans la forêt ; le gardien (ExpeditionGuard) se tient dessous et bouche le
## passage.
## Les décors sont des modèles 3D (tools/maps/build_camp_objects.py). Les flammes (feu,
## torches), les étincelles et la fumée sont animées sur chaque ordinateur, comme la
## faune de la ville.

## Coin haut-gauche de la zone (case du monde) et sa taille.
const ORIGIN := Vector2i(-38, -24)
const SIZE := Vector2i(22, 20)
## Clairière (terre battue).
const PLAZA := Rect2i(-35, -15, 14, 9)
## Chemin de la ville au camp : la terre de la clairière, jusqu'à la rue de la ville. La
## zone s'arrête avant la rue : une bande de la même terre comble l'écart (PATH_END_X,
## voir _add_path_end).
const ENTRY := Rect2i(-21, -9, 5, 3)
const PATH_END_X := -232
## Sentier du nord, sous l'arche puis dans la forêt (sol seulement, sauf la case du
## gardien).
const TRAIL := Rect2i(-28, -21, 3, 6)
## Case du gardien, sous l'arche.
const GUARD_CELL := Vector2i(-27, -16)
## Feu de camp, au milieu de la clairière.
const FIRE_CELL := Vector2i(-28, -11)
## Torches de part et d'autre de l'arche.
const TORCHES: Array[Vector2i] = [Vector2i(-29, -16), Vector2i(-25, -16)]
## Barrières (zone, modèle) : au sud de la clairière, à l'ouest (lisses nord-sud, angle au
## sud-ouest), puis au nord du chemin de la ville.
const FENCES := [
	[Rect2i(-35, -6, 18, 1), "fence"],
	[Rect2i(-36, -16, 1, 10), "fence_v"],
	[Rect2i(-36, -6, 1, 1), "fence_corner"],
	[Rect2i(-20, -10, 3, 1), "fence"],
]
## Au sud de cette rangée : de l'herbe rase jusqu'à la ville, sans arbres.
const OPEN_FROM_Y := -6
## Panneau indicateur, au bord du chemin (case du monde).
const SIGN_CELL := Vector2i(-21, -10)

const GRASS := Vector2i(1, 211)
## Terre battue bordée d'herbe : 3 × 3 tuiles (coins, bords, milieu), posées sur l'herbe.
const SAND := Vector2i(3, 210)

const CAMP := "res://assets/mapobjects/camp/%s/%s.obj"
const PORT := "res://assets/mapobjects/port/%s/%s.obj"
## Décors 3D : modèle, case du coin haut-gauche de l'emprise (monde), emprise.
const DECOR := [
	[CAMP, "camp_gate", Vector2i(-28, -16), Vector2i(3, 1)],
	[CAMP, "camp_sign", SIGN_CELL, Vector2i(1, 1)],
	[PORT, "lamppost", Vector2i(-17, -10), Vector2i(1, 1)],
	[PORT, "lamppost", Vector2i(-17, -6), Vector2i(1, 1)],
	[CAMP, "torch", Vector2i(-29, -16), Vector2i(1, 1)],
	[CAMP, "torch", Vector2i(-25, -16), Vector2i(1, 1)],
	[CAMP, "notice_board", Vector2i(-24, -13), Vector2i(3, 1)],
	[CAMP, "supply_shelter", Vector2i(-35, -15), Vector2i(3, 2)],
	[CAMP, "supplies", Vector2i(-32, -14), Vector2i(1, 1)],
	[CAMP, "tent_red", Vector2i(-35, -11), Vector2i(2, 2)],
	[CAMP, "tent_blue", Vector2i(-35, -8), Vector2i(2, 2)],
	[CAMP, "campfire", Vector2i(-28, -11), Vector2i(1, 1)],
	[CAMP, "log_bench", Vector2i(-29, -9), Vector2i(3, 1)],
	[CAMP, "log_bench", Vector2i(-29, -13), Vector2i(3, 1)],
]
## Hauteur du haut des torches (flamme posée dessus).
const TORCH_TOP := 28.0

const TREES_FROM := "res://data/expeditions/foret.tres"

## Flammes : trois images de 10 × 12 (torches) et de 12 × 14 (feu de camp).
const FLAME := [[
	"....a.....",
	"...aa.....",
	"...aba....",
	"..abba.a..",
	"..abbba...",
	".abbcbba..",
	".abccbba..",
	"abbcccbba.",
	"abccwccba.",
	"abccwwcba.",
	".abcwwcba.",
	"..abbbba..",
], [
	".....a....",
	".....aa...",
	"....aba...",
	".a.abba...",
	"..abbbba..",
	"..abbcbba.",
	".abbccba..",
	".abcccbba.",
	"abbcwccba.",
	"abccwwcba.",
	".abcwwcba.",
	"..abbbba..",
], [
	"..........",
	"....a.....",
	"...aba....",
	"...abba...",
	"..abbbaa..",
	".abbcbba..",
	".abccbbba.",
	"abbcccbba.",
	"abccwccba.",
	"abcwwccba.",
	".abcwwcba.",
	"..abbbba..",
]]
const CAMPFIRE := [[
	".....a......",
	"....aba..a..",
	"....abba.ba.",
	"...abbcba.a.",
	"...abccbba..",
	"..abccwcba..",
	"..abcwwccba.",
	".aabcwwwcbaa",
	".abccwwwccba",
	"abccwwwwwcba",
	"abcwwwwwwcba",
	".abccwwwcba.",
	"..abbcccba..",
	"...aabbbaa..",
], [
	"......a.....",
	"...a.aba....",
	"...babba....",
	"...abbcba...",
	"....abccba..",
	"...abcwcbba.",
	"..abccwwcba.",
	".aabcwwwcbaa",
	".abccwwwccba",
	"abccwwwwwcba",
	"abcwwwwwwcba",
	".abccwwwcba.",
	"..abbcccba..",
	"...aabbbaa..",
], [
	".......a....",
	".....aba..a.",
	".....abba.b.",
	"....abcba...",
	"...abccbba..",
	"...abcwccba.",
	"..abccwwcba.",
	".aabcwwwcbaa",
	".abccwwwccba",
	"abccwwwwwcba",
	"abcwwwwwwcba",
	".abccwwwcba.",
	"..abbcccba..",
	"...aabbbaa..",
]]
const FLAME_COLORS := {
	"a": Color8(200, 56, 32), "b": Color8(240, 120, 40), "c": Color8(248, 192, 64), "w": Color8(255, 244, 200),
}
const SPARK_COLOR := Color8(255, 200, 80)
const FLAME_FPS := 7.0

var _flames: Array[MeshInstance3D] = []
var _fire_top := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _spark_timer := 0.4
var _puff_timer := 0.8


func _ready() -> void:
	_rng.randomize()
	build(_make_layout())
	_add_path_end()
	_add_fires()


func _make_layout() -> ZoneLayout:
	var layout := ZoneLayout.new()
	layout.origin = ORIGIN
	layout.size = SIZE
	# L'herbe de la ville, sans couture avec celle du modèle.
	layout.ground_art[GRASS] = TownBackdrop.TOWN_GRASS
	for y in SIZE.y:
		for x in SIZE.x:
			layout.ground[Vector2i(x, y)] = GRASS
	var reserved := {}
	# Terre battue : la clairière, le chemin vers la ville et le sentier du nord, bordés
	# d'herbe. Le chemin continue au-delà de la zone (pas de bord de ce côté).
	var sand := {}
	for rect: Rect2i in [PLAZA, TRAIL, ENTRY.grow_side(SIDE_RIGHT, 1)]:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				sand[Vector2i(x, y)] = true
	for cell: Vector2i in sand:
		var local := layout.to_local(cell)
		if not Rect2i(Vector2i.ZERO, SIZE).has_point(local):
			continue
		layout.overlay[local] = SAND + _sand_part(sand, cell)
		reserved[local] = true
	# On marche sur le chemin vers la ville.
	for y in range(ENTRY.position.y, ENTRY.end.y):
		for x in range(ENTRY.position.x, ENTRY.end.x):
			var local := layout.to_local(Vector2i(x, y))
			layout.walkable[local] = true
			reserved[local] = true
	# On marche sur la clairière, sauf sous les décors, et sur la case du gardien.
	for y in range(PLAZA.position.y, PLAZA.end.y):
		for x in range(PLAZA.position.x, PLAZA.end.x):
			layout.walkable[layout.to_local(Vector2i(x, y))] = true
	for entry: Array in DECOR:
		var prop := ExpeditionProp.new()
		prop.mesh = load((entry[0] as String) % [entry[1], entry[1]])
		prop.footprint = entry[3]
		var cell: Vector2i = entry[2]
		layout.props.append({"cell": layout.to_local(cell), "prop": prop})
		_block(layout, reserved, Rect2i(cell, prop.footprint))
	# L'arche ne laisse passer qu'au milieu : le gardien s'y tient.
	layout.walkable[layout.to_local(GUARD_CELL)] = true
	# Barrières, puis de l'herbe rase jusqu'à la ville.
	for entry: Array in FENCES:
		var rect: Rect2i = entry[0]
		var fence: Mesh = load(CAMP % [entry[1], entry[1]])
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var prop := ExpeditionProp.new()
				prop.mesh = fence
				layout.props.append({"cell": layout.to_local(Vector2i(x, y)), "prop": prop})
				_block(layout, reserved, Rect2i(x, y, 1, 1))
	for y in range(OPEN_FROM_Y - ORIGIN.y, SIZE.y):
		for x in SIZE.x:
			reserved[Vector2i(x, y)] = true
	# Autour du camp : la forêt.
	ZoneGenerator.new().fill_walls(load(TREES_FROM), layout, reserved, 17)
	return layout


## Les cases du décor ne sont ni praticables, ni boisées.
func _block(layout: ZoneLayout, reserved: Dictionary, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var local := layout.to_local(Vector2i(x, y))
			layout.walkable.erase(local)
			reserved[local] = true


## Tuile de terre battue d'après ses voisines : bord ou coin là où l'herbe commence.
static func _sand_part(sand: Dictionary, cell: Vector2i) -> Vector2i:
	var part := Vector2i.ONE
	if not sand.has(cell + Vector2i.LEFT):
		part.x = 0
	elif not sand.has(cell + Vector2i.RIGHT):
		part.x = 2
	if not sand.has(cell + Vector2i.UP):
		part.y = 0
	elif not sand.has(cell + Vector2i.DOWN):
		part.y = 2
	return part


## Bout du chemin, de la fin de la zone à la rue de la ville : les tuiles de terre du
## chemin (milieu, bords d'herbe en haut et en bas), juste au-dessus du sol du modèle.
func _add_path_end() -> void:
	var sheet: Image = (TileZone.TILESHEET as Texture2D).get_image()
	if sheet == null:  # sans rendu
		return
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var x0 := (ORIGIN.x + SIZE.x) * TILE
	var z0 := ENTRY.position.y * TILE
	var w := PATH_END_X - x0
	var h := ENTRY.size.y * TILE
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for row in ENTRY.size.y:
		var part := Vector2i(1, 0 if row == 0 else (2 if row == ENTRY.size.y - 1 else 1))
		for x in range(0, w, TILE):
			image.blit_rect(sheet, Rect2i((SAND + part) * TILE, Vector2i(mini(TILE, w - x), TILE)), Vector2i(x, row * TILE))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2(x0, z0), Vector2(x0 + w, z0), Vector2(x0 + w, z0 + h), Vector2(x0, z0 + h)]
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector2 = corners[i]
		st.set_uv((p - corners[0]) / Vector2(w, h))
		st.add_vertex(Vector3(p.x, ground_height + 0.1, p.y))
	var mat := ShaderMaterial.new()
	mat.shader = MapMaterials.SHADER
	mat.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(image))
	var path_end := MeshInstance3D.new()
	path_end.name = "PathEnd"
	path_end.mesh = st.commit()
	path_end.set_surface_override_material(0, mat)
	add_child(path_end)


# --- Feu de camp et torches -----------------------------------------------------------------

func _add_fires() -> void:
	_flames.append(_flame(LifeSprites.art(CAMPFIRE, FLAME_COLORS), Vector2(12, 14), _center(FIRE_CELL) + Vector3(0, 0.5, 1.0), "FlameCamp"))
	var torch := LifeSprites.art(FLAME, FLAME_COLORS)
	for i in TORCHES.size():
		var top := _center(TORCHES[i]) + Vector3(0, TORCH_TOP - 2.0, 0.5)
		_flames.append(_flame(torch, Vector2(10, 12), top, "FlameTorch%d" % i))
	_fire_top = _center(FIRE_CELL) + Vector3(0, 12.0, 1.0)


func _center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * TILE, ground_height, (cell.y + 0.5) * TILE)


## Flamme animée (trois images côte à côte), debout comme les décors du tileset.
func _flame(texture: Texture2D, size: Vector2, at: Vector3, node_name: String) -> MeshInstance3D:
	var sprite := TileZone.standing_sprite(Rect2(Vector2.ZERO, size), texture)
	sprite.name = node_name
	sprite.position = at
	sprite.set_meta(&"phase", _rng.randi_range(0, 2))
	add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var tick := int(Time.get_ticks_msec() / 1000.0 * FLAME_FPS)
	for sprite in _flames:
		var frame := (tick + int(sprite.get_meta(&"phase"))) % 3
		var mat := (sprite.mesh as QuadMesh).material as ShaderMaterial
		mat.set_shader_parameter("region", Vector4(frame / 3.0, 0, 1.0 / 3.0, 1))
	_spark_timer -= delta
	if _spark_timer <= 0.0:
		_spark_timer = _rng.randf_range(0.25, 0.7)
		_spark()
	_puff_timer -= delta
	if _puff_timer <= 0.0:
		_puff_timer = _rng.randf_range(1.0, 1.8)
		_puff()


## Étincelle : monte en zigzag au-dessus du feu et s'éteint.
func _spark() -> void:
	var spark := LifeSprites.billboard(LifeSprites.drop_texture(SPARK_COLOR))
	spark.name = "Spark"
	spark.scale = Vector3.ONE * 0.5
	var start := _fire_top + Vector3(_rng.randf_range(-3, 3), 0, 1)
	spark.position = start
	add_child(spark)
	var drift := _rng.randf_range(-4.0, 4.0)
	var rise := _rng.randf_range(14.0, 26.0)
	var tween := spark.create_tween()
	tween.tween_method(func(t: float) -> void:
		spark.position = (start + Vector3(drift * t + sin(t * 9.0), rise * t, 0)).floor()
		, 0.0, 1.0, _rng.randf_range(0.6, 1.1))
	tween.tween_callback(spark.queue_free)


## Petite fumée claire au-dessus du feu (celle des cheminées de la ville).
func _puff() -> void:
	LifeSprites.smoke_puff(self, _fire_top + Vector3(_rng.randf_range(-1, 1), 6, 0), _rng.randf_range(18.0, 26.0),
		_rng.randf_range(2.2, 3.0), 7.0)
