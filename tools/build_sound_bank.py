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

def make(key, src, idx, start=0.0, dur=None, maxdur=2.0, loud=-18.0, pitch=1.0, lowpass=None, fade=0.06):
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

# --- guns: ONE clean shot each, all from the Free Firearm Sound Library
# (same recording sessions, so they sit together); short tails so rapid
# fire doesn't smear. (key, file, start s, length s, loudness)
FF = "Prepared SFX Library"
def gun(key, src, t0, ln, loud, sub_hz, sub_decay, sub_amt, body_db):
	"""A shot with weight: the recording, EQ'd for body and presence,
	compressed and gently saturated, over a pitch-dropping sub thump."""
	dst = os.path.join(OUT, f"{key}_1.ogg")
	fc = (f"[0:a]atrim=start={t0}:duration={ln},asetpts=PTS-STARTPTS,aformat=channel_layouts=mono,aresample=48000,"
		f"highpass=f=35,equalizer=f=95:t=q:w=1.1:g={body_db},equalizer=f=2600:t=q:w=1.4:g=3,"
		f"acompressor=threshold=-20dB:ratio=5:attack=0.5:release=70:makeup=3,asoftclip=type=tanh[s];"
		f"aevalsrc='{sub_amt}*sin(2*PI*({sub_hz}*t+{sub_hz * 2.2}/{sub_decay * 1.5}*(1-exp(-t*{sub_decay * 1.5}))))*exp(-t*{sub_decay})':s=48000:d={ln}[sub];"
		f"[s][sub]amix=inputs=2:normalize=0,afade=t=out:st={ln - 0.07}:d=0.07,loudnorm=I={loud}:TP=-1:LRA=7,aresample=44100[o]")
	subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", src, "-filter_complex", fc, "-map", "[o]", "-ac", "1",
		"-c:a", "libvorbis", "-q:a", "5", dst], check=True)
	add(key, dst)

gun("pistol", find("X_31P.wav"), 1.07, 0.5, -11.0, 70, 16, 0.55, 6)
gun("smg", find("G_24P.wav"), 1.058, 0.26, -12.0, 80, 24, 0.45, 5)
gun("shotgun", find("N_30P.wav"), 1.69, 0.9, -10.0, 55, 9, 0.8, 8)
gun("eshot", find("D_24P.wav"), 0.54, 0.42, -13.0, 75, 18, 0.5, 5)
# --- one take per sound (variety comes from a little pitch), except where
# a set of takes was recorded together (footsteps, the same creature)
files("reload", ["gunreload1.wav"], 1.4, -22.0)
files("pump", ["shotguncock_0.wav"], 0.5, -20.0)
files("explode", ["explosion_01.ogg"], 1.8, -12.0)
files("rumble", ["explosion_01.ogg"], 2.4, -16.0, 0.6, 900)
files("impact", ["bfh1_rock_hit_01.ogg"], 0.3, -24.0, 1.15)
files("bounce", ["bfh1_metal_hit_01.ogg"], 0.5, -23.0)
files("thud_wood", ["wood_hit_01.ogg"], 0.5, -20.0)
files("thud_metal", ["metal_hit_01.ogg"], 0.8, -20.0)
files("saw_embed", ["metal_hit_01.ogg"], 0.8, -20.0, 0.9)
files("thud_concrete", ["bfh1_hit_03.ogg"], 0.5, -20.0)
files("thud_soft", ["bfh1_hit_04.ogg"], 0.4, -22.0)
files("thud_flesh", ["slime_01.ogg"], 0.45, -20.0, 0.8)
files("break", ["wood_breaking_01.ogg"], 0.9, -18.0)
files("splat", ["slime_05.ogg"], 0.5, -20.0)
files("gib", ["slime_11.ogg"], 0.6, -17.0, 0.85)
files("splash", ["splash_01.ogg"], 1.0, -18.0)
files("wade", ["splash_10.ogg"], 0.4, -24.0)
files("step", ["01-footstep_0.ogg", "02-footstep.ogg", "03-footstep.ogg", "04-footstep.ogg"], 0.35, -26.0)
files("door", ["door_open_01.ogg"], 1.2, -22.0)
files("whoosh", ["sfx100v2_air_01.ogg"], 0.5, -22.0, 1.3)
files("swipe", ["sfx100v2_air_01.ogg"], 0.35, -22.0, 1.6)
files("click", ["switch_01.ogg"], 0.25, -26.0)
files("switch", ["switch_02.ogg"], 0.3, -24.0)
files("empty", ["switch_01.ogg"], 0.25, -24.0, 1.3)
files("hurt", ["hit_01.ogg"], 0.35, -20.0, 0.8)
files("husk_alert", ["monster.1.ogg", "monster.4.ogg"], 1.0, -18.0)
files("husk_pain", ["monster.2.ogg", "monster.5.ogg"], 0.6, -19.0, 1.1)
files("husk_die", ["monster.3.ogg", "monster.6.ogg"], 1.3, -17.0, 0.85)

with open(os.path.join(PROJ, "scripts", "sound_bank.gd"), "w") as f:
    f.write("class_name SoundBank\nextends RefCounted\n## Recorded sounds (see sounds/CREDITS.txt), several takes per sound:\n## Sfx plays a random one. Generated by tools/build_sound_bank.py.\n\nconst BANK := " + json.dumps(bank, indent="\t").replace('": [', '": [') + "\n")
print(sum(len(v) for v in bank.values()), "files,", len(bank), "sounds")
