extends SceneTree
## Tests automatiques de la logique de combat (aucun affichage).
##
## Usage, depuis le dossier du projet :
##   godot --headless --path . -s res://tools/tests/test_battle.gd
## Affiche chaque test raté et un bilan ; code de sortie 1 si un test échoue.

const CHARMANDER := preload("res://data/pokemon/charmander.tres")
const BULBASAUR := preload("res://data/pokemon/bulbasaur.tres")
const EMBER := preload("res://data/moves/ember.tres")
const SCRATCH := preload("res://data/moves/scratch.tres")
const GROWL := preload("res://data/moves/growl.tres")
const TACKLE := preload("res://data/moves/tackle.tres")
const LEECH_SEED := preload("res://data/moves/leech_seed.tres")
const POTION := preload("res://data/items/potion.tres")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_test_data_is_valid()
	_test_type_chart()
	_test_stat_formula()
	_test_damage()
	_test_stages_and_accuracy()
	_test_statuses()
	_test_leech_seed()
	_test_turn_order()
	_test_victory_and_defeat()
	_test_replacement()
	_test_run()
	_test_items()
	_test_struggle()
	_test_network_round_trip()
	_test_experience()
	_test_evolution()
	_test_move_choice()
	_test_happiness()
	_test_other_evolutions()
	_test_capture()
	_test_double_battle()
	_test_targeting()
	_test_double_replacement()
	_test_coop_mode()
	_test_hand_over()
	_test_raid_mode()
	_test_pvp_mode()
	_test_solo_modes()
	_test_battle_text_views()
	_test_battle_sprites()
	print("Tests de combat : %d réussis, %d ratés" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## Sprites de combat animés (Noir et Blanc) : une planche par espèce, deux animations,
## des images toujours dans la planche, les mêmes pieds pour toutes les images.
func _test_battle_sprites() -> void:
	var missing: Array[String] = []
	var bad_frames: Array[String] = []
	for file in DirAccess.get_files_at("res://data/pokemon"):
		if not file.ends_with(".tres"):
			continue
		var species: PokemonSpecies = load("res://data/pokemon/" + file)
		for back in [false, true]:
			if not BattleSprites.is_animated(species, back):
				missing.append("%s (%s)" % [file, "dos" if back else "face"])
				continue
			var steps := species.animation(back)
			var total := 0
			for i in range(1, steps.size(), 2):
				total += steps[i]
			var size := species.frame_region(back, 0).size
			for time in [0.0, total / 2000.0, total / 1000.0 + 0.05, 1234.5]:
				var frame := BattleSprites.animation_frame(species, back, time)
				var texture := BattleSprites.pokemon(species, back, frame)
				if texture == null or Vector2i(texture.get_size()) != size:
					bad_frames.append("%s %s t=%s" % [file, "dos" if back else "face", time])
	check(missing.is_empty(), "chaque espèce a une animation de face et de dos : %s" % [missing])
	check(bad_frames.is_empty(), "les images des animations sont dans la planche, toutes de la même taille : %s" % [bad_frames])
	# Début de l'animation, et retour au début après une boucle.
	var steps := BULBASAUR.animation(false)
	var loop := 0
	for i in range(1, steps.size(), 2):
		loop += steps[i]
	check_eq(BattleSprites.animation_frame(BULBASAUR, false, 0.0), steps[0], "Bulbizarre : l'animation commence par sa première image")
	check_eq(BattleSprites.animation_frame(BULBASAUR, false, steps[1] / 1000.0 + 0.001), steps[2], "Bulbizarre : puis passe à la deuxième")
	check_eq(BattleSprites.animation_frame(BULBASAUR, false, loop / 1000.0 + 0.001), steps[0], "Bulbizarre : l'animation boucle")
	# Pieds : milieu du bas de la case.
	var region := BULBASAUR.frame_region(true, 0)
	check_eq(BattleSprites.feet(BULBASAUR, true), Vector2(region.size.x / 2.0, region.size.y), "pieds au milieu du bas de la case")
	# Planche sur plusieurs lignes (Fulguris : beaucoup d'images).
	var thundurus: PokemonSpecies = load("res://data/pokemon/thundurus.tres")
	check(thundurus.animation_columns > 0, "Fulguris : planche rangée sur plusieurs lignes")
	var next_line := thundurus.frame_region(false, thundurus.animation_columns)
	check_eq(next_line.position, Vector2i(0, thundurus.front_region.size.y), "Fulguris : l'image d'après la dernière colonne passe à la ligne")
	check(thundurus.battle_sheet.get_width() <= 16384 and thundurus.battle_sheet.get_height() <= 16384, "Fulguris : planche sous la taille maximale d'une texture")


# --- Outils --------------------------------------------------------------------------

func check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("ÉCHEC : ", label)


func check_eq(actual: Variant, expected: Variant, label: String) -> void:
	check(actual == expected, "%s (obtenu %s, attendu %s)" % [label, actual, expected])


func mon(species: PokemonSpecies, level: int, moves: Array = []) -> PokemonInstance:
	var p := PokemonInstance.create(species, level)
	if not moves.is_empty():
		var typed: Array[MoveData] = []
		for m in moves:
			typed.append(m)
		p.moves = typed
		p.restore()
	return p


## Combat joueur (camp 0, humain) contre IA aléatoire (camp 1), tirage fixe.
func battle(mine: Array, theirs: Array, seed := 1) -> BattleEngine:
	var engine := BattleEngine.new(null, seed)
	var a: Array[PokemonInstance] = []
	a.assign(mine)
	var b: Array[PokemonInstance] = []
	b.assign(theirs)
	engine.add_side("Joueur", a, true)
	engine.add_side("Adversaire", b, false, BattleAI.create(&"random"))
	engine.start()
	engine.take_events()
	return engine


func events_of(events: Array, type: StringName) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func move_action(index: int) -> MoveAction:
	var a := MoveAction.new(index)
	a.side = 0
	return a


# --- Tests -----------------------------------------------------------------------------

func _test_data_is_valid() -> void:
	check(CHARMANDER.validate().is_empty(), "données de Salamèche valides : %s" % CHARMANDER.validate())
	check(BULBASAUR.validate().is_empty(), "données de Bulbizarre valides : %s" % BULBASAUR.validate())
	for path in ["scratch", "tackle", "growl", "ember", "leech_seed", "vine_whip", "smokescreen", "struggle"]:
		var move: MoveData = load("res://data/moves/%s.tres" % path)
		check(move != null and move.validate().is_empty(), "attaque %s valide" % path)
	# Toutes les espèces importées de PokeAPI (n°1 à 649).
	var species_count := 0
	var invalid: Array[String] = []
	for file in DirAccess.get_files_at("res://data/pokemon"):
		if not file.ends_with(".tres"):
			continue
		var species: PokemonSpecies = load("res://data/pokemon/" + file)
		species_count += 1
		if not species.validate().is_empty() or species.abilities.is_empty() or species.icon_sheet == null:
			invalid.append(file)
	check_eq(species_count, 649, "649 espèces dans data/pokemon")
	check(invalid.is_empty(), "toutes les espèces sont valides, sprites compris : %s" % [invalid])
	var lyra: TrainerData = load("res://data/trainers/lyra.tres")
	check(lyra != null and lyra.validate().is_empty(), "dresseuse Lyra valide")
	var twins: TrainerData = load("res://data/trainers/jumeaux.tres")
	check(twins != null and twins.validate().is_empty() and twins.format == TrainerData.Format.DOUBLE, "jumeaux valides (combat double)")
	var raid: TrainerData = load("res://data/trainers/raid_gaspard.tres")
	check(raid != null and raid.validate().is_empty() and raid.format == TrainerData.Format.RAID and raid.raid != null,
		"maître de raid valide")
	var m := CHARMANDER.moves_at_level(8)
	check_eq(m.size(), 4, "Salamèche niveau 8 connaît quatre attaques (Griffe, Rugissement, Flammèche, Brouillard)")
	check(EMBER in m, "Salamèche niveau 8 connaît Flammèche")


func _test_type_chart() -> void:
	var T := PokemonType.Type
	check_eq(PokemonType.effectiveness(T.FIRE, [T.GRASS]), 2.0, "Feu contre Plante")
	check_eq(PokemonType.effectiveness(T.WATER, [T.FIRE]), 2.0, "Eau contre Feu")
	check_eq(PokemonType.effectiveness(T.ELECTRIC, [T.GROUND]), 0.0, "Électrik contre Sol")
	check_eq(PokemonType.effectiveness(T.NORMAL, [T.GHOST]), 0.0, "Normal contre Spectre")
	check_eq(PokemonType.effectiveness(T.GRASS, [T.GRASS, T.POISON]), 0.25, "Plante contre Plante/Poison")
	check_eq(PokemonType.effectiveness(T.FIRE, [T.GRASS, T.POISON]), 2.0, "Feu contre Plante/Poison")
	check_eq(PokemonType.effectiveness(T.GROUND, [T.FIRE, T.STEEL]), 4.0, "Sol contre Feu/Acier")
	check_eq(PokemonType.effectiveness(T.NORMAL, [T.NORMAL]), 1.0, "Normal contre Normal")


func _test_stat_formula() -> void:
	var c := mon(CHARMANDER, 8)
	check_eq(c.max_hp(), 25, "PV de Salamèche niveau 8 (IV 15)")
	check_eq(c.stat(Stat.ATTACK), 14, "Attaque de Salamèche niveau 8")
	check_eq(c.stat(Stat.SP_ATTACK), 15, "Attaque Spé. de Salamèche niveau 8")
	c.nature = 3  # Rigide : +Attaque, -Attaque Spé.
	check_eq(c.stat(Stat.ATTACK), 15, "nature Rigide : Attaque +10 %")
	check_eq(c.stat(Stat.SP_ATTACK), 13, "nature Rigide : Attaque Spé. -10 %")


func _context(attacker: BattlePokemon, defender: BattlePokemon, move: MoveData, crit := false) -> DamageContext:
	var rng := RandomNumberGenerator.new()
	var ctx := DamageCalculator.make_context(BattleRules.default_rules(), rng, attacker, defender, move)
	ctx.is_critical = crit
	ctx.random_percent = 100
	return ctx


func _test_damage() -> void:
	var rules := BattleRules.default_rules()
	var c := BattlePokemon.from_instance(mon(CHARMANDER, 8), 0, 0, rules)
	var b := BattlePokemon.from_instance(mon(BULBASAUR, 8), 1, 0, rules)
	# Flammèche : base 5, STAB x1,5 -> 7, super efficace x2 -> 14.
	var r := DamageCalculator.calculate(_context(c, b, EMBER))
	check_eq(r.damage, 14, "Flammèche de Salamèche sur Bulbizarre")
	check(r.stab, "Flammèche a le bonus de même type")
	check_eq(r.effectiveness, 2.0, "Flammèche super efficace")
	check_eq(DamageCalculator.calculate(_context(c, b, EMBER, true)).damage, 30, "Flammèche critique (x2)")
	# Griffe : pas de STAB.
	var scratch := DamageCalculator.calculate(_context(c, b, SCRATCH))
	check(not scratch.stab, "Griffe n'a pas de bonus de même type")
	# Brûlure : attaques physiques divisées par deux.
	c.status = BattleConditions.create(&"burn")
	var burned := DamageCalculator.calculate(_context(c, b, SCRATCH))
	check_eq(burned.damage, maxi(1, scratch.damage / 2), "brûlure : dégâts physiques divisés par deux")
	check_eq(DamageCalculator.calculate(_context(c, b, EMBER)).damage, 14, "brûlure : dégâts spéciaux inchangés")
	c.status = null
	# Facteur aléatoire : toujours entre 85 et 100 %.
	var low := _context(c, b, EMBER)
	low.random_percent = 85
	check(DamageCalculator.calculate(low).damage <= 14, "facteur aléatoire minimal")
	# Immunité : dégâts nuls.
	var ghost_ctx := _context(c, b, SCRATCH)
	ghost_ctx.effectiveness = 0.0
	check(DamageCalculator.calculate(ghost_ctx).is_immune(), "immunité : aucun dégât")


func _test_stages_and_accuracy() -> void:
	var rules := BattleRules.default_rules()
	check_eq(rules.stage_multiplier(-1), 2.0 / 3.0, "niveau -1 : x2/3")
	check_eq(rules.stage_multiplier(2), 2.0, "niveau +2 : x2")
	check_eq(rules.stage_multiplier(-6), 0.25, "niveau -6 : x1/4")
	check_eq(rules.accuracy_multiplier(-1), 0.75, "précision -1 : x3/4")
	check_eq(rules.critical_denominator(0), 16, "critique : 1 chance sur 16")
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	var target := engine.sides[1].active()
	var attack_before := target.effective_stat(Stat.ATTACK, rules)
	for i in 6:
		engine.change_stage(target, Stat.ATTACK, -1, true)
	check_eq(target.stages[Stat.ATTACK], -6, "Attaque bloquée à -6")
	check(target.effective_stat(Stat.ATTACK, rules) < attack_before, "Attaque réduite par les niveaux")
	engine.take_events()
	check(not engine.change_stage(target, Stat.ATTACK, -1, true), "plus de baisse possible sous -6")
	check_eq(events_of(engine.take_events(), &"stat_unchanged").size(), 1, "échec annoncé")
	# Précision : sur 2000 tirages à 100 % de précision et esquive +6, environ 1/3 touchent.
	var a := engine.sides[0].active()
	target.stages[Stat.EVASION] = 6
	var hits := 0
	for i in 2000:
		if engine._accuracy_hits(a, target, SCRATCH):
			hits += 1
	check(hits > 560 and hits < 780, "esquive +6 : environ un tiers des attaques touchent (%d/2000)" % hits)


func _test_statuses() -> void:
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	var c := engine.sides[0].active()
	var b := engine.sides[1].active()
	check(not engine.apply_condition(b, &"poison", true), "Bulbizarre (Poison) ne peut pas être empoisonné")
	check(not engine.apply_condition(c, &"burn", true), "Salamèche (Feu) ne peut pas être brûlé")
	check(engine.apply_condition(b, &"burn", true), "Bulbizarre peut être brûlé")
	check(not engine.apply_condition(b, &"paralysis", true), "un seul statut principal à la fois")
	engine.take_events()
	var hp_before := b.hp
	b.status.on_end_turn(engine, b)
	check_eq(hp_before - b.hp, BattleRules.fraction(b.max_hp, 8), "brûlure : 1/8 des PV en fin de tour")
	# Paralysie : Vitesse divisée par quatre.
	var speed := c.effective_stat(Stat.SPEED, engine.rules)
	engine.apply_condition(c, &"paralysis", true)
	check_eq(c.effective_stat(Stat.SPEED, engine.rules), maxi(1, int(floor(c.stats[Stat.SPEED] * 0.25))), "paralysie : Vitesse x1/4 (%d avant)" % speed)
	# Sommeil : bloque, puis réveil au bout de 1 à 3 tours.
	engine.cure_status(c)
	engine.apply_condition(c, &"sleep", true)
	var blocked := 0
	for i in 4:
		if c.status == null:
			break
		if not c.status.before_move(engine, c, SCRATCH):
			blocked += 1
	check(c.status == null, "réveil au plus tard au troisième tour")
	check(blocked >= 0 and blocked <= 2, "sommeil : 0 à 2 tours sans agir avant le réveil (%d)" % blocked)
	# Gel : une attaque Feu dégèle.
	engine.apply_condition(b, &"freeze", false)  # déjà brûlé : refusé
	check(b.status.id == &"burn", "gel refusé sur un Pokémon déjà brûlé")
	# Le statut reste après le combat.
	engine.cancel()
	check_eq(b.source.status, &"burn", "le statut principal est conservé après le combat")


func _test_leech_seed() -> void:
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	var c := engine.sides[0].active()
	var b := engine.sides[1].active()
	check(not engine.apply_condition(b, &"leech_seed", true), "Vampigraine sans effet sur un Pokémon Plante")
	check(engine.apply_condition(c, &"leech_seed", true), "Vampigraine posée sur Salamèche")
	b.hp -= 5
	var c_hp := c.hp
	var b_hp := b.hp
	c.get_volatile(&"leech_seed").on_end_turn(engine, c)
	var drained := c_hp - c.hp
	check_eq(drained, BattleRules.fraction(c.max_hp, 8), "Vampigraine draine 1/8 des PV")
	check_eq(b.hp - b_hp, drained, "Vampigraine soigne le Pokémon d'en face")
	engine.switch_pokemon(0, 0)
	check(not c.has_volatile(&"leech_seed"), "Vampigraine disparaît quand le Pokémon est rappelé")


func _test_turn_order() -> void:
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	# Salamèche (Vitesse 65) est plus rapide que Bulbizarre (45).
	var fast := move_action(0)
	var slow := MoveAction.new(0)
	slow.side = 1
	var order := ActionOrder.sort([slow, fast] as Array[BattleAction], engine)
	check(order[0] == fast, "le plus rapide agit d'abord")
	var switch := SwitchAction.new(0)
	switch.side = 1
	order = ActionOrder.sort([fast, switch] as Array[BattleAction], engine)
	check(order[0] == switch, "un changement passe avant une attaque")
	var quick: MoveData = SCRATCH.duplicate()
	quick.priority = 1
	engine.sides[1].active().moves[0] = quick
	order = ActionOrder.sort([fast, slow] as Array[BattleAction], engine)
	check(order[0] == slow, "une attaque prioritaire passe avant, même plus lente")


func _test_victory_and_defeat() -> void:
	var engine := battle([mon(CHARMANDER, 50)], [mon(BULBASAUR, 2)])
	check_eq(engine.submit_action(move_action(2)), "", "action acceptée")
	var events := engine.take_events()
	check_eq(engine.phase, BattleEngine.Phase.FINISHED, "combat terminé après le K.O.")
	check_eq(engine.outcome, BattleEngine.Outcome.WIN, "victoire")
	check_eq(events_of(events, &"faint").size(), 1, "K.O. annoncé une fois")
	check_eq(events.back()["type"], &"battle_end", "dernier évènement : fin du combat")
	check(engine.sides[0].team[0].source.current_hp > 0, "PV synchronisés après le combat")
	var lost := battle([mon(BULBASAUR, 2)], [mon(CHARMANDER, 50, [EMBER])])
	lost.submit_action(move_action(0))
	check_eq(lost.outcome, BattleEngine.Outcome.LOSS, "défaite")
	check(lost.sides[0].team[0].source.is_fainted(), "le Pokémon K.O. le reste après le combat")
	check(lost.submit_action(move_action(0)) != "", "plus d'action possible après la fin")


func _test_replacement() -> void:
	var engine := battle([mon(BULBASAUR, 2), mon(CHARMANDER, 8)], [mon(CHARMANDER, 50, [EMBER])])
	engine.submit_action(move_action(0))
	check(engine.needs_replacement(0), "après un K.O., le joueur doit envoyer un autre Pokémon")
	check(engine.submit_replacement(0, 0) != "", "impossible d'envoyer un Pokémon K.O.")
	check_eq(engine.submit_replacement(0, 1), "", "envoi du Pokémon de réserve")
	check(engine.needs_action(0), "le combat reprend")
	check_eq(engine.sides[0].active().name, "Salamèche", "Salamèche est au combat")


func _test_run() -> void:
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	var run := RunAction.new()
	run.side = 0
	check(engine.submit_action(run) != "", "pas de fuite contre un dresseur")
	var wild := BattleEngine.new(null, 3)
	var a: Array[PokemonInstance] = [mon(CHARMANDER, 8)]
	var b: Array[PokemonInstance] = [mon(BULBASAUR, 8)]
	wild.add_side("Joueur", a, true)
	wild.add_side("Bulbizarre sauvage", b, false, BattleAI.create(&"random"))
	wild.is_wild = true
	wild.can_run = true
	wild.start()
	check_eq(wild.submit_action(run), "", "fuite permise contre un Pokémon sauvage")
	check_eq(wild.outcome, BattleEngine.Outcome.ESCAPED, "le plus rapide fuit à coup sûr")


func _test_items() -> void:
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8, [GROWL])])
	var bag := Bag.new()
	bag.add(POTION, 2)
	engine.sides[0].bag = bag
	var item := ItemAction.new(&"potion", 0)
	item.side = 0
	check(engine.submit_action(item) != "", "pas de Potion sur un Pokémon en pleine forme")
	var c := engine.sides[0].active()
	c.hp = 3
	check_eq(engine.submit_action(item), "", "Potion utilisée")
	check_eq(c.hp, mini(c.max_hp, 23), "Potion : +20 PV")
	check_eq(bag.count(POTION), 1, "une Potion consommée")


func _test_struggle() -> void:
	var engine := battle([mon(CHARMANDER, 8, [SCRATCH])], [mon(BULBASAUR, 8, [GROWL])])
	var c := engine.sides[0].active()
	c.pp[0] = 0
	check(engine.submit_action(move_action(0)) != "", "attaque sans PP refusée")
	check_eq(engine.submit_action(move_action(MoveAction.STRUGGLE)), "", "Lutte permise sans PP")
	var events := engine.take_events()
	var recoil := events_of(events, &"recoil")
	check_eq(recoil.size(), 1, "Lutte : contrecoup")


func _test_network_round_trip() -> void:
	var a := ItemAction.new(&"potion", 2)
	a.side = 1
	var back := BattleAction.from_dict(a.to_dict())
	check(back is ItemAction and back.item_id == &"potion" and back.team_index == 2 and back.side == 1, "action transmise par dictionnaire")
	var engine := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	var snap := engine.snapshot(0)
	check_eq(snap["sides"][0]["team"][0]["moves"].size(), 4, "le joueur voit ses attaques")
	check(not snap["sides"][1]["team"][0].has("moves"), "le joueur ne voit pas les attaques adverses")


func _test_experience() -> void:
	check_eq(Growth.experience_for(&"medium", 10), 1000, "courbe moyenne : 1000 Exp. au niveau 10")
	check_eq(Growth.experience_for(&"medium-slow", 5), 135, "courbe parabolique : 135 Exp. au niveau 5")
	check_eq(Growth.experience_for(&"fast", 100), 800000, "courbe rapide : 800 000 Exp. au niveau 100")
	check_eq(Growth.experience_for(&"slow-then-very-fast", 100), 600000, "courbe erratique : 600 000 Exp. au niveau 100")
	check_eq(Growth.experience_for(&"fast-then-very-slow", 100), 1640000, "courbe fluctuante : 1 640 000 Exp. au niveau 100")
	check_eq(Growth.level_for(&"medium", 999), 9, "999 Exp. : niveau 9 (courbe moyenne)")
	var fresh := PokemonInstance.create(CHARMANDER, 8)
	check_eq(fresh.experience, fresh.level_floor(), "un Pokémon neuf a l'Exp. de son niveau")
	# Victoire : l'Exp. gagnée fait monter de niveau.
	var winner := mon(CHARMANDER, 5)
	var engine := battle([winner], [mon(BULBASAUR, 30, [GROWL])])
	engine.sides[1].team[0].hp = 1
	engine.submit_action(move_action(0))
	var events := engine.take_events()
	check_eq(engine.outcome, BattleEngine.Outcome.WIN, "victoire contre un Pokémon de haut niveau")
	var gains := events_of(events, &"exp_gain")
	check(not gains.is_empty() and gains[0]["amount"] > 0, "Exp. gagnée annoncée")
	check(winner.level > 5, "le Pokémon monte de niveau (niveau %d)" % winner.level)
	check_eq(events_of(events, &"level_up").size(), winner.level - 5, "une annonce par niveau gagné")
	check(winner.experience >= winner.level_floor() and winner.experience < winner.next_level_experience(),
		"Exp. cohérente avec le niveau")
	check(winner.moves.size() <= 4, "jamais plus de quatre attaques")
	check(engine.leveled_up.has(winner), "le moteur note les Pokémon qui ont monté")
	# Partage : deux Pokémon qui ont affronté l'adversaire se partagent l'Exp.
	var a := mon(CHARMANDER, 10)
	var b := mon(CHARMANDER, 10)
	var shared := battle([a, b], [mon(BULBASAUR, 10, [GROWL])])
	var switch := SwitchAction.new(1)
	switch.side = 0
	shared.submit_action(switch)
	shared.sides[1].team[0].hp = 1
	shared.submit_action(move_action(0))
	check(a.experience > a.level_floor() and b.experience > b.level_floor(), "l'Exp. est partagée entre les deux")
	# Un Pokémon déjà sauvegardé sans Exp. reprend celle de son niveau.
	var old := PokemonInstance.create(BULBASAUR, 12).to_dict()
	old["experience"] = 0
	var loaded := PokemonInstance.from_dict(old)
	check_eq(loaded.experience, loaded.level_floor(), "ancienne sauvegarde : Exp. du niveau rétablie")


func _test_evolution() -> void:
	check_eq(BULBASAUR.evolutions.size(), 1, "Bulbizarre a une évolution")
	check_eq(BULBASAUR.evolutions[0].species_id, &"ivysaur", "vers Herbizarre")
	check_eq(BULBASAUR.evolutions[0].min_level, 16, "au niveau 16")
	var eevee := PokemonSpecies.find(&"eevee")
	check(eevee != null and eevee.evolutions.size() >= 5, "Évoli a plusieurs évolutions")
	var bulb := mon(BULBASAUR, 15)
	check(bulb.ready_evolution() == null, "pas d'évolution avant le niveau 16")
	bulb.gain_experience(bulb.next_level_experience() - bulb.experience)
	check_eq(bulb.level, 16, "niveau 16 atteint")
	var next := bulb.ready_evolution()
	check(next != null and next.id == &"ivysaur", "Herbizarre prêt")
	var hp_before := bulb.max_hp()
	bulb.evolve_into(next)
	check_eq(bulb.species.id, &"ivysaur", "le Pokémon est devenu Herbizarre")
	check(bulb.max_hp() > hp_before, "ses statistiques augmentent")
	check(bulb.ability_data() != null, "il garde un talent valide")


## Salamèche qui connaît quatre attaques, juste avant le niveau où il en apprend une
## cinquième ; renvoie [le Pokémon, l'attaque qu'il va vouloir apprendre].
func _full_charmander() -> Array:
	var sorted := CHARMANDER.learnset.duplicate()
	sorted.sort_custom(func(a: LearnsetEntry, b: LearnsetEntry) -> bool: return a.level < b.level)
	var known := [SCRATCH, GROWL, TACKLE, LEECH_SEED]
	for entry: LearnsetEntry in sorted:
		if entry.level > 5 and not entry.move in known:
			var p := mon(CHARMANDER, entry.level - 1, known)
			p.experience = p.next_level_experience() - 1
			return [p, entry.move]
	return []


func _test_move_choice() -> void:
	var setup := _full_charmander()
	var pokemon: PokemonInstance = setup[0]
	var new_move: MoveData = setup[1]
	# Pendant le combat : le premier adversaire tombe, le combat attend le choix.
	var engine := battle([pokemon], [mon(BULBASAUR, 2, [GROWL]), mon(BULBASAUR, 2, [GROWL])])
	engine.sides[1].team[0].hp = 1
	engine.submit_action(move_action(0))
	var events := engine.take_events()
	check_eq(engine.phase, BattleEngine.Phase.AWAITING_MOVE_CHOICE, "le combat attend le choix de l'attaque à oublier")
	check(not events_of(events, &"move_offer").is_empty(), "la nouvelle attaque est annoncée")
	check(engine.needs_move_choice(0) and not engine.needs_action(0), "le joueur doit choisir, pas attaquer")
	var snap := engine.snapshot(0)
	check(snap["needs_move_choice"] and snap["move_choice"]["move_name"] == new_move.name, "l'écran reçoit le choix à faire")
	check_eq(snap["move_choice"]["moves"].size(), 4, "avec les quatre attaques connues")
	check(engine.submit_action(move_action(0)) != "", "pas d'action pendant le choix")
	check_eq(engine.submit_move_choice(0, 1), "", "oublier Rugissement est accepté")
	events = engine.take_events()
	check(pokemon.moves[1] == new_move and pokemon.move_pp[1] == new_move.pp, "la nouvelle attaque remplace l'ancienne")
	var battler := engine.sides[0].active()
	check(battler.moves[1] == new_move and battler.pp[1] == new_move.pp, "aussi pour le reste du combat")
	check(not events_of(events, &"move_replaced").is_empty(), "le remplacement est annoncé")
	check_eq(engine.phase, BattleEngine.Phase.AWAITING_ACTIONS, "le combat reprend")
	check(engine.sides[1].active() != null and not engine.sides[1].active().is_fainted(), "l'adversaire a envoyé son Pokémon suivant")
	check(engine.submit_move_choice(0, 0) != "", "plus rien à choisir")
	# Refuser : rien ne change.
	setup = _full_charmander()
	var stubborn: PokemonInstance = setup[0]
	var before := stubborn.moves.duplicate()
	engine = battle([stubborn], [mon(BULBASAUR, 2, [GROWL]), mon(BULBASAUR, 2, [GROWL])])
	engine.sides[1].team[0].hp = 1
	engine.submit_action(move_action(0))
	engine.take_events()
	check_eq(engine.submit_move_choice(0, -1), "", "ne pas apprendre est accepté")
	check(stubborn.moves == before, "il garde ses quatre attaques")
	check(not events_of(engine.take_events(), &"move_declined").is_empty(), "le refus est annoncé")
	# Dernier adversaire K.O. : le choix se fait après la fin du combat.
	setup = _full_charmander()
	var last: PokemonInstance = setup[0]
	engine = battle([last], [mon(BULBASAUR, 2, [GROWL])])
	engine.sides[1].team[0].hp = 1
	engine.submit_action(move_action(0))
	check_eq(engine.outcome, BattleEngine.Outcome.WIN, "victoire")
	check(engine.has_move_offers() and not engine.needs_move_choice(0), "attaque gardée pour après le combat")
	check(engine.open_move_offers() and engine.needs_move_choice(0), "proposée après le combat")
	check_eq(engine.submit_move_choice(0, 0), "", "choix accepté après le combat")
	check(last.moves[0] == setup[1] and not engine.has_move_offers(), "apprise, plus rien en attente")
	# Combat annulé : rien n'est proposé.
	setup = _full_charmander()
	engine = battle([setup[0]], [mon(BULBASAUR, 2, [GROWL]), mon(BULBASAUR, 2, [GROWL])])
	engine.sides[1].team[0].hp = 1
	engine.submit_action(move_action(0))
	engine.cancel()
	check(not engine.has_move_offers() and not engine.needs_move_choice(0), "annulé : plus de choix en attente")


func _test_happiness() -> void:
	var p := mon(CHARMANDER, 10)
	check_eq(p.happiness, PokemonInstance.BASE_HAPPINESS, "bonheur de départ")
	p.gain_experience(p.next_level_experience() - p.experience)
	check_eq(p.happiness, PokemonInstance.BASE_HAPPINESS + 5, "monter de niveau rend plus heureux")
	p.happiness = 250
	p.gain_experience(p.next_level_experience() - p.experience)
	check_eq(p.happiness, 252, "+2 seulement quand il est déjà très heureux")
	p.change_happiness(100)
	check_eq(p.happiness, PokemonInstance.MAX_HAPPINESS, "plafond")
	p.change_happiness(-1000)
	check_eq(p.happiness, 0, "plancher")
	p.happiness = 123
	check_eq(PokemonInstance.from_dict(p.to_dict()).happiness, 123, "le bonheur est sauvegardé")
	var old := p.to_dict()
	old.erase("happiness")
	check_eq(PokemonInstance.from_dict(old).happiness, PokemonInstance.BASE_HAPPINESS, "ancienne sauvegarde : bonheur de départ")
	# Un K.O. en combat le rend moins heureux.
	var weak := mon(CHARMANDER, 5, [SCRATCH])
	weak.happiness = 100
	var engine := battle([weak, mon(CHARMANDER, 5, [SCRATCH])], [mon(BULBASAUR, 5, [GROWL])])
	engine.damage(engine.sides[0].active(), 999, &"move")
	engine._announce_faints()
	check_eq(weak.happiness, 99, "K.O. : -1")


func _test_other_evolutions() -> void:
	var pichu := mon(PokemonSpecies.find(&"pichu"), 10)
	pichu.happiness = PokemonInstance.EVOLUTION_HAPPINESS - 1
	check(pichu.ready_evolution() == null, "Pichu pas assez heureux n'évolue pas")
	pichu.happiness = PokemonInstance.EVOLUTION_HAPPINESS
	var pika := pichu.ready_evolution()
	check(pika != null and pika.id == &"pikachu", "Pichu heureux évolue en Pikachu")
	var eevee := mon(PokemonSpecies.find(&"eevee"), 10)
	eevee.happiness = 159
	check(eevee.ready_evolution(12) == null, "Évoli pas assez heureux (160 demandé)")
	eevee.happiness = 160
	var by_day := eevee.ready_evolution(12)
	var by_night := eevee.ready_evolution(22)
	check(by_day != null and by_day.id == &"espeon", "Évoli heureux, le jour : Mentali")
	check(by_night != null and by_night.id == &"umbreon", "Évoli heureux, la nuit : Noctali")
	var flareon := eevee.item_evolution(&"fire-stone")
	check(flareon != null and flareon.id == &"flareon", "Pierre Feu : Évoli devient Pyroli")
	check(eevee.item_evolution(&"moon-stone") == null, "Pierre Lune : rien")
	check(mon(CHARMANDER, 10).item_evolution(&"fire-stone") == null, "Salamèche n'évolue pas par pierre")
	var kadabra := mon(PokemonSpecies.find(&"kadabra"), 20)
	var alakazam := kadabra.trade_evolution()
	check(alakazam != null and alakazam.id == &"alakazam", "Kadabra évolue en Alakazam par échange")
	check(mon(BULBASAUR, 10).trade_evolution() == null, "Bulbizarre n'évolue pas par échange")
	# Objets du sac : pierres et Fil de liaison.
	var fire_stone: EvolutionItem = load("res://data/items/fire_stone.tres")
	var cord: EvolutionItem = load("res://data/items/linking_cord.tres")
	check(fire_stone.can_use_on_pokemon(mon(CHARMANDER, 10)) != "", "Pierre Feu refusée sur Salamèche")
	check_eq(fire_stone.can_use_on_pokemon(eevee), "", "Pierre Feu acceptée sur Évoli")
	var message := fire_stone.use_on_pokemon(eevee)
	check(eevee.species.id == &"flareon" and message.contains("Pyroli"), "Évoli devient Pyroli")
	check(cord.can_use_on_pokemon(eevee) != "", "Fil de liaison refusé sur Pyroli")
	check_eq(cord.can_use_on_pokemon(kadabra), "", "Fil de liaison accepté sur Kadabra")
	cord.use_on_pokemon(kadabra)
	check_eq(kadabra.species.id, &"alakazam", "Kadabra devient Alakazam")
	# Toutes les pierres des données existent dans le sac.
	for item_id in [&"fire-stone", &"water-stone", &"thunder-stone", &"leaf-stone", &"moon-stone", &"sun-stone",
			&"shiny-stone", &"dusk-stone", &"dawn-stone"]:
		var path := "res://data/items/%s.tres" % String(item_id).replace("-", "_")
		var stone := load(path) as EvolutionItem if ResourceLoader.exists(path) else null
		check(stone != null and stone.id == item_id, "objet %s présent" % item_id)


func _test_capture() -> void:
	var ball: BallItem = load("res://data/items/poke_ball.tres")
	check(ball != null and ball.usable_in_battle, "la Poké Ball s'utilise en combat")
	# Contre un dresseur : refusé.
	var trainer := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8, [GROWL])])
	var bag := Bag.new()
	bag.add(ball, 5)
	trainer.sides[0].bag = bag
	var throw := ItemAction.new(&"poke_ball", -1)
	throw.side = 0
	check(trainer.submit_action(throw) != "", "pas de capture contre un dresseur")
	# Contre un Pokémon sauvage très affaibli et endormi : capture quasi sûre.
	var wild := BattleEngine.new(null, 5)
	var a: Array[PokemonInstance] = [mon(CHARMANDER, 8)]
	var target := mon(BULBASAUR, 3, [GROWL])
	var b: Array[PokemonInstance] = [target]
	wild.add_side("Joueur", a, true).bag = bag
	wild.add_side("", b, false, BattleAI.create(&"random"))
	wild.is_wild = true
	wild.can_run = true
	wild.sides[0].balls_left = 2
	wild.start()
	wild.take_events()
	var foe := wild.sides[1].active()
	foe.hp = 1
	check_eq(wild.capture_shakes(foe, 255.0), BattleEngine.CAPTURE_SHAKES, "Pokémon très faible : capture certaine")
	var odds := 0
	for i in 200:
		if wild.capture_shakes(foe, 1.0) >= BattleEngine.CAPTURE_SHAKES:
			odds += 1
	check(odds > 50, "PV au plus bas, taux 45 : environ une capture sur trois (%d / 200)" % odds)
	foe.hp = foe.max_hp
	var full := 0
	for i in 200:
		if wild.capture_shakes(foe, 1.0) >= BattleEngine.CAPTURE_SHAKES:
			full += 1
	check(full < odds, "PV au maximum : moins de captures (%d / 200)" % full)
	foe.hp = 1
	wild.rng.seed = 2
	var tries := 0
	while wild.phase != BattleEngine.Phase.FINISHED and tries < 2:
		tries += 1
		var t := ItemAction.new(&"poke_ball", -1)
		t.side = 0
		wild.submit_action(t)
		if wild.phase == BattleEngine.Phase.AWAITING_REPLACEMENT:
			break
	check_eq(bag.count(ball), 5 - tries, "chaque lancer coûte une Poké Ball")
	check_eq(wild.sides[0].balls_left, 2 - tries, "le nombre de lancers permis baisse")
	if wild.outcome == BattleEngine.Outcome.CAUGHT:
		check(wild.caught == target, "le Pokémon capturé est le Pokémon sauvage")
	if wild.phase != BattleEngine.Phase.FINISHED:
		var t := ItemAction.new(&"poke_ball", -1)
		t.side = 0
		check(wild.submit_action(t) != "", "plus de lancer une fois la limite atteinte")
	var player := PlayerData.new()
	for i in 6:
		player.party.append(mon(CHARMANDER, 5))
	var message := player.receive_pokemon(target)
	check(player.party.size() == 6 and player.storage.count() == 1, "équipe pleine : le Pokémon capturé va au PC")
	check(message.contains("PC"), "message : envoyé au PC")


# --- Modes de combat (battle/modes) ---------------------------------------------------

## Joueurs sans réseau ni sauvegarde : leurs données sont données par le test.
class FakePlayers extends BattlePlayers:
	var players := {}

	func data(peer: int) -> PlayerData:
		return players.get(peer)

	func location_of(_peer: int) -> String:
		return "Test"


func _service(parties: Dictionary) -> FakePlayers:
	var service := FakePlayers.new()
	for peer: int in parties:
		var data := PlayerData.new()
		data.player_name = "J%d" % peer
		for pokemon in parties[peer]:
			data.party.append(pokemon)
		service.players[peer] = data
	return service


func _trainer(team: Array, format: TrainerData.Format, prize := 100) -> TrainerData:
	var trainer := TrainerData.new()
	trainer.name = "Test"
	trainer.title = "Dresseur"
	trainer.format = format
	trainer.prize_money = prize
	for pokemon in team:
		trainer.team.append(pokemon)
	return trainer


## Combat double : joueur humain (deux places) contre IA aléatoire (deux places).
func double_battle(mine: Array, theirs: Array, seed := 1) -> BattleEngine:
	var engine := BattleEngine.new(null, seed)
	var a: Array[PokemonInstance] = []
	a.assign(mine)
	var b: Array[PokemonInstance] = []
	b.assign(theirs)
	engine.add_side("Joueur", a, true, null, -1, 2)
	engine.add_side("Adversaire", b, false, BattleAI.create(&"random"), -1, 2)
	engine.start()
	engine.take_events()
	return engine


func slot_action(side: int, slot: int, index: int, target_side := -1, target_slot := -1) -> MoveAction:
	var a := MoveAction.new(index)
	a.side = side
	a.slot = slot
	a.target_side = target_side
	a.target_slot = target_slot
	return a


func _test_double_battle() -> void:
	var engine := double_battle([mon(CHARMANDER, 20, [GROWL, SCRATCH]), mon(CHARMANDER, 20, [GROWL, SCRATCH]), mon(BULBASAUR, 20)],
		[mon(BULBASAUR, 20, [GROWL]), mon(BULBASAUR, 20, [GROWL])])
	check(engine.sides[0].active(0) != null and engine.sides[0].active(1) != null, "combat double : deux Pokémon envoyés par camp")
	check(engine.sides[1].active(1) != null and engine.sides[1].field_positions == ([0, 1] as Array[int]), "places 0 et 1 de l'adversaire")
	check_eq(engine.pending_places(0), [0, 1] as Array[int], "le joueur choisit pour ses deux places")
	check_eq(engine.submit_action(slot_action(0, 0, 0)), "", "action de la première place")
	check(engine.needs_action(0) and engine.turn == 1, "le tour attend la deuxième place")
	check(engine.submit_action(slot_action(0, 0, 0)) != "", "une seule action par place")
	var switch := SwitchAction.new(2)
	switch.side = 0
	switch.slot = 1
	check_eq(engine.submit_action(switch), "", "changement de la deuxième place")
	check_eq(engine.turn, 2, "le tour se résout quand toutes les places ont choisi")
	check_eq(engine.sides[0].active(1).name, "Bulbizarre", "le Pokémon de réserve est entré à la deuxième place")
	# Rugissement touche les deux adversaires.
	check_eq(GROWL.target, MoveData.Target.ALL_OPPONENTS, "Rugissement vise tous les adversaires")
	engine.take_events()
	engine.execute_move(engine.sides[0].active(0), 0)
	var drops := events_of(engine.take_events(), &"stat_change")
	check_eq(drops.size(), 2, "Rugissement baisse l'Attaque des deux adversaires")
	# Attaque de zone : x0,75 sur chaque cible quand il y en a plusieurs.
	var rules := BattleRules.default_rules()
	var a := BattlePokemon.from_instance(mon(CHARMANDER, 30), 0, 0, rules)
	var b := BattlePokemon.from_instance(mon(BULBASAUR, 30), 1, 0, rules)
	var single := DamageCalculator.calculate(_context(a, b, EMBER)).damage
	var ctx := _context(a, b, EMBER)
	ctx.add_modifier(&"spread", Targeting.SPREAD_MULTIPLIER)
	check_eq(DamageCalculator.calculate(ctx).damage, int(floor(single * 0.75)), "attaque de zone : dégâts x0,75")
	var razor: MoveData = load("res://data/moves/razor_leaf.tres")
	check(Targeting.is_spread(razor), "Tranch'Herbe est une attaque de zone")
	var spread := double_battle([mon(BULBASAUR, 30, [razor])], [mon(CHARMANDER, 5, [GROWL]), mon(CHARMANDER, 5, [GROWL])], 4)
	spread.execute_move(spread.sides[0].active(0), 0)
	var events := spread.take_events()
	check_eq(events_of(events, &"move_used")[0]["targets"].size(), 2, "l'attaque annonce ses deux cibles")
	check_eq(events_of(events, &"hit").size() + events_of(events, &"move_missed").size(), 2, "chaque adversaire est visé")


func _test_targeting() -> void:
	var engine := double_battle([mon(CHARMANDER, 20, [SCRATCH]), mon(CHARMANDER, 20, [SCRATCH])],
		[mon(BULBASAUR, 20, [GROWL]), mon(BULBASAUR, 20, [GROWL])])
	var user := engine.sides[0].active(0)
	var foe_a := engine.sides[1].active(0)
	var foe_b := engine.sides[1].active(1)
	check(Targeting.needs_choice(engine, user, SCRATCH), "deux adversaires : le joueur choisit la cible")
	check_eq(Targeting.resolve(engine, user, SCRATCH, foe_b), [foe_b] as Array[BattlePokemon], "la cible choisie est touchée")
	foe_b.hp = 0
	check_eq(Targeting.resolve(engine, user, SCRATCH, foe_b), [foe_a] as Array[BattlePokemon], "cible K.O. : l'attaque est redirigée")
	check(not Targeting.needs_choice(engine, user, SCRATCH), "un seul adversaire debout : pas de choix")
	check_eq(Targeting.allies(engine, user), [engine.sides[0].active(1)] as Array[BattlePokemon], "l'allié est connu")
	var surf: MoveData = load("res://data/moves/surf.tres")
	foe_b.hp = foe_b.max_hp
	check_eq(Targeting.resolve(engine, user, surf, null).size(), 3, "Surf touche aussi l'allié")
	# Simple : rien ne change.
	var simple := battle([mon(CHARMANDER, 8)], [mon(BULBASAUR, 8)])
	check(not Targeting.needs_choice(simple, simple.sides[0].active(), SCRATCH), "combat simple : jamais de choix de cible")
	var a := slot_action(0, 1, 2, 1, 0)
	var back := BattleAction.from_dict(a.to_dict())
	check(back.slot == 1 and back.target_side == 1 and back.target_slot == 0, "place et cible transmises par dictionnaire")


func _test_double_replacement() -> void:
	var engine := double_battle([mon(BULBASAUR, 2, [GROWL]), mon(CHARMANDER, 30, [SCRATCH]), mon(CHARMANDER, 8)],
		[mon(CHARMANDER, 50, [GROWL]), mon(CHARMANDER, 50, [GROWL])])
	engine.damage(engine.sides[0].active(0), 999, &"move")
	engine._announce_faints()
	engine._step_after_turn()
	check_eq(engine.replacement_places(0), [0] as Array[int], "la place du Pokémon K.O. attend un remplaçant")
	check(engine.submit_replacement(0, 1, 0) != "", "impossible d'envoyer un Pokémon déjà au combat")
	check_eq(engine.submit_replacement(0, 2, 0), "", "le remplaçant entre à cette place")
	check(engine.needs_action(0), "le combat reprend")
	# Plus de réserve : la place reste vide.
	engine.damage(engine.sides[0].active(0), 999, &"move")
	engine._announce_faints()
	engine._step_after_turn()
	check(engine.sides[0].active(0) == null and engine.sides[0].active(1) != null, "sans réserve, la place reste vide")
	check_eq(engine.pending_places(0), [1] as Array[int], "seule la place occupée choisit")


func _test_coop_mode() -> void:
	var a := mon(CHARMANDER, 10, [SCRATCH])
	var b := mon(CHARMANDER, 10, [SCRATCH])
	var service := _service({11: [a], 22: [b]})
	var trainer := _trainer([mon(BULBASAUR, 10, [GROWL]), mon(BULBASAUR, 10, [GROWL])], TrainerData.Format.DOUBLE, 120)
	check(trainer.validate().is_empty(), "dresseur double valide")
	check(not _trainer([mon(BULBASAUR, 10)], TrainerData.Format.DOUBLE).validate().is_empty(), "un dresseur double a deux Pokémon")
	var mode := CoopBattleMode.against_trainer(trainer)
	check_eq(mode.build(service, [11, 22] as Array[int]), "", "coopération lancée")
	var engine := mode.engine
	check_eq(engine.sides.size(), 3, "deux joueurs et un dresseur")
	check(engine.sides[0].alliance == engine.sides[1].alliance and engine.sides[2].slot_count() == 2, "les deux joueurs sont alliés")
	check_eq(engine.sides[1].field_positions, [1] as Array[int], "le deuxième joueur occupe la deuxième place")
	var snap := engine.snapshot(1)
	check(snap["own_side"] == 1 and snap["pending_places"] == [0], "chaque joueur voit sa place")
	check(not snap["sides"][0]["team"][0].has("moves"), "un joueur ne voit pas les attaques de son allié")
	engine.take_events()
	engine.submit_action(slot_action(0, 0, 0, 2, 0))
	check(engine.turn == 1 and engine.needs_action(1), "le tour attend l'autre joueur")
	# Le premier adversaire tombe : chaque joueur gagne l'expérience de son Pokémon.
	engine.sides[2].active(0).hp = 1
	engine.sides[2].active(1).hp = 1
	engine.submit_action(slot_action(1, 0, 0, 2, 1))
	var gains := events_of(engine.take_events(), &"exp_gain")
	var sides_paid := {}
	for gain in gains:
		sides_paid[gain["pokemon"]["side"]] = gain["amount"]
	check(sides_paid.size() == 2 and sides_paid[0] == sides_paid[1], "chaque joueur gagne toute son expérience (%s)" % [sides_paid])
	check_eq(engine.outcome, BattleEngine.Outcome.WIN, "victoire en coopération")
	mode.conclude(service)
	check(service.players[11].money == 120 and service.players[22].money == 120, "chacun reçoit la récompense")


func _test_hand_over() -> void:
	var service := _service({11: [mon(CHARMANDER, 10, [SCRATCH])], 22: [mon(CHARMANDER, 10, [SCRATCH])]})
	var mode := CoopBattleMode.against_trainer(_trainer([mon(BULBASAUR, 10, [GROWL]), mon(BULBASAUR, 10, [GROWL])],
		TrainerData.Format.DOUBLE))
	mode.build(service, [11, 22] as Array[int])
	mode.engine.submit_action(slot_action(0, 0, 0))
	mode.on_peer_left(service, 22)
	check(not mode.engine.sides[1].is_human and mode.engine.sides[1].ai != null, "l'IA prend la place du joueur parti")
	check_eq(mode.engine.turn, 2, "le tour se résout sans attendre le joueur parti")
	check(not mode.side_of.has(22), "le joueur parti n'est plus dans le combat")


func _test_raid_mode() -> void:
	var players := {}
	for peer in [1, 2, 3]:
		players[peer] = [mon(CHARMANDER, 12, [SCRATCH])]
	var service := _service(players)
	var trainer := _trainer([mon(BULBASAUR, 15, [GROWL]), mon(BULBASAUR, 15, [GROWL])], TrainerData.Format.RAID, 50)
	var mode := RaidBattleMode.against_trainer(trainer)
	check(mode.build(service, [1] as Array[int]) != "", "un raid ne se joue pas seul")
	mode = RaidBattleMode.against_trainer(trainer)
	check_eq(mode.build(service, [1, 2, 3] as Array[int]), "", "raid à trois joueurs")
	var engine := mode.engine
	var boss := engine.sides[3]
	var base_hp := BattlePokemon.from_instance(trainer.team[0], 0, 0, engine.rules).max_hp
	check_eq(boss.active().max_hp, int(round(base_hp * 3.5)), "PV du boss x3,5 à trois joueurs")
	check(boss.is_boss and boss.slot_count() == 1, "le boss est seul sur le terrain")
	check_eq(engine.extra_actions.get(3, 0), 1, "une action de plus par tour")
	check_eq(boss.active().min_stage, -2, "le boss résiste aux baisses de statistiques")
	engine.change_stage(boss.active(), Stat.ATTACK, -6, false)
	check_eq(boss.active().stages[Stat.ATTACK], -2, "Attaque du boss bloquée à -2")
	var events := engine.take_events()
	check_eq(events_of(events, &"raid_wave").size(), 1, "première vague annoncée")
	# Un joueur éliminé : les autres continuent.
	engine.damage(engine.sides[0].active(), 999, &"move")
	engine._announce_faints()
	events = engine.take_events()
	check_eq(events_of(events, &"side_defeated").size(), 1, "le joueur sans Pokémon est éliminé")
	check(engine.phase != BattleEngine.Phase.FINISHED, "le raid continue avec les autres")
	# Première vague battue : le Pokémon suivant arrive, renforcé.
	boss.active().hp = 1
	for peer in [2, 3]:
		engine.submit_action(slot_action(peer - 1, 0, 0))
	events = engine.take_events()
	var waves := events_of(events, &"raid_wave")
	check(not waves.is_empty() and waves[-1]["index"] == 2, "deuxième vague")
	check_eq(boss.active().max_hp, int(round(base_hp * 3.5)), "le Pokémon suivant est renforcé aussi")
	# Tous éliminés : défaite.
	for side in [1, 2]:
		engine.damage(engine.sides[side].active(), 999, &"move")
	engine._announce_faints()
	engine._check_battle_over()
	check_eq(engine.outcome, BattleEngine.Outcome.LOSS, "raid perdu quand tous les joueurs sont éliminés")
	check_eq(engine.outcome_for(3), BattleEngine.Outcome.WIN, "victoire du point de vue du boss")


func _test_pvp_mode() -> void:
	var parties := {}
	for peer in [1, 2, 3, 4]:
		var pokemon := mon(CHARMANDER, 10, [SCRATCH])
		pokemon.current_hp = 5
		parties[peer] = [pokemon]
	var service := _service(parties)
	var mode := PvpBattleMode.create(PvpBattleMode.Format.TAG)
	check_eq(mode.build(service, [1, 2, 3, 4] as Array[int]), "", "2 contre 2 entre joueurs")
	var engine := mode.engine
	var alliances := engine.sides.map(func(s: BattleSide) -> int: return s.alliance)
	check_eq(alliances, [0, 0, 1, 1], "deux équipes de deux")
	check(engine.sides.all(func(s: BattleSide) -> bool: return s.is_human), "tous les camps sont des joueurs")
	check_eq(engine.sides[0].active().hp, engine.sides[0].active().max_hp, "on se bat avec des copies soignées")
	check(not engine.award_experience and engine.can_forfeit, "pas d'expérience, abandon possible")
	var item := ItemAction.new(&"potion", 0)
	item.side = 0
	check(engine.submit_action(item) != "", "pas d'objets entre joueurs")
	engine.damage(engine.sides[2].active(), 999, &"move")
	engine._announce_faints()
	check(engine.phase != BattleEngine.Phase.FINISHED, "un joueur K.O., son allié continue")
	var forfeit := RunAction.new()
	forfeit.side = 3
	forfeit.slot = 0
	check_eq(engine.submit_action(forfeit), "", "abandon accepté")
	for side in [0, 1]:
		engine.submit_action(slot_action(side, 0, 0))
	check_eq(engine.phase, BattleEngine.Phase.FINISHED, "l'abandon termine le combat")
	check(engine.outcome_for(0) == BattleEngine.Outcome.WIN and engine.outcome_for(3) == BattleEngine.Outcome.LOSS,
		"l'équipe qui abandonne perd")
	check_eq(parties[3][0].current_hp, 5, "l'équipe du joueur n'a pas changé")
	mode.conclude(service)
	# Simple et double : un joueur contre un autre.
	service = _service({1: [mon(CHARMANDER, 10), mon(CHARMANDER, 10)], 2: [mon(BULBASAUR, 10), mon(BULBASAUR, 10)]})
	mode = PvpBattleMode.create(PvpBattleMode.Format.DOUBLE)
	check_eq(mode.build(service, [1, 2] as Array[int]), "", "double entre joueurs")
	check(mode.engine.sides[0].slot_count() == 2 and mode.engine.sides[1].slot_count() == 2, "deux Pokémon chacun")
	check_eq(mode.layout(), &"double", "disposition double")


func _test_solo_modes() -> void:
	var service := _service({7: [mon(CHARMANDER, 10, [SCRATCH]), mon(CHARMANDER, 10, [SCRATCH])]})
	var mode := DoubleBattleMode.against_trainer(_trainer([mon(BULBASAUR, 5), mon(BULBASAUR, 5)], TrainerData.Format.DOUBLE))
	check_eq(mode.build(service, [7] as Array[int]), "", "combat double solo")
	check(mode.engine.sides[0].slot_count() == 2 and mode.engine.sides[0].is_human, "le joueur dirige deux places")
	# Un seul Pokémon en forme : une seule place.
	var tired := mon(CHARMANDER, 10)
	tired.current_hp = 0
	service = _service({7: [mon(CHARMANDER, 10), tired]})
	mode = DoubleBattleMode.against_trainer(_trainer([mon(BULBASAUR, 5), mon(BULBASAUR, 5)], TrainerData.Format.DOUBLE))
	mode.build(service, [7] as Array[int])
	check_eq(mode.engine.sides[0].slot_count(), 1, "un seul Pokémon en forme : une seule place")
	service = _service({7: [mon(CHARMANDER, 10)]})
	var wild := SingleBattleMode.against_wild(mon(BULBASAUR, 3), 4)
	check_eq(wild.build(service, [7] as Array[int]), "", "combat sauvage")
	check(wild.engine.is_wild and wild.engine.can_run and wild.engine.sides[0].balls_left == 4, "fuite et Balls permises")


func _test_battle_text_views() -> void:
	var sides := [{"name": "Léa", "alliance": 0, "actives": [0]}, {"name": "Tom", "alliance": 0, "actives": [0]},
		{"name": "Dresseur Test", "alliance": 1, "actives": [0, 1]}]
	var used := {"type": &"move_used", "move_name": "Griffe", "pokemon": {"side": 1, "name": "Salamèche"}}
	check_eq(BattleText.messages(used, 0, sides)[0], "Salamèche de Tom utilise Griffe !", "le Pokémon d'un allié est nommé avec son dresseur")
	used["pokemon"] = {"side": 2, "name": "Bulbizarre"}
	check_eq(BattleText.messages(used, 0, sides)[0], "Bulbizarre ennemi utilise Griffe !", "le Pokémon adverse est « ennemi »")
	check_eq(BattleText.messages(used, 2, sides)[0], "Bulbizarre utilise Griffe !", "vu par l'autre camp")
	var start := {"type": &"battle_start", "wild": false}
	check_eq(BattleText.messages(start, 0, sides)[0], "Dresseur Test veut se battre !", "annonce du dresseur")
	check_eq(BattleText.messages(start, 2, sides)[0], "Léa et Tom veulent se battre !", "vu du dresseur")
	var exp := {"type": &"exp_gain", "amount": 10, "pokemon": {"side": 1, "name": "Salamèche"}}
	check(BattleText.messages(exp, 0, sides).is_empty(), "l'expérience d'un allié ne s'affiche pas")
	check_eq(BattleText.messages(start, 0, ["Joueur", "Lyra"])[0], "Lyra veut se battre !", "combat simple : noms seuls")
