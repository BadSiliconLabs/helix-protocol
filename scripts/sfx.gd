class_name Sfx
extends Node
## Procedurally synthesised sound effects + simple voice pools.

const RATE := 22050

var streams := {}
var p2d: Array = []
var p3d: Array = []
var i2d := 0
var i3d := 0
var amb: AudioStreamPlayer
# --- music: ambient bed + a combat layer that fades in when you're hunted
const MRATE := 16000
const MLEN := 8.0
var music_amb: AudioStreamPlayer
var music_cbt: AudioStreamPlayer
var music_ready := false
var combat_mix := 0.0
var threat_t := 0.0
var _music_data: Array = []


func _ready() -> void:
	_gen()
	_load_bank()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		p2d.append(p)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 55.0
		add_child(p)
		p3d.append(p)
	amb = AudioStreamPlayer.new()
	amb.stream = streams["ambient"]
	amb.volume_db = -10.0
	add_child(amb)
	amb.play()
	set_volume(float(G.settings.vol))
	music_amb = AudioStreamPlayer.new()
	music_cbt = AudioStreamPlayer.new()
	add_child(music_amb)
	add_child(music_cbt)
	# synthesise off the main thread so startup isn't blocked
	WorkerThreadPool.add_task(_build_music)


func _build_music() -> void:
	var pad := _music_pad()
	var cbt := _music_combat()
	_music_data = [pad, cbt]
	call_deferred("_start_music")


func _start_music() -> void:
	music_amb.stream = _wav_rate(_music_data[0], MRATE, true)
	music_cbt.stream = _wav_rate(_music_data[1], MRATE, true)
	music_amb.play()
	music_cbt.play()
	music_ready = true
	set_music_volume(float(G.settings.get("music", 0.6)))


func set_music_volume(v: float) -> void:
	if not music_ready:
		return
	music_amb.volume_db = linear_to_db(maxf(v * 0.55, 0.0001))
	music_cbt.volume_db = linear_to_db(maxf(v * 0.7 * combat_mix, 0.0001))


func _process(dt: float) -> void:
	if not music_ready:
		return
	# threat: an alerted enemy near the player
	var threat := false
	if G.alive_player():
		var pp: Vector3 = G.player.global_position
		for e in G.enemies:
			if is_instance_valid(e) and e.alive and e.alerted and e.global_position.distance_to(pp) < 35.0:
				threat = true
				break
	threat_t = 4.0 if threat else maxf(0.0, threat_t - dt)
	var target := 1.0 if threat_t > 0.0 else 0.0
	combat_mix = move_toward(combat_mix, target, dt * (0.6 if target > combat_mix else 0.2))
	set_music_volume(float(G.settings.get("music", 0.6)))


## chord roots/tones for the 4-bar loop (Hz), quantised to whole cycles per loop
const CHORDS := [[110.0, 130.81, 164.81], [87.31, 110.0, 130.81], [73.42, 87.31, 110.0], [82.41, 103.83, 123.47]]


func _q(f: float) -> float:
	return roundf(f * MLEN) / MLEN


func _music_pad() -> PackedFloat32Array:
	var n := int(MLEN * MRATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var bar := MLEN / 4.0
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in n:
		var t := float(i) / MRATE
		var v := 0.0
		for k in 4:
			# wrapped local time so the loop seam is continuous
			var lt := fposmod(t - k * bar + 1.0, MLEN) - 1.0
			if lt < -0.6 or lt > bar + 0.6:
				continue
			var env := smoothstep(-0.6, 0.4, lt) * (1.0 - smoothstep(bar - 0.2, bar + 0.6, lt))
			var ch: Array = CHORDS[k]
			for f0 in ch:
				var f := _q(float(f0))
				var f2 := _q(float(f0) * 1.006)
				v += (fmod(t * f, 1.0) + fmod(t * f2, 1.0) - 1.0) * 0.16 * env
			v += sin(TAU * _q(float(ch[0]) * 0.5) * t) * 0.32 * env
		# soft chiptune arpeggio over the chords
		var step := int(t * 4.0)
		var st := t * 4.0 - step
		var chord: Array = CHORDS[int(t / bar) % 4]
		var af := _q(float(chord[step % 3]) * 4.0)
		var sq := 1.0 if fmod(t * af, 1.0) < 0.5 else -1.0
		v += sq * 0.05 * exp(-st * 5.0) * (0.6 + 0.4 * sin(TAU * t / MLEN))
		lp += 0.22 * (v - lp)
		out[i] = clampf(lp * 0.7, -1.0, 1.0)
	return out


func _music_combat() -> PackedFloat32Array:
	var n := int(MLEN * MRATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var beat := 0.5
	var bar := MLEN / 4.0
	var lp := 0.0
	for i in n:
		var t := float(i) / MRATE
		var bt := fmod(t, beat)
		var bi := int(t / beat)
		var v := 0.0
		# kick every beat
		v += sin(TAU * (50.0 + 90.0 * exp(-bt * 30.0)) * bt) * exp(-bt * 9.0) * 0.55
		# snare on 2 and 4
		if bi % 2 == 1:
			v += (randf() * 2.0 - 1.0) * exp(-bt * 16.0) * 0.32
		# hats on 8ths
		var ht := fmod(t, beat * 0.5)
		v += (randf() * 2.0 - 1.0) * exp(-ht * 70.0) * 0.08
		# driving bass, 8ths on the chord root
		var chord: Array = CHORDS[int(t / bar) % 4]
		var bf := _q(float(chord[0]))
		var saw := fmod(t * bf, 1.0) * 2.0 - 1.0
		lp += 0.08 * (saw - lp)
		v += lp * 0.45 * (0.55 + 0.45 * exp(-ht * 8.0))
		out[i] = clampf(v * 0.75, -1.0, 1.0)
	return out


func _wav_rate(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var w := _wav(samples, loop)
	w.mix_rate = rate
	return w


func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


## Recorded takes (SoundBank) replace the generated sounds where they exist;
## each play picks one of the takes at random.
var takes := {}
## per-sound level trims for the recordings (dB), against the old synth levels
## the synthesised sounds that remain are softened
const SYNTH_TRIM := {"warden_pain": -7.0, "warden_die": -6.0, "tether_punt": -4.0, "tether_grab": -5.0, "tether_drop": -5.0,
	"tether_dry": -5.0, "alarm": -6.0, "radio": -4.0, "saw_cut": -6.0, "lance": -5.0, "slowmo_in": -4.0, "slowmo_out": -4.0, "hit": -3.0, "headshot": -3.0}
const TRIM := {"pistol": -3.0, "smg": -4.0, "shotgun": -3.0, "eshot": -5.0, "explode": -1.0, "step": 2.0, "wade": 1.0}


func _load_bank() -> void:
	for key in SoundBank.BANK:
		var list: Array = []
		for path in SoundBank.BANK[key]:
			if ResourceLoader.exists(path):
				list.append(load(path))
		if not list.is_empty():
			takes[key] = list
			streams[key] = list[0]


func play(snd: String, pos = null, vol := 0.0, pr := 0.08) -> void:
	if not streams.has(snd):
		return
	var stream: AudioStream = streams[snd]
	if takes.has(snd):
		var list: Array = takes[snd]
		stream = list[randi() % list.size()]
		vol += float(TRIM.get(snd, 0.0))
		# one recording per sound: vary it only slightly, so repeats sound
		# like the same gun / the same thing
		pr = minf(pr, 0.035)
	else:
		vol += float(SYNTH_TRIM.get(snd, 0.0))
	if pos == null:
		var p: AudioStreamPlayer = p2d[i2d]
		i2d = (i2d + 1) % p2d.size()
		p.stream = stream
		p.volume_db = vol
		p.pitch_scale = 1.0 + randf_range(-pr, pr)
		p.play()
	else:
		var p: AudioStreamPlayer3D = p3d[i3d]
		i3d = (i3d + 1) % p3d.size()
		p.stream = stream
		p.volume_db = vol
		p.pitch_scale = 1.0 + randf_range(-pr, pr)
		p.global_position = pos
		p.play()


# ----------------------------------------------------------- synthesis ----

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	s.data = b
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


func _buf(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	return out


## Gunshot-like: filtered noise burst + pitch-dropping low thump.
func _shot(dur: float, lp0: float, lp1: float, thump: float, thump_amt: float, decay: float, gain: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var y := 0.0
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var env := exp(-t * decay)
		var cut := lerpf(lp0, lp1, t / dur)
		var a := 1.0 - exp(-TAU * cut / RATE)
		y += a * ((randf() * 2.0 - 1.0) - y)
		ph += TAU * thump * (1.0 - t / dur * 0.6) / RATE
		var crack := (randf() * 2.0 - 1.0) * exp(-t * 400.0) * 0.6
		out[i] = (y * 1.8 + sin(ph) * thump_amt * exp(-t * decay * 0.6) + crack) * env * gain
	return out


func _clicks(times: Array, gain: float) -> PackedFloat32Array:
	var out := _buf(float(times.back()) + 0.06)
	for st in times:
		var start := int(float(st) * RATE)
		for i in int(0.04 * RATE):
			if start + i >= out.size():
				break
			var t := float(i) / RATE
			var v := (randf() * 2.0 - 1.0) * exp(-t * 260.0) + signf(sin(TAU * 2300.0 * t)) * 0.35 * exp(-t * 180.0)
			out[start + i] += v * gain
	return out


func _beep(freqs: Array, seg: float) -> PackedFloat32Array:
	var out := _buf(seg * freqs.size() + 0.02)
	for n in freqs.size():
		var f: float = freqs[n]
		var start := int(seg * n * RATE)
		for i in int(seg * RATE):
			var t := float(i) / RATE
			var env := minf(1.0, t * 200.0) * exp(-t * 18.0)
			out[start + i] += signf(sin(TAU * f * t)) * 0.28 * env
	return out


func _sweep(f0: float, f1: float, dur: float, gain: float, noisy: bool) -> PackedFloat32Array:
	var out := _buf(dur)
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var k := t / dur
		var f := f0 * pow(f1 / f0, k)
		ph += TAU * f / RATE
		var v := sin(ph) + 0.35 * sin(ph * 2.0)
		if noisy:
			v += (randf() * 2.0 - 1.0) * 0.4
		out[i] = v * gain * minf(1.0, t * 80.0) * (1.0 - k)
	return out


func _growl(dur: float, f: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var ph := 0.0
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var k := t / dur
		var ff := f * (1.0 + 0.12 * sin(TAU * 7.0 * t) + 0.25 * (1.0 - k))
		ph += ff / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var rough := 0.6 + 0.4 * randf()
		y += 0.25 * (saw * rough - y)
		out[i] = y * 0.9 * sin(PI * k) * (0.7 + 0.3 * sin(TAU * 3.0 * t))
	return out


func _radio() -> PackedFloat32Array:
	var out := _buf(0.5)
	for i in out.size():
		var t := float(i) / RATE
		var v := (randf() * 2.0 - 1.0) * 0.18
		if t < 0.08 or (t > 0.3 and t < 0.38):
			var tt := fmod(t, 0.3)
			v += signf(sin(TAU * (1100.0 + tt * 6000.0) * t)) * 0.22
		elif t >= 0.1 and t < 0.28:
			v += sin(TAU * 420.0 * t) * sin(TAU * 31.0 * t) * 0.3 + (randf() * 2.0 - 1.0) * 0.15
		out[i] = v * 0.8
	return out


func _crunch() -> PackedFloat32Array:
	var out := _buf(0.5)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var burst := 1.0 if hsh_t(i / 220) > 0.45 else 0.25
		y += 0.35 * ((randf() * 2.0 - 1.0) - y)
		out[i] = y * burst * exp(-t * 7.0) * 1.3 + sin(TAU * 90.0 * t) * exp(-t * 25.0) * 0.5
	return out


## Wet paint burst: a soft pop and a gloopy low-passed splash.
func _splat() -> PackedFloat32Array:
	var out := _buf(0.45)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.12 * ((randf() * 2.0 - 1.0) - y)
		out[i] = y * exp(-t * 9.0) * 2.2 + sin(TAU * (140.0 - t * 120.0) * t) * exp(-t * 18.0) * 0.6
	return out


## Thin paint squirting out of a hole (looped while leaking).
func _drip() -> PackedFloat32Array:
	var out := _buf(0.12)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.3 * ((randf() * 2.0 - 1.0) - y)
		out[i] = (y * 0.5 + sin(TAU * 700.0 * t * (1.0 - t * 3.0)) * 0.4) * exp(-t * 40.0)
	return out


## Water: a hollow plunge, then bubbling and droplets.
func _splash(dur: float, body: float) -> PackedFloat32Array:
	var out := _buf(dur)
	var y := 0.0
	var y2 := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := randf() * 2.0 - 1.0
		y += 0.08 * (w - y)
		y2 += 0.5 * (w - y2)
		var plunge := sin(TAU * (180.0 - t * 140.0) * t) * exp(-t * 14.0) * body
		var drops := 0.0
		if hsh_t(i / 300) > 0.82:
			drops = sin(TAU * (900.0 + hsh_t(i / 300 + 9) * 1400.0) * t) * 0.25
		out[i] = (y * 2.4 * exp(-t * 5.0) + y2 * 0.35 * exp(-t * 9.0) + plunge + drops * exp(-t * 4.0)) * 0.8
	return out


func _gasp() -> PackedFloat32Array:
	var out := _buf(0.5)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.25 * ((randf() * 2.0 - 1.0) - y)
		out[i] = y * sin(PI * clampf(t / 0.45, 0.0, 1.0)) * 0.9
	return out


func hsh_t(i: int) -> float:
	return TexGen.hsh(i, 7, 3)


func _door() -> PackedFloat32Array:
	var out := _buf(0.8)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.08 * ((randf() * 2.0 - 1.0) - y)
		var hiss := y * 2.0 * minf(1.0, t * 12.0) * maxf(0.0, 1.0 - t / 0.6)
		var hum := sin(TAU * 70.0 * t) * 0.25 * maxf(0.0, 1.0 - t / 0.6)
		var thunk := 0.0
		if t > 0.58:
			thunk = sin(TAU * 55.0 * (t - 0.58)) * exp(-(t - 0.58) * 20.0) * 0.8
		out[i] = (hiss + hum + thunk) * 0.6
	return out


func _drone() -> AudioStreamWAV:
	var out := _buf(4.0)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.01 * ((randf() * 2.0 - 1.0) - y)
		var v := sin(TAU * 55.0 * t) * 0.22 + sin(TAU * 82.5 * t) * 0.12
		v += sin(TAU * 110.0 * t) * 0.07 * (0.5 + 0.5 * sin(TAU * 0.25 * t))
		v += y * 1.5
		out[i] = v * 0.5
	return _wav(out, true)


## Bright metallic ping (inharmonic partials) for hit confirmation.
func _ping(f: float, dur: float, gain: float) -> PackedFloat32Array:
	var out := _buf(dur)
	for i in out.size():
		var t := float(i) / RATE
		var env := exp(-t * 6.0 / dur)
		out[i] = (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.76 * t) + 0.25 * sin(TAU * f * 5.4 * t)) * env * gain
	return out


func _clang() -> PackedFloat32Array:
	var out := _ping(430.0, 0.3, 0.3)
	for i in mini(out.size(), int(0.03 * RATE)):
		out[i] += (randf() * 2.0 - 1.0) * 0.5 * (1.0 - float(i) / (0.03 * RATE))
	return out


func _punt() -> PackedFloat32Array:
	var out := _shot(0.45, 2200.0, 150.0, 55.0, 1.0, 7.0, 0.9)
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		ph += TAU * (900.0 - t * 1600.0) / RATE
		out[i] += sin(ph) * 0.25 * exp(-t * 14.0)
	return out


## Loopable 1 s hum: all frequencies are whole multiples of 1 Hz.
func _hum() -> AudioStreamWAV:
	var out := _buf(1.0)
	for i in out.size():
		var t := float(i) / RATE
		var saw := fmod(t * 110.0, 1.0) * 2.0 - 1.0
		var v := saw * 0.12 + sin(TAU * 220.0 * t) * 0.15 + sin(TAU * 333.0 * t) * 0.06
		out[i] = v * (0.75 + 0.25 * sin(TAU * 6.0 * t))
	return _wav(out, true)


## Metallic grinding whine + wet tearing noise.
func _saw_cut() -> PackedFloat32Array:
	var out := _buf(0.45)
	var y := 0.0
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var env := minf(1.0, t * 60.0) * exp(-t * 6.0)
		y += 0.4 * ((randf() * 2.0 - 1.0) - y)
		ph += TAU * (1900.0 - t * 1400.0) / RATE
		var whine := signf(sin(ph)) * 0.18 + sin(ph * 1.5) * 0.12
		out[i] = (y * 0.7 + whine) * env
	return out


func _gib() -> PackedFloat32Array:
	var out := _buf(0.35)
	var y := 0.0
	for i in out.size():
		var t := float(i) / RATE
		y += 0.15 * ((randf() * 2.0 - 1.0) - y)
		var burst := 1.0 if TexGen.hsh(i / 300, 3, 9) > 0.4 else 0.3
		out[i] = (y * 2.2 * burst + sin(TAU * 80.0 * t) * 0.4) * exp(-t * 9.0)
	return out


func _lance() -> PackedFloat32Array:
	var out := _shot(0.7, 4000.0, 300.0, 70.0, 1.0, 5.0, 0.9)
	var ph := 0.0
	for i in out.size():
		var t := float(i) / RATE
		ph += TAU * (2400.0 - t * 2800.0) / RATE
		out[i] += (signf(sin(ph)) * 0.15 + sin(ph * 0.5) * 0.2) * exp(-t * 5.0)
	return out


func _gen() -> void:
	streams["pistol"] = _wav(_shot(0.24, 6500.0, 500.0, 110.0, 0.7, 17.0, 0.85))
	streams["smg"] = _wav(_shot(0.14, 7500.0, 900.0, 140.0, 0.5, 26.0, 0.7))
	streams["shotgun"] = _wav(_shot(0.5, 5000.0, 220.0, 65.0, 1.0, 8.0, 0.95))
	streams["eshot"] = _wav(_shot(0.18, 8500.0, 1600.0, 190.0, 0.35, 20.0, 0.65))
	streams["explode"] = _wav(_shot(1.5, 2600.0, 110.0, 42.0, 1.0, 3.0, 1.0))
	streams["impact"] = _wav(_shot(0.05, 9000.0, 3000.0, 900.0, 0.2, 60.0, 0.35))
	streams["step"] = _wav(_shot(0.08, 900.0, 300.0, 75.0, 0.4, 42.0, 0.45))
	streams["splash"] = _wav(_splash(0.9, 0.6))
	streams["wade"] = _wav(_splash(0.3, 0.2))
	streams["gasp"] = _wav(_gasp())
	streams["swipe"] = _wav(_shot(0.22, 1500.0, 4500.0, 0.0, 0.0, 9.0, 0.45))
	streams["break"] = _wav(_crunch())
	streams["reload"] = _wav(_clicks([0.0, 0.35, 0.85], 0.8))
	streams["empty"] = _wav(_clicks([0.0], 0.55))
	streams["switch"] = _wav(_clicks([0.0, 0.12], 0.55))
	streams["click"] = _wav(_clicks([0.0], 0.4))
	streams["splat"] = _wav(_splat())
	streams["whoosh"] = _wav(_sweep(900.0, 180.0, 0.28, 0.35, true))
	streams["drip"] = _wav(_drip())
	streams["pickup"] = _wav(_beep([880.0, 1320.0], 0.07))
	streams["armor"] = _wav(_beep([520.0, 780.0, 1040.0], 0.06))
	streams["hurt"] = _wav(_sweep(230.0, 90.0, 0.25, 0.5, true))
	streams["door"] = _wav(_door())
	streams["husk_alert"] = _wav(_growl(0.75, 95.0))
	streams["husk_pain"] = _wav(_growl(0.3, 150.0))
	streams["husk_die"] = _wav(_growl(1.0, 70.0))
	streams["radio"] = _wav(_radio())
	streams["warden_pain"] = _wav(_sweep(520.0, 300.0, 0.14, 0.4, true))
	streams["warden_die"] = _wav(_sweep(650.0, 70.0, 0.6, 0.45, true))
	streams["hit"] = _wav(_ping(1500.0, 0.05, 0.25))
	streams["headshot"] = _wav(_ping(2400.0, 0.22, 0.35))
	streams["bounce"] = _wav(_shot(0.06, 5000.0, 2000.0, 300.0, 0.3, 50.0, 0.4))
	streams["heart"] = _wav(_sweep(70.0, 45.0, 0.16, 0.7, false))
	streams["checkpoint"] = _wav(_beep([660.0, 990.0, 1320.0], 0.09))
	streams["thud_wood"] = _wav(_shot(0.14, 1400.0, 300.0, 120.0, 0.6, 30.0, 0.7))
	streams["thud_soft"] = _wav(_shot(0.1, 900.0, 300.0, 90.0, 0.3, 40.0, 0.5))
	streams["thud_concrete"] = _wav(_shot(0.12, 3000.0, 600.0, 160.0, 0.5, 35.0, 0.7))
	streams["thud_metal"] = _wav(_clang())
	streams["thud_flesh"] = _wav(_shot(0.16, 700.0, 150.0, 65.0, 0.8, 22.0, 0.7))
	streams["tether_punt"] = _wav(_punt())
	streams["tether_grab"] = _wav(_sweep(260.0, 900.0, 0.18, 0.4, true))
	streams["tether_drop"] = _wav(_sweep(700.0, 220.0, 0.15, 0.35, true))
	streams["tether_dry"] = _wav(_sweep(500.0, 380.0, 0.08, 0.3, true))
	streams["tether_hum"] = _hum()
	streams["saw_cut"] = _wav(_saw_cut())
	streams["gib"] = _wav(_gib())
	streams["saw_embed"] = _wav(_clang())
	streams["lance"] = _wav(_lance())
	streams["slowmo_in"] = _wav(_sweep(600.0, 90.0, 0.6, 0.45, false))
	streams["slowmo_out"] = _wav(_sweep(90.0, 600.0, 0.4, 0.35, false))
	streams["ambient"] = _drone()
	streams["alarm"] = _wav(_beep([880.0, 620.0, 880.0, 620.0, 880.0, 620.0], 0.2))
	streams["rumble"] = _wav(_shot(2.2, 380.0, 55.0, 28.0, 1.0, 1.2, 1.0))
