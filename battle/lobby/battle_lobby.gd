class_name BattleLobby
extends Node
## Réunit les joueurs des combats à plusieurs, chez l'hôte (qui fait autorité) :
##
## - Défi entre joueurs : face à un autre joueur, « interact » propose Simple, Double ou
##   2 contre 2. Le joueur défié accepte ou refuse. En 2 contre 2, les joueurs proches
##   sont ensuite invités à rejoindre l'une des deux équipes.
## - Dresseur de combat double : les joueurs proches sont invités à aider celui qui lui
##   parle (coopération). Sans réponse avant la fin du compte à rebours, ou s'il n'y a
##   personne autour, le combat se joue seul (2 contre 2).
## - Dresseur de raid : les joueurs proches sont invités ; le raid démarre quand il est
##   complet, quand celui qui l'a lancé le décide, ou à la fin du compte à rebours s'il y
##   a assez de joueurs.
##
## Une « salle » rassemble les joueurs d'un combat en préparation. Chaque joueur reçoit
## ses questions par LobbyPrompt et y répond avec answer(). À placer une fois dans la
## scène principale (même chemin chez tous les joueurs).

## Distance (en cases) pour défier un joueur.
const CHALLENGE_RANGE := 2
## Distance (en cases) des joueurs invités à se joindre à un combat.
const INVITE_RANGE := 6
## Temps pour répondre à un défi, ou pour compléter un 2 contre 2.
const ANSWER_SECONDS := 15.0
## Temps laissé aux joueurs proches pour aider contre un dresseur de combat double.
const COOP_SECONDS := 10.0

enum Kind {PVP, COOP, RAID}

var _rooms := {}  # identifiant de salle -> Dictionary (voir _new_room)
var _peer_room := {}  # identifiant réseau -> identifiant de la salle où il est (ou invité)
var _next_room_id := 1


func _enter_tree() -> void:
	Game.register(&"lobby", self)


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Network.session_ended.connect(_on_session_ended)


# --- Chez le joueur de cet ordinateur ------------------------------------------------

## Face à un autre joueur : propose de le défier.
func open_challenge_menu(target: Player) -> void:
	var prompt := Game.lobby_prompt
	if prompt == null or target == null:
		return
	var options := PackedStringArray(PvpBattleMode.FORMAT_NAMES)
	options.append("Annuler")
	var target_peer := target.peer_id
	prompt.ask("Défier ce joueur ?", options, 0.0, func(choice: int) -> void:
		if choice >= 0 and choice < PvpBattleMode.FORMAT_NAMES.size():
			challenge(target_peer, choice))


## Défie ce joueur dans ce format (PvpBattleMode.Format).
func challenge(target_peer: int, format: int) -> void:
	if multiplayer.is_server():
		_challenge(multiplayer.get_unique_id(), target_peer, format)
	else:
		_request_challenge.rpc_id(1, target_peer, format)


## Parle à un dresseur de combat double ou de raid : invite les joueurs proches.
func request_trainer_group(npc: Npc) -> void:
	if multiplayer.is_server():
		_trainer_group(multiplayer.get_unique_id(), npc)
	else:
		_request_trainer_group.rpc_id(1, npc.get_path())


## Réponse du joueur à une question de la salle (index de l'option, -1 : aucune).
func answer(room_id: int, choice: int) -> void:
	if multiplayer.is_server():
		_answer(multiplayer.get_unique_id(), room_id, choice)
	else:
		_send_answer.rpc_id(1, room_id, choice)


# --- Chez l'hôte : requêtes ------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _request_challenge(target_peer: int, format: int) -> void:
	if multiplayer.is_server():
		_challenge(multiplayer.get_remote_sender_id(), target_peer, format)


@rpc("any_peer", "call_remote", "reliable")
func _request_trainer_group(npc_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var npc := get_node_or_null(npc_path) as Npc
	if npc != null:
		_trainer_group(multiplayer.get_remote_sender_id(), npc)


@rpc("any_peer", "call_remote", "reliable")
func _send_answer(room_id: int, choice: int) -> void:
	if multiplayer.is_server():
		_answer(multiplayer.get_remote_sender_id(), room_id, choice)


func _challenge(from: int, to: int, format: int) -> void:
	if format < 0 or format >= PvpBattleMode.FORMAT_NAMES.size() or from == to:
		return
	if is_busy(from) or is_busy(to):
		_notify(from, "Ce joueur est occupé.")
		return
	if not _near(from, to, CHALLENGE_RANGE):
		_notify(from, "Ce joueur est trop loin.")
		return
	var room := _new_room(Kind.PVP, from)
	room["format"] = format
	room["teams"] = [[from], [to]]
	room["stage"] = &"answer"
	room["deadline"] = _deadline(ANSWER_SECONDS)
	_invite(room, to, "%s te défie (%s). Accepter ?" % [_name(from), PvpBattleMode.FORMAT_NAMES[format]],
		PackedStringArray(["Oui", "Non"]), ANSWER_SECONDS)
	_prompt(room, from, "En attente de la réponse de %s…" % _name(to), PackedStringArray(["Annuler"]), ANSWER_SECONDS)


func _trainer_group(peer: int, npc: Npc) -> void:
	var trainer := npc.trainer
	var battles := Game.battles
	if trainer == null or battles == null or is_busy(peer) or not npc.can_battle(peer):
		return
	if not battles.is_next_to(peer, npc):
		return
	var candidates := _nearby_free(peer, INVITE_RANGE)
	match trainer.format:
		TrainerData.Format.DOUBLE:
			if candidates.is_empty():
				battles.start_trainer_battle(peer, trainer)
				return
			var room := _new_room(Kind.COOP, peer)
			room["trainer"] = trainer
			room["members"] = [peer]
			room["deadline"] = _deadline(COOP_SECONDS)
			for other in candidates:
				_invite(room, other, "%s va affronter %s en combat double. L'aider ?" % [_name(peer), trainer.full_name()],
					PackedStringArray(["Oui", "Non"]), COOP_SECONDS)
			_prompt(room, peer, "Des joueurs proches peuvent t'aider…", PackedStringArray(["Commencer seul"]), COOP_SECONDS)
		TrainerData.Format.RAID:
			var settings := trainer.raid_settings()
			if candidates.size() + 1 < settings.min_players:
				_notify(peer, "Il faut au moins %d joueurs à proximité pour ce raid." % settings.min_players)
				return
			var room := _new_room(Kind.RAID, peer)
			room["trainer"] = trainer
			room["members"] = [peer]
			room["deadline"] = _deadline(settings.join_seconds)
			for other in candidates:
				_invite(room, other, "%s lance un raid contre %s. Rejoindre ?" % [_name(peer), trainer.full_name()],
					PackedStringArray(["Oui", "Non"]), settings.join_seconds)
			_refresh_raid_host(room)
		_:
			battles.start_trainer_battle(peer, trainer)


func _answer(peer: int, room_id: int, choice: int) -> void:
	var room: Dictionary = _rooms.get(room_id, {})
	if room.is_empty() or _peer_room.get(peer, 0) != room_id:
		return
	var is_host: bool = peer == room["host"]
	match room["kind"]:
		Kind.PVP:
			_answer_pvp(room, peer, is_host, choice)
		Kind.COOP:
			if is_host:
				_start_room(room)  # « Commencer seul »
			elif choice == 0:
				room["members"].append(peer)
				_start_room(room)
			else:
				_drop_invited(room, peer)
		Kind.RAID:
			var settings: RaidSettings = room["trainer"].raid_settings()
			if is_host:
				if choice == 0 and room["members"].size() >= settings.min_players:
					_start_room(room)
				elif choice == 1:
					_close_room(room, "Raid annulé.")
				else:
					_refresh_raid_host(room)  # pas encore assez de joueurs : on attend
			elif choice == 0 and room["members"].size() < settings.max_players:
				room["invited"].erase(peer)
				room["members"].append(peer)
				_prompt(room, peer, "Tu as rejoint le raid. En attente du départ…", PackedStringArray(), -1.0)
				if room["members"].size() >= settings.max_players:
					_start_room(room)
				else:
					_refresh_raid_host(room)
			else:
				_drop_invited(room, peer)
				_refresh_raid_host(room)


func _answer_pvp(room: Dictionary, peer: int, is_host: bool, choice: int) -> void:
	var teams: Array = room["teams"]
	if is_host or (room["stage"] == &"answer" and choice != 0):
		_close_room(room, "Le combat est annulé." if is_host else "%s refuse le combat." % _name(peer))
		return
	if room["stage"] == &"answer":
		# Le joueur défié accepte.
		room["invited"].erase(peer)
		if room["format"] != PvpBattleMode.Format.TAG:
			_start_room(room)
			return
		room["stage"] = &"tag"
		room["deadline"] = _deadline(ANSWER_SECONDS)
		var a: int = teams[0][0]
		var b: int = teams[1][0]
		var candidates := _nearby_free(room["host"], INVITE_RANGE)
		if candidates.size() < 2:
			_close_room(room, "Pas assez de joueurs à proximité pour un 2 contre 2.")
			return
		for other in candidates:
			_invite(room, other, "%s et %s s'affrontent en 2 contre 2. Rejoindre ?" % [_name(a), _name(b)],
				PackedStringArray(["Avec %s" % _name(a), "Avec %s" % _name(b), "Non"]), ANSWER_SECONDS)
		_refresh_tag(room)
		return
	# Un joueur invité choisit une équipe du 2 contre 2.
	if choice < 0 or choice > 1:
		_drop_invited(room, peer)
		return
	var team: Array = teams[choice] if teams[choice].size() < 2 else teams[1 - choice]
	if team.size() >= 2:
		_drop_invited(room, peer, "Les équipes sont complètes.")
		return
	room["invited"].erase(peer)
	team.append(peer)
	if teams[0].size() == 2 and teams[1].size() == 2:
		_start_room(room)
	else:
		_refresh_tag(room)


## Lance le combat de la salle, puis la ferme.
func _start_room(room: Dictionary) -> void:
	var battles := Game.battles
	var mode: BattleMode
	var peers: Array[int] = []
	match room["kind"]:
		Kind.PVP:
			mode = PvpBattleMode.create(room["format"])
			for team: Array in room["teams"]:
				for peer: int in team:
					peers.append(peer)
		Kind.COOP:
			peers.assign(room["members"])
			mode = CoopBattleMode.against_trainer(room["trainer"]) if peers.size() > 1 \
				else DoubleBattleMode.against_trainer(room["trainer"])
		Kind.RAID:
			peers.assign(room["members"])
			mode = RaidBattleMode.against_trainer(room["trainer"])
	_close_room(room, "")
	if battles != null and mode != null:
		battles.start_battle(mode, peers)


## Ferme la salle : chacun voit sa question disparaître (et `notice`, si donné).
func _close_room(room: Dictionary, notice: String) -> void:
	_rooms.erase(room["id"])
	for peer: int in _peer_room.keys():
		if _peer_room[peer] == room["id"]:
			_peer_room.erase(peer)
			_send_to(peer, &"_close_prompt", [room["id"], notice])


func _drop_invited(room: Dictionary, peer: int, notice := "") -> void:
	room["invited"].erase(peer)
	_peer_room.erase(peer)
	_send_to(peer, &"_close_prompt", [room["id"], notice])
	_check_room(room)


## Plus personne à attendre : la salle démarre ou se ferme.
func _check_room(room: Dictionary) -> void:
	if not _rooms.has(room["id"]) or not room["invited"].is_empty():
		return
	match room["kind"]:
		Kind.COOP:
			_start_room(room)
		Kind.RAID:
			var settings: RaidSettings = room["trainer"].raid_settings()
			if room["members"].size() >= settings.min_players:
				_start_room(room)
			else:
				_close_room(room, "Pas assez de joueurs pour ce raid (%d minimum)." % settings.min_players)
		Kind.PVP:
			if room["stage"] == &"tag":
				_close_room(room, "Pas assez de joueurs pour un 2 contre 2.")


func _refresh_raid_host(room: Dictionary) -> void:
	var settings: RaidSettings = room["trainer"].raid_settings()
	var count: int = room["members"].size()
	var text := "Raid contre %s : %d / %d joueurs." % [room["trainer"].full_name(), count, settings.max_players]
	var left := maxf(0.0, (room["deadline"] - Time.get_ticks_msec()) / 1000.0)
	_prompt(room, room["host"], text, PackedStringArray(["Lancer" if count >= settings.min_players else "Attendre", "Annuler"]), left)


func _refresh_tag(room: Dictionary) -> void:
	var teams: Array = room["teams"]
	var text := "2 contre 2 : %s / %s" % [" et ".join(PackedStringArray(teams[0].map(_name))),
		" et ".join(PackedStringArray(teams[1].map(_name)))]
	var left := maxf(0.0, (room["deadline"] - Time.get_ticks_msec()) / 1000.0)
	for team: Array in teams:
		for peer: int in team:
			_prompt(room, peer, text + "\nEn attente des autres joueurs…", PackedStringArray(["Annuler"]) if peer == room["host"] \
				else PackedStringArray(), left)


func _process(_delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	var now := Time.get_ticks_msec()
	for room: Dictionary in _rooms.values():
		if now < room["deadline"]:
			continue
		match room["kind"]:
			Kind.PVP:
				_close_room(room, "Pas de réponse : le combat est annulé." if room["stage"] == &"answer" \
					else "Pas assez de joueurs pour un 2 contre 2.")
			_:
				for peer: int in room["invited"].duplicate():
					_drop_invited(room, peer)
				_check_room(room)


# --- Chez l'hôte : outils --------------------------------------------------------------

## Vrai si ce joueur est en combat ou déjà dans une salle (chez l'hôte).
func is_busy(peer: int) -> bool:
	return _peer_room.has(peer) or (Game.battles != null and Game.battles.is_in_battle(peer))


func _new_room(kind: Kind, host: int) -> Dictionary:
	var room := {"id": _next_room_id, "kind": kind, "host": host, "invited": [], "deadline": 0}
	_next_room_id += 1
	_rooms[room["id"]] = room
	_peer_room[host] = room["id"]
	return room


func _invite(room: Dictionary, peer: int, text: String, options: PackedStringArray, seconds: float) -> void:
	room["invited"].append(peer)
	_peer_room[peer] = room["id"]
	_prompt(room, peer, text, options, seconds)


func _prompt(room: Dictionary, peer: int, text: String, options: PackedStringArray, seconds: float) -> void:
	_send_to(peer, &"_show_prompt", [room["id"], text, options, seconds])


func _deadline(seconds: float) -> int:
	return Time.get_ticks_msec() + int(seconds * 1000.0)


func _notify(peer: int, text: String) -> void:
	_send_to(peer, &"_show_notice", [text])


func _name(peer: int) -> String:
	return BattleMode.player_name(Game.profiles.data(peer) if Game.profiles != null else null, peer)


## Les deux joueurs sont sur la même carte, à `reach` cases au plus.
func _near(a: int, b: int, reach: int) -> bool:
	var world := Game.world
	var pa := world.player(a) if world != null else null
	var pb := world.player(b) if world != null else null
	if pa == null or pb == null or pa.map_id != pb.map_id:
		return false
	var d := (pa.cell - pb.cell).abs()
	return maxi(d.x, d.y) <= reach


## Joueurs libres sur la même carte, à `reach` cases au plus de ce joueur.
func _nearby_free(peer: int, reach: int) -> Array[int]:
	var found: Array[int] = []
	var world := Game.world
	var me := world.player(peer) if world != null else null
	if me == null:
		return found
	for other in world.peers_on(me.map_id):
		if other != peer and not is_busy(other) and _near(peer, other, reach):
			found.append(other)
	return found


func _on_peer_disconnected(peer: int) -> void:
	if not multiplayer.is_server() or not _peer_room.has(peer):
		return
	var room: Dictionary = _rooms.get(_peer_room[peer], {})
	_peer_room.erase(peer)
	if room.is_empty():
		return
	room["invited"].erase(peer)
	var member: bool = peer == room["host"]
	if room.has("members"):
		member = member or peer in room["members"]
		room["members"].erase(peer)
	if room.has("teams"):
		for team: Array in room["teams"]:
			member = member or peer in team
	if member:
		_close_room(room, "%s est parti : le combat est annulé." % _name(peer))
	else:
		_check_room(room)


func _on_session_ended() -> void:
	_rooms.clear()
	_peer_room.clear()
	if Game.lobby_prompt != null:
		Game.lobby_prompt.close()


func _send_to(peer: int, method: StringName, args: Array) -> void:
	if peer == multiplayer.get_unique_id():
		callv(method, args)
	else:
		rpc_id.callv([peer, method] + args)


# --- Chez les joueurs --------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _show_prompt(room_id: int, text: String, options: PackedStringArray, seconds: float) -> void:
	var prompt := Game.lobby_prompt
	if prompt == null:
		return
	prompt.ask(text, options, seconds, func(choice: int) -> void: answer(room_id, choice), room_id)


@rpc("authority", "call_remote", "reliable")
func _close_prompt(room_id: int, notice: String) -> void:
	var prompt := Game.lobby_prompt
	if prompt != null and prompt.room_id == room_id:
		prompt.close()
	if not notice.is_empty():
		Events.message_requested.emit("", PackedStringArray([notice]))


@rpc("authority", "call_remote", "reliable")
func _show_notice(text: String) -> void:
	Events.message_requested.emit("", PackedStringArray([text]))
