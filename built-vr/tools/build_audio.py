#!/usr/bin/env python3
"""Builds assets/audio/*.ogg from the CC0 source packs listed in assets/audio/README.md.
Usage: python3 tools/build_audio.py SRC_DIR    (SRC_DIR holds the unpacked packs, see PACKS below)
One-shots are trimmed, normalised, mono; loops are cut from a steady stretch and cross-faded so they join cleanly."""
import subprocess, sys, os, wave
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')

def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()

def trim_silence(a, thresh=0.01):
    idx = np.where(np.abs(a) > thresh)[0]
    return a[idx[0]:idx[-1] + 1] if len(idx) else a

def normalise(a, peak):
    m = float(np.max(np.abs(a))) or 1.0
    return a * (peak / m)

def fade(a, ms_in=3, ms_out=12):
    a = a.copy()
    fi, fo = int(SR * ms_in / 1000), int(SR * ms_out / 1000)
    a[:fi] *= np.linspace(0, 1, fi)
    a[-fo:] *= np.linspace(1, 0, fo)
    return a

def loop_from(a, t0, t1, xf_s=0.12):
    seg = a[int(t0 * SR):int(t1 * SR)]
    xf = int(xf_s * SR)
    body = seg[:len(seg) - xf].copy()
    tail = seg[len(seg) - xf:]
    w = np.linspace(0, 1, xf)
    body[:xf] = body[:xf] * w + tail * (1 - w)       # the tail fades out as the head fades in: no click at the join
    return body

def write_ogg(a, name):
    wav = os.path.join(OUT, name + '.tmp.wav')
    with wave.open(wav, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(a, -1, 1) * 32000).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', wav, '-c:a', 'libvorbis', '-q:a', '3', os.path.join(OUT, name + '.ogg')], check=True)
    os.remove(wav)

def shot(src, name, max_s=1.2, peak=0.85, start=0.0):
    a = load(src)[int(start * SR):]
    a = trim_silence(a)[:int(max_s * SR)]
    write_ogg(fade(normalise(a, peak)), name)

def loop(src, name, t0, t1, peak=0.7):
    a = load(src)
    write_ogg(normalise(loop_from(a, t0, t1), peak), name)

def main(root):
    ccc = os.path.join(root, 'x', 'ccc')
    ws = os.path.join(root, 'ws', 'workshop')
    wet = os.path.join(root, 'wet', 'impsplat')
    n = 0
    def many(name, files, **kw):
        nonlocal n
        for i, f in enumerate(files, 1):
            shot(f, '%s_%02d' % (name, i), **kw)
        print(name, len(files))
    many('knock', [f'{ccc}/wood_hit_0{i}.ogg' for i in range(1, 10)], max_s=0.5)
    many('thud', [f'{ccc}/wood_slam_0{i}.ogg' for i in range(1, 5)], max_s=0.6)
    many('clack', [f'{ccc}/hammer_0{i}.ogg' for i in range(1, 5)] + [f'{ccc}/wood_hammer_0{i}.ogg' for i in (1, 2)], max_s=0.5)
    many('tink', [f'{ws}/workshop - ping.wav', f'{ws}/workshop - dull ping.wav', f'{ws}/workshop - clink1.wav'], max_s=0.7)
    many('clang', [f'{ccc}/metal_hit_0{i}.ogg' for i in range(1, 6)], max_s=0.9)
    many('clunk', [os.path.join(root, 'lightclunk1.wav'), os.path.join(root, 'clank1.wav')], max_s=0.6)
    many('click', [f'{ccc}/tools_0{i}.ogg' for i in range(1, 5)], max_s=0.5)
    many('snap', [f'{ccc}/wood_cracking_0{i}.ogg' for i in range(1, 5)], max_s=0.8)
    many('thwack', [f'{ccc}/tools_0{i}.ogg' for i in (5, 6, 7, 8)], max_s=0.5)
    many('ratchet', [f'{ws}/workshop - ratchet2.wav'], max_s=1.4)
    many('brick', [f'{ws}/workshop - clink thud.wav', f'{ws}/workshop - thuds.wav'], max_s=0.7)
    many('squish', [f'{wet}/impactsplat0{i}.mp3.flac' for i in (1, 2, 3, 4)], max_s=1.0)
    many('scrape', [f'{ws}/workshop - scrape{i}.wav' for i in (1, 2, 3)], max_s=1.4)
    loop(f'{ws}/workshop - drill long.wav', 'loop_drill', 0.7, 2.9)
    loop(os.path.join(root, 'saw_-_starninjas_0.ogg'), 'loop_saw', 0.6, 4.6)
    loop(os.path.join(root, 'saw.wav'), 'loop_circ', 0.05, 0.62, peak=0.6)
    loop(f'{ws}/workshop - machine.wav', 'loop_jig', 5.0, 8.0, peak=0.6)
    loop(f'{ws}/workshop - dragging metal.wav', 'loop_grind', 4.0, 5.25, peak=0.6)
    loop(f'{ws}/workshop - quiet scrape.wav', 'loop_sand', 0.6, 4.4, peak=0.7)
    loop(f'{ws}/workshop - drill4.wav', 'loop_router', 1.9, 2.8, peak=0.6)
    loop(os.path.join(root, 'motor_looping_0.mp3'), 'loop_chain', 0.05, 0.95, peak=0.65)
    many('treefall', [os.path.join(root, 'chop-tree-fall.ogg')], max_s=3.0)
    print('done')

if __name__ == '__main__':
    main(sys.argv[1])
