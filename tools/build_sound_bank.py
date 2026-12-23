# Build res://sounds/ from the downloaded CC0 / CC-BY packs.
# usage: python3 -I build_bank.py <dl dir> <project dir>
import subprocess, sys, os, re, glob, json
DL, PROJ = sys.argv[1], sys.argv[2]
OUT = os.path.join(PROJ, "sounds")
os.makedirs(OUT, exist_ok=True)

def find(name):
    hits = glob.glob(os.path.join(DL, "**", name), recursive=True)
    if not hits:
        raise SystemExit("missing " + name)
    return hits[0]

def onsets(path, thresh=-35, mind=0.08):
    """start times of sounds separated by silence"""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", f"silencedetect=n={thresh}dB:d={mind}", "-f", "null", "-"], capture_output=True, text=True)
    ends = [float(x) for x in re.findall(r"silence_end: ([0-9.]+)", r.stderr)]
    starts = [float(x) for x in re.findall(r"silence_start: ([0-9.]+)", r.stderr)]
    segs = []
    t0 = 0.0 if not starts or starts[0] > 0.02 else None
    if t0 is not None:
        segs.append((0.0, starts[0] if starts else 99))
    for e in ends:
        nxt = [s for s in starts if s > e]
        segs.append((e, nxt[0] if nxt else 99))
    return [(a, b) for a, b in segs if b - a > 0.05]

def make(key, src, idx, start=0.0, dur=None, maxdur=2.0, loud=-18.0, pitch=1.0, lowpass=None, fade=0.04):
    dst = os.path.join(OUT, f"{key}_{idx}.ogg")
    d = min(dur if dur else maxdur, maxdur)
    af = [f"atrim=start={start}:duration={d}", "asetpts=PTS-STARTPTS"]
    if pitch != 1.0:
        af += [f"asetrate=44100*{pitch}", "aresample=44100"]
    if lowpass:
        af.append(f"lowpass=f={lowpass}")
    af += [f"afade=t=out:st={max(0.0, d / pitch - fade)}:d={fade}", f"loudnorm=I={loud}:TP=-2:LRA=11", "aresample=44100"]
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", src, "-ac", "1", "-af", ",".join(af), "-c:a", "libvorbis", "-q:a", "4", dst], check=True)
    return dst

bank = {}
def add(key, path):
    bank.setdefault(key, []).append("res://sounds/" + os.path.basename(path))

def shots(key, name, n, maxdur, loud, pitch=1.0, lowpass=None):
    src = find(name)
    segs = onsets(src) or [(0.0, maxdur)]
    for i, (a, b) in enumerate(segs[:n]):
        add(key, make(key, src, i + 1, max(0.0, a - 0.005), b - a + 0.15, maxdur, loud, pitch, lowpass))

def files(key, names, maxdur=1.5, loud=-20.0, pitch=1.0, lowpass=None):
    for i, nm in enumerate(names):
        add(key, make(key, find(nm), i + 1, 0.0, None, maxdur, loud, pitch, lowpass))

# guns
shots("pistol", "cz.wav", 3, 0.6, -14.0)
shots("smg", "22_Pistol.wav", 3, 0.35, -15.0, 1.05)
files("shotgun", ["shotty.wav"], 0.9, -13.0)
shots("eshot", "sks.wav", 3, 0.55, -16.0, 1.08, 6000)
files("reload", ["gunreload1.wav"], 1.6, -22.0)
files("pump", ["Rack.mp3"], 1.2, -22.0)
# blasts and impacts
files("explode", ["explosion_01.ogg", "explosion_02.ogg", "explosion.ogg"], 2.0, -12.0)
files("rumble", ["explosion_01.ogg"], 2.4, -16.0, 0.6, 900)
files("impact", ["bfh1_rock_hit_01.ogg", "bfh1_hit_01.ogg", "bfh1_hit_02.ogg"], 0.4, -24.0, 1.2)
files("bounce", ["bfh1_metal_hit_01.ogg", "bfh1_metal_hit_02.ogg", "bfh1_metal_hit_03.ogg"], 0.6, -22.0)
files("thud_wood", ["wood_hit_01.ogg", "wood_hit_03.ogg", "wood_hit_05.ogg", "wood_hit_07.ogg"], 0.6, -20.0)
files("thud_metal", ["metal_hit_01.ogg", "metal_hit_02.ogg", "metal_hit_03.ogg", "metal_hit_04.ogg"], 0.9, -20.0)
files("saw_embed", ["metal_hit_05.ogg"], 0.9, -20.0)
files("thud_concrete", ["bfh1_rock_falling_01.ogg", "bfh1_rock_falling_02.ogg", "bfh1_hit_03.ogg"], 0.6, -20.0)
files("thud_soft", ["bfh1_hit_04.ogg", "bfh1_hit_05.ogg"], 0.5, -22.0)
files("thud_flesh", ["slime_01.ogg", "slime_02.ogg", "slime_03.ogg"], 0.5, -20.0, 0.8)
files("break", ["wood_breaking_01.ogg", "wood_breaking_02.ogg", "bfh1_wood_breaking_01.ogg"], 1.0, -18.0)
files("splat", ["slime_05.ogg", "slime_06.ogg", "slime_07.ogg", "slime_08.ogg"], 0.6, -20.0)
files("gib", ["slime_11.ogg", "slime_12.ogg", "slime_13.ogg"], 0.7, -17.0, 0.85)
files("splash", ["splash_01.ogg", "splash_02.ogg", "splash_03.ogg", "splash_04.ogg"], 1.2, -18.0)
files("wade", ["splash_10.ogg", "splash_11.ogg", "splash_12.ogg", "splash_13.ogg"], 0.5, -24.0)
# movement and things
files("step", ["01-footstep_0.ogg", "02-footstep.ogg", "03-footstep.ogg", "04-footstep.ogg", "sfx100v2_footstep_01.ogg", "sfx100v2_footstep_02.ogg"], 0.4, -26.0)
files("door", ["sfx100v2_door_01.ogg", "sfx100v2_door_02.ogg", "door_open_01.ogg"], 1.4, -22.0)
files("whoosh", ["sfx100v2_air_01.ogg", "sfx100v2_air_02.ogg", "sfx100v2_air_03.ogg"], 0.6, -22.0, 1.3)
files("swipe", ["sfx100v2_air_02.ogg"], 0.4, -22.0, 1.6)
files("click", ["switch_01.ogg"], 0.3, -26.0)
files("switch", ["switch_02.ogg", "tools_01.ogg"], 0.4, -24.0)
files("empty", ["switch_01.ogg"], 0.3, -24.0, 1.3)
files("pickup", ["beep_01.ogg"], 0.5, -24.0)
files("armor", ["beep_02.ogg"], 0.6, -24.0)
files("checkpoint", ["terminal_01.ogg"], 0.8, -24.0)
files("hurt", ["hit_01.ogg", "hit_02.ogg", "hit_03.ogg"], 0.4, -20.0, 0.8)
# creatures
files("husk_alert", ["monster.1.ogg", "monster.4.ogg", "monster.7.ogg"], 1.2, -18.0)
files("husk_pain", ["monster.2.ogg", "monster.5.ogg", "monster.8.ogg", "monster.11.ogg"], 0.7, -19.0, 1.1)
files("husk_die", ["monster.3.ogg", "monster.6.ogg", "monster.9.ogg", "monster.12.ogg"], 1.5, -17.0, 0.85)

with open(os.path.join(PROJ, "scripts", "sound_bank.gd"), "w") as f:
    f.write("class_name SoundBank\nextends RefCounted\n## Recorded sounds (see sounds/CREDITS.txt), several takes per sound:\n## Sfx plays a random one. Generated by tools/build_sound_bank.py.\n\nconst BANK := " + json.dumps(bank, indent="\t").replace('": [', '": [') + "\n")
print(sum(len(v) for v in bank.values()), "files,", len(bank), "sounds")
