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

## 캐릭터·NPC·다른 모험가의 시각 크기 — 기존의 30% 축소(0.7×).
const ACTOR_SCALE := 0.7
## 사냥터 몬스터의 시각 크기 배율 — 종족 scale 에 곱해 30% 축소한다(네임드 1.55 → 1.085).
const MONSTER_SCALE_FACTOR := 0.7
## 캐릭터 머리 위 이름표 · 말풍선 기준선 (0.7× 축소된 몸에 맞춘 높이).
const NAMEPLATE_BASELINE_Y := -96.0
const BUBBLE_BASELINE_Y := -120.0
## 발밑 그림자 크기 (0.7× 캐릭터 기준).
const ACTOR_SHADOW_RADIUS := 22.0

# --- 직업별 공격 모션 ---
const ATTACK_STYLE_MELEE := "melee"
const ATTACK_STYLE_BOW := "bow"
const ATTACK_STYLE_MAGIC := "magic"
const ATTACK_DURATION_BY_STYLE := {"melee": 0.30, "bow": 0.30, "magic": 0.34}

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
	"field_crafter": "[제작상인]",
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
## PK 대상(라이벌 모험가) 타겟 링 — 몬스터 빨강과 구분되는 주황빛 붉은 링.
const TARGET_RING_COLOR_PK := Color(1.0, 0.45, 0.16, 1.0)
const TARGET_RING_COLOR_PK_ACCENT := Color(1.0, 0.8, 0.42, 1.0)
const RIVAL_HP_BAR_WIDTH := 76.0
const RIVAL_HP_BAR_HEIGHT := 9.0
const TARGET_RING_OUTER_RADIUS := 44.0
const TARGET_RING_INNER_RADIUS := 36.0
const TARGET_RING_SQUASH_Y := 0.42

var actor_name: String = ""
var class_id: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"
## 장착 장비 외형 요약 — {"weapon": 0~3, "offhand": 0~3, "helmet": 0~3, "armor": 0~3} (없는 부위는 생략).
## 실제 온라인 접속자는 프레즌스 char_data 의 equip_visual 로 받는다.
var equip_visual: Dictionary = {}
var npc_kind: String = ""
var is_npc: bool = false
var is_portal: bool = false
var is_player: bool = false
## 서버 프레즌스로 동기화된 실제 접속자(다른 유저)인지.
var is_online_player: bool = false
## 실제 접속자의 계정 식별자 · 레벨.
var remote_account_id: String = ""
var online_level: int = 1
var npc_title: String = ""

var is_enemy: bool = false
## 닉네임 색을 바꾸는 PK 상태 — "normal" | "red" | "brown" (빨강/갈색 닉네임 페널티).
var pk_status: String = "normal"

# --- 라이벌 모험가 (사냥터 PK 대상) ---
## 사냥터에 서식하는 다른 모험가 — TownActor 캐릭터 스프라이트로 그려지고 PK 대상이 된다.
var is_rival: bool = false
var rival_level: int = 1
var rival_hp: int = 0
var rival_max_hp: int = 0
## "alive" | "dead" (리스폰 대기)
var rival_state: String = "alive"
var rival_raw_atk: int = 0
var rival_defense: float = 0.0
var rival_aggro: float = 0.0
var rival_attack_cd: float = 0.0
var rival_knock: Vector2 = Vector2.ZERO
var rival_home: Vector2 = Vector2.ZERO
var rival_move_dir: Vector2 = Vector2.ZERO
var rival_move_timer: float = 0.0
var rival_respawn_timer: float = 0.0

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
## v18 몬스터 상태이상 — 완전 기절 · 둔화 · 속박(이동 불가) · 중독(초당 지속 피해)
var monster_stun_time: float = 0.0
var monster_slow_time: float = 0.0
var monster_slow_pct: float = 0.0
var monster_root_time: float = 0.0
var monster_poison_time: float = 0.0
var monster_poison_tick: float = 0.0
var monster_poison_dps: float = 0.0
## 포탈 이름표 둘째 줄(태그) — 사냥터 포탈은 "[이동]" 같은 라벨을 직접 지정한다.
var portal_tag: String = ""
## 피격 플래시(플레이어 · 몬스터 공용) 남은 시간.
var _hit_flash: float = 0.0

## 공격 모션 — play_attack_motion() 으로 켜지고 _process 에서 진행/종료된다.
var attack_style: String = ""
var attack_dir: Vector2 = Vector2.RIGHT
var attack_elapsed: float = 0.0
var attack_duration: float = 0.0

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
	pk_status = GameSession.normalized_pk_status(str(data.get("pk_status", GameSession.PK_STATUS_NORMAL)))
	_apply_character_equip_visual(data)
	queue_redraw()


## 캐릭터 데이터에서 장비 외형 요약을 읽는다 — equip_visual(프레즌스) 우선, 없으면 equipment(내 캐릭터)에서 계산.
func _apply_character_equip_visual(data: Dictionary) -> void:
	var raw_visual = data.get("equip_visual", null)
	if typeof(raw_visual) == TYPE_DICTIONARY and not (raw_visual as Dictionary).is_empty():
		equip_visual = EquipmentVisual.normalize_visual(raw_visual)
		return
	var equipment_raw = data.get("equipment", null)
	if typeof(equipment_raw) == TYPE_DICTIONARY:
		equip_visual = EquipmentVisual.summary_for_equipment(equipment_raw)
		return
	equip_visual = {}


## 외형 요약을 직접 설정한다 (장비 장착/해제 직후 플레이어 액터 갱신용).
func set_equip_visual(visual: Dictionary, class_hint: String = "") -> void:
	equip_visual = EquipmentVisual.normalize_visual(visual)
	if class_hint != "":
		equip_visual["class"] = class_hint
	queue_redraw()


## 보이는 부위 중 가장 높은 외형 티어 (0~3 · 장비 없음 -1) — 테스트 · 표시용.
func equipment_visual_tier() -> int:
	return EquipmentVisual.max_tier(equip_visual)


func configure_as_player(data: Dictionary) -> void:
	set_character_data(data)
	is_player = true
	is_npc = false
	is_portal = false
	pk_status = GameSession.active_pk_status()
	npc_kind = ""
	npc_title = ""
	queue_redraw()


## PK 상태 변경 — 닉네임 색(아이보리 / 빨강 / 갈색)을 바꾼다.
func set_pk_status(status: String) -> void:
	var normalized: String = GameSession.normalized_pk_status(status)
	if normalized == pk_status:
		return
	pk_status = normalized
	queue_redraw()


## 사냥터 라이벌 모험가로 설정 — 캐릭터 스프라이트 · Lv/직업 이름표 · HP 바 · PK 타겟 링 대상.
func configure_as_rival(data: Dictionary, level: int, max_hp: int, raw_atk: int, defense: float = 0.0) -> void:
	set_character_data(data)
	is_rival = true
	is_enemy = true
	is_monster = false
	is_player = false
	is_online_player = false
	is_npc = false
	is_portal = false
	npc_kind = ""
	npc_title = ""
	remote_account_id = str(data.get("account_id", ""))
	online_level = maxi(level, 1)
	rival_level = maxi(level, 1)
	rival_max_hp = maxi(max_hp, 1)
	rival_hp = rival_max_hp
	rival_raw_atk = maxi(raw_atk, 1)
	rival_defense = maxf(defense, 0.0)
	rival_state = "alive"
	rival_aggro = 0.0
	rival_attack_cd = 0.0
	rival_knock = Vector2.ZERO
	rival_move_dir = Vector2.ZERO
	rival_move_timer = 0.0
	rival_respawn_timer = 0.0
	queue_redraw()


## 실제 접속자 라이벌(원격 플레이어)의 외형 · 이름표 · 레벨/스탯을 갱신한다.
## 현재 HP 비율 · 어그로 · 사망 상태는 유지한다 (프레즌스 갱신 때마다 HP가 초기화되지 않게).
func update_remote_rival(data: Dictionary, level: int, max_hp: int, raw_atk: int, defense: float) -> void:
	if not is_rival:
		return
	set_character_data(data)
	remote_account_id = str(data.get("account_id", remote_account_id))
	online_level = maxi(level, 1)
	rival_level = maxi(level, 1)
	var new_max: int = maxi(max_hp, 1)
	if new_max != rival_max_hp:
		if rival_state == "alive":
			var ratio: float = float(rival_hp) / float(maxi(rival_max_hp, 1))
			rival_max_hp = new_max
			rival_hp = clampi(int(round(float(new_max) * ratio)), 1, new_max)
		else:
			rival_max_hp = new_max
	rival_raw_atk = maxi(raw_atk, 1)
	rival_defense = maxf(defense, 0.0)
	queue_redraw()


func rival_is_alive() -> bool:
	return is_rival and rival_state == "alive"


func configure_as_npc(kind: String, title: String, data: Dictionary = {}) -> void:
	set_character_data(data)
	is_npc = true
	is_player = false
	is_online_player = false
	is_rival = false
	is_enemy = false
	npc_kind = kind
	npc_title = title
	actor_name = title
	is_portal = kind == "portal"
	queue_redraw()


## 실제 접속자(프레즌스로 동기화된 다른 유저)로 설정 — 캐릭터 스프라이트 · 닉네임/직업 이름표.
## 실제 닉네임 · 직업 · 성별 · 헤어 · 레벨 · PK 상태(빨강/갈색 닉네임)를 그대로 반영한다.
func configure_as_online_player(data: Dictionary) -> void:
	set_character_data(data)
	is_npc = false
	is_player = false
	is_portal = false
	is_enemy = false
	is_rival = false
	is_monster = false
	is_online_player = true
	remote_account_id = str(data.get("account_id", ""))
	online_level = maxi(1, int(data.get("level", 1)))
	npc_kind = ""
	npc_title = ""
	queue_redraw()


## 사냥터 몬스터(슬라임)로 설정 — 2x 도트 몬스터 스프라이트를 그리고 빨간 타겟 링 대상이 된다.
## 몬스터 상태이상(기절 · 둔화 · 속박 · 중독)을 모두 지운다 — 리스폰 · 사망 시.
func clear_monster_statuses() -> void:
	monster_stun_time = 0.0
	monster_slow_time = 0.0
	monster_slow_pct = 0.0
	monster_root_time = 0.0
	monster_poison_time = 0.0
	monster_poison_tick = 0.0
	monster_poison_dps = 0.0


## 현재 걸려 있는 상태이상을 요약한 문자열(테스트 · 안내용).
func monster_status_summary() -> String:
	var parts: Array = []
	if monster_stun_time > 0.0:
		parts.append("기절 %.1f초" % monster_stun_time)
	if monster_root_time > 0.0:
		parts.append("속박 %.1f초" % monster_root_time)
	if monster_slow_time > 0.0:
		parts.append("둔화 %d%% %.1f초" % [int(round(monster_slow_pct)), monster_slow_time])
	if monster_poison_time > 0.0:
		parts.append("중독 초당 %d %.1f초" % [int(round(monster_poison_dps)), monster_poison_time])
	return " · ".join(parts)


func configure_as_monster(type_id: String, display_name: String, sprite_name: String, max_hp: int, sprite_scale: float = 1.0, named: bool = false) -> void:
	actor_name = display_name
	clear_monster_statuses()
	monster_type_id = type_id
	monster_sprite_name = sprite_name
	monster_max_hp = maxi(max_hp, 1)
	monster_hp = monster_max_hp
	# 종족 scale 은 논리 배율 — 실제 그리기 크기는 30% 축소(0.7×)해 저장한다.
	monster_scale = sprite_scale * MONSTER_SCALE_FACTOR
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
	clear_monster_statuses()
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
	clear_monster_statuses()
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
	if is_rival:
		return rival_state == "alive"
	if is_monster:
		return monster_state == "alive"
	return true


## 이 액터 유형의 기본 타겟 링 색상.
func default_target_ring_color() -> Color:
	if is_rival:
		return TARGET_RING_COLOR_PK
	if is_enemy:
		return TARGET_RING_COLOR_ENEMY
	if is_npc:
		return TARGET_RING_COLOR_PORTAL if is_portal else TARGET_RING_COLOR_NPC
	return TARGET_RING_COLOR_PLAYER


## 타겟 링 위에 도는 포인터(다이아몬드) 강조색.
func target_ring_accent_color() -> Color:
	if is_rival:
		return TARGET_RING_COLOR_PK_ACCENT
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


## 머리 위 이름표 둘째 줄 ([직업] 또는 NPC 태그 / 라이벌은 [Lv.N 직업]).
func roleplate_text() -> String:
	if is_monster:
		return ""
	if is_rival:
		var class_name_text: String = "모험가"
		if GameSession.CLASS_INFO.has(class_id):
			class_name_text = str(GameSession.CLASS_INFO[class_id]["name"])
		return "[Lv.%d %s]" % [rival_level, class_name_text]
	if is_npc:
		if is_portal and portal_tag != "":
			return portal_tag
		return str(TAG_BY_NPC_KIND.get(npc_kind, ""))
	if GameSession.CLASS_INFO.has(class_id):
		return "[%s]" % str(GameSession.CLASS_INFO[class_id]["name"])
	return ""


## 머리 위 닉네임 색 — normal 은 평소(플레이어 아이보리 · 다른 모험가 흰색),
## red 는 밝은 빨강(1.0, 0.24, 0.24), brown 은 갈색(0.65, 0.42, 0.22).
func nameplate_title_color() -> Color:
	if is_npc:
		return Color(1.0, 0.9, 0.55, 1)
	if pk_status == GameSession.PK_STATUS_RED:
		return GameSession.PK_NAMEPLATE_COLOR_RED
	if pk_status == GameSession.PK_STATUS_BROWN:
		return GameSession.PK_NAMEPLATE_COLOR_BROWN
	if is_player:
		return GameSession.PK_NAMEPLATE_COLOR_NORMAL
	return Color(1.0, 1.0, 1.0, 1.0)


func accent_color() -> Color:
	if is_npc:
		if npc_kind == "portal":
			return Color(0.62, 0.86, 1.0, 1)
		return Color(0.98, 0.83, 0.42, 1)
	return ACCENTS.get(class_id, ACCENTS[""])


## NPC · 포탈은 직업별 옷차림 기본 스프라이트(base_<class>_<gender>)를 쓰고,
## 플레이어 · 다른 모험가 · 라이벌은 맨손 · 속옷 기본 바디(base_<gender>_underwear) 위에
## 헤어와 장비 PNG 레이어(갑옷 · 투구 · 보조 · 무기)를 합성한다.
func base_sprite_name() -> String:
	if not is_npc and not is_portal and not is_monster:
		return EquipmentVisual.base_body_sprite_name(gender)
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
		return global_position + Vector2(0, -92)
	return global_position + Vector2(0, -44)


func hit_radius() -> float:
	if is_portal:
		return 88.0
	if is_monster:
		# 종족 논리 배율(monster_scale / 0.7) 기준으로 탭 영역을 정한다 — 기본 62px, 네임드 ~96px.
		var logical_scale: float = monster_scale / MONSTER_SCALE_FACTOR
		return 62.0 * maxf(logical_scale, 0.85)
	return 52.0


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


## 직업별 기본 공격 모션을 시작한다 — "melee"(검 휘두름) · "bow"(활 겨눔/시위) · "magic"(지팡이 시전).
## dir 은 대상 방향(월드 좌표계)이며, 비어 있으면 바라보는 방향으로 친다.
func play_attack_motion(dir: Vector2 = Vector2.ZERO, style: String = "") -> void:
	var d: Vector2 = dir
	if d.length() < 0.01:
		d = Vector2(float(facing), 0.0)
	attack_dir = d.normalized()
	if absf(attack_dir.x) > 0.05:
		set_facing_x(attack_dir.x)
	var use_style: String = style
	if use_style == "":
		if class_id == "ranger":
			use_style = ATTACK_STYLE_BOW
		elif class_id == "mage":
			use_style = ATTACK_STYLE_MAGIC
		else:
			use_style = ATTACK_STYLE_MELEE
	if not ATTACK_DURATION_BY_STYLE.has(use_style):
		use_style = ATTACK_STYLE_MELEE
	attack_style = use_style
	attack_elapsed = 0.0
	attack_duration = float(ATTACK_DURATION_BY_STYLE[use_style])
	queue_redraw()


func is_attack_motion_active() -> bool:
	return attack_duration > 0.0 and attack_elapsed < attack_duration


func attack_motion_progress() -> float:
	if attack_duration <= 0.0:
		return 0.0
	return clampf(attack_elapsed / attack_duration, 0.0, 1.0)


func attack_motion_style() -> String:
	return attack_style


func attack_motion_remaining() -> float:
	if attack_duration <= 0.0:
		return 0.0
	return maxf(0.0, attack_duration - attack_elapsed)


func cancel_attack_motion() -> void:
	attack_style = ""
	attack_elapsed = 0.0
	attack_duration = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if is_player:
		# 플레이어 닉네임 색 — PK 상태(빨강/갈색 페널티 · 만료)를 매 프레임 캐릭터 세이브와 동기화한다.
		var current_pk_status: String = GameSession.active_pk_status()
		if current_pk_status != pk_status:
			pk_status = current_pk_status
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if attack_duration > 0.0:
		attack_elapsed += delta
		if attack_elapsed >= attack_duration:
			attack_style = ""
			attack_elapsed = 0.0
			attack_duration = 0.0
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
		_draw_portal_label()
		_draw_bubble(-236.0)
		return
	if is_rival and rival_state == "dead":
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
	draw_circle(Vector2.ZERO, ACTOR_SHADOW_RADIUS, Color(0.05, 0.04, 0.08, shadow_alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 발밑 픽셀 먼지 퍼프 (걷는 동안 접지 프레임마다 잠깐씩)
	_draw_dust_puffs()

	# 대기 시 미세한 숨쉬기 — 걷는 동안은 홉 · 스웨이 · 기울기
	var idle_bob: float = 0.0
	if not is_walking:
		idle_bob = -round((0.5 + 0.5 * sin(_time * 2.2)) * 1.2)

	# 공격 모션 — 몸통 기울기 · 살짝 돌진/반동/들썩임을 걷기 모션에 더한다.
	var attacking: bool = is_attack_motion_active()
	var attack_off: Vector2 = Vector2.ZERO
	var attack_tilt: float = 0.0
	var attack_stretch: Vector2 = Vector2.ONE
	if attacking:
		var ap: float = attack_motion_progress()
		var ad: Vector2 = attack_dir
		match attack_style:
			ATTACK_STYLE_MELEE:
				# 적 방향으로 살짝 전진 스냅 + 몸통을 뒤로 젖혔다가 앞으로 기울인다.
				var lunge: float = sin(clampf(ap / 0.62, 0.0, 1.0) * PI)
				attack_off = ad * lunge * 13.0
				attack_tilt = lerpf(-13.0, 15.0, smoothstep(0.12, 0.62, ap))
				if ap > 0.75:
					attack_tilt = lerpf(15.0, 0.0, clampf((ap - 0.75) / 0.25, 0.0, 1.0))
			ATTACK_STYLE_BOW:
				# 시위를 당기며 살짝 뒤로 당겼다가 발사 순간 앞으로 튕긴다.
				var draw_phase: float = clampf(ap / 0.42, 0.0, 1.0)
				var release_phase: float = clampf((ap - 0.42) / 0.58, 0.0, 1.0)
				var pull_back: float = sin(draw_phase * PI * 0.5) * 5.0
				var kick: float = sin(release_phase * PI) * 6.0
				attack_off = -ad * pull_back + ad * kick
				attack_tilt = lerpf(-7.0, 6.0, release_phase) if ap >= 0.42 else -7.0 * draw_phase
				attack_stretch = Vector2(1.0 + 0.05 * sin(release_phase * PI), 1.0 - 0.04 * sin(release_phase * PI))
			ATTACK_STYLE_MAGIC:
				# 지팡이를 치켜들며 상체가 살짝 들썩인다.
				var lift: float = sin(clampf(ap / 0.7, 0.0, 1.0) * PI)
				attack_off = Vector2(ad.x * lift * 2.0, -lift * 6.0)
				attack_tilt = lerpf(-5.0, 6.0, smoothstep(0.1, 0.55, ap)) - 6.0 * clampf((ap - 0.72) / 0.28, 0.0, 1.0)
				attack_stretch = Vector2(1.0 - 0.03 * lift, 1.0 + 0.05 * lift)

	var flip: float = -1.0 if facing < 0 else 1.0
	# 발밑(0, -4) 을 축으로 몸 전체를 기울인다 — 바디와 헤어가 같은 변환 아래에서
	# 그려지므로 홉 · 스웨이 · 기울기에서 머리카락이 얼굴에서 떨어지지 않는다.
	# 0.7× 축소(30% 작게) — 맵은 2배가 됐지만 캐릭터는 오밀조밀하게 보인다.
	var pivot := Vector2(offset.x * flip + attack_off.x, -4.0 + offset.y + attack_off.y)
	var tilt_rad: float = deg_to_rad(tilt_deg + attack_tilt) * flip
	var sprite_rect := Rect2(Vector2(-64.0, -108.0 + idle_bob), Vector2(SPRITE_SIZE, SPRITE_SIZE))
	var body_scale := Vector2(flip * ACTOR_SCALE * attack_stretch.x, ACTOR_SCALE * attack_stretch.y)

	draw_set_transform(pivot, tilt_rad, body_scale)
	var base_tex: Texture2D = current_base_texture()
	var sprite_mod: Color = Color(1.0, 1.0, 1.0, 1.0)
	if _hit_flash > 0.0:
		sprite_mod = Color(2.8, 2.0, 2.0, 1.0)
	if base_tex != null:
		draw_texture_rect(base_tex, sprite_rect, false, sprite_mod)
	var hair_tex: Texture2D = hair_texture()
	if hair_tex != null:
		draw_texture_rect(hair_tex, sprite_rect, false, sprite_mod)
	# 장착 장비 PNG 레이어 — 갑옷 · 투구 · 보조 · 무기를 티어별 외형으로 겹친다 (없는 부위는 그리지 않음).
	if not equip_visual.is_empty():
		EquipmentVisual.draw_overlays(self, sprite_rect, class_id, equip_visual, gender)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 직업별 무기 공격 모션 (검 휘두름 · 활 겨눔/시위 · 지팡이 시전)
	if attacking:
		_draw_attack_motion()

	# 다른 모험가·NPC 위쪽의 은은한 표식 (교류 가능 표시)
	if not is_player:
		var accent: Color = accent_color()
		var pulse: float = 0.55 + 0.45 * sin(_time * 2.6)
		draw_circle(Vector2(0.0, 4.0), 19.0, Color(accent.r, accent.g, accent.b, 0.10 + 0.08 * pulse))

	_draw_nameplate(NAMEPLATE_BASELINE_Y)
	if is_rival:
		_draw_rival_hp_bar()
	_draw_bubble(BUBBLE_BASELINE_Y)


## 직업별 공격 모션의 무기 · 궤적 이펙트 — 캐릭터 몸통 변환을 풀고 월드 로컬 좌표로 그린다.
func _draw_attack_motion() -> void:
	var p: float = attack_motion_progress()
	var dir: Vector2 = attack_dir.normalized() if attack_dir.length() > 0.01 else Vector2(float(facing), 0.0)
	var base_angle: float = dir.angle()
	var chest := Vector2(0.0, -38.0)
	match attack_style:
		ATTACK_STYLE_MELEE:
			_draw_melee_attack_motion(p, dir, base_angle, chest)
		ATTACK_STYLE_BOW:
			_draw_bow_attack_motion(p, dir, base_angle, chest)
		ATTACK_STYLE_MAGIC:
			_draw_magic_attack_motion(p, dir, base_angle, chest)


## 워리어/노비스 — 머리 위에서 대각선 아래로 크게 휘두르는 도트 검 + 검 아크 잔상.
func _draw_melee_attack_motion(p: float, dir: Vector2, base_angle: float, chest: Vector2) -> void:
	var swing_done: float = clampf(p / 0.68, 0.0, 1.0)
	var swing_ease: float = swing_done * swing_done * (3.0 - 2.0 * swing_done)
	var cur_angle: float = lerpf(base_angle - 1.95, base_angle + 0.95, swing_ease)
	var fade: float = 1.0 - clampf((p - 0.7) / 0.3, 0.0, 1.0)
	if fade <= 0.0:
		return
	# 검 아크 잔상 — 휘두른 궤적을 따라 3겹 반투명 호를 그린다.
	var arc_start: float = base_angle - 1.95
	var trail_span: float = maxf(0.25, cur_angle - arc_start)
	for layer in range(3):
		var la: float = fade * (0.30 - 0.08 * float(layer))
		var rad: float = 54.0 - 5.0 * float(layer)
		var from_a: float = maxf(arc_start, cur_angle - trail_span * (1.0 - 0.18 * float(layer)))
		draw_arc(chest, rad, from_a, cur_angle, 22, Color(1.0, 0.96, 0.72, la), 8.0 - 2.0 * float(layer), true)
	draw_arc(chest, 58.0, maxf(arc_start, cur_angle - 0.9), cur_angle, 18, Color(1.0, 0.66, 0.26, fade * 0.75), 4.0, true)
	# 픽셀 검 — 손잡이/가드/날을 회전 변환으로 휘두른다.
	var blade_grow: float = clampf(p / 0.16, 0.15, 1.0)
	draw_set_transform(chest, cur_angle, Vector2.ONE)
	var a: float = fade
	draw_rect(Rect2(-10.0, -4.0, 12.0, 8.0), Color(0.24, 0.15, 0.08, a))
	draw_rect(Rect2(-10.0, -4.0, 12.0, 3.0), Color(0.5, 0.34, 0.16, a))
	draw_rect(Rect2(2.0, -10.0, 6.0, 20.0), Color(0.9, 0.74, 0.28, a))
	draw_rect(Rect2(2.0, -10.0, 2.0, 20.0), Color(1.0, 0.92, 0.6, a))
	var blade_len: float = 46.0 * blade_grow
	# 도트 검날: 어두운 외곽선 → 강철 몸체 → 하얀 날끝 하이라이트
	draw_rect(Rect2(8.0, -5.0, blade_len, 10.0), Color(0.16, 0.2, 0.32, a))
	draw_rect(Rect2(8.0, -3.0, blade_len, 6.0), Color(0.78, 0.86, 0.98, a))
	draw_rect(Rect2(8.0, -3.0, blade_len, 2.0), Color(1.0, 1.0, 1.0, a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(8.0 + blade_len, -5.0), Vector2(18.0 + blade_len, 0.0), Vector2(8.0 + blade_len, 5.0)
	]), Color(0.92, 0.97, 1.0, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 칼끝 스파크 (휘두름 정점)
	if swing_done > 0.62 and swing_done < 0.95:
		var tip: Vector2 = chest + Vector2(cos(cur_angle), sin(cur_angle)) * 58.0
		var spark_a: float = fade * 0.9
		for i in range(4):
			var ang: float = cur_angle + float(i) * PI * 0.5
			draw_rect(Rect2(floor(tip.x + cos(ang) * 6.0) - 2.0, floor(tip.y + sin(ang) * 6.0) - 2.0, 4.0, 4.0), Color(1.0, 0.95, 0.7, spark_a))


## 레인저/궁수 — 목표 방향으로 활을 겨누고 시위를 당겼다가 놓는 포즈 + 활끝 발사 섬광.
func _draw_bow_attack_motion(p: float, dir: Vector2, base_angle: float, chest: Vector2) -> void:
	var fade: float = 1.0 - clampf((p - 0.78) / 0.22, 0.0, 1.0)
	if fade <= 0.0:
		return
	var draw_t: float = clampf(p / 0.42, 0.0, 1.0)
	var release_t: float = clampf((p - 0.42) / 0.58, 0.0, 1.0)
	var anchor: Vector2 = chest + dir * 22.0 + Vector2(0.0, -2.0)
	# 활 — 진행 방향으로 회전시킨 로컬 좌표(오른쪽 = +x).
	draw_set_transform(anchor, base_angle, Vector2.ONE)
	var wood_dark := Color(0.26, 0.16, 0.07, fade)
	var wood := Color(0.64, 0.44, 0.2, fade)
	var wood_hi := Color(0.92, 0.72, 0.38, fade)
	var string_col := Color(0.94, 0.95, 1.0, fade * 0.95)
	# 활 몸체 호 (앞쪽으로 볼록한 활)
	draw_arc(Vector2(-10.0, 0.0), 36.0, -1.12, 1.12, 22, wood_dark, 7.0, true)
	draw_arc(Vector2(-10.0, 0.0), 36.0, -1.06, 1.06, 22, wood, 4.0, true)
	draw_arc(Vector2(-10.0, 0.0), 36.0, -0.1, 0.1, 4, wood_hi, 4.0, true)
	# 활시위 — 당김(0~0.42) → 발사 순간 앞으로 튕김(0.42~) → 안정
	var tip_dx: float = -10.0 + 36.0 * cos(1.12)
	var tip_dy: float = 36.0 * sin(1.12)
	var pull: float = 0.0
	if p < 0.42:
		pull = -16.0 * sin(draw_t * PI * 0.5)
	else:
		pull = 5.0 * sin(release_t * PI * 2.2) * (1.0 - release_t)
	var nock := Vector2(tip_dx + pull, 0.0)
	draw_line(Vector2(tip_dx, -tip_dy), nock, string_col, 2.5, true)
	draw_line(Vector2(tip_dx, tip_dy), nock, string_col, 2.5, true)
	# 당겨진 시위 강조선
	if p < 0.42 and pull < -2.0:
		draw_line(Vector2(tip_dx + pull + 6.0, -8.0), Vector2(tip_dx + pull + 6.0, 8.0), Color(1.0, 0.9, 0.55, fade * 0.85), 3.0)
	# 화살 — 발사 전까지 시위에 걸려 목표를 겨눈다.
	if p < 0.44:
		draw_line(nock + Vector2(-12.0, 0.0), nock + Vector2(42.0, 0.0), Color(0.9, 0.92, 0.98, fade), 3.0, true)
		draw_colored_polygon(PackedVector2Array([
			nock + Vector2(42.0, 0.0), nock + Vector2(32.0, -6.0), nock + Vector2(32.0, 6.0)
		]), Color(0.88, 0.94, 1.0, fade))
		draw_rect(Rect2(nock.x - 14.0, -5.0, 8.0, 10.0), Color(0.45, 0.86, 0.55, fade))
	# 발사 섬광 — 활 끝에서 화살표처럼 터지는 별빛.
	if p >= 0.38 and p < 0.68:
		var flash: float = 1.0 - clampf((p - 0.38) / 0.30, 0.0, 1.0)
		var tip := Vector2(tip_dx + 26.0, 0.0)
		for i in range(6):
			var ang: float = float(i) * TAU / 6.0
			var d0: float = 5.0 + 10.0 * (1.0 - flash)
			var d1: float = d0 + 12.0 * flash
			draw_line(tip + Vector2(cos(ang), sin(ang)) * d0, tip + Vector2(cos(ang), sin(ang)) * d1, Color(1.0, 0.96, 0.76, flash), 3.0)
		draw_rect(Rect2(tip.x - 4.0, tip.y - 4.0, 8.0, 8.0), Color(1.0, 1.0, 1.0, flash))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 메이지/마법사 — 지팡이를 위로/앞으로 치켜들며 지팡이 끝 보석에 시전 원형진 · 빛이 번쩍인다.
func _draw_magic_attack_motion(p: float, dir: Vector2, base_angle: float, chest: Vector2) -> void:
	var fade: float = 1.0 - clampf((p - 0.8) / 0.2, 0.0, 1.0)
	if fade <= 0.0:
		return
	var raise: float = clampf(p / 0.42, 0.0, 1.0)
	raise = raise * raise * (3.0 - 2.0 * raise)
	var lower_back: float = clampf((p - 0.72) / 0.28, 0.0, 1.0)
	var lift: float = raise * (1.0 - lower_back * 0.55)
	var hand: Vector2 = chest + dir * 8.0 + Vector2(0.0, 8.0)
	var tip: Vector2 = chest + dir * 26.0 + Vector2(0.0, -46.0 * lift + 10.0)
	var staff_dir: Vector2 = (tip - hand).normalized()
	var staff_col := Color(0.5, 0.32, 0.14, fade)
	var staff_hi := Color(0.86, 0.62, 0.28, fade)
	# 지팡이 자루 — 어두운 외곽선 + 나무 + 하이라이트
	draw_line(hand - staff_dir * 10.0, tip, Color(0.16, 0.1, 0.05, fade), 7.0, true)
	draw_line(hand - staff_dir * 10.0, tip, staff_col, 4.0, true)
	draw_line(hand - staff_dir * 4.0 + staff_dir.orthogonal() * 1.5, tip + staff_dir.orthogonal() * 1.5, staff_hi, 1.5, true)
	# 지팡이 끝 보석 — 맥동하는 아케인 오브
	var pulse: float = 0.5 + 0.5 * sin(_time * 18.0)
	var orb_r: float = 7.0 + 2.0 * pulse + 3.0 * lift
	draw_circle(tip, orb_r + 8.0, Color(0.55, 0.36, 1.0, fade * (0.22 + 0.12 * pulse)))
	draw_circle(tip, orb_r + 2.0, Color(0.12, 0.08, 0.28, fade * 0.9))
	draw_circle(tip, orb_r, Color(0.62, 0.45, 1.0, fade))
	draw_circle(tip + Vector2(-2.0, -2.0), orb_r * 0.55, Color(0.92, 0.86, 1.0, fade))
	draw_rect(Rect2(floor(tip.x - 2.0), floor(tip.y - 2.0), 4.0, 4.0), Color(1.0, 1.0, 1.0, fade))
	# 시전 원형진 — 지팡이 끝 주변으로 회전하며 커지는 마법진 링 + 사각 룬.
	if p >= 0.22 and p < 0.82:
		var cast_t: float = clampf((p - 0.22) / 0.5, 0.0, 1.0)
		var cast_a: float = fade * sin(clampf((p - 0.22) / 0.6, 0.0, 1.0) * PI)
		var ring_r: float = 12.0 + 26.0 * cast_t
		draw_arc(tip, ring_r, 0.0, TAU, 28, Color(0.72, 0.56, 1.0, cast_a), 3.0, true)
		draw_arc(tip, ring_r + 6.0, _time * 3.0, _time * 3.0 + TAU * 0.72, 22, Color(0.55, 0.9, 1.0, cast_a * 0.9), 2.5, true)
		draw_arc(tip, maxf(4.0, ring_r * 0.5), -_time * 4.0, -_time * 4.0 + TAU * 0.8, 18, Color(1.0, 0.9, 0.62, cast_a), 2.5, true)
		for i in range(6):
			var ang: float = _time * 2.4 + float(i) * TAU / 6.0
			var rp: Vector2 = tip + Vector2(cos(ang), sin(ang)) * (ring_r + 9.0)
			draw_rect(Rect2(floor(rp.x) - 2.0, floor(rp.y) - 2.0, 5.0, 5.0), Color(0.85, 0.95, 1.0, cast_a))
	# 시전 섬광 — 발사 순간 지팡이 끝에서 별빛이 터진다.
	if p >= 0.42 and p < 0.72:
		var flash: float = 1.0 - clampf((p - 0.42) / 0.30, 0.0, 1.0)
		for i in range(8):
			var ang: float = float(i) * TAU / 8.0 + 0.3
			var d0: float = 8.0 + 14.0 * (1.0 - flash)
			var d1: float = d0 + 16.0 * flash
			draw_line(tip + Vector2(cos(ang), sin(ang)) * d0, tip + Vector2(cos(ang), sin(ang)) * d1, Color(0.9, 0.82, 1.0, flash), 3.0)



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


## 포탈 팔레트 — 필드 포탈은 시안/청록 마력, 귀환 포탈은 따뜻한 금빛/에메랄드 빛으로 구분한다.
func _portal_palette() -> Dictionary:
	var is_return: bool = actor_name.contains("귀환") or portal_tag.contains("귀환") or actor_name.contains("마을")
	if is_return:
		return {
			"glow": Color(0.44, 1.0, 0.72, 1.0),
			"deep": Color(0.08, 0.44, 0.34, 1.0),
			"dark": Color(0.03, 0.16, 0.14, 1.0),
			"core": Color(0.88, 1.0, 0.94, 1.0),
			"rune": Color(1.0, 0.9, 0.5, 1.0),
			"accent": Color(1.0, 0.82, 0.36, 1.0),
		}
	return {
		"glow": Color(0.32, 0.82, 1.0, 1.0),
		"deep": Color(0.14, 0.32, 0.8, 1.0),
		"dark": Color(0.04, 0.08, 0.28, 1.0),
		"core": Color(0.86, 0.98, 1.0, 1.0),
		"rune": Color(0.6, 0.95, 1.0, 1.0),
		"accent": Color(0.45, 0.86, 1.0, 1.0),
	}


## 고퀄리티 레트로 픽셀 RPG 워프 게이트 — 룬 석조 석대와 아치 기둥, 소용돌이치는 마력 소용돌이와
## 회전 룬 링, 맥동하는 코어, 위로 솟는 마력 불꼬리까지 그린다. (마을 · 사냥터 포탈 공용)
func _draw_portal() -> void:
	var pal: Dictionary = _portal_palette()
	var glow: Color = pal["glow"]
	var deep: Color = pal["deep"]
	var dark: Color = pal["dark"]
	var core: Color = pal["core"]
	var rune: Color = pal["rune"]
	var accent: Color = pal["accent"]
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.8)
	var cx: float = 0.0
	var cy: float = -96.0

	# --- 1) 바닥 마력 빛무리 + 그림자 ---
	draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 86.0, Color(0.03, 0.04, 0.1, 0.42))
	draw_circle(Vector2.ZERO, 66.0 + 4.0 * pulse, Color(glow.r, glow.g, glow.b, 0.16 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 40, Color(glow.r, glow.g, glow.b, 0.5), 4.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 깔린 픽셀 룬 링 — 회전하는 바닥 마법진
	for i in range(8):
		var ang: float = _time * 0.5 + float(i) * TAU / 8.0
		var rx: float = 62.0 * cos(ang)
		var ry: float = -2.0 + 20.0 * sin(ang)
		var rs: float = 5.0 if i % 2 == 0 else 3.0
		draw_rect(Rect2(floor(rx - rs * 0.5), floor(ry - rs * 0.5), rs, rs), Color(rune.r, rune.g, rune.b, 0.55 + 0.25 * pulse))

	# --- 2) 석조 받침대 (계단형 픽셀 석대) ---
	var stone_dark := Color(0.14, 0.16, 0.24, 1.0)
	var stone_mid := Color(0.38, 0.43, 0.54, 1.0)
	var stone_hi := Color(0.62, 0.68, 0.82, 1.0)
	var stone_shadow := Color(0.24, 0.27, 0.37, 1.0)
	draw_rect(Rect2(-84.0, -12.0, 168.0, 16.0), stone_dark)
	draw_rect(Rect2(-80.0, -16.0, 160.0, 12.0), stone_mid)
	draw_rect(Rect2(-80.0, -16.0, 160.0, 3.0), stone_hi)
	draw_rect(Rect2(-66.0, -28.0, 132.0, 14.0), stone_dark)
	draw_rect(Rect2(-62.0, -31.0, 124.0, 12.0), stone_mid)
	draw_rect(Rect2(-62.0, -31.0, 124.0, 3.0), stone_hi)
	draw_rect(Rect2(-30.0, -36.0, 60.0, 8.0), stone_shadow)
	# 받침대 룬 홈 — 맥동하는 발광 픽셀
	for i in range(5):
		var rx0: float = -52.0 + float(i) * 26.0
		var glow_a: float = (0.55 + 0.4 * sin(_time * 3.2 + float(i) * 0.9)) * (0.6 + 0.4 * pulse)
		draw_rect(Rect2(rx0, -25.0, 8.0, 4.0), Color(rune.r, rune.g, rune.b, glow_a))
		draw_rect(Rect2(rx0 + 2.0, -27.0, 4.0, 2.0), Color(core.r, core.g, core.b, glow_a))

	# --- 3) 석조 아치 기둥 두 개 (룬 새김 + 하이라이트 + 균열) ---
	for side in [-1.0, 1.0]:
		var px: float = 58.0 if side > 0.0 else -76.0
		# 기둥 몸체
		draw_rect(Rect2(px, -166.0, 18.0, 138.0), stone_dark)
		draw_rect(Rect2(px + 2.0, -164.0, 14.0, 134.0), stone_mid)
		draw_rect(Rect2(px + 2.0, -164.0, 4.0, 134.0), stone_hi)
		draw_rect(Rect2(px + 12.0, -164.0, 4.0, 134.0), stone_shadow)
		# 기둥 밑동 · 머리 장식
		draw_rect(Rect2(px - 4.0, -32.0, 26.0, 10.0), stone_dark)
		draw_rect(Rect2(px - 4.0, -34.0, 26.0, 8.0), stone_hi.darkened(0.2))
		draw_rect(Rect2(px - 4.0, -170.0, 26.0, 10.0), stone_dark)
		draw_rect(Rect2(px - 2.0, -172.0, 22.0, 8.0), stone_hi.darkened(0.1))
		# 기둥 룬 글리프 3개 — 회전하는 듯 밝아졌다 어두워진다.
		for r in range(3):
			var ry: float = -138.0 + float(r) * 34.0
			var ra: float = 0.5 + 0.5 * sin(_time * 2.6 + float(r) * 1.4 + side * 0.8)
			var rc := Color(rune.r, rune.g, rune.b, 0.45 + 0.55 * ra)
			draw_rect(Rect2(px + 6.0, ry, 6.0, 4.0), rc)
			draw_rect(Rect2(px + 6.0, ry - 4.0, 2.0, 2.0), rc)
			draw_rect(Rect2(px + 10.0, ry + 4.0, 2.0, 2.0), rc)
			draw_rect(Rect2(px + 4.0, ry + 4.0, 8.0, 2.0), Color(rune.r, rune.g, rune.b, 0.25 + 0.3 * ra))
		# 기둥 균열 디테일
		draw_rect(Rect2(px + 4.0, -92.0, 2.0, 10.0), stone_dark)
		draw_rect(Rect2(px + 6.0, -84.0, 2.0, 6.0), stone_dark)

	# --- 4) 윗 아치 보 + 중앙 룬 키스톤 ---
	draw_rect(Rect2(-78.0, -186.0, 156.0, 18.0), stone_dark)
	draw_rect(Rect2(-74.0, -183.0, 148.0, 12.0), stone_mid)
	draw_rect(Rect2(-74.0, -183.0, 148.0, 3.0), stone_hi)
	draw_rect(Rect2(-10.0, -196.0, 20.0, 22.0), stone_dark)
	draw_rect(Rect2(-7.0, -193.0, 14.0, 16.0), stone_hi.darkened(0.15))
	# 키스톤 룬 다이아몬드 (맥동하며 빛난다)
	var gem_a: float = 0.65 + 0.35 * pulse
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -200.0), Vector2(6.0, -190.0), Vector2(0.0, -180.0), Vector2(-6.0, -190.0)
	]), Color(glow.r, glow.g, glow.b, gem_a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -196.0), Vector2(3.0, -190.0), Vector2(0.0, -184.0), Vector2(-3.0, -190.0)
	]), Color(core.r, core.g, core.b, gem_a))

	# --- 5) 소용돌이치는 마력 워프 게이트 (타원형 보텍스) ---
	# 뒤쪽 어두운 깊이
	draw_set_transform(Vector2(cx, cy), 0.0, Vector2(0.68, 1.0))
	draw_circle(Vector2.ZERO, 66.0, Color(glow.r, glow.g, glow.b, 0.28 + 0.1 * pulse))
	draw_circle(Vector2.ZERO, 58.0, Color(deep.r, deep.g, deep.b, 0.96))
	draw_circle(Vector2.ZERO, 48.0, Color(dark.r, dark.g, dark.b, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 회전 소용돌이 팔 — 3개의 소용돌이 아크가 계속 돌아간다.
	for arm in range(3):
		var arm_rot: float = _time * 2.6 + float(arm) * TAU / 3.0
		draw_set_transform(Vector2(cx, cy), arm_rot, Vector2(0.68, 1.0))
		for ring in range(2):
			var r0: float = 16.0 + 14.0 * float(ring)
			var arc_col := Color(core.r, core.g, core.b, 0.78 - 0.25 * float(ring)) if ring == 0 else Color(glow.r, glow.g, glow.b, 0.62)
			draw_arc(Vector2.ZERO, r0, 0.0, 1.9, 16, arc_col, 6.0 - float(ring) * 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 맥동하는 밝은 코어
	draw_set_transform(Vector2(cx, cy), 0.0, Vector2(0.68, 1.0))
	draw_circle(Vector2.ZERO, 17.0 + 4.0 * pulse, Color(glow.r, glow.g, glow.b, 0.55 + 0.25 * pulse))
	draw_circle(Vector2.ZERO, 11.0 + 2.0 * pulse, Color(core.r, core.g, core.b, 0.95))
	draw_circle(Vector2.ZERO, 5.0 + 1.0 * pulse, Color(1.0, 1.0, 1.0, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 회전 룬 링 — 보텍스 둘레를 도는 룬 타일 10개
	for i in range(10):
		var ra2: float = _time * 1.15 + float(i) * TAU / 10.0
		var rx2: float = cx + cos(ra2) * 52.0 * 0.68
		var ry2: float = cy + sin(ra2) * 52.0
		var size: float = 6.0 if i % 2 == 0 else 4.0
		var pulse_a: float = 0.55 + 0.45 * sin(_time * 3.0 + float(i) * 1.1)
		draw_rect(Rect2(floor(rx2 - size * 0.5), floor(ry2 - size * 0.5), size, size), Color(rune.r, rune.g, rune.b, 0.7 + 0.3 * pulse_a))
		if i % 2 == 0:
			draw_rect(Rect2(floor(rx2 - 1.0), floor(ry2 - size * 0.5 - 3.0), 2.0, 3.0), Color(core.r, core.g, core.b, 0.75 * pulse_a))

	# --- 6) 위로 솟는 마력 불꼬리 · 반짝이 ---
	for i in range(18):
		var seed: float = float(i) * 37.7
		var speed: float = 24.0 + float(i % 5) * 8.0
		var cyc: float = fmod(_time * speed + seed, 190.0)
		var py: float = -14.0 - cyc
		var spread: float = 62.0 - cyc * 0.14
		var px: float = sin(_time * 1.7 + float(i) * 2.3) * spread
		var life_t: float = cyc / 190.0
		var alpha: float = clampf(sin(life_t * PI) * 1.2, 0.0, 1.0)
		var sz: float = 5.0 if i % 3 == 0 else 3.0
		var col: Color = core if i % 4 == 0 else (rune if i % 4 == 1 else glow)
		draw_rect(Rect2(floor(px), floor(py), sz, sz), Color(col.r, col.g, col.b, alpha * 0.9))
	# 큰 반짝이 별 (십자 픽셀)
	for i in range(4):
		var ph: float = _time * 1.6 + float(i) * 1.9
		var sx: float = sin(ph * 0.8 + float(i)) * 54.0
		var sy: float = cy - 26.0 + cos(ph) * 46.0
		var tw: float = 0.3 + 0.55 * maxf(0.0, sin(ph * 2.1))
		if tw > 0.1:
			var c := Color(1.0, 0.98, 0.82, tw)
			draw_rect(Rect2(floor(sx) - 3.0, floor(sy), 7.0, 2.0), c)
			draw_rect(Rect2(floor(sx), floor(sy) - 3.0, 2.0, 7.0), c)

	# --- 7) 포탈 안쪽 가장자리 빛 테두리 ---
	draw_set_transform(Vector2(cx, cy), 0.0, Vector2(0.68, 1.0))
	draw_arc(Vector2.ZERO, 60.0, 0.0, TAU, 44, Color(glow.r, glow.g, glow.b, 0.72 + 0.2 * pulse), 5.0, true)
	draw_arc(Vector2.ZERO, 54.0, _time * 1.4, _time * 1.4 + TAU * 0.78, 30, Color(core.r, core.g, core.b, 0.9), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 포탈 머리 위 — 어두운 둥근 알약 배경 위에 이름표와 태그를 또렷하게 올린다.
func _draw_portal_label() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var pal: Dictionary = _portal_palette()
	var accent: Color = pal["accent"]
	var title_text: String = nameplate_text()
	var role_text: String = roleplate_text()
	var title_size: int = 18
	var role_size: int = 13
	var title_w: float = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var role_w: float = font.get_string_size(role_text, HORIZONTAL_ALIGNMENT_LEFT, -1, role_size).x if role_text != "" else 0.0
	var box_w: float = maxf(title_w, role_w) + 26.0
	var box_h: float = 30.0 if role_text == "" else 48.0
	var bottom_y: float = -208.0
	var rect := Rect2(-box_w * 0.5, bottom_y - box_h, box_w, box_h)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.06, 0.13, 0.88)
	box.border_color = Color(accent.r, accent.g, accent.b, 0.8)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	draw_style_box(box, rect)
	# 작은 포탈 마커 점
	draw_rect(Rect2(floor(rect.position.x + 8.0), floor(rect.position.y + box_h * 0.5 - 3.0), 6.0, 6.0), accent)
	var title_color := Color(0.97, 0.99, 1.0, 1.0)
	var title_y: float = rect.position.y + 21.0
	_draw_centered_text(font, title_text, title_y, title_size, title_color)
	if role_text != "":
		_draw_centered_text(font, role_text, title_y + 17.0, role_size, accent)


func _draw_nameplate(baseline_y: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var accent: Color = accent_color()
	var title_text: String = nameplate_text()
	var role_text: String = roleplate_text()
	var title_color: Color = nameplate_title_color()
	_draw_centered_text(font, title_text, baseline_y, 19, title_color)
	if role_text != "":
		_draw_centered_text(font, role_text, baseline_y + 18.0, 15, accent)


## 라이벌 모험가 머리 위 HP 바 — 닉네임 위에 주황 테두리 · 붉은 피 게이지.
func _draw_rival_hp_bar() -> void:
	var bar_w: float = RIVAL_HP_BAR_WIDTH
	var bar_h: float = RIVAL_HP_BAR_HEIGHT
	var bx: float = -bar_w * 0.5
	var by: float = NAMEPLATE_BASELINE_Y - 36.0
	draw_rect(Rect2(bx - 2.0, by - 2.0, bar_w + 4.0, bar_h + 4.0), Color(0.06, 0.06, 0.12, 0.92))
	draw_rect(Rect2(bx - 2.0, by - 2.0, bar_w + 4.0, bar_h + 4.0), Color(1.0, 0.5, 0.2, 0.9), false, 2.0)
	var ratio: float = clampf(float(rival_hp) / float(maxi(rival_max_hp, 1)), 0.0, 1.0)
	draw_rect(Rect2(bx, by, bar_w * ratio, bar_h), Color(0.95, 0.32, 0.24, 1.0))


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
