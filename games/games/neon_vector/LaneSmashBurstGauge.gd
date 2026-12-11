class_name LaneSmashBurstGauge
extends RefCounted
## Presentation-only burst charge. The authoritative integer threshold lives in NeonRules.
const SIZE := Vector2(280, 180)
const RESULT_HOLD := 1.35
const SETTLE_TIME := 0.18
var target: Dictionary = {}
var alpha := 0.0
var shown_percent := 0.0
var centre := Vector2(-1, -1)
var finish_age := -1.0
var _finish_from := 0.0
var _anchor := LaneSmashBikeGaugeAnchor.new()
var _backplate: StyleBoxFlat

func complete(result: Dictionary) -> void:
	if target.get("eventId", "") == result.eventId and bool(target.get("completed", false)): return
	if target.get("eventId", "") != result.eventId: shown_percent = float(result.percent)
	target = result.duplicate()
	target.completed = true
	_finish_from = shown_percent
	finish_age = 0.0

func update(delta: float, live: Dictionary, bike: Vector2, bounds: Rect2) -> void:
	if finish_age >= 0: finish_age += maxf(0.0, delta)
	var holding := finish_age >= 0.0 and finish_age < RESULT_HOLD
	if not holding and not live.is_empty():
		if target.get("eventId", "") != live.eventId:
			shown_percent = 0.0
			finish_age = -1.0
		target = live
	var wanted := 1.0 if holding or not live.is_empty() else 0.0
	alpha = move_toward(alpha, wanted, delta * 6.0 if delta > 0 else 1.0)
	if target.is_empty(): return
	if bool(target.get("completed", false)):
		var t := clampf(finish_age / SETTLE_TIME, 0, 1)
		shown_percent = lerpf(_finish_from, float(target.percent), 1.0 - pow(1.0 - t, 3))
	else:
		shown_percent = lerpf(shown_percent, float(target.percent), 1.0 - exp(-maxf(0.0, delta) * 14.0)) if delta > 0 else float(target.percent)
	centre = _anchor.follow(delta, bike, bounds, SIZE, LaneSmashCadenceGauge.BIKE_GAP)

static func color_for(percent: float) -> Color:
	var stops := [Color("69d8ff"), Color("7aefc5"), Color("ffd479"), Color("ed91ff"), Color("c1b8ff"), Color("e2f8ff"), Color.WHITE]
	var thresholds := [0.0, 100.0, 200.0, 300.0, 450.0, 600.0, 900.0]
	for i in range(1, thresholds.size()):
		if percent <= thresholds[i]: return stops[i - 1].lerp(stops[i], clampf((percent - thresholds[i - 1]) / (thresholds[i] - thresholds[i - 1]), 0, 1))
	return stops[-1]

func failed() -> bool:
	return bool(target.get("completed", false)) and not bool(target.get("unlocked", false))

func pop_scale(reduced := false) -> float:
	if reduced or failed() or not bool(target.get("completed", false)): return 1.0
	var t := (finish_age - SETTLE_TIME) / 0.45
	if t < 0 or t >= 1: return 1.0
	var strength := lerpf(0.08, 0.18, clampf((float(target.percent) - 100) / 200, 0, 1))
	return 1.0 + sin(t * PI) * strength * (1.0 - t * 0.3)

func displayed_percent() -> int:
	# Never round 99.9% up to a misleading 100%.
	return floori(maxf(0, minf(shown_percent, float(target.get("percent", 0)))))

func paint(canvas: CanvasItem, digits: Font, reduced := false) -> void:
	if alpha <= 0.001 or target.is_empty() or centre.x < 0: return
	var tone := LaneSmashLook.DANGER if failed() else color_for(shown_percent)
	var number := "%d%%" % displayed_percent()
	# Reserve room for the largest finish pop; larger values shrink to fit, never cap.
	var font_size := 100
	var width := digits.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var safe_width := (SIZE.x - 40.0) / 1.18
	if width > safe_width:
		font_size = maxi(24, floori(font_size * safe_width / width))
		width = digits.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# A quiet rounded glass backing keeps the lone number legible over the tunnel.
	# It stays still during the number's finish pop; all animation fits inside its padding.
	if _backplate == null:
		_backplate = StyleBoxFlat.new()
		_backplate.set_corner_radius_all(28)
		_backplate.set_border_width_all(1)
		_backplate.shadow_size = 6
		_backplate.shadow_offset = Vector2(0, 3)
	_backplate.bg_color = Color("07121e", 0.76 * alpha)
	_backplate.border_color = Color(tone, 0.3 * alpha)
	_backplate.shadow_color = Color(0, 0, 0, 0.22 * alpha)
	var backing_size := Vector2(maxf(156, width * 1.18 + 40), font_size * 1.18 + 28)
	canvas.draw_style_box(_backplate, Rect2(centre - backing_size * 0.5, backing_size))
	canvas.draw_set_transform(centre, 0, Vector2.ONE * pop_scale(reduced))
	var baseline := Vector2(-width * 0.5, font_size * 0.31)
	# Match the existing score effects: color halo, dark edge, then clear tabular digits.
	# No progress bar, ticks or secondary labels suggesting a percentage limit.
	canvas.draw_string_outline(digits, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 15, Color(tone, alpha * 0.18))
	canvas.draw_string_outline(digits, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color("07121e", alpha * 0.98))
	canvas.draw_string(digits, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(tone, alpha))
	canvas.draw_set_transform(Vector2.ZERO)
	# One restrained expanding arc at successful completion; never on a failed burst.
	if not reduced and bool(target.completed) and bool(target.unlocked):
		var t := (finish_age - SETTLE_TIME) / 0.55
		if t >= 0 and t < 1:
			canvas.draw_arc(centre, 66 + 44 * t, -PI * 0.9, -PI * 0.1, 32, Color(tone, (1.0 - t) * alpha * 0.8), 3.0 * (1.0 - t) + 1, true)
