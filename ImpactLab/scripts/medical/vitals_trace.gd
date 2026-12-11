class_name VitalsTrace
extends RefCounted
## Rolling ECG, SpO2 plethysmograph and respiration traces for a patient, generated from the
## simulated vitals (rhythm, heart rate, respiratory rate, perfusion). Used by the bedside
## monitors, the ECG station and the medical panel. `beat` is true on the sample where an
## R-wave starts (monitors beep on it).

const N := 160
const STEP := 0.04              # seconds per sample (25 Hz)

var ecg := PackedFloat32Array()
var pleth := PackedFloat32Array()
var resp := PackedFloat32Array()
var beat := false
var _t := 0.0
var _phase := 0.0
var _rphase := 0.0
var _fib := 0.0
var _seed := 0.0

func _init() -> void:
	ecg.resize(N)
	pleth.resize(N)
	resp.resize(N)
	_seed = randf() * 100.0

## One synthetic ECG cycle (phase 0..1): P wave, QRS complex, T wave.
static func ecg_cycle(ph: float) -> float:
	var v := 0.0
	v += 0.12 * exp(-pow((ph - 0.16) / 0.035, 2.0))          # P
	v -= 0.10 * exp(-pow((ph - 0.285) / 0.012, 2.0))         # Q
	v += 1.00 * exp(-pow((ph - 0.31) / 0.012, 2.0))          # R
	v -= 0.22 * exp(-pow((ph - 0.335) / 0.014, 2.0))         # S
	v += 0.28 * exp(-pow((ph - 0.58) / 0.06, 2.0))           # T
	return v

## Advance the traces by `dt` seconds using the patient's current state.
func step(p: Patient, dt: float) -> void:
	_t += dt
	while _t >= STEP:
		_t -= STEP
		_push(p)

func _push(p: Patient) -> void:
	beat = false
	var e := 0.0
	var pl := 0.0
	var rs := 0.0
	var perf := clampf((p.sbp - 40.0) / 80.0, 0.0, 1.0)
	if p.arrest or p.rhythm == "asystole":
		e = randf_range(-0.01, 0.01)
		pl = 0.0
	elif p.rhythm == "vfib":
		_fib += STEP
		e = (sin(_fib * 21.0 + _seed) * 0.35 + sin(_fib * 13.0) * 0.25 + sin(_fib * 7.3 + 1.0) * 0.2) * (0.6 + 0.4 * sin(_fib * 1.3))
		pl = 0.0
	else:
		var hr := clampf(p.hr, 20.0, 220.0)
		var prev := _phase
		_phase += STEP * hr / 60.0
		if _phase >= 1.0:
			_phase -= 1.0
		if prev < 0.3 and _phase >= 0.3:
			beat = true
		e = ecg_cycle(_phase) + randf_range(-0.01, 0.01)
		# pleth: systolic upstroke ~0.12 s after the R wave, with dicrotic notch
		var pp := fposmod(_phase - 0.36, 1.0)
		pl = (exp(-pow((pp - 0.12) / 0.10, 2.0)) + 0.3 * exp(-pow((pp - 0.42) / 0.09, 2.0))) * perf
	if p.arrest:
		rs = 0.0
	else:
		_rphase += STEP * maxf(p.rr, 2.0) / 60.0
		rs = sin(_rphase * TAU) * clampf(1.0 - (1.0 - p.lung_function()) * 0.5, 0.2, 1.0)
	for i in range(N - 1):
		ecg[i] = ecg[i + 1]
		pleth[i] = pleth[i + 1]
		resp[i] = resp[i + 1]
	ecg[N - 1] = e
	pleth[N - 1] = pl
	resp[N - 1] = rs

## Draws the three traces and returns an Image (w x h) suitable for a monitor screen.
func render(w: int, h: int, bg: Color = Color(0.02, 0.04, 0.03)) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(bg)
	var rows := [[ecg, Color(0.2, 1.0, 0.3), 1.0, 0.0], [pleth, Color(0.3, 0.85, 1.0), 0.8, 1.0], [resp, Color(1.0, 0.9, 0.3), 0.6, 2.0]]
	var band := float(h) / 3.0
	for r in rows:
		var arr: PackedFloat32Array = r[0]
		var col: Color = r[1]
		var gain: float = r[2]
		var base := (float(r[3]) + 0.5) * band
		var prev_y := -1
		for x in w:
			var i := int(float(x) / float(w) * (N - 1))
			var y := int(clampf(base - arr[i] * gain * band * 0.42, 0.0, float(h - 1)))
			if prev_y >= 0:
				var y0 := mini(prev_y, y)
				var y1 := maxi(prev_y, y)
				for yy in range(y0, y1 + 1):
					img.set_pixel(x, yy, col)
			else:
				img.set_pixel(x, y, col)
			prev_y = y
	return img
