# Recorded sound effects (all CC0 / public domain)

Built by `tools/build_audio.py` (trim, normalise, mono, Ogg Vorbis; loops cut from a steady stretch and cross-faded so they join cleanly).
CC0 needs no attribution; sources are listed for traceability. Sounds without a recording (the spawn pop and the charger beep) are synthesised in code.

| Sound (files) | Used for | Source pack (OpenGameArt, CC0) |
|---|---|---|
| `loop_drill` | drill, screwdriver, impact driver motors | "68 Workshop Sounds" (HaelDB / bart): drill long |
| `loop_saw` | hand saw rasp | "Saw or Wood Impact" (starninjas) |
| `loop_circ` | circular saw | "Buzzsaw Sound Effect" |
| `loop_jig` | jigsaw | "68 Workshop Sounds": machine |
| `loop_grind` | angle grinder | "68 Workshop Sounds": dragging metal |
| `loop_sand` | sander | "68 Workshop Sounds": quiet scrape |
| `loop_router` | router | "68 Workshop Sounds": drill4 |
| `knock_01..09`, `thud_01..04`, `snap_01..04`, `clack_01..06`, `clang_01..05`, `click_01..04`, `thwack_01..04` | impacts, hammer, cuts parting, tape lock, nail gun | "100 CC0 metal and wood SFX" (Barina, MedicineStorm) |
| `tink_01..03`, `ratchet_01`, `brick_01..02`, `scrape_01..03` | nail ping, straps, tile clink, pencil scrape | "68 Workshop Sounds" |
| `clunk_01..02` | battery swap, scaffold locking | "Mechanical Sounds" (CG Goldn) |
| `squish_01..04` | concrete | "8 wet squish, slurp impacts" (qubodup) |
| `woodfall_01..06` | a heavy board or sheet landing | "100 CC0 metal and wood SFX": wood falling |
| `woodhit_01..12`, `crack_01..10` | timber on timber, a beam giving way (cracks also use `wood_breaking_01..02` from the pack above) | "35 wooden cracks/hits/destructions" (independent.nu ljudbank, CC0) |
| `creak_01..02` | a strained board groaning (pitched down for longer boards) | "100 CC0 metal and wood SFX": wood squeak |
| `step_earth_01..07`, `step_stone_01..07` | footsteps on the yard, on concrete and steel | "Fantozzi's Footsteps (Grass/Sand & Stone)" (Fantozzi, CC0) and "Different steps on wood, stone, leaves, gravel and mud" (TinyWorlds, CC0: mud) |
| `step_wood_01..03` | footsteps on a timber deck | "Different steps on wood, stone, leaves, gravel and mud" (TinyWorlds, CC0) |
| `loop_wind`, `loop_birds` | the yard's ambience | "Park ambiences" (CC0): wind and birds recordings, cut to 22 s and 30 s loops with a 1.5 s crossfade |

The second batch is built by `tools/build_audio_more.py` from the same kind of unpacked packs (same trimming and loudness as the first).
