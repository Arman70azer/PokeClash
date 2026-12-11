class_name ZoneLayout
extends RefCounted
## Plan d'une zone générée (ou dessinée à la main) : ce que ZoneGenerator produit et
## qu'ExpeditionZone affiche. Coordonnées locales (0, 0) en haut à gauche ; `origin` est
## la case du monde correspondante.

var origin := Vector2i.ZERO
var size := Vector2i.ZERO
## Cases où l'on peut marcher (locales) -> vrai.
var walkable := {}
## Tuile de sol de chaque case (locale -> case du tileset).
var ground := {}
## Tuile posée par-dessus le sol (détails à fond transparent).
var overlay := {}
## Bords de chemin posés sur le sol (locale -> tuiles), sous `overlay`.
var fringe := {}
## Image des tuiles de `ground` et `overlay` (null : le tileset).
var sheet: Texture2D
## Tuiles de sol remplacées par une texture calée sur le monde (case du tileset ->
## Texture2D, répétée tous les `largeur` pixels) : l'herbe de la ville autour d'elle.
var ground_art := {}
## Cases de liquide (eau, lave ; locale -> vrai) et cases des clairières.
var liquid := {}
var rooms := {}
## Cases sous les décors éparpillés dans les passages (posés au sol, sans falaise).
var scattered := {}
## Hautes herbes en 3D posées sur chaque case de `encounter` (null : en tuiles).
var encounter_mesh: Mesh
## Animation d'un pas dans les rencontres (voir ExpeditionBiome.step_effect).
var step_effect: StringName
## Réglages d'ambiance du biome, lus tels quels (teinte des herbes, temps qu'il fait,
## lave, vent, nuages, brume, faune… : voir ExpeditionBiome). Un biome vide (aucun effet)
## pour les zones dessinées à la main (camp, pourtour de la ville).
var biome := ExpeditionBiome.new()
## Eau animée (voir ExpeditionZone._build_water) : &"" (aucune), &"pond" (mares : marée
## lente) ou &"sea" (mer : ressac et écume sur la côte) ; ses tuiles (eau, eau claire des
## rives) et leur motif ; cases de pontons, que l'eau ne recouvre jamais.
var water: StringName
var water_tile := Vector2i(-1, -1)
var water_pattern := Vector2i.ONE
var shallow_tile := Vector2i(-1, -1)
var shallow_pattern := Vector2i.ONE
var docks := {}
## Murs en falaises (voir ExpeditionBiome.cliffs).
var cliffs: Array[CliffStyle] = []
var cliff_clearance := 3


## Vrai si la case (locale) est sur le chemin de sortie, sous l'entrée.
func is_exit_lane(local: Vector2i) -> bool:
	return local.y > entry.y and exit_cells.any(func(c: Vector2i) -> bool: return c.x == local.x)
## Décors debout : [{"cell": coin haut-gauche de l'emprise (local), "prop": ExpeditionProp}].
var props: Array[Dictionary] = []
## Hautes herbes (locale -> vrai).
var encounter := {}
## Dresseurs : [{"cell": locale, "facing": Vector2i}].
var trainers: Array[Dictionary] = []
## Case d'arrivée, et cases de départ vers la sortie (en avançant vers le bas).
var entry := Vector2i.ZERO
var exit_cells: Array[Vector2i] = []


func to_world(cell: Vector2i) -> Vector2i:
	return origin + cell


func to_local(cell: Vector2i) -> Vector2i:
	return cell - origin


func is_walkable(local: Vector2i) -> bool:
	return walkable.has(local)


func in_bounds(local: Vector2i) -> bool:
	return local.x >= 0 and local.y >= 0 and local.x < size.x and local.y < size.y


## Cases de marche atteignables depuis `from`, sans passer par `blocked`.
func reachable(from: Vector2i, blocked := {}) -> Dictionary:
	var seen := {}
	if not walkable.has(from) or blocked.has(from):
		return seen
	var queue: Array[Vector2i] = [from]
	seen[from] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + dir
			if walkable.has(next) and not blocked.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen
