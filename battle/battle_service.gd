class_name BattleService
extends Node
## Lance les combats et les fait tourner en multijoueur : l'hôte fait autorité.
##
## - L'hôte garde un BattleMode (et son BattleEngine) par combat en cours ; les données
##   des joueurs (équipe, sac, argent) viennent de PlayerProfiles.
## - Un combat peut réunir plusieurs joueurs (combat entre joueurs, coopération, raid :
##   voir battle/modes/ et BattleLobby) ; chacun contrôle son propre camp.
## - Un joueur choisit ses actions et les envoie à l'hôte ; l'hôte résout le tour et
##   renvoie à chaque joueur du combat les évènements à jouer et son propre état.
## - Les autres joueurs continuent d'explorer pendant ce temps.
## À placer une fois dans la scène principale (même chemin chez tous les joueurs).

## Fin d'un combat pour un joueur, chez l'hôte : `outcome` (BattleEngine.Outcome, de son
## point de vue) et le moteur, pour qui veut en tirer quelque chose (expéditions : Balls
## lancées, dresseurs battus).
signal battle_finished(peer_id: int, outcome: int, engine: BattleEngine, trainer: TrainerData)

var _battles := {}  # identifiant de combat -> BattleMode
var _peer_battle := {}  # identifiant réseau d'un joueur -> identifiant de son combat
var _next_battle_id := 1
var _screen: BattleScreen
## Soins demandés par le joueur de cet ordinateur : il attend la réponse de l'hôte, puis
## la fin du fondu au noir (heure de la demande en ms, 0 : aucun soin en cours).
var _healing_since := 0
var _healing_fade := false
## Sans réponse de l'hôte au bout de ce délai (soins refusés), le joueur reprend la main.
const HEAL_TIMEOUT_MS := 4000
## Durée pendant laquelle l'écran reste noir, le temps des soins.
const HEAL_BLACK_TIME := 0.35
const HEAL_FADE_TIME := 0.2

## Données des joueurs pour les modes de combat (voir BattlePlayers).
var players := ServicePlayers.new(self)


class ServicePlayers extends BattlePlayers:
	var _service: BattleService

	func _init(service: BattleService) -> void:
		_service = service

	func data(peer: int) -> PlayerData:
		return _service.player_data(peer)

	func save(peer: int) -> void:
		_service.save(peer)

	func location_of(peer: int) -> String:
		return _service.location_of(peer)


func _enter_tree() -> void:
	Game.register(&"battles", self)


func _ready() -> void:
	Network.session_ended.connect(_on_session_ended)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_screen = Game.battle_screen
	if _screen == null:
		push_error("BattleService : aucun BattleScreen dans la scène")
		return
	_screen.actions_chosen.connect(_on_actions_chosen)
	_screen.replacement_chosen.connect(_on_replacement_chosen)
	_screen.move_choice_made.connect(_on_move_choice_made)
	_screen.watched.connect(_on_watched)


## Vrai si ce joueur est en combat (chez l'hôte : d'après les combats en cours).
func is_in_battle(peer_id: int) -> bool:
	# Le joueur de cet ordinateur reste en combat tant que l'écran joue la fin du combat.
	if peer_id == multiplayer.get_unique_id() and _screen != null and _screen.is_open():
		return true
	return multiplayer.is_server() and _peer_battle.has(peer_id)


## Données d'un joueur (chez l'hôte uniquement), ou null.
func player_data(peer_id: int) -> PlayerData:
	return Game.profiles.data(peer_id) if Game.profiles != null else null


## Chez l'hôte : enregistre les données d'un joueur.
func save(peer_id: int) -> void:
	if Game.profiles != null and player_data(peer_id) != null:
		Game.profiles.save(peer_id)


## Demande un combat contre le dresseur représenté par ce PNJ. Un dresseur de combat
## double ou de raid passe par BattleLobby, qui invite les joueurs proches.
func request_trainer_battle(npc: Npc) -> void:
	if npc == null or npc.trainer == null:
		push_error("BattleService : ce PNJ n'est pas un dresseur")
		return
	if npc.trainer.format != TrainerData.Format.SINGLE and Game.lobby != null:
		Game.lobby.request_trainer_group(npc)
		return
	if multiplayer.is_server():
		_start_trainer_battle(multiplayer.get_unique_id(), npc)
	else:
		_request_trainer_battle.rpc_id(1, npc.get_path())


## Vrai pendant les soins du joueur de cet ordinateur (il ne peut pas bouger).
func is_healing() -> bool:
	if _healing_since == 0:
		return false
	if _healing_fade:
		return true
	return Time.get_ticks_msec() - _healing_since < HEAL_TIMEOUT_MS


## Demande à l'infirmière de soigner l'équipe du joueur de cet ordinateur.
func request_heal() -> void:
	_healing_since = maxi(Time.get_ticks_msec(), 1)
	if multiplayer.is_server():
		_heal(multiplayer.get_unique_id())
	else:
		_request_heal.rpc_id(1)


# --- Chez l'hôte -----------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _request_heal() -> void:
	if multiplayer.is_server():
		_heal(multiplayer.get_remote_sender_id())


func _heal(peer_id: int) -> void:
	if _peer_battle.has(peer_id):
		return
	var data := player_data(peer_id)
	if data == null:
		return
	data.heal_party()
	Game.profiles.save(peer_id)
	_send_to(peer_id, &"_show_healed", [])


## Chez le joueur soigné : l'écran passe au noir le temps des soins, puis l'infirmière
## annonce que l'équipe est en pleine forme.
@rpc("authority", "call_remote", "reliable")
func _show_healed() -> void:
	var fade := Game.fade
	if fade != null:
		_healing_fade = true
		await fade.fade_out(HEAL_FADE_TIME)
		await get_tree().create_timer(HEAL_BLACK_TIME).timeout
		await fade.fade_in(HEAL_FADE_TIME)
		_healing_fade = false
	_healing_since = 0
	Events.message_requested.emit("Infirmière Joëlle", PackedStringArray([
		"Merci d'avoir attendu. Vos Pokémon sont en pleine forme !", "À bientôt !"]))

@rpc("any_peer", "call_remote", "reliable")
func _request_trainer_battle(npc_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var npc := get_node_or_null(npc_path) as Npc
	if npc == null:
		push_warning("BattleService : PNJ introuvable %s" % npc_path)
		return
	_start_trainer_battle(multiplayer.get_remote_sender_id(), npc)


func _start_trainer_battle(peer_id: int, npc: Npc) -> void:
	if _peer_battle.has(peer_id) or npc.trainer == null or not npc.can_battle(peer_id):
		return
	if not is_next_to(peer_id, npc):
		push_warning("BattleService : le joueur %d n'est pas à côté de %s" % [peer_id, npc.display_name])
		return
	start_trainer_battle(peer_id, npc.trainer)


## Chez l'hôte : combat de ce joueur, seul, contre un dresseur (simple ou double selon
## son format ; ses conditions, comme la proximité, sont vérifiées par l'appelant).
func start_trainer_battle(peer_id: int, trainer: TrainerData) -> bool:
	if not _trainer_is_valid(trainer):
		return false
	if trainer.format == TrainerData.Format.RAID:
		push_warning("BattleService : %s mène un raid, il se lance par BattleLobby" % trainer.name)
		return false
	var mode: BattleMode = DoubleBattleMode.against_trainer(trainer) if trainer.format == TrainerData.Format.DOUBLE \
		else SingleBattleMode.against_trainer(trainer)
	return start_battle(mode, [peer_id])


## Chez l'hôte : combat de ce joueur contre un Pokémon sauvage. `balls_left` : Balls
## qu'il peut encore lancer (-1 : sans limite).
func start_wild_battle(peer_id: int, wild: PokemonInstance, balls_left := -1) -> bool:
	return start_battle(SingleBattleMode.against_wild(wild, balls_left), [peer_id])


## Chez l'hôte : lance un combat de ce mode entre ces joueurs (chacun reçoit son écran).
## Faux si l'un d'eux est déjà en combat ou n'a plus de Pokémon en forme (il est prévenu).
func start_battle(mode: BattleMode, peers: Array[int]) -> bool:
	if not multiplayer.is_server() or peers.is_empty():
		return false
	for peer in peers:
		if _peer_battle.has(peer):
			return false
		var data := player_data(peer)
		if data == null:
			return false
		if not data.has_usable_pokemon():
			_send_to(peer, &"_show_notice", ["Tes Pokémon sont trop fatigués pour se battre."])
			return false
	var error := mode.build(players, peers)
	if not error.is_empty():
		push_warning("BattleService : %s impossible : %s" % [mode.mode_name(), error])
		for peer in peers:
			_send_to(peer, &"_show_notice", [error])
		return false
	var id := _next_battle_id
	_next_battle_id += 1
	_battles[id] = mode
	for peer in mode.peers():
		_peer_battle[peer] = id
	_flush(id, true)
	return true


## Mode du combat de ce joueur (chez l'hôte), ou null.
func battle_of(peer_id: int) -> BattleMode:
	return _battles.get(_peer_battle.get(peer_id, 0))


func _trainer_is_valid(trainer: TrainerData) -> bool:
	var problems := trainer.validate()
	if not problems.is_empty():
		push_error("BattleService : dresseur %s invalide : %s" % [trainer.name, ", ".join(problems)])
		return false
	return true


func _handle_actions(peer_id: int, actions: Array) -> void:
	var mode := battle_of(peer_id)
	if mode == null or not mode.side_of.has(peer_id):
		return
	var side: int = mode.side_of[peer_id]
	for data in actions:
		if not data is Dictionary:
			continue
		var action := BattleAction.from_dict(data)
		if action == null:
			continue
		action.side = side  # un joueur ne joue que pour son propre camp
		var refused := mode.engine.submit_action(action)
		if not refused.is_empty():
			mode.engine.emit(&"say", {"text": refused, "to_side": side})
	_flush(_peer_battle[peer_id], false)


func _handle_replacement(peer_id: int, team_index: int, place: int) -> void:
	var mode := battle_of(peer_id)
	if mode == null or not mode.side_of.has(peer_id):
		return
	var side: int = mode.side_of[peer_id]
	var refused := mode.engine.submit_replacement(side, team_index, place)
	if not refused.is_empty():
		mode.engine.emit(&"say", {"text": refused, "to_side": side})
	_flush(_peer_battle[peer_id], false)


func _handle_move_choice(peer_id: int, forget_index: int) -> void:
	var mode := battle_of(peer_id)
	if mode == null or not mode.side_of.has(peer_id):
		return
	var side: int = mode.side_of[peer_id]
	var refused := mode.engine.submit_move_choice(side, forget_index)
	if not refused.is_empty():
		mode.engine.emit(&"say", {"text": refused, "to_side": side})
	elif mode.engine.phase == BattleEngine.Phase.FINISHED:
		save(peer_id)
	_flush(_peer_battle[peer_id], false)


## Envoie à chaque joueur du combat les évènements produits et son état à jour ; termine
## le combat s'il est fini (pour chaque joueur, une fois choisies ses attaques à
## apprendre après le combat).
func _flush(battle_id: int, opening: bool) -> void:
	var mode: BattleMode = _battles.get(battle_id)
	if mode == null:
		return
	var engine := mode.engine
	if engine.phase == BattleEngine.Phase.FINISHED and not mode.concluded:
		mode.concluded = true
		mode.conclude(players)
	var events := engine.take_events()
	var look := mode.trainer_look() if opening else {}
	var finished := engine.phase == BattleEngine.Phase.FINISHED
	# À plusieurs joueurs, chacun regarde les évènements à son rythme : les menus ne
	# s'ouvrent qu'une fois que tous ont fini (voir _handle_watched).
	var sync := 0
	var watchers := mode.peers().filter(func(p: int) -> bool: return not p in mode.released)
	if not finished and watchers.size() > 1 and events.any(func(e: Dictionary) -> bool: return not e.has("to_side")):
		mode.sync_id += 1
		sync = mode.sync_id
		mode.watching.assign(watchers)
	for peer in mode.peers():
		if peer in mode.released:
			continue  # son écran est déjà refermé
		var side: int = mode.side_of[peer]
		var snapshot := engine.snapshot(side)
		snapshot["layout"] = mode.layout()
		snapshot["sync"] = sync
		if finished and not engine.has_move_offers_for(side):
			_release(mode, peer)
		_send_to(peer, &"_receive_battle", [opening, snapshot, events, look])
	if finished and not engine.has_move_offers():
		for peer in mode.peers():
			if not peer in mode.released:
				_release(mode, peer)
		_battles.erase(battle_id)


## Ce joueur a fini de regarder le lot `sync` : quand tous l'ont fini, les écrans
## passent ensemble aux choix. `mode` : à donner si le joueur n'est plus inscrit.
func _handle_watched(peer_id: int, sync: int, mode: BattleMode = null) -> void:
	if mode == null:
		mode = battle_of(peer_id)
	if mode == null or sync != mode.sync_id or not mode.watching.has(peer_id):
		return
	mode.watching.erase(peer_id)
	if not mode.watching.is_empty():
		return
	for peer in mode.peers():
		if not peer in mode.released:
			_send_to(peer, &"_sync_go", [sync])


## Le combat est fini pour ce joueur : il peut repartir explorer.
func _release(mode: BattleMode, peer: int) -> void:
	mode.released.append(peer)
	_peer_battle.erase(peer)
	var side: int = mode.side_of[peer]
	battle_finished.emit(peer, mode.engine.outcome_for(side), mode.engine, mode.trainer)


## Nom du lieu où se trouve le joueur (lieu de capture).
func location_of(peer_id: int) -> String:
	var player := Game.world.player(peer_id) if Game.world != null else null
	var here := player.current_map() if player != null else null
	return here.display_name if here != null and "display_name" in here and not here.display_name.is_empty() else ""


## Vrai si le joueur est sur la même carte que ce PNJ, juste à côté.
func is_next_to(peer_id: int, npc: Npc) -> bool:
	var player := Game.world.player(peer_id) if Game.world != null else null
	if player == null or player.map_id != npc.current_map().map_id:
		return false
	return (player.cell - npc.cell).length_squared() == 1


func _on_session_ended() -> void:
	for mode: BattleMode in _battles.values():
		mode.engine.cancel()
	_battles.clear()
	_peer_battle.clear()
	if _screen != null:
		_screen.force_close()


func _on_peer_disconnected(peer_id: int) -> void:
	var id: int = _peer_battle.get(peer_id, 0)
	var mode: BattleMode = _battles.get(id)
	_peer_battle.erase(peer_id)
	if mode == null:
		return
	mode.on_peer_left(players, peer_id)
	mode.side_of.erase(peer_id)
	if mode.watching.has(peer_id):
		_handle_watched(peer_id, mode.sync_id, mode)
	if mode.peers().is_empty() or mode.peers().all(func(p: int) -> bool: return p in mode.released):
		mode.engine.cancel()
		_battles.erase(id)
		return
	_flush(id, false)


# --- Communication -------------------------------------------------------------------

## Appelle une méthode chez un joueur : directement si c'est l'hôte lui-même.
func _send_to(peer_id: int, method: StringName, args: Array) -> void:
	if peer_id == multiplayer.get_unique_id():
		callv(method, args)
	else:
		rpc_id.callv([peer_id, method] + args)


@rpc("authority", "call_remote", "reliable")
func _receive_battle(opening: bool, snapshot: Dictionary, events: Array, trainer_look: Dictionary) -> void:
	if _screen == null:
		return
	if opening:
		var trainer: TrainerData = null
		if not trainer_look.is_empty() and ResourceLoader.exists(trainer_look["sheet"]):
			trainer = TrainerData.new()
			trainer.name = trainer_look["name"]
			trainer.battle_sheet = load(trainer_look["sheet"])
			trainer.front_region = trainer_look["region"]
			trainer.sheet_background_colors.assign(trainer_look["colors"])
		_screen.open(snapshot, events, trainer)
	else:
		_screen.receive(snapshot, events)


@rpc("authority", "call_remote", "reliable")
func _sync_go(sync: int) -> void:
	if _screen != null:
		_screen.sync_go(sync)


func _on_watched(sync: int) -> void:
	if multiplayer.is_server():
		_handle_watched(multiplayer.get_unique_id(), sync)
	else:
		_submit_watched.rpc_id(1, sync)


@rpc("any_peer", "call_remote", "reliable")
func _submit_watched(sync: int) -> void:
	if multiplayer.is_server():
		_handle_watched(multiplayer.get_remote_sender_id(), sync)


@rpc("authority", "call_remote", "reliable")
func _show_notice(text: String) -> void:
	Events.message_requested.emit("", PackedStringArray([text]))


func _on_actions_chosen(actions: Array) -> void:
	if multiplayer.is_server():
		_handle_actions(multiplayer.get_unique_id(), actions)
	else:
		_submit_actions.rpc_id(1, actions)


func _on_replacement_chosen(team_index: int, place: int) -> void:
	if multiplayer.is_server():
		_handle_replacement(multiplayer.get_unique_id(), team_index, place)
	else:
		_submit_replacement.rpc_id(1, team_index, place)


@rpc("any_peer", "call_remote", "reliable")
func _submit_actions(actions: Array) -> void:
	if multiplayer.is_server():
		_handle_actions(multiplayer.get_remote_sender_id(), actions)


@rpc("any_peer", "call_remote", "reliable")
func _submit_replacement(team_index: int, place: int) -> void:
	if multiplayer.is_server():
		_handle_replacement(multiplayer.get_remote_sender_id(), team_index, place)


func _on_move_choice_made(forget_index: int) -> void:
	if multiplayer.is_server():
		_handle_move_choice(multiplayer.get_unique_id(), forget_index)
	else:
		_submit_move_choice.rpc_id(1, forget_index)


@rpc("any_peer", "call_remote", "reliable")
func _submit_move_choice(forget_index: int) -> void:
	if multiplayer.is_server():
		_handle_move_choice(multiplayer.get_remote_sender_id(), forget_index)
