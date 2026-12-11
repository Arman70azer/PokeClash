class_name Companion
extends Interactable
## Pokémon qui suit un PNJ (voir Npc.companion) : il occupe sa case comme un personnage
## (on ne passe pas à travers) et l'on peut lui parler. Créé et déplacé par son PNJ : sa
## case suit celle que le PNJ vient de quitter, chez l'hôte comme chez chaque joueur, car
## tous reçoivent les mêmes pas du PNJ.

## Le PNJ qu'il suit.
var leader: Npc


func dialogue_lines(_player: Player) -> PackedStringArray:
	return leader.companion_dialogue() if leader != null else lines


## Il se tourne vers le joueur, fait un petit bond et montre qu'il est content.
func on_interact_started(_player: Player, from: Vector2i) -> void:
	if leader != null:
		leader.companion_greet(from)
