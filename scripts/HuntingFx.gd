class_name HuntingFx
extends Node2D

## 사냥터 전투 연출 — 월드 좌표에 뜨는 데미지 숫자 · 타격 스파크 · 참격 이펙트 · 직업별 원거리 투사체.
## HuntingGround 가 Actors 위(z_index 60)에 FxLayer 로 붙이고, 전투 계산에서 spawn_* 를 호출한다.

signal projectile_hit(payload: Dictionary, world_pos: Vector2)

const DAMAGE_LIFE := 0.72
const DAMAGE_RISE := 38.0
const SPARK_LIFE := 0.22
const SLASH_LIFE := 0.16
const BURST_LIFE := 0.32
const ARROW_SPEED := 980.0
const MAGIC_MISSILE_SPEED := 760.0
const FIREBALL_SPEED := 720.0
const PROJECTILE_HIT_RADIUS := 20.0

var _floats: Array = []
var _sparks: Array = []
var _slashes: Array = []
var _projectiles: Array = []
var _bursts: Array = []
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


func spawn_slash(world_pos: Vector2, angle: float, color: Color = Color(1.0, 0.97, 0.82, 1.0), scale: float = 1.0) -> void:
	_slashes.append({"pos": world_pos, "angle": angle, "color": color, "age": 0.0, "life": SLASH_LIFE, "scale": scale})


## 원거리 투사체 — kind: "arrow"(궁수 화살) | "magic_missile"(법사 매직미사일).
## payload 에는 피해 계산에 필요한 정보(HuntingGround 가 만든 Dictionary)가 들어가고,
## 명중 순간 projectile_hit 시그널로 그대로 돌려준다.
func spawn_projectile(kind: String, from: Vector2, target_pos: Vector2, speed: float = 0.0, payload: Dictionary = {}) -> void:
	var spd: float = speed
	if spd <= 0.0:
		if kind == "arrow":
			spd = ARROW_SPEED
		elif kind == "fireball":
			spd = FIREBALL_SPEED
		else:
			spd = MAGIC_MISSILE_SPEED
	var delta_vec: Vector2 = target_pos - from
	var angle: float = delta_vec.angle() if delta_vec.length() > 0.01 else 0.0
	_projectiles.append({
		"kind": kind,
		"pos": from,
		"target_pos": target_pos,
		"speed": spd,
		"angle": angle,
		"age": 0.0,
		"trail": [],
		"payload": payload,
	})
	queue_redraw()


## 매직미사일 명중 — 푸른/보랏빛 마력이 터지는 버스트.
func spawn_magic_burst(world_pos: Vector2, color: Color = Color(0.72, 0.56, 1.0, 1.0)) -> void:
	_bursts.append({"pos": world_pos, "color": color, "age": 0.0, "life": BURST_LIFE})


## 화살 명중 — 작은 충격 링 + 스파크.
func spawn_arrow_hit(world_pos: Vector2) -> void:
	spawn_spark(world_pos, Color(1.0, 0.92, 0.66, 1.0))
	_bursts.append({"pos": world_pos, "color": Color(1.0, 0.86, 0.5, 1.0), "age": 0.0, "life": 0.18, "thin": true})


func slash_count() -> int:
	return _slashes.size()


func last_slash_scale() -> float:
	if _slashes.is_empty():
		return 0.0
	return float(_slashes[_slashes.size() - 1].get("scale", 1.0))


func clear_all() -> void:
	_floats.clear()
	_sparks.clear()
	_slashes.clear()
	_projectiles.clear()
	_bursts.clear()
	queue_redraw()


func projectile_count() -> int:
	return _projectiles.size()


func projectile_kinds() -> Array:
	var out: Array = []
	for p in _projectiles:
		out.append(str(p["kind"]))
	return out


func projectile_positions() -> Array:
	var out: Array = []
	for p in _projectiles:
		out.append(p["pos"])
	return out


func burst_count() -> int:
	return _bursts.size()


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
	# 원거리 투사체 — 대상(살아 있으면 추적)을 향해 날아가 명중하면 시그널을 보낸다.
	var projectiles: Array = []
	for pr in _projectiles:
		pr["age"] = float(pr["age"]) + delta
		var payload: Dictionary = pr["payload"]
		var target_node = payload.get("target", null)
		if target_node != null and is_instance_valid(target_node) and target_node is Node2D:
			pr["target_pos"] = (target_node as Node2D).position + Vector2(0.0, -36.0)
		var pos: Vector2 = pr["pos"]
		var target_pos: Vector2 = pr["target_pos"]
		var to_target: Vector2 = target_pos - pos
		var dist: float = to_target.length()
		var step: float = float(pr["speed"]) * delta
		if dist > 0.01:
			pr["angle"] = to_target.angle()
		var trail: Array = pr["trail"]
		trail.append(pos)
		if trail.size() > 8:
			trail.pop_front()
		if dist <= maxf(step, PROJECTILE_HIT_RADIUS):
			projectile_hit.emit(payload, target_pos)
			alive = true
			continue
		pr["pos"] = pos + to_target.normalized() * step
		projectiles.append(pr)
		alive = true
	_projectiles = projectiles
	var bursts: Array = []
	for b in _bursts:
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) < float(b["life"]):
			bursts.append(b)
			alive = true
	_bursts = bursts
	if alive:
		queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	# 원거리 투사체 — 화살은 진행 방향으로 회전한 픽셀 화살, 매직미사일은 궤적을 남기는 빛구.
	for pr in _projectiles:
		var kind: String = str(pr["kind"])
		var pos: Vector2 = pr["pos"]
		var ang: float = float(pr["angle"])
		var trail: Array = pr["trail"]
		if kind == "arrow":
			for ti in range(trail.size()):
				var tp: Vector2 = trail[ti]
				var ta: float = float(ti + 1) / float(trail.size() + 1)
				draw_rect(Rect2(floor(tp.x) - 1.0, floor(tp.y) - 1.0, 3.0, 3.0), Color(1.0, 0.92, 0.7, ta * 0.5))
			draw_set_transform(pos, ang, Vector2.ONE)
			# 화살대 + 화살촉 + 깃털 (픽셀 도트)
			draw_line(Vector2(-22.0, 0.0), Vector2(14.0, 0.0), Color(0.2, 0.14, 0.08, 0.95), 5.0, true)
			draw_line(Vector2(-22.0, 0.0), Vector2(14.0, 0.0), Color(0.86, 0.68, 0.38, 1.0), 3.0, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(22.0, 0.0), Vector2(10.0, -7.0), Vector2(12.0, 0.0), Vector2(10.0, 7.0)
			]), Color(0.9, 0.95, 1.0, 1.0))
			draw_colored_polygon(PackedVector2Array([
				Vector2(18.0, 0.0), Vector2(10.0, -4.0), Vector2(12.0, 0.0), Vector2(10.0, 4.0)
			]), Color(0.55, 0.78, 0.92, 1.0))
			draw_rect(Rect2(-24.0, -5.0, 7.0, 10.0), Color(0.45, 0.86, 0.55, 1.0))
			draw_rect(Rect2(-20.0, -3.0, 6.0, 6.0), Color(0.95, 0.98, 0.9, 1.0))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif kind == "fireball":
			# 파이어볼 — 주황빛 불꼬리 + 밝은 불덩이(매직미사일과 같은 픽셀 오브 톤, 색만 불꽃 계열)
			for ti in range(trail.size()):
				var fpt: Vector2 = trail[ti]
				var fta: float = float(ti + 1) / float(trail.size() + 1)
				var fsz: float = 3.0 + 5.0 * fta
				draw_rect(Rect2(floor(fpt.x - fsz * 0.5), floor(fpt.y - fsz * 0.5), fsz, fsz), Color(0.95, 0.42, 0.12, fta * 0.65))
				draw_rect(Rect2(floor(fpt.x) - 1.0, floor(fpt.y) - 1.0, 2.0, 2.0), Color(1.0, 0.86, 0.45, fta * 0.85))
			draw_circle(pos, 19.0, Color(1.0, 0.42, 0.1, 0.3))
			draw_circle(pos, 12.5, Color(1.0, 0.56, 0.16, 0.94))
			draw_circle(pos, 7.5, Color(1.0, 0.88, 0.5, 1.0))
			draw_rect(Rect2(floor(pos.x) - 2.0, floor(pos.y) - 2.0, 4.0, 4.0), Color(1.0, 1.0, 0.92, 1.0))
			for si in range(4):
				var fang: float = _time * 7.0 + float(si) * TAU / 4.0
				var fp2: Vector2 = pos + Vector2(cos(fang), sin(fang)) * 15.0
				draw_rect(Rect2(floor(fp2.x), floor(fp2.y), 3.0, 3.0), Color(1.0, 0.72, 0.3, 0.85))
		else:
			# 매직미사일 — 보랏빛 꼬리 + 밝은 아케인 오브
			for ti in range(trail.size()):
				var mpt: Vector2 = trail[ti]
				var mta: float = float(ti + 1) / float(trail.size() + 1)
				var tsz: float = 3.0 + 4.0 * mta
				draw_rect(Rect2(floor(mpt.x - tsz * 0.5), floor(mpt.y - tsz * 0.5), tsz, tsz), Color(0.62, 0.45, 1.0, mta * 0.7))
				draw_rect(Rect2(floor(mpt.x) - 1.0, floor(mpt.y) - 1.0, 2.0, 2.0), Color(0.85, 0.95, 1.0, mta * 0.8))
			draw_circle(pos, 17.0, Color(0.55, 0.36, 1.0, 0.32))
			draw_circle(pos, 11.0, Color(0.68, 0.5, 1.0, 0.92))
			draw_circle(pos, 6.5, Color(0.94, 0.9, 1.0, 1.0))
			draw_rect(Rect2(floor(pos.x) - 2.0, floor(pos.y) - 2.0, 4.0, 4.0), Color(1.0, 1.0, 1.0, 1.0))
			for si in range(4):
				var sang: float = _time * 6.0 + float(si) * TAU / 4.0
				var sp2: Vector2 = pos + Vector2(cos(sang), sin(sang)) * 14.0
				draw_rect(Rect2(floor(sp2.x), floor(sp2.y), 3.0, 3.0), Color(0.78, 0.9, 1.0, 0.85))
	# 원거리 명중 버스트
	for b in _bursts:
		var bt: float = clampf(float(b["age"]) / float(b["life"]), 0.0, 1.0)
		var bp: Vector2 = b["pos"]
		var bc: Color = b["color"]
		var ba: float = 1.0 - bt
		var br: float = 10.0 + 34.0 * bt
		if bool(b.get("thin", false)):
			draw_arc(bp, br, 0.0, TAU, 24, Color(bc.r, bc.g, bc.b, ba * 0.9), 3.0, true)
		else:
			draw_circle(bp, br * 0.7, Color(bc.r, bc.g, bc.b, ba * 0.22))
			draw_arc(bp, br, 0.0, TAU, 28, Color(bc.r, bc.g, bc.b, ba), 4.0, true)
			draw_arc(bp, br * 0.62, bt * 4.0, bt * 4.0 + TAU * 0.75, 20, Color(0.95, 0.98, 1.0, ba * 0.9), 2.5, true)
			for i in range(8):
				var bang: float = float(i) * TAU / 8.0 + 0.3
				var bp0: Vector2 = bp + Vector2(cos(bang), sin(bang)) * (br * 0.45)
				var bp1: Vector2 = bp + Vector2(cos(bang), sin(bang)) * (br * 1.05)
				draw_line(bp0, bp1, Color(1.0, 1.0, 1.0, ba * 0.9), 3.0)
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
		var sl_scale: float = float(sl.get("scale", 1.0))
		var alpha: float = 1.0 - t * t
		var radius: float = (52.0 + 10.0 * t) * sl_scale
		var start: float = ang - 0.95 + 0.5 * t
		var end: float = ang + 0.85 - 0.35 * t
		draw_arc(p, radius, start, end, 18, Color(c.r, c.g, c.b, alpha), 7.0 * sl_scale, true)
		draw_arc(p, radius - 9.0 * sl_scale, start + 0.15, end - 0.1, 16, Color(1.0, 0.72, 0.36, alpha * 0.85), 3.0 * sl_scale, true)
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
