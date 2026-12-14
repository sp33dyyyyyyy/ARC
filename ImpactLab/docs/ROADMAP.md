# What to add or improve next (ranked, VR first)

Written at 0.12.0 from what the repository and the test runs show, not from a wish list. "Evidence" says where each point comes from. Effort is a rough size (S = a session, M = a few, L = a lot) and is a guess. Nothing here has been measured on a headset, because none has been available.

## 1. Find out what the headset actually does (blocker for everything else)
The Quest APK has been built several times and **never started on a headset.** Every number about speed is from a software-rendered Linux container.
- Use the new tools (0.12.0): switch on the performance overlay (two lines in view) and the CSV log, play five minutes in each map, pull `user://perf_log.csv`, and compare with the 72 Hz budget of 13.9 ms. Whether `adb` can read `user://` on the Quest is not verified; the in-view readout works without it.
- **Evidence for the risks:** about 8,000 nodes at start and 1.9 s to the first physics frame in this container (a Quest CPU is slower by an unknown factor); about 3,900 mesh instances over all maps (street alone 540, 19 lights); procedural sound is generated at start (`Sfx._generate`); the Quest preset already turns shadows off and caps 4 NPCs, which suggests the budget is tight, but the preset was never checked against a real frame time.
- **Next steps (M):** (a) an adaptive quality governor that drops render scale and NPC cap when the 5-second average passes 13 ms and restores it later; (b) a loading screen or deferred sound generation if start-up turns out to take more than a few seconds; (c) a first-run checklist screen in VR (guardian, height, handedness).

## 2. Tune hands against real hands (M)
Every hand interaction was proven with scripted motion; the numbers are guesses.
- **Evidence:** thresholds in code: CPR stroke hysteresis and depth scale, exam dwell 1.0 s (pulse 1.2 s), needle jab 0.9 m/s and 10.5 cm from the chest, tourniquet 85% of a turn within 13 cm of the limb, grab ranges. Controller tracking noise was only simulated at +-3 mm.
- Add a *Hand tuning* page in the VR settings (sliders for those few numbers, saved) and a **replay of the last second of hand motion** to the log so a failed jab or wrap can be seen in the numbers.
- Controller-free **hand tracking** for medicine (pulse, palpation, CPR) is the natural fit but needs the OpenXR hand-tracking extension; not attempted, support on the exported build unverified.

## 3. Medicine that is missing (L, pick by interest)
What exists: bleeding, fractures, spinal cord levels, tension pneumothorax, arrest and CPR with scoring, BVM, defibrillator, epinephrine, tourniquet, needle decompression, IV and blood, splints, spine board, triage drill.
**Gaps (checked in the code):**
- **Airway** is only a "blocked" flag that stops breaths. No jaw thrust, suction, oral or nasal airway, supraglottic airway or intubation (no code for them).
- **Chest drain / finger thoracostomy** for a pneumothorax that needle decompression does not fix.
- **Burns, hypothermia and environment** (one hypothermia category exists in the exam; no burn model at all).
- **Pelvic binder**, **analgesia and allergies** (no morphine or allergy data), **history by talking** (a SAMPLE history: patients say short lines but cannot be asked).
- **Triage tags** the player places (the drill scores by selection, not by tagging a body).
The most VR-natural ones are airway manoeuvres (hands on the jaw), pelvic binder (wrap, like the tourniquet) and tags.

## 4. People and tactics (M to L)
- **Carry and stretcher.** 0.12.0 drags one casualty; there is no two-person lift, stretcher or wheelchair carry by NPCs (a wheelchair and spine board exist for the player).
- **Cover** is a single line-of-sight test: no peeking, no flanking, no leaving when the shooter moves; **no path-finding at all** (0.12.0 only added a sidestep when blocked, found because paramedics stalled at a 0.9 m block).
- **Navigation mesh** for the two maps would fix the above properly and make stairs, mezzanines and doors reliable for NPCs (S/M with Godot's navigation, but check the Quest cost).
- Feet: no foot bones, so no ankle or toe roll; transient clips of up to 19 cm remain; NPCs stop 0.4 m short of the top stair landing (unexplained).
- Factions, a paramedic **vehicle** and a hand-over report (the NPC medic gives you a status you can act on).

## 5. World (M each)
- Third map or interiors that justify the travel gates; **destructible or movable cover** (currently static boxes, which is why cover is a simple ray test).
- **Day, night and a real torch**: there is a flashlight, but lighting is fixed; light count must stay low on a Quest.
- Doors and containers you open by hand (industrial doors exist; hands-on handles do not).

## 6. Comfort and access (S to M)
- **Exists:** view height offset, left-handed mode, snap-turn and vignette settings, seated height hint.
- **Missing:** a proper **seated/standing mode switch** with reach scaling, **text size** for the wrist panel, subtitles for radio and voices, a **one-handed mode**, comfort options for the new drag animation and stair walking (the player's own stairs were only tested with the controller, not with a headset).

## 7. Engineering and housekeeping (S)
- **Windows is stuck at 0.8.0.** It was never run on Windows; the 0.9.0 to 0.12.0 changes are VR-only but the project is shared. Either rebuild it or drop the installer to avoid shipping a stale build.
- The `perf` suite is a threshold test (more than half of 150 props asleep after a fixed time) that failed in both 0.11.0 full runs (70 and 75 of 150 asleep) and passed run alone and in the 0.12.0 full run (79 of 150 asleep, a margin of 4 over the threshold). Make it count a measurable (awake bodies per second) instead of a fixed share.
- Test run time is about 15 minutes for 31 suites; run the independent ones in parallel (each needs its own settings directory) and keep the full run for releases.
- A **CI job** that imports the project and runs the fast suites would catch compile errors at push time (nothing runs on push at present).
- `loadall` counts 83 scripts; add a check that every script has a test that touches it, as a to-do list.

## 8. Progression and replay (M)
- Saves exist, but there is no **scoring across scenarios** (the CPR run and triage drill each score alone), no scenario chain or debrief, and no **recorded replay** of a treatment with the timeline of vitals (the monitor traces exist; they are not stored).
- A debrief screen after any scenario: what was done, in what order, and what was missed, using the log the medical code already produces.

### Suggested order
1. Headset first-run and the quality governor (1).
2. Hand tuning page (2), because every medical feature depends on it feeling right.
3. Airway and pelvic binder (3): small models, strong VR fit.
4. Navigation mesh for the maps (4), then carry and stretcher.
5. Windows decision (7).
