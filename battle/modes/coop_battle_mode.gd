class_name CoopBattleMode
extends BattleMode
## Coopération : deux joueurs, un Pokémon chacun, contre un dresseur en combat double
## (TrainerData.Format.DOUBLE). Chacun garde son équipe, son sac et son expérience, et
## reçoit la récompense entière. Un joueur dont tous les Pokémon sont K.O. regarde la
## fin du combat ; s'il quitte la partie, l'IA joue à sa place.

const PLAYERS := 2


static func against_trainer(foe: TrainerData) -> CoopBattleMode:
	var mode := CoopBattleMode.new()
	mode.trainer = foe
	return mode


func mode_name() -> String:
	return "combat en coopération"


func layout() -> StringName:
	return &"double"


func _setup(players: BattlePlayers, peers: Array[int]) -> String:
	if peers.size() != PLAYERS:
		return "Il faut deux joueurs pour ce combat."
	for peer in peers:
		if _add_player(players, peer, PLAYER_ALLIANCE, 1) == null:
			return "%s n'a plus de Pokémon en forme." % BattleMode.player_name(players.data(peer), peer)
	return "" if _add_trainer(trainer, FOE_ALLIANCE, 2) != null else "Adversaire invalide."
