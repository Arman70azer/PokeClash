class_name BattleText
extends RefCounted
## Textes affichés pendant le combat, à partir des évènements du moteur. Tout le texte
## du combat est ici : la logique n'en produit aucun.

const APPLIED := {
	&"poison": "%s est empoisonné !",
	&"toxic": "%s est gravement empoisonné !",
	&"burn": "%s est brûlé !",
	&"paralysis": "%s est paralysé ! Il aura du mal à attaquer !",
	&"sleep": "%s s'endort !",
	&"freeze": "%s est gelé !",
	&"leech_seed": "%s est infecté !",
}
const TICK := {
	&"poison": "%s souffre du poison !",
	&"toxic": "%s souffre du poison !",
	&"burn": "%s souffre de sa brûlure !",
	&"leech_seed": "Vampigraine draine l'énergie de %s !",
}
const BLOCKS := {
	&"paralysis": "%s est paralysé ! Il ne peut pas attaquer !",
	&"sleep": "%s dort profondément.",
	&"freeze": "%s est gelé !",
}
const CURED := {
	&"wake_up": "%s se réveille !",
	&"thaw": "%s n'est plus gelé !",
	&"cured": "%s est guéri !",
}


## Messages d'un évènement, vus par le joueur du camp `own_side`. `sides` : les camps de
## BattleEngine.snapshot (nom et alliance de chacun) ; un tableau de noms suffit pour un
## combat simple. Liste vide si l'évènement n'affiche rien.
static func messages(event: Dictionary, own_side: int, sides: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var view := _view(own_side, sides)
	var who := _who(event.get("pokemon", {}), view)
	match event["type"]:
		&"battle_start":
			if event.get("wild", false):
				pass  # annoncé à l'envoi du Pokémon sauvage
			else:
				var foes := _foe_names(view)
				if not foes.is_empty():
					out.append("%s %s se battre !" % [" et ".join(foes), "veulent" if foes.size() > 1 else "veut"])
		&"send_out":
			var pokemon: Dictionary = event["pokemon"]
			if pokemon["side"] == own_side:
				out.append("Go ! %s !" % pokemon["name"])
			elif event["info"].get("wild", false):
				out.append("Un %s sauvage apparaît !" % pokemon["name"])
			else:
				out.append("%s envoie %s !" % [event["info"]["side_name"], pokemon["name"]])
		&"withdraw":
			var pokemon: Dictionary = event["pokemon"]
			if pokemon["side"] == own_side:
				out.append("%s, reviens !" % pokemon["name"])
			else:
				out.append("%s rappelle %s !" % [_side_name(view, pokemon["side"]), pokemon["name"]])
		&"move_used":
			out.append("%s utilise %s !" % [who, event["move_name"]])
		&"move_missed":
			out.append("%s évite l'attaque !" % _who(event["target"], view))
		&"move_failed":
			out.append("Mais cela échoue !")
		&"no_effect":
			out.append("Ça n'affecte pas %s…" % _who(event["target"], view))
		&"critical_hit":
			out.append("Coup critique !")
		&"effectiveness":
			var target := _who(event.get("target", {}), view)
			var many := _is_multi(view)
			if event["value"] > 1.0:
				out.append("C'est super efficace sur %s !" % target if many else "C'est super efficace !")
			else:
				out.append("Ce n'est pas très efficace sur %s…" % target if many else "Ce n'est pas très efficace…")
		&"stat_change":
			var delta: int = event["delta"]
			var verb := ("monte" if delta > 0 else "baisse") + (" beaucoup" if absi(delta) >= 2 else "")
			out.append("%s de %s %s !" % [_stat_with_article(event["stat"]), who, verb])
		&"stat_unchanged":
			out.append("%s de %s ne peut plus %s !" % [_stat_with_article(event["stat"]), who,
				"monter" if event["rising"] else "baisser"])
		&"condition_applied":
			out.append(APPLIED.get(event["condition"], "%s est affecté !") % who)
		&"condition_failed":
			if event["reason"] == "immune":
				out.append("Ça n'affecte pas %s…" % _who(event["pokemon"], view))
			else:
				out.append("Mais cela échoue !")
		&"condition_tick":
			if TICK.has(event["condition"]):
				out.append(TICK[event["condition"]] % who)
		&"condition_blocks":
			out.append(BLOCKS.get(event["condition"], "%s ne peut pas attaquer !") % who)
		&"condition_cured":
			out.append(CURED.get(event["reason"], "%s est guéri !") % who)
		&"recoil":
			out.append("%s est blessé par le contrecoup !" % who)
		&"faint":
			out.append("%s est K.O. !" % who)
		&"item_used":
			if event["side"] == own_side:
				out.append("Vous utilisez %s !" % event["item_name"])
			else:
				out.append("%s utilise %s !" % [event["side_name"], event["item_name"]])
		&"hp_change":
			if event.get("cause", &"") == &"heal":
				out.append("%s récupère des PV !" % who)
		# L'expérience des Pokémon des autres joueurs ne s'affiche pas.
		&"exp_gain":
			if event["amount"] > 0 and _is_own(event["pokemon"], own_side):
				out.append("%s gagne %d points d'Exp. !" % [who, event["amount"]])
		&"level_up":
			if _is_own(event["pokemon"], own_side):
				out.append("%s monte au niveau %d !" % [who, event["level"]])
		&"move_learned":
			if _is_own(event["pokemon"], own_side):
				out.append("%s apprend %s !" % [who, event["move_name"]])
		&"move_offer":
			out.append("%s veut apprendre %s." % [event["name"], event["move_name"]])
			out.append("Mais %s connaît déjà quatre attaques." % event["name"])
		&"move_replaced":
			out.append("1, 2 et… Tadaaa !")
			out.append("%s oublie %s…" % [event["name"], event["old_move_name"]])
			out.append("…et apprend %s !" % event["move_name"])
		&"move_declined":
			out.append("%s n'a pas appris %s." % [event["name"], event["move_name"]])
		&"ball_thrown":
			out.append("Vous lancez une %s !" % event["item_name"])
		&"ball_escaped":
			out.append(["Oh non ! Le Pokémon s'est libéré !", "Raaah ! Ça y était presque !",
				"Aaaah ! Il s'en est fallu de peu !"][clampi(event["shakes"], 0, 2)])
			if event.get("balls_left", -1) >= 0:
				out.append("Il vous reste %d lancer%s." % [event["balls_left"], "s" if event["balls_left"] > 1 else ""])
		&"evolution":
			out.append("Quoi ? %s évolue !" % event["name"])
		&"run_success":
			out.append("Vous prenez la fuite !")
		&"run_failed":
			out.append("Impossible de fuir !")
		&"forfeit":
			if event["side"] == own_side:
				out.append("Vous abandonnez le combat.")
			else:
				out.append("%s abandonne le combat !" % event["side_name"])
		&"side_defeated":
			if event["side"] == own_side:
				out.append("Vous n'avez plus de Pokémon en état de se battre !")
			else:
				out.append("%s n'a plus de Pokémon en état de se battre !" % event["side_name"])
		&"raid_wave":
			if event["index"] == 1:
				out.append("Raid ! %s est renforcé !" % _who(event["pokemon"], view))
			else:
				out.append("Vague %d sur %d : %s est renforcé !" % [event["index"], event["total"], _who(event["pokemon"], view)])
		&"say":
			out.append(event["text"])
	return out


## Ce que le texte doit savoir des camps : le camp du joueur, l'alliance et le nom de
## chacun.
static func _view(own_side: int, sides: Array) -> Dictionary:
	var names := []
	var alliances := []
	var places := 0
	for i in sides.size():
		var side: Variant = sides[i]
		if side is Dictionary:
			names.append(side.get("name", ""))
			alliances.append(int(side.get("alliance", i)))
			places += maxi(1, side.get("actives", [0]).size())
		else:
			names.append(str(side))
			alliances.append(i)
			places += 1
	return {"own": own_side, "names": names, "alliances": alliances, "places": places}


static func _alliance(view: Dictionary, side: int) -> int:
	var alliances: Array = view["alliances"]
	return alliances[side] if side >= 0 and side < alliances.size() else side


static func _side_name(view: Dictionary, side: int) -> String:
	var names: Array = view["names"]
	return names[side] if side >= 0 and side < names.size() else ""


## Noms des camps adverses (dresseurs nommés seulement).
static func _foe_names(view: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var own_alliance := _alliance(view, view["own"])
	for i in view["names"].size():
		if _alliance(view, i) != own_alliance and not String(view["names"][i]).is_empty():
			found.append(view["names"][i])
	return found


## Plus d'un Pokémon par alliance (combat double, raid) : on précise qui est touché.
static func _is_multi(view: Dictionary) -> bool:
	return int(view["places"]) > 2


static func _is_own(pokemon: Dictionary, own_side: int) -> bool:
	return int(pokemon.get("side", own_side)) == own_side


## Nom d'un Pokémon tel qu'affiché : « Bulbizarre ennemi » pour l'adversaire, « Pikachu
## de Léa » pour celui d'un allié.
static func _who(pokemon: Dictionary, view: Dictionary) -> String:
	if pokemon.is_empty():
		return ""
	var pokemon_name: String = pokemon["name"]
	var side: int = pokemon.get("side", view["own"])
	if side == view["own"]:
		return pokemon_name
	if _alliance(view, side) != _alliance(view, view["own"]):
		return "%s ennemi" % pokemon_name
	return "%s de %s" % [pokemon_name, _side_name(view, side)]


static func _stat_with_article(stat: int) -> String:
	var stat_name := Stat.stat_name(stat)
	if stat_name.begins_with("A") or stat_name.begins_with("E"):
		return "L'%s" % stat_name
	return "La %s" % stat_name
