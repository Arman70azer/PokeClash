class_name BattleField
extends Control
## Le terrain du combat : fond, socles, dresseurs et Pokémon, avec leurs animations
## (arrivée des dresseurs, lancer de Poké Ball, apparition, respiration, attaque, coup
## reçu, K.O....) et la couche d'effets (BattleEffects). Aucune logique de combat ici :
## la scène appelle ces animations en lisant les évènements du moteur.
##
## Le fond est dessiné en code : ciel en bandes, nuages et collines en gros pixels.
##
## Chaque Pokémon occupe une « place » du terrain (spot) : 0 à 3 du côté du joueur (au
## premier plan, vus de dos), 4 à 7 du côté adverse (FAR + position). Le nombre de
## places et leur disposition dépendent du mode (configure) : combat simple, double, ou
## raid (jusqu'à quatre Pokémon alliés, plus petits, face à un boss agrandi).

const SKY := [Color8(120, 184, 240), Color8(144, 200, 248), Color8(168, 216, 248), Color8(200, 232, 248)]
const CLOUD := Color8(248, 252, 255)
const CLOUD_SHADE := Color8(216, 232, 248)
const HILLS_FAR := Color8(136, 200, 136)
const HILLS_NEAR := Color8(96, 176, 96)
const GROUND := Color8(160, 216, 120)
const GRASS_DARK := Color8(104, 176, 80)
const GRASS_LIGHT := Color8(192, 232, 144)
const HORIZON := 92.0

## Positions (pixels de l'écran de jeu) : socle et sprite de chaque camp.
const PLAYER_BASE := Vector2(-16, 170)
const PLAYER_SPRITE := Vector2(44, 124)
const OPPONENT_BASE := Vector2(196, 66)
const OPPONENT_SPRITE := Vector2(220, 30)
## Pokémon adverse : centré sur son socle, pieds sur le milieu de l'ellipse.
const OPPONENT_FEET := Vector2(260, 102)
## Premier numéro de place du côté adverse.
const FAR := 4
## Côté joueur, où tombent les pieds d'un sprite (milieu du bas de sa case, voir
## BattleSprites.feet), depuis la position de la place : le milieu du socle.
const NEAR_PIVOT := Vector2(40, 68)
## Côté joueur, les sprites de dos sont agrandis deux fois, comme dans Noir et Blanc,
## dans la limite de leur place (voir LAYOUTS).
const NEAR_ZOOM := 2.0

## Dispositions des places : pour chaque mode, [côté du joueur, côté adverse] ; chaque
## place est [position, échelle, taille maximale]. Côté joueur, les pieds du sprite sont
## à position + NEAR_PIVOT ; côté adverse, la position est le milieu de ses pieds. Un
## sprite plus grand que sa place (partie dessinée par toute son animation, à l'échelle)
## est réduit juste assez pour y tenir (voir _fit_scale) : à plusieurs, les Pokémon ne se
## recouvrent pas et ne cachent ni l'adversaire ni les cadres d'info.
const LAYOUTS := {
	&"single": [[[PLAYER_SPRITE, 1.0, Vector2(176, 150)]], [[OPPONENT_FEET, 1.0, Vector2(150, 100)]]],
	&"double": [[[Vector2(2, 124), 1.0, Vector2(92, 104)], [Vector2(96, 128), 1.0, Vector2(92, 104)]],
		[[Vector2(232, 100), 1.0, Vector2(80, 92)], [Vector2(306, 94), 1.0, Vector2(80, 88)]]],
	&"raid": [[[Vector2(-16, 122), 1.0, Vector2(54, 54)], [Vector2(38, 124), 1.0, Vector2(54, 54)],
			[Vector2(92, 122), 1.0, Vector2(54, 54)], [Vector2(146, 124), 1.0, Vector2(54, 54)]],
		[[Vector2(262, 104), 1.25, Vector2(150, 100)]]],
}

var effects: BattleEffects
var _bases: Array[TextureRect] = []
## Dresseurs : [celui du joueur, l'adverse].
var _trainers: Array[TextureRect] = []
## Par place : sprite, espèce, respiration (hors des autres animations), position au
## repos (calculée d'après les pieds du sprite), échelle, temps écoulé dans l'animation du
## sprite et animation suspendue (évolution).
var _pokemon := {}
var _species := {}
var _idle := {}
var _anim_time := {}
var _still := {}
var _rest := {}
var _scale := {}
var _anchor := {}
## Par place : échelle et taille maximale de la disposition (voir LAYOUTS).
var _layout_scale := {}
var _max_size := {}
var _time := 0.0
var _ball: Control
var _ball_spin := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_bases.append(_add_texture(BattleSprites.base(true), PLAYER_BASE))
	_bases.append(_add_texture(BattleSprites.base(false), OPPONENT_BASE))
	for i in 2:
		_trainers.append(_add_texture(null, PLAYER_SPRITE if i == 0 else OPPONENT_SPRITE))
		_trainers[i].visible = false
	configure(&"single")
	_ball = Control.new()
	_ball.size = Vector2(10, 10)
	_ball.pivot_offset = Vector2(5, 5)
	_ball.visible = false
	_ball.draw.connect(_draw_ball)
	add_child(_ball)
	effects = BattleEffects.new()
	add_child(effects)


## Prépare les places du terrain pour cette disposition (&"single", &"double", &"raid").
func configure(layout: StringName) -> void:
	for sprite: TextureRect in _pokemon.values():
		sprite.queue_free()
	for dict in [_pokemon, _species, _idle, _rest, _scale, _anchor, _anim_time, _still, _layout_scale, _max_size]:
		dict.clear()
	var table: Array = LAYOUTS.get(layout, LAYOUTS[&"single"])
	for near in [true, false]:
		var places: Array = table[0 if near else 1]
		for i in places.size():
			var spot := i if near else FAR + i
			_anchor[spot] = places[i][0]
			_layout_scale[spot] = float(places[i][1])
			_max_size[spot] = places[i][2]
			_scale[spot] = _layout_scale[spot] * (NEAR_ZOOM if near else 1.0)
			_species[spot] = null
			_idle[spot] = false
			_anim_time[spot] = 0.0
			_still[spot] = false
			_rest[spot] = places[i][0] if near else places[i][0] - NEAR_PIVOT
			var sprite := _add_texture(null, _rest[spot])
			sprite.pivot_offset = NEAR_PIVOT
			sprite.visible = false
			_pokemon[spot] = sprite
	# Les sprites restent sous la Poké Ball et les effets.
	if _ball != null:
		move_child(_ball, -1)
	if effects != null:
		move_child(effects, -1)


## Vrai si cette place existe dans la disposition actuelle.
func has_spot(spot: int) -> bool:
	return _pokemon.has(spot)


static func is_near(spot: int) -> bool:
	return spot < FAR


## Centre visuel d'un Pokémon (cible des effets).
func center(spot: int) -> Vector2:
	if not _anchor.has(spot):
		return Vector2(176, 120)
	var s: float = _scale[spot]
	if is_near(spot):
		return _anchor[spot] + NEAR_PIVOT - Vector2(0, 18 * s)
	return _anchor[spot] - Vector2(0, 28 * s)


## Pieds d'un Pokémon, là où tombe la Poké Ball.
func landing(spot: int) -> Vector2:
	if not _anchor.has(spot):
		return Vector2(176, 150)
	var s: float = _scale[spot]
	if is_near(spot):
		return _anchor[spot] + NEAR_PIVOT - Vector2(0, 4 * s)
	return _anchor[spot] - Vector2(0, 2)


## Une place occupée de l'autre côté (cible par défaut d'une animation).
func opposite(spot: int) -> int:
	var from := 0 if not is_near(spot) else FAR
	for other: int in _pokemon:
		if (other >= from and other < from + FAR) and _pokemon[other].visible:
			return other
	return from


func _process(delta: float) -> void:
	_time += delta
	for spot: int in _pokemon:
		var sprite: TextureRect = _pokemon[spot]
		if not sprite.visible or _species.get(spot) == null:
			continue
		# Animation du sprite (Noir et Blanc), jouée en boucle tant qu'il est visible, même
		# pendant une attaque ou un coup.
		if BattleSprites.is_animated(_species[spot], is_near(spot)):
			_anim_time[spot] += delta
			if not _still[spot]:
				_set_frame(spot, 0)
			continue
		if not _idle[spot]:
			continue
		# Sans animation : respiration d'un pixel de haut en bas, décalée entre les places ;
		# de temps en temps, la deuxième image du sprite (petit mouvement).
		var base_pos: Vector2 = _rest[spot]
		sprite.position = base_pos + Vector2(0, roundf(sin(_time * 2.4 + spot * 1.7)))
		var cycle := fmod(_time + spot * 1.9, 4.0)
		_set_frame(spot, 1 if cycle > 3.7 else 0)


func _draw() -> void:
	var band := HORIZON / SKY.size()
	for i in SKY.size():
		draw_rect(Rect2(0, i * band, size.x, band + 1), SKY[i])
	for cloud in [Vector2(30, 18), Vector2(150, 34), Vector2(300, 12)]:
		_draw_cloud(cloud)
	_draw_hills(HORIZON - 14, 18.0, 0.045, HILLS_FAR)
	_draw_hills(HORIZON - 6, 10.0, 0.08, HILLS_NEAR)
	draw_rect(Rect2(0, HORIZON, size.x, size.y - HORIZON), GROUND)
	# Touffes d'herbe semées au hasard (toujours au même endroit) : petites et serrées
	# près de l'horizon, plus grandes vers l'avant, pour donner de la profondeur.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y := HORIZON + 3.0
	while y < size.y:
		var depth := (y - HORIZON) / (size.y - HORIZON)
		var spacing := lerpf(22.0, 46.0, depth)
		var x := rng.randf_range(0.0, spacing)
		while x < size.x:
			_draw_tuft(Vector2(roundf(x), roundf(y)), 1 if depth < 0.35 else 2)
			x += spacing * rng.randf_range(0.7, 1.3)
		y += lerpf(5.0, 14.0, depth)


## Touffe de trois brins ; `scale` 1 au loin, 2 au premier plan.
func _draw_tuft(at: Vector2, scale: int) -> void:
	var s := float(scale)
	draw_rect(Rect2(at + Vector2(-2, -2) * s, Vector2(1, 2) * s), GRASS_DARK)
	draw_rect(Rect2(at + Vector2(0, -3) * s, Vector2(1, 3) * s), GRASS_DARK)
	draw_rect(Rect2(at + Vector2(2, -2) * s, Vector2(1, 2) * s), GRASS_DARK)
	draw_rect(Rect2(at + Vector2(1, -2) * s, Vector2(1, 1) * s), GRASS_LIGHT)


func _draw_cloud(at: Vector2) -> void:
	for r in [Rect2(0, 6, 40, 8), Rect2(8, 2, 18, 6), Rect2(20, 0, 14, 8)]:
		draw_rect(Rect2(at + r.position, r.size), CLOUD)
	draw_rect(Rect2(at + Vector2(0, 13), Vector2(40, 2)), CLOUD_SHADE)


func _draw_hills(base_y: float, height: float, frequency: float, color: Color) -> void:
	var x := 0.0
	while x < size.x:
		var h := roundf(height * (0.55 + 0.45 * sin(x * frequency) * sin(x * frequency * 0.37 + 1.0)))
		draw_rect(Rect2(x, base_y - h, 4, HORIZON - base_y + h + 1), color)
		x += 4.0


# --- Entrée en combat ----------------------------------------------------------------

## Prépare le terrain hors de l'écran : socles et dresseurs à l'extérieur, Pokémon cachés.
func reset(player_trainer: Texture2D, opponent_trainer: Texture2D) -> void:
	for spot: int in _pokemon:
		_idle[spot] = false
		_pokemon[spot].visible = false
		_pokemon[spot].modulate = Color.WHITE
		_pokemon[spot].scale = Vector2.ONE * float(_scale[spot])
	for side in 2:
		_trainers[side].texture = player_trainer if side == 0 else opponent_trainer
		_trainers[side].visible = _trainers[side].texture != null
		_trainers[side].modulate = Color.WHITE
	_ball.visible = false
	# Le joueur arrive de la droite, l'adversaire de la gauche, comme sur DS.
	var width := size.x if size.x > 0.0 else 352.0
	_bases[0].position = PLAYER_BASE + Vector2(width, 0)
	_trainers[0].position = PLAYER_SPRITE + Vector2(width, 0)
	_bases[1].position = OPPONENT_BASE - Vector2(width, 0)
	_trainers[1].position = OPPONENT_SPRITE - Vector2(width, 0)


## Les socles glissent en place avec les dresseurs dessus.
func slide_in(duration := 0.9) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bases[0], "position", PLAYER_BASE, duration)
	tween.tween_property(_trainers[0], "position", PLAYER_SPRITE, duration)
	tween.tween_property(_bases[1], "position", OPPONENT_BASE, duration)
	tween.tween_property(_trainers[1], "position", OPPONENT_SPRITE, duration)
	await tween.finished


## Envoi d'un Pokémon : le dresseur lance la Poké Ball (le joueur, avec ses images de
## lancer) puis s'en va ; la Poké Ball s'ouvre dans un éclair et le Pokémon apparaît.
## `own_throw` : c'est le dresseur affiché de ce côté qui lance (pas un allié).
func send_out(spot: int, species: PokemonSpecies, wild := false, own_throw := true) -> void:
	if not has_spot(spot):
		return
	_species[spot] = species
	# Un Pokémon sauvage est déjà là : il apparaît sans Poké Ball.
	if wild:
		await appear(spot)
		return
	var near := is_near(spot)
	var trainer := _trainers[0 if near else 1]
	var from: Vector2 = landing(spot) + (Vector2(-60, -50) if near else Vector2(60, -40))
	if trainer.visible and own_throw:
		if near:
			for frame in BattleSprites.PLAYER_BACK_FRAMES:
				trainer.texture = BattleSprites.player_back(frame)
				await _wait(0.06)
			from = trainer.position + Vector2(56, 20)
		else:
			from = trainer.position + Vector2(20, 30)
		var away := Vector2(-110, 0) if near else Vector2(110, 0)
		var leave := create_tween()
		leave.tween_property(trainer, "position", trainer.position + away, 0.35)
		leave.parallel().tween_property(trainer, "modulate:a", 0.0, 0.35)
		leave.finished.connect(func() -> void: trainer.visible = false)
	await _throw_ball(from, landing(spot))
	effects.play_flash(landing(spot) - Vector2(0, 8))
	await appear(spot)


## Apparition d'un Pokémon : silhouette blanche qui grandit, puis ses couleurs ; son
## animation repart du début (sans animation : un petit mouvement, la deuxième image).
func appear(spot: int) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	_idle[spot] = false
	_anim_time[spot] = 0.0
	_still[spot] = false
	_set_frame(spot, 0)
	_place(spot)
	var full := Vector2.ONE * float(_scale[spot])
	sprite.position = _rest[spot]
	sprite.scale = full * 0.15
	sprite.modulate = Color(4, 4, 4)
	sprite.visible = true
	var tween := create_tween()
	tween.tween_property(sprite, "scale", full * 1.08, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", full, 0.08)
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
	await tween.finished
	_set_frame(spot, 1)
	await _wait(0.25)
	_set_frame(spot, 0)
	_idle[spot] = true


func withdraw(spot: int) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	_idle[spot] = false
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(4, 4, 4), 0.1)
	tween.tween_property(sprite, "scale", Vector2(0.1, 0.1), 0.18)
	await tween.finished
	sprite.visible = false
	sprite.scale = Vector2.ONE * float(_scale[spot])
	sprite.modulate = Color.WHITE


## Capture : la Ball est lancée sur le Pokémon sauvage (place `spot`), qui y entre dans
## un éclair ; elle tombe sur le socle et se secoue `shakes` fois. Si elle tient, elle
## reste fermée ; sinon le Pokémon en ressort.
func capture(shakes: int, caught: bool, spot := FAR) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	var target: Vector2 = center(spot) - Vector2(0, 6)
	await _throw_ball(landing(0) + Vector2(-40, -30), target)
	_ball.visible = true
	_ball.position = (target - Vector2(5, 5)).round()
	effects.play_flash(target)
	await withdraw(spot)
	var drop := create_tween()
	drop.tween_property(_ball, "position", (landing(spot) - Vector2(5, 10)).round(), 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await drop.finished
	await _wait(0.4)
	for i in mini(shakes, 3):
		for angle in [-0.5, 0.5, 0.0]:
			_ball.rotation = angle
			await _wait(0.12)
		await _wait(0.45)
	if caught:
		# Ball fermée, un peu assombrie, comme dans les jeux.
		var dim := create_tween()
		dim.tween_property(_ball, "modulate", Color(0.6, 0.6, 0.6), 0.3)
		await _wait(0.6)
		return
	effects.play_flash(landing(spot) - Vector2(0, 8))
	_ball.visible = false
	sprite.position = _rest[spot]
	await appear(spot)


## Évolution : le Pokémon du joueur (place `spot`) clignote en blanc entre ses deux
## formes, de plus en plus vite, puis reste sous sa nouvelle forme.
func evolve(from: PokemonSpecies, to: PokemonSpecies, spot := 0) -> void:
	if from == null or to == null or not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	_idle[spot] = false
	sprite.visible = true
	sprite.position = _rest[spot]
	sprite.modulate = Color(4, 4, 4)
	_still[spot] = true
	for i in 10:
		var species := to if i % 2 == 1 else from
		sprite.texture = BattleSprites.pokemon(species, true, 0)
		# Les deux formes n'ont pas la même taille : mêmes pieds, chacune à son échelle.
		sprite.position = _rest_position(spot, species)
		sprite.pivot_offset = BattleSprites.feet(species, true)
		sprite.scale = Vector2.ONE * _fit_scale(spot, species)
		await _wait(maxf(0.06, 0.32 - i * 0.03))
	_species[spot] = to
	_anim_time[spot] = 0.0
	_still[spot] = false
	_set_frame(spot, 0)
	_place(spot)
	sprite.position = _rest[spot]
	sprite.scale = Vector2.ONE * float(_scale[spot])
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.4)
	await tween.finished
	effects.play_flash(center(spot))
	await _wait(0.3)
	_idle[spot] = true


# --- Attaques et coups -----------------------------------------------------------------

## Le lanceur prend son élan (plus fort pour une attaque physique de contact), puis
## l'animation de l'attaque se joue de lui vers sa cible (`target` : sa place, -1 : la
## première place occupée d'en face).
func attack(spot: int, animation: StringName, strong: bool, target := -1) -> void:
	if not has_spot(spot):
		return
	_idle[spot] = false
	var sprite: TextureRect = _pokemon[spot]
	var start: Vector2 = _rest[spot]
	var forward := (Vector2(14, -6) if is_near(spot) else Vector2(-14, 6)) * (2.0 if strong else 1.0)
	var tween := create_tween()
	tween.tween_property(sprite, "position", start + forward, 0.08 if strong else 0.1)
	tween.tween_property(sprite, "position", start, 0.12)
	_set_frame(spot, 1)
	await tween.finished
	_set_frame(spot, 0)
	_idle[spot] = true
	if target < 0 or not has_spot(target):
		target = opposite(spot)
	await effects.play_move(animation, center(spot), center(target))


## Le Pokémon touché tremble et clignote.
func hit(spot: int) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	_idle[spot] = false
	var start: Vector2 = _rest[spot]
	for i in 4:
		sprite.visible = i % 2 == 1
		sprite.position = start + Vector2(3 if i % 2 == 0 else -3, 0)
		await _wait(0.05)
	sprite.visible = true
	sprite.position = start
	_idle[spot] = true


## Reflet coloré et flèches : rouge quand une statistique monte, bleu quand elle baisse.
func stat_change(spot: int, rising: bool) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(1.6, 0.8, 0.7) if rising else Color(0.65, 0.8, 1.7), 0.15)
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.3)
	await effects.play_stat(center(spot), rising)


func condition(spot: int, id: StringName) -> void:
	if has_spot(spot):
		await effects.play_condition(id, center(spot))


func drain(from_spot: int) -> void:
	if has_spot(from_spot):
		await effects.play_drain(center(from_spot), center(opposite(from_spot)))


func heal(spot: int) -> void:
	if has_spot(spot):
		await effects.play_heal(center(spot))


func faint(spot: int) -> void:
	if not has_spot(spot):
		return
	var sprite: TextureRect = _pokemon[spot]
	_idle[spot] = false
	var tween := create_tween()
	tween.tween_property(sprite, "position", sprite.position + Vector2(0, 48), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.4)
	await tween.finished
	sprite.visible = false


# --- Interne ---------------------------------------------------------------------------

## Calcule la place au repos d'un Pokémon d'après les pieds de son sprite (milieu du
## bas de sa case, les mêmes pour toutes ses images) : côté adverse sur le milieu de son
## socle, côté joueur sur NEAR_PIVOT.
func _place(spot: int) -> void:
	var sprite: TextureRect = _pokemon[spot]
	var species: PokemonSpecies = _species[spot]
	_scale[spot] = _fit_scale(spot, species)
	_rest[spot] = _rest_position(spot, species)
	sprite.pivot_offset = BattleSprites.feet(species, is_near(spot)) if species != null else NEAR_PIVOT


## Échelle du sprite d'une espèce à cette place : celle de la disposition (avec le zoom de
## NEAR_ZOOM côté joueur), réduite juste assez pour tenir dans la taille maximale de la
## place : un grand Pokémon reste plus grand qu'un petit, sans déborder.
func _fit_scale(spot: int, species: PokemonSpecies) -> float:
	var near := is_near(spot)
	var base: float = _layout_scale[spot]
	if species == null:
		return base * (NEAR_ZOOM if near else 1.0)
	var drawn := Vector2(BattleSprites.drawn_bounds(species, near).size)
	var limit: Vector2 = _max_size[spot]
	if drawn.x <= 0.0 or drawn.y <= 0.0:
		return base
	var wanted := base * (NEAR_ZOOM if near else 1.0)
	return minf(wanted, minf(limit.x / drawn.x, limit.y / drawn.y))


## Coin haut-gauche du sprite d'une espèce au repos à cette place.
func _rest_position(spot: int, species: PokemonSpecies) -> Vector2:
	var near := is_near(spot)
	if species == null:
		return _anchor[spot] if near else _anchor[spot] - NEAR_PIVOT
	var feet := BattleSprites.feet(species, near)
	return (_anchor[spot] + (NEAR_PIVOT if near else Vector2.ZERO) - feet).round()


## Image du sprite : celle de son animation s'il en a une (`frame` est alors ignoré), sinon
## l'image `frame`.
func _set_frame(spot: int, frame: int) -> void:
	var species: PokemonSpecies = _species.get(spot)
	if species == null:
		return
	var near := is_near(spot)
	if BattleSprites.is_animated(species, near):
		frame = BattleSprites.animation_frame(species, near, _anim_time[spot])
	var texture := BattleSprites.pokemon(species, near, frame)
	if _pokemon[spot].texture != texture:
		_pokemon[spot].texture = texture


## Poké Ball lancée en cloche, qui tourne, de `from` à `to`.
func _throw_ball(from: Vector2, to: Vector2) -> void:
	_ball.rotation = 0.0
	_ball.modulate = Color.WHITE
	_ball.visible = true
	var duration := 0.4
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t) - Vector2(0, 40.0 * 4.0 * t * (1.0 - t))
		_ball.position = (p - Vector2(5, 5)).round()
		_ball_spin = t * 3.0
		_ball.queue_redraw(), 0.0, 1.0, duration)
	await tween.finished
	_ball.visible = false


func _draw_ball() -> void:
	# Poké Ball de 10 pixels ; le bandeau tourne en suivant _ball_spin.
	var outline := BattleStyle.OUTLINE
	_ball.draw_circle(Vector2(5, 5), 5.0, outline)
	_ball.draw_circle(Vector2(5, 5), 4.0, Color.WHITE)
	var flip := fmod(_ball_spin, 1.0) > 0.5
	_ball.draw_rect(Rect2(1, 1 if not flip else 5, 8, 4), Color8(232, 64, 56))
	_ball.draw_rect(Rect2(1, 4, 8, 2), outline)
	_ball.draw_rect(Rect2(4, 4, 2, 2), Color.WHITE)


func _add_texture(texture: Texture2D, pos: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = pos
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Taille réelle de l'image, même quand on passe d'un sprite de 96 à un de 80.
	rect.stretch_mode = TextureRect.STRETCH_KEEP
	add_child(rect)
	return rect


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
