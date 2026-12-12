class_name BattleMode
extends RefCounted
## Un mode de combat : qui se bat avec qui, et ce que le combat change ensuite. Chaque
## mode est un module de ce dossier :
##
## - SingleBattleMode : un joueur contre un dresseur ou un Pokémon sauvage (1 contre 1) ;
## - DoubleBattleMode : un joueur contre un dresseur, deux Pokémon chacun (2 contre 2) ;
## - CoopBattleMode : deux joueurs (un Pokémon chacun) contre un dresseur en combat double ;
## - PvpBattleMode : des joueurs entre eux (simple, double, ou deux équipes de deux) ;
## - RaidBattleMode : de 2 à 4 joueurs contre l'équipe d'un dresseur, un boss renforcé
##   à la fois.
##
## Le mode crée le BattleEngine et ses camps (_setup), puis BattleService le fait
## tourner en réseau ; à la fin, conclude() distribue récompenses, soins et évolutions.
## Pour un nouveau mode : une sous-classe qui redéfinit _setup() (et au besoin
## conclude(), on_peer_left(), layout()).

const PLAYER_ALLIANCE := 0
const FOE_ALLIANCE := 1

var engine: BattleEngine
## Dresseur adverse (null : Pokémon sauvage ou combat entre joueurs).
var trainer: TrainerData
## Joueurs humains encore dans le combat : identifiant réseau -> index de leur camp.
var side_of := {}
## Joueurs dont le combat est terminé (écran refermé chez eux).
var released: Array[int] = []
## Vrai une fois conclude() appelé.
var concluded := false
## Synchronisation des écrans (combats à plusieurs joueurs) : numéro du dernier lot
## d'évènements à regarder ensemble, et joueurs qui ne l'ont pas encore fini.
var sync_id := 0
var watching: Array[int] = []


## Nom du mode, pour les messages et le débogage.
func mode_name() -> String:
	return "combat"


## Disposition du terrain pour l'écran de combat : &"single", &"double" ou &"raid".
func layout() -> StringName:
	return &"single"


## Crée le moteur et les camps de ces joueurs, puis lance le combat. Renvoie "" si tout
## va bien, sinon la raison de l'échec (affichable).
func build(players: BattlePlayers, peers: Array[int]) -> String:
	engine = BattleEngine.new()
	side_of.clear()
	var error := _setup(players, peers)
	if not error.is_empty():
		engine = null
		side_of.clear()
		return error
	engine.start()
	if engine.phase == BattleEngine.Phase.NOT_STARTED:
		engine = null
		return "Le combat n'a pas pu commencer."
	return ""


## Ajoute les camps au moteur (à redéfinir). Renvoie "" ou la raison de l'échec.
func _setup(_players: BattlePlayers, _peers: Array[int]) -> String:
	return "Mode de combat sans règles."


## Joueurs humains encore dans le combat.
func peers() -> Array[int]:
	var found: Array[int] = []
	for peer: int in side_of:
		found.append(peer)
	return found


## Fin du combat, chez l'hôte : récompenses, soins, évolutions, sauvegarde ; puis propose
## les attaques que des Pokémon n'ont pas pu apprendre.
func conclude(players: BattlePlayers) -> void:
	for peer in peers():
		_conclude_player(players, peer, side_of[peer])
	if engine.outcome != BattleEngine.Outcome.CANCELLED:
		engine.open_move_offers()
	for peer in peers():
		players.save(peer)


## Un joueur quitte la partie pendant le combat : par défaut, l'IA joue à sa place.
func on_peer_left(_players: BattlePlayers, peer: int) -> void:
	if not side_of.has(peer):
		return
	var side: int = side_of[peer]
	side_of.erase(peer)
	if engine.phase != BattleEngine.Phase.FINISHED:
		engine.emit(&"say", {"text": "%s a quitté le combat." % engine.sides[side].name})
		engine.hand_over_to_ai(side, BattleAI.create(&"trainer"))


## Ce qu'il faut à l'écran pour dessiner le dresseur adverse (vide : pas de dresseur). Un
## dresseur créé en jeu (expéditions) n'a pas de fichier : on envoie son sprite.
func trainer_look() -> Dictionary:
	if trainer == null or trainer.battle_sheet == null:
		return {}
	return {"name": trainer.full_name(), "sheet": trainer.battle_sheet.resource_path, "region": trainer.front_region,
		"colors": trainer.sheet_background_colors}


# --- Outils pour les sous-classes ----------------------------------------------------

## Ajoute le camp d'un joueur. `copies` : il se bat avec des copies soignées de son
## équipe (combats entre joueurs, sans conséquence). Null si impossible.
func _add_player(players: BattlePlayers, peer: int, alliance: int, places: int, copies := false) -> BattleSide:
	var data := players.data(peer)
	if data == null or not data.has_usable_pokemon():
		return null
	var team: Array[PokemonInstance] = []
	for pokemon in data.party:
		if copies:
			var copy: PokemonInstance = pokemon.duplicate(true)
			copy.restore()
			team.append(copy)
		else:
			team.append(pokemon)
	var side := engine.add_side(player_name(data, peer), team, true, null, alliance, mini(places, _usable(team)))
	if side == null:
		return null
	side.peer_id = peer
	if not copies:
		side.bag = data.bag
	side_of[peer] = side.index
	return side


## Ajoute le camp d'un dresseur, avec une copie de son équipe (il est en pleine forme à
## chaque combat). Null si impossible.
func _add_trainer(foe: TrainerData, alliance: int, places: int) -> BattleSide:
	var team: Array[PokemonInstance] = []
	for pokemon in foe.team:
		team.append(pokemon.duplicate(true))
	var side := engine.add_side(foe.full_name(), team, false, BattleAI.create(foe.ai), alliance, mini(places, _usable(team)))
	if side != null:
		side.trainer = foe
	return side


static func player_name(data: PlayerData, peer: int) -> String:
	return data.player_name if data != null and not data.player_name.is_empty() else "Joueur %d" % peer


static func _usable(team: Array[PokemonInstance]) -> int:
	return maxi(1, team.filter(func(p: PokemonInstance) -> bool: return not p.is_fainted()).size())


## Message affiché à un seul joueur (`side`), ou à tous (-1).
func _say(text: String, side := -1) -> void:
	var event := {"text": text}
	if side >= 0:
		event["to_side"] = side
	engine.emit(&"say", event)


## Suites ordinaires d'un combat pour un joueur : argent et répliques du dresseur,
## Pokémon capturé, soins après une défaite, évolutions.
func _conclude_player(players: BattlePlayers, peer: int, side: int) -> void:
	var data := players.data(peer)
	if data == null:
		return
	var outcome := engine.outcome_for(side)
	match outcome:
		BattleEngine.Outcome.WIN:
			if trainer != null:
				_say("Vous avez battu %s !" % trainer.full_name(), side)
				if not trainer.defeat_line.is_empty():
					_say(trainer.defeat_line, side)
				if trainer.prize_money > 0:
					data.money += trainer.prize_money
					_say("Vous remportez %d Pokédollars." % trainer.prize_money, side)
		BattleEngine.Outcome.CAUGHT:
			var pokemon := engine.caught
			if pokemon != null:
				pokemon.original_trainer = data.player_name
				pokemon.met_level = pokemon.level
				if pokemon.met_location.is_empty():
					pokemon.met_location = players.location_of(peer)
				_say("Et hop ! %s est attrapé !" % pokemon.display_name(), side)
				_say(data.receive_pokemon(pokemon), side)
		BattleEngine.Outcome.LOSS:
			if trainer != null and not trainer.victory_line.is_empty():
				_say(trainer.victory_line, side)
			_say("Vous n'avez plus de Pokémon en forme… Vos Pokémon sont soignés.", side)
			data.heal_party()
	if outcome != BattleEngine.Outcome.CANCELLED:
		_evolve(data, side)


## Après le combat, les Pokémon de ce joueur qui ont monté de niveau évoluent s'ils le
## peuvent (niveau atteint ou bonheur suffisant). Les attaques de leur nouvelle espèce
## qu'ils n'ont pas la place d'apprendre lui sont proposées.
func _evolve(data: PlayerData, side: int) -> void:
	for pokemon in engine.leveled_up:
		if not pokemon in data.party or pokemon.is_fainted():
			continue
		var next := pokemon.ready_evolution()
		if next == null:
			continue
		var before := pokemon.display_name()
		engine.emit(&"evolution", {"from": pokemon.species.resource_path, "to": next.resource_path, "name": before,
			"to_side": side})
		var learned := pokemon.evolve_into(next)
		_say("Félicitations ! Votre %s a évolué en %s !" % [before, next.name], side)
		for move in learned:
			_say("%s apprend %s !" % [pokemon.display_name(), move.name], side)
		for move in pokemon.unlearned_moves_at_level():
			engine.offer_move(pokemon, move, null, side)
