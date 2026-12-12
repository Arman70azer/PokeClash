class_name SingleBattleMode
extends BattleMode
## Combat solo, un contre un : un joueur contre un dresseur (TrainerData.Format.SINGLE)
## ou contre un Pokémon sauvage (fuite et capture permises).

var _wild: PokemonInstance
var _balls_left := -1


static func against_trainer(foe: TrainerData) -> SingleBattleMode:
	var mode := SingleBattleMode.new()
	mode.trainer = foe
	return mode


## `balls_left` : Balls que le joueur peut encore lancer (-1 : sans limite).
static func against_wild(wild: PokemonInstance, balls_left := -1) -> SingleBattleMode:
	var mode := SingleBattleMode.new()
	mode._wild = wild
	mode._balls_left = balls_left
	return mode


func mode_name() -> String:
	return "combat sauvage" if _wild != null else "combat simple"


func _setup(players: BattlePlayers, peers: Array[int]) -> String:
	if peers.size() != 1:
		return "Ce combat se joue seul."
	var wild := _wild != null
	engine.is_wild = wild
	engine.can_run = wild
	var own := _add_player(players, peers[0], PLAYER_ALLIANCE, 1)
	if own == null:
		return "Tes Pokémon sont trop fatigués pour se battre."
	own.balls_left = _balls_left
	var foe: BattleSide
	if wild:
		var team: Array[PokemonInstance] = [_wild]
		foe = engine.add_side("", team, false, BattleAI.create(&"random"), FOE_ALLIANCE)
	else:
		foe = _add_trainer(trainer, FOE_ALLIANCE, 1)
	return "" if foe != null else "Adversaire invalide."
