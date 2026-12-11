class_name Npc
extends Interactable
## Personnage non joueur, à qui l'on peut parler (voir Interactable : case, nom, répliques,
## portée).
## Il occupe une case (bloquante) et se tourne vers le joueur qui lui adresse la parole.
## À placer sous Objects dans une carte (GameMap) ; régler `cell` plutôt que la position.
##
## Pour donner vie à la ville, il se tourne de temps en temps et fait quelques pas autour
## de sa case de départ, sans s'en éloigner de plus de `wander_radius` cases. C'est l'hôte
## qui décide de ces mouvements et les annonce aux joueurs présents sur sa carte : tout
## le monde voit donc le PNJ au même endroit. Il s'arrête un moment quand quelqu'un lui parle.
## Avec une ronde (`route`), il va de case en case plutôt que d'errer.
##
## Le reste est décoratif et calculé par chaque ordinateur : le Pokémon qui le suit
## (`companion`) et une petite bulle de temps en temps (`idle_emote`).

const MOVE_TIME := 0.35
## Attente entre deux gestes, en secondes (tirée au hasard dans cet intervalle).
const IDLE_TIME := Vector2(2.0, 5.0)
## Durée pendant laquelle il reste immobile après qu'on lui a parlé.
const TALK_PAUSE := 8.0
const DIRECTIONS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT]
## Pause à chaque point de la ronde, en secondes.
const ROUTE_WAIT := Vector2(1.0, 3.0)
## Bloqué plus longtemps que ça (un joueur sur le chemin), il passe au point suivant.
const ROUTE_GIVE_UP := 6.0
## Attente entre deux bulles, en secondes.
const EMOTE_EVERY := Vector2(7.0, 14.0)
const EMOTE_TIME := 1.6
const BUBBLE_COLORS := {"k": Color(0.2, 0.2, 0.26), "w": Color(1, 1, 1), "n": Color(0.36, 0.5, 0.9), "r": Color(0.9, 0.3, 0.3)}
const BUBBLES := {
	&"note": [".kkkkkkk.", "kwwwwnnwk", "kwwwwnwnk", "kwwwwnwwk", "kwwnnnwwk", "kwwnnnwwk", ".kkkkkkk.", "...kwk...", "....k...."],
	&"dots": [".kkkkkkk.", "kwwwwwwwk", "kwwwwwwwk", "kwnwnwnwk", "kwwwwwwwk", "kwwwwwwwk", ".kkkkkkk.", "...kwk...", "....k...."],
	&"heart": [".kkkkkkk.", "kwwwwwwwk", "kwrrwrrwk", "kwrrrrrwk", "kwwrrrwwk", "kwwwrwwwk", ".kkkkkkk.", "...kwk...", "....k...."],
}

## Direction regardée au départ.
@export var facing := Vector2i.DOWN
## Personnage utilisé : nom d'un fichier de data/characters (voir CharacterSheet).
@export var sheet := "ethan"
## Teinte appliquée au sprite, pour distinguer le PNJ d'un joueur utilisant la même planche.
@export var tint := Color.WHITE
## Distance maximale, en cases, à laquelle il s'éloigne de sa case de départ.
## 0 : il ne se déplace pas, mais se tourne quand même de temps en temps.
@export var wander_radius := 2
## Se tourne de temps en temps. Faux : garde sa direction (vendeur derrière un comptoir).
@export var looks_around := true
## Dresseur : après ses répliques, il propose un combat (voir BattleService). Vide = simple habitant.
@export var trainer: TrainerData
## Infirmière : après ses répliques, elle soigne l'équipe du joueur.
@export var heals_party := false
## Vendeur : après ses répliques, il ouvre sa boutique (achat et vente).
@export var shop: ShopData
## Ronde : cases à rejoindre l'une après l'autre, en boucle (vide : il erre autour de sa
## case de départ, voir wander_radius). Il passe par des cases praticables.
@export var route: Array[Vector2i] = []
## Pokémon qui le suit à une case derrière (nom d'espèce, comme &"lillipup") ; vide :
## aucun. Il occupe sa case (voir Companion) et l'on peut lui parler.
@export var companion: StringName
## Ce que l'on lit en parlant à son Pokémon (vide : une réplique selon l'espèce).
@export_multiline var companion_lines: PackedStringArray = []
## Bulle qu'il affiche de temps en temps : &"note", &"dots", &"heart", ou vide.
@export var idle_emote: StringName

var moving := false

var _home := Vector2i.ZERO
var _home_facing := Vector2i.DOWN
var _sprite: CharacterSprite
var _tween: Tween
var _left_foot := false
var _wait := 0.0
var _pause := 0.0
var _route_index := 0
var _blocked := 0.0
var _pet: Companion
var _pet_sprite: MeshInstance3D
var _pet_material: ShaderMaterial
var _pet_size := Vector2.ONE
var _pet_sheet := Vector2.ONE
var _pet_top := 0.0
var _pet_cell := Vector2i.ZERO
var _pet_flipped := false
var _pet_tween: Tween
var _pet_hop := 0.0
var _bubble: Sprite3D
var _emote_timer := 0.0
var _time := 0.0


func _ready() -> void:
	super._ready()
	add_to_group("npcs")
	_home = cell
	_home_facing = facing
	position = _map.cell_to_3d(cell)
	_sprite = CharacterSprite.new()
	add_child(_sprite)
	_sprite.setup(sheet, tint)
	_sprite.set_pose(facing, CharacterSprite.IDLE_FRAME)
	_wait = randf_range(IDLE_TIME.x, IDLE_TIME.y)
	_emote_timer = randf_range(2.0, EMOTE_EVERY.y)
	if not String(companion).is_empty():
		_make_companion()
	Network.session_started.connect(_on_session_started)
	Network.session_ended.connect(_on_session_ended)
	if Network.active and not multiplayer.is_server():
		# Carte chargée en cours de partie : position actuelle auprès de l'hôte.
		_request_state.rpc_id(1)


func _process(delta: float) -> void:
	_decorate(delta)
	# Seul l'hôte décide des gestes des PNJ.
	if not (Network.active and multiplayer.is_server()) or moving:
		return
	if _pause > 0.0:
		_pause -= delta
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if not route.is_empty():
		_follow_route()
		return
	_wait = randf_range(IDLE_TIME.x, IDLE_TIME.y)
	var dir: Vector2i = DIRECTIONS.pick_random()
	var target := cell + dir
	var near_home := absi(target.x - _home.x) <= wander_radius and absi(target.y - _home.y) <= wander_radius
	if wander_radius > 0 and randf() < 0.5 and near_home and _can_step(target):
		_broadcast(&"_apply_move", [target, dir])
	elif dir != facing and looks_around:
		_broadcast(&"_apply_face", [dir])


## Un pas vers le prochain point de sa ronde (chez l'hôte).
func _follow_route() -> void:
	var goal := route[_route_index % route.size()]
	if cell == goal:
		_route_index = (_route_index + 1) % route.size()
		_wait = randf_range(ROUTE_WAIT.x, ROUTE_WAIT.y)
		_blocked = 0.0
		return
	var gap := goal - cell
	var across := Vector2i(signi(gap.x), 0)
	var down := Vector2i(0, signi(gap.y))
	var tries: Array[Vector2i] = [across, down]
	if absi(gap.y) > absi(gap.x):
		tries = [down, across]
	for dir in tries:
		if dir != Vector2i.ZERO and _can_step(cell + dir):
			_blocked = 0.0
			_wait = 0.0
			_broadcast(&"_apply_move", [cell + dir, dir])
			return
	# Quelqu'un lui barre la route : il attend, puis renonce à ce point.
	_wait = 0.5
	_blocked += 0.5
	if _blocked >= ROUTE_GIVE_UP:
		_blocked = 0.0
		_route_index = (_route_index + 1) % route.size()


## Un pas possible vers `target` : case libre, ou celle de son propre Pokémon (ils
## échangent alors leurs places).
func _can_step(target: Vector2i) -> bool:
	if _map.can_step(cell, target):
		return true
	if _pet == null or target != _pet.cell or not _map.can_move(cell, target):
		return false
	if Game.world != null:
		for p in Game.world.players_on(_map.map_id):
			if p.cell == target:
				return false
	return true


## Il se tourne vers le joueur qui lui parle et s'arrête un moment.
func on_interact_started(_player: Player, from: Vector2i) -> void:
	talk_to(from)


## Après ses répliques : boutique, combat ou soins selon son rôle.
func on_interact_finished(_player: Player) -> void:
	if shop != null and Game.shop != null:
		Game.shop.open(shop)
		return
	var battles := Game.battles
	if battles == null:
		return
	if trainer != null and can_battle(multiplayer.get_unique_id()):
		battles.request_trainer_battle(self)
	elif heals_party:
		battles.request_heal()


## Appelé par le joueur qui lui parle : il se tourne vers lui et s'arrête un moment.
## Ce dresseur accepte-t-il de se battre contre ce joueur ? (Point d'extension : un
## dresseur d'expédition déjà battu refuse.)
func can_battle(_peer_id: int) -> bool:
	return trainer != null


func talk_to(direction: Vector2i) -> void:
	_show_facing(direction)
	if multiplayer.is_server():
		_on_talked(direction)
	else:
		_talked.rpc_id(1, direction)


func _show_facing(direction: Vector2i) -> void:
	facing = direction
	if not moving:
		_sprite.set_pose(facing, CharacterSprite.IDLE_FRAME)


func _on_talked(direction: Vector2i) -> void:
	_pause = TALK_PAUSE
	if not moving:
		_broadcast(&"_apply_face", [direction])


func _on_session_started() -> void:
	if not multiplayer.is_server():
		# Récupère la position actuelle auprès de l'hôte (utile en cours de partie).
		_request_state.rpc_id(1)


func _on_session_ended() -> void:
	# Hors session, chacun retrouve sa place de départ.
	if _tween != null:
		_tween.kill()
	moving = false
	cell = _home
	facing = _home_facing
	position = _map.cell_to_3d(cell)
	_sprite.set_pose(facing, CharacterSprite.IDLE_FRAME)
	_pet_home()


@rpc("any_peer", "call_remote", "reliable")
func _talked(direction: Vector2i) -> void:
	if multiplayer.is_server():
		_on_talked(direction)


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_apply_state.rpc_id(multiplayer.get_remote_sender_id(), cell, facing)


@rpc("authority", "call_local", "reliable")
func _apply_move(new_cell: Vector2i, dir: Vector2i) -> void:
	var old_cell := cell
	cell = new_cell
	facing = dir
	moving = true
	# Un pas sur deux avec l'autre pied, puis retour à la pose de repos.
	_left_foot = not _left_foot
	_sprite.set_pose(facing, 0 if _left_foot else 2)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_position, position, _map.cell_to_3d(cell), MOVE_TIME)
	_tween.parallel().tween_callback(_sprite.set_pose.bind(facing, CharacterSprite.IDLE_FRAME)).set_delay(MOVE_TIME * 0.6)
	_tween.finished.connect(func() -> void: moving = false)
	_pet_follow(old_cell)


@rpc("authority", "call_local", "reliable")
func _apply_face(dir: Vector2i) -> void:
	_show_facing(dir)


@rpc("authority", "call_remote", "reliable")
func _apply_state(new_cell: Vector2i, new_facing: Vector2i) -> void:
	if _tween != null:
		_tween.kill()
	moving = false
	cell = new_cell
	facing = new_facing
	position = _map.cell_to_3d(cell)
	_sprite.set_pose(facing, CharacterSprite.IDLE_FRAME)
	_pet_home()


## Applique un geste chez l'hôte et chez les joueurs présents sur la carte du PNJ
## (les autres n'ont pas cette carte chargée).
func _broadcast(method: StringName, args: Array) -> void:
	callv(method, args)
	if Game.world == null:
		return
	for peer in Game.world.peers_on(_map.map_id):
		if peer != multiplayer.get_unique_id():
			rpc_id.callv([peer, method] + args)


func _set_position(pos: Vector3) -> void:
	# Position calée sur le pixel, pour que le sprite ne tremble pas.
	position = pos.round()


# --- Décor (chaque ordinateur de son côté) --------------------------------------------------

func _decorate(delta: float) -> void:
	_time += delta
	if not is_visible_in_tree():
		return
	if _pet != null and (_pet_tween == null or not _pet_tween.is_running()):
		# De temps en temps, son Pokémon fait un petit bond sur place.
		_pet_hop = maxf(0.0, _pet_hop - delta)
		if _pet_hop <= 0.0 and fmod(_time + float(get_instance_id() % 97), 5.0) < delta:
			_pet_hop = 0.3
		_pet_sprite.position.y = 2.0 + floorf(sin(_pet_hop / 0.3 * PI) * 2.0) if _pet_hop > 0.0 else 2.0
	if not String(idle_emote).is_empty() and BUBBLES.has(idle_emote):
		_emote_timer -= delta
		if _emote_timer <= 0.0:
			_emote_timer = randf_range(EMOTE_EVERY.x, EMOTE_EVERY.y)
			_show_bubble()


## Hauteur, dans le monde, du haut de sa tête : le sprite fait sprite_height() pixels à
## l'écran, et la caméra inclinée raccourcit les hauteurs du monde.
func _head_height() -> float:
	return (CharacterSprite.SPRITE_LIFT + _sprite.sprite_height()) / cos(deg_to_rad(CameraRig.DEFAULT_PROFILE.pitch))


func _show_bubble() -> void:
	if _bubble == null:
		_bubble = LifeSprites.billboard(LifeSprites.art([BUBBLES[idle_emote]], BUBBLE_COLORS))
		_bubble.name = "Bubble"
		_bubble.offset = Vector2(0, 4)
		add_child(_bubble)
	_bubble.position = Vector3(6, _head_height(), CharacterSprite.FEET_OFFSET)
	_bubble.visible = true
	get_tree().create_timer(EMOTE_TIME).timeout.connect(func() -> void:
		if is_instance_valid(_bubble):
			_bubble.visible = false)


## Le Pokémon qui le suit : son icône de menu, debout au sol, avec son ombre.
func _make_companion() -> void:
	var icon := LifeSprites.icon(companion)
	if icon.is_empty():
		return
	var texture: Texture2D = icon[0]
	_pet_sheet = texture.get_size()
	_pet_top = icon[2]
	_pet_size = Vector2(texture.get_width(), texture.get_height() - icon[2] - icon[1])
	_pet = Companion.new()
	_pet.name = "Companion"
	_pet.leader = self
	var species := PokemonSpecies.find(companion)
	_pet.display_name = species.name if species != null else String(companion).capitalize()
	# Indépendant du PNJ : il le suit avec un pas de retard.
	_pet.top_level = true
	add_child(_pet)
	_pet_sprite = LifeSprites.quad_sprite(texture, _pet_size)
	_pet_sprite.position = Vector3(0, 2.0, 2.0)
	_pet_material = (_pet_sprite.mesh as QuadMesh).material as ShaderMaterial
	_pet.add_child(_pet_sprite)
	_pet.add_child(LifeSprites.shadow(Vector2i(13, 4), 0.3))
	_pet_home()


func companion_node() -> Companion:
	return _pet


func companion_cell() -> Vector2i:
	return _pet_cell


## Répliques de son Pokémon quand on lui parle.
func companion_dialogue() -> PackedStringArray:
	if not companion_lines.is_empty():
		return companion_lines
	var pet_name := _pet.display_name if _pet != null else ""
	return PackedStringArray(["« %s ! »" % pet_name,
		"%s a l'air de bien s'entendre avec %s." % [pet_name, display_name.to_lower() if not display_name.is_empty() else "son dresseur"]])


## Le joueur parle à son Pokémon : il se tourne vers lui et fait un petit bond, avec un cœur.
func companion_greet(from: Vector2i) -> void:
	if _pet == null:
		return
	_pet_face(from)
	_pet_hop = 0.3
	var heart := LifeSprites.billboard(LifeSprites.art([BUBBLES[&"heart"]], BUBBLE_COLORS))
	heart.name = "Heart"
	heart.offset = Vector2(0, 4)
	heart.position = Vector3(0, (_pet_size.y + 6.0) / cos(deg_to_rad(CameraRig.DEFAULT_PROFILE.pitch)), 2.0)
	_pet.add_child(heart)
	get_tree().create_timer(EMOTE_TIME).timeout.connect(heart.queue_free)


## Le Pokémon reprend sa place derrière le PNJ (arrivée, remise à zéro).
func _pet_home() -> void:
	if _pet == null:
		return
	if _pet_tween != null:
		_pet_tween.kill()
	# Hors de la grille le temps de chercher : sa propre case ne doit pas compter comme prise.
	_pet.cell = Vector2i(-100000, -100000)
	var spot := cell - facing
	for dir in [-facing, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
		if _map.can_move(cell, cell + dir) and _map.is_cell_free(cell + dir):
			spot = cell + dir
			break
	_pet_cell = spot
	_pet.cell = spot
	_pet.global_position = _map.cell_to_3d(spot)
	_pet_face(cell - spot)


func _pet_follow(old_cell: Vector2i) -> void:
	if _pet == null or old_cell == _pet_cell:
		return
	var dir := old_cell - _pet_cell
	_pet_cell = old_cell
	_pet.cell = old_cell
	_pet_face(dir)
	if _pet_tween != null:
		_pet_tween.kill()
	_pet_tween = create_tween()
	_pet_tween.tween_method(func(p: Vector3) -> void: _pet.global_position = p.round(),
		_pet.global_position, _map.cell_to_3d(old_cell), MOVE_TIME)


func _pet_face(dir: Vector2i) -> void:
	# Les icônes regardent à gauche.
	if dir.x != 0:
		_pet_flipped = dir.x > 0
	_pet_material.set_shader_parameter("region", LifeSprites.region(_pet_sheet, 0, _pet_size, _pet_flipped, _pet_top, _pet_size.y))
