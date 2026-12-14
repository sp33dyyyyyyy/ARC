class_name NpcVoice
extends RefCounted
## Premade NPC vocal sounds (CC0 recordings, see ASSET_LICENCES.md): pain grunts, startle
## gasps, heavy breathing and coughs. They are 3D positional, randomly picked and pitch /
## volume varied, rationed by a per-NPC cooldown and never loop, so distress is never a
## continuous sound. Spoken lines (help, plea, scream, warnings, calls for a medic) use a CC0
## recording when one fits the line and the voice (see SPEECH); every other line stays the
## synthesised voice in Sfx.voice, with subtitles.

const DIR := "res://assets/audio/voice/"
const CLIPS := {
	"pain_m": ["pain_m_1", "pain_m_2", "pain_m_3", "pain_m_4", "pain_m_5", "pain_m_6", "pain_m_7", "pain_m_8",
		"hurtb_m_1", "hurtb_m_2", "hurtb_m_3", "hurtb_m_4", "hurtb_m_5", "hurtb_m_6", "hurtb_m_7", "hurtb_m_8", "hurtb_m_9", "hurtb_m_10"],
	"death_m": ["death_m_1", "death_m_2", "death_m_3", "death_m_4", "death_m_5", "death_m_6", "death_m_7", "death_m_8", "death_m_9", "death_m_10"],
	"hurt_f": ["hurt_f_1", "hurt_f_2", "hurt_f_3", "hurt_f_4", "hurt_f_5", "hurt_f_6", "hurt_f_7", "hurt_f_8", "hurt_f_9", "hurt_f_10",
		"hurt_f_11", "hurt_f_12", "hurt_f_13", "hurt_f_14", "hurt_f_15", "hurt_f_16"],
	"scream_f": ["scream_f_1", "scream_f_2", "scream_f_3", "scream_f_4", "scream_f_5"],
	"startle": ["startle_m_1", "startle_m_2", "startle_m_3", "startle_m_4"],
	"breath": ["breath_heavy_1"],
	"cough": ["cough_1"],
}
static var _cache: Dictionary = {}
static var last_played := ""    # for tests

static func stream(clip: String) -> AudioStream:
	if _cache.has(clip):
		return _cache[clip]
	var path := DIR + clip + ".ogg"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	_cache[clip] = s
	return s

static func _pick(group: String) -> String:
	var arr: Array = CLIPS.get(group, [])
	if arr.is_empty():
		return ""
	return str(arr[randi() % arr.size()])

## Plays a clip at the NPC. `cooldown` is the minimum gap between clips for this NPC.
static func play(npc: Npc, group: String, vol_db: float = -3.0, cooldown: float = 1.5) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var last := float(npc.get_meta("voice_last", -99.0))
	if now - last < cooldown:
		return false
	var clip := _pick(group)
	var st := stream(clip)
	if st == null:
		return false
	npc.set_meta("voice_last", now)
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.bus = "Voices"
	p.unit_size = 4.0
	p.max_distance = 35.0
	p.volume_db = vol_db + randf_range(-2.5, 1.0)
	p.pitch_scale = randf_range(0.93, 1.07) * clampf(float(npc.voice_f0) / (190.0 if bool(npc.app.get("female", false)) else 115.0), 0.85, 1.15)
	p.finished.connect(p.queue_free)
	npc.add_child(p)
	p.position = Vector3(0, 1.5 * float(npc.app.get("height", 1.0)), 0)
	p.play()
	last_played = clip
	return true

## Grunt of pain; chosen by apparent sex of the voice. A big hurt is a cry for a woman and
## sometimes a death-rattle-style groan for a man.
static func pain(npc: Npc, big: bool) -> bool:
	var female := bool(npc.app.get("female", false))
	if big and female and randf() < 0.4:
		return play(npc, "scream_f", 0.0, 1.2)
	if big and not female and randf() < 0.3:
		return play(npc, "death_m", -2.0, 1.2)
	return play(npc, "hurt_f" if female else "pain_m", -1.0 if big else -5.0, 1.2)

# ------------------------------------------------------------------ recorded spoken lines
## Real recordings of short spoken lines (OpenGameArt, CC0; see ASSET_LICENCES.md). Each entry is
## category -> {"f": [...], "m": [...]} of clip names; the words of every clip, its length and a
## 30 Hz mouth-movement envelope are in envelopes.json. Categories not listed (and any NPC whose
## voice has no clip) keep the synthesised voice, because no recordings of those words were found.
const SPEECH := {
	"help": {"f": ["help_f_1", "help_f_2"]},
	"call_help": {"f": ["medic_f", "help_f_1", "help_f_2"], "m": ["medic_m", "backup_m"]},
	"plea": {"f": ["no_f_1", "no_f_2", "no_f_3", "no_f_4", "no_f_5"]},
	"scream": {"f": ["scream_f_1", "scream_f_2", "scream_f_3", "scream_f_4", "scream_f_5"]},
	"witness": {"f": ["getdown_f", "lookout_f"], "m": ["getdown_m", "lookout_m"]},
	"dodge": {"f": ["lookout_f"], "m": ["lookout_m"]},
}
static var _env_db: Dictionary = {}
static var _env_loaded := false

static func envelopes() -> Dictionary:
	if not _env_loaded:
		_env_loaded = true
		var txt := FileAccess.get_file_as_string(DIR + "envelopes.json")
		if txt != "":
			var parsed: Variant = JSON.parse_string(txt)
			if parsed is Dictionary:
				_env_db = parsed
	return _env_db

## Picks a recorded line for this category and voice, or "" when there is none.
static func pick_speech(category: String, female: bool) -> String:
	var entry: Dictionary = SPEECH.get(category, {})
	var arr: Array = entry.get("f" if female else "m", [])
	if arr.is_empty():
		return ""
	return str(arr[randi() % arr.size()])

## Speaks a recorded line through the NPC's own voice player (so the mouth moves and the
## subtitle shows the words). False when there is no recording for this category and voice.
static func speak(npc: Npc, category: String) -> bool:
	var clip := pick_speech(category, bool(npc.app.get("female", false)))
	if clip == "":
		return false
	var st := stream(clip)
	var info: Dictionary = envelopes().get(clip, {})
	if st == null or info.is_empty():
		return false
	var env := PackedFloat32Array()
	for v in info["env"]:
		env.append(float(v))
	var text := str(info.get("text", ""))
	npc.play_recorded(st, env, float(info["dur"]), text if text != "" else ("(screams)" if category == "scream" else ""), -2.0 if category != "scream" else 0.0)
	last_played = clip
	return true

static func startle(npc: Npc) -> bool:
	return play(npc, "startle", -4.0, 2.0)

static func breath(npc: Npc) -> bool:
	var cough := npc.health.patient.rr > 20.0 and randf() < 0.3 and (npc.health.patient.lung_function() < 0.9)
	return play(npc, "cough" if cough else "breath", -9.0, 5.0)
