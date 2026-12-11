class_name NpcVoice
extends RefCounted
## Premade NPC vocal sounds (CC0 recordings, see ASSET_LICENCES.md): pain grunts, startle
## gasps, heavy breathing and coughs. They are 3D positional, randomly picked and pitch /
## volume varied, rationed by a per-NPC cooldown and never loop, so distress is never a
## continuous sound. Spoken lines (help requests, reassurance, recovery dialogue) remain the
## synthesised voices in Sfx.voice with subtitles, because no licensed dialogue recordings
## were available.

const DIR := "res://assets/audio/voice/"
const CLIPS := {
	"pain_m": ["pain_m_1", "pain_m_2", "pain_m_3", "pain_m_4", "pain_m_5", "pain_m_6", "pain_m_7", "pain_m_8"],
	"hurt_f": ["hurt_f_1", "hurt_f_2", "hurt_f_3", "hurt_f_4", "hurt_f_5", "hurt_f_6", "hurt_f_7"],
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

## Grunt of pain; chosen by apparent sex of the voice.
static func pain(npc: Npc, big: bool) -> bool:
	var female := bool(npc.app.get("female", false))
	return play(npc, "hurt_f" if female else "pain_m", -1.0 if big else -5.0, 1.2)

static func startle(npc: Npc) -> bool:
	return play(npc, "startle", -4.0, 2.0)

static func breath(npc: Npc) -> bool:
	var cough := npc.health.patient.rr > 20.0 and randf() < 0.3 and (npc.health.patient.lung_function() < 0.9)
	return play(npc, "cough" if cough else "breath", -9.0, 5.0)
