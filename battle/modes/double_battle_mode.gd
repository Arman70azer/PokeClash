class_name DoubleBattleMode
extends BattleMode
## Combat double solo, deux contre deux : un joueur dirige deux Pokémon à la fois contre
## un dresseur (TrainerData.Format.DOUBLE). Avec un seul Pokémon en forme, le joueur se
## bat avec une seule place, comme dans les jeux.


static func against_trainer(foe: TrainerData) -> DoubleBattleMode:
	var mode := DoubleBattleMode.new()
	mode.trainer = foe
	return mode


func mode_name() -> String:
	return "combat double"


func layout() -> StringName:
	return &"double"


func _setup(players: BattlePlayers, peers: Array[int]) -> String:
	if peers.size() != 1:
		return "Ce combat se joue seul."
	if _add_player(players, peers[0], PLAYER_ALLIANCE, 2) == null:
		return "Tes Pokémon sont trop fatigués pour se battre."
	return "" if _add_trainer(trainer, FOE_ALLIANCE, 2) != null else "Adversaire invalide."
