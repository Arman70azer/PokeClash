class_name ExpeditionProp
extends Resource
## Un décor debout d'une zone d'expédition (arbre, rocher, colonne, tombe…), découpé dans
## le tileset (assets/tilesets/tileset_wide.png) ou dans sa propre image. Il bloque les
## cases de son emprise.

## Image où le découper (vide : le tileset).
@export var sheet: Texture2D
## Modèle 3D (arbre, souche…) à poser à la place d'un sprite : son origine est au milieu
## de l'emprise, au niveau du sol.
@export var mesh: Mesh
## Zone de l'image, en pixels.
@export var region := Rect2i()
## Cases bloquées (largeur, hauteur), alignées sur le bas du sprite et centrées sous lui.
@export var footprint := Vector2i.ONE
## Chance d'être choisi par rapport aux autres décors.
@export var weight := 1.0
## Sert à remplir les bords et les murs de la zone.
@export var walls := true
## Peut être posé seul au milieu des passages.
@export var scatter := true
## Modèle 3D recoloré (pics d'obsidienne tirés des glaçons, troncs calcinés…) : la
## couleur, et dans l'alpha la part de recoloration (0 : tel quel) ; sa luminosité.
@export var tint := Color(1, 1, 1, 0)
@export var brightness := 1.0
## Taille du modèle 3D (1 : tel quel).
@export var model_scale := 1.0
## Plie au vent (voir ExpeditionBiome.wind) : amplitude, en unités en haut du modèle
## (0 : rigide).
@export var sway := 0.0
## Cachette (souche creuse, ouverte vers l'écran) : un Pokémon d'ambiance peut en sortir
## (voir AmbientFauna) ; distance du centre du décor à son ouverture, en unités vers le bas
## de l'écran (0 : pas une cachette).
@export var hideout := 0.0
## Perchoir (buisson touffu) : un Pokémon d'ambiance peut dépasser de derrière (voir
## AmbientFauna) ; hauteur du haut du feuillage, en unités (0 : pas un perchoir).
@export var perch := 0.0
## Effet attaché au décor : &"smoke" (une fumerolle qui fume), ou vide.
@export var effect: StringName
