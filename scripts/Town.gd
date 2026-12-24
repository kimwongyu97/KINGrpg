extends Node2D

const SkillDataScript := preload("res://scripts/SkillData.gd")

## KINGrpg 마을 광장(Town) — 〈아이모〉 감성의 광장 · 인벤토리(9칸 장비) · 1:1 거래.
## - 넓은 스크롤 광장(3200×3200 · 1600×1600 맵 PNG 를 2× 픽셀 스케일) 위를 가상 조이스틱으로 걸어 다니는 플레이어 SD 도트 캐릭터(30% 축소 0.7×)
## - NPC 4명(잡화상인 · 대장장이 · 거래소 관리인 · 사냥터 포탈) + Supabase 프레즌스로 동기화된 실제 접속자만 표시(가짜 AI 모험가 없음)
## - 다른 모험가 터치 → 1:1 거래 신청 / 정보 보기
## - 1:1 거래 모달: 골드 입력 · 아이템 올리기 · 잠금(Lock) · 거래 확정(Confirm) → GameSession 에서 실제 교환
## - 상단 HUD(캐릭터 배지 · Lv · HP/MP · 골드 · ☰ 메뉴), 통합 메뉴 모달(🎒 가방 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정 탭), 하단 채팅

const MAIN_SCENE := "res://scenes/Main.tscn"
const TITLE_SCENE := "res://scenes/Title.tscn"
const HUNTING_GROUND_SCENE := "res://scenes/HuntingGround.tscn"
const FADE_DURATION := 0.18
const MAP_SIZE := Vector2(3200.0, 3200.0)
## 1024 레퍼런스 좌표 → 3200 월드 좌표 (기존 1600 맵에서 2배 확장)
const WORLD_SCALE := 3.125
## 맵 PNG(1600×1600) 를 2× 로 그려 3200×3200 월드를 만든다 — 파일 크기는 그대로, 픽셀은 NEAREST 로 선명하게.
const MAP_SPRITE_SCALE := 2.0
const PLAYER_SPEED := 420.0
const PLAYER_SPAWN_REF := Vector2(512.0, 690.0)
## 프레즌스(실제 접속자) — 서버에서 같은 맵의 다른 플레이어를 당겨오는 간격(초).
## (WebSocket 실시간 연결 중에는 폴링하지 않고 이 값은 끊김 폴백 때만 쓴다.)
const PRESENCE_FETCH_INTERVAL := 1.5
## 실시간(WebSocket) 연결 중 HTTP 업서트(kingrpg_upsert_presence) 백업 간격(초).
const PRESENCE_BACKUP_UPSERT_INTERVAL := 10.0
## 실시간 연결 중 서 있기만 해도 이 간격(초)마다 move 브로드캐스트(keepalive)를 보낸다 —
## 원격 만료(15초) 방지 + PK 상태/외형 변화 전파.
const PRESENCE_IDLE_KEEPALIVE_SECONDS := 2.0
## 15초 넘게 프레즌스가 끊긴 원격 플레이어는 화면에서 내린다(서버 유효 시간과 동일).
const PRESENCE_EXPIRE_SECONDS := 15.0
## 원격 플레이어 위치 보간 속도(1/초) — 서버 좌표로 부드럽게 따라간다.
const REMOTE_PLAYER_INTERPOLATE_SPEED := 12.0

## 대상 상호작용 거리(월드 px) — 플레이어 발밑과 대상 발밑 사이 거리. (2× 맵에 맞게 확장)
const INTERACT_RANGE := 260.0
## 자동 접근은 이 거리(INTERACT_RANGE * 비율) 안에 들어오면 멈추고 바로 상호작용한다.
const AUTO_APPROACH_STOP_RATIO := 0.9
## 자동 접근 최대 시간(초) — 막힌 길에서 영원히 걸어다니지 않게.
const AUTO_APPROACH_TIMEOUT := 6.0
## 우측 액션 패드 안내 문구 표시 시간(초).
const ACTION_HINT_DURATION := 2.6

## 레퍼런스(1024) 좌표 기준 — 걸어 다닐 수 있는 영역(합집합).
const WALK_REF := [
	[18.0, 235.0, 988.0, 525.0],   # 중앙 광장
	[305.0, 760.0, 335.0, 100.0],  # 남쪽 광장(계단 앞)
	[425.0, 858.0, 190.0, 80.0],   # 남쪽 계단
	[425.0, 930.0, 180.0, 80.0],   # 남쪽 길
]
## 레퍼런스(1024) 좌표 기준 — 막혀 있는 장애물(분수 · 천막 · 대장간 등).
const BLOCK_REF := [
	[418.0, 462.0, 188.0, 142.0],  # 분수대 (돌 수반 본체만 — 위쪽 물줄기·바깥 바닥 타일 링은 통행 가능)
	[55.0, 230.0, 295.0, 185.0],   # 북서쪽 천막 상점
	[735.0, 185.0, 285.0, 260.0],  # 대장간
	[55.0, 505.0, 235.0, 205.0],   # 남서쪽 천막 상점
	[740.0, 540.0, 245.0, 175.0],  # 게시판 · 천막
	[25.0, 725.0, 170.0, 45.0],    # 남서쪽 나무통
]

const NPC_DEFS := [
	{
		"kind": "shop", "title": "잡화상인", "pos_ref": Vector2(378.0, 432.0),
		"look": {"class": "novice", "gender": "male", "hair_style": "part", "hair_color": "brown"},
	},
	{
		"kind": "smith", "title": "대장장이", "pos_ref": Vector2(770.0, 455.0),
		"look": {"class": "warrior", "gender": "male", "hair_style": "super_perm", "hair_color": "black"},
	},
	{
		"kind": "exchange", "title": "거래소 관리인", "pos_ref": Vector2(720.0, 640.0),
		"look": {"class": "mage", "gender": "female", "hair_style": "bob", "hair_color": "brown"},
	},
	{
		"kind": "portal", "title": "사냥터 포탈", "pos_ref": Vector2(512.0, 252.0),
		"look": {},
	},
]

## 상점 판매 목록은 GameSession.SHOP_ITEM_IDS — 소모품 + 상점 전용 기본 장비(Lv.1·Lv.5)만.
## Lv.10 이상 · 고급/희귀/유니크/전설 장비는 사냥터 몬스터 · 네임드 드랍 전용이다.

const C_DARK_BG := Color(0.07, 0.09, 0.17, 0.97)
const C_DARK_BORDER := Color(0.96, 0.79, 0.34, 0.95)
const C_TEXT := Color(0.94, 0.95, 1.0, 1.0)
const C_TEXT_DIM := Color(0.66, 0.72, 0.86, 1.0)
const C_GOLD := Color(1.0, 0.86, 0.45, 1.0)
const C_LIGHT_BG := Color(0.86, 0.92, 0.98, 1.0)
const C_LIGHT_CARD := Color(0.96, 0.98, 1.0, 1.0)
const C_LIGHT_BORDER := Color(0.34, 0.45, 0.7, 1.0)
const C_LIGHT_TEXT := Color(0.12, 0.18, 0.34, 1.0)
const C_LIGHT_TEXT_DIM := Color(0.36, 0.44, 0.6, 1.0)

# --- v19 〈아이모〉 스타일 메뉴 UI 색 ---
const C_UI_FRAME := Color(0.86, 0.91, 0.98, 1.0)        # 밝은 하늘색/연회색 모달 프레임
const C_UI_FRAME_BORDER := Color(0.98, 0.99, 1.0, 1.0)
const C_UI_NAVY := Color(0.24, 0.28, 0.40, 1.0)       # 진한 네이비 헤더 바
const C_UI_NAVY_DARK := Color(0.19, 0.23, 0.34, 1.0)
const C_UI_PAGE := Color(0.93, 0.96, 0.995, 1.0)      # 밝은 하늘색 페이지 카드
const C_UI_PAGE_BORDER := Color(0.74, 0.83, 0.95, 1.0)
const C_UI_CARD := Color(0.97, 0.98, 1.0, 1.0)
const C_UI_CARD_BORDER := Color(0.80, 0.87, 0.97, 1.0)
const C_UI_BLUE := Color(0.23, 0.55, 0.91, 1.0)        # 선택된 탭/페이지 버튼 파랑
const C_UI_BLUE_LIGHT := Color(0.80, 0.90, 1.0, 1.0)
const C_UI_RAIL_IDLE := Color(0.73, 0.79, 0.93, 0.95)  # 왼쪽 세로 탭 (비활성)
const C_UI_TEXT_DARK := Color(0.16, 0.22, 0.36, 1.0)
const C_UI_TEXT_DIM := Color(0.38, 0.46, 0.62, 1.0)
const C_UI_PIP_ACTIVE := Color(0.97, 0.80, 0.26, 1.0)  # 습득 단 칸 — 액티브(노랑)
const C_UI_PIP_PASSIVE := Color(0.34, 0.64, 0.96, 1.0) # 습득 단 칸 — 패시브(파랑)
const C_UI_PIP_OFF := Color(0.74, 0.79, 0.87, 1.0)     # 미습득 단 칸(회색)
# v19 메뉴 모달 치수 — 좌측 아이콘 탭(52) + 간격(4) + 메인 패널(632) = 688, 화면 720 안에 좌우 16 여백
const MENU_RAIL_WIDTH := 52.0
const MENU_MAIN_PANEL_WIDTH := 632.0
const BAG_SLOT_SIZE := 64.0
const MENU_SPLIT_LEFT_W := 248.0
const MENU_SPLIT_RIGHT_W := 362.0
# 스킬창 왼쪽 퀵슬롯 아크 — 64px 원형 버튼 4개의 좌상단 좌표(아크 캔버스 232×258)
const SKILL_ARC_SIZE := Vector2(232.0, 258.0)
const SKILL_ARC_SLOT_SIZE := 64.0
const SKILL_ARC_SLOT_TOP_LEFT := [Vector2(18.0, 181.0), Vector2(28.0, 107.0), Vector2(88.0, 61.0), Vector2(162.0, 71.0)]

# --- 월드 ---
var _player: TownActor = null
var _camera: Camera2D = null
var _npc_actors: Array = []
## 실제 접속자(프레즌스 동기화) 액터 — account_id -> TownActor (마을)
var _other_players: Dictionary = {}
## 프레즌스로 받은 원격 플레이어 최신 데이터 — account_id -> 정규화 사전(x,y,target_pos,seen_at_ms,...)
var _online_player_data: Dictionary = {}
var _presence_fetch_timer: float = 0.0
var _presence_backup_timer: float = 0.0
## 마지막으로 실시간 move 브로드캐스트에 담은 내 위치.
var _last_realtime_move_pos: Vector2 = Vector2.INF
var _realtime_idle_timer: float = 0.0
var _was_player_moving: bool = false
var _actor_list: Array = []
var _walk_rects: Array = []
var _block_rects: Array = []
var _rng := RandomNumberGenerator.new()
var _press_screen_pos := Vector2.ZERO
var _press_tracking := false
## 멀티터치 탭 판정 — 터치 손가락 index 별로 누른 화면 좌표를 기억한다.
## (조이스틱을 한 손가락으로 잡은 채 다른 손가락으로 NPC·모험가를 터치할 때 index > 0 은
##  터치 에뮬레이션 마우스가 오지 않고 InputEventScreenTouch 로만 도착한다.)
var _touch_press_positions: Dictionary = {}
# --- Android 터치 스크롤 (모달 ScrollContainer 공용) ---
## 터치 드래그로 ScrollContainer.scroll_vertical 을 직접 굴린다 — 자식 버튼이 STOP 이라도 _input 단계에서 가로채므로 항상 동작한다.
const TOUCH_SCROLL_DRAG_THRESHOLD := 8.0
var _scroll_touch_index: int = -1
var _scroll_touch_start: Vector2 = Vector2.ZERO
var _scroll_touch_target: ScrollContainer = null
var _scroll_touch_dragging: bool = false
var _scroll_touch_accum: float = 0.0
var _scroll_touch_disabled_buttons: Array = []

# --- 타겟팅 · 자동 접근 ---
var _target_actor: TownActor = null
var _auto_approach_target: TownActor = null
var _auto_approach_time: float = 0.0

# --- HUD ---
var _hud_root: Control = null
var _fade_rect: ColorRect = null
var _transitioning: bool = false
var _portrait: CharacterPortrait = null
var _player_name_label: Label = null
var _class_name_label: Label = null
var _level_label: Label = null
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _mp_bar: ProgressBar = null
var _mp_label: Label = null
var _gold_label: Label = null
## 상단 HUD 유일한 메뉴 버튼(☰ 메뉴) — 가방·스탯·도감·안내·설정을 한 메뉴 모달의 탭으로 묶는다.
var _menu_button: Button = null
var _joystick: VirtualJoystick = null
var _action_pad: Control = null
var _talk_button: Button = null
var _target_button: Button = null
var _action_hint_label: Label = null
var _action_hint_time: float = 0.0
var _chat_log: RichTextLabel = null
var _chat_edit: LineEdit = null
var _chat_send_button: Button = null
var _chat_history: Array = []
var _account_badge_label: Label = null
var _cloud_status_label: Label = null
## PK 페널티 배지 — 빨간/갈색 닉네임 상태일 때만 보이는 HUD 라벨 (🔴 카오 -30% EXP · 🟤 사망 -50% EXP).
var _pk_status_panel: PanelContainer = null
var _pk_status_label: Label = null

# --- 모달 ---
var _open_overlay: Control = null
# 사냥터 전체 지도 모달(구역 선택) — 마을 사냥터 포탈에서 열린다. 챕터 1~6 × 2구역 = 12개.
var _field_map_modal: Control = null
var _field_map_close_button: Button = null
var _field_map_status_label: Label = null
var _field_region_buttons: Dictionary = {}
# 통합 메뉴 모달(☰ 메뉴) — 탭: 가방 · 스탯 · 도감 · 안내·설정
var _menu_modal: Control = null
var _menu_close_button: Button = null
var _menu_tab_buttons: Dictionary = {}
var _menu_tab_pages: Dictionary = {}
var _active_menu_tab: String = "bag"
var _bag_tab: Control = null
var _stats_tab: Control = null
var _codex_tab: Control = null
var _skills_tab: Control = null
var _skills_list: VBoxContainer = null
# --- v19 메뉴 UI 상태 ---
var _menu_header_title_label: Label = null
var _menu_header_caption_label: Label = null
var _menu_header_bar: PanelContainer = null
var _menu_tab_rail: VBoxContainer = null
var _skill_quick_page: int = 0
var _skill_selected_slot: int = -1
var _skill_quick_slots: Array = []
var _skill_quick_page_buttons: Array = []
var _skill_quick_arc: Control = null
var _skill_quick_status_label: Label = null
var _skill_clear_button: Button = null
var _skills_grid: GridContainer = null
var _skill_icon_buttons: Dictionary = {}
var _skill_pip_panels: Dictionary = {}
var _skill_level_labels: Dictionary = {}
var _skill_info_head_labels: Dictionary = {}
var _skill_info_text_labels: Dictionary = {}
var _skill_detail_layer: Control = null
var _skill_detail_card: PanelContainer = null
var _skill_detail_title: Label = null
var _skill_detail_req_label: Label = null
var _skill_detail_type_label: Label = null
var _skill_detail_desc: Label = null
var _skill_detail_tier_labels: Array = []
var _skill_detail_equip_button: Button = null
var _skill_detail_passive_label: Label = null
var _skill_detail_note_label: Label = null
var _skill_detail_selected_skill: String = ""
var _bag_subtab: String = "quick"
var _bag_subtab_buttons: Dictionary = {}
var _bag_subtab_pages: Dictionary = {}
var _bag_quick_page: int = 0
var _bag_quick_slots: Array = []
var _bag_quick_page_buttons: Array = []
var _bag_stat_line_labels: Dictionary = {}
var _bag_char_name_label: Label = null
var _bag_gem_label: Label = null
var _bag_info_overlay: Control = null
var _bag_info_card_panel: PanelContainer = null
var _settings_tab: Control = null
var _back_to_select_button: Button = null
var _logout_button: Button = null
var _logout_note_label: Label = null
var _bag_gold_label: Label = null
var _bag_count_label: Label = null
var _bag_stats_label: Label = null
var _bag_hint_label: Label = null
var _bag_portrait: CharacterPortrait = null
var _equip_slot_buttons: Array = []
var _bag_items_grid: GridContainer = null
var _bag_selected: Dictionary = {}
var _bag_item_info_panel: PanelContainer = null
var _bag_info_icon_frame: PanelContainer = null
var _bag_info_icon: TextureRect = null
var _bag_info_name_label: Label = null
var _bag_info_tier_label: Label = null
var _bag_info_type_label: Label = null
var _bag_info_req_label: Label = null
var _bag_info_stats_label: Label = null
var _bag_info_qty_label: Label = null
var _bag_info_desc_label: Label = null
var _bag_info_status_label: Label = null
var _bag_info_action_button: Button = null
var _bag_info_slot_button: Button = null
var _bag_slot_picker: GridContainer = null
var _bag_info_close_button: Button = null
var _bag_expand_slot: Button = null
var _bag_expand_button: Button = null
var _bag_expand_notice_label: Label = null

var _stats_header_label: Label = null
var _stat_value_labels: Dictionary = {}
var _fire_res_value_label: Label = null
var _guide_body_label: Label = null

var _npc_dialog: Control = null
var _npc_dialog_title: Label = null
var _npc_dialog_body: Label = null
var _npc_dialog_list: VBoxContainer = null
var _npc_dialog_status: Label = null
var _npc_dialog_close_button: Button = null
var _npc_dialog_kind: String = ""
## 대장장이(강화) — 선택한 장비와 안내/강화 버튼, 대화 갱신 뒤 표시할 상태 문구.
var _smith_selected: Dictionary = {}
var _smith_detail_label: Label = null
var _smith_enhance_button: Button = null
## 대장장이 모달 탭 — "enhance"(강화) / "craft"(장신구 제작).
var _smith_tab: String = "enhance"
var _smith_tab_row: HBoxContainer = null
var _smith_tab_buttons: Dictionary = {}
var _npc_pending_status: String = ""
var _npc_pending_status_color: Color = Color(0.58, 0.92, 0.7, 1.0)

var _player_menu: Control = null
var _player_menu_title: Label = null
var _player_menu_sub: Label = null
var _trade_request_button: Button = null
var _info_button: Button = null
var _player_menu_close_button: Button = null
var _menu_partner: String = ""

var _player_info_modal: Control = null
var _player_info_title: Label = null
var _player_info_body: Label = null
var _player_info_close_button: Button = null

var _trade_modal: Control = null
var _trade_title: Label = null
var _trade_cancel_button: Button = null
var _trade_my_panel_label: Label = null
var _trade_my_gold_label: Label = null
var _trade_my_items_label: Label = null
var _trade_my_hold_label: Label = null
var _trade_partner_gold_label: Label = null
var _trade_partner_items_label: Label = null
var _trade_gold_edit: LineEdit = null
var _trade_gold_button: Button = null
var _trade_offer_button: Button = null
var _trade_picker_panel: PanelContainer = null
var _trade_picker_list: VBoxContainer = null
var _trade_picker_close_button: Button = null
var _trade_status_label: Label = null
var _trade_lock_button: Button = null
var _trade_confirm_button: Button = null

var _trade_partner: String = ""
var _trade_my_gold: int = 0
var _trade_my_uids: Array = []
var _trade_partner_gold: int = 0
var _trade_partner_uids: Array = []
var _trade_locked: bool = false
var _trade_partner_locked: bool = false
var _trade_status: String = ""
var _last_trade_result: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 20261223
	_build_collision_rects()

	GameSession.ensure_active_character()
	GameSession.cloud_status_changed.connect(_on_cloud_status_changed)
	var character: Dictionary = GameSession.active_character()

	# 맵 PNG(1600×1600) 을 2× NEAREST 스케일해 3200×3200 월드로 그린다.
	var map_sprite: Sprite2D = get_node_or_null("MapSprite") as Sprite2D
	if map_sprite != null:
		map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		map_sprite.centered = false
		map_sprite.scale = Vector2(MAP_SPRITE_SCALE, MAP_SPRITE_SCALE)

	_camera = get_node_or_null("Camera2D") as Camera2D
	if _camera != null:
		# 카메라 스무딩 없음 — 입력을 놓는 순간 화면도 즉시 멈춘다.
		_camera.position_smoothing_enabled = false
		_camera.position_smoothing_speed = 0.0
		_camera.ignore_rotation = true
		_camera.limit_left = 0
		_camera.limit_top = 0
		_camera.limit_right = int(MAP_SIZE.x)
		_camera.limit_bottom = int(MAP_SIZE.y)
	_hud_root = get_node_or_null("HUD/HudRoot") as Control
	_player = get_node_or_null("Actors/PlayerActor") as TownActor

	if _player != null:
		_player.configure_as_player(character)
		_player.position = _scale_pos(PLAYER_SPAWN_REF)
		_player.z_index = 10

	_spawn_npcs()
	_init_presence()

	if _hud_root != null:
		_build_hud()

	_refresh_hud()
	_update_camera()

	_append_chat("[시스템] 마을 광장에 오신 것을 환영합니다!")
	_append_chat("[시스템] 왼쪽 아래를 드래그해 이동하고, NPC·접속 중인 다른 모험가를 터치해 보세요.")
	_append_chat("[시스템] 같은 곳에 접속 중인 다른 모험가만 표시됩니다. 터치하면 1:1 거래를 신청할 수 있습니다.")
	_append_chat("[시스템] 오른쪽 아래 [대화하기]를 누르면 가까운 대상을 찾아 다가가 대화합니다.")
	if _player != null:
		_player.say("마을 광장에 왔어!")


# ---------------------------------------------------------------------------
# 좌표 · 이동 · 충돌
# ---------------------------------------------------------------------------
func _scale_pos(ref: Vector2) -> Vector2:
	return ref * WORLD_SCALE


func _scale_rect(values: Array) -> Rect2:
	return Rect2(
		float(values[0]) * WORLD_SCALE,
		float(values[1]) * WORLD_SCALE,
		float(values[2]) * WORLD_SCALE,
		float(values[3]) * WORLD_SCALE
	)


func _build_collision_rects() -> void:
	_walk_rects.clear()
	_block_rects.clear()
	for values in WALK_REF:
		_walk_rects.append(_scale_rect(values))
	for values in BLOCK_REF:
		_block_rects.append(_scale_rect(values))


func walkable_rects() -> Array:
	return _walk_rects


func blocked_rects() -> Array:
	return _block_rects


## 발 위치(pos)가 걸어 다닐 수 있는 광장 영역인지 검사한다.
func is_walkable(pos: Vector2) -> bool:
	if pos.x < 0.0 or pos.y < 0.0 or pos.x > MAP_SIZE.x or pos.y > MAP_SIZE.y:
		return false
	var inside: bool = false
	for rect in _walk_rects:
		if rect.has_point(pos):
			inside = true
			break
	if not inside:
		return false
	for blocked in _block_rects:
		if blocked.has_point(pos):
			return false
	return true


## 수동 이동 — 클래식 2D MMORPG(〈아이모〉)처럼 8방향 · 풀 스피드로 즉시 반응한다.
## 속도 누적 · 가속/감속 보간 · 관성 상태가 전혀 없는 무상태 이동이라,
## 입력이 0이면 그 호출에서 바로 제자리에 선다. (한 프레임도 밀리지 않음)
## 수동 조이스틱/방향 입력이 들어오면 진행 중인 자동 접근을 그 즉시 취소한다.
func step_player(dir: Vector2, delta: float) -> void:
	if _player == null:
		return
	if dir != Vector2.ZERO:
		_cancel_auto_approach()
	_apply_player_move(dir, delta)


## 실제 이동 적용 — 수동 이동과 자동 접근이 같은 충돌 · 픽셀 스냅 규칙을 공유한다.
## 이동이 실제로 일어났으면 true.
func _apply_player_move(dir: Vector2, delta: float) -> bool:
	if _player == null:
		return false
	var move_dir: Vector2 = VirtualJoystick.snap_direction(dir)
	var moving: bool = move_dir != Vector2.ZERO
	var before: Vector2 = _player.position
	if moving:
		var step: Vector2 = move_dir * PLAYER_SPEED * delta
		_move_player_axis(Vector2(step.x, 0.0))
		_move_player_axis(Vector2(0.0, step.y))
		_player.set_facing_x(move_dir.x)
	_player.set_walking(moving, delta)
	return _player.position != before


func _move_player_axis(offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	# 1픽셀 단위로 스냅해 픽셀 아트가 서브픽셀에서 흔들리지 않게 한다.
	var next_pos: Vector2 = (_player.position + offset).round()
	if is_walkable(next_pos):
		_player.position = next_pos


func _update_camera() -> void:
	if _camera == null or _player == null:
		return
	# 스무딩 없이 플레이어를 1픽셀 단위로 즉시 따라간다 — 카메라가 뒤따라오며 미끄러지는 느낌 방지
	_camera.position = (_player.position + Vector2(0.0, -40.0)).round()


func camera_node() -> Camera2D:
	return _camera


func player_actor() -> TownActor:
	return _player


func npc_actors() -> Array:
	return _npc_actors


func other_players() -> Dictionary:
	return _other_players


func other_player_actor(account_id: String) -> TownActor:
	return _other_players.get(account_id, null)


func _find_other_player_actor_by_name(actor_name: String) -> TownActor:
	for actor in _other_players.values():
		if actor != null and is_instance_valid(actor) and actor.actor_name == actor_name:
			return actor
	return null


func all_town_actors() -> Array:
	return _actor_list


# ---------------------------------------------------------------------------
# 액터 스폰
# ---------------------------------------------------------------------------
func _spawn_npcs() -> void:
	var actors_root: Node = get_node_or_null("Actors")
	for def in NPC_DEFS:
		var actor := TownActor.new()
		var kind: String = str(def["kind"])
		actor.name = "Npc_" + kind
		actors_root.add_child(actor)
		actor.configure_as_npc(kind, str(def["title"]), def.get("look", {}))
		actor.position = _scale_pos(def["pos_ref"])
		actor.z_index = 5
		_npc_actors.append(actor)
		_actor_list.append(actor)


## ---------------------------------------------------------------------------
## 온라인 접속자(프레즌스) — 실제 접속 중인 유저만 마을에 표시한다 (가짜 AI 없음)
## ---------------------------------------------------------------------------
## 이 씬이 속한 맵 식별자 — 사냥터(HuntingGround)는 "hunt_<구역>" 로 오버라이드한다.
func presence_map_id() -> String:
	return "town"


func _presence_logged_in() -> bool:
	return GameSession != null and GameSession.cloud != null and not GameSession.is_guest() and not str(GameSession.account_id).is_empty()


## 씬 진입 시 프레즌스 시그널 연결 · 내 위치 즉시 올리기 · 실시간 채널 입장 · 같은 맵 접속자 바로 당기기.
func _init_presence() -> void:
	_presence_fetch_timer = PRESENCE_FETCH_INTERVAL
	_presence_backup_timer = 0.0
	_last_realtime_move_pos = Vector2.INF
	_realtime_idle_timer = 0.0
	_was_player_moving = false
	var cloud: Node = GameSession.cloud
	if cloud != null:
		if cloud.has_signal("online_players_fetched") and not cloud.online_players_fetched.is_connected(_on_online_players_fetched):
			cloud.online_players_fetched.connect(_on_online_players_fetched)
		if cloud.has_signal("realtime_chat_received") and not cloud.realtime_chat_received.is_connected(_on_realtime_chat_received):
			cloud.realtime_chat_received.connect(_on_realtime_chat_received)
		if cloud.has_signal("realtime_pk_hit_received") and not cloud.realtime_pk_hit_received.is_connected(_on_realtime_pk_hit_received):
			cloud.realtime_pk_hit_received.connect(_on_realtime_pk_hit_received)
		if cloud.has_signal("realtime_connection_changed") and not cloud.realtime_connection_changed.is_connected(_on_realtime_connection_changed):
			cloud.realtime_connection_changed.connect(_on_realtime_connection_changed)
	if _presence_logged_in():
		_publish_presence(true)
		GameSession.cloud.fetch_online_players(presence_map_id())
		_join_realtime_presence()


## Supabase Realtime WebSocket 채널(realtime:kingrpg:<map_id>)에 입장한다.
func _join_realtime_presence() -> void:
	if not _presence_logged_in() or _player == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	GameSession.cloud.realtime_join(str(GameSession.account_id), _presence_char_data(character), presence_map_id(), _player.position, GameSession.active_pk_status())


## 매 프레임 — 실시간(WebSocket)이면 0.1초 이동 브로드캐스트 + 10초 HTTP 백업,
## 끊겼으면 기존 HTTP 폴링(1.5초 조회 · 1.2초 업서트)으로 폴백한다.
func _process_presence(delta: float) -> void:
	if not _presence_logged_in():
		return
	_expire_remote_players()
	if GameSession.cloud.is_realtime_connected():
		_broadcast_realtime_move(delta)
		_presence_backup_timer += delta
		if _presence_backup_timer >= PRESENCE_BACKUP_UPSERT_INTERVAL:
			_presence_backup_timer = 0.0
			_publish_presence(true)
		_presence_fetch_timer = PRESENCE_FETCH_INTERVAL
		return
	_presence_backup_timer = 0.0
	_publish_presence()
	_presence_fetch_timer -= delta
	if _presence_fetch_timer <= 0.0:
		_presence_fetch_timer = PRESENCE_FETCH_INTERVAL
		GameSession.cloud.fetch_online_players(presence_map_id())


## 실시간 연결 상태 변화 — 끊기면 곧바로 HTTP 폴링 폴백을 시작한다.
func _on_realtime_connection_changed(connected: bool) -> void:
	if connected:
		_presence_fetch_timer = PRESENCE_FETCH_INTERVAL
		_last_realtime_move_pos = Vector2.INF
		_realtime_idle_timer = 0.0
	else:
		_presence_fetch_timer = 0.0


## 0.1초 스로틀 이동 브로드캐스트 — 움직이는 동안 매 프레임 최신 위치를 넘기고(CloudSave 가 100ms 로 끼운다),
## 멈추는 순간과 서 있는 동안 2초마다 keepalive 를 즉시 보낸다.
func _broadcast_realtime_move(delta: float) -> void:
	if not _presence_logged_in() or _player == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var pos: Vector2 = _player.position.round()
	var moving: bool = _player.is_walking
	var just_stopped: bool = _was_player_moving and not moving
	_was_player_moving = moving
	var pos_changed: bool = _last_realtime_move_pos == Vector2.INF or pos.distance_to(_last_realtime_move_pos) >= 1.0
	if pos_changed or just_stopped:
		_last_realtime_move_pos = pos
		_realtime_idle_timer = 0.0
		GameSession.cloud.realtime_broadcast_move(str(GameSession.account_id), _presence_char_data(character), presence_map_id(), pos, GameSession.active_pk_status(), just_stopped)
		return
	_realtime_idle_timer += delta
	if _realtime_idle_timer >= PRESENCE_IDLE_KEEPALIVE_SECONDS:
		_realtime_idle_timer = 0.0
		GameSession.cloud.realtime_broadcast_move(str(GameSession.account_id), _presence_char_data(character), presence_map_id(), pos, GameSession.active_pk_status(), true)


func _presence_char_data(character: Dictionary) -> Dictionary:
	return {
		"name": GameSession.character_name(character),
		"class": str(character.get("class", "")),
		"gender": str(character.get("gender", "male")),
		"hair_style": str(character.get("hair_style", "")),
		"hair_color": str(character.get("hair_color", "")),
		"level": int(character.get("level", 1)),
		# 장착 장비 외형 요약 — 실제 온라인 접속자도 착용 장비 모습을 그대로 보여 준다.
		"equip_visual": GameSession.equipment_visual_summary(character),
	}


func _publish_presence(force: bool = false) -> void:
	if not _presence_logged_in() or _player == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	GameSession.cloud.upsert_online_presence(str(GameSession.account_id), _presence_char_data(character), presence_map_id(), _player.position, GameSession.active_pk_status(), force)


func _on_online_players_fetched(map_id: String, players: Array) -> void:
	if map_id != presence_map_id():
		return
	_apply_online_players(players)


## 실시간 채팅 수신 — 그 플레이어의 말풍선(TownActor.say) + 채팅 로그에 바로 표시한다.
func _on_realtime_chat_received(account_id: String, nickname: String, text: String) -> void:
	var message: String = text.strip_edges()
	if message == "" or account_id == str(GameSession.account_id):
		return
	var display_name: String = nickname.strip_edges()
	var actor: TownActor = _find_remote_actor(account_id)
	if display_name == "" and actor != null:
		display_name = actor.actor_name
	if display_name == "":
		display_name = "모험가"
	if actor != null:
		actor.say(message, 4.5)
	_append_chat("[%s]: %s" % [display_name, message])


## 실시간 PK 피해 수신 — 마을(안전 지대)은 무시하고, 사냥터(HuntingGround)가 오버라이드한다.
func _on_realtime_pk_hit_received(_attacker_id: String, _target_id: String, _damage: int, _killed: bool) -> void:
	pass


## 계정 아이디로 이 씬의 원격 플레이어 액터를 찾는다(사냥터는 라이벌 목록에서 찾도록 오버라이드).
func _find_remote_actor(account_id: String) -> TownActor:
	var actor: TownActor = _other_players.get(account_id, null)
	if actor != null and is_instance_valid(actor):
		return actor
	return null


## 로그아웃 · 캐릭터 선택창 복귀 · 앱 종료 시 내 프레즌스 행을 지우고 실시간 채널을 닫는다.
## keep_channel_socket=true(맵 전환)이면 소켓은 유지한 채 현재 토픽만 phx_leave 하고,
## 다음 씬이 같은 소켓으로 새 맵 토픽에 바로 붙는다.
func _leave_presence(keep_channel_socket: bool = false) -> void:
	if GameSession.cloud != null:
		if keep_channel_socket:
			GameSession.cloud.realtime_leave_channel()
		else:
			GameSession.cloud.realtime_leave()
	if _presence_logged_in():
		GameSession.cloud.remove_online_presence(str(GameSession.account_id))


func _expire_remote_players() -> void:
	if _online_player_data.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	var expired: Array = []
	for aid in _online_player_data.keys():
		var seen_ms: int = int(_online_player_data[aid].get("seen_at_ms", now_ms))
		if float(now_ms - seen_ms) / 1000.0 > PRESENCE_EXPIRE_SECONDS:
			expired.append(aid)
	for aid in expired:
		_remove_remote_actor(str(aid))


## 서버 응답 · 테스트 주입 공용 — 프레즌스로 받은 플레이어 사전 1명을 정규화한다.
func _normalize_remote_player(raw: Dictionary) -> Dictionary:
	var entry: Dictionary = raw
	var char_data = entry.get("char_data", null)
	if typeof(char_data) == TYPE_STRING:
		char_data = JSON.parse_string(char_data)
	var cd: Dictionary = char_data if typeof(char_data) == TYPE_DICTIONARY else {}
	var account_id: String = str(entry.get("account_id", entry.get("p_account", ""))).strip_edges()
	var display_name: String = str(cd.get("name", entry.get("name", ""))).strip_edges()
	var data: Dictionary = {
		"account_id": account_id,
		"name": display_name,
		"class": str(cd.get("class", entry.get("class", "novice"))),
		"gender": "female" if str(cd.get("gender", entry.get("gender", "male"))) == "female" else "male",
		"hair_style": str(cd.get("hair_style", entry.get("hair_style", ""))),
		"hair_color": str(cd.get("hair_color", entry.get("hair_color", ""))),
		"level": maxi(1, int(cd.get("level", entry.get("level", 1)))),
		"pk_status": GameSession.normalized_pk_status(str(entry.get("pk_status", cd.get("pk_status", GameSession.PK_STATUS_NORMAL)))),
		"x": float(entry.get("x", entry.get("pos_x", 0.0))),
		"y": float(entry.get("y", entry.get("pos_y", 0.0))),
	}
	if typeof(cd.get("equip_visual", null)) == TYPE_DICTIONARY:
		data["equip_visual"] = EquipmentVisual.normalize_visual(cd.get("equip_visual"))
	elif typeof(entry.get("equip_visual", null)) == TYPE_DICTIONARY:
		data["equip_visual"] = EquipmentVisual.normalize_visual(entry.get("equip_visual"))
	# 거래 · 정보 보기용 선택 필드(테스트 주입 · 프로필 확장용 — 실제 RPC 는 기본 필드만 보낸다).
	if entry.has("gold"):
		data["gold"] = maxi(0, int(entry["gold"]))
	if typeof(entry.get("items", null)) == TYPE_ARRAY:
		data["items"] = entry["items"]
	if typeof(entry.get("stats", null)) == TYPE_DICTIONARY:
		data["stats"] = entry["stats"]
	if entry.has("greeting"):
		data["greeting"] = str(entry["greeting"])
	return data


func _normalize_remote_players(players: Array) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for raw in players:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = _normalize_remote_player(raw)
		var aid: String = str(data.get("account_id", ""))
		if aid == "" or str(data.get("name", "")) == "":
			continue
		if aid == str(GameSession.account_id):
			continue
		if seen.has(aid):
			out[int(seen[aid])] = data
		else:
			seen[aid] = out.size()
			out.append(data)
	return out


func _find_walkable_near(pos: Vector2) -> Vector2:
	var rounded: Vector2 = pos.round()
	if is_walkable(rounded):
		return rounded
	for radius in [24.0, 48.0, 72.0, 96.0, 140.0, 200.0, 300.0]:
		for i in range(12):
			var ang: float = float(i) * TAU / 12.0
			var candidate: Vector2 = (rounded + Vector2(cos(ang), sin(ang)) * radius).round()
			if is_walkable(candidate):
				return candidate
	return rounded


## 프레즌스로 받은 실제 접속자 목록을 마을 광장의 _other_players 로 동기화한다.
## 목록에 없어진 플레이어는 제거하고, 새 플레이어만 액터를 만들며 기존 플레이어는 외형/위치를 갱신한다.
func _apply_online_players(players: Array) -> void:
	var incoming: Array = _normalize_remote_players(players)
	var seen_ids: Dictionary = {}
	var now_ms: int = Time.get_ticks_msec()
	for data in incoming:
		var aid: String = str(data["account_id"])
		seen_ids[aid] = true
		data["seen_at_ms"] = now_ms
		var target_pos: Vector2 = _find_walkable_near(Vector2(float(data["x"]), float(data["y"])).round())
		data["target_pos"] = target_pos
		_online_player_data[aid] = data
		var actor: TownActor = _other_players.get(aid, null)
		if actor == null or not is_instance_valid(actor):
			actor = _create_online_actor(data, target_pos)
			if actor != null:
				_other_players[aid] = actor
				_actor_list.append(actor)
		else:
			actor.configure_as_online_player(data)
		GameSession.register_online_player(data)
	var to_remove: Array = []
	for aid in _other_players.keys():
		if not seen_ids.has(aid):
			to_remove.append(aid)
	for aid in to_remove:
		_remove_remote_actor(str(aid))


func _create_online_actor(data: Dictionary, pos: Vector2) -> TownActor:
	var actors_root: Node = get_node_or_null("Actors")
	if actors_root == null:
		return null
	var actor := TownActor.new()
	actor.name = "Online_" + str(data.get("account_id", "player"))
	actors_root.add_child(actor)
	actor.configure_as_online_player(data)
	actor.position = pos
	actor.z_index = 8
	actor.set_meta("account_id", str(data.get("account_id", "")))
	actor.set_meta("target_pos", pos)
	return actor


func _remove_remote_actor(account_id: String) -> void:
	var actor: TownActor = _other_players.get(account_id, null)
	var removed_name: String = str(_online_player_data.get(account_id, {}).get("name", ""))
	if actor != null and is_instance_valid(actor):
		if _target_actor == actor:
			_clear_target()
		if _auto_approach_target == actor:
			_cancel_auto_approach()
		_actor_list.erase(actor)
		removed_name = actor.actor_name
		actor.queue_free()
	_other_players.erase(account_id)
	_online_player_data.erase(account_id)
	if removed_name != "":
		var still_online: bool = false
		for other in _other_players.values():
			if other != null and is_instance_valid(other) and other.actor_name == removed_name:
				still_online = true
				break
		if not still_online:
			GameSession.unregister_online_player(removed_name)


func _update_other_players(delta: float) -> void:
	for aid in _other_players:
		var actor: TownActor = _other_players[aid]
		if actor == null or not is_instance_valid(actor):
			continue
		var data: Dictionary = _online_player_data.get(aid, {})
		if data.is_empty():
			continue
		_move_remote_actor(actor, data.get("target_pos", actor.position), delta)


## 원격 액터를 서버 좌표(target_pos)로 부드럽게 보간 이동한다 — 도착하면 걷기를 멈춘다.
func _move_remote_actor(actor: TownActor, target_pos: Vector2, delta: float) -> void:
	var diff: Vector2 = target_pos - actor.position
	if diff.length() <= 1.0:
		actor.position = target_pos.round()
		actor.set_walking(false)
		return
	var t: float = clampf(1.0 - exp(-REMOTE_PLAYER_INTERPOLATE_SPEED * delta), 0.0, 1.0)
	var next: Vector2 = actor.position.lerp(target_pos, t)
	if next.distance_to(target_pos) < 0.5:
		next = target_pos
	actor.position = next.round()
	actor.set_walking(true, delta)
	actor.set_facing_x(diff.x)


func _process(delta: float) -> void:
	if _action_hint_time > 0.0:
		_action_hint_time -= delta
		if _action_hint_time <= 0.0:
			_action_hint_time = 0.0
			if _action_hint_label != null:
				_action_hint_label.text = ""
				_action_hint_label.visible = false
	_process_presence(delta)
	if _player != null:
		var dir: Vector2 = Vector2.ZERO
		if _transitioning:
			_update_camera()
			return
		if _joystick != null and not _is_modal_open():
			dir = _joystick.direction
		if dir != Vector2.ZERO:
			# 수동 조이스틱 입력이 들어오면 자동 접근을 즉시 취소하고 손가락 방향으로만 걷는다.
			_cancel_auto_approach()
			_apply_player_move(dir, delta)
		elif _auto_approach_target != null and not _is_modal_open():
			_update_auto_approach(delta)
		else:
			_apply_player_move(Vector2.ZERO, delta)
	_update_other_players(delta)
	_refresh_pk_status_ui()
	_update_camera()


func _is_modal_open() -> bool:
	return _open_overlay != null and _open_overlay.visible


# ---------------------------------------------------------------------------
# 입력 — 월드 터치로 NPC · 다른 모험가 선택
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		# 터치 손가락은 index 와 관계없이 모두 처리한다 (index 0 은 에뮬레이션 마우스와 같은 탭이라
		# 아래 마우스 분기에서 device=-1 인 합성 마우스를 건너뛰어 중복 실행을 막는다).
		if _is_modal_open():
			# 모달이 열린 뒤 도착한 손가락 해제로 뒤의 월드 대상을 바꾸지 않게 한다.
			_touch_press_positions.clear()
			return
		if event.pressed:
			_touch_press_positions[event.index] = event.position
		elif _touch_press_positions.has(event.index):
			var touch_start: Vector2 = _touch_press_positions[event.index]
			_touch_press_positions.erase(event.index)
			if event.position.distance_to(touch_start) <= 32.0:
				handle_tap_screen(event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# 터치에서 합성된 마우스(device = -1)는 위 ScreenTouch 처리와 겹치므로 건너뛴다.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.pressed:
			_press_screen_pos = event.position
			_press_tracking = true
		elif _press_tracking:
			_press_tracking = false
			if event.position.distance_to(_press_screen_pos) <= 32.0:
				handle_tap_screen(event.position)
	elif event.is_action_pressed("ui_cancel") and _is_modal_open():
		_close_all_modals()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Android 터치 스크롤 — 모든 ScrollContainer 공용
# ---------------------------------------------------------------------------
## ScrollContainer 를 터치 드래그로 스크롤할 수 있게 설정한다.
## · follow_focus=false(포커스 따라 튀는 스크롤 방지) · 가로 DISABLED · 세로 AUTO
## · ScrollContainer 와 내부 컨테이너/버튼 mouse_filter = PASS (터치 이벤트가 위로 전달되도록)
## · 실제 스크롤 이동은 _input 에서 InputEventScreenDrag 를 직접 받아 처리한다(자식 버튼 STOP 무시).
func _setup_touch_scroll(scroll: ScrollContainer) -> void:
	if scroll == null or not is_instance_valid(scroll):
		return
	scroll.follow_focus = false
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.set_meta("touch_scroll_ready", true)
	_set_scroll_children_pass(scroll)


## ScrollContainer 내부의 컨테이너 · 버튼을 MOUSE_FILTER_PASS 로 내려 터치 드래그가 막히지 않게 한다.
## (라벨 · 아이콘 등 비상호작용 컨트롤은 IGNORE 유지)
func _set_scroll_children_pass(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			var c: Control = child
			if c is Label or c is TextureRect or c is BaseButton:
				pass
			elif c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				c.mouse_filter = Control.MOUSE_FILTER_PASS
		_set_scroll_children_pass(child)


## 지정한 노드(모달 등) 아래의 모든 ScrollContainer 에 터치 스크롤 설정을 적용한다.
func _apply_touch_scrolls(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is ScrollContainer:
		_setup_touch_scroll(root_node)
	for child in root_node.get_children():
		_apply_touch_scrolls(child)


func _collect_scroll_containers(node: Node, out: Array) -> void:
	if node is ScrollContainer and (node as Control).is_visible_in_tree():
		out.append(node)
	for child in node.get_children():
		_collect_scroll_containers(child, out)


func _control_depth(control: Control) -> int:
	var depth: int = 0
	var n: Node = control
	while n != null:
		depth += 1
		n = n.get_parent()
	return depth


## 화면 좌표 아래에 있는 가장 안쪽 ScrollContainer — 현재 열린 모달 안에서만 찾는다.
func _find_scroll_container_at(screen_pos: Vector2) -> ScrollContainer:
	if _open_overlay == null or not _open_overlay.visible:
		return null
	var found: Array = []
	_collect_scroll_containers(_open_overlay, found)
	var best: ScrollContainer = null
	var best_depth: int = -1
	for item in found:
		var sc: ScrollContainer = item
		if not sc.get_global_rect().has_point(screen_pos):
			continue
		var depth: int = _control_depth(sc)
		if depth > best_depth:
			best_depth = depth
			best = sc
	return best


func _input(event: InputEvent) -> void:
	if not _is_modal_open():
		if _scroll_touch_index != -1 or _scroll_touch_dragging:
			_reset_scroll_touch()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _scroll_touch_index == -1:
				_begin_scroll_touch(event)
		elif event.index == _scroll_touch_index:
			if _scroll_touch_dragging:
				# 드래그 뒤 손가락을 떼는 순간 — 버튼 클릭으로 오인되지 않게 소비한다.
				get_viewport().set_input_as_handled()
			_end_scroll_touch()
		return
	if event is InputEventScreenDrag:
		if event.index == _scroll_touch_index and _scroll_touch_target != null and is_instance_valid(_scroll_touch_target):
			_update_scroll_touch(event.position, event.relative)
			if _scroll_touch_dragging:
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		# 터치에서 합성된 에뮬레이션 마우스 — 드래그 중이면 버튼 클릭을 막기 위해 소비한다.
		if event.device == InputEvent.DEVICE_ID_EMULATION and _scroll_touch_dragging and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION and _scroll_touch_dragging:
			get_viewport().set_input_as_handled()
		return


func _begin_scroll_touch(event: InputEventScreenTouch) -> void:
	var target: ScrollContainer = _find_scroll_container_at(event.position)
	if target == null:
		return
	_scroll_touch_index = event.index
	_scroll_touch_start = event.position
	_scroll_touch_target = target
	_scroll_touch_dragging = false
	_scroll_touch_accum = 0.0


func _update_scroll_touch(pos: Vector2, relative: Vector2) -> void:
	if _scroll_touch_target == null:
		return
	var total: Vector2 = pos - _scroll_touch_start
	if not _scroll_touch_dragging:
		if absf(total.y) < TOUCH_SCROLL_DRAG_THRESHOLD or absf(total.y) < absf(total.x):
			return
		_scroll_touch_dragging = true
		_disable_scroll_buttons_for_drag()
	_scroll_touch_accum += relative.y
	var step: int = int(round(_scroll_touch_accum))
	if step == 0:
		return
	_scroll_touch_accum -= float(step)
	var bar: VScrollBar = _scroll_touch_target.get_v_scroll_bar()
	var max_scroll: int = maxi(0, int(bar.max_value - bar.page))
	_scroll_touch_target.scroll_vertical = clampi(_scroll_touch_target.scroll_vertical - step, 0, max_scroll)


func _disable_scroll_buttons_for_drag() -> void:
	_scroll_touch_disabled_buttons.clear()
	if _scroll_touch_target == null:
		return
	var buttons: Array = []
	_collect_buttons(_scroll_touch_target, buttons)
	for b in buttons:
		var button: Button = b
		if not button.disabled:
			button.disabled = true
			_scroll_touch_disabled_buttons.append(button)


func _collect_buttons(node: Node, out: Array) -> void:
	if node is Button:
		out.append(node)
	for child in node.get_children():
		_collect_buttons(child, out)


func _restore_scroll_buttons() -> void:
	for b in _scroll_touch_disabled_buttons:
		if b != null and is_instance_valid(b):
			b.disabled = false
	_scroll_touch_disabled_buttons.clear()


func _end_scroll_touch() -> void:
	_restore_scroll_buttons()
	_scroll_touch_index = -1
	_scroll_touch_target = null
	_scroll_touch_dragging = false
	_scroll_touch_accum = 0.0


func _reset_scroll_touch() -> void:
	_restore_scroll_buttons()
	_scroll_touch_index = -1
	_scroll_touch_target = null
	_scroll_touch_dragging = false
	_scroll_touch_accum = 0.0


func handle_tap_screen(screen_pos: Vector2) -> void:
	var world_pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	handle_tap_world(world_pos)


func handle_tap_world(world_pos: Vector2) -> void:
	var best_actor: TownActor = _find_actor_at_world(world_pos)
	if best_actor == null:
		# 빈 땅을 터치하면 대상 선택을 풀어 [대화하기]가 다시 가까운 대상을 찾게 한다.
		if _target_actor != null:
			_clear_target()
		return
	if best_actor == _target_actor:
		# 이미 대상으로 잡힌 액터를 다시 터치 — 사거리 안이면 상호작용, 밖이면 안내.
		if _is_in_interact_range(best_actor):
			_interact_with_target(best_actor)
		else:
			_show_action_hint("조금 더 가까이 가세요")
		return
	# 처음 터치한 액터는 현재 대상으로 선택하고 발밑에 타겟 링을 표시한다.
	_set_target(best_actor)
	if not _is_in_interact_range(best_actor):
		_show_action_hint("조금 더 가까이 가세요")
	else:
		_show_action_hint("대상: %s" % best_actor.nameplate_text())


func _find_actor_at_world(world_pos: Vector2) -> TownActor:
	var best_actor: TownActor = null
	var best_dist: float = 99999.0
	for actor in _actor_list:
		var d: float = world_pos.distance_to(actor.hit_center())
		if d <= actor.hit_radius() and d < best_dist:
			best_dist = d
			best_actor = actor
	return best_actor


# ---------------------------------------------------------------------------
# 타겟팅 · 자동 타겟팅 · 자동 접근
# ---------------------------------------------------------------------------
## 주어진 위치에서 가장 가까운 상호작용 대상을 고른다.
## candidates 에 마을 NPC·포탈·다른 모험가 배열(앞으로는 사냥터 몬스터 배열)을 넘기면
## 같은 기준(발밑 위치 거리)으로 가장 가까운 하나를 돌려준다 — 사냥터 [공격] 버튼도 이 헬퍼를 그대로 쓴다.
func find_nearest_target(from_pos: Vector2, candidates: Array) -> TownActor:
	var best: TownActor = null
	var best_dist: float = INF
	for candidate in candidates:
		var actor := candidate as TownActor
		if actor == null or actor == _player or not actor.is_targetable():
			continue
		var dist: float = from_pos.distance_to(actor.position)
		if dist < best_dist:
			best_dist = dist
			best = actor
	return best


func _targets_sorted_by_distance() -> Array:
	var targets: Array = []
	for actor in _actor_list:
		if actor != null and actor != _player and actor.is_targetable():
			targets.append(actor)
	var from_pos: Vector2 = _player.position if _player != null else Vector2.ZERO
	targets.sort_custom(func(a, b): return from_pos.distance_squared_to(a.position) < from_pos.distance_squared_to(b.position))
	return targets


func _is_in_interact_range(actor: TownActor) -> bool:
	if actor == null or _player == null:
		return false
	return _player.position.distance_to(actor.position) <= INTERACT_RANGE


func _set_target(actor: TownActor) -> void:
	if actor == null or actor == _player or not actor.is_targetable():
		return
	_cancel_auto_approach()
	if _target_actor != null and _target_actor != actor and is_instance_valid(_target_actor):
		_target_actor.set_targeted(false)
	_target_actor = actor
	actor.set_targeted(true, actor.default_target_ring_color())


func _clear_target() -> void:
	if _target_actor != null and is_instance_valid(_target_actor):
		_target_actor.set_targeted(false)
	_target_actor = null
	_cancel_auto_approach()


## 테스트 · 외부 제어용 — 현재 대상 선택을 해제한다.
func clear_target() -> void:
	_clear_target()


func target_actor() -> TownActor:
	return _target_actor


func auto_approach_target() -> TownActor:
	return _auto_approach_target


func is_auto_approaching() -> bool:
	return _auto_approach_target != null


func talk_button() -> Button:
	return _talk_button


func target_button() -> Button:
	return _target_button


func action_pad() -> Control:
	return _action_pad


func action_hint_text() -> String:
	return _action_hint_label.text if _action_hint_label != null else ""


func _show_action_hint(text: String, duration: float = ACTION_HINT_DURATION) -> void:
	if _action_hint_label == null:
		return
	_action_hint_label.text = text
	_action_hint_label.visible = text != ""
	_action_hint_time = duration if text != "" else 0.0


func _hide_action_hint() -> void:
	_show_action_hint("", 0.0)


func _cancel_auto_approach() -> void:
	_auto_approach_target = null
	_auto_approach_time = 0.0


func _start_auto_approach(actor: TownActor) -> void:
	if actor == null:
		return
	_auto_approach_target = actor
	_auto_approach_time = 0.0


## 자동 접근 한 프레임 — 대상에게 8방향으로 다가가 사거리에 들어오면 바로 상호작용한다.
func _update_auto_approach(delta: float) -> void:
	var target: TownActor = _auto_approach_target
	if target == null or not is_instance_valid(target) or not target.is_targetable():
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		return
	var to_target: Vector2 = target.position - _player.position
	var dist: float = to_target.length()
	if dist <= INTERACT_RANGE * AUTO_APPROACH_STOP_RATIO:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		_interact_with_target(target)
		return
	_auto_approach_time += delta
	if _auto_approach_time > AUTO_APPROACH_TIMEOUT:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		_show_action_hint("조금 더 가까이 가세요")
		return
	var dir: Vector2 = VirtualJoystick.snap_direction(to_target.normalized())
	var moved: bool = _apply_player_move(dir, delta)
	if not moved:
		# 직선 경로가 막혀 있으면 수평/수직으로 미끄러져 본다.
		var slide_dirs: Array = []
		if absf(to_target.x) > 0.5:
			slide_dirs.append(Vector2(signf(to_target.x), 0.0))
		if absf(to_target.y) > 0.5:
			slide_dirs.append(Vector2(0.0, signf(to_target.y)))
		for slide_dir in slide_dirs:
			if _apply_player_move(slide_dir, delta):
				moved = true
				break
	if not moved:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		_show_action_hint("조금 더 가까이 가세요")


func _interact_with_target(actor: TownActor) -> void:
	if actor == null or _player == null:
		return
	if not _is_in_interact_range(actor):
		_show_action_hint("조금 더 가까이 가세요")
		return
	_cancel_auto_approach()
	_hide_action_hint()
	if actor.is_npc:
		_open_npc_dialog(actor.npc_kind)
	else:
		_open_player_menu(actor.actor_name)


## 우측 [대화하기] — 대상이 없으면 가장 가까운 NPC·포탈·다른 모험가를 자동으로 잡고,
## 사거리 안이면 바로 상호작용, 밖이면 자동으로 다가가 사거리에 들어오는 즉시 상호작용한다.
func _on_talk_pressed() -> void:
	if _is_modal_open() or _player == null:
		return
	if _target_actor == null or not is_instance_valid(_target_actor) or not _target_actor.is_targetable():
		var nearest: TownActor = find_nearest_target(_player.position, _actor_list)
		if nearest == null:
			_show_action_hint("가까이에 대화할 상대가 없습니다")
			return
		_set_target(nearest)
	if _is_in_interact_range(_target_actor):
		_interact_with_target(_target_actor)
	else:
		_start_auto_approach(_target_actor)
		_show_action_hint("조금 더 가까이 가세요")


## 우측 [타겟] — 가까운 순서대로 다음 대상을 골라 발밑 타겟 링을 옮긴다.
func _on_target_pressed() -> void:
	if _is_modal_open() or _player == null:
		return
	var ordered: Array = _targets_sorted_by_distance()
	if ordered.is_empty():
		_show_action_hint("가까이에 대상이 없습니다")
		return
	var index: int = ordered.find(_target_actor)
	var next_actor: TownActor = ordered[(index + 1) % ordered.size()] if index >= 0 else ordered[0]
	_set_target(next_actor)
	if _is_in_interact_range(next_actor):
		_show_action_hint("대상: %s" % next_actor.nameplate_text())
	else:
		_show_action_hint("조금 더 가까이 가세요")


# ---------------------------------------------------------------------------
# HUD 구축
# ---------------------------------------------------------------------------
func _stylebox(bg: Color, border: Color, border_w: int = 2, radius: int = 12, pad_h: float = 10.0, pad_v: float = 8.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	return box


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _style_dark_button(button: Button, font_size: int, base: Color = Color(0.2, 0.26, 0.42, 1.0), border: Color = Color(0.52, 0.6, 0.8, 1.0)) -> void:
	var radius: int = 12
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 2, radius, 14.0, 8.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.14), border.lightened(0.18), 2, radius, 14.0, 8.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.14), Color(0.96, 0.79, 0.34), 3, radius, 14.0, 8.0))
	button.add_theme_stylebox_override("disabled", _stylebox(base.darkened(0.45), border.darkened(0.45), 2, radius, 14.0, 8.0))
	var focus := _stylebox(Color(0, 0, 0, 0), Color(0.96, 0.79, 0.34), 3, radius, 14.0, 8.0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", C_TEXT)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.82, 1))
	button.add_theme_color_override("font_focus_color", C_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.6, 0.7, 0.6))


func _style_light_button(button: Button, font_size: int, base: Color = Color(0.97, 0.98, 1.0, 1.0), border: Color = Color(0.6, 0.68, 0.84, 1.0)) -> void:
	var radius: int = 10
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 2, radius, 8.0, 6.0))
	button.add_theme_stylebox_override("hover", _stylebox(Color(1.0, 0.97, 0.86, 1.0), Color(0.9, 0.7, 0.25, 1.0), 2, radius, 8.0, 6.0))
	button.add_theme_stylebox_override("pressed", _stylebox(Color(1.0, 0.93, 0.72, 1.0), Color(0.9, 0.66, 0.2, 1.0), 3, radius, 8.0, 6.0))
	button.add_theme_stylebox_override("disabled", _stylebox(Color(0.86, 0.89, 0.94, 1.0), Color(0.74, 0.78, 0.86, 1.0), 2, radius, 8.0, 6.0))
	var focus := _stylebox(Color(0, 0, 0, 0), Color(0.9, 0.66, 0.2, 1.0), 3, radius, 8.0, 6.0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", C_LIGHT_TEXT)
	button.add_theme_color_override("font_hover_color", Color(0.1, 0.12, 0.22, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.1, 0.12, 0.22, 1.0))
	button.add_theme_color_override("font_focus_color", C_LIGHT_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.5, 0.55, 0.65, 0.8))


func _make_dark_button(node_name: String, text: String, font_size: int, min_size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	_style_dark_button(button, font_size)
	return button


## Godot 4.3 의 Button 은 '터치 에뮬레이션 마우스'가 배정된 첫 손가락의 마우스 이벤트로만 pressed 를 낸다.
## 조이스틱을 한 손가락으로 잡은 채 다른 손가락(index > 0)으로 버튼을 누르면 pressed 가 오지 않고
## Button 에 ScreenTouch 만 전달되므로, 그 터치를 직접 감지해 같은 동작을 실행한다.
## (에뮬레이션 마우스가 함께 오는 터치는 Button 이 이미 처리하므로 중복 실행하지 않는다.)
func _enable_touch_fallback(button: Button, action: Callable) -> void:
	button.gui_input.connect(_on_touch_fallback_gui_input.bind(button, action))


func _on_touch_fallback_gui_input(event: InputEvent, button: Button, action: Callable) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# 마우스(또는 터치 에뮬레이션 마우스)가 이 버튼을 누르는 중 — Button 이 pressed 를 낼 것이다.
			button.set_meta("_touch_fallback_claimed", event.pressed)
	elif event is InputEventScreenTouch:
		if event.pressed:
			var claimed: bool = bool(button.get_meta("_touch_fallback_claimed", false))
			button.set_meta("_fallback_touch_index", -1 if claimed else event.index)
			button.set_meta("_fallback_touch_pos", event.position)
		else:
			var fallback_index: int = int(button.get_meta("_fallback_touch_index", -1))
			if fallback_index == event.index:
				button.set_meta("_fallback_touch_index", -1)
				var touch_start: Vector2 = button.get_meta("_fallback_touch_pos", Vector2.ZERO)
				if event.position.distance_to(touch_start) <= 48.0:
					action.call()
					button.accept_event()


func _make_light_button(node_name: String, text: String, font_size: int, min_size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	_style_light_button(button, font_size)
	return button


func _make_bar(bar_name: String, fill_color: Color, track_color: Color, width: float, height: float = 16.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = bar_name
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _stylebox(track_color, Color(0.2, 0.25, 0.4, 1.0), 1, 6, 0.0, 0.0))
	bar.add_theme_stylebox_override("fill", _stylebox(fill_color, Color(0, 0, 0, 0), 0, 6, 0.0, 0.0))
	return bar


func _build_hud() -> void:
	# --- 상단 왼쪽: 캐릭터 배지 (초상화 · 닉네임 · Lv · HP/MP · 골드) ---
	var badge := PanelContainer.new()
	badge.name = "CharacterBadge"
	badge.position = Vector2(12.0, 12.0)
	badge.custom_minimum_size = Vector2(478.0, 150.0)
	badge.size = Vector2(478.0, 150.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _stylebox(Color(0.07, 0.09, 0.18, 0.9), Color(0.96, 0.79, 0.34, 0.75), 2, 16, 10.0, 8.0))
	_hud_root.add_child(badge)

	var badge_box := VBoxContainer.new()
	badge_box.add_theme_constant_override("separation", 4)
	badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(badge_box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_box.add_child(top_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(68.0, 68.0)
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override("panel", _stylebox(Color(0.1, 0.13, 0.25, 1.0), Color(0.96, 0.79, 0.34, 0.85), 2, 12, 2.0, 2.0))
	top_row.add_child(portrait_frame)

	_portrait = CharacterPortrait.new()
	_portrait.name = "HudPortrait"
	_portrait.custom_minimum_size = Vector2(64.0, 64.0)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_frame.add_child(_portrait)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 2)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(info_box)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box.add_child(name_row)

	_player_name_label = _make_label("모험가", 22, C_GOLD)
	_player_name_label.name = "PlayerNameLabel"
	name_row.add_child(_player_name_label)

	_class_name_label = _make_label("[워리어]", 18, Color(0.75, 0.83, 1.0, 1.0))
	_class_name_label.name = "ClassNameLabel"
	name_row.add_child(_class_name_label)

	_level_label = _make_label("Lv.1", 18, C_TEXT)
	_level_label.name = "LevelLabel"
	name_row.add_child(_level_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box.add_child(hp_row)
	hp_row.add_child(_make_label("HP", 15, Color(1.0, 0.62, 0.62, 1.0)))
	_hp_bar = _make_bar("HPBar", Color(0.9, 0.26, 0.32, 1.0), Color(0.14, 0.12, 0.2, 1.0), 190.0, 16.0)
	hp_row.add_child(_hp_bar)
	_hp_label = _make_label("100/100", 15, C_TEXT)
	_hp_label.name = "HPLabel"
	hp_row.add_child(_hp_label)

	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 6)
	mp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box.add_child(mp_row)
	mp_row.add_child(_make_label("MP", 15, Color(0.62, 0.78, 1.0, 1.0)))
	_mp_bar = _make_bar("MPBar", Color(0.24, 0.5, 0.95, 1.0), Color(0.12, 0.14, 0.24, 1.0), 190.0, 16.0)
	mp_row.add_child(_mp_bar)
	_mp_label = _make_label("75/75", 15, C_TEXT)
	_mp_label.name = "MPLabel"
	mp_row.add_child(_mp_label)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 8)
	bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_box.add_child(bottom_row)

	# 사냥터 HUD 가 배지에 EXP 바 같은 추가 줄을 붙일 수 있는 확장 지점 (마을은 비어 있음).
	_add_badge_extra_rows(info_box)

	# PK 페널티 배지 — 캐릭터 배지 바로 아래. 빨간/갈색 닉네임 상태일 때만 나타난다.
	_build_pk_status_badge()

	_gold_label = _make_label("🪙 5,000 G", 21, C_GOLD)
	_gold_label.name = "GoldLabel"
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_gold_label)

	# --- 오른쪽 위: 계정 배지 · 클라우드 저장 상태 ---
	var cloud_badge := PanelContainer.new()
	cloud_badge.name = "CloudBadge"
	cloud_badge.anchor_left = 1.0
	cloud_badge.anchor_right = 1.0
	cloud_badge.offset_left = -222.0
	cloud_badge.offset_top = 12.0
	cloud_badge.offset_right = -12.0
	cloud_badge.offset_bottom = 88.0
	cloud_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_badge.add_theme_stylebox_override("panel", _stylebox(Color(0.07, 0.09, 0.18, 0.9), Color(0.5, 0.58, 0.8, 0.65), 2, 14, 8.0, 6.0))
	_hud_root.add_child(cloud_badge)

	var cloud_box := VBoxContainer.new()
	cloud_box.add_theme_constant_override("separation", 2)
	cloud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_badge.add_child(cloud_box)

	_account_badge_label = _make_label(GameSession.mode_label(), 13, C_GOLD)
	_account_badge_label.name = "AccountBadgeLabel"
	_account_badge_label.clip_text = true
	_account_badge_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_account_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_box.add_child(_account_badge_label)

	_cloud_status_label = _make_label(GameSession.cloud_status_text(), 13, C_TEXT_DIM)
	_cloud_status_label.name = "CloudStatusLabel"
	_cloud_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_box.add_child(_cloud_status_label)
	_refresh_cloud_ui()

	# --- 왼쪽 아래: 가상 조이스틱 (왼쪽 아래 사분면 아무 곳이나 터치) ---
	_joystick = VirtualJoystick.new()
	_joystick.name = "Joystick"
	_joystick.anchor_left = 0.0
	_joystick.anchor_right = 0.5
	_joystick.anchor_top = 0.5
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = 0.0
	_joystick.offset_top = 0.0
	_joystick.offset_right = 0.0
	_joystick.offset_bottom = -182.0
	# 조이스틱을 잡은 손가락과 다른 손가락이 조이스틱 영역 안을 탭하면 월드 탭으로 넘긴다.
	_joystick.secondary_tap.connect(handle_tap_screen)
	_hud_root.add_child(_joystick)

	# --- 하단 채팅 바 ---
	var chat_panel := PanelContainer.new()
	chat_panel.name = "ChatPanel"
	chat_panel.anchor_left = 0.0
	chat_panel.anchor_right = 1.0
	chat_panel.anchor_top = 1.0
	chat_panel.anchor_bottom = 1.0
	chat_panel.offset_left = 10.0
	chat_panel.offset_top = -174.0
	chat_panel.offset_right = -10.0
	chat_panel.offset_bottom = -8.0
	chat_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	chat_panel.add_theme_stylebox_override("panel", _stylebox(Color(0.05, 0.06, 0.13, 0.82), Color(0.5, 0.58, 0.8, 0.55), 2, 14, 10.0, 8.0))
	_hud_root.add_child(chat_panel)

	var chat_box := VBoxContainer.new()
	chat_box.add_theme_constant_override("separation", 6)
	chat_panel.add_child(chat_box)

	_chat_log = RichTextLabel.new()
	_chat_log.name = "ChatLog"
	_chat_log.bbcode_enabled = true
	_chat_log.custom_minimum_size = Vector2(0.0, 92.0)
	_chat_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_log.scroll_active = false
	_chat_log.selection_enabled = false
	_chat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_log.add_theme_font_size_override("normal_font_size", 16)
	_chat_log.add_theme_color_override("default_color", Color(0.9, 0.94, 1.0, 1.0))
	chat_box.add_child(_chat_log)

	var chat_row := HBoxContainer.new()
	chat_row.add_theme_constant_override("separation", 8)
	chat_box.add_child(chat_row)

	_chat_edit = LineEdit.new()
	_chat_edit.name = "ChatEdit"
	_chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_edit.custom_minimum_size = Vector2(0.0, 52.0)
	_chat_edit.max_length = 60
	_chat_edit.placeholder_text = _chat_placeholder_text()
	_chat_edit.add_theme_font_size_override("font_size", 20)
	_chat_edit.add_theme_color_override("font_color", C_TEXT)
	_chat_edit.add_theme_color_override("font_placeholder_color", Color(0.6, 0.66, 0.8, 0.75))
	_chat_edit.add_theme_color_override("caret_color", C_GOLD)
	_chat_edit.add_theme_stylebox_override("normal", _stylebox(Color(0.1, 0.12, 0.24, 1.0), Color(0.5, 0.58, 0.8, 0.85), 2, 10, 12.0, 6.0))
	_chat_edit.add_theme_stylebox_override("focus", _stylebox(Color(0.1, 0.12, 0.24, 1.0), Color(0.96, 0.79, 0.34, 1.0), 2, 10, 12.0, 6.0))
	_chat_edit.text_submitted.connect(_on_chat_submitted)
	chat_row.add_child(_chat_edit)

	_chat_send_button = _make_dark_button("ChatSendButton", "전송", 22, Vector2(104.0, 52.0))
	_chat_send_button.pressed.connect(_on_chat_send_pressed)
	_enable_touch_fallback(_chat_send_button, _on_chat_send_pressed)
	chat_row.add_child(_chat_send_button)

	_build_action_pad()

	_build_menu_modal()
	_build_npc_dialog()
	_build_player_menu()
	_build_player_info_modal()
	_build_trade_modal()
	_build_field_map_modal()
	# 메뉴 버튼은 가장 마지막에 올려(z_index 200) 메뉴 모달이 열려 있어도 다시 눌러 닫을 수 있다.
	_build_menu_button()


## 상단 오른쪽의 유일한 메뉴 버튼(☰ 메뉴) — 탭형 메뉴 모달을 열고, 열려 있으면 다시 눌러 닫는다.
func _build_menu_button() -> void:
	_menu_button = _make_action_button("MenuButton", "☰ 메뉴", Vector2(150.0, 56.0), 21)
	_menu_button.anchor_left = 1.0
	_menu_button.anchor_right = 1.0
	_menu_button.anchor_top = 0.0
	_menu_button.anchor_bottom = 0.0
	_menu_button.offset_left = -162.0
	_menu_button.offset_top = 100.0
	_menu_button.offset_right = -12.0
	_menu_button.offset_bottom = 156.0
	_menu_button.tooltip_text = "가방 · 스탯 · 스킬 · 도감 · 안내·설정"
	_menu_button.z_index = 200
	_menu_button.pressed.connect(_on_menu_pressed)
	_enable_touch_fallback(_menu_button, _on_menu_pressed)
	_hud_root.add_child(_menu_button)


# ---------------------------------------------------------------------------
# 우측 액션 패드 — 오른손 엄지용 [대화하기] · [타겟]
# ---------------------------------------------------------------------------
## 오른손 엄지용 액션 버튼 하나 — 원형/캡슐형 스타일을 공유한다.
## 마을의 [대화하기], 앞으로 사냥터의 [공격] · 스킬 버튼도 이 헬퍼로 같은 패드에 얹는다.
func _make_action_button(node_name: String, text: String, size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = size
	button.size = size
	button.focus_mode = Control.FOCUS_NONE
	var radius: int = int(minf(size.x, size.y) * 0.5)
	var base := Color(0.14, 0.19, 0.36, 0.94)
	var border := Color(0.96, 0.79, 0.34, 0.95)
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 4, radius, 6.0, 6.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.14), border.lightened(0.16), 4, radius, 6.0, 6.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.14), Color(1.0, 0.9, 0.56, 1.0), 5, radius, 6.0, 6.0))
	button.add_theme_stylebox_override("disabled", _stylebox(base.darkened(0.45), border.darkened(0.45), 4, radius, 6.0, 6.0))
	var focus := _stylebox(Color(0, 0, 0, 0), Color(1.0, 0.9, 0.56, 1.0), 4, radius, 6.0, 6.0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", C_TEXT)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.96, 0.82, 1))
	button.add_theme_color_override("font_focus_color", C_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.6, 0.7, 0.6))
	return button


func _build_action_pad() -> void:
	# 왼쪽 아래 조이스틱과 좌우 대칭인 오른쪽 아래 엄지 영역.
	# ActionPad 는 mouse_filter IGNORE 라서 버튼 밖 터치는 월드 클릭(액터 선택)으로 그대로 전달된다.
	_action_pad = Control.new()
	_action_pad.name = "ActionPad"
	_action_pad.anchor_left = 1.0
	_action_pad.anchor_right = 1.0
	_action_pad.anchor_top = 1.0
	_action_pad.anchor_bottom = 1.0
	_action_pad.offset_left = -218.0
	_action_pad.offset_top = -370.0
	_action_pad.offset_right = -16.0
	_action_pad.offset_bottom = -186.0
	_action_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_action_pad)

	_talk_button = _make_action_button("TalkButton", "💬\n대화하기", Vector2(140.0, 140.0), 23)
	_talk_button.position = Vector2(62.0, 44.0)
	_talk_button.tooltip_text = "가까운 NPC·다른 모험가에게 말 걸기 (자동 타겟팅)"
	_talk_button.pressed.connect(_on_talk_pressed)
	_enable_touch_fallback(_talk_button, _on_talk_pressed)
	_action_pad.add_child(_talk_button)

	_target_button = _make_action_button("TargetButton", "🎯 타겟", Vector2(104.0, 44.0), 17)
	_target_button.position = Vector2(98.0, 0.0)
	_target_button.tooltip_text = "가까운 순서대로 대상 전환"
	_target_button.pressed.connect(_on_target_pressed)
	_enable_touch_fallback(_target_button, _on_target_pressed)
	_action_pad.add_child(_target_button)

	_action_hint_label = _make_label("", 18, Color(1.0, 0.92, 0.66, 1.0))
	_action_hint_label.name = "ActionHintLabel"
	_action_hint_label.anchor_left = 1.0
	_action_hint_label.anchor_right = 1.0
	_action_hint_label.anchor_top = 1.0
	_action_hint_label.anchor_bottom = 1.0
	_action_hint_label.offset_left = -430.0
	_action_hint_label.offset_top = -416.0
	_action_hint_label.offset_right = -16.0
	_action_hint_label.offset_bottom = -378.0
	_action_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_action_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action_hint_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1, 0.95))
	_action_hint_label.add_theme_constant_override("outline_size", 6)
	_action_hint_label.visible = false
	_hud_root.add_child(_action_hint_label)


# ---------------------------------------------------------------------------
# HUD 갱신 · 채팅
# ---------------------------------------------------------------------------
func _format_gold(amount: int) -> String:
	var text: String = str(max(amount, 0))
	var out: String = ""
	while text.length() > 3:
		out = "," + text.substr(text.length() - 3) + out
		text = text.substr(0, text.length() - 3)
	return text + out


func _refresh_hud() -> void:
	var character: Dictionary = GameSession.active_character()
	if character.is_empty() or _player_name_label == null:
		return
	_player_name_label.text = GameSession.character_name(character)
	var class_id: String = str(character.get("class", ""))
	var class_name_text: String = ""
	if GameSession.CLASS_INFO.has(class_id):
		class_name_text = "[%s]" % str(GameSession.CLASS_INFO[class_id]["name"])
	_class_name_label.text = class_name_text
	_level_label.text = "Lv.%d" % int(character.get("level", 1))
	var max_hp: int = int(character.get("max_hp", 100))
	var hp: int = int(character.get("hp", max_hp))
	_hp_bar.max_value = float(max_hp)
	_hp_bar.value = float(hp)
	_hp_label.text = "%d/%d" % [hp, max_hp]
	var max_mana: int = int(character.get("max_mana", 50))
	var mana: int = int(character.get("mana", max_mana))
	_mp_bar.max_value = float(max_mana)
	_mp_bar.value = float(mana)
	_mp_label.text = "%d/%d" % [mana, max_mana]
	_gold_label.text = "🪙 %s G" % _format_gold(GameSession.active_gold())
	if _portrait != null:
		_portrait.set_character_data(character)
	_sync_player_equipment_visual(character)
	_refresh_cloud_ui()
	_refresh_badge_extra()
	_refresh_pk_status_ui()


## 플레이어 액터(Town · HuntingGround 월드 스프라이트)의 장비 외형을 현재 착용 장비와 맞춘다.
func _sync_player_equipment_visual(character: Dictionary) -> void:
	if _player == null or character.is_empty():
		return
	_player.set_equip_visual(GameSession.equipment_visual_summary(character), str(character.get("class", "")))


# ---------------------------------------------------------------------------
# PK 페널티 배지 — 빨간(카오) / 갈색(사망) 닉네임 상태 · 남은 시간 · EXP 감소율
# ---------------------------------------------------------------------------
## 캐릭터 배지 바로 아래 Y 위치 — 사냥터는 배지가 EXP 줄만큼 더 높아서 오버라이드한다.
func _pk_status_badge_top() -> float:
	return 172.0


func _build_pk_status_badge() -> void:
	if _hud_root == null:
		return
	_pk_status_panel = PanelContainer.new()
	_pk_status_panel.name = "PkStatusBadge"
	_pk_status_panel.position = Vector2(12.0, _pk_status_badge_top())
	_pk_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pk_status_panel.add_theme_stylebox_override("panel", _stylebox(Color(0.22, 0.04, 0.04, 0.94), Color(1.0, 0.3, 0.3, 0.95), 2, 12, 10.0, 4.0))
	_pk_status_panel.visible = false
	_hud_root.add_child(_pk_status_panel)
	_pk_status_label = _make_label("", 15, Color(1.0, 0.58, 0.54, 1.0))
	_pk_status_label.name = "PkStatusLabel"
	_pk_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pk_status_panel.add_child(_pk_status_label)
	_refresh_pk_status_ui()


func pk_status_badge() -> PanelContainer:
	return _pk_status_panel


func pk_status_label() -> Label:
	return _pk_status_label


## PK 페널티 배지 · 플레이어 닉네임 색을 현재 세이브 상태와 맞춘다. 매 프레임 남은 시간을 갱신한다.
func _refresh_pk_status_ui() -> void:
	var status: String = GameSession.active_pk_status()
	if _player != null and _player.is_player:
		_player.set_pk_status(status)
	if _pk_status_panel == null or _pk_status_label == null:
		return
	var text: String = GameSession.pk_status_text() if status != GameSession.PK_STATUS_NORMAL else ""
	if text == "":
		_pk_status_panel.visible = false
		_pk_status_label.text = ""
		return
	_pk_status_panel.visible = true
	_pk_status_label.text = text
	if status == GameSession.PK_STATUS_RED:
		_pk_status_panel.add_theme_stylebox_override("panel", _stylebox(Color(0.22, 0.04, 0.04, 0.94), Color(1.0, 0.3, 0.3, 0.95), 2, 12, 10.0, 4.0))
		_pk_status_label.add_theme_color_override("font_color", Color(1.0, 0.58, 0.54, 1.0))
	else:
		_pk_status_panel.add_theme_stylebox_override("panel", _stylebox(Color(0.18, 0.1, 0.04, 0.94), Color(0.72, 0.46, 0.22, 0.95), 2, 12, 10.0, 4.0))
		_pk_status_label.add_theme_color_override("font_color", Color(0.86, 0.62, 0.36, 1.0))


func _append_chat(line: String) -> void:
	_chat_history.append(line)
	while _chat_history.size() > 40:
		_chat_history.pop_front()
	_refresh_chat_log()


func _chat_markup_line(line: String) -> String:
	var text: String = line.replace("]", "[rb]").replace("[", "[lb]")
	for grade in GameSession.ITEM_GRADE_BBCODE.keys():
		var text_key: String = str(grade).to_upper()
		var open_tag: String = "{{%s}}" % text_key
		if text.find(open_tag) >= 0:
			text = text.replace(open_tag, "[color=#%s]" % str(GameSession.ITEM_GRADE_BBCODE[grade])).replace("{{/%s}}" % text_key, "[/color]")
	return text


func _refresh_chat_log() -> void:
	if _chat_log == null:
		return
	var start: int = maxi(0, _chat_history.size() - 5)
	var lines: Array = _chat_history.slice(start)
	var rendered: Array = []
	for line in lines:
		rendered.append(_chat_markup_line(str(line)))
	_chat_log.text = "\n".join(rendered)


func chat_history() -> Array:
	return _chat_history


func _on_chat_send_pressed() -> void:
	send_chat(_chat_edit.text)


func _on_chat_submitted(_text: String) -> void:
	send_chat(_chat_edit.text)


func send_chat(text: String) -> void:
	var message: String = text.strip_edges()
	if message == "":
		return
	var character: Dictionary = GameSession.active_character()
	var nickname: String = GameSession.character_name(character)
	_append_chat("[%s]: %s" % [nickname, message])
	_chat_edit.text = ""
	if _player != null:
		_player.say(message, 4.5)
	# 채팅을 보내면 프레즌스를 즉시 올리고(스로틀 무시), 실시간 채팅 브로드캐스트로 같은 맵의 실제 접속자에게 바로 전한다.
	_publish_presence(true)
	if _presence_logged_in():
		GameSession.cloud.realtime_broadcast_chat(str(GameSession.account_id), nickname, message)


func _on_back_pressed() -> void:
	_close_all_modals()
	_leave_presence()
	GameSession.sync_to_cloud()
	get_tree().call_deferred("change_scene_to_file", MAIN_SCENE)


## 안내·설정 탭의 [로그아웃] — 로그인 계정일 때만 자동 로그인을 지우고 타이틀로 돌아간다.
func _on_logout_pressed() -> void:
	if GameSession.is_guest():
		return
	_close_all_modals()
	GameSession.logout()
	get_tree().call_deferred("change_scene_to_file", TITLE_SCENE)


func _refresh_settings_tab() -> void:
	var guest: bool = GameSession.is_guest()
	if _logout_button != null:
		_logout_button.visible = not guest
	if _logout_note_label != null:
		_logout_note_label.visible = guest
		_logout_note_label.text = "게스트 모드 — 이 플레이는 저장되지 않습니다."


func _refresh_cloud_ui() -> void:
	if _account_badge_label != null:
		_account_badge_label.text = GameSession.mode_label()
	if _cloud_status_label != null:
		_cloud_status_label.text = GameSession.cloud_status_text()


func _on_cloud_status_changed(_status: String) -> void:
	_refresh_cloud_ui()


# ---------------------------------------------------------------------------
# 공용 모달 뼈대
# ---------------------------------------------------------------------------
func _create_overlay(node_name: String, panel_bg: Color, panel_border: Color, panel_width: float) -> Dictionary:
	var overlay := Control.new()
	overlay.name = node_name
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	_hud_root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.02, 0.03, 0.08, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(panel_width, 0.0)
	panel.add_theme_stylebox_override("panel", _stylebox(panel_bg, panel_border, 3, 18, 16.0, 14.0))
	center.add_child(panel)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	return {"overlay": overlay, "panel": panel, "content": content, "center": center}


func _make_header_row(content: VBoxContainer, title: String, title_color: Color, close_name: String, light: bool = false) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	var title_label := _make_label(title, 27, title_color)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_label)
	var close_button: Button
	if light:
		close_button = _make_light_button(close_name, "✕", 22, Vector2(48.0, 48.0))
		close_button.add_theme_color_override("font_color", Color(0.85, 0.25, 0.3, 1.0))
	else:
		close_button = _make_dark_button(close_name, "✕", 22, Vector2(48.0, 48.0))
	row.add_child(close_button)
	return {"row": row, "title": title_label, "close": close_button}


func _show_overlay(overlay: Control) -> void:
	_close_all_modals()
	_cancel_auto_approach()
	_hide_action_hint()
	_open_overlay = overlay
	overlay.visible = true
	_reset_scroll_touch()
	_apply_touch_scrolls(overlay)


func _close_all_modals() -> void:
	_reset_scroll_touch()
	for overlay in [_menu_modal, _npc_dialog, _player_menu, _player_info_modal, _trade_modal, _field_map_modal]:
		if overlay != null:
			overlay.visible = false
	_open_overlay = null
	_cancel_auto_approach()
	_bag_selected = {}
	if _bag_item_info_panel != null:
		_bag_item_info_panel.visible = false
	if _bag_info_overlay != null:
		_bag_info_overlay.visible = false
	_hide_skill_detail()
	if _bag_expand_notice_label != null:
		_bag_expand_notice_label.visible = false
	if _joystick != null:
		# 모달이 열리면 잡고 있던 손가락이 있어도 조이스틱을 완전히 놓은 상태로 되돌린다.
		_joystick.reset()


func active_overlay() -> Control:
	return _open_overlay


# ---------------------------------------------------------------------------
# 통합 메뉴 모달(☰ 메뉴) — 탭: 🎒 가방 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정
# ---------------------------------------------------------------------------
const MENU_TABS := [
	{"id": "stats", "rail": "스탯", "icon": "📊", "caption": "STATS", "title": "스탯"},
	{"id": "bag", "rail": "가방", "icon": "🎒", "caption": "INVENTORY", "title": "인벤토리"},
	{"id": "skills", "rail": "스킬", "icon": "⚔️", "caption": "SKILL", "title": "스킬"},
	{"id": "codex", "rail": "도감", "icon": "📖", "caption": "CODEX", "title": "도감"},
	{"id": "settings", "rail": "설정", "icon": "⚙️", "caption": "GUIDE", "title": "안내 · 설정"},
]


func _menu_tab_entry(tab_id: String) -> Dictionary:
	for entry in MENU_TABS:
		if str(entry["id"]) == tab_id:
			return entry
	return MENU_TABS[1]


func _build_menu_modal() -> void:
	var overlay := Control.new()
	overlay.name = "MenuModal"
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	_hud_root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_modal = overlay

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.06, 0.09, 0.18, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_menu_dim_gui_input)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := HBoxContainer.new()
	frame.name = "MenuFrame"
	frame.add_theme_constant_override("separation", 4)
	frame.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(frame)

	# --- 왼쪽 바깥 세로 아이콘 탭 (스탯 · 가방 · 스킬 · 도감 · 설정) ---
	_menu_tab_rail = VBoxContainer.new()
	_menu_tab_rail.name = "MenuTabRail"
	_menu_tab_rail.custom_minimum_size = Vector2(MENU_RAIL_WIDTH, 0.0)
	_menu_tab_rail.add_theme_constant_override("separation", 6)
	_menu_tab_rail.alignment = BoxContainer.ALIGNMENT_BEGIN
	_menu_tab_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_menu_tab_rail)
	_menu_tab_buttons.clear()
	for entry in MENU_TABS:
		var tab_id: String = str(entry["id"])
		var tab_button := Button.new()
		tab_button.name = "MenuTab_" + tab_id
		tab_button.text = "%s\n%s" % [str(entry["icon"]), str(entry["rail"])]
		tab_button.custom_minimum_size = Vector2(MENU_RAIL_WIDTH, 70.0)
		tab_button.focus_mode = Control.FOCUS_NONE
		tab_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab_button.add_theme_font_size_override("font_size", 11)
		tab_button.tooltip_text = str(entry["title"])
		tab_button.pressed.connect(_on_menu_tab_pressed.bind(tab_id))
		_enable_touch_fallback(tab_button, _on_menu_tab_pressed.bind(tab_id))
		_menu_tab_rail.add_child(tab_button)
		_menu_tab_buttons[tab_id] = tab_button

	# --- 메인 패널 (밝은 하늘색/연회색 프레임 + 상단 진한 네이비 헤더 바) ---
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(MENU_MAIN_PANEL_WIDTH, 0.0)
	panel.add_theme_stylebox_override("panel", _stylebox(C_UI_FRAME, C_UI_FRAME_BORDER, 3, 16, 6.0, 6.0))
	frame.add_child(panel)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 0)
	panel.add_child(content)

	_menu_header_bar = PanelContainer.new()
	_menu_header_bar.name = "MenuHeaderBar"
	_menu_header_bar.custom_minimum_size = Vector2(0.0, 58.0)
	var header_style: StyleBoxFlat = _stylebox(C_UI_NAVY, C_UI_NAVY_DARK, 2, 12, 10.0, 5.0)
	header_style.corner_radius_bottom_left = 0
	header_style.corner_radius_bottom_right = 0
	_menu_header_bar.add_theme_stylebox_override("panel", header_style)
	content.add_child(_menu_header_bar)

	var header_row := HBoxContainer.new()
	header_row.name = "MenuHeaderRow"
	header_row.add_theme_constant_override("separation", 6)
	_menu_header_bar.add_child(header_row)

	var left_spacer := Control.new()
	left_spacer.custom_minimum_size = Vector2(42.0, 1.0)
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(left_spacer)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", -2)
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(title_col)
	_menu_header_caption_label = _make_label("INVENTORY", 10, Color(0.72, 0.80, 0.95, 0.9))
	_menu_header_caption_label.name = "MenuHeaderCaption"
	_menu_header_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_col.add_child(_menu_header_caption_label)
	_menu_header_title_label = _make_label("인벤토리", 23, Color(1, 1, 1, 1))
	_menu_header_title_label.name = "MenuHeaderTitle"
	_menu_header_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_col.add_child(_menu_header_title_label)

	_menu_close_button = Button.new()
	_menu_close_button.name = "MenuCloseButton"
	_menu_close_button.text = "✕"
	_menu_close_button.custom_minimum_size = Vector2(42.0, 42.0)
	_menu_close_button.focus_mode = Control.FOCUS_NONE
	_menu_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_close_button.add_theme_font_size_override("font_size", 19)
	_menu_close_button.add_theme_color_override("font_color", Color(0.20, 0.28, 0.46, 1.0))
	_menu_close_button.add_theme_color_override("font_hover_color", Color(0.12, 0.18, 0.34, 1.0))
	_menu_close_button.add_theme_color_override("font_pressed_color", Color(0.12, 0.18, 0.34, 1.0))
	_menu_close_button.add_theme_stylebox_override("normal", _stylebox(Color(0.86, 0.93, 1.0, 1.0), Color(1, 1, 1, 0.95), 2, 21, 2.0, 2.0))
	_menu_close_button.add_theme_stylebox_override("hover", _stylebox(Color(0.94, 0.97, 1.0, 1.0), Color(1.0, 0.86, 0.45, 1.0), 2, 21, 2.0, 2.0))
	_menu_close_button.add_theme_stylebox_override("pressed", _stylebox(Color(0.74, 0.85, 0.99, 1.0), Color(1.0, 0.86, 0.45, 1.0), 3, 21, 2.0, 2.0))
	_menu_close_button.pressed.connect(_close_all_modals)
	_enable_touch_fallback(_menu_close_button, _close_all_modals)
	header_row.add_child(_menu_close_button)

	var tab_host := VBoxContainer.new()
	tab_host.name = "MenuTabHost"
	tab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_host.add_theme_constant_override("separation", 0)
	content.add_child(tab_host)

	_menu_tab_pages.clear()
	_bag_tab = _build_bag_tab(tab_host)
	_menu_tab_pages["bag"] = _bag_tab
	_stats_tab = _build_stats_tab(tab_host)
	_menu_tab_pages["stats"] = _stats_tab
	_codex_tab = _build_codex_tab(tab_host)
	_menu_tab_pages["codex"] = _codex_tab
	_skills_tab = _build_skills_tab(tab_host)
	_menu_tab_pages["skills"] = _skills_tab
	_settings_tab = _build_settings_tab(tab_host)
	_menu_tab_pages["settings"] = _settings_tab

	# 스킬 상세 툴팁 팝업 레이어 — 모달 프레임 위에 떠서 스킬 아이콘을 탭하면 반투명 카드로 뜬다.
	_build_skill_detail_layer(overlay)

	_select_menu_tab("bag")


func _on_menu_pressed() -> void:
	if _menu_modal != null and _menu_modal.visible:
		_close_all_modals()
		return
	open_menu_tab(_active_menu_tab)


func open_menu_tab(tab_id: String = "bag") -> void:
	if _menu_modal == null:
		return
	_show_overlay(_menu_modal)
	_select_menu_tab(tab_id)


func menu_active_tab() -> String:
	return _active_menu_tab


func _on_menu_tab_pressed(tab_id: String) -> void:
	_select_menu_tab(tab_id)


func _select_menu_tab(tab_id: String) -> void:
	if not _menu_tab_pages.has(tab_id):
		tab_id = "bag"
	_active_menu_tab = tab_id
	for key in _menu_tab_pages:
		var page: Control = _menu_tab_pages[key]
		if page != null:
			page.visible = str(key) == tab_id
	var entry: Dictionary = _menu_tab_entry(tab_id)
	if _menu_header_caption_label != null:
		_menu_header_caption_label.text = str(entry["caption"])
	if _menu_header_title_label != null:
		_menu_header_title_label.text = str(entry["title"])
	if tab_id != "skills":
		_hide_skill_detail()
	_style_menu_tabs()
	match tab_id:
		"bag":
			_refresh_bag_modal()
		"stats":
			_refresh_stats_modal()
		"codex":
			_refresh_codex_tab()
		"skills":
			_refresh_skills_tab()
		"settings":
			_refresh_settings_tab()
	if _menu_modal != null:
		_apply_touch_scrolls(_menu_modal)


func _style_menu_tabs() -> void:
	for key in _menu_tab_buttons:
		var button: Button = _menu_tab_buttons[key]
		if button == null:
			continue
		_style_menu_rail_button(button, str(key) == _active_menu_tab)


## 왼쪽 세로 아이콘 탭 버튼 — 활성 탭은 파랑 + 흰 테두리, 비활성은 연보라/하늘색.
func _style_menu_rail_button(button: Button, active: bool) -> void:
	var radius: int = 12
	var base: Color = C_UI_BLUE if active else C_UI_RAIL_IDLE
	var border: Color = Color(1.0, 1.0, 1.0, 0.98) if active else Color(0.90, 0.93, 0.99, 0.95)
	var text_col: Color = Color(1, 1, 1, 1.0) if active else Color(0.27, 0.34, 0.52, 1.0)
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 3 if active else 2, radius, 2.0, 4.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.12), border, 3 if active else 2, radius, 2.0, 4.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.10), border, 3, radius, 2.0, 4.0))
	button.add_theme_color_override("font_color", text_col)
	button.add_theme_color_override("font_hover_color", text_col)
	button.add_theme_color_override("font_pressed_color", text_col)
	button.add_theme_color_override("font_focus_color", text_col)


func _on_menu_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_close_all_modals()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_close_all_modals()


## v19 메뉴 탭 공통 페이지 — 밝은 하늘색/연회색 카드 (기존 dark_card 인자는 호환용으로 무시).
func _make_menu_page(page_name: String, _dark_card: bool = true) -> Array:
	var page := PanelContainer.new()
	page.name = page_name
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", _stylebox(C_UI_PAGE, C_UI_PAGE_BORDER, 2, 12, 6.0, 6.0))
	var body := VBoxContainer.new()
	body.name = page_name + "Content"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	page.add_child(body)
	return [page, body]


# ---------------------------------------------------------------------------
# 🎒 가방 탭 (〈아이모〉 스타일 9칸 장비 + 8×4 가방 + 아이템 정보 패널)
# ---------------------------------------------------------------------------
func _make_ui_card_style(pad: float = 8.0) -> StyleBoxFlat:
	return _stylebox(C_UI_CARD, C_UI_CARD_BORDER, 2, 12, pad, pad)


func _make_round_stylebox(bg: Color, border: Color, border_w: int = 3, radius: int = 30, shadow: bool = true) -> StyleBoxFlat:
	var box: StyleBoxFlat = _stylebox(bg, border, border_w, radius, 0.0, 0.0)
	if shadow:
		box.shadow_color = Color(0.25, 0.35, 0.55, 0.22)
		box.shadow_size = 3
		box.shadow_offset = Vector2(0.0, 2.0)
	return box


func _build_bag_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("BagTab", false)
	var page: PanelContainer = made[0]
	var content: VBoxContainer = made[1]
	parent.add_child(page)

	var split := HBoxContainer.new()
	split.name = "BagSplit"
	split.add_theme_constant_override("separation", 6)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(split)

	# ===================== 왼쪽 패널 — 장비 9칸 + 캐릭터 + 하단 3서브탭 =====================
	var left_panel := PanelContainer.new()
	left_panel.name = "BagLeftPanel"
	left_panel.custom_minimum_size = Vector2(MENU_SPLIT_LEFT_W, 0.0)
	left_panel.add_theme_stylebox_override("panel", _make_ui_card_style(6.0))
	split.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.name = "BagLeftContent"
	left_col.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_col)

	var equip_block := HBoxContainer.new()
	equip_block.name = "EquipBlock"
	equip_block.alignment = BoxContainer.ALIGNMENT_CENTER
	equip_block.add_theme_constant_override("separation", 3)
	left_col.add_child(equip_block)

	var equip_left := VBoxContainer.new()
	equip_left.name = "EquipLeft"
	equip_left.alignment = BoxContainer.ALIGNMENT_CENTER
	equip_left.add_theme_constant_override("separation", 4)
	equip_block.add_child(equip_left)

	var equip_center := VBoxContainer.new()
	equip_center.name = "EquipCenter"
	equip_center.alignment = BoxContainer.ALIGNMENT_CENTER
	equip_center.add_theme_constant_override("separation", 3)
	equip_block.add_child(equip_center)

	var equip_right := VBoxContainer.new()
	equip_right.name = "EquipRight"
	equip_right.alignment = BoxContainer.ALIGNMENT_CENTER
	equip_right.add_theme_constant_override("separation", 4)
	equip_block.add_child(equip_right)

	# 9칸 장비 — 왼쪽 3(투구·갑옷·장갑) · 오른쪽 3(목걸이·반지·신발) · 가운데 위 무기+보조·아래 벨트.
	# 가운데에는 현재 착용 장비·헤어·피부가 그대로 반영된 캐릭터 도트가 서 있다.
	var slot_size := Vector2(54.0, 56.0)
	_equip_slot_buttons.clear()
	_equip_slot_buttons.resize(GameSession.EQUIP_SLOTS.size())
	for i in [2, 3, 4]:
		var slot_button: Button = _make_equip_slot_button(i, slot_size)
		equip_left.add_child(slot_button)
		_equip_slot_buttons[i] = slot_button
	var center_top := HBoxContainer.new()
	center_top.name = "EquipCenterTop"
	center_top.alignment = BoxContainer.ALIGNMENT_CENTER
	center_top.add_theme_constant_override("separation", 4)
	equip_center.add_child(center_top)
	for i in [0, 1]:
		var slot_button: Button = _make_equip_slot_button(i, slot_size)
		center_top.add_child(slot_button)
		_equip_slot_buttons[i] = slot_button

	var portrait_frame := PanelContainer.new()
	portrait_frame.name = "BagPortraitFrame"
	portrait_frame.custom_minimum_size = Vector2(118.0, 118.0)
	portrait_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var portrait_style: StyleBoxFlat = _stylebox(Color(0.80, 0.88, 0.98, 1.0), Color(1, 1, 1, 0.98), 3, 14, 2.0, 2.0)
	portrait_style.shadow_color = Color(0.3, 0.42, 0.65, 0.22)
	portrait_style.shadow_size = 4
	portrait_frame.add_theme_stylebox_override("panel", portrait_style)
	equip_center.add_child(portrait_frame)

	_bag_portrait = CharacterPortrait.new()
	_bag_portrait.name = "BagPortrait"
	_bag_portrait.custom_minimum_size = Vector2(108.0, 108.0)
	_bag_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_frame.add_child(_bag_portrait)

	_bag_char_name_label = _make_label("", 11, C_UI_TEXT_DARK)
	_bag_char_name_label.name = "BagCharNameLabel"
	_bag_char_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	equip_center.add_child(_bag_char_name_label)

	for i in [6, 7, 5]:
		var slot_button: Button = _make_equip_slot_button(i, slot_size)
		equip_right.add_child(slot_button)
		_equip_slot_buttons[i] = slot_button
	var belt_button: Button = _make_equip_slot_button(8, slot_size)
	equip_center.add_child(belt_button)
	_equip_slot_buttons[8] = belt_button

	# --- 하단 3단 서브탭 [퀵슬롯 | 스탯정보 | 자동사용] ---
	var subtab_row := HBoxContainer.new()
	subtab_row.name = "BagSubTabRow"
	subtab_row.add_theme_constant_override("separation", 3)
	left_col.add_child(subtab_row)
	_bag_subtab_buttons.clear()
	for entry in [["quick", "퀵슬롯"], ["stats", "스탯정보"], ["auto", "자동사용"]]:
		var sub_id: String = str(entry[0])
		var sub_button := Button.new()
		sub_button.name = "BagSubTab_" + sub_id
		sub_button.text = str(entry[1])
		sub_button.custom_minimum_size = Vector2(0.0, 38.0)
		sub_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub_button.focus_mode = Control.FOCUS_NONE
		sub_button.add_theme_font_size_override("font_size", 14)
		sub_button.pressed.connect(_on_bag_subtab_pressed.bind(sub_id))
		_enable_touch_fallback(sub_button, _on_bag_subtab_pressed.bind(sub_id))
		subtab_row.add_child(sub_button)
		_bag_subtab_buttons[sub_id] = sub_button

	var subtab_host := PanelContainer.new()
	subtab_host.name = "BagSubTabHost"
	subtab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	subtab_host.custom_minimum_size = Vector2(0.0, 188.0)
	subtab_host.add_theme_stylebox_override("panel", _stylebox(Color(0.90, 0.94, 0.99, 1.0), C_UI_PAGE_BORDER, 2, 10, 6.0, 6.0))
	left_col.add_child(subtab_host)

	var subtab_pages_root := VBoxContainer.new()
	subtab_pages_root.name = "BagSubTabPages"
	subtab_pages_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtab_pages_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	subtab_pages_root.add_theme_constant_override("separation", 0)
	subtab_host.add_child(subtab_pages_root)

	_bag_subtab_pages.clear()
	_bag_subtab_pages["quick"] = _build_bag_subtab_quick(subtab_pages_root)
	_bag_subtab_pages["stats"] = _build_bag_subtab_stats(subtab_pages_root)
	_bag_subtab_pages["auto"] = _build_bag_subtab_auto(subtab_pages_root)

	# ===================== 오른쪽 패널 — 가방 정보 바 + 아이템 그리드 =====================
	var right_panel := PanelContainer.new()
	right_panel.name = "BagRightPanel"
	right_panel.custom_minimum_size = Vector2(MENU_SPLIT_RIGHT_W, 0.0)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_ui_card_style(8.0))
	split.add_child(right_panel)

	var right_col := VBoxContainer.new()
	right_col.name = "BagRightContent"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 5)
	right_panel.add_child(right_col)

	var info_bar := PanelContainer.new()
	info_bar.name = "BagInfoBar"
	info_bar.custom_minimum_size = Vector2(0.0, 34.0)
	info_bar.add_theme_stylebox_override("panel", _stylebox(Color(0.90, 0.94, 0.99, 1.0), C_UI_PAGE_BORDER, 2, 9, 8.0, 2.0))
	right_col.add_child(info_bar)
	var info_row := HBoxContainer.new()
	info_row.name = "BagInfoRow"
	info_row.add_theme_constant_override("separation", 8)
	info_bar.add_child(info_row)
	_bag_count_label = _make_label("가방 0/32", 15, C_UI_TEXT_DARK)
	_bag_count_label.name = "BagCountLabel"
	_bag_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(_bag_count_label)
	_bag_gold_label = _make_label("🪙 5,000 G", 15, Color(0.34, 0.26, 0.06, 1.0))
	_bag_gold_label.name = "BagGoldLabel"
	info_row.add_child(_bag_gold_label)
	_bag_gem_label = _make_label("💎 0", 15, Color(0.24, 0.32, 0.58, 1.0))
	_bag_gem_label.name = "BagGemLabel"
	_bag_gem_label.tooltip_text = "젬(캐시) — 캐시 상점 준비 중"
	info_row.add_child(_bag_gem_label)

	var bag_header := PanelContainer.new()
	bag_header.name = "BagHeaderBar"
	bag_header.custom_minimum_size = Vector2(0.0, 30.0)
	bag_header.add_theme_stylebox_override("panel", _stylebox(C_UI_NAVY, C_UI_NAVY_DARK, 2, 8, 8.0, 2.0))
	right_col.add_child(bag_header)
	var bag_header_label := _make_label("🎒 가방", 16, Color(1, 1, 1, 1))
	bag_header_label.name = "BagHeaderLabel"
	bag_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bag_header.add_child(bag_header_label)

	var scroll := ScrollContainer.new()
	scroll.name = "BagScroll"
	scroll.custom_minimum_size = Vector2(0.0, 430.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	right_col.add_child(scroll)

	# 〈아이모〉 스타일 정사각형 아이콘 격자 — 한 줄 5칸 · 32칸(확장 시 최대 64칸)이면 세로 스크롤.
	_bag_items_grid = GridContainer.new()
	_bag_items_grid.name = "BagItemsGrid"
	_bag_items_grid.columns = 5
	_bag_items_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bag_items_grid.add_theme_constant_override("h_separation", 2)
	_bag_items_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_bag_items_grid)
	_setup_touch_scroll(scroll)

	_bag_expand_button = _make_light_button("BagExpandButton", "🔒 +%d칸 확장 (최대 %d칸)" % [GameSession.BAG_EXPANSION_STEP, GameSession.MAX_BAG_CAPACITY], 13, Vector2(0.0, 30.0))
	_bag_expand_button.add_theme_color_override("font_color", Color(0.30, 0.37, 0.55, 1.0))
	_bag_expand_button.pressed.connect(_on_bag_expand_pressed)
	right_col.add_child(_bag_expand_button)

	_bag_expand_notice_label = _make_label("", 13, Color(0.55, 0.32, 0.06, 1.0))
	_bag_expand_notice_label.name = "BagExpandNoticeLabel"
	_bag_expand_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_expand_notice_label.visible = false
	right_col.add_child(_bag_expand_notice_label)

	# 아이템 정보 팝업(어두운 딤 + 가운데 카드) — 가방 페이지 위에 뜬다.
	_build_bag_item_info_panel(page)
	return page


## v19 — 원형 퀵슬롯 버튼 하나(스킬창 아크 · 인벤토리 퀵슬롯 서브탭 공용).
## 소모품 아이콘용 TextureRect("QuickIcon") + LV/수량 배지 Label("QuickBadge")를 품는다.
func _make_quick_slot_button(node_name: String, diameter: float, badge_font: int = 11) -> Button:
	var slot := Button.new()
	slot.name = node_name
	slot.text = ""
	slot.custom_minimum_size = Vector2(diameter, diameter)
	slot.size = Vector2(diameter, diameter)
	slot.focus_mode = Control.FOCUS_NONE
	slot.clip_contents = true
	slot.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var radius: int = int(diameter * 0.5)
	slot.add_theme_stylebox_override("normal", _make_round_stylebox(Color(0.95, 0.97, 1.0, 1.0), Color(1, 1, 1, 1.0), 3, radius))
	slot.add_theme_stylebox_override("hover", _make_round_stylebox(Color(0.98, 0.98, 1.0, 1.0), Color(0.95, 0.78, 0.30, 1.0), 3, radius))
	slot.add_theme_stylebox_override("pressed", _make_round_stylebox(Color(0.86, 0.91, 0.99, 1.0), Color(0.95, 0.72, 0.22, 1.0), 4, radius))
	var focus: StyleBoxFlat = _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, radius, 0.0, 0.0)
	focus.draw_center = false
	slot.add_theme_stylebox_override("focus", focus)
	slot.add_theme_color_override("font_color", Color(0.20, 0.28, 0.45, 1.0))
	slot.add_theme_color_override("font_hover_color", Color(0.20, 0.28, 0.45, 1.0))
	slot.add_theme_color_override("font_pressed_color", Color(0.20, 0.28, 0.45, 1.0))

	var icon := TextureRect.new()
	icon.name = "QuickIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.visible = false
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -diameter * 0.32
	icon.offset_right = diameter * 0.32
	icon.offset_top = -diameter * 0.37
	icon.offset_bottom = diameter * 0.27
	slot.add_child(icon)

	var badge := _make_label("", badge_font, Color(1, 1, 1, 1))
	badge.name = "QuickBadge"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_outline_color", Color(0.14, 0.19, 0.32, 1.0))
	badge.add_theme_constant_override("outline_size", 5)
	badge.anchor_left = 0.0
	badge.anchor_right = 1.0
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.offset_top = -diameter * 0.42
	badge.offset_bottom = -1.0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(badge)
	return slot


func _style_quick_slot_button(slot: Button, diameter: float, selected: bool, has_content: bool) -> void:
	var radius: int = int(diameter * 0.5)
	var base := Color(0.95, 0.97, 1.0, 1.0) if has_content else Color(0.86, 0.90, 0.97, 0.95)
	var border := Color(1, 1, 1, 1.0) if has_content else Color(0.74, 0.81, 0.94, 0.95)
	var border_w: int = 3
	if selected:
		base = Color(1.0, 0.97, 0.86, 1.0)
		border = Color(0.98, 0.72, 0.18, 1.0)
		border_w = 4
	slot.add_theme_stylebox_override("normal", _make_round_stylebox(base, border, border_w, radius))
	slot.add_theme_stylebox_override("hover", _make_round_stylebox(base.lightened(0.06), Color(0.98, 0.72, 0.18, 1.0), 4, radius))
	slot.add_theme_stylebox_override("pressed", _make_round_stylebox(base.darkened(0.06), Color(0.95, 0.66, 0.14, 1.0), 4, radius))
	slot.add_theme_stylebox_override("focus", _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, radius, 0.0, 0.0))


## 퀵슬롯 버튼에 슬롯 내용(스킬/소모품/빈 칸)을 그린다 — 소모품이 있으면 소모품 우선 표시.
func _style_quick_slot_for_entry(slot: Button, entry, selected: bool, diameter: float) -> void:
	var item_id: String = ""
	var skill_id: String = ""
	var tier: int = 1
	if typeof(entry) == TYPE_DICTIONARY:
		item_id = str((entry as Dictionary).get("item", ""))
		skill_id = str((entry as Dictionary).get("id", ""))
		tier = int((entry as Dictionary).get("tier", 1))
	var icon: TextureRect = slot.get_node_or_null("QuickIcon") as TextureRect
	var badge: Label = slot.get_node_or_null("QuickBadge") as Label
	var has_id: bool = skill_id != ""
	var has_item: bool = item_id != ""
	slot.set_meta("skill_id", skill_id)
	slot.set_meta("item_id", item_id)
	slot.set_meta("tier", tier)
	if has_item:
		var count: int = GameSession.inventory_item_count(item_id)
		if icon != null:
			icon.texture = ItemIcon.texture_for(item_id, 36)
			icon.visible = true
		slot.text = ""
		slot.add_theme_font_size_override("font_size", int(diameter * 0.36))
		if badge != null:
			badge.text = "x%d" % count
		var desc: String = "%s x%d — 터치하면 바로 사용" % [GameSession.item_name(item_id), count]
		if has_id:
			desc += " (스킬 %s %d단)" % [GameSession.skill_name(skill_id), tier]
		slot.tooltip_text = desc
	elif has_id:
		var def: Dictionary = GameSession.skill_def(skill_id)
		if icon != null:
			icon.texture = null
			icon.visible = false
		slot.text = str(def.get("icon", "✨"))
		slot.add_theme_font_size_override("font_size", int(diameter * 0.36))
		if badge != null:
			badge.text = "LV%d" % clampi(tier, 1, 4)
		slot.tooltip_text = "%s %d단 — %s" % [GameSession.skill_name(skill_id), tier, GameSession.skill_description(skill_id, tier)]
	else:
		if icon != null:
			icon.texture = null
			icon.visible = false
		slot.text = "🔒"
		slot.add_theme_font_size_override("font_size", int(diameter * 0.28))
		if badge != null:
			badge.text = ""
		slot.tooltip_text = "빈 퀵슬롯 — 오른쪽에서 스킬을 골라 [장착]"
	_style_quick_slot_button(slot, diameter, selected, has_id or has_item)


func _build_bag_subtab_quick(parent: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.name = "BagSubPage_quick"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 4)
	parent.add_child(page)
	var slots_row := HBoxContainer.new()
	slots_row.name = "BagQuickSlotRow"
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 4)
	page.add_child(slots_row)
	_bag_quick_slots.clear()
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var slot: Button = _make_quick_slot_button("BagQuickSlot_%d" % i, 52.0, 10)
		slot.pressed.connect(_on_bag_quick_slot_pressed.bind(i))
		_enable_touch_fallback(slot, _on_bag_quick_slot_pressed.bind(i))
		slots_row.add_child(slot)
		_bag_quick_slots.append(slot)
	var page_row := HBoxContainer.new()
	page_row.name = "BagQuickPageRow"
	page_row.alignment = BoxContainer.ALIGNMENT_CENTER
	page_row.add_theme_constant_override("separation", 5)
	page.add_child(page_row)
	_bag_quick_page_buttons.clear()
	for p in range(GameSession.SKILL_PAGE_COUNT):
		var page_button := Button.new()
		page_button.name = "BagQuickPageButton_%d" % p
		page_button.text = str(p + 1)
		page_button.custom_minimum_size = Vector2(52.0, 28.0)
		page_button.focus_mode = Control.FOCUS_NONE
		page_button.add_theme_font_size_override("font_size", 14)
		page_button.pressed.connect(_on_bag_quick_page_pressed.bind(p))
		_enable_touch_fallback(page_button, _on_bag_quick_page_pressed.bind(p))
		page_row.add_child(page_button)
		_bag_quick_page_buttons.append(page_button)
	return page


## 인벤토리 왼쪽 아래 [스탯정보] 서브탭 — 레벨 · HP/MP · 공격력 · 방어력 · 크리티컬 · 화염저항 · 6대 스탯.
func _build_bag_subtab_stats(parent: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.name = "BagSubPage_stats"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 2)
	parent.add_child(page)
	var scroll := ScrollContainer.new()
	scroll.name = "BagStatsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "BagStatsGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	scroll.add_child(grid)
	_bag_stat_line_labels.clear()
	var rows := [
		["Lv", "레벨", Color(0.20, 0.30, 0.55, 1.0)],
		["HP", "HP", Color(0.72, 0.20, 0.26, 1.0)],
		["MP", "MP", Color(0.20, 0.38, 0.78, 1.0)],
		["ATK", "공격력", Color(0.20, 0.30, 0.55, 1.0)],
		["DEF", "방어력", Color(0.20, 0.30, 0.55, 1.0)],
		["CRIT", "크리티컬", Color(0.62, 0.36, 0.06, 1.0)],
		["FireRes", "🔥 화염저항", Color(0.75, 0.36, 0.16, 1.0)],
	]
	for row_def in rows:
		var head := _make_label(str(row_def[1]), 12, Color(0.42, 0.50, 0.66, 1.0))
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(head)
		var value_label := _make_label("-", 12, row_def[2])
		value_label.name = "BagStatLine_" + str(row_def[0])
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value_label)
		_bag_stat_line_labels[str(row_def[0])] = value_label
	_bag_stats_label = _make_label("", 11, C_UI_TEXT_DARK)
	_bag_stats_label.name = "BagStatsLabel"
	_bag_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_bag_stats_label)
	_setup_touch_scroll(scroll)
	return page


## 인벤토리 왼쪽 아래 [자동사용] 서브탭 — 자동사냥의 스킬·물약 사용 규칙 안내.
func _build_bag_subtab_auto(parent: VBoxContainer) -> Control:
	var page := VBoxContainer.new()
	page.name = "BagSubPage_auto"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(page)
	var scroll := ScrollContainer.new()
	scroll.name = "BagAutoUseScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)
	var lines := [
		"🤖 자동사냥이 하는 것",
		"· 배워 둔 액티브 스킬을 각자 쿨타임마다 자동 발동",
		"· 패시브 스킬은 배우는 즉시 항상 자동 적용",
		"· 가장 가까운 몬스터를 찾아가 자동 공격 (라이벌은 공격하지 않음)",
		"",
		"🍷 물약(소모품)",
		"· 퀵슬롯에 끼운 물약은 터치할 때 바로 사용 (자동 사용 아님)",
		"· 자동사냥 중 자동으로 물약을 마시지는 않습니다 — 준비 중",
		"· 물약이 떨어지면 슬롯에서 자동으로 해제됩니다",
		"· 한 슬롯에 스킬과 물약이 같이 있으면 물약이 먼저 사용됩니다",
		"",
		"⚠️ HP가 25% 이하가 되면 자동사냥이 자동으로 멈춥니다.",
	]
	var body := _make_label("\n".join(lines), 11, C_UI_TEXT_DARK)
	body.name = "BagAutoUseBody"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("line_spacing", 1)
	scroll.add_child(body)
	_setup_touch_scroll(scroll)
	return page


func _on_bag_subtab_pressed(sub_id: String) -> void:
	_bag_subtab = sub_id
	_refresh_bag_subtabs()


func _on_bag_quick_page_pressed(page: int) -> void:
	_bag_quick_page = clampi(page, 0, GameSession.SKILL_PAGE_COUNT - 1)
	_refresh_bag_subtabs()


## 인벤토리 퀵슬롯을 탭하면 스킬창으로 넘어가 그 슬롯을 선택한 채 연다.
func _on_bag_quick_slot_pressed(slot_index: int) -> void:
	_skill_quick_page = clampi(slot_index / GameSession.SKILL_PAGE_SIZE, 0, GameSession.SKILL_PAGE_COUNT - 1)
	_skill_selected_slot = slot_index
	_select_menu_tab("skills")


func _style_bag_subtab_button(button: Button, active: bool) -> void:
	if button == null:
		return
	var base: Color = C_UI_NAVY if active else Color(0.97, 0.98, 1.0, 1.0)
	var border: Color = C_UI_NAVY_DARK if active else C_UI_PAGE_BORDER
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 2, 9, 4.0, 4.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.08), border, 2, 9, 4.0, 4.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.06), border, 2, 9, 4.0, 4.0))
	var col: Color = Color(1, 1, 1, 1.0) if active else Color(0.24, 0.32, 0.50, 1.0)
	button.add_theme_color_override("font_color", col)
	button.add_theme_color_override("font_hover_color", col)
	button.add_theme_color_override("font_pressed_color", col)


func _style_page_button(button: Button, active: bool, min_size: Vector2 = Vector2(48.0, 32.0)) -> void:
	if button == null:
		return
	button.custom_minimum_size = min_size
	var base: Color = C_UI_BLUE if active else Color(0.97, 0.98, 1.0, 1.0)
	var border: Color = Color(1, 1, 1, 1.0) if active else C_UI_PAGE_BORDER
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 2, 9, 4.0, 2.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.08), border, 2, 9, 4.0, 2.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.08), border, 2, 9, 4.0, 2.0))
	var col: Color = Color(1, 1, 1, 1.0) if active else Color(0.25, 0.33, 0.52, 1.0)
	button.add_theme_color_override("font_color", col)
	button.add_theme_color_override("font_hover_color", col)
	button.add_theme_color_override("font_pressed_color", col)


func _refresh_bag_subtabs() -> void:
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	for key in _bag_subtab_buttons:
		_style_bag_subtab_button(_bag_subtab_buttons[key], str(key) == _bag_subtab)
	for key in _bag_subtab_pages:
		var sub_page: Control = _bag_subtab_pages[key]
		if sub_page != null:
			sub_page.visible = str(key) == _bag_subtab
	var slots: Array = GameSession.character_skill_slots(character)
	for i in range(_bag_quick_slots.size()):
		var slot: Button = _bag_quick_slots[i]
		if slot == null:
			continue
		var on_page: bool = (i / GameSession.SKILL_PAGE_SIZE) == _bag_quick_page
		slot.visible = on_page
		if on_page:
			var entry = slots[i] if i < slots.size() else null
			_style_quick_slot_for_entry(slot, entry, false, 52.0)
	for p in range(_bag_quick_page_buttons.size()):
		_style_page_button(_bag_quick_page_buttons[p], p == _bag_quick_page, Vector2(52.0, 28.0))
	var class_id: String = str(character.get("class", "warrior"))
	var class_name_text: String = str(GameSession.CLASS_INFO.get(class_id, {}).get("name", ""))
	var max_hp: int = int(character.get("max_hp", 100))
	var hp: int = int(character.get("hp", max_hp))
	var max_mp: int = int(character.get("max_mana", 50))
	var mp: int = int(character.get("mana", max_mp))
	_set_bag_stat_line("Lv", "Lv.%d %s" % [int(character.get("level", 1)), class_name_text])
	_set_bag_stat_line("HP", "%d / %d" % [hp, max_hp])
	_set_bag_stat_line("MP", "%d / %d" % [mp, max_mp])
	_set_bag_stat_line("ATK", "%.1f" % GameSession.character_attack_power(character))
	_set_bag_stat_line("DEF", "%.1f" % GameSession.character_defense(character))
	_set_bag_stat_line("CRIT", "%.1f%%" % (_character_crit_chance(character) * 100.0))
	_set_bag_stat_line("FireRes", "%d" % GameSession.character_fire_resistance(character))
	if _bag_stats_label != null:
		_bag_stats_label.text = GameSession.stats_summary(character.get("stats", {}))


func _set_bag_stat_line(key: String, value: String) -> void:
	if _bag_stat_line_labels.has(key):
		var label: Label = _bag_stat_line_labels[key]
		if label != null:
			label.text = value


## v19 크리티컬 확률 — HuntingGround 와 같은 공식(기본 5% + LUK×0.4% + 급소 간파 보너스).
func _character_crit_chance(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	var luk: int = int(stats.get("luk", GameSession.BASE_STAT_VALUE))
	var chance: float = 0.05 + float(luk) * 0.004
	var weak_tier: int = GameSession.passive_skill_tier("weak_point", character)
	if weak_tier > 0:
		chance += SkillDataScript.value("weak_point", weak_tier, "crit_bonus_pct") / 100.0
	return clampf(chance, 0.0, 0.75)


func _build_bag_item_info_panel(page: Control) -> void:
	_bag_info_overlay = Control.new()
	_bag_info_overlay.name = "BagItemInfoOverlay"
	_bag_info_overlay.visible = false
	_bag_info_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_bag_info_overlay.z_index = 20
	page.add_child(_bag_info_overlay)
	_bag_info_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "BagInfoDim"
	dim.color = Color(0.05, 0.08, 0.16, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_bag_info_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_bag_info_dim_gui_input)

	var center := CenterContainer.new()
	center.name = "BagInfoCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_info_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bag_info_card_panel = PanelContainer.new()
	_bag_info_card_panel.name = "BagItemInfoPanel"
	_bag_item_info_panel = _bag_info_card_panel
	_bag_info_card_panel.visible = false
	_bag_info_card_panel.custom_minimum_size = Vector2(470.0, 0.0)
	_bag_info_card_panel.add_theme_stylebox_override("panel", _stylebox(C_UI_CARD, C_UI_PAGE_BORDER, 3, 14, 12.0, 10.0))
	center.add_child(_bag_info_card_panel)

	var info_box := VBoxContainer.new()
	info_box.name = "BagItemInfoContent"
	info_box.add_theme_constant_override("separation", 6)
	_bag_info_card_panel.add_child(info_box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	info_box.add_child(top_row)

	_bag_info_icon_frame = PanelContainer.new()
	_bag_info_icon_frame.name = "BagInfoIconFrame"
	_bag_info_icon_frame.custom_minimum_size = Vector2(84.0, 84.0)
	_bag_info_icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bag_info_icon_frame.add_theme_stylebox_override("panel", _stylebox(Color(0.94, 0.96, 1.0, 1.0), Color(0.56, 0.64, 0.82, 1.0), 3, 12, 4.0, 4.0))
	top_row.add_child(_bag_info_icon_frame)

	_bag_info_icon = TextureRect.new()
	_bag_info_icon.name = "BagInfoIcon"
	_bag_info_icon.custom_minimum_size = Vector2(72.0, 72.0)
	_bag_info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bag_info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bag_info_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bag_info_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_info_icon_frame.add_child(_bag_info_icon)

	var text_col := VBoxContainer.new()
	text_col.name = "BagInfoTextCol"
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	top_row.add_child(text_col)

	_bag_info_name_label = _make_label("", 23, C_LIGHT_TEXT)
	_bag_info_name_label.name = "BagInfoNameLabel"
	_bag_info_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_col.add_child(_bag_info_name_label)

	_bag_info_tier_label = _make_label("", 15, Color(0.18, 0.28, 0.5, 1.0))
	_bag_info_tier_label.name = "BagInfoTierLabel"
	text_col.add_child(_bag_info_tier_label)

	_bag_info_type_label = _make_label("", 15, C_LIGHT_TEXT_DIM)
	_bag_info_type_label.name = "BagInfoTypeLabel"
	text_col.add_child(_bag_info_type_label)

	_bag_info_req_label = _make_label("", 15, Color(0.18, 0.28, 0.5, 1.0))
	_bag_info_req_label.name = "BagInfoReqLabel"
	text_col.add_child(_bag_info_req_label)

	_bag_info_stats_label = _make_label("", 18, Color(0.1, 0.3, 0.55, 1.0))
	_bag_info_stats_label.name = "BagInfoStatsLabel"
	_bag_info_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_col.add_child(_bag_info_stats_label)

	_bag_info_qty_label = _make_label("", 15, C_LIGHT_TEXT)
	_bag_info_qty_label.name = "BagInfoQtyLabel"
	text_col.add_child(_bag_info_qty_label)

	_bag_info_desc_label = _make_label("", 14, C_LIGHT_TEXT_DIM)
	_bag_info_desc_label.name = "BagInfoDescLabel"
	_bag_info_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(_bag_info_desc_label)

	_bag_info_status_label = _make_label("", 14, Color(0.75, 0.2, 0.25, 1.0))
	_bag_info_status_label.name = "BagInfoStatusLabel"
	_bag_info_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(_bag_info_status_label)

	var action_row := HBoxContainer.new()
	action_row.name = "BagInfoActionRow"
	action_row.add_theme_constant_override("separation", 8)
	info_box.add_child(action_row)

	_bag_info_action_button = _make_light_button("BagInfoActionButton", "사용하기", 20, Vector2(0.0, 50.0))
	_bag_info_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_info_action_button.add_theme_stylebox_override("normal", _stylebox(Color(0.97, 0.84, 0.4, 1.0), Color(0.72, 0.54, 0.12, 1.0), 2, 12, 10.0, 6.0))
	_bag_info_action_button.pressed.connect(_on_bag_info_action_pressed)
	action_row.add_child(_bag_info_action_button)

	# v18 — 소모품을 스킬 슬롯에 장착하는 버튼(가방 정보창에서 1~8번 슬롯 선택)
	_bag_info_slot_button = _make_light_button("BagInfoSlotButton", "슬롯 장착", 18, Vector2(150.0, 50.0))
	_bag_info_slot_button.visible = false
	_bag_info_slot_button.pressed.connect(_on_bag_info_slot_assign_pressed)
	action_row.add_child(_bag_info_slot_button)

	_bag_info_close_button = _make_light_button("BagInfoCloseButton", "닫기", 20, Vector2(130.0, 50.0))
	_bag_info_close_button.pressed.connect(_close_bag_item_info)
	action_row.add_child(_bag_info_close_button)

	_bag_slot_picker = GridContainer.new()
	_bag_slot_picker.name = "BagSlotPicker"
	_bag_slot_picker.columns = 2
	_bag_slot_picker.visible = false
	_bag_slot_picker.add_theme_constant_override("h_separation", 6)
	_bag_slot_picker.add_theme_constant_override("v_separation", 6)
	info_box.add_child(_bag_slot_picker)
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var pick_button: Button = _make_light_button("BagSlotPick_%d" % i, "%d번 슬롯" % (i + 1), 14, Vector2(0.0, 38.0))
		pick_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_button.pressed.connect(_on_bag_slot_pick_pressed.bind(i))
		_bag_slot_picker.add_child(pick_button)


func _on_bag_info_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_close_bag_item_info()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_close_bag_item_info()


func _equip_slot_stylebox(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	# 위쪽에 아이콘 자리(28px)를 비워 두고, 슬롯 이름 · 장비 이름 글자는 아래 두 줄로 그린다.
	var box: StyleBoxFlat = _stylebox(bg, border, border_w, 10, 3.0, 2.0)
	box.content_margin_left = 3.0
	box.content_margin_right = 3.0
	box.content_margin_top = 27.0
	box.content_margin_bottom = 2.0
	return box


func _make_equip_slot_button(index: int, min_size: Vector2) -> Button:
	var slot_key: String = str(GameSession.EQUIP_SLOTS[index])
	var class_id: String = str(GameSession.active_character().get("class", "warrior"))
	var slot_label: String = GameSession.equip_slot_label(slot_key, class_id)
	var slot_button := Button.new()
	slot_button.name = "EquipSlot" + str(index)
	slot_button.text = "%s\n—" % slot_label
	slot_button.custom_minimum_size = min_size
	slot_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot_button.focus_mode = Control.FOCUS_NONE
	slot_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_button.clip_contents = true
	slot_button.set_meta("slot_key", slot_key)
	slot_button.add_theme_font_size_override("font_size", 10)
	slot_button.add_theme_color_override("font_color", C_UI_TEXT_DARK)
	slot_button.add_theme_color_override("font_hover_color", C_UI_TEXT_DARK)
	slot_button.add_theme_color_override("font_pressed_color", C_UI_TEXT_DARK)
	slot_button.add_theme_stylebox_override("normal", _equip_slot_stylebox(Color(0.93, 0.96, 1.0, 1.0), Color(0.70, 0.79, 0.93, 1.0), 2))
	slot_button.add_theme_stylebox_override("hover", _equip_slot_stylebox(Color(1.0, 0.98, 0.90, 1.0), Color(0.94, 0.72, 0.24, 1.0), 2))
	slot_button.add_theme_stylebox_override("pressed", _equip_slot_stylebox(Color(1.0, 0.94, 0.76, 1.0), Color(0.92, 0.66, 0.18, 1.0), 3))
	slot_button.add_theme_stylebox_override("disabled", _equip_slot_stylebox(Color(0.86, 0.89, 0.94, 1.0), Color(0.74, 0.78, 0.86, 1.0), 2))
	slot_button.add_theme_stylebox_override("focus", _equip_slot_stylebox(Color(0, 0, 0, 0), Color(0.92, 0.66, 0.18, 1.0), 3))

	var icon := TextureRect.new()
	icon.name = "EquipIcon_" + slot_key
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.0
	icon.anchor_bottom = 0.0
	icon.offset_left = -15.0
	icon.offset_right = 15.0
	icon.offset_top = 3.0
	icon.offset_bottom = 33.0
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.visible = false
	slot_button.add_child(icon)

	var enhance_label := _make_label("", 10, Color(0.82, 0.26, 0.12, 1.0))
	enhance_label.name = "EquipEnhance_" + slot_key
	enhance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	enhance_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.95))
	enhance_label.add_theme_constant_override("outline_size", 4)
	enhance_label.anchor_left = 1.0
	enhance_label.anchor_right = 1.0
	enhance_label.anchor_top = 0.0
	enhance_label.anchor_bottom = 0.0
	enhance_label.offset_left = -30.0
	enhance_label.offset_right = -2.0
	enhance_label.offset_top = 0.0
	enhance_label.offset_bottom = 15.0
	enhance_label.visible = false
	slot_button.add_child(enhance_label)

	slot_button.pressed.connect(_on_equip_slot_pressed.bind(slot_key))
	_enable_touch_fallback(slot_button, _on_equip_slot_pressed.bind(slot_key))
	return slot_button


func _on_bag_pressed() -> void:
	open_menu_tab("bag")


func _clear_container(container: Node) -> void:
	# 지금 누른 버튼이 시그널 처리 중일 수 있으므로 트리에서 즉시 떼어 내고(이름 충돌 방지) 프레임 끝에 해제한다.
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _style_bag_slot_button(slot: Button, tier_style: Dictionary, selected: bool) -> void:
	var bg: Color = tier_style["bg"]
	var border: Color = tier_style["border"]
	var radius: int = 8
	if selected:
		slot.add_theme_stylebox_override("normal", _stylebox(bg.lightened(0.35), Color(0.94, 0.64, 0.14, 1.0), 4, radius, 2.0, 2.0))
	else:
		slot.add_theme_stylebox_override("normal", _stylebox(bg, border, 2, radius, 2.0, 2.0))
	slot.add_theme_stylebox_override("hover", _stylebox(bg.lightened(0.12), Color(0.94, 0.72, 0.24, 1.0), 3, radius, 2.0, 2.0))
	slot.add_theme_stylebox_override("pressed", _stylebox(bg.darkened(0.08), Color(0.9, 0.62, 0.16, 1.0), 3, radius, 2.0, 2.0))
	var focus := _stylebox(Color(0, 0, 0, 0), Color(0.94, 0.64, 0.14, 1.0), 3, radius, 2.0, 2.0)
	focus.draw_center = false
	slot.add_theme_stylebox_override("focus", focus)


## 8×4 가방 칸 하나 — 도트 아이콘 + 이름 + (겹칠 수 있는 소모품만) 수량 배지.
func _make_bag_slot_button(item: Dictionary) -> Button:
	var uid: int = int(item.get("uid", 0))
	var item_id: String = str(item.get("id", ""))
	var count: int = int(item.get("count", 1))
	var info: Dictionary = GameSession.item_info(item_id)
	var tier: String = str(info.get("tier", "일반"))
	var tier_style: Dictionary = ItemIcon.tier_style(tier)
	var stackable: bool = GameSession.is_stackable(item_id)
	var enhancement: int = 0 if stackable else GameSession.item_enhance_level(item)
	var is_selected: bool = str(_bag_selected.get("source", "")) == "bag" and int(_bag_selected.get("uid", -1)) == uid

	var slot := Button.new()
	slot.name = "BagItemButton_%d" % uid
	slot.text = ""
	slot.custom_minimum_size = Vector2(BAG_SLOT_SIZE, BAG_SLOT_SIZE)
	slot.focus_mode = Control.FOCUS_NONE
	slot.clip_contents = true
	slot.set_meta("uid", uid)
	slot.set_meta("item_id", item_id)
	_style_bag_slot_button(slot, tier_style, is_selected)
	slot.pressed.connect(_on_bag_item_pressed.bind(uid))

	var content := Control.new()
	content.name = "SlotContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var icon := TextureRect.new()
	icon.name = "BagItemIcon_%d" % uid
	icon.texture = ItemIcon.texture_for(item_id, 42)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.0
	icon.anchor_bottom = 0.0
	icon.offset_left = -21.0
	icon.offset_right = 21.0
	icon.offset_top = 1.0
	icon.offset_bottom = 43.0
	content.add_child(icon)

	var name_label := _make_label(GameSession.item_short_name(item), 10, C_LIGHT_TEXT)
	if not stackable:
		name_label.add_theme_color_override("font_color", GameSession.item_grade_color(item_id, false))
	name_label.name = "BagItemName_%d" % uid
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.anchor_left = 0.0
	name_label.anchor_right = 1.0
	name_label.anchor_top = 1.0
	name_label.anchor_bottom = 1.0
	name_label.offset_left = 2.0
	name_label.offset_right = -2.0
	name_label.offset_top = -16.0
	name_label.offset_bottom = -1.0
	content.add_child(name_label)

	if stackable:
		# 소모품·스택형만 수량 배지(x5)를 표시한다. 장비는 낱개 보관이라 수량 배지를 붙이지 않는다.
		var count_label := _make_label("x%d" % count, 12, Color(1.0, 0.96, 0.8, 1.0))
		count_label.name = "BagItemCount_%d" % uid
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.add_theme_color_override("font_outline_color", Color(0.1, 0.12, 0.22, 1.0))
		count_label.add_theme_constant_override("outline_size", 6)
		count_label.anchor_left = 1.0
		count_label.anchor_right = 1.0
		count_label.anchor_top = 0.0
		count_label.anchor_bottom = 0.0
		count_label.offset_left = -34.0
		count_label.offset_right = -2.0
		count_label.offset_top = 0.0
		count_label.offset_bottom = 17.0
		content.add_child(count_label)
	elif enhancement > 0:
		# 강화 장비는 수량 대신 "+N" 강화 표시만 (x1 같은 수량 표시 없음).
		var enhance_label := _make_label("+%d" % enhancement, 11, Color(0.72, 0.42, 0.05, 1.0))
		enhance_label.name = "BagItemEnhance_%d" % uid
		enhance_label.add_theme_color_override("font_outline_color", Color(1.0, 0.98, 0.9, 0.95))
		enhance_label.add_theme_constant_override("outline_size", 5)
		enhance_label.anchor_left = 0.0
		enhance_label.anchor_right = 0.0
		enhance_label.anchor_top = 0.0
		enhance_label.anchor_bottom = 0.0
		enhance_label.offset_left = 2.0
		enhance_label.offset_right = 28.0
		enhance_label.offset_top = 0.0
		enhance_label.offset_bottom = 17.0
		content.add_child(enhance_label)
	return slot


func _make_bag_empty_slot() -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(BAG_SLOT_SIZE, BAG_SLOT_SIZE)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_theme_stylebox_override("panel", _stylebox(Color(0.88, 0.92, 0.97, 0.9), Color(0.68, 0.75, 0.87, 0.9), 2, 8, 0.0, 0.0))
	return slot


## 현재 해금된 마지막 칸 다음에 놓이는 캐시 가방 확장 자리 (+8칸 · 최대 64칸).
func _make_bag_expand_slot(_unlocked_capacity: int) -> Button:
	var button: Button = _make_light_button("BagExpandSlot", "🔒\n+%d칸 확장" % GameSession.BAG_EXPANSION_STEP, 10, Vector2(BAG_SLOT_SIZE, BAG_SLOT_SIZE))
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_color_override("font_color", Color(0.35, 0.4, 0.55, 1.0))
	button.add_theme_stylebox_override("normal", _stylebox(Color(0.82, 0.86, 0.93, 0.95), Color(0.55, 0.62, 0.78, 1.0), 2, 8, 2.0, 2.0))
	button.tooltip_text = "가방 확장 (+%d칸 · 최대 %d칸, 캐시 상점)" % [GameSession.BAG_EXPANSION_STEP, GameSession.MAX_BAG_CAPACITY]
	button.pressed.connect(_on_bag_expand_pressed)
	return button


func _on_bag_expand_pressed() -> void:
	_bag_selected = {}
	if _bag_expand_notice_label != null:
		_bag_expand_notice_label.text = GameSession.BAG_EXPANSION_NOTICE
		_bag_expand_notice_label.visible = true
	_append_chat("[시스템] %s" % GameSession.BAG_EXPANSION_NOTICE)
	# 이 버튼이 격자 안에서 누른 버튼 자체일 수 있으므로(격자 재구축 = 자기 제거) 프레임 끝에 갱신한다.
	_refresh_bag_modal.call_deferred()


func _refresh_bag_modal() -> void:
	if _bag_tab == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var class_id: String = str(character.get("class", "warrior"))
	var class_name_text: String = str(GameSession.CLASS_INFO.get(class_id, {}).get("name", ""))
	var equipment: Dictionary = GameSession.active_equipment()
	var selected_source: String = str(_bag_selected.get("source", ""))
	var selected_slot: String = str(_bag_selected.get("slot", ""))
	for i in range(_equip_slot_buttons.size()):
		var button: Button = _equip_slot_buttons[i]
		if button == null:
			continue
		var slot_key: String = str(button.get_meta("slot_key"))
		var slot_label: String = GameSession.equip_slot_label(slot_key, class_id)
		var item = equipment.get(slot_key)
		var equipped: bool = typeof(item) == TYPE_DICTIONARY and not item.is_empty()
		button.text = "%s\n%s" % [slot_label, GameSession.item_short_name(item) if equipped else "—"]
		var equip_icon: TextureRect = button.get_node_or_null("EquipIcon_" + slot_key) as TextureRect
		var enhance_label: Label = button.get_node_or_null("EquipEnhance_" + slot_key) as Label
		if equipped:
			var item_id: String = str(item.get("id", ""))
			var info: Dictionary = GameSession.item_info(item_id)
			var tier_style: Dictionary = ItemIcon.tier_style(str(info.get("tier", "일반")))
			var bg_color: Color = tier_style.get("bg", Color(0.93, 0.96, 1.0, 1.0))
			var border_color: Color = tier_style.get("border", Color(0.70, 0.79, 0.93, 1.0))
			var name_color: Color = GameSession.item_grade_color(item_id, false)
			button.add_theme_color_override("font_color", name_color)
			button.add_theme_color_override("font_hover_color", name_color)
			button.add_theme_color_override("font_pressed_color", name_color)
			if selected_source == "equip" and selected_slot == slot_key:
				button.add_theme_stylebox_override("normal", _equip_slot_stylebox(bg_color.lightened(0.22), Color(0.95, 0.68, 0.16, 1.0), 3))
			else:
				button.add_theme_stylebox_override("normal", _equip_slot_stylebox(bg_color, border_color, 2))
			button.tooltip_text = "%s · %s · %s · 요구 레벨 Lv.%d" % [GameSession.item_short_name(item), GameSession.item_grade_label(item_id), str(info.get("desc", "")), GameSession.item_required_level(item)]
			if equip_icon != null:
				equip_icon.texture = ItemIcon.texture_for(item_id, 30)
				equip_icon.visible = true
			var enhance: int = GameSession.item_enhance_level(item)
			if enhance_label != null:
				enhance_label.text = "+%d" % enhance if enhance > 0 else ""
				enhance_label.visible = enhance > 0
		else:
			button.add_theme_color_override("font_color", C_UI_TEXT_DIM)
			button.add_theme_color_override("font_hover_color", C_UI_TEXT_DIM)
			button.add_theme_color_override("font_pressed_color", C_UI_TEXT_DIM)
			button.add_theme_stylebox_override("normal", _equip_slot_stylebox(Color(0.93, 0.96, 1.0, 1.0), Color(0.70, 0.79, 0.93, 1.0), 2))
			button.tooltip_text = ""
			if equip_icon != null:
				equip_icon.texture = null
				equip_icon.visible = false
			if enhance_label != null:
				enhance_label.text = ""
				enhance_label.visible = false

	var inventory: Array = GameSession.active_inventory()
	var capacity: int = GameSession.active_bag_capacity()
	_clear_container(_bag_items_grid)
	_bag_expand_slot = null
	var occupied: int = 0
	for i in range(inventory.size()):
		var item = inventory[i]
		if typeof(item) != TYPE_DICTIONARY or item.is_empty():
			continue
		_bag_items_grid.add_child(_make_bag_slot_button(item))
		occupied += 1
	for i in range(occupied, capacity):
		var empty_slot: PanelContainer = _make_bag_empty_slot()
		empty_slot.name = "BagEmptySlot_%d" % i
		_bag_items_grid.add_child(empty_slot)
	if capacity < GameSession.MAX_BAG_CAPACITY:
		_bag_expand_slot = _make_bag_expand_slot(capacity)
		_bag_items_grid.add_child(_bag_expand_slot)
	if _bag_expand_button != null:
		_bag_expand_button.visible = capacity < GameSession.MAX_BAG_CAPACITY

	_bag_gold_label.text = "🪙 %s G" % _format_gold(GameSession.active_gold())
	_bag_count_label.text = "가방 %d/%d" % [inventory.size(), capacity]
	if _bag_gem_label != null:
		_bag_gem_label.text = "💎 0"
	if _bag_char_name_label != null:
		_bag_char_name_label.text = "%s · %s Lv.%d" % [GameSession.character_name(character), class_name_text, int(character.get("level", 1))]
	if _bag_portrait != null:
		_bag_portrait.set_character_data(character)
	_sync_player_equipment_visual(character)
	_refresh_bag_subtabs()
	_refresh_bag_item_info_panel()
	if _menu_modal != null:
		_apply_touch_scrolls(_menu_modal)


## 정보 패널에 표시할 현재 선택 아이템을 찾는다 (가방 아이템 uid 또는 착용 칸).
func _bag_selected_item() -> Dictionary:
	var source: String = str(_bag_selected.get("source", ""))
	if source == "bag":
		var uid: int = int(_bag_selected.get("uid", -1))
		var inventory: Array = GameSession.active_inventory()
		var index: int = GameSession.find_item_index(inventory, uid)
		if index < 0:
			return {}
		var item: Dictionary = inventory[index]
		var item_id: String = str(item.get("id", ""))
		return {"source": "bag", "item": item, "info": GameSession.item_info(item_id), "item_id": item_id, "uid": uid}
	if source == "equip":
		var slot_key: String = str(_bag_selected.get("slot", ""))
		var equipped = GameSession.active_equipment().get(slot_key)
		if typeof(equipped) != TYPE_DICTIONARY or equipped.is_empty():
			return {}
		var item_id: String = str(equipped.get("id", ""))
		return {"source": "equip", "item": equipped, "info": GameSession.item_info(item_id), "item_id": item_id, "slot": slot_key}
	return {}


func _refresh_bag_item_info_panel() -> void:
	if _bag_item_info_panel == null:
		return
	if _bag_slot_picker != null:
		_bag_slot_picker.visible = false
	var selected: Dictionary = _bag_selected_item()
	if selected.is_empty():
		_bag_selected = {}
		_bag_item_info_panel.visible = false
		if _bag_info_overlay != null:
			_bag_info_overlay.visible = false
		return
	var item: Dictionary = selected["item"]
	var info: Dictionary = selected["info"]
	var item_id: String = str(selected["item_id"])
	var source: String = str(selected["source"])
	var tier: String = str(info.get("tier", "일반"))
	var tier_style: Dictionary = ItemIcon.tier_style(tier)
	var stackable: bool = GameSession.is_stackable(item_id)
	var count: int = int(item.get("count", 1))
	var enhancement: int = 0 if stackable else GameSession.item_enhance_level(item)
	var character: Dictionary = GameSession.active_character()
	var is_equip: bool = GameSession.is_equipment_item(item_id)
	var is_skillbook: bool = GameSession.is_skillbook(item_id)
	var is_consumable: bool = str(info.get("slot", "")) == "consumable"

	_bag_info_icon.texture = ItemIcon.texture_for(item_id, 72)
	_bag_info_icon_frame.add_theme_stylebox_override("panel", _stylebox(tier_style["bg"], tier_style["border"], 3, 12, 4.0, 4.0))
	var display_name: String = GameSession.item_short_name(item)
	if stackable and count > 1:
		display_name = "%s x%d" % [display_name, count]
	_bag_info_name_label.text = display_name
	if is_equip:
		_bag_info_name_label.add_theme_color_override("font_color", GameSession.item_grade_color(item_id, false))
	else:
		_bag_info_name_label.add_theme_color_override("font_color", C_LIGHT_TEXT)
	_bag_info_tier_label.text = "등급 · %s" % (GameSession.item_grade_label(item_id) if is_equip else tier)
	_bag_info_tier_label.add_theme_color_override("font_color", tier_style["label"])
	_bag_info_type_label.text = "종류 · %s" % GameSession.item_slot_label_with_class(item_id)
	var level_now: int = int(character.get("level", 1))
	if is_skillbook:
		# v18 — 스킬북 정보에는 스킬 설명란(임시 수치 포함)과 사용 가능 레벨을 보여 준다.
		var skill_id: String = str(info.get("skill_id", ""))
		var skill_tier: int = int(info.get("skill_tier", 1))
		_bag_info_stats_label.text = GameSession.skill_description(skill_id, skill_tier)
		var req_level_book: int = GameSession.skillbook_required_level_for_item(item_id)
		_bag_info_req_label.text = "사용 가능 레벨: Lv.%d" % req_level_book
		_bag_info_req_label.visible = true
		if level_now < req_level_book:
			_bag_info_req_label.add_theme_color_override("font_color", Color(0.78, 0.12, 0.18, 1.0))
		else:
			_bag_info_req_label.add_theme_color_override("font_color", Color(0.18, 0.28, 0.5, 1.0))
	elif is_equip:
		_bag_info_stats_label.text = GameSession.item_stats_text(item)
		var req_level: int = GameSession.item_required_level(item)
		_bag_info_req_label.text = "요구 레벨: Lv.%d" % req_level
		_bag_info_req_label.visible = true
		if level_now < req_level:
			_bag_info_req_label.add_theme_color_override("font_color", Color(0.78, 0.12, 0.18, 1.0))
		else:
			_bag_info_req_label.add_theme_color_override("font_color", Color(0.18, 0.28, 0.5, 1.0))
	else:
		_bag_info_stats_label.text = GameSession.item_stats_text(item)
		_bag_info_req_label.text = ""
		_bag_info_req_label.visible = false
	if stackable:
		_bag_info_qty_label.text = "보유 수량: %d개" % count
		_bag_info_qty_label.visible = true
	elif enhancement > 0:
		_bag_info_qty_label.text = "강화 +%d (낱개 보관)" % enhancement
		_bag_info_qty_label.visible = true
	else:
		_bag_info_qty_label.text = ""
		_bag_info_qty_label.visible = false
	_bag_info_desc_label.text = str(info.get("flavor", ""))
	_bag_info_status_label.text = ""

	if source == "equip":
		_bag_info_action_button.text = "장착 해제"
		_bag_info_action_button.disabled = false
	elif is_skillbook:
		_bag_info_action_button.text = "사용하기"
		_bag_info_action_button.disabled = false
		var book_skill_id: String = str(info.get("skill_id", ""))
		var book_tier: int = int(info.get("skill_tier", 1))
		var learned_tier: int = GameSession.character_skill_tier(book_skill_id, character)
		var req_lv_book: int = GameSession.skillbook_required_level_for_item(item_id)
		if level_now < req_lv_book:
			_bag_info_status_label.text = "레벨이 부족합니다 — Lv.%d부터 사용할 수 있습니다." % req_lv_book
		elif learned_tier >= book_tier:
			_bag_info_status_label.text = "이미 %s %d단을 배웠습니다." % [GameSession.skill_name(book_skill_id), learned_tier]
		elif learned_tier > 0:
			_bag_info_status_label.text = "현재 %d단 — 사용하면 %d단으로 강화됩니다." % [learned_tier, book_tier]
	elif stackable:
		_bag_info_action_button.text = "사용하기"
		_bag_info_action_button.disabled = false
	else:
		_bag_info_action_button.text = "장착하기"
		var block_reason: String = GameSession.equip_block_reason(item_id, character)
		_bag_info_action_button.disabled = block_reason != ""
		if block_reason != "":
			_bag_info_status_label.text = block_reason
	if _bag_info_slot_button != null:
		_bag_info_slot_button.visible = is_consumable and source == "bag"
	_bag_item_info_panel.visible = true
	if _bag_info_overlay != null:
		_bag_info_overlay.visible = true


## v18 — 가방 정보창 [슬롯 장착] 토글: 1~8번 스킬 슬롯 중 어디에 끼울지 고른다(소모품 우선 사용).
func _on_bag_info_slot_assign_pressed() -> void:
	var selected: Dictionary = _bag_selected_item()
	if selected.is_empty() or _bag_slot_picker == null:
		return
	if _bag_slot_picker.visible:
		_bag_slot_picker.visible = false
		return
	_populate_bag_slot_picker(str(selected["item_id"]))
	_bag_slot_picker.visible = true


func _populate_bag_slot_picker(item_id: String) -> void:
	if _bag_slot_picker == null:
		return
	var slots: Array = GameSession.character_skill_slots()
	for i in range(_bag_slot_picker.get_child_count()):
		var button: Button = _bag_slot_picker.get_child(i) as Button
		if button == null:
			continue
		var entry = slots[i] if i < slots.size() else null
		var parts: Array = []
		if typeof(entry) == TYPE_DICTIONARY:
			if str((entry as Dictionary).get("id", "")) != "":
				var sid: String = str(entry["id"])
				parts.append("%s %s %d단" % [str(GameSession.skill_def(sid).get("icon", "")), GameSession.skill_name(sid), int(entry.get("tier", 1))])
			if str((entry as Dictionary).get("item", "")) != "":
				parts.append(GameSession.item_name(str(entry["item"])))
		var slot_desc: String = " · ".join(parts) if not parts.is_empty() else "빈 슬롯"
		button.text = "%d번 · %s" % [i + 1, slot_desc]
		button.set_meta("slot_index", i)
		button.tooltip_text = "%s을(를) %d번 슬롯에 장착" % [GameSession.item_name(item_id), i + 1]


func _on_bag_slot_pick_pressed(slot_index: int) -> void:
	var selected: Dictionary = _bag_selected_item()
	if selected.is_empty():
		return
	var item_id: String = str(selected["item_id"])
	var result: Dictionary = GameSession.assign_consumable_to_slot(slot_index, item_id)
	if bool(result.get("ok", false)):
		_append_chat("[시스템] %s을(를) %d번 스킬 슬롯에 장착했습니다 — 사냥터에서 그 슬롯을 터치하면 바로 사용합니다." % [str(result.get("name", item_id)), slot_index + 1])
		_refresh_hud()
		_refresh_bag_modal()
	else:
		_bag_info_status_label.text = str(result.get("error", "슬롯에 장착할 수 없습니다."))


func _close_bag_item_info() -> void:
	_bag_selected = {}
	if _bag_item_info_panel != null:
		_bag_item_info_panel.visible = false
	if _bag_info_overlay != null:
		_bag_info_overlay.visible = false
	_refresh_bag_modal()


func _on_bag_item_pressed(uid: int) -> void:
	var inventory: Array = GameSession.active_inventory()
	if GameSession.find_item_index(inventory, uid) < 0:
		return
	if _bag_expand_notice_label != null:
		_bag_expand_notice_label.visible = false
	# 아이템을 누르면 바로 장착/사용하지 않고 정보 패널을 먼저 보여 준다.
	_bag_selected = {"source": "bag", "uid": uid}
	_refresh_bag_item_info_panel()
	# 누른 슬롯 버튼은 격자 재구축 때 제거되므로 시그널 처리 중에는 직접 지우지 않고 다음 프레임에 갱신한다.
	_refresh_bag_modal.call_deferred()


func _on_equip_slot_pressed(slot_key: String) -> void:
	var equipment: Dictionary = GameSession.active_equipment()
	var item = equipment.get(slot_key)
	if typeof(item) != TYPE_DICTIONARY or item.is_empty():
		return
	if _bag_expand_notice_label != null:
		_bag_expand_notice_label.visible = false
	# 착용 중인 장비도 바로 해제하지 않고 정보 패널(+[장착 해제] 버튼)을 먼저 보여 준다.
	_bag_selected = {"source": "equip", "slot": slot_key}
	_refresh_bag_modal()


func _on_bag_info_action_pressed() -> void:
	var selected: Dictionary = _bag_selected_item()
	if selected.is_empty():
		_close_bag_item_info()
		return
	var item: Dictionary = selected["item"]
	var item_id: String = str(selected["item_id"])
	var source: String = str(selected["source"])
	var display_name: String = GameSession.item_display_name(item)
	if source == "equip":
		var slot_key: String = str(selected["slot"])
		if GameSession.unequip_slot(slot_key):
			_append_chat("[시스템] %s을(를) 가방에 넣었습니다." % display_name)
		_close_bag_item_info()
		return
	if GameSession.is_stackable(item_id):
		var uid: int = int(selected["uid"])
		var result: Dictionary = GameSession.use_item(uid)
		if bool(result.get("ok", false)):
			var restored_parts: Array = []
			if int(result.get("restored_hp", 0)) > 0:
				restored_parts.append("HP +%d" % int(result["restored_hp"]))
			if int(result.get("restored_mp", 0)) > 0:
				restored_parts.append("MP +%d" % int(result["restored_mp"]))
			var detail: String = " · ".join(restored_parts)
			var remaining: int = int(result.get("remaining", 0))
			var msg: String = "[시스템] %s을(를) 사용했습니다." % str(result.get("name", item_id))
			if bool(result.get("learned", false)) or bool(result.get("upgraded", false)):
				var learned_name: String = str(result.get("skill_name", result.get("name", "")))
				var learned_tier: int = int(result.get("tier", 1))
				if bool(result.get("upgraded", false)):
					msg = "[시스템] %s %d단을 습득했습니다! (스킬 강화)" % [learned_name, learned_tier]
				else:
					msg = "[시스템] %s 스킬을 배웠습니다! (%d번 슬롯 · %d단)" % [learned_name, int(result.get("slot", 0)) + 1, learned_tier]
			elif detail != "":
				msg += " (%s)" % detail
			if remaining > 0:
				msg += " 남은 수량 x%d" % remaining
			_append_chat(msg)
			_refresh_hud()
			if remaining <= 0:
				_bag_selected = {}
			_refresh_bag_modal()
		else:
			_bag_info_status_label.text = str(result.get("error", "사용할 수 없습니다."))
		return
	var equip_uid: int = int(selected["uid"])
	if GameSession.equip_item(equip_uid):
		_append_chat("[시스템] %s을(를) 장착했습니다." % display_name)
		_bag_selected = {}
		_refresh_bag_modal()
	else:
		var reason: String = GameSession.last_equip_error
		if reason == "":
			reason = "장착할 수 없습니다."
		_bag_info_status_label.text = reason
		_append_chat("[시스템] %s" % reason)


# ---------------------------------------------------------------------------
# 스탯 모달
# ---------------------------------------------------------------------------
func _build_stats_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("StatsTab", true)
	var page: PanelContainer = made[0]
	var content: VBoxContainer = made[1]
	parent.add_child(page)

	var title := _make_label("📊 캐릭터 스탯", 22, C_UI_NAVY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.name = "StatsScroll"
	scroll.custom_minimum_size = Vector2(0.0, 320.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)
	_setup_touch_scroll(scroll)

	var body := VBoxContainer.new()
	body.name = "StatsBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	_stats_header_label = _make_label("", 19, C_UI_TEXT_DARK)
	_stats_header_label.name = "StatsHeaderLabel"
	_stats_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_stats_header_label)

	var grid := GridContainer.new()
	grid.name = "StatsGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	_stat_value_labels.clear()
	for stat_key in GameSession.STAT_ORDER:
		var stat_info: Dictionary = GameSession.STAT_INFO[stat_key]
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 10)
		cell.custom_minimum_size = Vector2(250.0, 44.0)
		grid.add_child(cell)
		var label := _make_label("%s (%s)" % [str(stat_info["label"]), str(stat_info["short"])], 21, C_UI_TEXT_DARK)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(label)
		var value_label := _make_label("0", 25, C_UI_BLUE)
		value_label.name = "StatValue_" + stat_key
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(value_label)
		_stat_value_labels[stat_key] = value_label

	# 화염저항 — 장신구(반지·목걸이·벨트) 중심의 fire_res 합계 (법사 PK 대비)
	var fire_cell := HBoxContainer.new()
	fire_cell.name = "FireResCell"
	fire_cell.add_theme_constant_override("separation", 10)
	fire_cell.custom_minimum_size = Vector2(250.0, 44.0)
	grid.add_child(fire_cell)
	var fire_label := _make_label("🔥 화염저항 (법사 PK 감소)", 21, Color(0.78, 0.38, 0.14, 1.0))
	fire_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fire_cell.add_child(fire_label)
	_fire_res_value_label = _make_label("0", 25, C_UI_BLUE)
	_fire_res_value_label.name = "StatValue_fire_res"
	_fire_res_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fire_cell.add_child(_fire_res_value_label)

	var note := _make_label("기본 7/7/7/7/7/7 + 초기 보너스 10pt\n레벨업 시 최대 HP·MP가 해당 스탯 × 직업 배율을 중심값으로 ±1 (25%/50%/25%) 상승 · 소수점 누적 (스탯 · 공격력은 오르지 않음)\nHP 배율: 전사·노비스 1.3× · 궁수 1.0× · 법사 0.7× / MP 배율: 전사·노비스 0.7× · 궁수 1.0× · 법사 1.3× (예: 스탯 7 → 전사 HP 8.1/9.1/10.1 · 법사 MP 8.1/9.1/10.1)\n화염저항: 장신구(반지·목걸이·벨트)의 화염저항 합 — 법사 PK 피해를 화염저항%만큼 감소(최대 75%, 방어력 대신)\nLv.50 이후 누적 레벨 성장 시 스탯 포인트 획득 (준비 중)", 15, C_TEXT_DIM)
	note.add_theme_color_override("font_color", C_UI_TEXT_DIM)
	note.name = "StatsNoteLabel"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	_setup_touch_scroll(scroll)
	return page


func _on_stats_pressed() -> void:
	open_menu_tab("stats")


func _refresh_stats_modal() -> void:
	if _stats_tab == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var class_id: String = str(character.get("class", ""))
	var class_name_text: String = str(GameSession.CLASS_INFO.get(class_id, {}).get("name", ""))
	_stats_header_label.text = "%s · %s · Lv.%d" % [GameSession.character_name(character), class_name_text, int(character.get("level", 1))]
	var stats: Dictionary = character.get("stats", {})
	for stat_key in GameSession.STAT_ORDER:
		if _stat_value_labels.has(stat_key):
			_stat_value_labels[stat_key].text = str(int(stats.get(stat_key, 0)))
	if _fire_res_value_label != null:
		_fire_res_value_label.text = str(GameSession.character_fire_resistance(character))


# ---------------------------------------------------------------------------
# ⚔️ 스킬 탭 (v19 〈아이모〉 스타일) — 왼쪽 퀵슬롯 아크 · 오른쪽 스킬 목록(단계 칸) · 상세 팝업
# ---------------------------------------------------------------------------
func _build_skills_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("SkillsTab", false)
	var page: PanelContainer = made[0]
	var body: VBoxContainer = made[1]
	parent.add_child(page)

	var split := HBoxContainer.new()
	split.name = "SkillsSplit"
	split.add_theme_constant_override("separation", 6)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)

	# ===================== 왼쪽 패널 — 페이지 버튼 + 부채꼴 퀵슬롯 아크 =====================
	var left_panel := PanelContainer.new()
	left_panel.name = "SkillsQuickPanel"
	left_panel.custom_minimum_size = Vector2(MENU_SPLIT_LEFT_W, 0.0)
	left_panel.add_theme_stylebox_override("panel", _make_ui_card_style(6.0))
	split.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.name = "SkillsQuickContent"
	left_col.add_theme_constant_override("separation", 5)
	left_panel.add_child(left_col)

	var page_row := HBoxContainer.new()
	page_row.name = "SkillPageRow"
	page_row.alignment = BoxContainer.ALIGNMENT_CENTER
	page_row.add_theme_constant_override("separation", 5)
	left_col.add_child(page_row)
	_skill_quick_page_buttons.clear()
	for p in range(GameSession.SKILL_PAGE_COUNT):
		var page_button := Button.new()
		page_button.name = "SkillPageButton_%d" % p
		page_button.text = str(p + 1)
		page_button.custom_minimum_size = Vector2(54.0, 36.0)
		page_button.focus_mode = Control.FOCUS_NONE
		page_button.add_theme_font_size_override("font_size", 15)
		page_button.pressed.connect(_on_skill_page_pressed.bind(p))
		_enable_touch_fallback(page_button, _on_skill_page_pressed.bind(p))
		page_row.add_child(page_button)
		_skill_quick_page_buttons.append(page_button)

	var arc_script: Script = load("res://scripts/SkillArcView.gd")
	_skill_quick_arc = Control.new()
	if arc_script != null:
		_skill_quick_arc.set_script(arc_script)
	_skill_quick_arc.name = "SkillQuickArc"
	_skill_quick_arc.custom_minimum_size = SKILL_ARC_SIZE
	_skill_quick_arc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skill_quick_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(_skill_quick_arc)

	_skill_quick_slots.clear()
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var slot: Button = _make_quick_slot_button("SkillQuickSlot_%d" % i, SKILL_ARC_SLOT_SIZE, 11)
		slot.position = SKILL_ARC_SLOT_TOP_LEFT[i % GameSession.SKILL_PAGE_SIZE]
		slot.pressed.connect(_on_skill_quick_slot_pressed.bind(i))
		_enable_touch_fallback(slot, _on_skill_quick_slot_pressed.bind(i))
		_skill_quick_arc.add_child(slot)
		_skill_quick_slots.append(slot)

	var status_row := HBoxContainer.new()
	status_row.name = "SkillQuickStatusRow"
	status_row.add_theme_constant_override("separation", 5)
	left_col.add_child(status_row)
	_skill_quick_status_label = _make_label("슬롯을 탭해 선택", 12, C_UI_TEXT_DARK)
	_skill_quick_status_label.name = "SkillQuickStatusLabel"
	_skill_quick_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_quick_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_row.add_child(_skill_quick_status_label)
	_skill_clear_button = _make_light_button("SkillClearButton", "해제", 12, Vector2(48.0, 32.0))
	_skill_clear_button.visible = false
	_skill_clear_button.pressed.connect(_on_skill_clear_slot_pressed)
	_enable_touch_fallback(_skill_clear_button, _on_skill_clear_slot_pressed)
	status_row.add_child(_skill_clear_button)

	# ===================== 오른쪽 패널 — 진한 네이비 '스킬' 헤더 + 7스킬 원형 아이콘·단계 칸 =====================
	var right_panel := PanelContainer.new()
	right_panel.name = "SkillsListPanel"
	right_panel.custom_minimum_size = Vector2(MENU_SPLIT_RIGHT_W, 0.0)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _stylebox(C_UI_CARD, C_UI_CARD_BORDER, 2, 12, 0.0, 0.0))
	split.add_child(right_panel)

	var right_col := VBoxContainer.new()
	right_col.name = "SkillsListContent"
	right_col.add_theme_constant_override("separation", 0)
	right_panel.add_child(right_col)

	var list_header := PanelContainer.new()
	list_header.name = "SkillsListHeader"
	list_header.custom_minimum_size = Vector2(0.0, 42.0)
	var list_header_style: StyleBoxFlat = _stylebox(C_UI_NAVY, C_UI_NAVY_DARK, 2, 10, 8.0, 4.0)
	list_header_style.corner_radius_bottom_left = 0
	list_header_style.corner_radius_bottom_right = 0
	list_header.add_theme_stylebox_override("panel", list_header_style)
	right_col.add_child(list_header)
	var list_header_label := _make_label("스킬", 19, Color(1, 1, 1, 1))
	list_header_label.name = "SkillsListHeaderLabel"
	list_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	list_header.add_child(list_header_label)

	var list_margin := MarginContainer.new()
	list_margin.name = "SkillsListMargin"
	list_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_margin.add_theme_constant_override("margin_left", 6)
	list_margin.add_theme_constant_override("margin_right", 6)
	list_margin.add_theme_constant_override("margin_top", 6)
	list_margin.add_theme_constant_override("margin_bottom", 6)
	right_col.add_child(list_margin)

	var list_col := VBoxContainer.new()
	list_col.name = "SkillsListInner"
	list_col.add_theme_constant_override("separation", 4)
	list_margin.add_child(list_col)

	var scroll := ScrollContainer.new()
	scroll.name = "SkillsScroll"
	scroll.custom_minimum_size = Vector2(0.0, 258.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list_col.add_child(scroll)

	_skills_grid = GridContainer.new()
	_skills_grid.name = "SkillsGrid"
	_skills_grid.columns = 4
	_skills_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skills_grid.add_theme_constant_override("h_separation", 2)
	_skills_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_skills_grid)
	_setup_touch_scroll(scroll)

	var hint := _make_label("스킬북으로 습득 · 패시브는 슬롯 없이 자동 적용 · 수치는 임시값", 10, C_UI_TEXT_DIM)
	hint.name = "SkillsHintLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list_col.add_child(hint)
	return page


## v19 — 스킬 상세 툴팁 팝업 레이어(어두운 반투명 카드). 모달 프레임 위(overlay 직속)에 뜬다.
func _build_skill_detail_layer(overlay: Control) -> void:
	_skill_detail_layer = Control.new()
	_skill_detail_layer.name = "SkillDetailLayer"
	_skill_detail_layer.visible = false
	_skill_detail_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_skill_detail_layer.z_index = 30
	overlay.add_child(_skill_detail_layer)
	_skill_detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scrim := ColorRect.new()
	scrim.name = "SkillDetailScrim"
	scrim.color = Color(0.03, 0.05, 0.12, 0.42)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_skill_detail_layer.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(_on_skill_detail_scrim_gui_input)

	# 카드 위치 — 레퍼런스처럼 오른쪽 스킬 목록 쪽에 붙여 띄워 왼쪽 퀵슬롯 아크가 가리지 않게 한다.
	var anchor_margin := MarginContainer.new()
	anchor_margin.name = "SkillDetailAnchor"
	anchor_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_detail_layer.add_child(anchor_margin)
	anchor_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_margin.add_theme_constant_override("margin_left", 16)
	anchor_margin.add_theme_constant_override("margin_right", 18)
	var anchor_col := VBoxContainer.new()
	anchor_col.name = "SkillDetailAnchorCol"
	anchor_col.alignment = BoxContainer.ALIGNMENT_CENTER
	anchor_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_margin.add_child(anchor_col)

	_skill_detail_card = PanelContainer.new()
	_skill_detail_card.name = "SkillDetailCard"
	_skill_detail_card.custom_minimum_size = Vector2(338.0, 0.0)
	_skill_detail_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	_skill_detail_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_style: StyleBoxFlat = _stylebox(Color(0.13, 0.18, 0.31, 0.94), Color(0.58, 0.68, 0.88, 0.90), 2, 14, 14.0, 12.0)
	card_style.shadow_color = Color(0.0, 0.02, 0.08, 0.45)
	card_style.shadow_size = 10
	_skill_detail_card.add_theme_stylebox_override("panel", card_style)
	anchor_col.add_child(_skill_detail_card)

	var box := VBoxContainer.new()
	box.name = "SkillDetailBox"
	box.add_theme_constant_override("separation", 4)
	_skill_detail_card.add_child(box)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	box.add_child(title_row)
	_skill_detail_title = _make_label("스킬 0/4", 21, Color(1, 1, 1, 1))
	_skill_detail_title.name = "SkillDetailTitle"
	_skill_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_skill_detail_title)
	var close_button := Button.new()
	close_button.name = "SkillDetailCloseButton"
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(32.0, 32.0)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size", 14)
	close_button.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0, 1.0))
	close_button.add_theme_stylebox_override("normal", _stylebox(Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.35), 1, 16, 0.0, 0.0))
	close_button.add_theme_stylebox_override("hover", _stylebox(Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.55), 1, 16, 0.0, 0.0))
	close_button.add_theme_stylebox_override("pressed", _stylebox(Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.65), 2, 16, 0.0, 0.0))
	close_button.pressed.connect(_hide_skill_detail)
	_enable_touch_fallback(close_button, _hide_skill_detail)
	title_row.add_child(close_button)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	box.add_child(meta_row)
	_skill_detail_req_label = _make_label("요구 레벨 1", 14, Color(0.98, 0.84, 0.42, 1.0))
	_skill_detail_req_label.name = "SkillDetailReqLabel"
	meta_row.add_child(_skill_detail_req_label)
	_skill_detail_type_label = _make_label("액티브", 14, Color(0.48, 0.74, 1.0, 1.0))
	_skill_detail_type_label.name = "SkillDetailTypeLabel"
	meta_row.add_child(_skill_detail_type_label)

	_skill_detail_desc = _make_label("", 14, Color(0.94, 0.96, 1.0, 1.0))
	_skill_detail_desc.name = "SkillDetailDesc"
	_skill_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_skill_detail_desc)

	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.18)
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sep)

	_skill_detail_tier_labels.clear()
	for t in range(4):
		var tier_label := _make_label("", 13, Color(0.60, 0.66, 0.80, 1.0))
		tier_label.name = "SkillDetailTier_%d" % (t + 1)
		tier_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(tier_label)
		_skill_detail_tier_labels.append(tier_label)

	_skill_detail_equip_button = Button.new()
	_skill_detail_equip_button.name = "SkillDetailEquipButton"
	_skill_detail_equip_button.text = "장착"
	_skill_detail_equip_button.custom_minimum_size = Vector2(0.0, 44.0)
	_skill_detail_equip_button.focus_mode = Control.FOCUS_NONE
	_skill_detail_equip_button.add_theme_font_size_override("font_size", 19)
	_skill_detail_equip_button.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_skill_detail_equip_button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	_skill_detail_equip_button.add_theme_color_override("font_pressed_color", Color(0.95, 0.98, 1.0, 1))
	_skill_detail_equip_button.add_theme_stylebox_override("normal", _stylebox(C_UI_BLUE, Color(0.55, 0.78, 1.0, 0.95), 2, 10, 8.0, 6.0))
	_skill_detail_equip_button.add_theme_stylebox_override("hover", _stylebox(Color(0.32, 0.63, 0.96, 1.0), Color(0.75, 0.88, 1.0, 1.0), 2, 10, 8.0, 6.0))
	_skill_detail_equip_button.add_theme_stylebox_override("pressed", _stylebox(Color(0.18, 0.46, 0.80, 1.0), Color(0.85, 0.93, 1.0, 1.0), 3, 10, 8.0, 6.0))
	_skill_detail_equip_button.pressed.connect(_on_skill_detail_equip_pressed)
	_enable_touch_fallback(_skill_detail_equip_button, _on_skill_detail_equip_pressed)
	box.add_child(_skill_detail_equip_button)

	_skill_detail_passive_label = _make_label("패시브 (자동 적용)", 14, Color(0.55, 0.80, 1.0, 1.0))
	_skill_detail_passive_label.name = "SkillDetailPassiveLabel"
	_skill_detail_passive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_skill_detail_passive_label)

	_skill_detail_note_label = _make_label("", 13, Color(0.68, 0.74, 0.86, 1.0))
	_skill_detail_note_label.name = "SkillDetailNoteLabel"
	_skill_detail_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_detail_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_skill_detail_note_label)


func _on_skill_detail_scrim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_hide_skill_detail()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_hide_skill_detail()


func _hide_skill_detail() -> void:
	_skill_detail_selected_skill = ""
	if _skill_detail_layer != null:
		_skill_detail_layer.visible = false


func _style_skill_icon_button(button: Button, learned: bool, active_skill: bool, popup_selected: bool) -> void:
	var radius: int = 41
	var bg := Color(0.98, 0.99, 1.0, 1.0) if learned else Color(0.84, 0.87, 0.93, 1.0)
	var border := Color(1, 1, 1, 1.0) if learned else Color(0.70, 0.75, 0.85, 1.0)
	if learned:
		border = C_UI_PIP_ACTIVE if active_skill else C_UI_PIP_PASSIVE
	var border_w: int = 4 if popup_selected else 3
	button.add_theme_stylebox_override("normal", _make_round_stylebox(bg, border, border_w, radius))
	button.add_theme_stylebox_override("hover", _make_round_stylebox(bg.lightened(0.05), Color(0.98, 0.78, 0.3, 1.0), 4, radius))
	button.add_theme_stylebox_override("pressed", _make_round_stylebox(bg.darkened(0.05), Color(0.94, 0.68, 0.2, 1.0), 4, radius))
	var focus: StyleBoxFlat = _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, radius, 0.0, 0.0)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.modulate = Color(1, 1, 1, 1.0) if learned else Color(0.64, 0.68, 0.80, 0.92)


func _refresh_skills_tab() -> void:
	if _skills_grid == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var class_id: String = str(character.get("class", "warrior"))
	if _skill_quick_arc != null and _skill_quick_arc.has_method("set_weapon_kind"):
		var weapon_kind: String = "sword"
		if class_id == "ranger":
			weapon_kind = "bow"
		elif class_id == "mage":
			weapon_kind = "staff"
		_skill_quick_arc.set_weapon_kind(weapon_kind)
	for p in range(_skill_quick_page_buttons.size()):
		_style_page_button(_skill_quick_page_buttons[p], p == _skill_quick_page, Vector2(54.0, 36.0))
	if _skill_selected_slot >= 0 and (_skill_selected_slot / GameSession.SKILL_PAGE_SIZE) != _skill_quick_page:
		_skill_selected_slot = -1
	var slots: Array = GameSession.character_skill_slots(character)
	for i in range(_skill_quick_slots.size()):
		var slot: Button = _skill_quick_slots[i]
		if slot == null:
			continue
		var on_page: bool = (i / GameSession.SKILL_PAGE_SIZE) == _skill_quick_page
		slot.visible = on_page
		if on_page:
			slot.position = SKILL_ARC_SLOT_TOP_LEFT[i % GameSession.SKILL_PAGE_SIZE]
			var entry = slots[i] if i < slots.size() else null
			_style_quick_slot_for_entry(slot, entry, i == _skill_selected_slot, SKILL_ARC_SLOT_SIZE)
	# 선택한 슬롯 상태 표시
	if _skill_selected_slot >= 0 and _skill_selected_slot < slots.size():
		var selected_entry = slots[_skill_selected_slot]
		var parts: Array = []
		var has_entry: bool = typeof(selected_entry) == TYPE_DICTIONARY and not (selected_entry as Dictionary).is_empty()
		if has_entry:
			var sel_item: String = str((selected_entry as Dictionary).get("item", ""))
			var sel_skill: String = str((selected_entry as Dictionary).get("id", ""))
			if sel_item != "":
				parts.append("%s x%d" % [GameSession.item_name(sel_item), GameSession.inventory_item_count(sel_item)])
			if sel_skill != "":
				parts.append("%s %d단" % [GameSession.skill_name(sel_skill), int((selected_entry as Dictionary).get("tier", 1))])
		var desc_text: String = " · ".join(parts) if not parts.is_empty() else "비어 있음"
		_skill_quick_status_label.text = "%d번 슬롯 · %s" % [_skill_selected_slot + 1, desc_text]
		_skill_quick_status_label.add_theme_color_override("font_color", C_UI_TEXT_DARK if has_entry else C_UI_TEXT_DIM)
		if _skill_clear_button != null:
			_skill_clear_button.visible = has_entry
	else:
		_skill_quick_status_label.text = "슬롯을 탭해 선택 · 오른쪽 스킬을 눌러 장착"
		_skill_quick_status_label.add_theme_color_override("font_color", C_UI_TEXT_DIM)
		if _skill_clear_button != null:
			_skill_clear_button.visible = false
	# 오른쪽 — 직업 7스킬 원형 아이콘 + 단계 칸
	_clear_container(_skills_grid)
	_skill_icon_buttons.clear()
	_skill_pip_panels.clear()
	_skill_level_labels.clear()
	_skill_info_head_labels.clear()
	_skill_info_text_labels.clear()
	for skill_id in GameSession.skills_for_class(class_id):
		var def: Dictionary = GameSession.skill_def(skill_id)
		var learned_tier: int = GameSession.character_skill_tier(skill_id, character)
		var active_skill: bool = bool(def.get("active", false))
		var max_tier_value: int = SkillDataScript.max_tier(skill_id)
		var show_tier: int = learned_tier if learned_tier > 0 else 1
		var cell := VBoxContainer.new()
		cell.name = "SkillCell_" + skill_id
		cell.alignment = BoxContainer.ALIGNMENT_BEGIN
		cell.add_theme_constant_override("separation", 2)
		_skills_grid.add_child(cell)

		var icon_button := Button.new()
		icon_button.name = "SkillIcon_" + skill_id
		icon_button.text = str(def.get("icon", "✨"))
		icon_button.custom_minimum_size = Vector2(82.0, 82.0)
		icon_button.focus_mode = Control.FOCUS_NONE
		icon_button.clip_contents = true
		icon_button.add_theme_font_size_override("font_size", 34)
		icon_button.add_theme_color_override("font_color", Color(0.20, 0.28, 0.45, 1.0))
		icon_button.add_theme_color_override("font_hover_color", Color(0.20, 0.28, 0.45, 1.0))
		icon_button.add_theme_color_override("font_pressed_color", Color(0.20, 0.28, 0.45, 1.0))
		icon_button.tooltip_text = "Lv.%d %s — %s" % [int(def.get("level", 1)), str(def.get("name", skill_id)), SkillDataScript.type_label(skill_id)]
		_style_skill_icon_button(icon_button, learned_tier > 0, active_skill, _skill_detail_selected_skill == skill_id and _skill_detail_layer != null and _skill_detail_layer.visible)
		icon_button.pressed.connect(_on_skill_icon_pressed.bind(skill_id))
		_enable_touch_fallback(icon_button, _on_skill_icon_pressed.bind(skill_id))
		cell.add_child(icon_button)
		_skill_icon_buttons[skill_id] = icon_button

		var pips_row := HBoxContainer.new()
		pips_row.name = "SkillPips_" + skill_id
		pips_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pips_row.add_theme_constant_override("separation", 3)
		cell.add_child(pips_row)
		var pips: Array = []
		for t in range(max_tier_value):
			var pip := PanelContainer.new()
			pip.name = "SkillPip_%s_%d" % [skill_id, t + 1]
			pip.custom_minimum_size = Vector2(11.0, 11.0)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var filled: bool = (t < learned_tier)
			var pip_bg: Color = C_UI_PIP_OFF
			var pip_border: Color = Color(0.62, 0.67, 0.77, 1.0)
			if filled:
				pip_bg = C_UI_PIP_ACTIVE if active_skill else C_UI_PIP_PASSIVE
				pip_border = pip_bg.darkened(0.22)
			pip.add_theme_stylebox_override("panel", _stylebox(pip_bg, pip_border, 1, 2, 0.0, 0.0))
			pip.set_meta("filled", filled)
			pips_row.add_child(pip)
			pips.append(pip)
		_skill_pip_panels[skill_id] = pips

		var level_label := _make_label("Lv.%d" % int(def.get("level", 1)), 10, C_UI_TEXT_DIM)
		level_label.name = "SkillLevel_" + skill_id
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(level_label)
		_skill_level_labels[skill_id] = level_label

		# v18 호환 — 예전 스킬 카드의 머리글/설명 라벨 이름을 그대로 유지(숨김 메타 라벨).
		var state_text: String = ("습득 · %d단" % learned_tier) if learned_tier > 0 else "미습득"
		var head_label := _make_label("Lv.%d %s %s · %s · %s" % [int(def.get("level", 1)), str(def.get("icon", "")), str(def.get("name", skill_id)), SkillDataScript.type_label(skill_id), state_text], 10, C_UI_TEXT_DARK)
		head_label.name = "SkillInfoHead_" + skill_id
		head_label.visible = false
		cell.add_child(head_label)
		_skill_info_head_labels[skill_id] = head_label
		var desc_label := _make_label(GameSession.skill_description(skill_id, show_tier), 10, C_UI_TEXT_DARK)
		desc_label.name = "SkillInfoText_" + skill_id
		desc_label.visible = false
		cell.add_child(desc_label)
		_skill_info_text_labels[skill_id] = desc_label
	_hide_skill_detail()
	if _menu_modal != null:
		_apply_touch_scrolls(_menu_modal)


func _on_skill_page_pressed(page: int) -> void:
	var next_page: int = clampi(page, 0, GameSession.SKILL_PAGE_COUNT - 1)
	if next_page != _skill_quick_page:
		_skill_quick_page = next_page
		_skill_selected_slot = -1
	_refresh_skills_tab()


func _on_skill_quick_slot_pressed(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= GameSession.SKILL_SLOT_COUNT:
		return
	_skill_quick_page = clampi(slot_index / GameSession.SKILL_PAGE_SIZE, 0, GameSession.SKILL_PAGE_COUNT - 1)
	_skill_selected_slot = slot_index
	_refresh_skills_tab()


func _on_skill_clear_slot_pressed() -> void:
	if _skill_selected_slot < 0:
		return
	var result: Dictionary = GameSession.clear_quick_slot(_skill_selected_slot)
	if bool(result.get("ok", false)):
		var parts: Array = []
		if str(result.get("skill_name", "")) != "":
			parts.append(str(result["skill_name"]))
		if str(result.get("item_name", "")) != "":
			parts.append(str(result["item_name"]))
		var removed_text: String = " · ".join(parts) if not parts.is_empty() else "내용"
		_append_chat("[시스템] %d번 퀵슬롯에서 %s을(를) 해제했습니다. (배운 스킬은 유지됩니다)" % [_skill_selected_slot + 1, removed_text])
		_refresh_hud()
		_refresh_skills_tab()
	else:
		_skill_quick_status_label.text = str(result.get("error", "해제할 수 없습니다."))


## 상세 팝업 [장착]이 넣을 슬롯 — 선택한 슬롯이 있으면 그곳, 없으면 현재 페이지의 첫 빈 슬롯.
func _skill_equip_target_slot(skill_id: String) -> int:
	if _skill_selected_slot >= 0:
		return _skill_selected_slot
	var page_start: int = _skill_quick_page * GameSession.SKILL_PAGE_SIZE
	# 이미 이 페이지의 슬롯에 장착된 스킬이면 그 슬롯을 그대로 유지한다.
	for i in range(page_start, page_start + GameSession.SKILL_PAGE_SIZE):
		var own_skill: Dictionary = GameSession.character_slot_skill(i)
		if str(own_skill.get("id", "")) == skill_id:
			return i
	var potion_only: int = -1
	for i in range(page_start, page_start + GameSession.SKILL_PAGE_SIZE):
		var skill: Dictionary = GameSession.character_slot_skill(i)
		var item_id: String = GameSession.character_slot_item(i)
		if skill.is_empty() and item_id == "":
			return i
		if skill.is_empty() and potion_only < 0:
			potion_only = i
	return potion_only


func _on_skill_icon_pressed(skill_id: String) -> void:
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var def: Dictionary = GameSession.skill_def(skill_id)
	if def.is_empty():
		return
	_skill_detail_selected_skill = skill_id
	var learned_tier: int = GameSession.character_skill_tier(skill_id, character)
	var max_tier_value: int = SkillDataScript.max_tier(skill_id)
	var is_active: bool = bool(def.get("active", false))
	_skill_detail_title.text = "%s %d/%d" % [str(def.get("name", skill_id)), learned_tier, max_tier_value]
	_skill_detail_req_label.text = "요구 레벨 %d" % int(def.get("level", 1))
	_skill_detail_type_label.text = "액티브" if is_active else "패시브"
	_skill_detail_type_label.add_theme_color_override("font_color", Color(0.48, 0.74, 1.0, 1.0) if is_active else Color(0.58, 0.86, 0.64, 1.0))
	_skill_detail_desc.text = str(def.get("desc", ""))
	var romans := ["I", "II", "III", "IV"]
	for i in range(_skill_detail_tier_labels.size()):
		var tier_label: Label = _skill_detail_tier_labels[i]
		if i >= max_tier_value:
			tier_label.visible = false
			continue
		tier_label.visible = true
		var tier_no: int = i + 1
		var req_lv: int = SkillDataScript.required_level(skill_id, tier_no)
		tier_label.text = "%s. %s  (Lv.%d)" % [romans[i], SkillDataScript.description(skill_id, tier_no), req_lv]
		if learned_tier >= tier_no:
			tier_label.add_theme_color_override("font_color", Color(0.52, 0.92, 0.58, 1.0))
		else:
			tier_label.add_theme_color_override("font_color", Color(0.58, 0.64, 0.78, 1.0))
	if not is_active:
		_skill_detail_equip_button.visible = false
		_skill_detail_passive_label.visible = true
		_skill_detail_note_label.visible = false
	elif learned_tier <= 0:
		_skill_detail_equip_button.visible = false
		_skill_detail_passive_label.visible = false
		_skill_detail_note_label.visible = true
		_skill_detail_note_label.text = "미습득 — 스킬북으로 배우면 장착할 수 있습니다"
	else:
		_skill_detail_equip_button.visible = true
		_skill_detail_passive_label.visible = false
		_skill_detail_note_label.visible = true
		var target_slot: int = _skill_equip_target_slot(skill_id)
		if target_slot >= 0:
			var in_place: bool = str(GameSession.character_slot_skill(target_slot).get("id", "")) == skill_id
			if in_place:
				_skill_detail_note_label.text = "이미 %d번 슬롯에 장착되어 있습니다" % (target_slot + 1)
			else:
				var slot_note: String = "%d번 슬롯에 장착" % (target_slot + 1)
				if _skill_selected_slot < 0:
					slot_note += " (현재 %d페이지 빈 슬롯)" % (_skill_quick_page + 1)
				_skill_detail_note_label.text = slot_note
		else:
			_skill_detail_note_label.text = "%d페이지에 빈 슬롯이 없습니다 — 왼쪽에서 슬롯을 탭해 고르세요" % (_skill_quick_page + 1)
	# 팝업을 띄운 스킬 아이콘에 두꺼운 테두리로 표시
	for sid_key in _skill_icon_buttons:
		var button: Button = _skill_icon_buttons[sid_key]
		var sdef: Dictionary = GameSession.skill_def(str(sid_key))
		_style_skill_icon_button(button, GameSession.character_skill_tier(str(sid_key), character) > 0, bool(sdef.get("active", false)), str(sid_key) == skill_id)
	if _skill_detail_layer != null:
		_skill_detail_layer.visible = true


func _on_skill_detail_equip_pressed() -> void:
	if _skill_detail_selected_skill == "":
		return
	var skill_id: String = _skill_detail_selected_skill
	var target_slot: int = _skill_equip_target_slot(skill_id)
	if target_slot < 0:
		if _skill_detail_note_label != null:
			_skill_detail_note_label.text = "%d페이지에 빈 슬롯이 없습니다 — 왼쪽에서 슬롯을 탭해 고르세요" % (_skill_quick_page + 1)
		return
	if str(GameSession.character_slot_skill(target_slot).get("id", "")) == skill_id:
		if _skill_detail_note_label != null:
			_skill_detail_note_label.text = "이미 %d번 슬롯에 장착되어 있습니다" % (target_slot + 1)
		return
	var result: Dictionary = GameSession.assign_skill_to_slot(target_slot, skill_id)
	if not bool(result.get("ok", false)):
		if _skill_detail_note_label != null:
			_skill_detail_note_label.text = str(result.get("error", "장착할 수 없습니다."))
		return
	var tier: int = int(result.get("tier", 1))
	var msg: String = "[시스템] %s %d단을 %d번 퀵슬롯에 장착했습니다." % [str(result.get("skill_name", skill_id)), tier, target_slot + 1]
	var replaced: String = str(result.get("replaced", ""))
	if replaced != "":
		msg += " (기존 %s 교체)" % GameSession.skill_name(replaced)
	_append_chat(msg)
	_skill_selected_slot = target_slot
	_refresh_hud()
	_hide_skill_detail()
	_refresh_skills_tab()


func skills_tab() -> Control:
	return _skills_tab


func skill_quick_arc() -> Control:
	return _skill_quick_arc


func skill_quick_slot_button(index: int) -> Button:
	if index < 0 or index >= _skill_quick_slots.size():
		return null
	return _skill_quick_slots[index] as Button


func skill_quick_page() -> int:
	return _skill_quick_page


func skill_selected_slot() -> int:
	return _skill_selected_slot


func skill_icon_button(skill_id: String) -> Button:
	return _skill_icon_buttons.get(skill_id, null) as Button


func skill_pip_count(skill_id: String) -> int:
	if not _skill_pip_panels.has(skill_id):
		return 0
	return (_skill_pip_panels[skill_id] as Array).size()


func skill_pip_filled(skill_id: String, tier_index: int) -> bool:
	if not _skill_pip_panels.has(skill_id):
		return false
	var pips: Array = _skill_pip_panels[skill_id]
	if tier_index < 0 or tier_index >= pips.size():
		return false
	return bool((pips[tier_index] as Control).get_meta("filled", false))


func skill_detail_visible() -> bool:
	return _skill_detail_layer != null and _skill_detail_layer.visible


func skill_detail_layer() -> Control:
	return _skill_detail_layer


func skill_detail_title_label() -> Label:
	return _skill_detail_title


func skill_detail_equip_button() -> Button:
	return _skill_detail_equip_button


func skill_detail_tier_text(tier_index: int) -> String:
	if tier_index < 0 or tier_index >= _skill_detail_tier_labels.size():
		return ""
	return (_skill_detail_tier_labels[tier_index] as Label).text


func skill_detail_tier_visible(tier_index: int) -> bool:
	if tier_index < 0 or tier_index >= _skill_detail_tier_labels.size():
		return false
	return (_skill_detail_tier_labels[tier_index] as Label).visible


func skill_detail_passive_label() -> Label:
	return _skill_detail_passive_label


func skill_detail_note_label() -> Label:
	return _skill_detail_note_label


func skill_info_label(skill_id: String) -> Label:
	return _skill_info_text_labels.get(skill_id, null) as Label


func skill_info_head_label(skill_id: String) -> Label:
	return _skill_info_head_labels.get(skill_id, null) as Label


func skill_info_text(skill_id: String) -> String:
	var label: Label = skill_info_label(skill_id)
	return label.text if label != null else ""


# ---------------------------------------------------------------------------
# 📖 도감 탭 — 사냥터 추가 전까지 깔끔한 자리 표시
# ---------------------------------------------------------------------------
func _build_codex_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("CodexTab", false)
	var page: PanelContainer = made[0]
	var body: VBoxContainer = made[1]
	parent.add_child(page)

	var title := _make_label("📖 도감", 30, C_UI_NAVY)
	title.name = "CodexTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.name = "TownCodexScroll"
	scroll.custom_minimum_size = Vector2(0.0, 280.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	body.add_child(scroll)

	var list := VBoxContainer.new()
	list.name = "TownCodexList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var placeholder := _make_label("몬스터 · 아이템 도감 — 사냥터 추가 시 오픈!", 20, C_UI_TEXT_DARK)
	placeholder.name = "CodexPlaceholder"
	placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placeholder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(placeholder)

	var sub := _make_label("몬스터를 처치하고 아이템을 모으면 도감에 기록됩니다. (준비 중)", 16, C_UI_TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(sub)
	_setup_touch_scroll(scroll)
	return page


# ---------------------------------------------------------------------------
# ⚙️ 안내·설정 탭 — 마을 안내 + 캐릭터 선택창으로 + 로그아웃
# ---------------------------------------------------------------------------
func _build_settings_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("SettingsTab", false)
	var page: PanelContainer = made[0]
	var content: VBoxContainer = made[1]
	parent.add_child(page)

	var guide_title := _make_label("🗺️ 마을 안내", 22, C_UI_NAVY)
	content.add_child(guide_title)

	var scroll := ScrollContainer.new()
	scroll.name = "GuideScroll"
	scroll.custom_minimum_size = Vector2(0.0, 280.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)

	var body_lines := [
		"마을 광장 — KINGrpg 모험의 시작 마을",
		"",
		"🏪 잡화상인 (광장 북서쪽) — 물약 · 초보 장비 구매",
		"⚒ 대장장이 (광장 북동쪽) — 장비 강화 (준비 중)",
		"💰 거래소 관리인 (광장 동쪽) — 유저 거래소 (준비 중)",
		"🌀 사냥터 포탈 (북쪽 성문 앞) — 사냥터 지도에서 구역 선택 (슬라임 · 돼지 · 멧돼지 서식지 오픈)",
		"👥 다른 모험가를 터치 → 1:1 거래 신청 / 정보 보기",
		"",
		"🕹️ 왼쪽 아래를 드래그하면 이동합니다.",
		"💬 오른쪽 아래 [대화하기] — 가까운 NPC·모험가를 찾아 자동으로 다가가 대화합니다.",
		"🎯 [타겟] — 가까운 순서대로 대상을 바꿔 선택합니다. (터치로도 선택)",
		"💬 아래 채팅창에 입력하면 머리 위에 말풍선이 뜹니다.",
	]
	_guide_body_label = _make_label("\n".join(body_lines), 18, C_UI_TEXT_DARK)
	_guide_body_label.name = "GuideBody"
	_guide_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_body_label.add_theme_constant_override("line_spacing", 6)
	scroll.add_child(_guide_body_label)
	_setup_touch_scroll(scroll)

	_logout_note_label = _make_label("게스트 모드 — 이 플레이는 저장되지 않습니다.", 15, C_UI_TEXT_DIM)
	_logout_note_label.name = "LogoutNoteLabel"
	_logout_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_logout_note_label)

	_back_to_select_button = _make_dark_button("BackToSelectButton", "← 캐릭터 선택창으로", 21, Vector2(0.0, 54.0))
	_back_to_select_button.pressed.connect(_on_back_pressed)
	_enable_touch_fallback(_back_to_select_button, _on_back_pressed)
	content.add_child(_back_to_select_button)

	_logout_button = _make_dark_button("LogoutButton", "로그아웃", 21, Vector2(0.0, 54.0))
	_style_dark_button(_logout_button, 21, Color(0.42, 0.2, 0.24, 1.0), Color(0.92, 0.55, 0.58, 1.0))
	_logout_button.pressed.connect(_on_logout_pressed)
	_enable_touch_fallback(_logout_button, _on_logout_pressed)
	content.add_child(_logout_button)

	_refresh_settings_tab()
	return page


func _on_guide_pressed() -> void:
	open_menu_tab("settings")


# ---------------------------------------------------------------------------
# NPC 대화 · 상점 모달
# ---------------------------------------------------------------------------
func _build_npc_dialog() -> void:
	var built: Dictionary = _create_overlay("NpcDialog", C_DARK_BG, C_DARK_BORDER, 600.0)
	_npc_dialog = built["overlay"]
	var content: VBoxContainer = built["content"]

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)
	_npc_dialog_title = _make_label("NPC", 27, C_GOLD)
	_npc_dialog_title.name = "NpcDialogTitle"
	_npc_dialog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_npc_dialog_title)

	_npc_dialog_body = _make_label("", 19, C_TEXT)
	_npc_dialog_body.name = "NpcDialogBody"
	_npc_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_npc_dialog_body.add_theme_constant_override("line_spacing", 4)
	content.add_child(_npc_dialog_body)

	# 대장장이 전용 탭 — ⚒ 강화 / 💍 제작 (장신구 크래프팅)
	_smith_tab_row = HBoxContainer.new()
	_smith_tab_row.name = "SmithTabRow"
	_smith_tab_row.add_theme_constant_override("separation", 8)
	_smith_tab_row.visible = false
	content.add_child(_smith_tab_row)
	_smith_tab_buttons.clear()
	for pair in [["enhance", "⚒ 강화"], ["craft", "💍 제작"]]:
		var tab_id: String = str(pair[0])
		var tab_button := _make_dark_button("SmithTabButton_" + tab_id, str(pair[1]), 19, Vector2(0.0, 46.0))
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.pressed.connect(_on_smith_tab_pressed.bind(tab_id))
		_enable_touch_fallback(tab_button, _on_smith_tab_pressed.bind(tab_id))
		_smith_tab_row.add_child(tab_button)
		_smith_tab_buttons[tab_id] = tab_button

	var scroll := ScrollContainer.new()
	scroll.name = "NpcDialogScroll"
	scroll.custom_minimum_size = Vector2(0.0, 320.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	_npc_dialog_list = VBoxContainer.new()
	_npc_dialog_list.name = "NpcDialogList"
	_npc_dialog_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_npc_dialog_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_npc_dialog_list)
	_setup_touch_scroll(scroll)

	_smith_detail_label = _make_label("", 16, C_TEXT)
	_smith_detail_label.name = "SmithDetailLabel"
	_smith_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_smith_detail_label.visible = false
	content.add_child(_smith_detail_label)

	_smith_enhance_button = _make_dark_button("SmithEnhanceButton", "강화하기", 21, Vector2(0.0, 52.0))
	_smith_enhance_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smith_enhance_button.visible = false
	_smith_enhance_button.pressed.connect(_on_smith_enhance_pressed)
	_enable_touch_fallback(_smith_enhance_button, _on_smith_enhance_pressed)
	content.add_child(_smith_enhance_button)

	_npc_dialog_status = _make_label("", 17, Color(0.58, 0.92, 0.7, 1.0))
	_npc_dialog_status.name = "NpcDialogStatus"
	_npc_dialog_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_npc_dialog_status)

	_npc_dialog_close_button = _make_dark_button("NpcDialogCloseButton", "닫기", 22, Vector2(200.0, 56.0))
	_npc_dialog_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_npc_dialog_close_button.pressed.connect(_close_all_modals)
	content.add_child(_npc_dialog_close_button)


func _open_npc_dialog(kind: String) -> void:
	if _npc_dialog == null:
		return
	if kind == "portal":
		# 사냥터 포탈 → 사냥터 전체 지도(구역 선택) 모달을 바로 연다.
		open_field_map()
		return
	_npc_dialog_kind = kind
	_npc_dialog_status.text = ""
	_smith_selected = {}
	if _smith_tab_row != null:
		_smith_tab_row.visible = false
	if _smith_detail_label != null:
		_smith_detail_label.visible = false
		_smith_detail_label.text = ""
	if _smith_enhance_button != null:
		_smith_enhance_button.visible = false
		_smith_enhance_button.disabled = true
	_clear_container(_npc_dialog_list)
	var scroll := _npc_dialog.find_child("NpcDialogScroll", true, false) as ScrollContainer
	var character: Dictionary = GameSession.active_character()
	var player_level: int = int(character.get("level", 1))

	match kind:
		"shop":
			_npc_dialog_title.text = "🏪 잡화상인"
			var class_id_shop: String = str(character.get("class", "warrior"))
			var class_label_shop: String = GameSession.class_label(class_id_shop)
			_npc_dialog_body.text = "%s 전용 normal 등급 장비(Lv.1·5·10·20 · 무기·투구·갑옷·장갑·신발)와 물약을 팝니다.\n모든 전투 장비는 직업 전용이라 다른 직업은 착용할 수 없어요!\n· 보조(방패·화살통·보주)는 대장장이 [제작]에서 만듭니다.\n· Lv.30·40 장비는 해당 사냥터의 제작상인, Lv.48 장비는 11~12구역 보스 전용 드랍입니다." % class_label_shop
			var last_req: int = -1
			var shop_gear: Array = []
			for item_id in GameSession.SHOP_ITEM_IDS:
				var item_id_text: String = str(item_id)
				if GameSession.is_stackable(item_id_text):
					continue
				var item_info_shop: Dictionary = GameSession.item_info(item_id_text)
				if str(item_info_shop.get("class", "")) != class_id_shop:
					continue
				shop_gear.append(item_id_text)
			for item_id in GameSession.SHOP_ITEM_IDS:
				var item_id_text: String = str(item_id)
				if not GameSession.is_stackable(item_id_text):
					continue
				var potion_info: Dictionary = GameSession.item_info(item_id_text)
				var potion_price: int = int(potion_info.get("price", 0))
				var potion_text: String = "%s — %s G  ·  %s" % [str(potion_info.get("name", item_id)), _format_gold(potion_price), str(potion_info.get("desc", ""))]
				var potion_button := _make_dark_button("ShopBuyButton_" + item_id_text, potion_text, 17, Vector2(0.0, 50.0))
				potion_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				potion_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				potion_button.pressed.connect(_on_shop_buy_pressed.bind(item_id_text))
				_npc_dialog_list.add_child(potion_button)
			for item_id_text in shop_gear:
				var info: Dictionary = GameSession.item_info(item_id_text)
				var price: int = int(info.get("price", 0))
				var req: int = GameSession.item_req_level(item_id_text)
				if req != last_req:
					last_req = req
					var section := _make_label("── Lv.%d %s 전용 장비 ──" % [req, class_label_shop], 15, Color(0.98, 0.82, 0.45, 1.0))
					section.name = "ShopSection_%d" % req
					_npc_dialog_list.add_child(section)
				var text: String = "%s — %s G  ·  %s  ·  요구 레벨 Lv.%d" % [str(info.get("name", item_id_text)), _format_gold(price), str(info.get("desc", "")), req]
				var button := _make_dark_button("ShopBuyButton_" + item_id_text, text, 17, Vector2(0.0, 50.0))
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				if player_level < req:
					button.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42, 1.0))
					button.add_theme_color_override("font_hover_color", Color(1.0, 0.5, 0.5, 1.0))
					button.add_theme_color_override("font_pressed_color", Color(1.0, 0.42, 0.42, 1.0))
				else:
					var shop_color: Color = GameSession.item_grade_color(item_id_text, true)
					button.add_theme_color_override("font_color", shop_color)
					button.add_theme_color_override("font_hover_color", shop_color)
					button.add_theme_color_override("font_pressed_color", shop_color)
				button.pressed.connect(_on_shop_buy_pressed.bind(item_id_text))
				_npc_dialog_list.add_child(button)
			# --- 가방 아이템 팔기 (구매가의 50%) ---
			var sell_header := _make_label("── 🎒 가방 아이템 팔기 (구매가의 50%) ──", 16, Color(0.7, 0.9, 1.0, 1.0))
			sell_header.name = "ShopSellHeader"
			_npc_dialog_list.add_child(sell_header)
			var inventory: Array = GameSession.active_inventory()
			if inventory.is_empty():
				var empty_label := _make_label("가방이 비어 있습니다.", 15, C_TEXT_DIM)
				_npc_dialog_list.add_child(empty_label)
			for entry in inventory:
				if typeof(entry) != TYPE_DICTIONARY or entry.is_empty():
					continue
				var uid: int = int(entry.get("uid", 0))
				var eid: String = str(entry.get("id", ""))
				var sell_price: int = GameSession.sell_price(eid)
				var count_text: String = ""
				if GameSession.is_stackable(eid):
					count_text = "  ·  보유 x%d" % int(entry.get("count", 1))
				var sell_text: String = "%s — %s G%s" % [GameSession.item_short_name(entry), _format_gold(sell_price), count_text]
				var sell_button := _make_dark_button("ShopSellButton_%d" % uid, sell_text, 17, Vector2(0.0, 46.0))
				sell_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sell_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				if not GameSession.is_stackable(eid):
					var sell_color: Color = GameSession.item_grade_color(eid, true)
					sell_button.add_theme_color_override("font_color", sell_color)
					sell_button.add_theme_color_override("font_hover_color", sell_color)
					sell_button.add_theme_color_override("font_pressed_color", sell_color)
				sell_button.pressed.connect(_on_shop_sell_pressed.bind(uid))
				_npc_dialog_list.add_child(sell_button)
			if scroll != null:
				scroll.custom_minimum_size = Vector2(0.0, 330.0)
		"smith":
			_smith_tab = "enhance"
			_build_smith_dialog()
			if scroll != null:
				scroll.custom_minimum_size = Vector2(0.0, 240.0)
		"exchange":
			_npc_dialog_title.text = "💰 거래소 관리인"
			_npc_dialog_body.text = "유저 거래소입니다. 지금은 개장 준비 중이에요.\n광장에서 다른 모험가를 터치하면 1:1 거래를 바로 할 수 있습니다!\n\n[미리보기 매물]"
			var preview_listings := [
				"⚔ 강철 검 — 900 G  ·  워리어",
				"🛡 나무 방패 — 300 G  ·  워리어",
				"🏹 가죽 화살통 — 300 G  ·  레인저",
				"🔮 유리 보주 — 300 G  ·  메이지",
				"⚔ 기사단의 장검 — 3,000 G  ·  워리어",
				"🛡 철제 카이트 실드 — 2,600 G  ·  워리어",
				"🏹 바람의 컴포지트 보우 — 3,000 G  ·  레인저",
				"🔮 룬 스태프 — 3,000 G  ·  메이지",
				"💍 루비 반지 — 1,800 G  ·  장신구",
				"📿 은빛 팬던트 — 2,000 G  ·  장신구",
				"🎽 전투 벨트 — 1,900 G  ·  장신구",
				"🥾 경량 전투화 — 1,800 G  ·  워리어",
			]
			for listing_text in preview_listings:
				var listing_label := _make_label(str(listing_text), 16, C_TEXT)
				listing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_npc_dialog_list.add_child(listing_label)
			if scroll != null:
				scroll.custom_minimum_size = Vector2(0.0, 300.0)
		"portal":
			# 사냥터 포탈은 _open_npc_dialog 첫머리에서 사냥터 지도 모달로 빠진다.
			_npc_dialog_title.text = "🌀 사냥터 포탈"
			_npc_dialog_body.text = ""
		_:
			_npc_dialog_title.text = "NPC"
			_npc_dialog_body.text = ""
	_show_overlay(_npc_dialog)
	if _npc_pending_status != "":
		_npc_dialog_status.text = _npc_pending_status
		_npc_dialog_status.add_theme_color_override("font_color", _npc_pending_status_color)
		_npc_pending_status = ""


## 대장장이 모달 — 탭(⚒ 강화 / 💍 제작)을 전환하며 강화 목록 또는 장신구 제작 목록을 보여 준다.
func _build_smith_dialog() -> void:
	_npc_dialog_title.text = "⚒ 대장장이"
	if _smith_tab_row != null:
		_smith_tab_row.visible = true
	if _smith_tab_buttons.has("enhance") and _smith_tab_buttons.has("craft"):
		for tab_id in _smith_tab_buttons.keys():
			var tab_button: Button = _smith_tab_buttons[tab_id]
			if str(tab_id) == _smith_tab:
				tab_button.add_theme_stylebox_override("normal", _stylebox(Color(0.36, 0.28, 0.1, 1.0), Color(1.0, 0.86, 0.4, 1.0), 3, 10, 8.0, 6.0))
			else:
				tab_button.add_theme_stylebox_override("normal", _stylebox(Color(0.16, 0.2, 0.32, 1.0), Color(0.5, 0.58, 0.78, 1.0), 2, 10, 8.0, 6.0))
	if _smith_tab == "craft":
		_build_smith_craft_list()
		return
	_npc_dialog_body.text = "장비 강화 — 벼려서 더 강하게 만들어 드립니다!\n· 방어구(투구·갑옷·장갑·신발·벨트·보조·반지·목걸이)\n  +1~+4강 100% 안전 · +5강 30% · +6강 15% · +7강 이상 10% 고정\n· 무기\n  +1~+6강 100% 안전 · +7강 30% · +8강 15% · +9강 이상 10% 고정\n⚠ 안전 구간을 넘기면 실패 시 장비가 파괴(증발)됩니다!"
	var equipment: Dictionary = GameSession.active_equipment()
	for slot_key in GameSession.EQUIP_SLOTS:
		var item = equipment.get(slot_key)
		if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
			_add_smith_item_button("equip", slot_key, item)
	for entry in GameSession.active_inventory():
		if typeof(entry) != TYPE_DICTIONARY or entry.is_empty():
			continue
		if GameSession.is_equipment_item(str(entry.get("id", ""))):
			_add_smith_item_button("bag", int(entry.get("uid", 0)), entry)
	if _smith_detail_label != null:
		_smith_detail_label.visible = true
		_smith_detail_label.text = "강화할 장비를 선택하세요. (성공 확률과 파괴 경고가 표시됩니다)"
		_smith_detail_label.add_theme_color_override("font_color", C_TEXT_DIM)
	if _smith_enhance_button != null:
		_smith_enhance_button.visible = true
		_smith_enhance_button.disabled = true
		_smith_enhance_button.text = "강화하기"
	if _npc_dialog != null:
		_apply_touch_scrolls(_npc_dialog)


## 대장장이 탭 전환 — 강화 ↔ 제작.
func _on_smith_tab_pressed(tab_id: String) -> void:
	if tab_id != "enhance" and tab_id != "craft":
		return
	_smith_tab = tab_id
	_smith_selected = {}
	if _smith_detail_label != null:
		_smith_detail_label.visible = false
		_smith_detail_label.text = ""
	if _smith_enhance_button != null:
		_smith_enhance_button.visible = false
		_smith_enhance_button.disabled = true
	if _npc_dialog_list != null:
		_clear_container(_npc_dialog_list)
	var scroll := _npc_dialog.find_child("NpcDialogScroll", true, false) as ScrollContainer if _npc_dialog != null else null
	if scroll != null:
		scroll.custom_minimum_size = Vector2(0.0, 240.0)
	if _npc_dialog_status != null:
		_npc_dialog_status.text = ""
	_build_smith_dialog()


func smith_active_tab() -> String:
	return _smith_tab


## 장신구 제작 목록 — 반지 · 목걸이 · 벨트(normal/uncommon) 레시피와 필요 재료/보유량/골드를 보여 준다.
func _build_smith_craft_list() -> void:
	_npc_dialog_body.text = "마을 제작 — 장신구(반지 · 목걸이 · 벨트)와 보조(방패 · 화살통 · 보주)를 사냥터 재료 + 골드로 만듭니다!\n· 장신구와 보조 Lv.1~20은 제작 전용(상점 미판매 · 드랍 없음)\n· 보조 고급(uncommon)은 보스 재료(왕슬라임 핵 · 황금 돼지 송곳니 등)로 제작합니다.\n· Lv.30·40 장비는 해당 사냥터의 제작상인, Lv.48 장비는 11~12구역 보스 전용 드랍입니다."
	if _smith_detail_label != null:
		_smith_detail_label.visible = false
	if _smith_enhance_button != null:
		_smith_enhance_button.visible = false
		_smith_enhance_button.disabled = true
	var character: Dictionary = GameSession.active_character()
	var class_id: String = str(character.get("class", "warrior"))
	var gold_now: int = int(character.get("gold", 0))
	for recipe in GameSession.craft_recipes_for_tier(GameSession.CRAFTER_TIER_TOWN, class_id):
		var recipe_id: String = str(recipe.get("id", ""))
		var result_id: String = str(recipe.get("result", ""))
		var mats: Dictionary = recipe.get("materials", {})
		var mat_parts: Array = []
		for mat in GameSession.craft_material_status(recipe_id):
			var mark: String = "✓" if bool(mat["ok"]) else "✗"
			mat_parts.append("%s %s %d/%d" % [mark, str(mat["name"]), int(mat["have"]), int(mat["need"])])
		var gold_cost: int = int(recipe.get("gold", 0))
		var gold_ok: bool = gold_now >= gold_cost
		var recipe_icon: String = "⚒" if str(recipe.get("slot", "")) == "offhand" else "💍"
		var label: String = "%s %s  —  %s  ·  %s G %s" % [recipe_icon, GameSession.item_name(result_id), " · ".join(mat_parts), _format_gold(gold_cost), "✓" if gold_ok else "✗"]
		var button := _make_dark_button("CraftRecipeButton_" + recipe_id, label, 15, Vector2(0.0, 52.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var can_make: bool = GameSession.can_craft(recipe_id, GameSession.CRAFTER_TIER_TOWN)
		var grade_color: Color = GameSession.item_grade_color(result_id, true)
		if can_make:
			button.add_theme_color_override("font_color", grade_color)
			button.add_theme_color_override("font_hover_color", grade_color)
			button.add_theme_color_override("font_pressed_color", grade_color)
		else:
			button.add_theme_color_override("font_color", Color(0.72, 0.56, 0.52, 1.0))
			button.add_theme_color_override("font_hover_color", Color(0.82, 0.64, 0.58, 1.0))
			button.add_theme_color_override("font_pressed_color", Color(0.72, 0.56, 0.52, 1.0))
		button.set_meta("recipe_id", recipe_id)
		button.set_meta("craftable", can_make)
		button.pressed.connect(_on_craft_recipe_pressed.bind(recipe_id))
		_enable_touch_fallback(button, _on_craft_recipe_pressed.bind(recipe_id))
		_npc_dialog_list.add_child(button)
	_apply_touch_scrolls(_npc_dialog)


## 제작 버튼 — GameSession.craft_item(recipe_id, "town") 로 재료·골드를 소모하고 장비 1개를 만든다.
func _on_craft_recipe_pressed(recipe_id: String) -> void:
	var result: Dictionary = GameSession.craft_item(recipe_id, GameSession.CRAFTER_TIER_TOWN)
	if not bool(result.get("ok", false)):
		_npc_dialog_status.text = str(result.get("error", "제작할 수 없습니다."))
		_npc_dialog_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55, 1.0))
		_build_smith_dialog_refresh_craft()
		return
	var made_name: String = str(result.get("name", ""))
	_append_chat("[대장장이] %s 제작 완성! (재료 소모 · %s G)" % [made_name, _format_gold(int(result.get("gold", 0)))])
	_npc_dialog_status.text = "💍 제작 완성! %s" % made_name
	_npc_dialog_status.add_theme_color_override("font_color", Color(0.58, 0.92, 0.7, 1.0))
	_refresh_hud()
	if _menu_modal != null and _menu_modal.visible:
		_refresh_bag_modal()
	_build_smith_dialog_refresh_craft()


## 제작 탭 목록만 다시 그린다(탭 상태 유지 · 상태 문구는 유지).
func _build_smith_dialog_refresh_craft() -> void:
	if _npc_dialog_list == null or _npc_dialog == null:
		return
	var keep_status: String = _npc_dialog_status.text if _npc_dialog_status != null else ""
	var keep_color: Color = _npc_dialog_status.get_theme_color("font_color") if _npc_dialog_status != null else Color(0.58, 0.92, 0.7, 1.0)
	_clear_container(_npc_dialog_list)
	_smith_tab = "craft"
	_build_smith_dialog()
	_apply_touch_scrolls(_npc_dialog)
	if _npc_dialog_status != null:
		_npc_dialog_status.text = keep_status
		_npc_dialog_status.add_theme_color_override("font_color", keep_color)


func _add_smith_item_button(source: String, key, item: Dictionary) -> void:
	var info: Dictionary = GameSession.enhancement_info(item)
	var item_id: String = str(item.get("id", ""))
	var base_name: String = GameSession.item_name(item_id)
	var target_text: String = "+%d %s" % [int(info["target"]), base_name]
	var rate_text: String = "성공률 %d%%" % int(info["percent"])
	var warning_text: String = " · ⚠ 실패 시 증발" if bool(info["will_destroy"]) else " (안전)"
	var label: String = "%s  →  %s  ·  %s%s" % [GameSession.item_short_name(item), target_text, rate_text, warning_text]
	var button_name: String = "SmithItemButton_%s_%s" % [source, str(key)]
	var button := _make_dark_button(button_name, label, 16, Vector2(0.0, 46.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if bool(info["will_destroy"]):
		button.add_theme_color_override("font_color", Color(1.0, 0.6, 0.35, 1.0))
		button.add_theme_color_override("font_hover_color", Color(1.0, 0.72, 0.48, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(1.0, 0.6, 0.35, 1.0))
	else:
		var col: Color = GameSession.item_grade_color(item_id, true)
		button.add_theme_color_override("font_color", col)
		button.add_theme_color_override("font_hover_color", col)
		button.add_theme_color_override("font_pressed_color", col)
	button.pressed.connect(_on_smith_item_pressed.bind(source, key))
	_npc_dialog_list.add_child(button)


func _on_smith_item_pressed(source: String, key) -> void:
	_smith_selected = {"source": source, "key": key}
	_refresh_smith_detail()


func _smith_selected_item() -> Dictionary:
	var source: String = str(_smith_selected.get("source", ""))
	if source == "equip":
		var slot_key: String = str(_smith_selected.get("key", ""))
		var item = GameSession.active_equipment().get(slot_key)
		if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
			return item
	elif source == "bag":
		var uid: int = int(_smith_selected.get("key", 0))
		var idx: int = GameSession.find_item_index(GameSession.active_inventory(), uid)
		if idx >= 0:
			return GameSession.active_inventory()[idx]
	return {}


func _refresh_smith_detail() -> void:
	var item: Dictionary = _smith_selected_item()
	if item.is_empty():
		_smith_selected = {}
		if _smith_detail_label != null:
			_smith_detail_label.text = "강화할 장비를 선택하세요. (성공 확률과 파괴 경고가 표시됩니다)"
			_smith_detail_label.add_theme_color_override("font_color", C_TEXT_DIM)
		if _smith_enhance_button != null:
			_smith_enhance_button.disabled = true
			_smith_enhance_button.text = "강화하기"
		return
	var info: Dictionary = GameSession.enhancement_info(item)
	var base_name: String = GameSession.item_name(str(item.get("id", "")))
	var lines: Array = []
	lines.append("선택: %s → +%d %s" % [GameSession.item_short_name(item), int(info["target"]), base_name])
	lines.append("성공 확률: %d%%" % int(info["percent"]))
	if bool(info["will_destroy"]):
		lines.append("⚠ 실패 시 장비가 파괴(증발)됩니다!")
	else:
		lines.append("안전 구간 — 성공 확률 100%, 실패해도 파괴되지 않습니다.")
	if _smith_detail_label != null:
		_smith_detail_label.text = "\n".join(lines)
		_smith_detail_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.4, 1.0) if bool(info["will_destroy"]) else Color(0.55, 0.94, 0.7, 1.0))
	if _smith_enhance_button != null:
		_smith_enhance_button.disabled = false
		_smith_enhance_button.text = "강화하기 (+%d → +%d)" % [int(info["level"]), int(info["target"])]


func _on_smith_enhance_pressed() -> void:
	if _smith_selected.is_empty():
		return
	var source: String = str(_smith_selected.get("source", ""))
	var key = _smith_selected.get("key", "")
	var result: Dictionary = GameSession.enhance_item(source, key)
	if not bool(result.get("ok", false)):
		_npc_dialog_status.text = str(result.get("error", "강화할 수 없습니다."))
		_npc_dialog_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55, 1.0))
		return
	var from_name: String = str(result.get("name", ""))
	if bool(result.get("success", false)):
		var ok_msg: String = "[대장장이] %s → %s 강화 성공! (성공률 %d%%)" % [from_name, str(result.get("new_name", "")), int(result.get("percent", 0))]
		_append_chat(ok_msg)
		_npc_pending_status = "✨ 강화 성공! %s → %s (성공률 %d%%)" % [from_name, str(result.get("new_name", "")), int(result.get("percent", 0))]
		_npc_pending_status_color = Color(0.58, 0.92, 0.7, 1.0)
	else:
		var fail_msg: String = "[대장장이] %s 강화 실패... 장비가 증발했습니다. (성공률 %d%%)" % [from_name, int(result.get("percent", 0))]
		_append_chat(fail_msg)
		_npc_pending_status = "💥 강화 실패 — %s이(가) 증발했습니다. (성공률 %d%%)" % [from_name, int(result.get("percent", 0))]
		_npc_pending_status_color = Color(1.0, 0.5, 0.5, 1.0)
	_smith_selected = {}
	_refresh_hud()
	if _menu_modal != null and _menu_modal.visible:
		_refresh_bag_modal()
	_open_npc_dialog.call_deferred("smith")


# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# 🗺️ 월드맵 사냥터 선택 모달 — 대륙 일러스트(world_map.png) 위 구역 핀을 눌러 입장
# · FIELD_REGIONS 12개 구역(챕터 1~6 × 2구역)의 map_pos(0~1) 위치에 핀 버튼을 배치한다.
# · 열린 구역(슬라임 · 돼지 · 멧돼지): 핀을 누르면 바로 입장, 핀 아래 1·2·3 칩으로 서브존 직접 선택.
# · 잠금 구역: 🔒 Lv.X~Y 준비 중 안내만 표시.
# ---------------------------------------------------------------------------
const WORLD_MAP_VIEW_SIZE := 600.0


func _build_field_map_modal() -> void:
	var built: Dictionary = _create_overlay("FieldMapModal", C_DARK_BG, C_DARK_BORDER, 688.0)
	_field_map_modal = built["overlay"]
	var content: VBoxContainer = built["content"]

	var dim: ColorRect = _field_map_modal.find_child("Dim", true, false) as ColorRect
	if dim != null:
		dim.gui_input.connect(_on_field_map_dim_gui_input)

	var header: Dictionary = _make_header_row(content, "🗺️ 월드맵 · 사냥터 선택", C_GOLD, "FieldMapCloseButton")
	_field_map_close_button = header["close"]
	_field_map_close_button.pressed.connect(_close_all_modals)
	_enable_touch_fallback(_field_map_close_button, _close_all_modals)

	var sub := _make_label("대륙 지도에서 구역 핀을 누르면 바로 입장! 열린 구역은 핀 아래 1·2·3 버튼으로 서브존을 골라 들어갈 수 있어요.", 13, C_TEXT_DIM)
	sub.name = "FieldMapSubLabel"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(sub)

	# --- 일러스트 월드맵 보드 (600×600 정사각형) ---
	var map_frame := PanelContainer.new()
	map_frame.name = "WorldMapFrame"
	map_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	map_frame.custom_minimum_size = Vector2(WORLD_MAP_VIEW_SIZE + 6.0, WORLD_MAP_VIEW_SIZE + 6.0)
	map_frame.add_theme_stylebox_override("panel", _stylebox(Color(0.05, 0.09, 0.15, 1.0), Color(0.62, 0.82, 0.95, 0.95), 3, 14, 3.0, 3.0))
	content.add_child(map_frame)

	var map_view := Control.new()
	map_view.name = "WorldMapView"
	map_view.custom_minimum_size = Vector2(WORLD_MAP_VIEW_SIZE, WORLD_MAP_VIEW_SIZE)
	map_view.clip_contents = true
	map_frame.add_child(map_view)

	var map_tex := TextureRect.new()
	map_tex.name = "WorldMapTexture"
	if ResourceLoader.exists("res://assets/maps/world_map.png"):
		map_tex.texture = load("res://assets/maps/world_map.png") as Texture2D
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.add_child(map_tex)

	# --- 구역 핀 (FIELD_REGIONS 순서 = 핀 트리 순서: slime → pig → boar → skeleton → lizard → unknown_6..12) ---
	_field_region_buttons.clear()
	for region in GameSession.FIELD_REGIONS:
		var pin_root: Control = _make_field_region_pin(region)
		map_view.add_child(pin_root)

	# 챕터 범례 (챕터 1~6)
	var legend := HBoxContainer.new()
	legend.name = "FieldChapterLegend"
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 10)
	content.add_child(legend)
	for chapter_number in range(1, GameSession.FIELD_CHAPTER_COUNT + 1):
		var chapter_label := _make_label("CH.%d" % chapter_number, 12, Color(0.58, 0.86, 0.95, 1.0))
		chapter_label.name = "FieldChapterLabel_%d" % chapter_number
		legend.add_child(chapter_label)

	_field_map_status_label = _make_label("", 14, Color(1.0, 0.9, 0.6, 1.0))
	_field_map_status_label.name = "FieldMapStatusLabel"
	_field_map_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_field_map_status_label)

	var cancel_button := _make_dark_button("FieldMapCancelButton", "닫기", 20, Vector2(0.0, 46.0))
	cancel_button.pressed.connect(_close_all_modals)
	_enable_touch_fallback(cancel_button, _close_all_modals)
	content.add_child(cancel_button)


## 월드맵 위 구역 핀 하나 — map_pos 정규화 좌표에 핀 카드(+ 열린 구역 1·2·3 칩)를 절대 배치한다.
func _make_field_region_pin(region: Dictionary) -> Control:
	var region_id: String = str(region.get("id", ""))
	var is_open: bool = str(region.get("status", "")) == "open"
	var map_pos: Vector2 = region.get("map_pos", Vector2(0.5, 0.5))
	var pin_w: float = 152.0
	var pin_h: float = 58.0 if is_open else 52.0
	var root := Control.new()
	root.name = "FieldPin_" + region_id
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = map_pos.x
	root.anchor_right = map_pos.x
	root.anchor_top = map_pos.y
	root.anchor_bottom = map_pos.y
	root.offset_left = -pin_w * 0.5
	root.offset_right = pin_w * 0.5
	root.offset_top = -pin_h * 0.5
	root.offset_bottom = pin_h * 0.5 + (34.0 if is_open else 0.0)

	var card: Button = _make_field_region_card(region)
	card.position = Vector2(0.0, 0.0)
	card.size = Vector2(pin_w, pin_h)
	root.add_child(card)
	_field_region_buttons[region_id] = card

	if is_open:
		var chip_row := HBoxContainer.new()
		chip_row.name = "FieldZoneRow_" + region_id
		chip_row.position = Vector2(0.0, pin_h + 4.0)
		chip_row.size = Vector2(pin_w, 30.0)
		chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
		chip_row.add_theme_constant_override("separation", 5)
		root.add_child(chip_row)
		var base_zone: int = maxi(1, int(region.get("zone", 1)))
		var map_names: Array = region.get("maps", [])
		for sub_index in range(3):
			var zone_number: int = base_zone + sub_index
			var chip := _make_dark_button("FieldZoneButton_%s_%d" % [region_id, sub_index + 1], "%d" % (sub_index + 1), 15, Vector2(46.0, 28.0))
			chip.focus_mode = Control.FOCUS_NONE
			chip.set_meta("region_id", region_id)
			chip.set_meta("zone", zone_number)
			chip.add_theme_stylebox_override("normal", _stylebox(Color(0.12, 0.24, 0.2, 0.96), Color(0.55, 0.9, 0.72, 0.95), 2, 8, 4.0, 2.0))
			chip.add_theme_stylebox_override("hover", _stylebox(Color(0.16, 0.32, 0.26, 1.0), Color(0.72, 1.0, 0.84, 1.0), 2, 8, 4.0, 2.0))
			chip.add_theme_stylebox_override("pressed", _stylebox(Color(0.1, 0.2, 0.16, 1.0), Color(1.0, 0.88, 0.45, 1.0), 3, 8, 4.0, 2.0))
			chip.add_theme_color_override("font_color", Color(0.86, 1.0, 0.9, 1.0))
			chip.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.9, 1.0))
			chip.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.6, 1.0))
			if sub_index < map_names.size():
				chip.tooltip_text = str(map_names[sub_index])
			chip.pressed.connect(_on_field_zone_pressed.bind(region_id, sub_index))
			_enable_touch_fallback(chip, _on_field_zone_pressed.bind(region_id, sub_index))
			chip_row.add_child(chip)
	return root


## 월드맵 구역 핀 하나 — 오픈 구역은 초록빛 핀 + 「입장 가능 ▶」, 잠금 구역은 어두운 핀 + 「🔒 준비 중」.
## 잠금 구역도 누르면 상태 문구로 "준비 중" 안내만 띄우고 입장하지 않는다.
func _make_field_region_card(region: Dictionary) -> Button:
	var region_id: String = str(region["id"])
	var is_open: bool = str(region.get("status", "")) == "open"
	var card := Button.new()
	card.name = "FieldRegionButton_" + region_id
	card.focus_mode = Control.FOCUS_NONE
	card.clip_contents = true
	card.set_meta("region_id", region_id)
	card.set_meta("locked", not is_open)
	var radius: int = 10
	var focus := _stylebox(Color(0, 0, 0, 0), Color(1.0, 0.9, 0.56, 1.0), 3, radius, 4.0, 2.0)
	focus.draw_center = false
	card.add_theme_stylebox_override("focus", focus)
	if is_open:
		card.add_theme_stylebox_override("normal", _stylebox(Color(0.1, 0.28, 0.22, 0.94), Color(0.62, 1.0, 0.76, 1.0), 3, radius, 4.0, 2.0))
		card.add_theme_stylebox_override("hover", _stylebox(Color(0.14, 0.38, 0.3, 0.98), Color(0.78, 1.0, 0.88, 1.0), 3, radius, 4.0, 2.0))
		card.add_theme_stylebox_override("pressed", _stylebox(Color(0.09, 0.22, 0.18, 1.0), Color(0.98, 0.86, 0.4, 1.0), 4, radius, 4.0, 2.0))
	else:
		card.add_theme_stylebox_override("normal", _stylebox(Color(0.1, 0.11, 0.17, 0.9), Color(0.44, 0.48, 0.6, 0.8), 2, radius, 4.0, 2.0))
		card.add_theme_stylebox_override("hover", _stylebox(Color(0.14, 0.15, 0.22, 0.95), Color(0.58, 0.62, 0.74, 0.9), 2, radius, 4.0, 2.0))
		card.add_theme_stylebox_override("pressed", _stylebox(Color(0.09, 0.1, 0.15, 1.0), Color(0.62, 0.56, 0.42, 0.9), 3, radius, 4.0, 2.0))

	var box := VBoxContainer.new()
	box.name = "RegionContent"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 5.0
	box.offset_right = -5.0
	box.offset_top = 2.0
	box.offset_bottom = -2.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)

	var name_label := _make_label("%s %s" % [str(region.get("icon", "")), str(region["name"])], 13, Color(0.96, 1.0, 0.94, 1.0) if is_open else Color(0.7, 0.74, 0.84, 1.0))
	name_label.name = "RegionName_" + region_id
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(name_label)

	var tier_label := _make_label("%s · %s" % [str(region.get("tier", "")), str(region.get("level_range", ""))], 10, Color(0.72, 0.86, 0.95, 1.0) if is_open else Color(0.56, 0.6, 0.72, 1.0))
	tier_label.name = "RegionTier_" + region_id
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_label.clip_text = true
	tier_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(tier_label)

	var status_label := _make_label("입장 가능 ▶" if is_open else "🔒 Lv.%d~%d (준비 중)" % [_field_region_min_level(region), _field_region_max_level(region)], 11, Color(0.66, 1.0, 0.8, 1.0) if is_open else Color(0.8, 0.64, 0.46, 1.0))
	status_label.name = "RegionStatus_" + region_id
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	var loot_summary: String = GameSession.field_region_loot_summary(region_id)
	if loot_summary != "":
		card.tooltip_text = "%s — %s" % [str(region.get("name", "")), loot_summary]
		card.set_meta("loot_summary", loot_summary)
	card.pressed.connect(_on_field_region_pressed.bind(region_id))
	_enable_touch_fallback(card, _on_field_region_pressed.bind(region_id))
	return card


## 구역 레벨 범위 문자열("Lv.15~20" / "최종 구역")에서 잠금 표시용 최소·최대 레벨을 뽑는다.
func _field_region_min_level(region: Dictionary) -> int:
	var text: String = str(region.get("level_range", ""))
	if not text.contains("Lv."):
		return 1
	var body: String = text.replace("Lv.", "")
	var parts: Array = body.split("~")
	if parts.is_empty():
		return 1
	return maxi(1, int(parts[0].strip_edges()))


func _field_region_max_level(region: Dictionary) -> int:
	var text: String = str(region.get("level_range", ""))
	if not text.contains("Lv."):
		return GameSession.MAX_LEVEL
	var body: String = text.replace("Lv.", "")
	var parts: Array = body.split("~")
	if parts.size() < 2:
		return _field_region_min_level(region)
	return maxi(1, int(parts[1].strip_edges()))


func open_field_map() -> void:
	if _field_map_modal == null:
		return
	if _field_map_status_label != null:
		_field_map_status_label.text = "🌿 슬라임 · 🐖 돼지 · 🐗 멧돼지 서식지 — 지도 위 핀을 누르면 바로 입장! · Lv.30·40 장비는 해당 구역 제작상인, Lv.48 장비는 11~12구역 보스 전용 드랍! (나머지 9개 구역은 준비 중)"
	_show_overlay(_field_map_modal)


func field_map_modal() -> Control:
	return _field_map_modal


func field_region_button(region_id: String) -> Button:
	return _field_region_buttons.get(region_id, null)


func field_map_status_text() -> String:
	return _field_map_status_label.text if _field_map_status_label != null else ""


func _on_field_map_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_close_all_modals()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_close_all_modals()


## 구역 핀 선택 — 오픈 구역은 바로 입장(서브존 1번), 잠금 구역은 "준비 중" 안내만 띄운다.
func _on_field_region_pressed(region_id: String) -> void:
	var region: Dictionary = GameSession.field_region(region_id)
	if region.is_empty():
		return
	if str(region.get("status", "")) != "open":
		var loot_note: String = GameSession.field_region_loot_summary(region_id)
		var locked_text: String = "🔒 %s은(는) 준비 중입니다. 추후 오픈 예정!" % str(region["name"])
		if loot_note != "":
			locked_text += " · %s" % loot_note
		if _field_map_status_label != null:
			_field_map_status_label.text = locked_text
		_append_chat("[사냥터 지도] %s — 준비 중입니다.%s" % [str(region["name"]), (" " + loot_note) if loot_note != "" else ""])
		return
	_enter_field_region(region_id)


## 열린 구역의 1·2·3 서브존 칩 — 해당 서식지(zone)로 바로 입장한다.
func _on_field_zone_pressed(region_id: String, sub_index: int) -> void:
	_enter_field_zone(region_id, sub_index)


## 오픈 구역 입장 — 선택한 서식지의 1번 맵부터 시작한다(마을 → 서식지 1).
func _enter_field_region(region_id: String) -> void:
	_enter_field_zone(region_id, 0)


## 오픈 구역의 지정 서브존(0·1·2)으로 입장 — zone = region.zone + sub_index.
func _enter_field_zone(region_id: String, sub_index: int) -> void:
	var region: Dictionary = GameSession.field_region(region_id)
	if region.is_empty() or str(region.get("status", "")) != "open":
		return
	var base_zone: int = maxi(1, int(region.get("zone", 1)))
	GameSession.hunting_zone = base_zone + clampi(sub_index, 0, 2)
	GameSession.hunting_prev_zone = 0
	_transition_to_scene(HUNTING_GROUND_SCENE)


## 짧은 페이드 아웃 후 씬을 바꾼다(사냥터 포탈 이동 공용). instant=true 면 페이드 없이 바로 전환.
func _transition_to_scene(scene_path: String, instant: bool = false) -> void:
	if _transitioning:
		return
	_transitioning = true
	_close_all_modals()
	_cancel_auto_approach()
	if _joystick != null:
		_joystick.reset()
	# 맵 전환 — 현재 토픽 phx_leave 후 소켓은 유지한 채 다음 씬이 새 맵 토픽으로 join 한다.
	_leave_presence(true)
	if instant or _hud_root == null:
		GameSession.sync_to_cloud()
		get_tree().call_deferred("change_scene_to_file", scene_path)
		return
	var rect: ColorRect = _ensure_fade_rect()
	rect.visible = true
	rect.modulate = Color(1, 1, 1, 0)
	var tween := create_tween()
	tween.tween_property(rect, "modulate", Color(1, 1, 1, 1), FADE_DURATION)
	await get_tree().create_timer(FADE_DURATION + 0.04).timeout
	GameSession.sync_to_cloud()
	get_tree().call_deferred("change_scene_to_file", scene_path)


func _ensure_fade_rect() -> ColorRect:
	if _fade_rect != null and is_instance_valid(_fade_rect):
		return _fade_rect
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0.02, 0.02, 0.05, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.z_index = 250
	_fade_rect.modulate = Color(1, 1, 1, 0)
	if _hud_root != null:
		_hud_root.add_child(_fade_rect)
		_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return _fade_rect


## --- 서브클래스(사냥터) 확장 지점 — 마을에서는 기본값 그대로 ---
func _add_badge_extra_rows(_info_box: VBoxContainer) -> void:
	pass


func _refresh_badge_extra() -> void:
	pass


func _refresh_codex_tab() -> void:
	pass


func _chat_placeholder_text() -> String:
	return "채팅 입력 — 마을 사람들과 대화하기"


func _on_shop_buy_pressed(item_id: String) -> void:
	var result: Dictionary = GameSession.buy_item(item_id)
	if bool(result.get("ok", false)):
		var info: Dictionary = GameSession.item_info(item_id)
		_npc_dialog_status.text = "구매 완료: %s (-%s G)" % [str(info.get("name", item_id)), _format_gold(int(result.get("price", 0)))]
		_npc_dialog_status.add_theme_color_override("font_color", Color(0.58, 0.92, 0.7, 1.0))
		_append_chat("[시스템] %s을(를) 구매했습니다. (-%s G)" % [str(info.get("name", item_id)), _format_gold(int(result.get("price", 0)))])
		_refresh_hud()
		if _menu_modal != null and _menu_modal.visible:
			_refresh_bag_modal()
	else:
		_npc_dialog_status.text = str(result.get("error", "구매할 수 없습니다."))
		_npc_dialog_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55, 1.0))


func _on_shop_sell_pressed(uid: int) -> void:
	var result: Dictionary = GameSession.sell_item(uid)
	if bool(result.get("ok", false)):
		var sold_name: String = str(result.get("name", ""))
		var price_text: String = _format_gold(int(result.get("price", 0)))
		_append_chat("[시스템] %s을(를) %s G에 팔았습니다." % [sold_name, price_text])
		_refresh_hud()
		_npc_pending_status = "판매 완료: %s (+%s G)" % [sold_name, price_text]
		_npc_pending_status_color = Color(0.58, 0.92, 0.7, 1.0)
		_open_npc_dialog.call_deferred("shop")
	else:
		_npc_dialog_status.text = str(result.get("error", "판매할 수 없습니다."))
		_npc_dialog_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55, 1.0))


# ---------------------------------------------------------------------------
# 다른 모험가 메뉴 · 정보 보기
# ---------------------------------------------------------------------------
func _build_player_menu() -> void:
	var built: Dictionary = _create_overlay("PlayerMenu", C_DARK_BG, C_DARK_BORDER, 480.0)
	_player_menu = built["overlay"]
	var content: VBoxContainer = built["content"]

	_player_menu_title = _make_label("", 26, C_GOLD)
	_player_menu_title.name = "PlayerMenuTitle"
	_player_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_player_menu_title)

	_player_menu_sub = _make_label("", 18, C_TEXT_DIM)
	_player_menu_sub.name = "PlayerMenuSub"
	_player_menu_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_player_menu_sub)

	_trade_request_button = _make_dark_button("TradeRequestButton", "1:1 거래 신청", 24, Vector2(410.0, 68.0))
	_trade_request_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_trade_request_button.pressed.connect(_on_trade_request_pressed)
	content.add_child(_trade_request_button)

	_info_button = _make_dark_button("InfoButton", "정보 보기", 22, Vector2(410.0, 60.0))
	_info_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_info_button.pressed.connect(_on_info_pressed)
	content.add_child(_info_button)

	_player_menu_close_button = _make_dark_button("PlayerMenuCloseButton", "닫기", 22, Vector2(410.0, 56.0))
	_player_menu_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_player_menu_close_button.pressed.connect(_close_all_modals)
	content.add_child(_player_menu_close_button)


func _open_player_menu(partner_name: String) -> void:
	var partner: Dictionary = GameSession.partner_state(partner_name)
	if partner.is_empty():
		return
	_menu_partner = partner_name
	var class_id: String = str(partner.get("class", ""))
	var class_name_text: String = str(GameSession.CLASS_INFO.get(class_id, {}).get("name", ""))
	_player_menu_title.text = "%s  [%s]" % [partner_name, class_name_text]
	_player_menu_sub.text = "Lv.%d · 다른 모험가" % int(partner.get("level", 1))
	_show_overlay(_player_menu)


func menu_partner() -> String:
	return _menu_partner


func _on_trade_request_pressed() -> void:
	if _menu_partner == "":
		return
	_open_trade(_menu_partner)


func _build_player_info_modal() -> void:
	var built: Dictionary = _create_overlay("PlayerInfoModal", C_DARK_BG, C_DARK_BORDER, 540.0)
	_player_info_modal = built["overlay"]
	var content: VBoxContainer = built["content"]

	var header: Dictionary = _make_header_row(content, "👤 정보 보기", C_GOLD, "PlayerInfoCloseButton")
	_player_info_close_button = header["close"]
	_player_info_close_button.pressed.connect(_close_all_modals)
	_player_info_title = header["title"]
	_player_info_title.name = "PlayerInfoTitle"

	_player_info_body = _make_label("", 20, C_TEXT)
	_player_info_body.name = "PlayerInfoBody"
	_player_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_player_info_body.add_theme_constant_override("line_spacing", 6)
	content.add_child(_player_info_body)

	var footer_close := _make_dark_button("PlayerInfoFooterCloseButton", "닫기", 22, Vector2(200.0, 56.0))
	footer_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer_close.pressed.connect(_close_all_modals)
	content.add_child(footer_close)


func _on_info_pressed() -> void:
	var partner: Dictionary = GameSession.partner_state(_menu_partner)
	if partner.is_empty():
		return
	var class_id: String = str(partner.get("class", ""))
	var class_name_text: String = str(GameSession.CLASS_INFO.get(class_id, {}).get("name", ""))
	_player_info_title.text = "👤 %s" % _menu_partner
	var lines := [
		"[%s] · Lv.%d" % [class_name_text, int(partner.get("level", 1))],
		"",
		"소개: %s" % str(partner.get("greeting", "")),
		"",
		"6대 스탯",
		GameSession.stats_summary(partner.get("stats", {})),
		"",
		"보유 골드: %s G" % _format_gold(int(partner.get("gold", 0))),
		"가방 아이템: %d종" % (partner.get("inventory", []) as Array).size(),
	]
	_player_info_body.text = "\n".join(lines)
	_show_overlay(_player_info_modal)


# ---------------------------------------------------------------------------
# 1:1 거래 모달
# ---------------------------------------------------------------------------
func _build_trade_modal() -> void:
	var built: Dictionary = _create_overlay("TradeModal", C_DARK_BG, C_DARK_BORDER, 668.0)
	_trade_modal = built["overlay"]
	var content: VBoxContainer = built["content"]

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)
	_trade_title = _make_label("1:1 거래", 26, C_GOLD)
	_trade_title.name = "TradeTitle"
	_trade_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_trade_title)
	_trade_cancel_button = _make_dark_button("TradeCancelButton", "✕", 22, Vector2(48.0, 48.0))
	_trade_cancel_button.pressed.connect(_close_all_modals)
	header.add_child(_trade_cancel_button)

	var hint := _make_label("내 제안과 상대 제안을 확인한 뒤 잠금(Lock) → 거래 확정(Confirm)을 누르세요.", 15, C_TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	content.add_child(columns)

	# 내 제안 카드
	var my_card := PanelContainer.new()
	my_card.custom_minimum_size = Vector2(308.0, 190.0)
	my_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	my_card.add_theme_stylebox_override("panel", _stylebox(Color(0.1, 0.13, 0.25, 1.0), Color(0.5, 0.6, 0.85, 0.8), 2, 12, 10.0, 8.0))
	columns.add_child(my_card)
	var my_box := VBoxContainer.new()
	my_box.add_theme_constant_override("separation", 4)
	my_card.add_child(my_box)
	_trade_my_panel_label = _make_label("내 제안", 19, Color(0.7, 0.85, 1.0, 1.0))
	_trade_my_panel_label.name = "TradeMyPanelLabel"
	my_box.add_child(_trade_my_panel_label)
	_trade_my_hold_label = _make_label("보유 골드: 0 G", 15, C_TEXT_DIM)
	_trade_my_hold_label.name = "TradeMyHoldLabel"
	my_box.add_child(_trade_my_hold_label)
	_trade_my_gold_label = _make_label("골드: 0 G", 20, C_GOLD)
	_trade_my_gold_label.name = "TradeMyGoldLabel"
	my_box.add_child(_trade_my_gold_label)
	_trade_my_items_label = _make_label("올린 아이템: 없음", 16, C_TEXT)
	_trade_my_items_label.name = "TradeMyItemsLabel"
	_trade_my_items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_my_items_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	my_box.add_child(_trade_my_items_label)

	# 상대 제안 카드
	var partner_card := PanelContainer.new()
	partner_card.custom_minimum_size = Vector2(308.0, 190.0)
	partner_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	partner_card.add_theme_stylebox_override("panel", _stylebox(Color(0.1, 0.13, 0.25, 1.0), Color(0.96, 0.79, 0.34, 0.7), 2, 12, 10.0, 8.0))
	columns.add_child(partner_card)
	var partner_box := VBoxContainer.new()
	partner_box.add_theme_constant_override("separation", 4)
	partner_card.add_child(partner_box)
	var partner_panel_label := _make_label("상대 제안", 19, C_GOLD)
	partner_panel_label.name = "TradePartnerPanelLabel"
	partner_box.add_child(partner_panel_label)
	_trade_partner_gold_label = _make_label("골드: 0 G", 20, C_GOLD)
	_trade_partner_gold_label.name = "TradePartnerGoldLabel"
	partner_box.add_child(_trade_partner_gold_label)
	_trade_partner_items_label = _make_label("올린 아이템: 없음", 16, C_TEXT)
	_trade_partner_items_label.name = "TradePartnerItemsLabel"
	_trade_partner_items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_partner_items_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	partner_box.add_child(_trade_partner_items_label)

	# 골드 입력 줄
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 8)
	content.add_child(gold_row)
	var gold_title := _make_label("골드", 19, C_TEXT)
	gold_title.custom_minimum_size = Vector2(56.0, 0.0)
	gold_row.add_child(gold_title)
	_trade_gold_edit = LineEdit.new()
	_trade_gold_edit.name = "TradeGoldEdit"
	_trade_gold_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_gold_edit.custom_minimum_size = Vector2(0.0, 52.0)
	_trade_gold_edit.max_length = 9
	_trade_gold_edit.placeholder_text = "올릴 골드 (예: 1000)"
	_trade_gold_edit.add_theme_font_size_override("font_size", 20)
	_trade_gold_edit.add_theme_color_override("font_color", C_TEXT)
	_trade_gold_edit.add_theme_color_override("font_placeholder_color", Color(0.6, 0.66, 0.8, 0.75))
	_trade_gold_edit.add_theme_color_override("caret_color", C_GOLD)
	_trade_gold_edit.add_theme_stylebox_override("normal", _stylebox(Color(0.1, 0.12, 0.24, 1.0), Color(0.5, 0.58, 0.8, 0.85), 2, 10, 12.0, 6.0))
	_trade_gold_edit.add_theme_stylebox_override("focus", _stylebox(Color(0.1, 0.12, 0.24, 1.0), Color(0.96, 0.79, 0.34, 1.0), 2, 10, 12.0, 6.0))
	_trade_gold_edit.text_submitted.connect(_on_trade_gold_submitted)
	gold_row.add_child(_trade_gold_edit)
	_trade_gold_button = _make_dark_button("TradeGoldButton", "골드 입력", 21, Vector2(148.0, 52.0))
	_trade_gold_button.pressed.connect(_on_trade_gold_pressed)
	gold_row.add_child(_trade_gold_button)

	_trade_offer_button = _make_dark_button("TradeOfferItemButton", "🎁 아이템 올리기", 22, Vector2(0.0, 58.0))
	_trade_offer_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_offer_button.pressed.connect(_on_trade_offer_item_pressed)
	content.add_child(_trade_offer_button)

	_trade_picker_panel = PanelContainer.new()
	_trade_picker_panel.name = "TradeOfferPickerPanel"
	_trade_picker_panel.visible = false
	_trade_picker_panel.add_theme_stylebox_override("panel", _stylebox(Color(0.1, 0.13, 0.25, 1.0), Color(0.5, 0.6, 0.85, 0.8), 2, 12, 10.0, 8.0))
	content.add_child(_trade_picker_panel)
	var picker_box := VBoxContainer.new()
	picker_box.add_theme_constant_override("separation", 6)
	_trade_picker_panel.add_child(picker_box)
	var picker_title := _make_label("가방에서 올릴 아이템 선택 (누르면 추가/제거)", 16, C_TEXT_DIM)
	picker_box.add_child(picker_title)
	var picker_scroll := ScrollContainer.new()
	picker_scroll.name = "TradePickerScroll"
	picker_scroll.custom_minimum_size = Vector2(0.0, 320.0)
	picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	picker_box.add_child(picker_scroll)
	_trade_picker_list = VBoxContainer.new()
	_trade_picker_list.name = "TradeOfferPickerList"
	_trade_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_picker_list.add_theme_constant_override("separation", 6)
	picker_scroll.add_child(_trade_picker_list)
	_setup_touch_scroll(picker_scroll)
	_trade_picker_close_button = _make_dark_button("TradeOfferCloseButton", "선택 닫기", 19, Vector2(0.0, 46.0))
	_trade_picker_close_button.pressed.connect(_on_trade_picker_close_pressed)
	picker_box.add_child(_trade_picker_close_button)

	_trade_status_label = _make_label("", 17, Color(1.0, 0.88, 0.55, 1.0))
	_trade_status_label.name = "TradeStatusLabel"
	_trade_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_status_label.custom_minimum_size = Vector2(0.0, 44.0)
	content.add_child(_trade_status_label)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	content.add_child(action_row)
	_trade_lock_button = _make_dark_button("TradeLockButton", "잠금(Lock)", 23, Vector2(0.0, 68.0))
	_trade_lock_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_lock_button.pressed.connect(_on_trade_lock_pressed)
	action_row.add_child(_trade_lock_button)
	_trade_confirm_button = _make_dark_button("TradeConfirmButton", "거래 확정(Confirm)", 23, Vector2(0.0, 68.0))
	_trade_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_confirm_button.disabled = true
	_trade_confirm_button.pressed.connect(_on_trade_confirm_pressed)
	action_row.add_child(_trade_confirm_button)


func _open_trade(partner_name: String) -> void:
	var partner: Dictionary = GameSession.partner_state(partner_name)
	if partner.is_empty() or _trade_modal == null:
		return
	_trade_partner = partner_name
	_trade_my_gold = 0
	_trade_my_uids = []
	_trade_locked = false
	_trade_partner_locked = false
	_trade_status = ""
	_trade_gold_edit.text = ""
	_trade_picker_panel.visible = false
	# 상대는 자기 가방의 첫 아이템 + 약간의 골드를 먼저 제안한다 (시뮬레이션).
	_trade_partner_gold = mini(800, int(partner.get("gold", 0)))
	_trade_partner_uids = []
	var partner_inventory: Array = partner.get("inventory", [])
	if partner_inventory.size() > 0:
		_trade_partner_uids.append(int(partner_inventory[0].get("uid", -1)))
	_refresh_trade_modal()
	_show_overlay(_trade_modal)


func _trade_partner_items_text() -> String:
	if _trade_partner_uids.is_empty():
		return "없음"
	var partner: Dictionary = GameSession.partner_state(_trade_partner)
	var partner_inventory: Array = partner.get("inventory", [])
	var names: Array = []
	for uid in _trade_partner_uids:
		var index: int = GameSession.find_item_index(partner_inventory, int(uid))
		if index >= 0:
			names.append(GameSession.item_display_name(partner_inventory[index]))
	if names.is_empty():
		return "없음"
	return ", ".join(names)


func _trade_my_items_text() -> String:
	if _trade_my_uids.is_empty():
		return "없음"
	var inventory: Array = GameSession.active_inventory()
	var names: Array = []
	for uid in _trade_my_uids:
		var index: int = GameSession.find_item_index(inventory, int(uid))
		if index >= 0:
			names.append(GameSession.item_display_name(inventory[index]))
	if names.is_empty():
		return "없음"
	return ", ".join(names)


func _refresh_trade_modal() -> void:
	if _trade_modal == null:
		return
	var character: Dictionary = GameSession.active_character()
	_trade_title.text = "1:1 거래 · %s" % _trade_partner
	_trade_my_panel_label.text = "내 제안 (%s)" % GameSession.character_name(character)
	_trade_my_hold_label.text = "보유 골드: %s G" % _format_gold(GameSession.active_gold())
	_trade_my_gold_label.text = "골드: %s G" % _format_gold(_trade_my_gold)
	_trade_my_items_label.text = "올린 아이템: %s" % _trade_my_items_text()
	var partner: Dictionary = GameSession.partner_state(_trade_partner)
	var partner_label := _trade_modal.find_child("TradePartnerPanelLabel", true, false) as Label
	if partner_label != null:
		partner_label.text = "상대 제안 (%s)" % _trade_partner
	_trade_partner_gold_label.text = "골드: %s G" % _format_gold(_trade_partner_gold)
	_trade_partner_items_label.text = "올린 아이템: %s" % _trade_partner_items_text()
	_trade_status_label.text = _trade_status
	_trade_gold_edit.editable = not _trade_locked
	_trade_gold_button.disabled = _trade_locked
	_trade_offer_button.disabled = _trade_locked
	var my_offer_empty: bool = _trade_my_gold <= 0 and _trade_my_uids.is_empty()
	_trade_lock_button.disabled = my_offer_empty and not _trade_locked
	_trade_lock_button.text = "🔓 잠금 해제" if _trade_locked else "잠금(Lock)"
	_trade_confirm_button.disabled = not (_trade_locked and _trade_partner_locked)
	if partner.is_empty():
		_trade_status_label.text = "거래 상대를 찾을 수 없습니다."
	_refresh_trade_picker()


func _refresh_trade_picker() -> void:
	if _trade_picker_panel == null or not _trade_picker_panel.visible:
		return
	_clear_container(_trade_picker_list)
	var inventory: Array = GameSession.active_inventory()
	if inventory.is_empty():
		var empty_label := _make_label("가방에 올릴 아이템이 없습니다.", 16, C_TEXT_DIM)
		_trade_picker_list.add_child(empty_label)
		return
	for item in inventory:
		var uid: int = int(item.get("uid", 0))
		var offered: bool = _trade_my_uids.has(uid)
		var prefix: String = "✓ " if offered else ""
		var button := _make_dark_button("TradePickButton_%d" % uid, "%s%s" % [prefix, GameSession.item_display_name(item)], 18, Vector2(0.0, 44.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = _trade_locked
		button.pressed.connect(_on_trade_pick_item.bind(uid))
		_trade_picker_list.add_child(button)
	_apply_touch_scrolls(_trade_modal)


func _on_trade_gold_pressed() -> void:
	_apply_trade_gold(_trade_gold_edit.text)


func _on_trade_gold_submitted(_text: String) -> void:
	_apply_trade_gold(_trade_gold_edit.text)


func _apply_trade_gold(raw_text: String) -> void:
	if _trade_locked:
		return
	var cleaned: String = raw_text.strip_edges().replace(",", "").replace(" ", "")
	if cleaned == "" or not cleaned.is_valid_int():
		_trade_status = "골드 금액을 숫자로 입력해 주세요."
		_refresh_trade_modal()
		return
	var amount: int = int(cleaned)
	if amount < 0:
		amount = 0
	var my_gold: int = GameSession.active_gold()
	if amount > my_gold:
		amount = my_gold
		_trade_status = "보유 골드까지만 올릴 수 있습니다. (%s G)" % _format_gold(my_gold)
	else:
		_trade_status = "제안에 %s G를 올렸습니다." % _format_gold(amount)
	_trade_my_gold = amount
	_refresh_trade_modal()


func _on_trade_offer_item_pressed() -> void:
	if _trade_locked:
		return
	_trade_picker_panel.visible = not _trade_picker_panel.visible
	_refresh_trade_modal()


func _on_trade_picker_close_pressed() -> void:
	_trade_picker_panel.visible = false


func _on_trade_pick_item(uid: int) -> void:
	if _trade_locked:
		return
	if _trade_my_uids.has(uid):
		_trade_my_uids.erase(uid)
		_trade_status = "제안에서 아이템을 뺐습니다."
	else:
		_trade_my_uids.append(uid)
		_trade_status = "제안에 아이템을 올렸습니다."
	# 고르기 목록의 버튼이 자기 자신을 지우는 일이 없도록 다음 프레임에 목록을 갱신한다.
	_refresh_trade_modal.call_deferred()


func _on_trade_lock_pressed() -> void:
	if _trade_locked:
		_trade_locked = false
		_trade_partner_locked = false
		_trade_status = "잠금을 해제했습니다."
		_refresh_trade_modal()
		return
	if _trade_my_gold <= 0 and _trade_my_uids.is_empty():
		_trade_status = "골드나 아이템을 먼저 제안에 올려 주세요."
		_refresh_trade_modal()
		return
	_trade_locked = true
	_trade_partner_locked = true
	_trade_status = "양쪽 잠금 완료 — [거래 확정(Confirm)]을 눌러 주세요."
	_refresh_trade_modal()


func _on_trade_confirm_pressed() -> void:
	if not (_trade_locked and _trade_partner_locked):
		return
	var result: Dictionary = GameSession.execute_trade(_trade_partner, _trade_my_gold, _trade_my_uids, _trade_partner_gold, _trade_partner_uids)
	if not bool(result.get("ok", false)):
		_trade_status = str(result.get("error", "거래에 실패했습니다."))
		_trade_locked = false
		_trade_partner_locked = false
		_refresh_trade_modal()
		return
	_last_trade_result = result
	var sent_items: String = _trade_my_items_text()
	var received_items: String = _trade_partner_items_text()
	var summary := "보낸 것: %s G + %s / 받은 것: %s G + %s" % [
		_format_gold(_trade_my_gold), sent_items, _format_gold(_trade_partner_gold), received_items
	]
	_append_chat("[시스템] %s님과 1:1 거래 완료! %s" % [_trade_partner, summary])
	var partner_actor: TownActor = _find_other_player_actor_by_name(_trade_partner)
	if partner_actor != null:
		partner_actor.say("거래 성사! 고맙습니다.", 4.0)
	if _player != null:
		_player.say("거래 완료!", 3.0)
	_trade_partner = ""
	_trade_my_gold = 0
	_trade_my_uids = []
	_trade_partner_gold = 0
	_trade_partner_uids = []
	_trade_locked = false
	_trade_partner_locked = false
	_trade_status = ""
	_close_all_modals()
	_refresh_hud()


func last_trade_result() -> Dictionary:
	return _last_trade_result


func trade_state() -> Dictionary:
	return {
		"partner": _trade_partner,
		"my_gold": _trade_my_gold,
		"my_uids": _trade_my_uids.duplicate(),
		"partner_gold": _trade_partner_gold,
		"partner_uids": _trade_partner_uids.duplicate(),
		"locked": _trade_locked,
		"partner_locked": _trade_partner_locked,
	}
