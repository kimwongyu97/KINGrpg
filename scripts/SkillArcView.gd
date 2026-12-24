class_name SkillArcView
extends Control

## KINGrpg v19 — 스킬창 왼쪽 패널의 퀵슬롯 아크(부채꼴) 배경.
## 〈아이모〉 스킬창처럼 오른쪽 아래 기본 무기(평타) 원형 아이콘을 중심으로
## 왼쪽~위쪽을 감싸는 원호(아크) 위에 4개의 원형 퀵슬롯 버튼이 놓인다.
## 이 컨트롤은 원호 밴드 + 기본 무기 원형(검 · 활 · 지팡이)만 직접 그린다.
## (퀵슬롯 버튼 자체는 Town.gd 가 자식으로 올린다.)

const ARC_CENTER := Vector2(145.0, 188.0)
const ARC_RADIUS := 98.0
const ARC_START_DEG := 155.0
const ARC_END_DEG := 310.0
const WEAPON_RADIUS := 52.0
const ARC_WIDTH := 20.0

## 직업별 기본 무기 그림 — "sword" · "bow" · "staff"
var weapon_kind: String = "sword"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_weapon_kind(kind: String) -> void:
	weapon_kind = kind if kind in ["sword", "bow", "staff"] else "sword"
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = ARC_CENTER
	# 1) 원호 밴드 — 퀵슬롯들이 놓이는 밝은 흰색 띠 (양 끝 둥글게)
	draw_arc(center, ARC_RADIUS, deg_to_rad(ARC_START_DEG), deg_to_rad(ARC_END_DEG), 48, Color(0.78, 0.85, 0.95, 0.55), ARC_WIDTH + 4.0, true)
	draw_arc(center, ARC_RADIUS, deg_to_rad(ARC_START_DEG), deg_to_rad(ARC_END_DEG), 48, Color(1.0, 1.0, 1.0, 0.92), ARC_WIDTH, true)
	for deg in [ARC_START_DEG, ARC_END_DEG]:
		var p: Vector2 = center + Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg))) * ARC_RADIUS
		draw_circle(p, ARC_WIDTH * 0.5, Color(1.0, 1.0, 1.0, 0.92))
	# 2) 기본 무기(평타) 원형 — 살짝 그림자 + 밝은 하늘색 원
	draw_circle(center + Vector2(0.0, 4.0), WEAPON_RADIUS + 2.0, Color(0.62, 0.71, 0.87, 0.45))
	draw_circle(center, WEAPON_RADIUS + 2.0, Color(1.0, 1.0, 1.0, 0.95))
	draw_circle(center, WEAPON_RADIUS, Color(0.84, 0.89, 0.97, 0.98))
	draw_arc(center, WEAPON_RADIUS - 1.0, 0.0, TAU, 48, Color(0.70, 0.78, 0.92, 0.95), 2.5, true)
	_draw_weapon(center)


func _draw_weapon(center: Vector2) -> void:
	match weapon_kind:
		"bow":
			_draw_bow(center)
		"staff":
			_draw_staff(center)
		_:
			_draw_sword(center)


## 기본기 검 — 왼쪽 아래 손잡이에서 오른쪽 위 칼끝으로 기울인 한손검.
func _draw_sword(center: Vector2) -> void:
	var blade := Color(0.58, 0.67, 0.82, 0.95)
	var edge := Color(0.78, 0.85, 0.95, 0.98)
	var guard := Color(0.44, 0.53, 0.70, 0.95)
	var grip := Color(0.55, 0.47, 0.42, 0.95)
	# 칼날 (대각선)
	var tip: Vector2 = center + Vector2(22.0, -24.0)
	var base: Vector2 = center + Vector2(-8.0, 10.0)
	draw_line(base, tip, blade, 11.0, true)
	draw_line(base + Vector2(-2.5, 0.5), tip + Vector2(-2.5, -2.0), edge, 3.0, true)
	# 날 끝 삼각형
	var dir: Vector2 = (tip - base).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([
		tip + dir * 9.0,
		tip + perp * 6.0,
		tip - perp * 6.0,
	]), blade)
	# 가드 (칼날에 수직)
	var guard_center: Vector2 = base + dir * 2.0
	draw_line(guard_center + perp * 13.0, guard_center - perp * 13.0, guard, 6.0, true)
	# 손잡이 + 끝 장식
	var pommel: Vector2 = guard_center - dir * 15.0
	draw_line(guard_center, pommel, grip, 6.0, true)
	draw_circle(pommel, 4.5, guard)


## 기본기 활 — 왼쪽으로 볼록한 활 몸체 + 시위 + 오른쪽으로 놓인 화살.
func _draw_bow(center: Vector2) -> void:
	var wood := Color(0.55, 0.48, 0.42, 0.95)
	var wood_light := Color(0.72, 0.64, 0.55, 0.95)
	var string_col := Color(0.46, 0.55, 0.72, 0.9)
	var arrow_col := Color(0.52, 0.62, 0.8, 0.95)
	# 활 몸체 — 왼쪽으로 부풀은 원호 (중심을 오른쪽에 두고 115°~245°)
	var bow_center: Vector2 = center + Vector2(14.0, 0.0)
	draw_arc(bow_center, 30.0, deg_to_rad(118.0), deg_to_rad(242.0), 24, wood, 6.0, true)
	draw_arc(bow_center, 30.0, deg_to_rad(130.0), deg_to_rad(230.0), 24, wood_light, 2.0, true)
	# 시위 — 활 끝 두 점을 직선으로
	var top: Vector2 = bow_center + Vector2(cos(deg_to_rad(118.0)), sin(deg_to_rad(118.0))) * 30.0
	var bottom: Vector2 = bow_center + Vector2(cos(deg_to_rad(242.0)), sin(deg_to_rad(242.0))) * 30.0
	draw_line(top, bottom, string_col, 2.0, true)
	# 화살 — 시위 가운데에서 오른쪽으로
	var tail: Vector2 = (top + bottom) * 0.5
	var head: Vector2 = tail + Vector2(34.0, 0.0)
	draw_line(tail, head, arrow_col, 3.5, true)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(8.0, 0.0),
		head + Vector2(-4.0, 5.0),
		head + Vector2(-4.0, -5.0),
	]), arrow_col)


## 기본기 지팡이 — 왼쪽 아래 자루에서 오른쪽 위 구슬로 기울인 마법 지팡이.
func _draw_staff(center: Vector2) -> void:
	var rod := Color(0.55, 0.47, 0.42, 0.95)
	var gold := Color(0.86, 0.72, 0.36, 0.95)
	var orb := Color(0.56, 0.72, 0.96, 0.95)
	var orb_light := Color(0.82, 0.90, 1.0, 0.98)
	var grip: Vector2 = center + Vector2(-20.0, 22.0)
	var head: Vector2 = center + Vector2(12.0, -14.0)
	draw_line(grip, head, rod, 5.0, true)
	draw_line(grip + Vector2(1.5, -1.5), head + Vector2(1.5, -1.5), Color(0.70, 0.62, 0.54, 0.9), 1.5, true)
	# 구슬 받침 고리
	var orb_center: Vector2 = head + Vector2(8.0, -8.0)
	draw_arc(orb_center, 12.0, deg_to_rad(40.0), deg_to_rad(220.0), 16, gold, 4.0, true)
	draw_circle(orb_center, 10.0, orb)
	draw_circle(orb_center + Vector2(-3.0, -3.0), 3.5, orb_light)
	draw_arc(orb_center, 10.0, 0.0, TAU, 24, Color(0.34, 0.48, 0.74, 0.8), 1.5, true)
