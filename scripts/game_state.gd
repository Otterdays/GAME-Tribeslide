extends Node

# GAMESTATE — persistent RPG / survival core
# Expandable: perks, weapons, survival stats

signal cores_changed(v)
signal health_changed(v)
signal perk_unlocked(id)
signal message(msg, color)

var cores: int = 0:
	set(v):
		cores = v
		emit_signal("cores_changed", cores)
var xp: int = 0
var level: int = 1

var max_health_base := 100
var max_energy_base := 100.0

# Expandable perk tree - data driven so you can add new perks by just adding an entry
# id : { name, desc, cost, max_level, effect }
var perk_defs := {
	"vitality": {"name":"VITALITY", "desc":"+25 Max HP", "cost":12, "max":5, "icon":"♥"},
	"thrusters": {"name":"THRUSTERS", "desc":"+18% Jet Efficiency & +4 Thrust", "cost":15, "max":5, "icon":"▲"},
	"slide": {"name":"SLIDE MASTERY", "desc":"+12% Ski Top Speed & Control", "cost":14, "max":5, "icon":"◢"},
	"overcharge": {"name":"OVERCHARGE", "desc":"+15% Weapon Damage", "cost":20, "max":5, "icon":"◆"},
	"survivalist": {"name":"SURVIVALIST", "desc":"+0.8 HP/s Regen + Hunger Resist", "cost":18, "max":3, "icon":"✦"},
	"scavenger": {"name":"SCAVENGER", "desc":"+25% Core Drops", "cost":10, "max":3, "icon":"⬡"},
}

var perks := {
	"vitality": 0,
	"thrusters": 0,
	"slide": 0,
	"overcharge": 0,
	"survivalist": 0,
	"scavenger": 0,
}

# Derived stats
func get_max_health() -> float:
	return max_health_base + perks["vitality"] * 25.0

func get_jet_mult() -> float:
	return 1.0 + perks["thrusters"] * 0.18

func get_jet_thrust() -> float:
	return 28.0 + perks["thrusters"] * 4.0

func get_slide_mult() -> float:
	return 1.0 + perks["slide"] * 0.12

func get_damage_mult() -> float:
	return 1.0 + perks["overcharge"] * 0.15

func get_regen() -> float:
	return perks["survivalist"] * 0.8

func get_scavenge_mult() -> float:
	return 1.0 + perks["scavenger"] * 0.25

func can_afford(id: String) -> bool:
	if not perk_defs.has(id): return false
	if perks[id] >= perk_defs[id]["max"]: return false
	return cores >= perk_defs[id]["cost"] + perks[id] * 4  # scaling cost

func perk_cost(id: String) -> int:
	var base = perk_defs[id]["cost"]
	return base + perks[id] * 4

func try_buy(id: String) -> bool:
	if not can_afford(id):
		emit_signal("message", "INSUFFICIENT CORES", Color(1,0.3,0.3))
		return false
	var c = perk_cost(id)
	cores -= c
	perks[id] += 1
	emit_signal("perk_unlocked", id)
	emit_signal("message", perk_defs[id]["name"] + " LVL " + str(perks[id]), Color(0.2,1,0.6))
	save_game()
	return true

func add_cores(amount: int):
	var mult = get_scavenge_mult()
	var final_amt = int(round(amount * mult))
	cores += final_amt
	xp += final_amt
	var needed = level * 40
	if xp >= needed:
		xp -= needed
		level += 1
		cores += 5 # level bonus
		emit_signal("message", "LEVEL UP! +5 CORES", Color(1,0.9,0.3))
	emit_signal("cores_changed", cores)
	save_game()

func save_game():
	var data = {"cores": cores, "xp": xp, "level": level, "perks": perks}
	var f = FileAccess.open("user://tribeslide_save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_game():
	if not FileAccess.file_exists("user://tribeslide_save.json"):
		return
	var f = FileAccess.open("user://tribeslide_save.json", FileAccess.READ)
	if not f: return
	var txt = f.get_as_text()
	f.close()
	var j = JSON.parse_string(txt)
	if j == null: return
	cores = j.get("cores", cores)
	xp = j.get("xp", xp)
	level = j.get("level", level)
	var p = j.get("perks", {})
	for k in p:
		if perks.has(k):
			perks[k] = int(p[k])

func _ready():
	load_game()
	# ensure signal after load
	cores_changed.emit(cores)

func reset_progress():
	cores = 0
	xp = 0
	level = 1
	for k in perks: perks[k] = 0
	save_game()
	emit_signal("message", "PROGRESS RESET", Color(1,0.5,0.2))
