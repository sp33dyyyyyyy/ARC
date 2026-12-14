#!/usr/bin/env python3
"""Rebuilds the recorded voice clips in assets/audio/voice from the original CC0 downloads.

Usage:  python3 -I tools/voice_import.py <dir with the downloads> <project dir>

The downloads are the OpenGameArt files listed in ASSET_LICENCES.md (see "Recorded voice, 0.12.2").
Each clip is cut from its source, silence is trimmed, it is converted to mono 22.05 kHz Ogg
Vorbis and loudness-normalised (ffmpeg). A 30 Hz mouth-movement envelope for every spoken clip is
written to assets/audio/voice/envelopes.json. Needs ffmpeg on the PATH.
"""
import json, os, subprocess, sys

src, proj = sys.argv[1], sys.argv[2]
out = os.path.join(proj, "assets", "audio", "voice")
os.makedirs(out, exist_ok=True)

ADV = os.path.join(src, "x_maleadv", "RPG Male Adventurer")
FEM = os.path.join(src, "x_femrpg", "RPG Voice Starter Pack")
VO = os.path.join(src, "x_vopack")
DEAD = os.path.join(src, "x_maledead", "enemy_dead")

# name -> (source file, start, end or None, spoken text or "")
clips = {}
clips["help_f_1"] = (os.path.join(src, "help.ogg"), 0.35, 5.0, "Please help somebody!")
clips["help_f_2"] = (os.path.join(src, "help.ogg"), 6.40, 11.2, "Please help somebody!")
for i, (a, b) in enumerate([(0.0, 0.72), (1.35, 1.96), (2.68, 3.23), (3.75, 4.46), (5.08, 5.92)], 1):
    clips["no_f_%d" % i] = (os.path.join(src, "nonono.ogg"), a, b, "No!")
shouts = {"medic": "Medic!", "look_out": "Look out!", "get_down": "Get down!", "cover_me": "Cover me!",
          "call_for_backup": "Call for backup!", "watch_my_back": "Watch my back!"}
short = {"medic": "medic", "look_out": "lookout", "get_down": "getdown", "cover_me": "coverme",
         "call_for_backup": "backup", "watch_my_back": "watchback"}
for k, text in shouts.items():
    clips["%s_m" % short[k]] = (os.path.join(VO, "Male", "war_%s.ogg" % k), 0.0, None, text)
    clips["%s_f" % short[k]] = (os.path.join(VO, "Female", "war_%s.ogg" % k), 0.0, None, text)
clips["scream_f_1"] = (os.path.join(src, "scream1.ogg"), 0.0, None, "")
for i, (a, b) in enumerate([(0.08, 1.17), (1.82, 2.74), (3.44, 4.42), (5.24, 5.94)], 2):
    clips["scream_f_%d" % i] = (os.path.join(src, "screams.ogg"), a, b, "")
for i in range(10):
    clips["hurtb_m_%d" % (i + 1)] = (os.path.join(ADV, "hurt%d.wav" % i), 0.0, None, "")
for i in range(8):
    clips["death_m_%d" % (i + 1)] = (os.path.join(DEAD, "enemy_dead_%02d.wav" % i), 0.0, 2.6, "")
for i in range(2):
    clips["death_m_%d" % (i + 9)] = (os.path.join(ADV, "death%d.wav" % i), 0.0, 2.6, "")
n = 7
for t in (1, 2, 3):
    for d in (1, 2, 3):
        n += 1
        clips["hurt_f_%d" % n] = (os.path.join(FEM, "Type %d" % t, "damaged%d.wav" % d), 0.0, None, "")

FILTER = ("silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.03,"
          "areverse,silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.05,areverse,"
          "loudnorm=I=-20:TP=-2:LRA=7,afade=t=in:d=0.005")
env = {}
for name, (f, a, b, text) in clips.items():
    if not os.path.exists(f):
        print("MISSING", f)
        continue
    dst = os.path.join(out, name + ".ogg")
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-ss", str(a)]
    if b is not None:
        cmd += ["-to", str(b)]
    cmd += ["-i", f, "-ac", "1", "-ar", "22050", "-af", FILTER, "-c:a", "libvorbis", "-q:a", "3", dst]
    subprocess.run(cmd, check=True)
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", dst, "-f", "s16le", "-ac", "1", "-ar", "22050", "-"],
                         check=True, capture_output=True).stdout
    import struct
    samples = struct.unpack("<%dh" % (len(raw) // 2), raw)
    step = 22050 // 30
    e = []
    for i in range(0, len(samples), step):
        m = max(abs(x) for x in samples[i:i + step]) / 32768.0
        e.append(round(min(1.0, m * 1.6), 3))
    env[name] = {"env": e, "dur": round(len(samples) / 22050.0, 3), "text": text}
with open(os.path.join(out, "envelopes.json"), "w") as fh:
    json.dump(env, fh, separators=(",", ":"))
print("wrote", len(env), "clips")
