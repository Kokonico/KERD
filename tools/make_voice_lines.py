# renders every announcer line to Audio/Voice/<id>.ogg. [[...]] bits come out deeper
import re, subprocess, sys, os, tempfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ONLY = set(sys.argv[1:])  # pass line ids to only redo those
VOICE, SPEED = "en-us+anika", "166"
LOUDNESS = -8
TRUE_PEAK = -1.8
MASTERING = ",".join((
    f"loudnorm=I={LOUDNESS}:TP={TRUE_PEAK}:LRA=5",
    "acompressor=threshold=0.13:ratio=3:attack=0.25:release=22:makeup=2:detection=peak",
    "alimiter=level_in=2.6:limit=0.76:attack=4:release=30:level=false:latency=true",
))
src = open(f"{ROOT}/Scripts/announcer_lines.gd").read()
lines = re.findall(r'^\t&"([a-z0-9_]+)":\s*"((?:[^"\\]|\\.)*)"', src, re.M)
def say_text(t):
    t = re.sub(r"\bKERDL\b", "kerdle", t, flags=re.I)
    t = re.sub(r"\bKERDS\b", "kerds", t, flags=re.I)
    t = re.sub(r"\bKERD\b", "kerd", t, flags=re.I)
    return t.replace("\\n", " ").replace('\\"', '"')
tmp = tempfile.mkdtemp()
def seg(i, text, deep):
    raw, out = f"{tmp}/r{i}.wav", f"{tmp}/s{i}.wav"
    subprocess.run(["espeak-ng", "-v", VOICE, "-s", "145" if deep else SPEED, "-p", "24" if deep else "49",
        "-a", "85", "-w", raw, say_text(text)], check=True)
    fx = ["rate", "44100", "silence", "1", "0.02", "0.5%", "reverse", "silence", "1", "0.02", "0.5%", "reverse"]
    if deep: fx += ["pitch", "-450", "bass", "+4"]
    subprocess.run(["sox", raw, "-c", "1", out, *fx], check=True)
    return out
os.makedirs(f"{ROOT}/Audio/Voice", exist_ok=True)
for lid, text in lines:
    if ONLY and lid not in ONLY: continue
    parts = [p for p in re.split(r"(\[\[.*?\]\])", text) if p.strip()]
    files = []
    for i, p in enumerate(parts):
        deep = p.startswith("[[")
        files.append(seg(i, p[2:-2] if deep else p, deep))
        if i < len(parts) - 1:
            gap = f"{tmp}/g{i}.wav"
            subprocess.run(["sox", "-n", "-r", "44100", "-c", "1", gap, "trim", "0", "0.09"], check=True)
            files.append(gap)
    joined = f"{tmp}/joined.wav"
    subprocess.run(["sox", *files, joined], check=True)
    # Keep consonants clear and control peaks before setting the finished loudness.
    wet = f"{tmp}/wet.wav"
    subprocess.run(["sox", joined, "-e", "floating-point", "-b", "32", wet, "highpass", "105", "lowpass", "7500",
        "equalizer", "2500", "1q", "+2.5", "compand", "0.003,0.09", "6:-60,-60,-32,-20,-16,-12,0,-7", "-4", "-90", "0.003",
        "reverb", "10", "55", "25", "pad", "0.05", "0.2"], check=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wet, "-af", MASTERING,
        "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", f"{ROOT}/Audio/Voice/{lid}.ogg"], check=True)
    for f in os.listdir(tmp): os.remove(f"{tmp}/{f}")
    print(f"{lid:18s} {float(subprocess.run(['soxi', '-D', f'{ROOT}/Audio/Voice/{lid}.ogg'], capture_output=True, text=True).stdout):5.1f}s  {'DEEP ' if '[[' in text else ''}")
