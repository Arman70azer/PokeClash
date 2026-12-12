class_name BattlePlayers
extends RefCounted
## Ce qu'un mode de combat (BattleMode) doit savoir des joueurs, chez l'hôte : leurs
## données (équipe, sac, argent), leur sauvegarde et le lieu où ils sont. BattleService
## en fournit la version du jeu ; les tests, une version sans réseau ni fichiers.


## Données d'un joueur, ou null.
func data(_peer: int) -> PlayerData:
	return null


## Enregistre les données d'un joueur (après le combat).
func save(_peer: int) -> void:
	pass


## Nom du lieu où se trouve le joueur (lieu de capture).
func location_of(_peer: int) -> String:
	return ""
