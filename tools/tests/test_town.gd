extends SceneTree
## Test de la ville vivante (maps/accumula) : Pokémon hors d'atteinte, Poichigeon qui
## s'envolent, Chacripan qui se réveille, rondes et compagnons des PNJ, symboles au-dessus
## des têtes, panneaux, ombres des nuages et reflets sur l'eau.
##
##   godot --headless --path . -s res://tools/tests/test_town.gd

## Les types du jeu ne sont pas nommés ici : ce script est compilé avant l'autoload Network
## dont ils dépendent.

const PORT := 7793
const TEST_NAME := "test_ville"
const TEST_SAVE := "user://saves/test_ville.json"
const TILE := 16

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	DirAccess.remove_absolute(TEST_SAVE)
	root.get_node("Game").profiles.local_name = TEST_NAME
	root.get_node("Network").host(PORT)
	await _frames(10)
	var player: Node = root.get_node("Game").world.player(1)
	var town: Node = player.current_map()
	var life: Node = town.get_node_or_null("Life")
	_check(life != null, "la ville a sa vie d'ambiance")
	if life == null:
		return _finish()
	await _until(func() -> bool: return life.is_ready(), 3.0)
	_check(life.is_ready(), "les places de la ville sont trouvées")

	_check_places(town, life)
	await _check_pidove(player, life)
	await _check_purrloin(player, life)
	await _check_npcs(player, town)
	_check_decor(town, life)
	_check_camp(town, life)
	await _check_lighthouse(town)
	_finish()


func _cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))


func _check_places(town: Node, life: Node) -> void:
	_check(life.perches().size() >= 6, "des perches sur les toits et les murets (%d)" % life.perches().size())
	var bad := []
	for p in life.perches():
		if life.reachable(_cell(p)) and town.is_walkable(_cell(p)):
			bad.append(_cell(p))
	_check(bad.is_empty(), "aucune perche n'est sur une case que l'on atteint à pied %s" % [bad])
	var kinds := {}
	var reachable := []
	for c in life.critters():
		kinds[c.kind] = kinds.get(c.kind, 0) + 1
		if c.kind in [&"pidove", &"purrloin", &"ducklett"] and life.reachable(_cell(c.root.position)) and town.is_walkable(_cell(c.root.position)):
			reachable.append([c.kind, _cell(c.root.position)])
	_check(kinds.get(&"pidove", 0) == 3 and kinds.get(&"purrloin", 0) == 1 and kinds.get(&"patrat", 0) == 2
		and kinds.get(&"wingull", 0) == 3 and kinds.get(&"ducklett", 0) == 1 and not kinds.has(&"crossing"),
		"tous les Pokémon de ville sont là %s" % [kinds])
	_check(reachable.is_empty(), "aucun Pokémon n'est à portée de pas %s" % [reachable])
	var trees_ok := true
	for t in life._trees:
		if life.reachable(_cell(t)):
			trees_ok = false
	_check(not life._trees.is_empty() and trees_ok, "Ratentif se cache derrière des arbres hors d'atteinte")
	_check(life._swim.size() == 2 and not life.reachable(_cell(life._swim[0])) and not life.reachable(_cell(life._swim[1])),
		"Couaneton nage dans l'eau du port")
	for c in life.critters():
		if c.kind == &"wingull":
			var cell := _cell(c.root.position)
			var near_land := false
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					if life.reachable(cell + Vector2i(dx, dy)):
						near_land = true
			_check(not near_land and c.altitude > 40.0, "un Goélise tourne au large, loin du quai (%s)" % cell)
		if c.kind == &"ducklett":
			_check(c.reveal >= 0.8 and c.root.get_node_or_null("Wake") != null, "Couaneton sort bien de l'eau, avec son sillage")


## Un Poichigeon s'envole quand on s'approche, puis revient se poser ailleurs.
func _check_pidove(player: Node, life: Node) -> void:
	var bird: Variant = null
	for c in life.critters():
		if c.kind == &"pidove" and c.state == &"perch":
			bird = c
			break
	_check(bird != null, "un Poichigeon est posé")
	if bird == null:
		return
	var perch: Vector3 = bird.root.position
	var start: Vector3 = player.position
	player.position = Vector3(perch.x + 12, perch.y, perch.z + 8)
	await _until(func() -> bool: return bird.state != &"perch", 1.0)
	_check(bird.state == &"flee", "il s'envole quand on s'approche (%s)" % bird.state)
	player.position = start
	await _until(func() -> bool: return bird.state == &"away", 3.0)
	_check(bird.state == &"away" and not bird.sprite.visible, "puis il disparaît au loin")
	bird.timer = 0.0
	await _until(func() -> bool: return bird.state == &"perch", 4.0)
	_check(bird.state == &"perch" and bird.spot != null and not town_walkable(life, bird.root.position),
		"et revient se poser sur une perche")


## Chacripan dort, se réveille quand on passe tout près, puis se rendort.
func _check_purrloin(player: Node, life: Node) -> void:
	var cat: Variant = null
	for c in life.critters():
		if c.kind == &"purrloin":
			cat = c
	if cat == null:
		return
	_check(cat.state == &"sleep", "Chacripan dort")
	await _until(func() -> bool: return life.find_children("Zzz*", "", false, false).size() > 0, 3.0)
	_check(life.find_children("Zzz*", "", false, false).size() > 0, "il fait des « z »")
	var start: Vector3 = player.position
	player.position = cat.root.position + Vector3(10, 0, 6)
	await _frames(3)
	_check(cat.state == &"awake", "il se réveille quand on passe près")
	player.position = start
	await _until(func() -> bool: return cat.state == &"sleep", 6.0)
	_check(cat.state == &"sleep", "puis se rendort")


func _check_npcs(player: Node, town: Node) -> void:
	var objects: Node = town.get_node("Objects")
	var life: Node = town.get_node("Life")
	# Rondes : des cases que l'on atteint à pied.
	for npc in objects.get_children():
		if not "route" in npc or npc.route.is_empty():
			continue
		var bad := []
		for c in npc.route:
			if not life.reachable(c):
				bad.append(c)
		_check(bad.is_empty(), "la ronde de %s passe par des cases praticables %s" % [npc.name, bad])
	var grandpa: Node = objects.get_node("GrandPere")
	var start: Vector2i = grandpa.cell
	var pet: Node3D = grandpa.companion_node()
	_check(pet != null and pet.is_in_group("map_objects") and pet.is_in_group("interactables"), "Grand-père a son Ponchiot, solide et à qui l'on peut parler")
	await _until(func() -> bool: return grandpa.cell != start, 8.0)
	_check(grandpa.cell != start, "Grand-père fait sa ronde")
	await _until(func() -> bool: return not grandpa.moving, 2.0)
	var gap: Vector2i = grandpa.companion_cell() - grandpa.cell
	_check(absi(gap.x) + absi(gap.y) == 1, "son Ponchiot le suit, une case derrière (%s)" % gap)
	_check(not town.is_walkable(grandpa.companion_cell()), "on ne passe pas à travers le Ponchiot")
	# On lui parle : il répond, se tourne et fait un bond.
	var side := Vector2i.ZERO
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if town.is_cell_free(grandpa.companion_cell() + d):
			side = d
			break
	_teleport(player, grandpa.companion_cell() + side)
	var talked: Node = town.interactable_facing(player.cell, -side)
	_check(talked == pet, "en le regardant, c'est au Ponchiot qu'on parle")
	if talked != null:
		var said: PackedStringArray = talked.dialogue_lines(player)
		_check(said.size() >= 1 and "Ponchiot" in said[0], "il répond (%s)" % [said])
		talked.on_interact_started(player, side)
		await _frames(2)
		_check(pet.find_children("Heart*", "", false, false).size() == 1, "et montre un cœur")
	# Grand-père peut quand même reculer sur la case de son Pokémon : ils échangent.
	var before: Vector2i = grandpa.companion_cell()
	_check(grandpa._can_step(before), "Grand-père peut passer par la case de son Pokémon")
	# Panneaux.
	for sign_name in ["PanneauPlace", "PanneauJardins"]:
		var sign: Node = objects.get_node_or_null(sign_name)
		_check(sign != null and sign.lines.size() >= 2 and sign.is_in_group("interactables"), "le panneau %s se lit" % sign_name)
	var board: Node = objects.get_node("PanneauPlace")
	_teleport(player, board.cell + Vector2i.UP)
	_check(town.interactable_facing(player.cell, Vector2i.DOWN) == board, "on lit le panneau de la place en se plaçant devant")


func _check_decor(town: Node, life: Node) -> void:
	var zone: MeshInstance3D = town.get_node("Zone")
	var mat := zone.get_surface_override_material(0) as ShaderMaterial
	_check(mat != null and float(mat.get_shader_parameter("cloud_amount")) > 0.0, "les nuages font de l'ombre sur la ville")
	var center: Node = load("res://maps/accumula_pokemon_center/accumula_pokemon_center.tscn").instantiate()
	_check(center.cloud_shadows == 0.0, "pas de nuages dans le Centre Pokémon")
	center.free()
	var water: MeshInstance3D = town.get_node("Port/Water")
	var glint := false
	for i in water.get_surface_override_material_count():
		var m := water.get_surface_override_material(i) as ShaderMaterial
		var amount: Variant = m.get_shader_parameter("water_glint") if m != null else null
		if amount != null and float(amount) > 0.0:
			glint = true
	_check(glint, "le soleil fait briller l'eau du port")
	_check(life.find_children("Flower*", "", false, false).is_empty(), "plus de fleurs juste avant le camp")
	_check(not life._chimney_tops.is_empty(), "une cheminée fume")
	# Pourtour : forêt ou mer partout autour de la ville, sans trou.
	var backdrop: Node = town.get_node_or_null("Backdrop")
	_check(backdrop != null, "la ville est entourée d'un décor")
	if backdrop == null:
		return
	if not backdrop._holes_checked:
		backdrop.fill_holes()
	var layout: Object = backdrop.layout
	var empty := []
	var area := Rect2i(layout.origin, layout.size).grow(-4)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if not (backdrop.is_covered(cell) or backdrop.is_sea(cell) or layout.ground.has(layout.to_local(cell))):
				empty.append(cell)
	_check(empty.is_empty(), "aucune case vide autour de la ville (%d)" % empty.size())
	var trees := 0
	for p in layout.props:
		trees += 1
	_check(trees > 200, "une forêt épaisse côté terre (%d arbres)" % trees)
	_check(backdrop.get_node_or_null("Sea") != null, "la mer prolonge celle du port")
	var walkable_in_backdrop := false
	for cell in layout.walkable:
		walkable_in_backdrop = true
	_check(not walkable_in_backdrop, "on ne peut pas entrer dans le décor")


## Camp des expéditions, au nord-ouest : relié à la rue du haut, gardien sous l'arche,
## tableau lisible, feu et torches animés.
func _check_camp(town: Node, life: Node) -> void:
	var gate: Node = town.get_node("ExpeditionGate")
	_check(life.reachable(Vector2i(-27, -15)) and life.reachable(Vector2i(-33, -8)) and life.reachable(Vector2i(-19, -8)),
		"le camp se rejoint à pied depuis la ville")
	var objects: Node = town.get_node("Objects")
	_check(objects.get_node("Gardien").cell == Vector2i(-27, -16), "le gardien se tient sous l'arche")
	var board: Node = town.interactable_facing(Vector2i(-23, -12), Vector2i.UP)
	_check(board != null and board.name == "TableauExpeditions" and "Lagune" in "\n".join(board.lines),
		"le tableau des destinations se lit")
	_check(objects.get_node("Campeur").companion_node() != null, "le campeur a son Caninos")
	var flames: Array = gate.find_children("Flame*", "", false, false)
	_check(flames.size() == 3, "un feu de camp et deux torches (%d)" % flames.size())
	if flames.is_empty():
		return
	var mat: ShaderMaterial = (flames[0].mesh as QuadMesh).material
	var regions := {}
	for i in 30:
		gate._process(0.05)
		regions[mat.get_shader_parameter("region")] = true
		OS.delay_msec(50)
	_check(regions.size() >= 2, "les flammes s'animent")
	var walkable_camp := 0
	for y in range(-15, -6):
		for x in range(-35, -21):
			if town.is_walkable(Vector2i(x, y)):
				walkable_camp += 1
	_check(walkable_camp > 80, "une vraie clairière où circuler (%d cases)" % walkable_camp)
	# L'herbe du camp est celle de la ville, calée sur le monde (case (-22, -5), sous la barrière).
	var floor_tex: Texture2D = gate.get_node("Floor").get_surface_override_material(0).get_shader_parameter("albedo_tex")
	var floor_img := floor_tex.get_image()
	var grass_img: Image = load("res://assets/maps/accumula_town/Accumula Town_texture_0020.png").get_image()
	if floor_img == null or grass_img == null:
		print("  (herbe du camp non vérifiée sans rendu)")
	else:
		if grass_img.is_compressed():
			grass_img.decompress()
		var px := Vector2i(-22, -5) * 16 + Vector2i(5, 9)
		var local := px - (gate.ORIGIN as Vector2i) * 16
		_check(floor_img.get_pixelv(local).is_equal_approx(grass_img.get_pixel(posmod(px.x, 64), posmod(px.y, 64))),
			"l'herbe du camp est celle de la ville")


func _check_lighthouse(town: Node) -> void:
	var light: Node = town.get_node_or_null("Port/Buildings/Lighthouse/Light")
	_check(light != null, "le phare a son feu")
	if light == null:
		return
	var beams: Node3D = light.get_node("Beams")
	var before := beams.rotation.y
	await _frames(20)
	_check(not is_equal_approx(before, beams.rotation.y), "les faisceaux du phare tournent")
	var model: MeshInstance3D = light.get_parent()
	var painted := false
	for i in model.mesh.get_surface_count():
		if (model.mesh as ArrayMesh).surface_get_name(i) == "lhouse3":
			painted = true
	_check(not painted or DisplayServer.get_name() == "headless", "le faisceau immobile du modèle est retiré")


func town_walkable(life: Node, pos: Vector3) -> bool:
	var map: Node = life.get_parent()
	return life.reachable(_cell(pos)) and map.is_walkable(_cell(pos))


func _teleport(player: Node, cell: Vector2i) -> void:
	player.cell = cell
	player.position = player.current_map().cell_to_3d(cell)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _until(condition: Callable, timeout: float) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < end:
		await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  ok   ", label)
	else:
		_failed += 1
		print("  ÉCHEC ", label)


func _finish() -> void:
	print("\n%d réussis, %d échoués" % [_passed, _failed])
	DirAccess.remove_absolute(TEST_SAVE)
	root.get_node("Network").leave()
	quit(1 if _failed > 0 else 0)
