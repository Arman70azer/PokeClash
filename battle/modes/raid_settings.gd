class_name RaidSettings
extends Resource
## Réglages d'un raid (TrainerData.raid) : de 2 à 4 joueurs affrontent l'équipe d'un
## dresseur, un Pokémon renforcé à la fois (une vague par Pokémon).
## Les tableaux sont indexés par le nombre de joueurs (0 à 4).

@export_range(1, 4) var min_players := 2
@export_range(1, 4) var max_players := 4
## PV du boss multipliés selon le nombre de joueurs.
@export var hp_multipliers: Array[float] = [1.0, 1.5, 2.5, 3.5, 4.5]
## Actions du boss par tour en plus de la première, selon le nombre de joueurs.
@export var extra_actions: Array[int] = [0, 0, 0, 1, 1]
## Niveau de statistique le plus bas du boss (il résiste aux baisses répétées).
@export_range(-6, 0) var min_stage := -2
## Temps laissé aux joueurs proches pour rejoindre le raid, en secondes.
@export var join_seconds := 12.0


func hp_multiplier(players: int) -> float:
	return hp_multipliers[clampi(players, 0, hp_multipliers.size() - 1)] if not hp_multipliers.is_empty() else 1.0


func extra_actions_for(players: int) -> int:
	return extra_actions[clampi(players, 0, extra_actions.size() - 1)] if not extra_actions.is_empty() else 0
