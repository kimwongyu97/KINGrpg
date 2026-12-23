class_name VirtualJoystick
extends Control

## 마을 광장 가상 조이스틱 — 화면 왼쪽 아래 영역 아무 곳이나 터치하면 그 지점이 조이스틱 중심이 된다.
## 손가락을 끌면 클래식 2D MMORPG(〈아이모〉)·D-패드처럼 8방향으로 딱 떨어지는 풀 스피드 입력
## (direction, 길이 0 또는 1)을 내보내고, 손을 떼면 그 즉시 0이 된다. (가속 · 관성 · 미끄러짐 없음)

signal direction_changed(dir: Vector2)
## 조이스틱을 잡은 손가락과 다른 손가락이 조이스틱 영역 안을 짧게 탭했을 때 — 화면 좌표.
## (조이스틱이 다른 손가락을 뺏지 않고, 그 아래 월드의 NPC·모험가 선택으로 넘긴다.)
signal secondary_tap(screen_pos: Vector2)

const STICK_RADIUS := 64.0
## 중심에서 약 19px — 스틱을 살짝 스치는 손떨림으로 캐릭터가 스르르 미끄러지지 않게 넉넉히 잡는다.
const DEAD_ZONE := 0.30
const BASE_RADIUS := 74.0
const KNOB_RADIUS := 30.0
const OCTANT_COUNT := 8

var direction: Vector2 = Vector2.ZERO
var active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _secondary_touch_index: int = -1
var _secondary_touch_start: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset()


## 아날로그 입력을 8방향 · 풀 스피드(길이 1) 디지털 입력으로 다듬는다. 데드존 안이면 0.
static func snap_direction(raw: Vector2) -> Vector2:
	if raw.length() < DEAD_ZONE:
		return Vector2.ZERO
	var step: float = TAU / float(OCTANT_COUNT)
	var octant: int = int(round(raw.angle() / step))
	var snapped := Vector2(round(cos(octant * step)), round(sin(octant * step)))
	return snapped.normalized()


## 조이스틱 상태를 완전히 초기화한다 — 손을 떼지 못한 채 모달이 열리거나 앱 포커스를 잃어도
## 방향이 남아 캐릭터가 계속 미끄러지지 않도록.
func reset() -> void:
	active = false
	_touch_index = -1
	_secondary_touch_index = -1
	_knob = Vector2.ZERO
	_set_direction(Vector2.ZERO)
	queue_redraw()


## 화면 어디서 손을 떼더라도(조이스틱 영역 밖 · 모달 위) 놓친 해제 이벤트를 반드시 잡는다.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed and event.index == _secondary_touch_index:
			# 조이스틱 영역 안에서 누른 다른 손가락의 해제 — 짧은 탭이면 조이스틱 아래 월드 탭으로 넘긴다.
			# (_gui_input 은 놓친 해제를 못 받을 수 있어 _input 에서 화면 좌표로 마무리한다.)
			_secondary_touch_index = -1
			if event.position.distance_to(_secondary_touch_start) <= 32.0:
				secondary_tap.emit(event.position)
	if not active:
		return
	if event is InputEventScreenTouch:
		if not event.pressed and event.index == _touch_index:
			_end()
	elif event is InputEventMouseButton:
		# 실제 마우스(터치 에뮬레이션 device=-1 이 아닌) 로 잡은 경우에만 마우스 해제로 끝낸다.
		# 터치로 잡은 조이스틱은 해당 손가락 ScreenTouch 해제로만 끝낸다.
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _touch_index < 0:
			_end()


func rest_center() -> Vector2:
	return Vector2(112.0, maxf(size.y - 112.0, 112.0))


func _gui_input(event: InputEvent) -> void:
	# _gui_input 으로 들어오는 마우스·터치(InputEventScreenTouch/ScreenDrag) 좌표는
	# 이미 이 컨트롤의 로컬 좌표계다. make_input_local(event)를 한 번 더 적용하면
	# 컨트롤의 global_position.y(화면 높이의 절반가량)만큼 위로 밀려서
	# 조이스틱 그래픽이 손가락이 닿은 곳이 아니라 화면 위쪽에 떴다.
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# 아직 잡은 손가락이 없을 때만 시작한다 (에뮬레이션 마우스가 먼저 와도 ScreenTouch 가 index 를 물려받는다).
				if _touch_index < 0 and not active:
					_begin(event.position)
			elif active and _touch_index < 0:
				_end()
			accept_event()
	elif event is InputEventMouseMotion:
		if active and _touch_index < 0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_move(event.position)
			accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _touch_index < 0 and not active:
				# 조이스틱 영역에 처음 닿은 손가락을 주인 손가락으로 잡는다.
				_touch_index = event.index
				_begin(event.position)
				accept_event()
			elif active and _touch_index < 0:
				# 터치 에뮬레이션 마우스가 먼저 조이스틱을 열었으면 이 손가락의 index 를 기록한다.
				_touch_index = event.index
				accept_event()
			elif event.index == _touch_index:
				_begin(event.position)
				accept_event()
			else:
				# 다른 손가락은 조이스틱을 뺏지 않는다 — 이 영역 안에서 짧은 탭이면 _input 의 해제 처리에서
				# 조이스틱 아래 월드 탭(secondary_tap)으로 넘긴다.
				if _secondary_touch_index < 0:
					_secondary_touch_index = event.index
					_secondary_touch_start = get_global_transform() * event.position
		else:
			if event.index == _touch_index:
				_end()
				accept_event()
	elif event is InputEventScreenDrag:
		# 조이스틱을 잡은 손가락(index)의 드래그만 따른다 — 다른 손가락이 스틱을 끌지 못하게.
		if active and event.index == _touch_index:
			_move(event.position)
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
	_set_direction(snap_direction(offset / STICK_RADIUS))
	queue_redraw()


func _end() -> void:
	active = false
	_touch_index = -1
	_knob = Vector2.ZERO
	_set_direction(Vector2.ZERO)
	queue_redraw()


func _set_direction(dir: Vector2) -> void:
	dir = snap_direction(dir)
	if dir == direction:
		return
	direction = dir
	direction_changed.emit(direction)


## 테스트 · 외부 제어용.
func set_direction(dir: Vector2) -> void:
	_set_direction(dir)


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
