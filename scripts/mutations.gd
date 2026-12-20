class_name Mutations
extends RefCounted
## The Helix: DNA edits bought with gene samples at Helix Sequencer stations.
## Mostly abilities that change how a run plays; a few plain stat boosts.
##
##   active:  true = gets an on-screen ability button (key in "key")
##   stack:   how many times it can be taken

const DEFS := {
	"graft": {"name": "KINETIC GRAFT", "active": true, "button": "GRAFT", "key": "F", "stack": 1,
		"desc": "Tether nerves grown into your arm. Grab and launch objects while holding any gun. Takes no slot."},
	"lance": {"name": "OCULAR LANCE", "active": true, "button": "LANCE", "key": "V", "stack": 1,
		"desc": "Arm it, then FIRE: one huge piercing beam from your eye. 8 s to recharge."},
	"slow": {"name": "REFLEX OVERCLOCK", "active": true, "button": "SLOW", "key": "C", "stack": 1,
		"desc": "Adrenal burst: the world crawls at 1/5 speed for 7 s while you move and shoot at full speed."},
	"storage": {"name": "STORAGE GLAND", "active": false, "stack": 2,
		"desc": "Grow an extra carrying organ: the tether holds one more object in orbit."},
	"double_jump": {"name": "SPRING TENDONS", "active": false, "stack": 1,
		"desc": "Jump again in mid-air."},
	"high_jump": {"name": "HOLLOW BONES", "active": false, "stack": 1,
		"desc": "Lighter skeleton: jump much higher."},
	"echo": {"name": "ECHO SENSE", "active": false, "stack": 1,
		"desc": "Hear heartbeats through walls: enemies are marked on screen."},
	"second_heart": {"name": "SECOND HEART", "active": false, "stack": 1,
		"desc": "Survive one lethal hit with 40 health. Regrows at each checkpoint."},
	"toxic": {"name": "TOXIC BLOOD", "active": false, "stack": 1,
		"desc": "Anything that hits you in melee takes heavy poison damage."},
	"pheromone": {"name": "PHEROMONE MASK", "active": false, "stack": 1,
		"desc": "Enemies notice you much later and hear your gunfire from half as far."},
	"regen": {"name": "REGENERATIVE TISSUE", "active": false, "stack": 1,
		"desc": "Out of combat, slowly heal up to 60 health."},
	"chitin": {"name": "CHITIN PLATING", "active": false, "stack": 1,
		"desc": "Suit charge cap 150 and 20% less damage taken."},
	"adrenal": {"name": "ADRENAL GLAND", "active": false, "stack": 1,
		"desc": "Sprint faster and reload 30% quicker."},
	# --- Kinetic Tether mutations
	"overcharge": {"name": "OVERCHARGE", "active": false, "stack": 1,
		"desc": "Hold FIRE on a held object to charge the tether: release to launch it up to twice as fast."},
	"barrage": {"name": "BARRAGE", "active": true, "button": "BARRAGE", "key": "X", "stack": 1,
		"desc": "Fire everything the tether holds at the crosshair, one after another. 6 s to recharge."},
	"recall": {"name": "RECALL", "active": false, "stack": 1,
		"desc": "Launched objects fly back into your orbit after they hit (if there's room)."},
	"kinetic_shield": {"name": "KINETIC SHIELD", "active": false, "stack": 1,
		"desc": "Objects in your orbit swat enemy bullets out of the air: the more you hold, the safer you are."},
	"repulse": {"name": "REPULSE", "active": true, "button": "REPULSE", "key": "Z", "stack": 1,
		"desc": "A kinetic shockwave hurls everything around you away and knocks enemies flat. 8 s to recharge."},
}

const ORDER := ["graft", "lance", "slow", "storage", "double_jump", "high_jump", "echo",
	"second_heart", "toxic", "pheromone", "regen", "chitin", "adrenal",
	"overcharge", "barrage", "recall", "kinetic_shield", "repulse"]
## the active ones, in on-screen button order
const ACTIVE := ["graft", "lance", "slow", "barrage", "repulse"]

const BASE_COST := 3
const COST_STEP := 2


static func cost(owned_count: int) -> int:
	return BASE_COST + COST_STEP * owned_count


## Mutations a player can still take, given what they own ({id: stacks}).
static func available(owned: Dictionary) -> Array:
	var out := []
	for id in ORDER:
		if int(owned.get(id, 0)) < int(DEFS[id].stack):
			out.append(id)
	return out


## Pick `n` random offers the player can still take.
static func roll(owned: Dictionary, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := available(owned)
	var out := []
	while out.size() < n and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out
