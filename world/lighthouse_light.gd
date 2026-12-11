class_name LighthouseLight
extends Node3D
## Le feu du phare du port, à placer sous le modèle du phare (MapObject3D) : deux
## faisceaux opposés tournent lentement au-dessus de la lanterne, et la lanterne lance un
## éclat chaque fois qu'un faisceau passe face à l'écran. Le faisceau immobile peint dans
## le modèle est retiré. Animation locale (chaque ordinateur la joue de son côté).

const BEAM_SHADER := preload("res://shaders/light_beam.gdshader")
## Surfaces du modèle : le faisceau peint (retiré) et la lampe (qui s'allume).
const BEAM_SURFACE := "lhouse3"
const LAMP_SURFACE := "lhouse4"
## Éclat de la lanterne : petite étoile, deux tailles.
const GLINT := [[
	".......",
	"...a...",
	"..aba..",
	".abwba.",
	"..aba..",
	"...a...",
	".......",
], [
	"...a...",
	"...b...",
	"..bwb..",
	"abwwwba",
	"..bwb..",
	"...b...",
	"...a...",
]]
const GLINT_COLORS := {"a": Color8(248, 216, 120), "b": Color8(255, 240, 176), "w": Color8(255, 255, 240)}

## Hauteur des faisceaux et du centre de la lanterne (unités du modèle).
@export var beam_height := 67.4
@export var lamp_height := 70.0
## Durée d'un tour, en secondes.
@export var period := 9.0
## Longueur d'un faisceau, et sa largeur au bout.
@export var beam_length := 150.0
@export var beam_width := 26.0
@export_range(0.0, 1.0) var strength := 0.32

## Copie du modèle sans le faisceau peint, partagée par tous les chargements.
static var _stripped := {}

var _pivot: Node3D
var _glint: Sprite3D
var _lamp: ShaderMaterial


func _ready() -> void:
	var model := get_parent() as MeshInstance3D
	# Les enfants sont prêts avant leur parent : le modèle prendra ses matériaux
	# (MapObject3D) sur la copie.
	if model != null and model.mesh is ArrayMesh:
		model.mesh = _without_beam(model.mesh as ArrayMesh)
	_pivot = Node3D.new()
	_pivot.name = "Beams"
	_pivot.position.y = beam_height
	add_child(_pivot)
	var beams := MeshInstance3D.new()
	beams.name = "Beam"
	beams.mesh = _beam_mesh()
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.extra_cull_margin = beam_length
	_pivot.add_child(beams)
	_glint = LifeSprites.billboard(LifeSprites.art(GLINT, GLINT_COLORS))
	_glint.name = "Glint"
	_glint.hframes = 2
	_glint.position = Vector3(0, lamp_height, 18.0)
	_glint.visible = false
	add_child(_glint)
	_find_lamp.call_deferred()


## Le modèle sans la surface du faisceau peint (rien à retirer : le modèle tel quel).
static func _without_beam(mesh: ArrayMesh) -> ArrayMesh:
	if _stripped.has(mesh):
		return _stripped[mesh]
	var copy := mesh
	for i in mesh.get_surface_count():
		if mesh.surface_get_name(i) != BEAM_SURFACE:
			continue
		var arrays := mesh.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			break
		copy = mesh.duplicate() as ArrayMesh
		# Les matériaux importés suivent la copie : MapMaterials y retrouve les textures
		# (les opacités du .mtl, lues d'après le chemin du modèle, valent toutes 1 ici).
		copy.surface_remove(i)
		break
	_stripped[mesh] = copy
	return copy


func _find_lamp() -> void:
	var model := get_parent() as MeshInstance3D
	if model == null or not (model.mesh is ArrayMesh):
		return
	for i in model.mesh.get_surface_count():
		if (model.mesh as ArrayMesh).surface_get_name(i) == LAMP_SURFACE:
			_lamp = model.get_surface_override_material(i) as ShaderMaterial


## Deux faisceaux opposés, à plat : chacun s'élargit de la lanterne vers le large.
func _beam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		var near := 4.0
		var corners := [
			[Vector3(-near / 2.0, 0, 0), Vector2(0, 0)], [Vector3(near / 2.0, 0, 0), Vector2(0, 1)],
			[Vector3(beam_width / 2.0, 0, beam_length * side), Vector2(1, 1)],
			[Vector3(-beam_width / 2.0, 0, beam_length * side), Vector2(1, 0)],
		]
		for index in [0, 1, 2, 0, 2, 3]:
			st.set_uv(corners[index][1])
			st.add_vertex(corners[index][0])
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter("strength", strength)
	st.set_material(mat)
	return st.commit()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():  # carte cachée (l'hôte garde les cartes chargées)
		return
	var angle := fposmod(Time.get_ticks_msec() / 1000.0 / period, 1.0) * TAU
	_pivot.rotation.y = angle
	# Un faisceau vers l'écran (vers +z) : la lanterne brille.
	var facing := absf(cos(angle))
	var flash := pow(facing, 24.0)
	_glint.visible = flash > 0.15
	_glint.frame = 1 if flash > 0.6 else 0
	if _lamp != null:
		_lamp.set_shader_parameter("brightness", 1.0 + 0.5 * flash)
