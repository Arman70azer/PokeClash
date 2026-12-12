class_name RaidBattleMode
extends BattleMode
## Raid : de 2 à 4 joueurs (un Pokémon chacun) contre l'équipe d'un dresseur
## (TrainerData.Format.RAID). Le dresseur envoie un seul Pokémon à la fois, renforcé
## selon le nombre de joueurs (RaidSettings : PV multipliés, actions supplémentaires
## par tour contre une cible au hasard, résistance aux baisses de statistiques). Quand
## il tombe, le suivant arrive : une vague par Pokémon.
##
## Un joueur sans Pokémon en forme est éliminé ; le raid est perdu quand ils le sont
## tous. Chacun gagne l'expérience de ses Pokémon et, en cas de victoire, la récompense
## entière. S'il quitte la partie, l'IA joue à sa place.

var settings: RaidSettings


static func against_trainer(foe: TrainerData) -> RaidBattleMode:
	var mode := RaidBattleMode.new()
	mode.trainer = foe
	mode.settings = foe.raid_settings()
	return mode


func mode_name() -> String:
	return "raid"


func layout() -> StringName:
	return &"raid"


func _setup(players: BattlePlayers, peers: Array[int]) -> String:
	if peers.size() < settings.min_players or peers.size() > settings.max_players:
		return "Ce raid se joue de %d à %d joueurs." % [settings.min_players, settings.max_players]
	for peer in peers:
		if _add_player(players, peer, PLAYER_ALLIANCE, 1) == null:
			return "%s n'a plus de Pokémon en forme." % BattleMode.player_name(players.data(peer), peer)
	var boss := _add_trainer(trainer, FOE_ALLIANCE, 1)
	if boss == null:
		return "Adversaire invalide."
	boss.is_boss = true
	var multiplier := settings.hp_multiplier(peers.size())
	for pokemon in boss.team:
		pokemon.max_hp = maxi(1, int(round(pokemon.max_hp * multiplier)))
		pokemon.hp = pokemon.max_hp
		pokemon.min_stage = settings.min_stage
	var extra := settings.extra_actions_for(peers.size())
	if extra > 0:
		engine.extra_actions[boss.index] = extra
	return ""
