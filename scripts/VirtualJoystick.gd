class_name VirtualJoystick
extends Control

## 마을 광장 가상 조이스틱 — 화면 왼쪽 아래 영역 아무 곳이나 터치하면 그 지점이 조이스틱 중심이 된다.
## 손가락을 끌면 방향 벡터(direction, 길이 0~1)를 내보내고, 손을 떼면 0이 된다.

signal direction_changed(dir: Vector2)

const STICK_RADIUS := 64.0
const DEAD_ZONE := 0.14
const BASE_RADIUS := 74.0
const KNOB_RADIUS := 30.0

var direction: Vector2 = Vector2.ZERO
var active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _touch_index: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)


func rest_center() -> Vector2:
	return Vector2(112.0, maxf(size.y - 112.0, 112.0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_begin(event.position)
			else:
				_end()
			accept_event()
	elif event is InputEventMouseMotion:
		if active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_move(event.position)
			accept_event()
	elif event is InputEventScreenTouch:
		var local: InputEventScreenTouch = make_input_local(event) as InputEventScreenTouch
		if local != null:
			if local.pressed and _touch_index < 0:
				_touch_index = local.index
				_begin(local.position)
			elif not local.pressed and local.index == _touch_index:
				_touch_index = -1
				_end()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = make_input_local(event) as InputEventScreenDrag
		if drag != null and active:
			_move(drag.position)
			accept_event()


func _begin(pos: Vector2) -> void:
	active = true
	_origin = pos
	_knob = pos
	_set_direction(Vector2.ZERO)
	queue_redraw()


func _move(pos: Vector2) -> void:
	var offset: Vector2 = pos - _origin
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_knob = _origin + offset
	var dir: Vector2 = offset / STICK_RADIUS
	if dir.length() < DEAD_ZONE:
		dir = Vector2.ZERO
	_set_direction(dir)
	queue_redraw()


func _end() -> void:
	active = false
	_touch_index = -1
	_set_direction(Vector2.ZERO)
	queue_redraw()


func _set_direction(dir: Vector2) -> void:
	if dir.length() > 1.0:
		dir = dir.normalized()
	direction = dir
	direction_changed.emit(direction)


## 테스트 · 외부 제어용.
func set_direction(dir: Vector2) -> void:
	if dir.length() > 1.0:
		dir = dir.normalized()
	direction = dir
	direction_changed.emit(direction)


func _draw() -> void:
	var center: Vector2 = _origin if active else rest_center()
	# 바깥 테두리 링
	draw_circle(center, BASE_RADIUS, Color(0.08, 0.1, 0.2, 0.42))
	draw_arc(center, BASE_RADIUS, 0.0, TAU, 48, Color(0.96, 0.84, 0.48, 0.72), 4.0, true)
	draw_arc(center, BASE_RADIUS - 10.0, 0.0, TAU, 48, Color(0.7, 0.8, 1.0, 0.25), 2.0, true)
	# 방향 표시 화살표 (비활성 시 안내)
	if not active:
		var arrow_color := Color(0.95, 0.95, 1.0, 0.55)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0.0, -34.0), center + Vector2(-9.0, -22.0), center + Vector2(9.0, -22.0)
		]), arrow_color)
	# 노브
	var knob: Vector2 = _knob if active else center
	draw_circle(knob, KNOB_RADIUS, Color(0.23, 0.3, 0.52, 0.95))
	draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 36, Color(0.98, 0.9, 0.62, 0.95), 3.0, true)
	draw_circle(knob + Vector2(-6.0, -8.0), 8.0, Color(0.85, 0.9, 1.0, 0.45))
