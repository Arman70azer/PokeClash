class_name BattleAction
extends RefCounted
## Une action choisie pour un tour : attaque, changement, objet ou fuite. Le joueur et
## l'IA produisent les mêmes actions ; le moteur les ordonne puis appelle execute().
## Les actions voyagent sur le réseau sous forme de dictionnaire (to_dict / from_dict).
## `slot` : la place du camp qui agit (combat double, raid) ; `target_side` et
## `target_slot` : la cible choisie pour une attaque (-1 : cible automatique).

enum Kind {MOVE, SWITCH, ITEM, RUN}

## Tranches d'ordre (génération 5) : fuite, puis changements, puis objets, puis attaques.
const BRACKETS := {Kind.RUN: 3, Kind.SWITCH: 2, Kind.ITEM: 1, Kind.MOVE: 0}

var kind: Kind = Kind.MOVE
var side := 0
var slot := 0
var target_side := -1
var target_slot := -1


## Le Pokémon qui agit.
func actor(engine: BattleEngine) -> BattlePokemon:
	return engine.sides[side].active(slot) if side >= 0 and side < engine.sides.size() else null


func bracket() -> int:
	return BRACKETS[kind]


## Priorité à l'intérieur de la tranche (priorité de l'attaque).
func priority(_engine: BattleEngine) -> int:
	return 0


## Vide si l'action est permise, sinon la raison (affichable).
func validate(_engine: BattleEngine) -> String:
	return ""


func execute(_engine: BattleEngine) -> void:
	push_error("BattleAction : execute() non défini pour %s" % Kind.keys()[kind])


func to_dict() -> Dictionary:
	return {"kind": kind, "side": side, "slot": slot, "target_side": target_side, "target_slot": target_slot}


static func from_dict(data: Dictionary) -> BattleAction:
	var action: BattleAction
	match int(data.get("kind", -1)):
		Kind.MOVE:
			action = MoveAction.new(int(data.get("move_index", 0)))
		Kind.SWITCH:
			action = SwitchAction.new(int(data.get("team_index", -1)))
		Kind.ITEM:
			action = ItemAction.new(StringName(data.get("item", "")), int(data.get("team_index", -1)))
		Kind.RUN:
			action = RunAction.new()
		_:
			push_error("BattleAction.from_dict : action inconnue %s" % data)
			return null
	action.side = int(data.get("side", 0))
	action.slot = int(data.get("slot", 0))
	action.target_side = int(data.get("target_side", -1))
	action.target_slot = int(data.get("target_slot", -1))
	return action
