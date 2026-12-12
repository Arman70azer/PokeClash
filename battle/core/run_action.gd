class_name RunAction
extends BattleAction
## Tenter de fuir (combats contre des Pokémon sauvages), ou abandonner (combats entre
## joueurs).


func _init() -> void:
	kind = Kind.RUN


func validate(engine: BattleEngine) -> String:
	if engine.can_forfeit:
		return ""
	if not engine.can_run:
		return "On ne s'enfuit pas d'un combat de Dresseurs !"
	return ""


func execute(engine: BattleEngine) -> void:
	if engine.can_forfeit:
		engine.forfeit(side)
	else:
		engine.try_run(side)
