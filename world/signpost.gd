class_name Signpost
extends Interactable
## Panneau en bois planté au bord d'un chemin : on le lit en se plaçant devant (répliques
## `lines`). Avec `drawn` faux, rien n'est dessiné : c'est un panneau déjà peint dans le
## décor (modèle 3D) que l'on rend lisible. À placer sous Objects ; régler `cell`.

const ART := [[
	".kkkkkkkkkkkk.",
	"kbbbbbbbbbbbbk",
	"kbllllllllllbk",
	"kbldddldddllbk",
	"kbllllllllllbk",
	"kblddldddlddbk",
	"kbllllllllllbk",
	"kbbbbbbbbbbbbk",
	".kkkkkbbkkkkk.",
	".....kbbk.....",
	".....kbbk.....",
	".....kbbk.....",
	"....kkkkkk....",
]]
const COLORS := {"k": Color8(72, 48, 32), "b": Color8(168, 112, 64), "l": Color8(232, 196, 136), "d": Color8(128, 88, 56)}

## Dessine le panneau (faux : il fait partie du décor).
@export var drawn := true


func _ready() -> void:
	super._ready()
	if not drawn or _map == null:
		return
	var texture := LifeSprites.art(ART, COLORS)
	var sprite := LifeSprites.quad_sprite(texture, Vector2(texture.get_size()))
	var mat := (sprite.mesh as QuadMesh).material as ShaderMaterial
	mat.set_shader_parameter("region", Vector4(0, 0, 1, 1))
	sprite.name = "Board"
	add_child(sprite)
	# Au fond de sa case, comme les décors debout des zones en tuiles.
	var ground := _map.cell_to_3d(cell)
	position = Vector3(ground.x, ground.y, ground.z + GameConfig.TILE / 2.0 - 4.0)
