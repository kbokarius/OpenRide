class_name LaneSmashBurstGauge
extends RefCounted
## Presentation-only burst charge. The authoritative integer threshold lives in NeonRules.
const SIZE := Vector2(280, 300)
const RESULT_HOLD := 1.35
const SETTLE_TIME := 0.18
var target: Dictionary = {}
var alpha := 0.0
var shown_percent := 0.0
var centre := Vector2(-1, -1)
var finish_age := -1.0
var _finish_from := 0.0
var _anchor := LaneSmashBikeGaugeAnchor.new()
var _style: StyleBoxFlat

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
	var stops := [Color("69d8ff"), Color("7aefc5"), Color("ffd479"), Color("ed91ff"), Color("fff1ff")]
	var thresholds := [0.0, 100.0, 200.0, 300.0, 500.0]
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

func paint(canvas: CanvasItem, caps: Font, digits: Font, look: LaneSmashMenuTheme, reduced := false) -> void:
	if alpha <= 0.001 or target.is_empty() or centre.x < 0: return
	var tone := LaneSmashLook.DANGER if failed() else color_for(shown_percent)
	if _style == null: _style = look._shape(Color(LaneSmashMenuTheme.SURFACE, 0.92), Color(tone, 0.6), 2)
	_style.bg_color.a = 0.92 * alpha
	_style.border_color = Color(tone, 0.6 * alpha)
	var origin := centre - SIZE * 0.5
	canvas.draw_style_box(_style, Rect2(origin, SIZE))
	_center(canvas, caps, "POWER BURST", origin, 39, 25, tone)
	var number := "%d%%" % displayed_percent()
	var scale := pop_scale(reduced)
	var anchor := origin + Vector2(SIZE.x * 0.5, 106)
	canvas.draw_set_transform(anchor, 0, Vector2.ONE * scale)
	var font_size := 76 if number.length() <= 4 else 62 if number.length() <= 5 else 48
	var width := digits.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string_outline(digits, Vector2(-width * 0.5, 23), number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("07121e", alpha))
	canvas.draw_string(digits, Vector2(-width * 0.5, 23), number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(tone, alpha))
	canvas.draw_set_transform(Vector2.ZERO)
	# Three readable segments. Filling 300% never caps the number or score above it.
	var bar := Rect2(origin + Vector2(24, 160), Vector2(SIZE.x - 48, 15))
	canvas.draw_rect(bar, Color("25344a", alpha))
	var fill := clampf(shown_percent / 300.0, 0, 1)
	for i in 24:
		var start := i / 24.0
		if start >= fill: break
		canvas.draw_rect(Rect2(bar.position + Vector2(start * bar.size.x, 0), Vector2((minf(fill, (i + 1) / 24.0) - start) * bar.size.x, bar.size.y)), Color(LaneSmashLook.DANGER if failed() else color_for(start * 300), alpha))
	for i in range(1, 4):
		var x := bar.position.x + bar.size.x * i / 3.0
		canvas.draw_line(Vector2(x, bar.position.y - 3), Vector2(x, bar.end.y + 3), Color(tone, alpha), 2)
		canvas.draw_string(digits, Vector2(x - 26, bar.end.y + 27), str(i * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(tone, alpha))
	var word := "REACH 100%" if shown_percent < 100 else "KEEP PUSHING"
	if not bool(target.active): word = "GET READY"
	elif not bool(target.inLane) and not bool(target.completed): word = "FOLLOW THE LANE"
	if bool(target.completed): word = "BURST COMPLETE" if not failed() else "UNDER 100%"
	_center(canvas, caps, word, origin, 242, 24, tone)
	var detail := "+%s POINTS" % HudTheme.grouped(int(target.points)) if bool(target.unlocked) else "0 POINTS"
	_center(canvas, digits, detail, origin, 277, 26, tone if bool(target.completed) else LaneSmashMenuTheme.TEXT)
	# One restrained expanding ring at successful completion; never on a failed burst.
	if not reduced and bool(target.completed) and bool(target.unlocked):
		var t := (finish_age - SETTLE_TIME) / 0.55
		if t >= 0 and t < 1:
			canvas.draw_arc(anchor, 66 + 44 * t, -PI * 0.9, -PI * 0.1, 32, Color(tone, (1.0 - t) * alpha * 0.8), 3.0 * (1.0 - t) + 1, true)

func _center(canvas: CanvasItem, font: Font, text: String, origin: Vector2, y: float, size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string(font, origin + Vector2((SIZE.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))
