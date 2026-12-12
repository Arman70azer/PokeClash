class_name BattleScreen
extends Control
## Écran de combat du joueur de cet ordinateur. Il ne calcule rien : il joue les
## évènements envoyés par l'hôte (messages, animations, barres de PV), puis propose les
## choix (commandes, attaques, cible, équipe, sac) et renvoie les actions choisies.
##
## Entrée : l'écran clignote, des bandes noires le couvrent, puis s'ouvrent sur le
## terrain où glissent les dresseurs. Sortie : même fondu, puis retour au monde.
## États : INTRO, PLAYING (évènements en cours), CHOOSING (un menu est ouvert), WAITING
## (actions envoyées, en attente du tour suivant), OUTRO, CLOSED.
##
## À plusieurs joueurs, l'hôte numérote les lots d'évènements à regarder ensemble
## (`sync` du snapshot) : une fois le lot joué, l'écran le signale (`watched`) et attend
## que l'hôte donne le départ (`sync_go`) pour ouvrir ses menus, en même temps que les autres.
##
## Plusieurs formats (voir battle/modes/) : l'écran se place du point de vue du camp du
## joueur (`own_side`) ; ses alliés sont au premier plan, les adversaires au fond. En
## combat double, le joueur choisit une action pour chacune de ses places (« cancel »
## revient à la place précédente), et la cible d'une attaque quand il y a le choix.

## Actions choisies pour ce tour (une par place du joueur), en dictionnaires BattleAction.
signal actions_chosen(actions: Array)
## Pokémon envoyé après un K.O. : index dans l'équipe, et place à remplir.
signal replacement_chosen(team_index: int, place: int)
## Le lot d'évènements `sync` a été joué en entier (combats à plusieurs joueurs).
signal watched(sync: int)
## Attaque à oublier pour apprendre la nouvelle (0 à 3), ou -1 : ne pas l'apprendre.
signal move_choice_made(forget_index: int)
signal closed(outcome: int)

enum State {CLOSED, INTRO, PLAYING, CHOOSING, WAITING, OUTRO}

const PLAYER_BOX := Vector2(226, 150)
const OPPONENT_BOX := Vector2(4, 8)
## Cadres en combat double : [côté du joueur, côté adverse], par position.
const DOUBLE_BOXES := [[Vector2(226, 118), Vector2(226, 158)], [Vector2(4, 4), Vector2(4, 38)]]
## Raid : le boss en haut, les alliés en colonne dessous ; le Pokémon du joueur à sa place.
const RAID_FOE_BOX := Vector2(4, 4)
const RAID_ALLY_BOXES := [Vector2(4, 40), Vector2(4, 72), Vector2(4, 104)]

var state: State = State.CLOSED
## Camp du joueur dans le combat (donné par l'hôte).
var own_side := 0

var _snapshot := {}
var _queue: Array = []  # lots [snapshot, évènements] reçus, joués dans l'ordre
var _ended := false
## Lot joué dont on attend que tous les joueurs l'aient fini (0 : aucun).
var _awaiting_sync := 0
var _outcome := 0
var _layout: StringName = &"single"
var _field: BattleField
## Cadre de chaque place occupée du terrain (voir BattleField) : place -> BattleInfoBox.
var _boxes := {}
var _messages: BattleMessageBox
var _commands: BattleCommandMenu
var _moves: BattleMenu
var _move_info: Control
var _move_info_label: Label
var _move_info_type := 0
var _targets: BattleMenu
var _party: BattleMenu
var _bag: BattleMenu
var _confirm: BattleMenu
## Choix de l'attaque à oublier : les attaques connues, puis « ne pas apprendre ».
var _forget: BattleMenu
var _transition: BattleTransition
var _pending_item := ""
## Places du joueur qui attendent une action ce tour-ci, et actions déjà choisies.
var _places: Array = []
var _chosen: Array = []
var _move_index := -1
## Cibles proposées par le menu de cible : [camp, place].
var _target_choices: Array = []


func _enter_tree() -> void:
	Game.register(&"battle_screen", self)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = GameFont.get_theme()
	visible = false
	_field = BattleField.new()
	add_child(_field)
	_messages = BattleMessageBox.new()
	_messages.position = Vector2(0, 200)
	_messages.size = Vector2(352, 64)
	add_child(_messages)
	_commands = BattleCommandMenu.new()
	_commands.position = Vector2(0, 196)
	_commands.visible = false
	_commands.chosen.connect(_on_command)
	add_child(_commands)
	_moves = _make_menu(Vector2(0, 200), Vector2(256, 64))
	_moves.cell_height = 26.0
	_moves.chosen.connect(_on_move)
	_moves.cancelled.connect(_show_commands)
	_moves.hovered.connect(_on_move_hovered)
	_move_info = Control.new()
	_move_info.position = Vector2(256, 202)
	_move_info.size = Vector2(94, 60)
	_move_info.visible = false
	_move_info.draw.connect(_draw_move_info)
	add_child(_move_info)
	_move_info_label = Label.new()
	_move_info_label.position = Vector2(8, 6)
	_move_info.add_child(_move_info_label)
	_targets = _make_menu(Vector2(0, 200), Vector2(352, 64))
	_targets.cell_height = 26.0
	_targets.chosen.connect(_on_target)
	_targets.cancelled.connect(func() -> void: _on_command(0))
	_party = _make_menu(Vector2(20, 14), Vector2(312, 180))
	_party.cell_height = 30.0
	_party.fit_to_content = true
	_party.chosen.connect(_on_party_chosen)
	_party.cancelled.connect(_on_party_cancelled)
	_bag = _make_menu(Vector2(20, 14), Vector2(312, 180))
	_bag.fit_to_content = true
	_bag.chosen.connect(_on_bag_chosen)
	_bag.cancelled.connect(_show_commands)
	_confirm = _make_menu(Vector2(0, 200), Vector2(352, 64))
	_confirm.cell_height = 26.0
	_confirm.chosen.connect(_on_confirm)
	_confirm.cancelled.connect(_show_commands)
	_forget = _make_menu(Vector2(20, 14), Vector2(312, 180))
	_forget.cell_height = 30.0
	_forget.fit_to_content = true
	_forget.can_cancel = false
	_forget.chosen.connect(_on_forget_chosen)
	_transition = BattleTransition.new()
	add_child(_transition)


func is_open() -> bool:
	return state != State.CLOSED


## Ouvre l'écran au début d'un combat. `opponent_trainer` : dresseur adverse (null pour
## un Pokémon sauvage ou un combat entre joueurs).
func open(snapshot: Dictionary, events: Array, opponent_trainer: TrainerData) -> void:
	_queue.clear()
	_ended = false
	_awaiting_sync = 0
	_snapshot = snapshot
	own_side = int(snapshot.get("own_side", 0))
	_layout = StringName(snapshot.get("layout", &"single"))
	_queue.append([snapshot, events])
	state = State.INTRO
	visible = true
	_set_scene_visible(false)
	await _transition.cover()
	_field.configure(_layout)
	_field.reset(BattleSprites.player_back(), BattleSprites.trainer(opponent_trainer))
	_build_boxes()
	_set_scene_visible(true)
	_messages.show_prompt("")
	_transition.reveal()
	await _field.slide_in()
	_play_queue()


## Reçoit de l'hôte la suite du combat : évènements à jouer, puis état à jour.
func receive(snapshot: Dictionary, events: Array) -> void:
	# Un autre joueur a choisi : rien à montrer, le menu ouvert reste tel quel.
	if state == State.CHOOSING and _queue.is_empty() and int(snapshot.get("sync", 0)) == 0 \
			and not events.any(func(e: Dictionary) -> bool: return int(e.get("to_side", own_side)) == own_side):
		_snapshot = snapshot
		return
	_queue.append([snapshot, events])
	if state == State.CHOOSING or state == State.WAITING:
		_play_queue()


## L'hôte donne le départ : tous les joueurs ont fini de regarder le lot `sync`.
func sync_go(sync: int) -> void:
	if sync != _awaiting_sync:
		return
	_awaiting_sync = 0
	if state == State.WAITING and _queue.is_empty():
		_after_events()


## Ferme l'écran sans attendre (session quittée...).
func force_close() -> void:
	_queue.clear()
	_hide_menus()
	visible = false
	state = State.CLOSED


func _play_queue() -> void:
	state = State.PLAYING
	_hide_menus()
	while not _queue.is_empty():
		var batch: Array = _queue[0]
		for event in batch[1]:
			if state == State.CLOSED:
				return
			# Messages adressés à un autre joueur du combat (récompenses, refus...).
			if int(event.get("to_side", own_side)) != own_side:
				continue
			await _play_event(event)
		_snapshot = batch[0]
		_queue.pop_front()
		if int(_snapshot.get("sync", 0)) != 0:
			_awaiting_sync = int(_snapshot["sync"])
	if _awaiting_sync != 0 and not _ended:
		_wait()
		watched.emit(_awaiting_sync)
		return
	_after_events()


func _after_events() -> void:
	# Une attaque à apprendre se choisit avant tout, même après la fin du combat.
	if _snapshot.get("needs_move_choice", false):
		_open_forget()
	elif _ended:
		_close_with_transition()
	elif _snapshot.get("needs_replacement", false):
		_open_party(true)
	elif _snapshot.get("needs_action", false):
		_places = Array(_snapshot.get("pending_places", [0]))
		_chosen.clear()
		_show_commands()
	else:
		_wait()


func _wait() -> void:
	state = State.WAITING
	_hide_menus()
	_messages.show_prompt("En attente des autres joueurs…" if _other_humans() else "…")


func _close_with_transition() -> void:
	state = State.OUTRO
	_hide_menus()
	await _transition.cover()
	_set_scene_visible(false)
	await _transition.reveal()
	visible = false
	state = State.CLOSED
	closed.emit(_outcome)


func _set_scene_visible(shown: bool) -> void:
	_field.visible = shown
	_messages.visible = shown
	for box: BattleInfoBox in _boxes.values():
		box.visible = box.visible and shown


# --- Places et cadres ---------------------------------------------------------------

## Place sur le terrain (BattleField) du Pokémon à cette place de ce camp, ou -1.
func _spot(side: int, place: int) -> int:
	var sides: Array = _snapshot.get("sides", [])
	if place < 0 or side < 0 or side >= sides.size():
		return -1
	var info: Dictionary = sides[side]
	var positions: Array = info.get("positions", [0])
	var position: int = positions[place] if place < positions.size() else place
	var near: bool = int(info.get("alliance", side)) == _own_alliance()
	return position if near else BattleField.FAR + position


## Place sur le terrain d'un Pokémon référencé par un évènement ({side, place}), ou -1.
func _spot_of(ref: Dictionary) -> int:
	return _spot(int(ref.get("side", -1)), int(ref.get("place", 0)))


func _own_alliance() -> int:
	var sides: Array = _snapshot.get("sides", [])
	return int(sides[own_side].get("alliance", own_side)) if own_side < sides.size() else 0


## Vrai si d'autres joueurs humains sont dans le combat.
func _other_humans() -> bool:
	var sides: Array = _snapshot.get("sides", [])
	for i in sides.size():
		if i != own_side and sides[i].get("human", false):
			return true
	return false


## Un cadre par place du terrain : détaillé (PV, expérience) pour les Pokémon du joueur,
## simple pour les autres.
func _build_boxes() -> void:
	for box: BattleInfoBox in _boxes.values():
		box.queue_free()
	_boxes.clear()
	var sides: Array = _snapshot.get("sides", [])
	var ally_row := 0
	for side in sides.size():
		var places: Array = sides[side].get("actives", [0])
		for place in places.size():
			var spot := _spot(side, place)
			if spot < 0 or _boxes.has(spot):
				continue
			var box := BattleInfoBox.new()
			box.is_player = side == own_side
			box.visible = false
			add_child(box)
			move_child(box, _field.get_index() + 1)
			box.set_meta(&"target", _box_position(spot, side == own_side, ally_row))
			if _layout == &"raid" and BattleField.is_near(spot) and side != own_side:
				ally_row += 1
			_boxes[spot] = box


func _box_position(spot: int, own: bool, ally_row: int) -> Vector2:
	var near := BattleField.is_near(spot)
	var position := spot if near else spot - BattleField.FAR
	match _layout:
		&"double":
			return DOUBLE_BOXES[0 if near else 1][clampi(position, 0, 1)]
		&"raid":
			if not near:
				return RAID_FOE_BOX
			return PLAYER_BOX if own else RAID_ALLY_BOXES[clampi(ally_row, 0, RAID_ALLY_BOXES.size() - 1)]
	return PLAYER_BOX if near else OPPONENT_BOX


func _box(spot: int) -> BattleInfoBox:
	return _boxes.get(spot)


# --- Évènements ------------------------------------------------------------------------

func _play_event(event: Dictionary) -> void:
	var texts := BattleText.messages(event, own_side, _snapshot.get("sides", []))
	var spot := _spot_of(event.get("pokemon", {}))
	var box := _box(spot)
	match event["type"]:
		&"send_out":
			await _say(texts)
			var info: Dictionary = event["info"]
			var side: int = event["pokemon"]["side"]
			# Le dresseur affiché de ce côté ne lance que ses propres Pokémon.
			var own_throw := side == own_side or (not BattleField.is_near(spot) and not _other_foe_sides(side))
			await _field.send_out(spot, load(info["species"]), info.get("wild", false), own_throw)
			if box != null:
				box.set_pokemon(info)
				await box.slide_in(box.get_meta(&"target"))
		&"withdraw":
			await _say(texts)
			await _field.withdraw(spot)
			if box != null:
				box.visible = false
		&"move_used":
			await _say(texts)
			var strong: bool = event.get("category", 0) == MoveData.Category.PHYSICAL and event.get("contact", false)
			var targets: Array = event.get("targets", [])
			var target := _spot_of(targets[0]) if not targets.is_empty() else -1
			await _field.attack(spot, StringName(event.get("animation", "")), strong, target)
		&"hit":
			await _field.hit(_spot_of(event["target"]))
		&"hp_change":
			match event.get("cause", &""):
				&"heal":
					await _field.heal(spot)
				&"leech_seed":
					_field.drain(spot)
			if box != null:
				await box.animate_hp(event["hp"], event["max_hp"])
			await _say(texts)
		&"stat_change":
			await _field.stat_change(spot, event["delta"] > 0)
			await _say(texts)
		&"condition_applied":
			if box != null and not String(event.get("short", "")).is_empty():
				box.set_status(event["short"])
			await _field.condition(spot, event["condition"])
			await _say(texts)
		&"condition_tick", &"condition_blocks":
			await _say(texts)
			await _field.condition(spot, event["condition"])
		&"condition_cured":
			if box != null:
				box.set_status("")
			await _say(texts)
		&"faint":
			await _field.faint(spot)
			if box != null:
				box.visible = false
			await _say(texts)
		&"exp_gain":
			await _say(texts)
			if box != null and int(event["pokemon"]["side"]) == own_side:
				await box.animate_exp(event["exp_ratio"], event.get("levels", 0))
		&"level_up":
			if box != null:
				box.set_level(event["level"], event["hp"], event["max_hp"])
			await _say(texts)
		&"ball_thrown":
			await _say(texts)
			await _field.capture(event["shakes"], event["caught"], _spot_of(event["target"]))
			if not event["caught"]:
				var escaped := event.duplicate()
				escaped["type"] = &"ball_escaped"
				await _say(BattleText.messages(escaped, own_side, _snapshot.get("sides", [])))
		&"evolution":
			await _say(texts)
			await _field.evolve(load(event["from"]), load(event["to"]), _own_spot())
		&"battle_end":
			_ended = true
			_outcome = event["outcome"]
		_:
			await _say(texts)


## Vrai si un autre camp que `side` est dans la même alliance (le dresseur affiché n'est
## alors pas forcément celui qui lance).
func _other_foe_sides(side: int) -> bool:
	var sides: Array = _snapshot.get("sides", [])
	for i in sides.size():
		if i != side and sides[i].get("alliance", i) == sides[side].get("alliance", side):
			return true
	return false


## Première place du terrain occupée par un Pokémon du joueur.
func _own_spot() -> int:
	var spot := _spot(own_side, 0)
	return spot if spot >= 0 else 0


func _say(texts: PackedStringArray) -> void:
	for text in texts:
		await _messages.show_message(text)


func _own() -> Dictionary:
	return _snapshot["sides"][own_side]


## Place du joueur en cours de choix.
func _place() -> int:
	return int(_places[_chosen.size()]) if _chosen.size() < _places.size() else 0


func _active_info(place := -1) -> Dictionary:
	var own := _own()
	var actives: Array = own.get("actives", [own["active"]])
	var index: int = actives[place if place >= 0 else _place()]
	return own["team"][index]


# --- Choix -----------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Combat double : « cancel » dans le menu principal revient à la place précédente.
	if state == State.CHOOSING and _commands.visible and event.is_action_pressed("cancel") and not _chosen.is_empty():
		get_viewport().set_input_as_handled()
		_chosen.pop_back()
		_show_commands()


func _show_commands() -> void:
	state = State.CHOOSING
	_hide_menus()
	_pending_item = ""
	_messages.show_prompt("Que doit faire\n%s ?" % _active_info()["name"])
	_commands.visible = true


func _on_command(index: int) -> void:
	match index:
		0:
			var moves: Array = _active_info()["moves"]
			if moves.filter(func(m: Dictionary) -> bool: return m["pp"] > 0).is_empty():
				_choose({"kind": BattleAction.Kind.MOVE, "move_index": MoveAction.STRUGGLE})
				return
			var names := PackedStringArray()
			var enabled: Array[bool] = []
			var colors: Array[Color] = []
			for m in moves:
				names.append(m["name"])
				enabled.append(m["pp"] > 0)
				colors.append(BattleStyle.type_color(m["type"]))
			_hide_menus()
			_moves.set_entries(names, 2, enabled, colors)
			_moves.visible = true
			_move_info.visible = true
		1:
			var items: Array = _snapshot.get("bag", [])
			if not _snapshot.get("can_use_items", true):
				_hide_menus()
				await _messages.show_message("Les objets sont interdits dans ce combat.")
				_show_commands()
				return
			if items.is_empty():
				_hide_menus()
				await _messages.show_message("Le sac ne contient rien d'utile en combat.")
				_show_commands()
				return
			var names := PackedStringArray()
			var details := PackedStringArray()
			for item in items:
				names.append(item["name"])
				details.append("x%d" % item["count"])
			_hide_menus()
			_bag.set_entries(names, 1, [], [], details)
			_bag.visible = true
			_messages.show_prompt("Quel objet utiliser ?")
		2:
			_open_party(false)
		3:
			if _snapshot.get("can_forfeit", false):
				_hide_menus()
				_confirm.set_entries(PackedStringArray(["Abandonner", "Continuer"]), 2)
				_confirm.visible = true
				_messages.visible = false
				return
			if not _snapshot.get("can_run", false):
				_hide_menus()
				await _messages.show_message("On ne s'enfuit pas d'un combat de Dresseurs !")
				_show_commands()
				return
			_choose({"kind": BattleAction.Kind.RUN})


func _on_confirm(index: int) -> void:
	_messages.visible = true
	if index == 0:
		_choose({"kind": BattleAction.Kind.RUN})
	else:
		_show_commands()


func _on_move(index: int) -> void:
	var move: Dictionary = _active_info()["moves"][index]
	_target_choices = _target_candidates(int(move.get("target", MoveData.Target.OPPONENT)))
	if _target_choices.size() <= 1:
		_choose({"kind": BattleAction.Kind.MOVE, "move_index": index})
		return
	_move_index = index
	var names := PackedStringArray()
	var colors: Array[Color] = []
	for choice: Array in _target_choices:
		var info := _pokemon_at(choice[0], choice[1])
		var foe := int(_snapshot["sides"][choice[0]].get("alliance", choice[0])) != _own_alliance()
		names.append("%s%s" % [info.get("name", "?"), "" if foe else " (allié)"])
		colors.append(BattleStyle.type_color(int(info.get("types", [0])[0])) if not info.get("types", []).is_empty() \
			else BattleStyle.PANEL_SHADE)
	_hide_menus()
	_targets.set_entries(names, 2, [], colors)
	_targets.visible = true
	_messages.visible = false


func _on_target(index: int) -> void:
	_messages.visible = true
	var choice: Array = _target_choices[index]
	_choose({"kind": BattleAction.Kind.MOVE, "move_index": _move_index, "target_side": choice[0], "target_slot": choice[1]})


## Cibles que l'attaque permet de choisir : [camp, place] (voir Targeting.candidates).
func _target_candidates(target: int) -> Array:
	var found: Array = []
	var sides: Array = _snapshot.get("sides", [])
	var own_alliance := _own_alliance()
	var me := [own_side, _place()]
	for side in sides.size():
		var ally := int(sides[side].get("alliance", side)) == own_alliance
		var actives: Array = sides[side].get("actives", [sides[side]["active"]])
		for place in actives.size():
			var info := _pokemon_at(side, place)
			if info.is_empty() or int(info["hp"]) <= 0:
				continue
			var is_me: bool = [side, place] == me
			match target:
				MoveData.Target.OPPONENT:
					if not ally:
						found.append([side, place])
				MoveData.Target.ALLY:
					if ally and not is_me:
						found.append([side, place])
				MoveData.Target.USER_OR_ALLY:
					if ally:
						found.append([side, place])
	return found


## Pokémon à cette place de ce camp (dictionnaire du snapshot), ou vide.
func _pokemon_at(side: int, place: int) -> Dictionary:
	var info: Dictionary = _snapshot["sides"][side]
	var actives: Array = info.get("actives", [info["active"]])
	if place < 0 or place >= actives.size() or int(actives[place]) < 0:
		return {}
	return info["team"][int(actives[place])]


func _on_move_hovered(index: int) -> void:
	var moves: Array = _active_info()["moves"]
	if index < 0 or index >= moves.size():
		return
	var m: Dictionary = moves[index]
	_move_info_type = m["type"]
	_move_info_label.text = "PP %d/%d\n%s" % [m["pp"], m["max_pp"], PokemonType.type_name(m["type"])]
	_move_info.queue_redraw()


func _draw_move_info() -> void:
	var rect := Rect2(Vector2.ZERO, _move_info.size)
	BattleStyle.draw_panel(_move_info, rect, BattleStyle.PANEL, 0.0, false)
	# Bande de la couleur du type sous le nom du type.
	_move_info.draw_rect(Rect2(6, 38, rect.size.x - 12, 3), BattleStyle.type_color(_move_info_type))


## Menu de l'équipe : changer de Pokémon, choisir la cible d'un objet, ou remplacer
## un Pokémon K.O. (`forced` : impossible d'annuler).
func _open_party(forced: bool) -> void:
	state = State.CHOOSING
	_hide_menus()
	var names := PackedStringArray()
	var details := PackedStringArray()
	var colors: Array[Color] = []
	for info in _own()["team"]:
		names.append("%s  N.%d" % [info["name"], info["level"]])
		details.append("K.O." if info["hp"] <= 0 else "%d/%d PV" % [info["hp"], info["max_hp"]])
		var ratio := float(info["hp"]) / maxf(1.0, float(info["max_hp"]))
		colors.append(BattleStyle.hp_color(ratio).lerp(BattleStyle.PANEL, 0.55) if info["hp"] > 0 else Color(0.62, 0.6, 0.6))
	_party.can_cancel = not forced
	_party.set_entries(names, 1, [], colors, details)
	_party.visible = true
	if forced:
		_messages.show_prompt("Quel Pokémon envoyer ?")
	elif _pending_item.is_empty():
		_messages.show_prompt("Quel Pokémon envoyer au combat ?")
	else:
		_messages.show_prompt("Sur quel Pokémon ?")


func _on_party_chosen(index: int) -> void:
	var info: Dictionary = _own()["team"][index]
	if not _pending_item.is_empty():
		var item := _pending_item
		_pending_item = ""
		_choose({"kind": BattleAction.Kind.ITEM, "item": item, "team_index": index})
		return
	if info["hp"] <= 0:
		_messages.show_prompt("%s n'a plus la force de se battre !" % info["name"])
		return
	var actives: Array = _own().get("actives", [_own()["active"]])
	if index in actives:
		_messages.show_prompt("%s est déjà au combat !" % info["name"])
		return
	if _snapshot.get("needs_replacement", false):
		var places: Array = _snapshot.get("replacement_places", [0])
		_hide_menus()
		state = State.WAITING
		_messages.show_prompt("…")
		replacement_chosen.emit(index, int(places[0]) if not places.is_empty() else -1)
		return
	for action: Dictionary in _chosen:
		if action.get("kind") == BattleAction.Kind.SWITCH and action.get("team_index") == index:
			_messages.show_prompt("%s va déjà être envoyé !" % info["name"])
			return
	_choose({"kind": BattleAction.Kind.SWITCH, "team_index": index})


func _on_party_cancelled() -> void:
	_pending_item = ""
	_show_commands()


func _on_bag_chosen(index: int) -> void:
	var item: Dictionary = _snapshot["bag"][index]
	# Une Ball se lance sur le Pokémon d'en face : pas de Pokémon à choisir.
	if item.get("ball", false):
		_choose({"kind": BattleAction.Kind.ITEM, "item": item["id"], "team_index": -1})
		return
	_pending_item = item["id"]
	_open_party(false)


func _open_forget() -> void:
	state = State.CHOOSING
	_hide_menus()
	var choice: Dictionary = _snapshot["move_choice"]
	var names := PackedStringArray()
	var details := PackedStringArray()
	var colors: Array[Color] = []
	for m in choice["moves"]:
		names.append(m["name"])
		details.append("PP %d/%d" % [m["pp"], m["max_pp"]])
		colors.append(BattleStyle.type_color(m["type"]))
	names.append("Ne pas apprendre %s" % choice["move_name"])
	details.append("")
	colors.append(BattleStyle.PANEL_SHADE)
	_forget.set_entries(names, 1, [], colors, details)
	_forget.visible = true
	_messages.show_prompt("Quelle attaque %s\ndoit-il oublier ?" % choice["name"])


func _on_forget_chosen(index: int) -> void:
	var known: int = _snapshot["move_choice"]["moves"].size()
	_hide_menus()
	state = State.WAITING
	_messages.show_prompt("…")
	move_choice_made.emit(index if index < known else -1)


## Action choisie pour la place en cours ; une fois toutes les places servies, elles
## partent ensemble chez l'hôte.
func _choose(action: Dictionary) -> void:
	action["side"] = own_side
	action["slot"] = _place()
	_chosen.append(action)
	_messages.visible = true
	if _chosen.size() < _places.size():
		_show_commands()
		return
	var actions := _chosen.duplicate()
	_chosen.clear()
	_wait()
	actions_chosen.emit(actions)


func _hide_menus() -> void:
	for menu in [_commands, _moves, _move_info, _targets, _party, _bag, _confirm, _forget]:
		if menu != null:
			menu.visible = false
	if _messages != null and state != State.CLOSED:
		_messages.visible = true


func _make_menu(pos: Vector2, menu_size: Vector2) -> BattleMenu:
	var menu := BattleMenu.new()
	menu.position = pos
	menu.size = menu_size
	menu.visible = false
	add_child(menu)
	return menu
