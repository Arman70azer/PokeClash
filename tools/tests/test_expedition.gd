extends SceneTree
## Tests des expéditions (logique seule) : génération des 7 zones (même graine, même
## zone ; tout reste atteignable ; dresseurs et herbes bien placés) et Pokémon sauvages
## (espèces de la zone, forme adaptée au niveau).
##
##   godot --headless --path . -s res://tools/tests/test_expedition.gd

const BIOMES := ["aquatique", "volcan", "foret", "jungle", "desert", "montagne", "cimetiere"]
## 101 et 15851 : la Lagune y bouclait sans fin (mare enfermée), et y perdait tous ses
## dresseurs (mare commencée sur une case déjà en eau).
const SEEDS := [1, 4242, 98765, 101, 15851]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_test_generation()
	_test_forms()
	_test_wild()
	# Les animations ont besoin de l'arbre de scène en marche : après la première image.
	_finish_with_step_effects.call_deferred()


func _finish_with_step_effects() -> void:
	_test_step_effects()
	_test_light()
	print("Tests des expéditions : %d réussis, %d ratés" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_generation() -> void:
	for id in BIOMES:
		var biome: ExpeditionBiome = load("res://data/expeditions/%s.tres" % id)
		_check(biome != null and not biome.props.is_empty() and not biome.trainers.is_empty(), "%s : zone chargée" % id)
		for seed in SEEDS:
			var a := ZoneGenerator.new().generate(biome, seed, Vector2i(600, 0))
			var b := ZoneGenerator.new().generate(biome, seed, Vector2i(600, 0))
			var label := "%s (graine %d)" % [id, seed]
			_check(a.walkable == b.walkable and a.props.size() == b.props.size() and a.trainers == b.trainers
				and a.encounter == b.encounter, "%s : même graine, même zone" % label)
			_check_layout(biome, a, label)
		# Le labyrinthe au hasard reste là pour une zone sans carte dessinée.
		_check_layout(biome, ZoneGenerator.new().generate_random(biome, SEEDS[0], Vector2i(600, 0)), "%s (au hasard)" % id, false)
		# Chaque carte dessinée, dans les deux sens.
		var maps := PrefabMaps.for_biome(biome.id)
		_check(not maps.is_empty(), "%s : des cartes dessinées" % id)
		for map: Dictionary in maps:
			for mirror in [false, true]:
				var rows := ZoneGenerator.prefab_rows(map, mirror)
				_check_rows(rows, "%s « %s »" % [id, map["name"]])
				var zone := ZoneGenerator.new().build_prefab(biome, rows, SEEDS[0], Vector2i(600, 0))
				_check_layout(biome, zone, "%s « %s »%s" % [id, map["name"], " (miroir)" if mirror else ""])
		var regions_ok := true
		for prop in biome.props:
			var image_size := (prop.sheet if prop.sheet != null else TileZone.TILESHEET).get_size()
			regions_ok = regions_ok and Rect2i(Vector2i.ZERO, Vector2i(image_size)).encloses(prop.region)
		_check(regions_ok, "%s : chaque décor est dans son image" % id)
		if id == "foret":
			var models := biome.props.filter(func(p: ExpeditionProp) -> bool: return p.mesh != null)
			_check(models.size() == biome.props.size() and biome.encounter_mesh != null and biome.sheet != null,
				"forêt : arbres, souches et hautes herbes en 3D, sol de Lostlorn Forest")
		if id == "aquatique":
			var lagoon := ZoneGenerator.new().generate(biome, SEEDS[0], Vector2i.ZERO)
			var on_islands := true
			for cell in lagoon.encounter:
				on_islands = on_islands and lagoon.rooms.has(cell)
			for entry in lagoon.props:
				on_islands = on_islands and lagoon.rooms.has(entry["cell"])
			var sea := true
			var under_props := {}
			for entry in lagoon.props:
				for dy in entry["prop"].footprint.y:
					for dx in entry["prop"].footprint.x:
						under_props[entry["cell"] + Vector2i(dx, dy)] = true
			for y in lagoon.size.y:
				for x in lagoon.size.x:
					var cell := Vector2i(x, y)
					var lane := y > lagoon.entry.y and (x == lagoon.exit_cells[0].x or x == lagoon.exit_cells[1].x)
					sea = sea and (lagoon.walkable.has(cell) or lane or lagoon.liquid.has(cell) or under_props.has(cell))
			_check(on_islands, "lagune : herbes et décors sur les îlots seulement")
			_check(sea and lagoon.props.all(func(e: Dictionary) -> bool: return e["prop"].mesh != null),
				"lagune : la mer entoure les passages, palmiers et rochers en 3D")
		if id == "montagne":
			_check(biome.cliffs.size() == 2 and not biome.cliffs[1].stretch_bands,
				"montagne : terrasses et sommets enneigés")
		if id == "cimetiere":
			var tombs := biome.props.filter(func(p: ExpeditionProp) -> bool:
				return p.mesh != null and p.mesh.resource_path.ends_with("celestial_tomb.obj"))
			_check(tombs.size() == 1 and biome.cliffs.size() == 1 and biome.props.all(
				func(p: ExpeditionProp) -> bool: return p.mesh != null), "cimetière : tombes de la Tour Céleste et murs à arcades, en 3D")
		var shapes := {}
		for seed in range(20):
			shapes[ZoneGenerator.new().generate(biome, seed, Vector2i.ZERO).walkable.hash()] = true
		_check(shapes.size() >= 2, "%s : d'autres graines donnent d'autres zones (%d)" % [id, shapes.size()])


## Vérifications d'une zone : entrée, place, tout atteignable, dresseurs, herbes, décors,
## murs pleins, sortie.
func _check_layout(biome: ExpeditionBiome, a: ZoneLayout, label: String, drawn := true) -> void:
	_check(a.walkable.has(a.entry), "%s : l'entrée est praticable" % label)
	_check(a.walkable.size() > 400, "%s : assez de place (%d cases)" % [label, a.walkable.size()])
	var blocked := {}
	for trainer in a.trainers:
		blocked[trainer["cell"]] = true
	_check(a.reachable(a.entry, blocked).size() == a.walkable.size() - blocked.size(),
		"%s : tout est atteignable, dresseurs compris" % label)
	_check(a.trainers.size() >= 3, "%s : au moins trois dresseurs" % label)
	var facing_ok := true
	for trainer in a.trainers:
		facing_ok = facing_ok and a.walkable.has(trainer["cell"] + trainer["facing"])
	_check(facing_ok, "%s : chaque dresseur regarde un passage" % label)
	var grass_ok := a.encounter.size() > 30
	for cell in a.encounter:
		grass_ok = grass_ok and a.walkable.has(cell)
	_check(grass_ok, "%s : hautes herbes praticables (%d cases)" % [label, a.encounter.size()])
	var props_ok := true
	for entry in a.props:
		var prop: ExpeditionProp = entry["prop"]
		for dy in prop.footprint.y:
			for dx in prop.footprint.x:
				props_ok = props_ok and not a.walkable.has(entry["cell"] + Vector2i(dx, dy))
	_check(props_ok, "%s : aucun décor sur une case praticable" % label)
	# Murs pleins : chaque case fermée porte un décor (ou du liquide), sauf le
	# chemin de sortie sous l'entrée.
	var covered := {}
	for entry in a.props:
		var prop: ExpeditionProp = entry["prop"]
		for dy in prop.footprint.y:
			for dx in prop.footprint.x:
				covered[entry["cell"] + Vector2i(dx, dy)] = true
	var holes := 0
	for y in a.size.y:
		for x in a.size.x:
			var cell := Vector2i(x, y)
			var exit_lane := y > a.entry.y and (x == a.exit_cells[0].x or x == a.exit_cells[1].x)
			if not a.walkable.has(cell) and not covered.has(cell) and not exit_lane \
					and not a.liquid.has(cell):
				holes += 1
	_check(holes == 0 or not biome.cliffs.is_empty(), "%s : pas de trou dans les murs (%d)" % [label, holes])
	_check(a.exit_cells.size() == 2 and a.walkable.has(a.exit_cells[0]) and a.walkable.has(a.exit_cells[1]),
		"%s : sortie praticable" % label)
	var safe := true
	for cell in a.encounter:
		safe = safe and (cell - a.entry).length() > ZoneGenerator.SAFE_RADIUS
	_check(safe, "%s : pas d'herbe autour de l'entrée" % label)
	var sight := true
	for trainer in a.trainers:
		sight = sight and a.walkable.has(trainer["cell"] + trainer["facing"] * 2)
	# (Au hasard, un décor isolé peut se poser devant un dresseur.)
	_check(sight or not drawn, "%s : chaque dresseur voit au moins deux cases" % label)


## Forme d'une carte dessinée : rangées de même largeur, une seule entrée sur la dernière
## rangée, des caractères connus, au moins trois dresseurs.
func _check_rows(rows: PackedStringArray, label: String) -> void:
	var width := rows[0].length()
	var entries := 0
	var trainers := 0
	var known := true
	for y in rows.size():
		known = known and rows[y].length() == width
		for c in rows[y]:
			known = known and c in "#.\"~=o+TE"
			entries += 1 if c == "E" else 0
			trainers += 1 if c == "T" else 0
	_check(known, "%s : rangées de même largeur, caractères connus" % label)
	_check(entries == 1 and rows[rows.size() - 1].contains("E"), "%s : une entrée, en bas" % label)
	_check(trainers >= 3, "%s : au moins trois dresseurs" % label)


## Un pas dans les rencontres s'anime : herbes de la forêt (et l'herbe devant les pieds),
## sable du désert ; les falaises du désert sont construites.
func _test_step_effects() -> void:
	var forest: ExpeditionBiome = load("res://data/expeditions/foret.tres")
	var zone := ExpeditionZone.new()
	zone.build(ZoneGenerator.new().generate(forest, 7, Vector2i(600, 0)))
	root.add_child(zone)
	var walker := Node3D.new()
	root.add_child(walker)
	var grass_cell: Vector2i = zone.layout.to_world(zone.layout.encounter.keys()[0])
	var before := zone.get_child_count()
	zone.on_step(walker, grass_cell)
	var front := zone.get_node_or_null("FrontGrass")
	_check(front != null, "forêt : l'herbe passe devant les pieds")
	_check(zone.get_child_count() >= before + 4, "forêt : des feuilles s'envolent")
	var bare: Vector2i = Vector2i.ZERO
	for cell in zone.layout.walkable:
		if not zone.layout.encounter.has(cell):
			bare = zone.layout.to_world(cell)
			break
	zone.on_step(walker, bare)
	_check(front != null and not front.visible, "forêt : hors de l'herbe, plus rien devant les pieds")
	var desert: ExpeditionBiome = load("res://data/expeditions/desert.tres")
	var dunes := ExpeditionZone.new()
	dunes.build(ZoneGenerator.new().generate(desert, 7, Vector2i(600, 0)))
	root.add_child(dunes)
	var cliffs := dunes.get_node_or_null("Cliffs") as MeshInstance3D
	_check(cliffs != null and cliffs.mesh.get_surface_count() >= 4, "désert : falaises construites")
	var dry: Vector2i = dunes.layout.to_world(dunes.layout.encounter.keys()[0])
	var count := dunes.get_child_count()
	dunes.on_step(walker, dry)
	_check(dunes.get_child_count() >= count + 5, "désert : les herbes sèches s'agitent et perdent des feuilles")
	# Chaque zone a ses hautes herbes en 3D, teintées hors de la forêt et de la lagune ;
	# il neige à la montagne.
	for id in BIOMES:
		var biome: ExpeditionBiome = load("res://data/expeditions/%s.tres" % id)
		_check(biome.encounter_mesh != null and biome.step_effect == &"grass", "%s : hautes herbes en 3D" % id)
		_check((biome.encounter_tint.a > 0.0) == not (id == "foret"), "%s : teinte des herbes" % id)
	var mountain: ExpeditionBiome = load("res://data/expeditions/montagne.tres")
	var peaks := ExpeditionZone.new()
	peaks.build(ZoneGenerator.new().generate(mountain, 7, Vector2i(600, 0)))
	root.add_child(peaks)
	var grass := peaks.get_node("Props/Grass") as MultiMeshInstance3D
	var mat := grass.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	_check(peaks.get_node_or_null("Snow") is CPUParticles3D, "montagne : la neige tombe")
	var floor_snow: Variant = ((peaks.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("snow_amount")
	_check(floor_snow != null and floor_snow > 0.0, "montagne : neige au sol")
	var forest_floor: Variant = ((zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("snow_amount")
	_check(forest_floor == null or forest_floor == 0.0, "forêt : pas de neige au sol")
	_check(mat != null and float(mat.get_shader_parameter("tint_amount")) > 0.0, "montagne : herbes givrées")
	var forest_mat := (zone.get_node("Props/Grass") as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
	var forest_tint: Variant = forest_mat.get_shader_parameter("tint_amount")
	_check(forest_tint == null or forest_tint == 0.0, "forêt : herbes non teintées")
	_check(zone.get_node_or_null("Snow") == null, "forêt : pas de neige")
	peaks.queue_free()
	# Volcan : lave animée au niveau du sol (jamais sous une falaise), qui éclaire les
	# alentours ; cendres ; fumerolles qui fument.
	var volcano: ExpeditionBiome = load("res://data/expeditions/volcan.tres")
	var crater := ExpeditionZone.new()
	crater.build(ZoneGenerator.new().build_prefab(volcano, ZoneGenerator.prefab_rows(PrefabMaps.for_biome(&"volcan")[1], false), 7, Vector2i(600, 0)))
	root.add_child(crater)
	var lava := crater.get_node_or_null("Lava") as MeshInstance3D
	_check(lava != null and lava.material_override is ShaderMaterial, "volcan : nappe de lave animée")
	_check(crater.get_node_or_null("Embers") is CPUParticles3D and crater.get_node_or_null("Ash") is CPUParticles3D,
		"volcan : braises et cendres")
	var floor_mat := (crater.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("lava_glow")) > 0.0, "volcan : la lave éclaire le sol")
	_check(crater.get_node("Props").find_children("Smoke", "CPUParticles3D", false, false).size() > 0 		or not crater.layout.props.any(func(e: Dictionary) -> bool: return e["prop"].effect == &"smoke"), "volcan : les fumerolles fument")
	var cliffs_mesh := crater.get_node_or_null("Cliffs") as MeshInstance3D
	# Chaque quadrilatère (6 sommets) horizontal en hauteur est un dessus de falaise : son
	# centre ne doit pas être sur la lave.
	var lava_under_cliff := false
	if cliffs_mesh != null:
		for k in cliffs_mesh.mesh.get_surface_count():
			var verts: PackedVector3Array = cliffs_mesh.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
			for q in range(0, verts.size(), 6):
				var flat := true
				var center := Vector3.ZERO
				for j in 6:
					flat = flat and is_equal_approx(verts[q + j].y, verts[q].y)
					center += verts[q + j] / 6.0
				var cell := crater.layout.to_local(Vector2i(floori(center.x / 16.0), floori(center.z / 16.0)))
				if flat and verts[q].y > 1.0 and crater.layout.liquid.has(cell):
					lava_under_cliff = true
	_check(not lava_under_cliff, "volcan : pas de falaise sur la lave")
	_check(crater.get_node_or_null("Water") == null, "volcan : pas d'eau animée sur la lave")
	_check(crater.get_node_or_null("Heat") is MeshInstance3D, "volcan : l'air brûlant ondule au-dessus de la lave")
	_check(crater.find_children("Plume", "CPUParticles3D", false, false).size() > 0, "volcan : panaches de fumée sur la lave")
	_check(float(floor_mat.get_shader_parameter("cloud_amount")) > 0.0, "volcan : ombres de fumée au sol")
	var volcano_fauna := crater.get_node_or_null("Fauna") as AmbientFauna
	_check(volcano_fauna != null and volcano_fauna.critter_count() > 0, "volcan : faune d'ambiance")
	if volcano_fauna != null:
		for i in 20:
			volcano_fauna._process(0.5)
	var ash_walker := Node3D.new()
	root.add_child(ash_walker)
	var near_lava := Vector2i(-1, -1)
	for cell: Vector2i in crater.layout.walkable:
		if not crater.layout.encounter.has(cell) and not crater.layout.is_exit_lane(cell) 				and ZoneGenerator.DIRS.any(func(d: Vector2i) -> bool: return crater.layout.liquid.has(cell + d)):
			near_lava = cell
			break
	crater.on_step(ash_walker, crater.layout.to_world(near_lava), 0.0)
	var ash_prints := crater.find_children("Footprint", "MeshInstance3D", false, false)
	_check(ash_prints.size() == 1, "volcan : traces de pas dans la cendre")
	ash_walker.queue_free()
	crater.queue_free()
	# Eau animée : ressac sur la mer de la lagune (pontons jamais recouverts), marée dans
	# les mares de la jungle.
	for entry in [["aquatique", 1], ["jungle", 0]]:
		var water_biome: ExpeditionBiome = load("res://data/expeditions/%s.tres" % entry[0])
		var wet := ExpeditionZone.new()
		wet.build(ZoneGenerator.new().build_prefab(water_biome, ZoneGenerator.prefab_rows(PrefabMaps.for_biome(StringName(entry[0]))[0], false), 7, Vector2i(600, 0)))
		root.add_child(wet)
		var water := wet.get_node_or_null("Water") as MeshInstance3D
		var water_mat := water.material_override as ShaderMaterial if water != null else null
		_check(water_mat != null and int(water_mat.get_shader_parameter("kind")) == entry[1], "%s : eau animée" % entry[0])
		_check(water_mat != null and water_mat.get_shader_parameter("deep_tex") != null, "%s : l'eau reprend la tuile d'eau" % entry[0])
		if entry[0] == "aquatique":
			_check(not wet.layout.docks.is_empty() and wet.layout.docks.keys().all(func(c: Vector2i) -> bool: return not wet.layout.liquid.has(c)),
				"lagune : pontons connus, hors de l'eau")
			_check_lagoon_life(wet)
		wet.queue_free()
	_check(zone.get_node_or_null("Water") == null, "forêt : pas d'eau animée")
	_check_forest_life(zone)
	for node in [zone, dunes, walker]:
		node.queue_free()


## Lagune : brise (palmiers et herbes qui plient, herbes toujours teintées), ombres de
## nuages, faune d'ambiance, traces de pas dans le sable mais pas sur les pontons.
func _check_lagoon_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var grass := (zone.get_node("Props/Grass") as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
	_check(float(grass.get_shader_parameter("wind_strength")) > 0.0, "lagune : les herbes ondulent au vent")
	_check(grass.get_shader_parameter("tint_color") != null and float(grass.get_shader_parameter("tint_amount")) > 0.0,
		"lagune : les herbes au vent gardent leur teinte")
	var palm_sways := false
	for node in zone.get_node("Props").get_children():
		if node is MultiMeshInstance3D and node.name != "Grass":
			var mat := (node as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
			palm_sways = palm_sways or (mat != null and float(mat.get_shader_parameter("wind_strength")) > 0.0)
	_check(palm_sways, "lagune : les palmiers plient au vent")
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("cloud_amount")) > 0.0, "lagune : ombres de nuages au sol")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() >= 6, "lagune : faune d'ambiance")
	if fauna != null:
		fauna._process(5.0)
		fauna._process(5.0)
	# Traces : sur une case de sable libre, pas sur un ponton.
	var walker := Node3D.new()
	root.add_child(walker)
	var sand := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.docks.has(cell) and not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			sand = cell
			break
	var before := zone.find_children("Footprint", "MeshInstance3D", false, false).size()
	zone.on_step(walker, layout.to_world(layout.docks.keys()[0]), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == before, "lagune : pas de traces sur les pontons")
	zone.on_step(walker, layout.to_world(sand), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == before + 1, "lagune : traces de pas dans le sable")
	walker.queue_free()


## Forêt : vent dans les arbres et les herbes, ombre du feuillage au pied des arbres,
## faune (Roucool, Chenipan, Aspicot, papillons), feuilles qui tombent, traces de pas.
func _check_forest_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var grass := (zone.get_node("Props/Grass") as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
	_check(float(grass.get_shader_parameter("wind_strength")) > 0.0, "forêt : les herbes ondulent au vent")
	var trees_sway := false
	for node in zone.get_node("Props").get_children():
		if node is MultiMeshInstance3D and node.name != "Grass":
			var mat := (node as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
			trees_sway = trees_sway or (mat != null and float(mat.get_shader_parameter("wind_strength")) > 0.0)
	_check(trees_sway, "forêt : les arbres plient au vent")
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	for entry in [["sol", floor_mat], ["herbes", grass]]:
		var mat: ShaderMaterial = entry[1]
		_check(float(mat.get_shader_parameter("canopy_amount")) > 0.0 and mat.get_shader_parameter("canopy_mask") != null,
			"forêt : ombre du feuillage sur les %s" % entry[0])
	var mask := (floor_mat.get_shader_parameter("canopy_mask") as Texture2D).get_image()
	var open_cell := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if ZoneGenerator.DIRS.all(func(d: Vector2i) -> bool: return layout.walkable.has(cell + d * 4)):
			open_cell = cell
			break
	_check(open_cell.x >= 0 and mask.get_pixelv(open_cell).r == 0.0, "forêt : plein soleil au milieu des clairières")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() == layout.biome.fauna.size(), "forêt : faune d'ambiance au complet")
	if fauna == null:
		return
	_check(not fauna._trees.is_empty(), "forêt : arbres en lisière d'où descendent les chenilles et tombent les feuilles")
	var bugs := fauna._critters.filter(func(c: AmbientFauna.Critter) -> bool: return c.kind in [&"caterpie", &"weedle"])
	_check(bugs.size() == 2, "forêt : Chenipan et Aspicot")
	for c: AmbientFauna.Critter in fauna._critters:
		c.timer = 0.0
	# Plus de cachette libre : les chenilles descendent des arbres au bout de leur fil.
	for hole in fauna._hideouts:
		fauna._busy[hole] = true
	for i in 10:
		fauna._process(0.1)
	_check(bugs.all(func(c: AmbientFauna.Critter) -> bool: return c.state == &"thread_down" and c.thread.visible and c.sprite.visible),
		"forêt : les chenilles descendent au bout d'un fil de soie")
	_check(bugs[0].spot != bugs[1].spot, "forêt : une cachette par chenille")
	_check(fauna._leaves > 0, "forêt : des feuilles tombent des arbres")
	for i in 120:
		fauna._process(0.1)
	_check(fauna._critters.any(func(c: AmbientFauna.Critter) -> bool: return c.kind == &"pidgey" and c.state == &"fly"),
		"forêt : un Roucool traverse le ciel")
	_check(fauna._leaves <= AmbientFauna.MAX_LEAVES, "forêt : nombre de feuilles borné")
	if not fauna._hideouts.is_empty():
		fauna._busy.clear()
		for c: AmbientFauna.Critter in bugs:
			fauna._hide(c)
			c.timer = 0.0
		for t in fauna._trees:
			fauna._busy[t] = true
		fauna._process(0.1)
		_check(bugs.any(func(c: AmbientFauna.Critter) -> bool: return c.state == &"peek_up"), "forêt : une chenille sort de la souche creuse")
	# Traces d'herbe foulée hors des hautes herbes.
	var walker := Node3D.new()
	root.add_child(walker)
	var bare := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			bare = cell
			break
	var before := zone.find_children("Footprint", "MeshInstance3D", false, false).size()
	zone.on_step(walker, layout.to_world(bare), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == before + 1, "forêt : traces de pas dans l'herbe")
	walker.queue_free()


## Lumière : rayons de soleil dans les clairières de la forêt, brume au cimetière, halo
## de la lave ; rien de tout cela ailleurs.
func _test_light() -> void:
	for id in BIOMES:
		var biome: ExpeditionBiome = load("res://data/expeditions/%s.tres" % id)
		var zone := ExpeditionZone.new()
		zone.build(ZoneGenerator.new().build_prefab(biome, ZoneGenerator.prefab_rows(PrefabMaps.for_biome(StringName(id))[0], false), 5, Vector2i(600, 0)))
		var rays := zone.find_children("SunRay*", "MeshInstance3D", false, false)
		var pools := zone.find_children("SunPool*", "MeshInstance3D", false, false)
		var mist := zone.find_children("Mist*", "MeshInstance3D", false, false)
		var halo := zone.get_node_or_null("LavaHalo")
		if biome.sun_rays > 0:
			_check(rays.size() >= 2 and rays.size() <= biome.sun_rays and pools.size() == rays.size(),
				"%s : rayons de soleil et leurs taches au sol (%d)" % [id, rays.size()])
			var ok := true
			var distance := zone._tree_distance()
			for ray: Node3D in rays:
				var cell := zone.layout.to_local(Vector2i(floori(ray.position.x / 16.0), floori(ray.position.z / 16.0)))
				var d: int = distance.get(cell, 99)
				ok = ok and zone.layout.walkable.has(cell) and d >= ExpeditionZone.SUN_RAY_DISTANCE.x and d <= ExpeditionZone.SUN_RAY_DISTANCE.y
			_check(ok, "%s : les rayons tombent dans les clairières, près des arbres" % id)
		else:
			_check(rays.is_empty() and pools.is_empty(), "%s : pas de rayons de soleil" % id)
		var misty := biome.mist > 0.0 or biome.mist_pools > 0.0
		_check(mist.size() == (ExpeditionZone.MIST_LAYERS.size() if misty else 0), "%s : brume" % id)
		_check((biome.sun_rays > 0) == (id in ["foret", "jungle"]) and misty == (id in ["cimetiere", "jungle", "montagne"]),
			"%s : rayons de soleil en forêt et dans la jungle, brume au cimetière, dans la jungle et en montagne" % id)
		if id == "jungle":
			_check_jungle_life(zone)
		_check((halo != null) == (id == "volcan"), "%s : halo de lave" % id)
		var desert: bool = id == "desert"
		_check((zone.get_node_or_null("DesertAir") != null) == desert and (zone.get_node_or_null("HeatHaze") != null) == desert,
			"%s : vent de sable et mirages seulement au désert" % id)
		if desert:
			_check_desert_life(zone)
		_check((zone.get_node_or_null("SnowWind") != null) == (id == "montagne"), "%s : bouffées de vent glacé seulement en montagne" % id)
		if id == "montagne":
			_check_mountain_life(zone)
		if id == "cimetiere":
			_check_cemetery_life(zone)
		zone.free()


## Jungle : décors (sprites) qui plient au vent, ombre du feuillage, brume plus épaisse
## sur les mares, faune (Ptitard, Papilusion, libellules, Noeunoeuf), gouttes dans les
## mares, traces dans la boue.
func _check_jungle_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var sprites_sway := false
	for node in zone.get_node("Props").get_children():
		if node is MeshInstance3D and (node as MeshInstance3D).mesh is QuadMesh:
			var mat := ((node as MeshInstance3D).mesh as QuadMesh).material as ShaderMaterial
			sprites_sway = sprites_sway or float(mat.get_shader_parameter("wind_strength")) > 0.0
	_check(sprites_sway, "jungle : palmiers et fougères plient au vent")
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("canopy_amount")) > 0.0, "jungle : ombre du feuillage")
	var mist := zone.find_children("Mist*", "MeshInstance3D", false, false)
	var mist_mat := (mist[0] as MeshInstance3D).material_override as ShaderMaterial if not mist.is_empty() else null
	_check(mist_mat != null and float(mist_mat.get_shader_parameter("pool_boost")) > 0.0 and mist_mat.get_shader_parameter("pool_mask") != null,
		"jungle : la brume s'épaissit sur les mares")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() == layout.biome.fauna.size(), "jungle : faune d'ambiance au complet")
	if fauna == null:
		return
	_check(not fauna._perches.is_empty(), "jungle : buissons d'où dépassent les Noeunoeuf")
	for c: AmbientFauna.Critter in fauna._critters:
		c.timer = 0.0
	for i in 30:
		fauna._process(0.1)
	var states := {}
	for c: AmbientFauna.Critter in fauna._critters:
		states[c.kind] = states.get(c.kind, []) + [c.state]
	_check(states[&"poliwag"].all(func(s: StringName) -> bool: return s in [&"swim", &"surface"]), "jungle : les Ptitard nagent")
	_check(states[&"exeggcute"].all(func(s: StringName) -> bool: return s in [&"rise", &"stay"]), "jungle : les Noeunoeuf dépassent des buissons")
	var eggs := fauna._critters.filter(func(c: AmbientFauna.Critter) -> bool: return c.kind == &"exeggcute")
	_check(eggs[0].spot != eggs[1].spot, "jungle : un buisson par Noeunoeuf")
	var over_water := true
	for c: AmbientFauna.Critter in fauna._critters:
		if c.kind == &"poliwag":
			var cell := layout.to_local(Vector2i(floori(c.root.position.x / 16.0), floori(c.root.position.z / 16.0)))
			over_water = over_water and layout.liquid.has(cell)
	_check(over_water, "jungle : les Ptitard restent dans l'eau")
	_check(fauna.find_children("Drip*", "Sprite3D", false, false).size() > 0, "jungle : des gouttes tombent dans les mares")
	if not zone.is_inside_tree():
		root.add_child(zone)
	var walker := Node3D.new()
	root.add_child(walker)
	var mud := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			mud = cell
			break
	zone.on_step(walker, layout.to_world(mud), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == 1, "jungle : traces de pas dans la boue")
	walker.free()


## Désert : ombres portées des plateaux (sol et herbes), faune (Rapasdepic, Taupiqueur sur
## les plateaux, Sabelette dans le sable, boules d'herbe qui roulent), traces dans le sable.
func _check_desert_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("cast_amount")) > 0.0 and floor_mat.get_shader_parameter("cast_mask") != null,
		"désert : les plateaux projettent leur ombre sur le sable")
	_check(not zone.cliff_heights().is_empty(), "désert : hauteur des plateaux")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() == layout.biome.fauna.size(), "désert : faune d'ambiance au complet")
	if fauna == null:
		return
	_check(not fauna._tops.is_empty(), "désert : dessus de plateaux où creusent les Taupiqueur")
	for c: AmbientFauna.Critter in fauna._critters:
		c.timer = 0.0
	for i in 5:
		fauna._process(0.1)
	var states := {}
	for c: AmbientFauna.Critter in fauna._critters:
		states[c.kind] = states.get(c.kind, []) + [c.state]
	_check(states[&"diglett"].all(func(s: StringName) -> bool: return s in [&"rise", &"stay"]), "désert : les Taupiqueur sortent de leurs trous")
	_check(states[&"sandshrew"].all(func(s: StringName) -> bool: return s in [&"rise", &"stay"]), "désert : les Sabelette sortent du sable")
	_check(states[&"tumbleweed"].all(func(s: StringName) -> bool: return s in [&"roll", &"rest"]), "désert : les boules d'herbe roulent")
	var on_tops := true
	var spots := {}
	var on_sand := true
	var high := true
	for c: AmbientFauna.Critter in fauna._critters:
		var cell := layout.to_local(Vector2i(floori(c.root.position.x / 16.0), floori(c.root.position.z / 16.0)))
		match c.kind:
			&"diglett":
				on_tops = on_tops and zone.cliff_heights().has(cell) and c.root.position.y > zone.ground_height + 8.0
				spots[c.spot] = true
			&"sandshrew", &"tumbleweed":
				on_sand = on_sand and layout.walkable.has(cell)
			&"fearow":
				high = high and c.altitude > 50.0
	_check(on_tops, "désert : les Taupiqueur sont sur les plateaux, hors d'atteinte")
	_check(spots.size() == states[&"diglett"].size(), "désert : un trou par Taupiqueur")
	_check(on_sand, "désert : Sabelette et boules d'herbe sur le sable")
	_check(high, "désert : les Rapasdepic tournent très haut")
	if not zone.is_inside_tree():
		root.add_child(zone)
	var walker := Node3D.new()
	root.add_child(walker)
	var sand := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			sand = cell
			break
	zone.on_step(walker, layout.to_world(sand), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == 1, "désert : traces de pas dans le sable")
	walker.free()


## Montagne : ombres des terrasses, neige qui scintille, faune de type Glace (Cadoizo très
## haut, Obalie sur les terrasses, Sorbébé devant les fissures des parois), chutes du haut
## des falaises, traces dans la neige.
func _check_mountain_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("cast_amount")) > 0.0, "montagne : les terrasses projettent leur ombre")
	_check(float(floor_mat.get_shader_parameter("snow_sparkle")) > 0.0, "montagne : la neige scintille")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() == layout.biome.fauna.size(), "montagne : faune d'ambiance au complet")
	if fauna == null:
		return
	_check(not fauna._crevices.is_empty() and fauna.find_children("Crevice*", "Sprite3D", false, false).size() == fauna._crevices.size(),
		"montagne : fissures dans les hautes parois")
	_check(not fauna._rims.is_empty(), "montagne : bords de falaise d'où tombent cailloux et neige")
	for c: AmbientFauna.Critter in fauna._critters:
		c.timer = 0.0
	for i in 5:
		fauna._process(0.1)
	var ok_spheal := true
	var ok_vanillite := true
	var high := true
	for c: AmbientFauna.Critter in fauna._critters:
		match c.kind:
			&"spheal":
				ok_spheal = ok_spheal and c.state in [&"sit", &"roll"] and fauna._top_cells.has(c.spot) \
					and c.root.position.y > zone.ground_height + 8.0
			&"vanillite":
				# En train d'apparaître en fondu : ni plein ni effacé.
				var fade := float(c.material.get_shader_parameter("fade_amount"))
				ok_vanillite = ok_vanillite and c.state == &"out" and c.altitude > 16.0 and fade > 0.0 and fade < 1.0
			&"delibird":
				high = high and c.altitude > 50.0
	_check(ok_spheal, "montagne : les Obalie sont sur les terrasses, hors d'atteinte")
	_check(ok_vanillite, "montagne : les Sorbébé sortent des fissures, au-dessus des têtes")
	_check(high, "montagne : les Cadoizo tournent très haut")
	if not zone.is_inside_tree():
		root.add_child(zone)
	var walker := Node3D.new()
	root.add_child(walker)
	var snow := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			snow = cell
			break
	zone.on_step(walker, layout.to_world(snow), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == 1, "montagne : traces de pas dans la neige")
	walker.free()


## Cimetière : bougies (halo au sol), toiles d'araignée, ombres des murs, brume
## qui respire, faune Spectre (Fantominus le long des murs, Feuforêve au-dessus des tombes,
## Nosferapti, feux follets), pas de fissures (réservées à la montagne), traces de pas.
func _check_cemetery_life(zone: ExpeditionZone) -> void:
	var layout := zone.layout
	var floor_mat := (zone.get_node("Floor") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("cast_amount")) > 0.0, "cimetière : les grands murs projettent leur ombre")
	var mist := zone.find_children("Mist*", "MeshInstance3D", false, false)
	_check(not mist.is_empty() and float(((mist[0] as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("breathe")) > 0.0,
		"cimetière : la brume respire")
	var fauna := zone.get_node_or_null("Fauna") as AmbientFauna
	_check(fauna != null and fauna.critter_count() == layout.biome.fauna.size(), "cimetière : faune d'ambiance au complet")
	if fauna == null:
		return
	var candles := fauna.find_children("Candle", "Sprite3D", false, false).size() + fauna.find_children("Candle?*", "Sprite3D", false, false).size()
	var glows := fauna.find_children("CandleGlow*", "MeshInstance3D", false, false).size()
	_check(candles > 0 and glows == fauna._candles.size() and glows > 0, "cimetière : des bougies et leur halo devant des tombes (%d)" % glows)
	_check(fauna.find_children("Offering*", "Sprite3D", false, false).is_empty(), "cimetière : rien devant les tombes, à part les bougies")
	_check(fauna.find_children("Cobweb*", "Sprite3D", false, false).size() > 0, "cimetière : toiles d'araignée au bout des murs")
	_check(fauna._crevices.is_empty() and fauna.find_children("Crevice*", "Sprite3D", false, false).is_empty(),
		"cimetière : pas de fissures de montagne dans les murs")
	for c: AmbientFauna.Critter in fauna._critters:
		c.timer = 0.0
	for i in 5:
		fauna._process(0.1)
	var states := {}
	for c: AmbientFauna.Critter in fauna._critters:
		states[c.kind] = states.get(c.kind, []) + [c.state]
	_check(states[&"gastly"].all(func(s: StringName) -> bool: return s == &"drift"), "cimetière : les Fantominus traversent les murs")
	_check(states[&"misdreavus"].all(func(s: StringName) -> bool: return s in [&"in", &"stay"]), "cimetière : les Feuforêve apparaissent au-dessus des tombes")
	_check(states[&"wisp"].all(func(s: StringName) -> bool: return s in [&"drift", &"hidden"]) and states[&"wisp"].has(&"drift"),
		"cimetière : des feux follets dérivent")
	var faded := true
	var open := true
	for c: AmbientFauna.Critter in fauna._critters:
		if c.kind in [&"gastly", &"misdreavus"]:
			var fade := float(c.material.get_shader_parameter("fade_amount"))
			faded = faded and fade > 0.0 and fade < 1.0
		if c.kind == &"wisp" and c.state == &"drift":
			open = open and fauna._free_at(c.root.position)
	_check(faded, "cimetière : les spectres apparaissent en fondu")
	_check(open, "cimetière : les feux follets restent visibles (cases libres, pas derrière un mur)")
	if not zone.is_inside_tree():
		root.add_child(zone)
	var walker := Node3D.new()
	root.add_child(walker)
	var tile := Vector2i(-1, -1)
	for cell: Vector2i in layout.walkable:
		if not layout.encounter.has(cell) and not layout.is_exit_lane(cell):
			tile = cell
			break
	zone.on_step(walker, layout.to_world(tile), 0.0)
	_check(zone.find_children("Footprint", "MeshInstance3D", false, false).size() == 1, "cimetière : traces de pas sur le dallage")
	walker.free()


func _test_forms() -> void:
	var bulbasaur := PokemonSpecies.find(&"bulbasaur")
	var venusaur := PokemonSpecies.find(&"venusaur")
	_check_eq(WildPokemon.form_at_level(bulbasaur, 10).id, &"bulbasaur", "Bulbizarre niveau 10 : Bulbizarre")
	_check_eq(WildPokemon.form_at_level(bulbasaur, 20).id, &"ivysaur", "Bulbizarre niveau 20 : Herbizarre")
	_check_eq(WildPokemon.form_at_level(bulbasaur, 40).id, &"venusaur", "Bulbizarre niveau 40 : Florizarre")
	_check_eq(WildPokemon.form_at_level(venusaur, 8).id, &"bulbasaur", "Florizarre niveau 8 : Bulbizarre")
	_check_eq(WildPokemon.form_at_level(venusaur, 20).id, &"ivysaur", "Florizarre niveau 20 : Herbizarre")
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"magikarp"), 19).id, &"magikarp", "Magicarpe niveau 19")
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"magikarp"), 20).id, &"gyarados", "Magicarpe niveau 20 : Léviator")
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"pikachu"), 40).id, &"raichu", "Pikachu niveau 40 : Raichu (pierre)")
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"zubat"), 40).id, &"crobat", "Nosferapti niveau 40 : Nostenfer (bonheur)")


func _test_wild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id in BIOMES:
		var biome: ExpeditionBiome = load("res://data/expeditions/%s.tres" % id)
		_check(not biome.types.is_empty(), "%s : des types de zone" % id)
		var ids := WildPokemon.zone_species(biome)
		var pool := WildPokemon.species_for(biome)
		_check(not pool.is_empty(), "%s : des espèces" % id)
		var clean := true
		for species in ids:
			clean = clean and not species in WildPokemon.LEGENDARY and not species in biome.excluded_species \
				and PokemonSpecies.find(species).dex_number <= WildPokemon.MAX_DEX
		_check(clean, "%s : ni légendaire, ni espèce exclue, générations 1 à 5" % id)
		var roots := {}
		for species in pool:
			roots[_root(species)] = roots.get(_root(species), 0) + 1
		_check(roots.values().all(func(n: int) -> bool: return n == 1), "%s : une seule entrée par famille" % id)
		var extras := true
		for extra in biome.extra_species:
			extras = extras and ids.has(extra)
		_check(extras, "%s : les espèces ajoutées pour leur lore y sont" % id)
		var ok := true
		for i in 30:
			var level := rng.randi_range(3, 60)
			var pokemon := WildPokemon.create(biome, level, rng)
			ok = ok and pokemon != null and ids.has(pokemon.species.id) and pokemon.level == level \
				and pokemon.validate().is_empty()
		_check(ok, "%s : Pokémon sauvages de la zone, du bon niveau" % id)
		var forms := {}
		var one_form := true
		for i in 300:
			var pokemon := WildPokemon.create(biome, rng.randi_range(13, 17), rng, 16)
			var root := _root(pokemon.species)
			one_form = one_form and forms.get(root, pokemon.species.id) == pokemon.species.id
			forms[root] = pokemon.species.id
		_check(one_form, "%s : une seule forme par famille dans une expédition" % id)
	var volcano: ExpeditionBiome = load("res://data/expeditions/volcan.tres")
	_check(WildPokemon.species_for(volcano).any(func(s: PokemonSpecies) -> bool: return s.id == &"charmander"), "Salamèche représente sa famille au volcan")
	_check(not WildPokemon.species_for(volcano).any(func(s: PokemonSpecies) -> bool: return s.id in [&"charmeleon", &"charizard"]), "ni Reptincel ni Dracaufeu en entrée à part")
	var desert: ExpeditionBiome = load("res://data/expeditions/desert.tres")
	_check(WildPokemon.zone_species(desert).has(&"cacturne"), "Cacturne au désert")
	var forest_ids := WildPokemon.zone_species(load("res://data/expeditions/foret.tres"))
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"eevee"), 40, forest_ids).id, &"leafeon", "Évoli niveau 40 en forêt : Phyllali")
	_check_eq(WildPokemon.final_stat_total(PokemonSpecies.find(&"bulbasaur")), 525, "Bulbizarre : stats de Florizarre (525)")
	_check_eq(WildPokemon.final_stat_total(PokemonSpecies.find(&"magikarp")), 540, "Magicarpe : stats de Léviator (540)")
	_check_eq(WildPokemon.final_stat_total(PokemonSpecies.find(&"eevee")), 525, "Évoli : la plus forte de ses évolutions (525)")
	_check(WildPokemon.spawn_weight(PokemonSpecies.find(&"rattata")) > WildPokemon.spawn_weight(PokemonSpecies.find(&"magikarp")), "Rattata plus fréquent que Magicarpe")
	_check(WildPokemon.spawn_weight(PokemonSpecies.find(&"larvitar")) * 4.0 < WildPokemon.spawn_weight(PokemonSpecies.find(&"caterpie")), "Embrylex (Tyranocif 600) bien plus rare que Chenipan (Papilusion 395)")
	var lagoon_ids := WildPokemon.zone_species(load("res://data/expeditions/aquatique.tres"))
	_check_eq(WildPokemon.form_at_level(PokemonSpecies.find(&"marill"), 5, lagoon_ids).id, &"marill", "Marill niveau 5 à la lagune : pas d'Azurill")


func _root(species: PokemonSpecies) -> StringName:
	var root := species
	while not String(root.evolves_from).is_empty():
		var previous := PokemonSpecies.find(root.evolves_from)
		if previous == null or previous.dex_number > WildPokemon.MAX_DEX:
			break
		root = previous
	return root.id


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("  ÉCHEC : ", label)


func _check_eq(actual: Variant, expected: Variant, label: String) -> void:
	_check(actual == expected, "%s (obtenu %s, attendu %s)" % [label, actual, expected])
