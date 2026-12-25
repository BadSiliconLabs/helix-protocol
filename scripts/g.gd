extends Node
## Global game state (autoload "G").

const L_WORLD := 1
const L_PLAYER := 2
const L_ENEMY := 4
const L_PROP := 8
const L_DEBRIS := 16
## flying sawblades: nothing else has this in its mask, so they slice through
## enemies/bodies (a pair collides if EITHER side's mask matches)
const L_BLADE := 32
## Ooze bodies: shots and the tether hit them, but nothing is blocked by
## them (you wade into the jelly)
const L_OOZE := 64

var main = null
var level = null
var player = null
var fx = null
var sfx = null
var hud = null
## the human enemies' squad coordinator (Squad), one per loaded world
var squad = null
var enemies: Array = []
var kills := 0
var touch_mode := false
# sandbox cheats
## tests: keep running when the window loses focus
var no_autopause := false
var god := false
## spectator levels: you watch (ghost mode), monsters and soldiers fight everywhere
var spectator := false
## story levels: the script / quest runner (null elsewhere)
var story = null
## debug: fly through walls, unseen and untouchable, still able to use your
## weapons and the tether (for watching the enemies interact)
var ghost := false:
	set(v):
		ghost = v
		if player != null and is_instance_valid(player):
			player.apply_ghost()
var inf_ammo := false
var ai_off := false
var settings := {"sens": 1.0, "res": 0.75, "fov": 80.0, "vol": 0.8,
	"aim_slow": 0.0, "ui": 1.0, "vibe": true, "fps": false, "music": 0.6,
	"light": "dynamic", "hud": 0.75, "tex": "hd", "ooze_sdf": true, "autores": true, "laser": true, "aa": "4x", "gfx": 1}


func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	load_settings()


func load_settings() -> void:
	var cf := ConfigFile.new()
	var mobile := OS.has_feature("mobile")
	if mobile:
		settings.aa = "2x"
	var had := cf.load("user://settings.cfg") == OK
	if had:
		for k in settings.keys():
			settings[k] = cf.get_value("s", k, settings[k])
	# graphics defaults moved on (v3.22): full resolution on desktop, a bit
	# more on phones (auto resolution still drops it when frames run slow)
	if int(settings.get("gfx", 1)) < 2:
		settings.gfx = 2
		settings.res = 0.8 if mobile else 1.0
		if had:
			save_settings()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings.keys():
		cf.set_value("s", k, settings[k])
	cf.save("user://settings.cfg")


func vibrate(ms: int) -> void:
	if settings.vibe and touch_mode:
		Input.vibrate_handheld(ms)


func alive_player() -> bool:
	return player != null and is_instance_valid(player) and player.alive
