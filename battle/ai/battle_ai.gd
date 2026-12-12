class_name BattleAI
extends RefCounted
## Comportement d'un camp non joueur. Classe de base : choisit une attaque au hasard et
## envoie le premier Pokémon valide après un K.O. Les comportements plus fins
## (TrainerAI, et plus tard BossAI, ScriptedAI...) en héritent.
## En combat double, l'IA choisit une action par place (`slot`).

## Comportements disponibles : nom -> script (chargé à la demande, pour éviter que ce
## script et ses sous-classes ne se chargent mutuellement).
const SCRIPTS := {
	&"random": "res://battle/ai/battle_ai.gd",
	&"trainer": "res://battle/ai/trainer_ai.gd",
}


static func create(kind: StringName) -> BattleAI:
	if not SCRIPTS.has(kind):
		push_error("BattleAI : comportement inconnu « %s »" % kind)
		return null
	return load(SCRIPTS[kind]).new()


## Action du tour pour la place `slot` du camp `side`.
func choose_action(engine: BattleEngine, side: BattleSide, slot := 0) -> BattleAction:
	var user := side.active(slot)
	var choice := _choose_move(engine, side, user)
	var action := MoveAction.new(choice[0])
	action.side = side.index
	action.slot = slot
	var target: BattlePokemon = choice[1]
	if target != null:
		action.target_side = target.side
		action.target_slot = target.slot
	return action


## Pokémon à envoyer après un K.O. (index dans l'équipe).
func choose_replacement(_engine: BattleEngine, side: BattleSide) -> int:
	var reserves := side.available_reserves()
	return reserves[0] if not reserves.is_empty() else -1


## [index de l'attaque (MoveAction.STRUGGLE si plus aucun PP), cible choisie ou null].
func _choose_move(engine: BattleEngine, _side: BattleSide, user: BattlePokemon) -> Array:
	var usable := user.usable_moves()
	if usable.is_empty():
		return [MoveAction.STRUGGLE, null]
	var index := usable[engine.rng.randi_range(0, usable.size() - 1)]
	return [index, _random_target(engine, user, user.moves[index])]


## Une cible au hasard parmi celles que l'attaque permet de choisir (null : automatique).
func _random_target(engine: BattleEngine, user: BattlePokemon, move: MoveData) -> BattlePokemon:
	var candidates := Targeting.candidates(engine, user, move)
	if candidates.size() <= 1:
		return null
	return candidates[engine.rng.randi_range(0, candidates.size() - 1)]
