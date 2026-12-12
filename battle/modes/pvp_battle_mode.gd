class_name PvpBattleMode
extends BattleMode
## Combat entre joueurs. Formats :
## - SINGLE : un contre un, un Pokémon chacun ;
## - DOUBLE : un contre un, deux Pokémon chacun ;
## - TAG : deux équipes de deux joueurs, un Pokémon par joueur (combat double).
##
## On se bat avec des copies soignées des équipes : ni expérience, ni argent, ni K.O.
## qui restent après le combat. Pas d'objets ; le bouton Fuite sert à abandonner (son
## équipe perd). Un joueur qui quitte la partie abandonne.

enum Format {SINGLE, DOUBLE, TAG}

const FORMAT_NAMES := ["Simple", "Double", "2 contre 2"]

var format: Format = Format.SINGLE


static func create(p_format: Format) -> PvpBattleMode:
	var mode := PvpBattleMode.new()
	mode.format = p_format
	return mode


## Nombre de joueurs du format.
static func players_for(p_format: Format) -> int:
	return 4 if p_format == Format.TAG else 2


func mode_name() -> String:
	return "combat entre joueurs (%s)" % FORMAT_NAMES[format]


func layout() -> StringName:
	return &"single" if format == Format.SINGLE else &"double"


## `peers` : pour SINGLE et DOUBLE [joueur A, joueur B] ; pour TAG [A, allié de A, B,
## allié de B].
func _setup(players: BattlePlayers, peers: Array[int]) -> String:
	if peers.size() != players_for(format):
		return "Il faut %d joueurs pour ce combat." % players_for(format)
	engine.can_forfeit = true
	engine.can_use_items = false
	engine.award_experience = false
	var places := 2 if format == Format.DOUBLE else 1
	var per_team := peers.size() / 2
	for i in peers.size():
		var alliance := PLAYER_ALLIANCE if i < per_team else FOE_ALLIANCE
		if _add_player(players, peers[i], alliance, places, true) == null:
			return "%s n'a pas de Pokémon pour se battre." % BattleMode.player_name(players.data(peers[i]), peers[i])
	return ""


func conclude(players: BattlePlayers) -> void:
	if engine.outcome in [BattleEngine.Outcome.WIN, BattleEngine.Outcome.LOSS] and engine.winner_alliance >= 0:
		var names := PackedStringArray()
		for side in engine.sides:
			if side.alliance == engine.winner_alliance:
				names.append(side.name)
		_say("%s %s le combat !" % [" et ".join(names), "remportent" if names.size() > 1 else "remporte"])
	for peer in peers():
		players.save(peer)


## Partir, c'est abandonner.
func on_peer_left(_players: BattlePlayers, peer: int) -> void:
	if not side_of.has(peer):
		return
	var side: int = side_of[peer]
	side_of.erase(peer)
	if engine.phase != BattleEngine.Phase.FINISHED:
		engine.forfeit(side)
