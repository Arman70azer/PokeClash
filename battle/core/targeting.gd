class_name Targeting
extends RefCounted
## Cibles d'une attaque (génération 5). En combat double et en raid, tous les Pokémon
## sont adjacents : une attaque « un Pokémon choisi » peut viser n'importe quel
## adversaire ; une attaque de zone (tous les adversaires, tous les autres) touche
## chacun d'eux avec des dégâts x0,75 quand elle a plus d'une cible.
## Si la cible choisie est K.O. avant que l'attaque ne parte, l'attaque est redirigée
## vers un autre adversaire.

## Dégâts d'une attaque de zone qui touche plusieurs Pokémon.
const SPREAD_MULTIPLIER := 0.75
const SPREAD_TARGETS := [MoveData.Target.ALL_OPPONENTS, MoveData.Target.ALL_OTHERS]


static func is_spread(move: MoveData) -> bool:
	return move.target in SPREAD_TARGETS


## Adversaires au combat et en état de se battre, dans l'ordre des camps et des places.
static func opponents(engine: BattleEngine, pokemon: BattlePokemon) -> Array[BattlePokemon]:
	var found: Array[BattlePokemon] = []
	var own := engine.sides[pokemon.side].alliance
	for side in engine.sides:
		if side.alliance != own:
			found.append_array(side.actives())
	return found


## Alliés au combat (le Pokémon lui-même exclu).
static func allies(engine: BattleEngine, pokemon: BattlePokemon) -> Array[BattlePokemon]:
	var found: Array[BattlePokemon] = []
	var own := engine.sides[pokemon.side].alliance
	for side in engine.sides:
		if side.alliance == own:
			for other in side.actives():
				if other != pokemon:
					found.append(other)
	return found


## Le premier adversaire en état de se battre (cible par défaut), ou null.
static func default_opponent(engine: BattleEngine, pokemon: BattlePokemon) -> BattlePokemon:
	var found := opponents(engine, pokemon)
	return found[0] if not found.is_empty() else null


## Pokémon parmi lesquels le joueur peut choisir la cible de cette attaque (vide : pas
## de choix, la cible est imposée par l'attaque).
static func candidates(engine: BattleEngine, user: BattlePokemon, move: MoveData) -> Array[BattlePokemon]:
	match move.target:
		MoveData.Target.OPPONENT:
			return opponents(engine, user)
		MoveData.Target.ALLY:
			return allies(engine, user)
		MoveData.Target.USER_OR_ALLY:
			var found: Array[BattlePokemon] = [user]
			found.append_array(allies(engine, user))
			return found
	return []


## Vrai si le joueur doit choisir la cible (plus d'un candidat).
static func needs_choice(engine: BattleEngine, user: BattlePokemon, move: MoveData) -> bool:
	return candidates(engine, user, move).size() > 1


## Pokémon effectivement touchés par l'attaque. `chosen` : la cible choisie (ou null).
static func resolve(engine: BattleEngine, user: BattlePokemon, move: MoveData, chosen: BattlePokemon) -> Array[BattlePokemon]:
	var none: Array[BattlePokemon] = []
	var chosen_ok := chosen != null and not chosen.is_fainted() and chosen.slot >= 0
	match move.target:
		MoveData.Target.USER, MoveData.Target.USER_FIELD, MoveData.Target.ENTIRE_FIELD:
			return [user] as Array[BattlePokemon]
		MoveData.Target.ALLY:
			var mates := allies(engine, user)
			if chosen_ok and chosen in mates:
				return [chosen] as Array[BattlePokemon]
			return [mates[0]] as Array[BattlePokemon] if not mates.is_empty() else none
		MoveData.Target.USER_OR_ALLY:
			if chosen_ok and (chosen == user or chosen in allies(engine, user)):
				return [chosen] as Array[BattlePokemon]
			return [user] as Array[BattlePokemon]
		MoveData.Target.ALL_OPPONENTS:
			return opponents(engine, user)
		MoveData.Target.ALL_OTHERS:
			var all := opponents(engine, user)
			all.append_array(allies(engine, user))
			return all
		MoveData.Target.USER_AND_ALLIES:
			var team: Array[BattlePokemon] = [user]
			team.append_array(allies(engine, user))
			return team
		MoveData.Target.ALL_ALLIES:
			return allies(engine, user)
		MoveData.Target.ALL:
			var everyone: Array[BattlePokemon] = [user]
			everyone.append_array(allies(engine, user))
			everyone.append_array(opponents(engine, user))
			return everyone
		MoveData.Target.RANDOM_OPPONENT:
			return _random_opponent(engine, user)
	# Un Pokémon choisi (et côté adverse) : la cible choisie, sinon un adversaire.
	if chosen_ok and chosen != user:
		return [chosen] as Array[BattlePokemon]
	return _random_opponent(engine, user)


static func _random_opponent(engine: BattleEngine, user: BattlePokemon) -> Array[BattlePokemon]:
	var foes := opponents(engine, user)
	if foes.is_empty():
		return foes
	return [foes[engine.rng.randi_range(0, foes.size() - 1)] if foes.size() > 1 else foes[0]] as Array[BattlePokemon]
