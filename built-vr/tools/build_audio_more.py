#!/usr/bin/env python3
"""Adds the second batch of CC0 recordings (footsteps, wood falling and cracking, creaks, park ambience) to assets/audio.
Usage: python3 tools/build_audio_more.py SRC_DIR   (SRC_DIR holds the unpacked packs: see assets/audio/README.md)
Reuses the helpers of build_audio.py."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import build_audio as b
import numpy as np

def many(name, files, **kw):
    for i, f in enumerate(files, 1):
        b.shot(f, '%s_%02d' % (name, i), **kw)
    print(name, len(files))

def ambience(src, name, t0, t1, peak):
    a = b.load(src)
    seg = b.loop_from(a, t0, t1, xf_s=1.5)
    b.write_ogg(b.normalise(seg, peak), name)
    print(name, round(len(seg) / b.SR, 1), 's')

def main(root):
    cc0 = os.path.join(root, 'x_cc0')
    wood = os.path.join(root, 'x_wood', 'wood_impact')
    fant = os.path.join(root, 'x_fant', 'Fantozzi-footsteps', 'ogg')
    steps = os.path.join(root, 'x_steps')
    many('woodfall', [f'{cc0}/wood_falling_0{i}.ogg' for i in range(1, 7)], max_s=0.9)
    many('woodhit', [f'{wood}/impactwood{n:02d}.mp3.flac' for n in (1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23)], max_s=0.8)
    many('crack', [f'{wood}/crack{n:02d}.mp3.flac' for n in range(1, 9)] + [f'{cc0}/wood_breaking_0{i}.ogg' for i in (1, 2)], max_s=1.4)
    many('creak', [f'{cc0}/wood_squeak_0{i}.ogg' for i in (1, 2)], max_s=0.7)
    many('step_earth', [f'{fant}/Fantozzi-Sand{s}{n}.ogg' for s in 'LR' for n in (1, 2, 3)] + [f'{steps}/mud02.ogg'], max_s=0.5, peak=0.6)
    many('step_wood', [f'{steps}/wood0{i}.ogg' for i in (1, 2, 3)], max_s=0.4, peak=0.6)
    many('step_stone', [f'{fant}/Fantozzi-Stone{s}{n}.ogg' for s in 'LR' for n in (1, 2, 3)] + [f'{steps}/stone01.ogg'], max_s=0.5, peak=0.6)
    ambience(os.path.join(root, 'park_ambience_wind.wav'), 'loop_wind', 60.0, 84.0, 0.5)
    ambience(os.path.join(root, 'park_ambience_birds.wav'), 'loop_birds', 40.0, 72.0, 0.5)

if __name__ == '__main__':
    main(sys.argv[1])
