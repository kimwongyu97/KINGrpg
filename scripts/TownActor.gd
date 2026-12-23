class_name TownActor
extends Node2D

## 마을 광장에 서는 캐릭터(플레이어 · NPC · 다른 모험가).
## CharacterPreview 와 똑같은 128×128 SD 도트 스프라이트(기본 바디 + 헤어 오버레이 틴트)를
## TEXTURE_FILTER_NEAREST 로 그린다.
## - 좌우 방향 전환(flip) · 4프레임 걷기 사이클(다리 보폭 · 홉 · 기울기 · 발밑 먼지) · 바닥 그림자
## - 머리 위 이름표(닉네임 + [직업]) · 채팅 말풍선
## - 사냥터 포탈은 전용 포탈 그래픽으로 그린다.

const SPRITE_SIZE := 128
const SPRITE_DIR := "res://assets/sprites/"
const MONSTER_SPRITE_DIR := "res://assets/sprites/monsters/"
const MONSTER_DEATH_DURATION := 0.45
const NAMED_NAME_COLOR := Color(1.0, 0.86, 0.36, 1.0)
const NAMED_BAR_COLOR := Color(0.98, 0.74, 0.22, 1.0)

# --- 걷기 모션 (클래식 2D 픽셀 MMORPG 4프레임 사이클, ~9 FPS) ---
# 0: 왼발 접지(뒤) · 1: 통과(오른발 들며 앞으로) · 2: 오른발 접지(뒤) · 3: 통과(왼발 들며 앞으로)
const WALK_PHASE_COUNT := 4
const WALK_FPS := 9.0
const WALK_HOP_Y_BY_PHASE := [0, -3, 0, -3]         # 몸 전체 정수 픽셀 홉
const WALK_SWAY_X_BY_PHASE := [-1, 0, 1, 0]          # 좌우 무게중심 이동
const WALK_TILT_DEG_BY_PHASE := [-2.5, 0.0, 2.5, 0.0] # 상체 스웨이 기울기(도)
const WALK_SHADOW_SCALE_BY_PHASE := [1.0, 0.84, 1.0, 0.84]
const WALK_SHADOW_ALPHA_BY_PHASE := [0.32, 0.22, 0.32, 0.22]
## 프레임별 [왼쪽 다리, 오른쪽 다리] 가로 보폭 이동 px — 스프라이트 기준(좌우 반전은 flip 이 처리).
const WALK_LEG_SHIFT_BY_PHASE := [[-3, 3], [1, -1], [3, -3], [-1, 1]]
## 프레임별 [왼쪽 발, 오른쪽 발] 들림 px — 다리 아래 5줄(발)만 위로 당긴다.
const WALK_FOOT_LIFT_BY_PHASE := [[1, 0], [0, 2], [0, 1], [2, 0]]
const WALK_LEG_SCAN_DEPTH := 30
const WALK_FOOT_ROWS := 5

## 기본 바디 스프라이트에서 한 번만 파생해 캐시하는 4프레임 보폭 텍스처.
static var _walk_frames_cache: Dictionary = {}
## 스프라이트별 다리 영역 메타데이터(디버그·테스트용).
static var _walk_leg_info_cache: Dictionary = {}

const ACCENTS := {
	"": Color(0.62, 0.68, 0.85, 1),
	"warrior": Color(0.960784, 0.788235, 0.337255, 1),
	"ranger": Color(0.45, 0.86, 0.55, 1),
	"mage": Color(0.98, 0.58, 0.28, 1),
}

const HAIR_SPRITES := {
	"short_cut": "hair_m_shortcut",
	"buzz": "hair_m_buzz",
	"super_perm": "hair_m_perm",
	"part": "hair_m_part",
	"bob": "hair_f_bob",
	"straight": "hair_f_long",
	"ponytail": "hair_f_ponytail",
	"wave": "hair_f_wave",
}

const TAG_BY_NPC_KIND := {
	"shop": "[잡화상점]",
	"smith": "[대장장이]",
	"exchange": "[거래소]",
	"portal": "[사냥터]",
}

# --- 발밑 타겟 링 색상 (대상 유형별) ---
# NPC: 따뜻한 금색 · 사냥터 포탈: 시안(청록) · 다른 모험가: 하늘색 + 주황 포인트
# 사냥터 몬스터(향후)용 빨강은 예약해 둔다.
const TARGET_RING_COLOR_NPC := Color(1.0, 0.84, 0.36, 1.0)
const TARGET_RING_COLOR_PORTAL := Color(0.32, 0.9, 1.0, 1.0)
const TARGET_RING_COLOR_PLAYER := Color(0.45, 0.74, 1.0, 1.0)
const TARGET_RING_COLOR_PLAYER_ACCENT := Color(1.0, 0.62, 0.24, 1.0)
const TARGET_RING_COLOR_ENEMY := Color(1.0, 0.3, 0.3, 1.0)
const TARGET_RING_COLOR_ENEMY_ACCENT := Color(1.0, 0.72, 0.62, 1.0)
const TARGET_RING_OUTER_RADIUS := 52.0
const TARGET_RING_INNER_RADIUS := 43.0
const TARGET_RING_SQUASH_Y := 0.42

var actor_name: String = ""
var class_id: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"
var npc_kind: String = ""
var is_npc: bool = false
var is_portal: bool = false
var is_player: bool = false
var npc_title: String = ""

var is_enemy: bool = false

# --- 몬스터 (사냥터) ---
## monster_state: "alive" | "dying" (쓰러지는 연출) | "dead" (리스폰 대기)
var is_monster: bool = false
var monster_type_id: String = ""
var monster_sprite_name: String = ""
var monster_hp: int = 0
var monster_max_hp: int = 0
var monster_state: String = "alive"
var monster_scale: float = 1.0
var monster_named: bool = false
var monster_aggro: float = 0.0
var monster_attack_cd: float = 0.0
var monster_move_dir: Vector2 = Vector2.ZERO
var monster_move_timer: float = 0.0
var monster_home: Vector2 = Vector2.ZERO
var monster_respawn_timer: float = 0.0
var monster_flash: float = 0.0
var monster_dying_time: float = 0.0
var monster_knock: Vector2 = Vector2.ZERO
var monster_bob_phase: float = 0.0
## 포탈 이름표 둘째 줄(태그) — 사냥터 포탈은 "[이동]" 같은 라벨을 직접 지정한다.
var portal_tag: String = ""
## 피격 플래시(플레이어 · 몬스터 공용) 남은 시간.
var _hit_flash: float = 0.0

## 현재 대상으로 선택되어 발밑 타겟 링이 표시되는지.
var is_targeted: bool = false
var target_ring_color: Color = TARGET_RING_COLOR_NPC

var facing: int = 1
var is_walking: bool = false
var walk_time: float = 0.0
## 현재 걷기 사이클 프레임(0~3). 정지 상태에서는 항상 0.
var walk_phase: int = 0

var _dust_puffs: Array = []
var _dust_seq: int = 0

var _time: float = 0.0
var _textures: Dictionary = {}
var _bubble_text: String = ""
var _bubble_time: float = 0.0
var _name_label: Label = null
var _role_label: Label = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


func set_character_data(data: Dictionary) -> void:
	actor_name = str(data.get("name", ""))
	class_id = str(data.get("class", ""))
	gender = "female" if str(data.get("gender", "male")) == "female" else "male"
	hair_style = str(data.get("hair_style", GameSession.default_hair_style_for(gender)))
	if not GameSession.HAIR_STYLES.has(hair_style) or str(GameSession.HAIR_STYLES[hair_style]["gender"]) != gender:
		hair_style = GameSession.default_hair_style_for(gender)
	hair_color = str(data.get("hair_color", GameSession.DEFAULT_HAIR_COLOR))
	if not GameSession.HAIR_COLORS.has(hair_color):
		hair_color = GameSession.DEFAULT_HAIR_COLOR
	queue_redraw()


func configure_as_player(data: Dictionary) -> void:
	set_character_data(data)
	is_player = true
	is_npc = false
	is_portal = false
	npc_kind = ""
	npc_title = ""
	queue_redraw()


func configure_as_npc(kind: String, title: String, data: Dictionary = {}) -> void:
	set_character_data(data)
	is_npc = true
	is_player = false
	npc_kind = kind
	npc_title = title
	actor_name = title
	is_portal = kind == "portal"
	queue_redraw()


func configure_as_partner(data: Dictionary) -> void:
	set_character_data(data)
	is_npc = false
	is_player = false
	is_portal = false
	is_enemy = false
	npc_kind = ""
	npc_title = ""
	queue_redraw()


## 사냥터 몬스터(슬라임)로 설정 — 2x 도트 몬스터 스프라이트를 그리고 빨간 타겟 링 대상이 된다.
func configure_as_monster(type_id: String, display_name: String, sprite_name: String, max_hp: int, sprite_scale: float = 1.0, named: bool = false) -> void:
	actor_name = display_name
	monster_type_id = type_id
	monster_sprite_name = sprite_name
	monster_max_hp = maxi(max_hp, 1)
	monster_hp = monster_max_hp
	monster_scale = sprite_scale
	monster_named = named
	monster_state = "alive"
	monster_flash = 0.0
	monster_dying_time = 0.0
	monster_aggro = 0.0
	monster_attack_cd = 0.0
	monster_respawn_timer = 0.0
	monster_move_dir = Vector2.ZERO
	monster_knock = Vector2.ZERO
	is_monster = true
	is_enemy = true
	is_player = false
	is_npc = false
	is_portal = false
	npc_kind = ""
	npc_title = ""
	class_id = ""
	queue_redraw()


## 사냥터 포탈 — 이름표 첫 줄(예: "포탈 → 슬라임 서식지 2")과 태그(예: "[귀환]")를 직접 지정한다.
func configure_as_portal(title_text: String, tag_text: String = "[이동]") -> void:
	actor_name = title_text
	npc_title = title_text
	portal_tag = tag_text
	is_npc = true
	is_portal = true
	is_player = false
	is_enemy = false
	is_monster = false
	npc_kind = "portal"
	queue_redraw()


## 몬스터가 아직 살아있어 타겟·공격 대상이 될 수 있는지.
func monster_is_alive() -> bool:
	return is_monster and monster_state == "alive"


## 피격 플래시를 켠다 — 몬스터는 흰빛으로 번쩍, 플레이어는 붉게 번쩍.
func flash_hit(duration: float = 0.16) -> void:
	_hit_flash = duration
	if is_monster:
		monster_flash = duration
	queue_redraw()


## 몬스터 사망 연출 시작 — 짧게 부풀며 사라진 뒤 "dead" 상태로 리스폰을 기다린다.
func start_monster_death() -> void:
	if not is_monster:
		return
	monster_state = "dying"
	monster_dying_time = 0.0
	monster_aggro = 0.0
	monster_move_dir = Vector2.ZERO
	monster_knock = Vector2.ZERO
	monster_flash = 0.0
	set_walking(false)
	queue_redraw()


## 리스폰 — 같은 자리에서 다시 살아난다.
func revive_monster(max_hp: int = -1) -> void:
	if max_hp > 0:
		monster_max_hp = max_hp
	monster_hp = monster_max_hp
	monster_state = "alive"
	monster_dying_time = 0.0
	monster_flash = 0.0
	monster_aggro = 0.0
	monster_attack_cd = 0.0
	monster_move_dir = Vector2.ZERO
	monster_knock = Vector2.ZERO
	monster_respawn_timer = 0.0
	set_targeted(false)
	queue_redraw()


## 상호작용·자동 타겟팅 대상이 될 수 있는지 (플레이어 자신 · 죽은 몬스터는 제외).
## 향후 사냥터 몬스터도 is_enemy 로 표시해 같은 대상 탐색에 그대로 쓴다.
func is_targetable() -> bool:
	if is_player:
		return false
	if is_monster:
		return monster_state == "alive"
	return true


## 이 액터 유형의 기본 타겟 링 색상.
func default_target_ring_color() -> Color:
	if is_enemy:
		return TARGET_RING_COLOR_ENEMY
	if is_npc:
		return TARGET_RING_COLOR_PORTAL if is_portal else TARGET_RING_COLOR_NPC
	return TARGET_RING_COLOR_PLAYER


## 타겟 링 위에 도는 포인터(다이아몬드) 강조색.
func target_ring_accent_color() -> Color:
	if is_enemy:
		return TARGET_RING_COLOR_ENEMY_ACCENT
	if is_npc:
		if is_portal:
			return Color(0.82, 0.98, 1.0, 1.0)
		return Color(1.0, 0.96, 0.76, 1.0)
	return TARGET_RING_COLOR_PLAYER_ACCENT


## 발밑 타겟 링을 켜고 끈다. ring_color 가 투명(기본값)이면 유형별 기본색을 쓴다.
func set_targeted(active: bool, ring_color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	is_targeted = active
	if active:
		target_ring_color = ring_color if ring_color.a > 0.0 else default_target_ring_color()
	queue_redraw()


## 머리 위 이름표 첫 줄 (플레이어: 닉네임 / NPC: 이름 / 포탈: 사냥터 포탈).
func nameplate_text() -> String:
	if actor_name != "":
		return actor_name
	return "모험가"


## 머리 위 이름표 둘째 줄 ([직업] 또는 NPC 태그).
func roleplate_text() -> String:
	if is_monster:
		return ""
	if is_npc:
		if is_portal and portal_tag != "":
			return portal_tag
		return str(TAG_BY_NPC_KIND.get(npc_kind, ""))
	if GameSession.CLASS_INFO.has(class_id):
		return "[%s]" % str(GameSession.CLASS_INFO[class_id]["name"])
	return ""


func accent_color() -> Color:
	if is_npc:
		if npc_kind == "portal":
			return Color(0.62, 0.86, 1.0, 1)
		return Color(0.98, 0.83, 0.42, 1)
	return ACCENTS.get(class_id, ACCENTS[""])


func base_sprite_name() -> String:
	var class_part: String = class_id if ACCENTS.has(class_id) and class_id != "" else "novice"
	return "base_%s_%s" % [class_part, gender]


func hair_sprite_name() -> String:
	var style_id: String = hair_style
	if not GameSession.HAIR_STYLES.has(style_id) or str(GameSession.HAIR_STYLES[style_id]["gender"]) != gender:
		style_id = GameSession.default_hair_style_for(gender)
	return str(HAIR_SPRITES.get(style_id, "hair_m_shortcut"))


func hair_modulate() -> Color:
	# 하위 호환용 — 이제는 modulate 곱셈 대신 HairTint 로 팔레트 재칠한다.
	var tint: Color = GameSession.hair_color_value(hair_color)
	return Color(minf(tint.r * 1.30, 1.0), minf(tint.g * 1.30, 1.0), minf(tint.b * 1.30, 1.0), 1.0)


## 현재 헤어 스타일 + 색상으로 다시 칠한 헤어 오버레이 텍스처.
func hair_texture() -> Texture2D:
	var source: Texture2D = _sprite_texture(hair_sprite_name())
	if source == null:
		return null
	return HairTint.texture_for(source, hair_sprite_name(), hair_color)


func facing_sign() -> int:
	return facing


func flip_h() -> bool:
	return facing < 0


func set_facing_x(dir_x: float) -> void:
	if dir_x < -0.05:
		facing = -1
	elif dir_x > 0.05:
		facing = 1


func set_walking(walking: bool, delta: float = 0.0) -> void:
	if not walking:
		# 정지 즉시 0프레임 접지 자세로 스냅 복귀
		is_walking = false
		walk_time = 0.0
		walk_phase = 0
		return
	if not is_walking:
		is_walking = true
		walk_time = 0.0
		walk_phase = 0
		_spawn_dust_puff()
	walk_time += delta
	var next_phase: int = int(floor(walk_time * WALK_FPS)) % WALK_PHASE_COUNT
	if next_phase != walk_phase:
		walk_phase = next_phase
		if walk_phase == 0 or walk_phase == 2:
			_spawn_dust_puff()


## 걷기 프레임에 따른 시각 오프셋(픽셀) — 정지 시 영벡터.
func walk_visual_offset() -> Vector2:
	if not is_walking:
		return Vector2.ZERO
	return Vector2(float(WALK_SWAY_X_BY_PHASE[walk_phase]), float(WALK_HOP_Y_BY_PHASE[walk_phase]))


func walk_tilt_degrees() -> float:
	if not is_walking:
		return 0.0
	return float(WALK_TILT_DEG_BY_PHASE[walk_phase])


func walk_shadow_scale_x() -> float:
	if not is_walking:
		return 1.0
	return float(WALK_SHADOW_SCALE_BY_PHASE[walk_phase])


func walk_shadow_alpha() -> float:
	if not is_walking:
		return 0.32
	return float(WALK_SHADOW_ALPHA_BY_PHASE[walk_phase])


func dust_puff_count() -> int:
	return _dust_puffs.size()


func dust_puff_positions() -> Array:
	var out: Array = []
	for puff in _dust_puffs:
		out.append(puff["pos"])
	return out


func _spawn_dust_puff() -> void:
	# 발밑에서 뒤쪽으로 흩어지며 빠르게 사라지는 작은 픽셀 먼지 2점.
	var back: float = -float(facing)
	var s: float = float(_dust_seq % 4)
	_dust_seq += 1
	var offsets: Array = [
		Vector2(back * (8.0 + s * 2.0), -5.0 - s),
		Vector2(back * (2.0 + s), -4.0 - s * 0.5),
	]
	for i in range(offsets.size()):
		_dust_puffs.append({
			"pos": offsets[i],
			"vel": Vector2(back * (18.0 + s * 5.0 + float(i) * 6.0), -10.0 - s * 2.0 - float(i) * 4.0),
			"age": 0.0,
			"life": 0.22 + 0.03 * s + 0.04 * float(i),
			"size": 3.0 + float((int(s) + i) % 2),
		})


func _update_dust(delta: float) -> void:
	if _dust_puffs.is_empty():
		return
	var alive: Array = []
	for puff in _dust_puffs:
		var age: float = float(puff["age"]) + delta
		if age < float(puff["life"]):
			puff["age"] = age
			var vel: Vector2 = puff["vel"]
			puff["pos"] = puff["pos"] + vel * delta
			puff["vel"] = Vector2(vel.x * 0.86, vel.y - 6.0 * delta)
			alive.append(puff)
	_dust_puffs = alive


func _draw_dust_puffs() -> void:
	for puff in _dust_puffs:
		var t: float = clampf(float(puff["age"]) / float(puff["life"]), 0.0, 1.0)
		var p: Vector2 = puff["pos"]
		var size: float = float(puff["size"]) * (1.0 - 0.35 * t)
		var alpha: float = 0.55 * (1.0 - t) * (1.0 - t)
		draw_rect(Rect2(floor(p.x), floor(p.y), size, size), Color(0.94, 0.91, 0.84, alpha))
		draw_rect(Rect2(floor(p.x) - 2.0, floor(p.y) + 1.0, size, maxf(2.0, size - 1.0)), Color(0.88, 0.86, 0.80, alpha * 0.7))

## 머리 위 말풍선을 띄운다.
func say(text: String, duration: float = 4.0) -> void:
	_bubble_text = text.strip_edges()
	_bubble_time = duration if _bubble_text != "" else 0.0
	queue_redraw()


func clear_speech() -> void:
	_bubble_text = ""
	_bubble_time = 0.0
	queue_redraw()


func has_bubble() -> bool:
	return _bubble_time > 0.0 and _bubble_text != ""


func bubble_text() -> String:
	return _bubble_text


func hit_center() -> Vector2:
	if is_portal:
		return global_position + Vector2(0, -76)
	return global_position + Vector2(0, -56)


func hit_radius() -> float:
	if is_portal:
		return 84.0
	if is_monster:
		return 68.0 * maxf(monster_scale, 0.85)
	return 68.0


func _sprite_texture(sprite_name: String) -> Texture2D:
	if _textures.has(sprite_name):
		return _textures[sprite_name]
	var path: String = SPRITE_DIR + sprite_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[sprite_name] = tex
	return tex


func _monster_texture() -> Texture2D:
	if monster_sprite_name == "":
		return null
	var key: String = "monster:" + monster_sprite_name
	if _textures.has(key):
		return _textures[key]
	var path: String = MONSTER_SPRITE_DIR + monster_sprite_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[key] = tex
	return tex


## 한 행의 불투명 픽셀 구간을 [시작 x, 끝 x] 쌍으로 돌려준다.
static func _row_opaque_runs(img: Image, y: int) -> Array:
	var runs: Array = []
	var w: int = img.get_width()
	var start: int = -1
	for x in range(w):
		var opaque: bool = img.get_pixel(x, y).a > 0.01
		if opaque and start < 0:
			start = x
		elif not opaque and start >= 0:
			runs.append(Vector2i(start, x - 1))
			start = -1
	if start >= 0:
		runs.append(Vector2i(start, w - 1))
	return runs


static func _run_containing(runs: Array, x: int):
	for r in runs:
		if r.x <= x and x <= r.y:
			return r
	return null


## 스프라이트 아래쪽에서 두 다리 영역을 찾는다(몸통과 붙는 지점이 다리 위 경계).
static func _detect_leg_band(img: Image) -> Dictionary:
	var h: int = img.get_height()
	var bottom: int = -1
	for y in range(h - 1, -1, -1):
		if not _row_opaque_runs(img, y).is_empty():
			bottom = y
			break
	if bottom < 0:
		return {}
	var runs: Array = _row_opaque_runs(img, bottom)
	var left := Vector2i(0, 0)
	var right := Vector2i(0, 0)
	if runs.size() == 1:
		var a: int = runs[0].x
		var b: int = runs[0].y
		var mid: int = (a + b) / 2
		left = Vector2i(a, mid)
		right = Vector2i(mid + 1, b)
	else:
		var best: int = 99999
		for i in range(runs.size()):
			for j in range(i + 1, runs.size()):
				var d: int = (runs[j].x + runs[j].y) - (runs[i].x + runs[i].y)
				if d < best:
					best = d
					left = runs[i]
					right = runs[j]
	var lc: int = (left.x + left.y) / 2
	var rc: int = (right.x + right.y) / 2
	var leg_top: int = bottom
	for y in range(bottom, maxi(0, bottom - WALK_LEG_SCAN_DEPTH) - 1, -1):
		var rr: Array = _row_opaque_runs(img, y)
		var lr = _run_containing(rr, lc)
		var rr2 = _run_containing(rr, rc)
		if lr == null or rr2 == null or lr == rr2:
			break
		leg_top = y
	return {"top": leg_top, "bottom": bottom, "left_center": lc, "right_center": rc}


## 기본 바디 스프라이트에서 4프레임 걷기 보폭 텍스처를 파생한다(스프라이트당 1회, 정적 캐시).
## 머리·몸통·무기 픽셀은 그대로 두고 다리·발 픽셀만 프레임별 좌우 보폭 · 발 들림을 준다.
static func _build_walk_frames(sprite_name: String, source_tex: Texture2D) -> Array:
	if source_tex == null:
		return []
	var src: Image = source_tex.get_image()
	if src == null:
		return []
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var band: Dictionary = _detect_leg_band(src)
	if band.is_empty():
		_walk_leg_info_cache[sprite_name] = {}
		return []
	_walk_leg_info_cache[sprite_name] = band
	var w: int = src.get_width()
	var h: int = src.get_height()
	var leg_top: int = int(band["top"])
	var bottom: int = int(band["bottom"])
	var lc: int = int(band["left_center"])
	var rc: int = int(band["right_center"])
	var leg_h: int = maxi(1, bottom - leg_top)
	var rows: Dictionary = {}
	for y in range(leg_top, bottom + 1):
		var rr: Array = _row_opaque_runs(src, y)
		rows[y] = [_run_containing(rr, lc), _run_containing(rr, rc)]
	var frames: Array = []
	for phase in range(WALK_PHASE_COUNT):
		var frame: Image = src.duplicate() as Image
		# 원래 다리 픽셀을 지운 뒤 보폭 이동한 다리를 다시 찍는다.
		for y in range(leg_top, bottom + 1):
			for side in range(2):
				var run = rows[y][side]
				if run == null:
					continue
				for x in range(run.x, run.y + 1):
					frame.set_pixel(x, y, Color(0, 0, 0, 0))
		for side in range(2):
			var shift: int = int(WALK_LEG_SHIFT_BY_PHASE[phase][side])
			var lift: int = int(WALK_FOOT_LIFT_BY_PHASE[phase][side])
			for y in range(leg_top, bottom + 1):
				var run = rows[y][side]
				if run == null:
					continue
				# 엉덩이에 붙는 위쪽은 덜 움직이고 발끝으로 갈수록 보폭이 커진다.
				var ramp: float = float(y - leg_top) / float(leg_h)
				var dx: int = int(round(float(shift) * ramp))
				var dy: int = 0
				if lift > 0 and y >= bottom - WALK_FOOT_ROWS + 1:
					dy = -lift
				for x in range(run.x, run.y + 1):
					var c: Color = src.get_pixel(x, y)
					if c.a <= 0.0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						frame.set_pixel(nx, ny, c)
		frames.append(ImageTexture.create_from_image(frame))
	return frames


func walk_frame_texture(phase: int) -> Texture2D:
	var sprite_name: String = base_sprite_name()
	if not _walk_frames_cache.has(sprite_name):
		_walk_frames_cache[sprite_name] = _build_walk_frames(sprite_name, _sprite_texture(sprite_name))
	var frames: Array = _walk_frames_cache[sprite_name]
	if frames.is_empty():
		return _sprite_texture(sprite_name)
	return frames[clampi(phase, 0, WALK_PHASE_COUNT - 1)]


func idle_base_texture() -> Texture2D:
	return _sprite_texture(base_sprite_name())


## 지금 화면에 그릴 기본 바디 텍스처 — 걷는 동안에는 현재 프레임의 보폭 텍스처.
func current_base_texture() -> Texture2D:
	if is_walking:
		return walk_frame_texture(walk_phase)
	return idle_base_texture()


func walk_leg_band() -> Dictionary:
	var sprite_name: String = base_sprite_name()
	if not _walk_frames_cache.has(sprite_name):
		walk_frame_texture(0)
	return _walk_leg_info_cache.get(sprite_name, {})


func has_walk_frames() -> bool:
	var sprite_name: String = base_sprite_name()
	if not _walk_frames_cache.has(sprite_name):
		walk_frame_texture(0)
	var frames: Array = _walk_frames_cache[sprite_name]
	return not frames.is_empty()


func _process(delta: float) -> void:
	_time += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if is_monster:
		if monster_flash > 0.0:
			monster_flash = maxf(0.0, monster_flash - delta)
		if monster_state == "dying":
			monster_dying_time += delta
			if monster_dying_time >= MONSTER_DEATH_DURATION:
				monster_state = "dead"
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble_time = 0.0
			_bubble_text = ""
	if not is_walking:
		walk_time = 0.0
		walk_phase = 0
	_update_dust(delta)
	queue_redraw()


func _draw() -> void:
	if is_monster:
		_draw_monster()
		return
	if is_portal:
		_draw_target_ring(-2.0)
		_draw_portal()
		_draw_nameplate(-186.0)
		_draw_bubble(-206.0)
		return

	# 발밑 타겟 링 — 캐릭터보다 먼저 그려 땅에 깔린 표시처럼 보이게 한다.
	_draw_target_ring(-4.0)

	# 걷기 상태에 따른 프레임 파라미터 — 정지 시 모두 0(제자리 대기).
	var offset: Vector2 = walk_visual_offset()
	var tilt_deg: float = walk_tilt_degrees()
	var shadow_scale: float = walk_shadow_scale_x()
	var shadow_alpha: float = walk_shadow_alpha()

	# 바닥 그림자 — 걷기 홉에 맞춰 살짝 줄었다가 발이 내려오면 다시 넓어진다.
	draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(shadow_scale, 0.42 * shadow_scale))
	draw_circle(Vector2.ZERO, 30.0, Color(0.05, 0.04, 0.08, shadow_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 발밑 픽셀 먼지 퍼프 (걷는 동안 접지 프레임마다 잠깐씩)
	_draw_dust_puffs()

	# 대기 시 미세한 숨쉬기 — 걷는 동안은 홉 · 스웨이 · 기울기
	var idle_bob: float = 0.0
	if not is_walking:
		idle_bob = -round((0.5 + 0.5 * sin(_time * 2.2)) * 1.2)

	var flip: float = -1.0 if facing < 0 else 1.0
	# 발밑(0, -4) 을 축으로 몸 전체를 ±2.5° 기울인다 — 바디와 헤어가 같은 변환 아래에서
	# 그려지므로 홉 · 스웨이 · 기울기에서 머리카락이 얼굴에서 떨어지지 않는다.
	# 좌우 반전(flip) 시 스웨이와 기울기 방향도 함께 거울처럼 뒤집힌다.
	var pivot := Vector2(offset.x * flip, -4.0 + offset.y)
	var tilt_rad: float = deg_to_rad(tilt_deg) * flip
	var sprite_rect := Rect2(Vector2(-64.0, -108.0 + idle_bob), Vector2(SPRITE_SIZE, SPRITE_SIZE))

	draw_set_transform(pivot, tilt_rad, Vector2(flip, 1.0))
	var base_tex: Texture2D = current_base_texture()
	var sprite_mod: Color = Color(1.0, 1.0, 1.0, 1.0)
	if _hit_flash > 0.0:
		sprite_mod = Color(2.8, 2.0, 2.0, 1.0)
	if base_tex != null:
		draw_texture_rect(base_tex, sprite_rect, false, sprite_mod)
	var hair_tex: Texture2D = hair_texture()
	if hair_tex != null:
		draw_texture_rect(hair_tex, sprite_rect, false, sprite_mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 다른 모험가·NPC 위쪽의 은은한 표식 (교류 가능 표시)
	if not is_player:
		var accent: Color = accent_color()
		var pulse: float = 0.55 + 0.45 * sin(_time * 2.6)
		draw_circle(Vector2(0.0, 6.0), 26.0, Color(accent.r, accent.g, accent.b, 0.10 + 0.08 * pulse))

	_draw_nameplate(-124.0)
	_draw_bubble(-148.0)


## 몬스터 그리기 — 2x 도트 몬스터 스프라이트(발밑 그림자 · 둥둥 숨쉬기 · 피격 플래시 · 쓰러짐 연출 · 이름표/HP 바).
func _draw_monster() -> void:
	_draw_target_ring(-4.0)
	if monster_state == "dead":
		return
	var tex: Texture2D = _monster_texture()
	var dying: bool = monster_state == "dying"
	var t: float = clampf(monster_dying_time / MONSTER_DEATH_DURATION, 0.0, 1.0) if dying else 0.0
	var alpha: float = (1.0 - t) if dying else 1.0
	var pop: float = 1.0 + 0.18 * sin(t * PI)
	var breathe: float = sin(_time * 3.0 + monster_bob_phase)
	var bob: float = round(breathe * 1.8)
	var sx: float = monster_scale * pop * (1.0 + 0.035 * breathe)
	var sy: float = monster_scale * pop * (1.0 - 0.035 * breathe)
	# 네임드 오라 — 황금빛 링이 맥동한다.
	if monster_named and not dying:
		var pulse: float = 0.5 + 0.5 * sin(_time * 3.4)
		draw_set_transform(Vector2(0.0, -6.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 58.0 + 6.0 * pulse, Color(1.0, 0.82, 0.3, 0.16 + 0.10 * pulse))
		draw_arc(Vector2.ZERO, 60.0 + 4.0 * pulse, 0.0, TAU, 40, Color(1.0, 0.85, 0.35, 0.82), 4.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 발밑 그림자
	draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(monster_scale, 0.42 * monster_scale))
	draw_circle(Vector2.ZERO, 34.0, Color(0.05, 0.04, 0.08, 0.30 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tex != null:
		var flip: float = -1.0 if facing < 0 else 1.0
		draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(flip * sx, sy))
		var mod: Color = Color(1.0, 1.0, 1.0, alpha)
		if monster_flash > 0.0:
			mod = Color(3.0, 2.5, 2.5, alpha)
		draw_texture_rect(tex, Rect2(-64.0, -104.0 + bob, 128.0, 128.0), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not dying:
		_draw_monster_plate(alpha)


## 몬스터 머리 위 이름표 + HP 바 — 네임드는 황금 이름표 · 「네임드」 태그 · 금테 HP 바로 구분한다.
func _draw_monster_plate(alpha: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var top_y: float = -4.0 - 104.0 * monster_scale
	if monster_named:
		_draw_centered_text(font, "👑 " + actor_name, top_y - 40.0, 18, Color(NAMED_NAME_COLOR.r, NAMED_NAME_COLOR.g, NAMED_NAME_COLOR.b, alpha))
		_draw_centered_text(font, "[네임드]", top_y - 22.0, 13, Color(1.0, 0.72, 0.32, alpha))
	else:
		_draw_centered_text(font, actor_name, top_y - 20.0, 14, Color(0.98, 0.98, 1.0, alpha))
	if not (monster_named or is_targeted or monster_hp < monster_max_hp):
		return
	var bar_w: float = 84.0 if monster_named else 58.0
	var bar_h: float = 10.0 if monster_named else 8.0
	var bx: float = -bar_w * 0.5
	var by: float = (top_y - 16.0) if monster_named else (top_y - 14.0)
	draw_rect(Rect2(bx - 2.0, by - 2.0, bar_w + 4.0, bar_h + 4.0), Color(0.06, 0.06, 0.12, 0.92 * alpha))
	if monster_named:
		draw_rect(Rect2(bx - 2.0, by - 2.0, bar_w + 4.0, bar_h + 4.0), Color(1.0, 0.82, 0.32, 0.9 * alpha), false, 2.0)
	var ratio: float = clampf(float(monster_hp) / float(maxi(monster_max_hp, 1)), 0.0, 1.0)
	var fill: Color = Color(NAMED_BAR_COLOR.r, NAMED_BAR_COLOR.g, NAMED_BAR_COLOR.b, alpha) if monster_named else Color(0.92, 0.26, 0.3, alpha)
	draw_rect(Rect2(bx, by, bar_w * ratio, bar_h), fill)


## 발밑 타겟 링 — 대상으로 선택된 캐릭터의 발밑 땅에 유형별 색 링과 회전 포인터를 그린다.
func _draw_target_ring(base_y: float) -> void:
	if not is_targeted:
		return
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
	var main: Color = target_ring_color
	var accent: Color = target_ring_accent_color()
	# 지면에 눕힌 타원 링 (세로 0.42배) — 발밑 그림자를 감싸고 바깥으로 보인다.
	draw_set_transform(Vector2(0.0, base_y), 0.0, Vector2(1.0, TARGET_RING_SQUASH_Y))
	draw_circle(Vector2.ZERO, TARGET_RING_OUTER_RADIUS - 4.0, Color(main.r, main.g, main.b, 0.12 + 0.06 * pulse))
	draw_arc(Vector2.ZERO, TARGET_RING_OUTER_RADIUS + 2.0 * pulse, 0.0, TAU, 44, Color(main.r, main.g, main.b, 0.94), 5.0, true)
	draw_arc(Vector2.ZERO, TARGET_RING_INNER_RADIUS, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.88), 2.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 링을 따라 도는 작은 다이아몬드 포인터 4개 — 어떤 대상이 잡혔는지 한눈에 보이게.
	for i in range(4):
		var angle: float = _time * 1.8 + float(i) * TAU / 4.0
		var px: float = cos(angle) * (TARGET_RING_OUTER_RADIUS + 3.0)
		var py: float = base_y + sin(angle) * (TARGET_RING_OUTER_RADIUS + 3.0) * TARGET_RING_SQUASH_Y
		var diamond := PackedVector2Array([
			Vector2(px, py - 5.0), Vector2(px + 4.0, py), Vector2(px, py + 5.0), Vector2(px - 4.0, py),
		])
		draw_colored_polygon(diamond, Color(accent.r, accent.g, accent.b, 0.95))


func _draw_portal() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.8)
	var outer := Color(0.35, 0.62, 1.0, 0.55 + 0.25 * pulse)
	var inner := Color(0.72, 0.9, 1.0, 0.6)
	# 바닥 그림자
	draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 46.0, Color(0.05, 0.06, 0.14, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 포탈 타원 (겹친 원으로 발광 표현)
	draw_circle(Vector2(0.0, -78.0), 62.0, Color(0.16, 0.32, 0.72, 0.35))
	draw_set_transform(Vector2(0.0, -78.0), 0.0, Vector2(0.72, 1.0))
	draw_circle(Vector2.ZERO, 54.0, outer)
	draw_set_transform(Vector2(0.0, -78.0), 0.0, Vector2(0.5, 0.72))
	draw_circle(Vector2.ZERO, 44.0, Color(0.12, 0.2, 0.55, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 소용돌이 점들
	for i in range(10):
		var angle: float = _time * 1.4 + float(i) * TAU / 10.0
		var radius: float = 26.0 + 10.0 * sin(_time * 2.0 + float(i))
		var spark := Vector2(cos(angle) * radius * 0.72, -78.0 + sin(angle) * radius)
		draw_rect(Rect2(floor(spark.x), floor(spark.y), 5.0, 5.0), inner)
	# 반짝이는 별
	for i in range(5):
		var phase: float = _time * 1.7 + float(i) * 1.9
		var sx: float = sin(phase) * 54.0
		var sy: float = -78.0 + cos(phase * 0.8) * 60.0
		var tw: float = 0.35 + 0.45 * sin(phase * 1.6)
		if tw > 0.05:
			draw_rect(Rect2(floor(sx), floor(sy), 4.0, 4.0), Color(1.0, 0.95, 0.7, tw))


func _draw_nameplate(baseline_y: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var accent: Color = accent_color()
	var title_text: String = nameplate_text()
	var role_text: String = roleplate_text()
	var title_color: Color = Color(1.0, 0.9, 0.55, 1) if is_npc else Color(1.0, 1.0, 1.0, 1)
	if is_player:
		title_color = Color(0.98, 1.0, 0.86, 1)
	_draw_centered_text(font, title_text, baseline_y, 19, title_color)
	if role_text != "":
		_draw_centered_text(font, role_text, baseline_y + 18.0, 15, accent)


func _draw_centered_text(font: Font, text: String, baseline_y: float, font_size: int, color: Color) -> void:
	var width: float = 380.0
	var x: float = -width * 0.5
	var outline: Color = Color(0.04, 0.04, 0.08, 0.95)
	for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		draw_string(font, Vector2(x + off.x, baseline_y + off.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, Vector2(x, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw_bubble(bottom_y: float) -> void:
	if not has_bubble():
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var max_w: float = 230.0
	var font_size: int = 16
	var text_size: Vector2 = font.get_multiline_string_size(_bubble_text, HORIZONTAL_ALIGNMENT_CENTER, max_w, font_size)
	var bw: float = minf(max_w, text_size.x) + 24.0
	var bh: float = text_size.y + 16.0
	var rect := Rect2(-bw * 0.5, bottom_y - bh - 8.0, bw, bh)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.99, 0.98, 0.94, 0.97)
	box.border_color = Color(0.12, 0.12, 0.2, 1.0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	draw_style_box(box, rect)
	# 말풍선 꼬리
	var tail := PackedVector2Array([
		Vector2(-9.0, rect.end.y - 1.0),
		Vector2(9.0, rect.end.y - 1.0),
		Vector2(0.0, rect.end.y + 10.0),
	])
	draw_colored_polygon(tail, Color(0.99, 0.98, 0.94, 0.97))
	draw_line(tail[0], tail[2], Color(0.12, 0.12, 0.2, 1.0), 2.0)
	draw_line(tail[1], tail[2], Color(0.12, 0.12, 0.2, 1.0), 2.0)
	var ascent: float = font.get_ascent(font_size)
	draw_multiline_string(
		font,
		Vector2(rect.position.x + 6.0, rect.position.y + 8.0 + ascent),
		_bubble_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		bw - 12.0,
		font_size,
		-1,
		Color(0.1, 0.1, 0.16, 1.0)
	)
