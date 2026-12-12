class_name BattleSide
extends RefCounted
## Un camp du combat : un joueur, un dresseur adverse ou un Pokémon sauvage. Chaque camp
## a sa propre équipe et contrôle une ou plusieurs places sur le terrain (`active_slots`).
##
## Plusieurs camps peuvent se battre ensemble : ils partagent la même `alliance`. En
## combat simple, il y a deux camps (alliances 0 et 1) d'une place chacun ; en combat
## double solo, deux camps de deux places ; en coopération, deux joueurs (une place
## chacun) de l'alliance 0 contre un dresseur de deux places ; en raid, deux à quatre
## joueurs contre un boss d'une place.

var index := 0
var name := ""
## Camp contrôlé par un joueur humain (ses actions arrivent par submit_action).
var is_human := false
## Identifiant réseau du joueur qui contrôle ce camp (0 si l'IA).
var peer_id := 0
## Camps de même alliance : alliés. Le combat se termine quand une seule alliance a
## encore des Pokémon en état de se battre.
var alliance := 0
var team: Array[BattlePokemon] = []
## Pour chaque place du camp : index dans `team` du Pokémon qui l'occupe, ou -1 (vide).
var active_slots: Array[int] = [-1]
## Pour chaque place : sa position sur le terrain, du côté de son alliance (0 à 3).
var field_positions: Array[int] = [0]
var ai: BattleAI
var bag: Bag
var trainer: TrainerData
## Balls qu'il peut encore lancer dans ce combat (-1 : sans limite ; voir les expéditions).
var balls_left := -1
## Tentatives de fuite ratées (la formule de fuite en tient compte).
var run_attempts := 0
## Boss de raid : chaque Pokémon envoyé annonce une nouvelle vague.
var is_boss := false
## Vrai une fois annoncé qu'il n'a plus de Pokémon (éliminé).
var defeated_announced := false

## Index dans l'équipe du Pokémon de la première place (combat simple).
var active_index: int:
	get:
		return active_slots[0] if not active_slots.is_empty() else -1
	set(value):
		if active_slots.is_empty():
			active_slots.append(value)
		else:
			active_slots[0] = value


func slot_count() -> int:
	return active_slots.size()


## Pokémon d'une place, ou null si elle est vide.
func active(slot := 0) -> BattlePokemon:
	if slot < 0 or slot >= active_slots.size():
		return null
	var i := active_slots[slot]
	return team[i] if i >= 0 and i < team.size() else null


## Pokémon au combat et en état de se battre, place par place.
func actives() -> Array[BattlePokemon]:
	var found: Array[BattlePokemon] = []
	for slot in active_slots.size():
		var pokemon := active(slot)
		if pokemon != null and not pokemon.is_fainted():
			found.append(pokemon)
	return found


## Place occupée par ce Pokémon de l'équipe, ou -1.
func slot_of(team_index: int) -> int:
	return active_slots.find(team_index)


## Index des Pokémon qui peuvent être envoyés (non K.O. et pas déjà au combat).
func available_reserves() -> Array[int]:
	var found: Array[int] = []
	for i in team.size():
		if not i in active_slots and not team[i].is_fainted():
			found.append(i)
	return found


func has_usable_pokemon() -> bool:
	for pokemon in team:
		if not pokemon.is_fainted():
			return true
	return false


func first_usable_index() -> int:
	for i in team.size():
		if not team[i].is_fainted() and not i in active_slots:
			return i
	return -1
