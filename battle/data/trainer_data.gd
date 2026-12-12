class_name TrainerData
extends Resource
## Un dresseur adverse : nom, équipe, comportement et répliques de combat. Un fichier
## .tres par dresseur dans data/trainers, référencé par le PNJ qui le représente.
## `format` choisit le mode de combat (battle/modes/) : simple, double (seul, ou avec un
## autre joueur en coopération) ou raid (de 2 à 4 joueurs contre son équipe).

enum Format {
	SINGLE,  ## un contre un
	DOUBLE,  ## deux Pokémon à la fois ; un joueur proche peut se joindre (coopération)
	RAID,    ## de 2 à 4 joueurs contre un boss renforcé, une vague par Pokémon
}

@export var name := ""
## Catégorie affichée devant le nom (« Dresseuse », « Champion »...).
@export var title := ""
## Équipe : copiée au début de chaque combat (le dresseur se soigne entre deux combats).
@export var team: Array[PokemonInstance] = []
## Comportement en combat (voir BattleAI.create) : &"random", &"trainer".
@export var ai: StringName = &"trainer"
@export var prize_money := 0
@export var format: Format = Format.SINGLE
## Réglages du raid (format RAID) ; vide : réglages par défaut.
@export var raid: RaidSettings
@export_group("Répliques")
## Dites dans le combat quand le dresseur perd ou gagne.
@export_multiline var defeat_line := ""
@export_multiline var victory_line := ""
@export_group("Sprite de combat")
@export var battle_sheet: Texture2D
@export var front_region := Rect2i()
@export var sheet_background_colors: Array[Color] = []


## Réglages du raid (ceux par défaut si aucun n'est donné).
func raid_settings() -> RaidSettings:
	return raid if raid != null else RaidSettings.new()


func full_name() -> String:
	return ("%s %s" % [title, name]).strip_edges()


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if name.is_empty():
		problems.append("dresseur sans nom (%s)" % resource_path)
	if team.is_empty():
		problems.append("dresseur %s sans Pokémon" % name)
	if format == Format.DOUBLE and team.size() < 2:
		problems.append("dresseur %s : il faut au moins deux Pokémon en combat double" % name)
	for pokemon in team:
		if pokemon == null:
			problems.append("dresseur %s : Pokémon vide dans l'équipe" % name)
		else:
			problems.append_array(pokemon.validate())
	return problems
