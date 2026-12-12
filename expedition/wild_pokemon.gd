class_name WildPokemon
extends RefCounted
## Pokémon sauvages et équipes des dresseurs d'expédition : une espèce de la zone (voir
## species_for), d'autant plus rare que sa forme finale est forte (RARITY_POWER), au bon niveau, sous la forme qu'elle aurait à ce niveau (évoluée ou non)
## tant que cette forme vit aussi dans la zone. Sans état (utilisable par les tests).

## Numéro de Pokédex maximal (générations 1 à 5).
const MAX_DEX := 649
## Niveau à partir duquel une évolution qui ne se fait pas par le niveau (pierre, échange,
## bonheur) est considérée comme faite.
const OTHER_EVOLUTION_LEVEL := 32
const MAX_TRIES := 12
const INDEX := "res://data/pokemon/index.json"
## Légendaires et fabuleux des générations 1 à 5 : jamais en expédition.
const LEGENDARY: Array[StringName] = [
	&"articuno", &"zapdos", &"moltres", &"mewtwo", &"mew",
	&"raikou", &"entei", &"suicune", &"lugia", &"ho_oh", &"celebi",
	&"regirock", &"regice", &"registeel", &"latias", &"latios", &"kyogre", &"groudon",
	&"rayquaza", &"jirachi", &"deoxys",
	&"uxie", &"mesprit", &"azelf", &"dialga", &"palkia", &"heatran", &"regigigas",
	&"giratina", &"cresselia", &"phione", &"manaphy", &"darkrai", &"shaymin", &"arceus",
	&"victini", &"cobalion", &"terrakion", &"virizion", &"tornadus", &"thundurus",
	&"reshiram", &"zekrom", &"landorus", &"kyurem", &"keldeo", &"meloetta", &"genesect",
]

## Rareté selon le total des stats de base de la forme finale : poids d'apparition
## (REFERENCE_TOTAL / total) ^ RARITY_POWER. Avec 400 et 4 : total 330 (Lovdisc) ≈ 2,2 ;
## 400 ≈ 1 ; 500 (Florizarre et la plupart des starters) ≈ 0,41 ; 540 (Léviator) ≈ 0,30 ;
## 600 (pseudo-légendaires) ≈ 0,20. Augmenter RARITY_POWER creuse l'écart.
const REFERENCE_TOTAL := 400.0
const RARITY_POWER := 4.0

static var _index := {}
static var _members_by_biome := {}  # id de la zone -> {id d'espèce: true}
static var _by_biome := {}  # id de la zone -> Array[PokemonSpecies] (une par famille)
static var _weights_by_biome := {}  # id de la zone -> PackedFloat32Array (poids cumulés)
static var _final_totals := {}  # id d'espèce -> total des stats de la forme finale


## Toutes les espèces de la zone, chaque forme comptée : celles qui ont un de ses types,
## plus ses ajouts, moins ses exclusions et les légendaires (dans la limite de MAX_DEX).
static func zone_species(biome: ExpeditionBiome) -> Dictionary:
	if _members_by_biome.has(biome.id):
		return _members_by_biome[biome.id]
	# L'index (écrit par tools/data/import_pokeapi.py) évite de charger les 649 espèces.
	var index := _load_index()
	var members := {}
	for id in index:
		var name := StringName(id)
		var entry: Dictionary = index[id]
		if int(entry["dex"]) > MAX_DEX or name in LEGENDARY or name in biome.excluded_species:
			continue
		var matches := name in biome.extra_species
		for type in biome.types:
			matches = matches or float(type) in entry["types"]
		if matches and PokemonSpecies.find(name) != null:
			members[name] = true
	_members_by_biome[biome.id] = members
	return members


## Familles de la zone, une entrée chacune (Salamèche, Reptincel et Dracaufeu n'en font
## qu'une) : sa première forme présente dans la zone, par numéro de Pokédex. La forme qui
## apparaît dépend ensuite du niveau de l'expédition (voir create).
static func species_for(biome: ExpeditionBiome) -> Array[PokemonSpecies]:
	if _by_biome.has(biome.id):
		return _by_biome[biome.id]
	var best := {}  # racine de la famille -> [stade, espèce]
	for id in zone_species(biome):
		var species := PokemonSpecies.find(id)
		var root := species
		var stage := 0
		while not String(root.evolves_from).is_empty():
			var previous := PokemonSpecies.find(root.evolves_from)
			if previous == null or previous.dex_number > MAX_DEX:
				break
			root = previous
			stage += 1
		if not best.has(root.id) or stage < best[root.id][0] \
				or (stage == best[root.id][0] and species.dex_number < best[root.id][1].dex_number):
			best[root.id] = [stage, species]
	var found: Array[PokemonSpecies] = []
	for root in best:
		found.append(best[root][1])
	found.sort_custom(func(a: PokemonSpecies, b: PokemonSpecies) -> bool: return a.dex_number < b.dex_number)
	_by_biome[biome.id] = found
	return found


## Un Pokémon de la zone au niveau `level`. Sa forme (toujours une espèce de la zone) est
## celle de sa famille au niveau `form_level` (celui de l'expédition) : toute une
## expédition ne montre qu'une forme par famille.
static func create(biome: ExpeditionBiome, level: int, rng: RandomNumberGenerator, form_level := -1) -> PokemonInstance:
	var pool := species_for(biome)
	if pool.is_empty():
		return null
	var allowed := zone_species(biome)
	var species: PokemonSpecies = null
	for i in MAX_TRIES:
		species = form_at_level(_pick(biome, pool, rng), level if form_level < 0 else form_level, allowed)
		if allowed.has(species.id):
			break
	return PokemonInstance.create(species, level, rng)


## Total des stats de base de la forme finale (la plus forte s'il y en a plusieurs, comme
## pour Évoli), dans la limite de MAX_DEX.
static func final_stat_total(species: PokemonSpecies) -> int:
	if _final_totals.has(species.id):
		return _final_totals[species.id]
	var total := species.base_hp + species.base_attack + species.base_defense \
		+ species.base_sp_attack + species.base_sp_defense + species.base_speed
	var best := 0
	for evolution in species.evolutions:
		var next := evolution.species()
		if next != null and next.dex_number <= MAX_DEX:
			best = maxi(best, final_stat_total(next))
	if best > 0:
		total = best
	_final_totals[species.id] = total
	return total


## Poids d'apparition d'une espèce (voir RARITY_POWER).
static func spawn_weight(species: PokemonSpecies) -> float:
	return pow(REFERENCE_TOTAL / maxi(final_stat_total(species), 1), RARITY_POWER)


## Une espèce de la zone, tirée selon son poids d'apparition.
static func _pick(biome: ExpeditionBiome, pool: Array[PokemonSpecies], rng: RandomNumberGenerator) -> PokemonSpecies:
	if not _weights_by_biome.has(biome.id):
		var cumulative := PackedFloat32Array()
		var sum := 0.0
		for species in pool:
			sum += spawn_weight(species)
			cumulative.append(sum)
		_weights_by_biome[biome.id] = cumulative
	var weights: PackedFloat32Array = _weights_by_biome[biome.id]
	var roll := rng.randf() * weights[weights.size() - 1]
	var i := weights.bsearch(roll, false)
	return pool[mini(i, pool.size() - 1)]


## Forme d'une espèce à un niveau : elle revient à sa forme précédente si elle est trop
## évoluée pour ce niveau, puis évolue tant que le niveau le permet. Avec `allowed` (ids
## des espèces de la zone), elle ne prend que des formes de la zone : Marill ne redevient
## pas Azurill à la lagune, Évoli devient Phyllali en forêt.
static func form_at_level(species: PokemonSpecies, level: int, allowed := {}) -> PokemonSpecies:
	var current := species
	while not String(current.evolves_from).is_empty():
		var previous := PokemonSpecies.find(current.evolves_from)
		if previous == null or previous.dex_number > MAX_DEX or level >= evolution_level(previous, current.id):
			break
		if not allowed.is_empty() and not allowed.has(previous.id):
			break
		current = previous
	var changed := true
	while changed:
		changed = false
		for evolution in current.evolutions:
			var next := evolution.species()
			if next == null or next.dex_number > MAX_DEX or level < evolution_level(current, next.id):
				continue
			if not allowed.is_empty() and not allowed.has(next.id):
				continue
			current = next
			changed = true
			break
	return current


## Niveau auquel `from` devient `to` (OTHER_EVOLUTION_LEVEL pour une pierre, un échange…).
static func evolution_level(from: PokemonSpecies, to: StringName) -> int:
	for evolution in from.evolutions:
		if evolution.species_id == to:
			if evolution.method == EvolutionData.Method.LEVEL and evolution.min_level > 0:
				return evolution.min_level
			return OTHER_EVOLUTION_LEVEL
	return 101


static func _load_index() -> Dictionary:
	if _index.is_empty() and FileAccess.file_exists(INDEX):
		_index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	return _index
