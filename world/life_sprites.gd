class_name LifeSprites
extends RefCounted
## Petits sprites de la vie d'ambiance, partagés par la faune des expéditions
## (AmbientFauna) et la vie de la ville (TownLife) : icônes des Pokémon, ombres, images en
## pixel art décrites en texte, gouttes et ronds dans l'eau. Tout est mis en cache.

const SPRITE_SHADER := preload("res://shaders/pixel_sprite.gdshader")
const SHADOW_SHADER := preload("res://shaders/pixel_sprite_shadow.gdshader")
const SHADOW_LIFT := 0.8

static var _icons := {}  # espèce -> [texture, pixels vides sous les pieds, lignes vides en haut]
static var _shadows := {}  # [taille, opacité] -> texture
static var _arts := {}  # [images, couleurs] -> texture
static var _drops := {}  # couleur -> texture


## Icône de menu de l'espèce, les pixels vides sous ses pieds (pour la poser au sol) et
## les lignes vides en haut. Vide si l'espèce n'existe pas.
static func icon(kind: StringName) -> Array:
	if _icons.has(kind):
		return _icons[kind]
	var result := []
	var species := PokemonSpecies.find(kind)
	var texture := MenuSprites.pokemon_icon(species) if species != null else null
	var image := texture.get_image() if texture != null else null
	if image != null and not image.is_empty():
		var bottom := image.get_height() - 1
		while bottom > 0 and not row_has_pixels(image, bottom):
			bottom -= 1
		var top := 0
		while top < bottom and not row_has_pixels(image, top):
			top += 1
		result = [texture, float(image.get_height() - 1 - bottom), top]
	_icons[kind] = result
	return result


static func row_has_pixels(image: Image, y: int) -> bool:
	for x in image.get_width():
		if image.get_pixel(x, y).a > 0.5:
			return true
	return false


## Ombre ovale, dessinée à l'écran sous l'animal (comme celle des personnages).
static func shadow(size: Vector2i, alpha: float) -> MeshInstance3D:
	var key := [size, alpha]
	if not _shadows.has(key):
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		var half := Vector2(size) / 2.0
		for y in size.y:
			for x in size.x:
				if ((Vector2(x + 0.5, y + 0.5) - half) / half).length_squared() <= 1.0:
					image.set_pixel(x, y, Color(0, 0, 0, alpha))
		_shadows[key] = ImageTexture.create_from_image(image)
	var quad := QuadMesh.new()
	quad.size = Vector2(size)
	var mat := ShaderMaterial.new()
	mat.shader = SHADOW_SHADER
	mat.set_shader_parameter("sheet", _shadows[key])
	mat.set_shader_parameter("depth_shift", 1.5)
	mat.set_shader_parameter("upright_depth", false)
	quad.material = mat
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.extra_cull_margin = 64.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0, SHADOW_LIFT, 0)
	return node


## Planche en pixel art : `frames` est une liste d'images, chacune une liste de lignes de
## même largeur ; chaque caractère est une couleur de `colors` (les autres sont vides).
## Les images sont rangées côte à côte.
static func art(frames: Array, colors: Dictionary) -> Texture2D:
	var key := [frames, colors]
	if _arts.has(key):
		return _arts[key]
	_arts[key] = ImageTexture.create_from_image(art_image(frames, colors))
	return _arts[key]


## L'image de `art` (à composer avec d'autres images : une texture ne se relit pas sans
## carte graphique).
static func art_image(frames: Array, colors: Dictionary) -> Image:
	var first: Array = frames[0]
	var width := (first[0] as String).length()
	var image := Image.create(width * frames.size(), first.size(), false, Image.FORMAT_RGBA8)
	for f in frames.size():
		var rows: Array = frames[f]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if colors.has(row[x]):
					image.set_pixel(f * width + x, y, colors[row[x]])
	return image


## Carré de 2 × 2 pixels (goutte, grain de poussière, fumée).
static func drop_texture(color: Color) -> Texture2D:
	if not _drops.has(color):
		var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		image.fill(color)
		_drops[color] = ImageTexture.create_from_image(image)
	return _drops[color]


## Sprite toujours face à l'écran, net au pixel (particules, bulles).
static func billboard(texture: Texture2D) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.pixel_size = 1.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sprite


## Quad debout du shader des personnages (pixel_sprite), dont le pied est l'origine ;
## prêt pour le fondu en trame (`fade_amount`).
static func quad_sprite(texture: Texture2D, size: Vector2) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y / 2.0, 0)
	var mat := ShaderMaterial.new()
	mat.shader = SPRITE_SHADER
	mat.set_shader_parameter("sheet", texture)
	mat.set_shader_parameter("depth_shift", 2.0)
	mat.set_shader_parameter("fade_min", Vector3(-1.0e9, -1.0e9, -1.0e9))
	mat.set_shader_parameter("fade_max", Vector3(1.0e9, 1.0e9, 1.0e9))
	quad.material = mat
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.extra_cull_margin = 64.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Région (image `frame`, largeur `frame_size`) d'une planche pour le shader pixel_sprite,
## retournée si `flipped` ; seulement les `rows` premières lignes (toutes si -1).
static func region(sheet_size: Vector2, frame: int, frame_size: Vector2, flipped := false, top := 0.0, rows := -1.0) -> Vector4:
	var h := frame_size.y if rows < 0.0 else rows
	var r := Vector4(frame * frame_size.x / sheet_size.x, top / sheet_size.y, frame_size.x / sheet_size.x, h / sheet_size.y)
	if flipped:
		r = Vector4(r.x + r.z, r.y, -r.z, r.w)
	return r


static var _leaves := {}  # [couleurs, image] -> texture
## Feuille de 4 × 3 pixels : à plat (image 0) ou de profil, quand elle tourne (image 1).
static func leaf(colors: Array, frame: int) -> Texture2D:
	var key := [colors, frame]
	if not _leaves.has(key):
		var rows: Array = [".aa.", "aabb", "..b."] if frame == 0 else ["....", ".aab", "...."]
		var image := Image.create(4, 3, false, Image.FORMAT_RGBA8)
		for y in rows.size():
			var row: String = rows[y]
			for x in 4:
				if row[x] != ".":
					image.set_pixel(x, y, colors[0] if row[x] == "a" else colors[1])
		_leaves[key] = ImageTexture.create_from_image(image)
	return _leaves[key]


static var _rings := {}  # [rayon, taille, couleur] -> texture
## Cercle d'un pixel d'épaisseur (rond dans l'eau), dans une image de `size` pixels.
static func ring(radius: int, size: int, color: Color) -> Texture2D:
	var key := [radius, size, color]
	if not _rings.has(key):
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var center := Vector2(size, size) / 2.0
		for y in size:
			for x in size:
				var d := (Vector2(x + 0.5, y + 0.5) - center).length()
				if absf(d - radius) < 0.6:
					image.set_pixel(x, y, color)
		_rings[key] = ImageTexture.create_from_image(image)
	return _rings[key]


## Point du sol (à la hauteur `ground_y`) au centre de la vue : la vie d'ambiance ne
## s'anime qu'autour. Null hors de l'arbre ou sans caméra.
static func view_focus(node: Node3D, ground_y: float) -> Variant:
	var camera := node.get_viewport().get_camera_3d() if node.is_inside_tree() else null
	if camera == null:
		return null
	var dir := -camera.global_basis.z
	if dir.y > -0.01:
		return camera.global_position
	return camera.global_position + dir * ((ground_y - camera.global_position.y) / dir.y)


const RIPPLE_SIZES := [3, 5, 7]
## Rond dans l'eau qui s'élargit (rayons RIPPLE_SIZES), posé à plat en `at` sous `parent`.
static func ripple(parent: Node3D, at: Vector3, color: Color) -> void:
	var size: int = RIPPLE_SIZES[-1] * 2 + 2
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var node := MeshInstance3D.new()
	node.name = "Ripple"
	node.mesh = plane
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at + Vector3(0, SHADOW_LIFT, 0)
	parent.add_child(node)
	var tween := node.create_tween()
	for radius: int in RIPPLE_SIZES:
		tween.tween_callback(func() -> void: mat.albedo_texture = ring(radius, size, color))
		tween.tween_interval(0.16)
	tween.tween_callback(node.queue_free)


const SMOKE := [[".a.", "aba", ".a."], ["ab", "ba"], ["a"]]
const SMOKE_COLORS := {"a": Color(0.86, 0.86, 0.88), "b": Color(0.96, 0.96, 0.97)}
## Bouffée de fumée claire (cheminée, feu de camp) : monte de `rise` unités en `life`
## secondes en dérivant de `drift` avec le vent, et rapetisse jusqu'à disparaître.
static func smoke_puff(parent: Node3D, start: Vector3, rise: float, life: float, drift: float) -> void:
	var puff := billboard(art([SMOKE[0]], SMOKE_COLORS))
	puff.name = "Smoke"
	puff.position = start
	parent.add_child(puff)
	var tween := puff.create_tween()
	tween.tween_method(func(t: float) -> void:
		puff.position = (start + Vector3(t * drift + sin(t * 5.0) * 1.5, t * rise, 0)).floor()
		puff.texture = art([SMOKE[mini(int(t * 3.0), 2)]], SMOKE_COLORS)
		, 0.0, 1.0, life)
	tween.tween_callback(puff.queue_free)
