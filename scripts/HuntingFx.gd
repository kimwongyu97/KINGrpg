class_name HuntingFx
extends Node2D

## 사냥터 전투 연출 — 월드 좌표에 뜨는 데미지 숫자 · 타격 스파크 · 참격 이펙트.
## HuntingGround 가 Actors 위(z_index 60)에 FxLayer 로 붙이고, 전투 계산에서 spawn_* 를 호출한다.

const DAMAGE_LIFE := 0.72
const DAMAGE_RISE := 38.0
const SPARK_LIFE := 0.22
const SLASH_LIFE := 0.16

var _floats: Array = []
var _sparks: Array = []
var _slashes: Array = []
var _time: float = 0.0


func spawn_damage(world_pos: Vector2, amount: int, crit: bool = false, to_player: bool = false) -> void:
	var text: String = str(amount)
	var color: Color = Color(1.0, 1.0, 1.0, 1.0)
	var size: int = 24
	if to_player:
		color = Color(1.0, 0.42, 0.42, 1.0)
		size = 23
	elif crit:
		text = "%d!" % amount
		color = Color(1.0, 0.86, 0.28, 1.0)
		size = 32
	_floats.append({
		"text": text,
		"pos": world_pos + Vector2(randf_range(-8.0, 8.0), -10.0),
		"color": color,
		"size": size,
		"age": 0.0,
		"life": DAMAGE_LIFE,
		"vx": randf_range(-10.0, 10.0),
	})


func spawn_spark(world_pos: Vector2, color: Color = Color(1.0, 0.95, 0.7, 1.0)) -> void:
	_sparks.append({"pos": world_pos, "color": color, "age": 0.0, "life": SPARK_LIFE})


func spawn_slash(world_pos: Vector2, angle: float, color: Color = Color(1.0, 0.97, 0.82, 1.0)) -> void:
	_slashes.append({"pos": world_pos, "angle": angle, "color": color, "age": 0.0, "life": SLASH_LIFE})


func clear_all() -> void:
	_floats.clear()
	_sparks.clear()
	_slashes.clear()
	queue_redraw()


func float_count() -> int:
	return _floats.size()


func last_damage_text() -> String:
	if _floats.is_empty():
		return ""
	return str(_floats[_floats.size() - 1]["text"])


func _process(delta: float) -> void:
	_time += delta
	var alive := false
	var floats: Array = []
	for f in _floats:
		f["age"] = float(f["age"]) + delta
		if float(f["age"]) < float(f["life"]):
			floats.append(f)
			alive = true
	_floats = floats
	var sparks: Array = []
	for s in _sparks:
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) < float(s["life"]):
			sparks.append(s)
			alive = true
	_sparks = sparks
	var slashes: Array = []
	for sl in _slashes:
		sl["age"] = float(sl["age"]) + delta
		if float(sl["age"]) < float(sl["life"]):
			slashes.append(sl)
			alive = true
	_slashes = slashes
	if alive or not _floats.is_empty() or not _sparks.is_empty() or not _slashes.is_empty():
		queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	for s in _sparks:
		var t: float = clampf(float(s["age"]) / float(s["life"]), 0.0, 1.0)
		var p: Vector2 = s["pos"]
		var c: Color = s["color"]
		var alpha: float = 1.0 - t
		var r: float = 8.0 + 26.0 * t
		for i in range(8):
			var ang: float = float(i) * TAU / 8.0 + 0.35
			var p0: Vector2 = p + Vector2(cos(ang), sin(ang) * 0.6) * (r * 0.45)
			var p1: Vector2 = p + Vector2(cos(ang), sin(ang) * 0.6) * r
			draw_line(p0, p1, Color(c.r, c.g, c.b, alpha), 3.0)
		draw_rect(Rect2(p.x - 4.0, p.y - 4.0, 8.0, 8.0), Color(1, 1, 1, alpha))
	for sl in _slashes:
		var t: float = clampf(float(sl["age"]) / float(sl["life"]), 0.0, 1.0)
		var p: Vector2 = sl["pos"]
		var ang: float = float(sl["angle"])
		var c: Color = sl["color"]
		var alpha: float = 1.0 - t * t
		var radius: float = 52.0 + 10.0 * t
		var start: float = ang - 0.95 + 0.5 * t
		var end: float = ang + 0.85 - 0.35 * t
		draw_arc(p, radius, start, end, 18, Color(c.r, c.g, c.b, alpha), 7.0, true)
		draw_arc(p, radius - 9.0, start + 0.15, end - 0.1, 16, Color(1.0, 0.72, 0.36, alpha * 0.85), 3.0, true)
	if font != null:
		for f in _floats:
			var t: float = clampf(float(f["age"]) / float(f["life"]), 0.0, 1.0)
			var alpha: float = 1.0 if t < 0.65 else clampf((1.0 - t) / 0.35, 0.0, 1.0)
			var c: Color = f["color"]
			var p: Vector2 = (f["pos"] as Vector2) + Vector2(float(f["vx"]) * t, -DAMAGE_RISE * (1.0 - (1.0 - t) * (1.0 - t)))
			var size: int = int(f["size"])
			var text: String = str(f["text"])
			var w: float = 180.0
			var x: float = p.x - w * 0.5
			var outline: Color = Color(0.05, 0.04, 0.1, 0.95 * alpha)
			for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				draw_string(font, Vector2(x + off.x, p.y + off.y), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, outline)
			draw_string(font, Vector2(x, p.y), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, Color(c.r, c.g, c.b, alpha))
