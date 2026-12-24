extends "res://scripts/Town.gd"

## KINGrpg 사냥터 — 슬라임(1~3) · 돼지(4~6) · 멧돼지(7~9) 서식지 (어나더던전식 필드 포탈로 이어지는 구역).
## Town.gd 의 HUD · ☰ 메뉴 모달(가방·스탯·도감·안내·설정) · 조이스틱 · 이동/충돌 · 발밑 타겟 링 ·
## 멀티터치를 그대로 상속받고, 사냥터 전용(몬스터 · 전투 · 자동사냥 · 필드 포탈 · EXP 바 · 몬스터 도감)만 다룬다.
##
## 진행 구조:
##   마을 사냥터 포탈 → 서식지 1 (슬라임 1 / 돼지 4 / 멧돼지 7)
##   각 서식지 1 ⇄ 2 ⇄ 3,  서식지 1 · 3 → 마을 귀환 포탈
##   맵 안 시안색 필드 포탈을 터치하면 이웃 서식지로 짧은 페이드와 함께 이동하고,
##   도착하면 되돌아가는 포탈 앞에 스폰된다. HP/EXP/레벨/골드/가방/도감(처치 수)은 GameSession 에 유지된다.

const TOWN_SCENE := "res://scenes/Town.tscn"
const ZONE_COUNT := 9
## 구역별 지역 레벨 — 사냥터 제작상인(제작상인) 등급 판정용.
## 1~9 = 현재 오픈 3구역(슬라임 Lv.1 · 돼지 Lv.5 · 멧돼지 Lv.10).
## 10~27 = 미래 구역 매핑(설원 Lv.30 · 황금 성채 Lv.35 · 용의 둥지 Lv.40 · 심연 균열 Lv.45 · 천공 신전 Lv.48 · 최종 결전장 Lv.50).
const ZONE_REGION_LEVEL := {
	1: 1, 2: 1, 3: 1, 4: 5, 5: 5, 6: 5, 7: 10, 8: 10, 9: 10,
	10: 30, 11: 30, 12: 30, 13: 35, 14: 35, 15: 35, 16: 40, 17: 40, 18: 40,
	19: 45, 20: 45, 21: 45, 22: 48, 23: 48, 24: 48, 25: 50, 26: 50, 27: 50,
}
## Lv.48 보스 전용 드랍 구역 번호 — 11(천공 신전) · 12(최종 결전장).
const FIELD_48_REGION_NUMBERS := [11, 12]
## 사냥터 제작상인 표기 — 등급별 제목·안내.
const FIELD_CRAFTER_TITLES := {"field_30": "30제 제작상인", "field_40": "40제 제작상인"}
const FIELD_CRAFTER_LEVEL_LABELS := {"field_30": "Lv.30", "field_40": "Lv.40"}
## 533 논리 좌표(맵 에셋과 같은 격자) → 3200 월드 좌표 (2× 확장 맵).
const HUNT_SCALE := 3200.0 / 533.0

## 기본 근접 공격 사거리 — 워리어/노비스(검 휘두름).
const ATTACK_RANGE := 125.0
## 원거리 공격 사거리 — 레인저(활 화살) · 메이지(매직미사일).
const RANGED_ATTACK_RANGE := 360.0
## 직업별 공격 간격(초/공격) — 사용자 지정: 전사·노비스 1.2초 · 궁수 1.7초 · 법사 2.2초에 1번.
## (초당 공격 횟수 APS 가 아니라 '한 번 공격하고 다음 공격까지 기다리는 초'다.)
const CLASS_ATTACK_INTERVAL := {"warrior": 1.2, "novice": 1.2, "ranger": 1.7, "mage": 2.2}
## 직업별 기본 공격 스타일 — melee(검) · bow(활+화살) · magic(지팡이+매직미사일).
const CLASS_ATTACK_STYLE := {"warrior": "melee", "novice": "melee", "ranger": "bow", "mage": "magic"}
## ---------------------------------------------------------------------------
## v18 직업별 스킬 21종 밸런스 — SkillData.BALANCE 한 상수 테이블(임시값 — 사용자 미정)
## ---------------------------------------------------------------------------
## 임시값 — 사용자 미정, 밸런스 확정 시 SkillData.BALANCE 표만 바꾸면 된다.
## 사용자 지시로 쿨타임 · MP 소모 · 지속시간 · 회복량 등을 임시로 정해 스킬 설명란에 표시한다.
## 단계별 수치(1~4단)도 같은 표 안의 배열 임시값이다.
var SKILL_BALANCE: Dictionary = SkillDataScript.BALANCE
## 스킬 슬롯 4칸 × 2페이지 = 8칸 UI — 화면 오른쪽 아래 액션 패드 바로 위.
## 슬롯 영역을 좌우로 드래그하면 페이지가 넘어가고, 소모품이 끼어 있으면 터치 시 소모품 우선.
const SKILL_SLOT_SIZE := 62.0
const SKILL_SLOT_GAP := 8.0
const SKILL_BAR_RIGHT_MARGIN := 16.0
const SKILL_BAR_BOTTOM := 442.0
const SKILL_PAGE_LABEL_H := 16.0
const SKILL_DRAG_THRESHOLD := 24.0
const POISON_TICK_INTERVAL := 1.0
const DASH_STEP := 10.0
const DASH_HIT_RANGE := 72.0
## 기본(전사) 공격 간격 — 직업별 공격력 계수의 기준값. 더 느린 직업일수록 한 방이 그만큼 무겁다.
const ATTACK_COOLDOWN := 1.2
const MONSTER_ATTACK_RANGE := 100.0
## 자동 접근은 공격 사거리의 이 비율 안에 들어오면 멈추고 공격한다.
const APPROACH_STOP_RATIO := 0.82
const AGGRO_DURATION := 4.0
const AGGRO_CHASE_LIMIT := 620.0
const MONSTER_RESPAWN_MIN := 5.0
const MONSTER_RESPAWN_MAX := 8.0
const NAMED_RESPAWN_TIME := 20.0
const AUTO_HUNT_LOW_HP_RATIO := 0.25
const PLAYER_KNOCKBACK_SPEED := 380.0
const MONSTER_KNOCKBACK_SPEED := 270.0
const MONSTER_SPEED_SCALE := 1.4
const ROAM_RADIUS := 220.0
const DEATH_RETURN_DELAY := 0.9
const DEATH_REVIVE_HP_RATIO := 0.5
const SPAWN_MARGIN_FROM_PLAYER := 240.0

## ---------------------------------------------------------------------------
## 사냥터 PK — 라이벌 = 같은 서식지에 접속 중인 실제 플레이어 (가짜 AI 없음)
## ---------------------------------------------------------------------------
## 마을은 안전 지대, 사냥터에만 PK 가 가능하다. 프레즌스로 동기화된 실제 접속자가
## 같은 구역(hunt_<zone>)에 있으면 _rivals 로 나타나고, 없으면 아무도 없다.
const RIVAL_RESPAWN_TIME := 15.0
const RIVAL_AGGRO_DURATION := 6.0
const RIVAL_CHASE_LIMIT := 520.0
const RIVAL_ATTACK_RANGE := 96.0
const RIVAL_ATTACK_INTERVAL := 1.6
const RIVAL_CHASE_SPEED := 117.0
const RIVAL_KNOCKBACK_SPEED := 280.0

## 슬라임 종족 — 기본(초록) → 진화 1(뿔 · 독) → 진화 2(날개) → 네임드(왕슬라임).
## 외형(실루엣)과 능력치 · 보상이 단계별로 다르다.
const SPECIES := {
	"slime_green": {
		"name": "초록 슬라임", "sprite": "monster_slime_green", "tier": "기본",
		"level": 1, "max_hp": 96, "atk": 7, "def": 1, "exp": 22, "gold": 10,
		"speed": 46.0, "scale": 1.0, "attack_interval": 1.7,
		"drops": [{"id": "slime_gel", "chance": 0.50, "count": 1}, {"id": "potion_hp", "chance": 0.08, "count": 1}],
		"desc": "이끼 숲 입구의 평범한 몽글몽글 기본 슬라임.",
	},
	"slime_horn": {
		"name": "뿔 슬라임", "sprite": "monster_slime_horn", "tier": "진화 1",
		"level": 2, "max_hp": 100, "atk": 11, "def": 2, "exp": 28, "gold": 16,
		"speed": 52.0, "scale": 1.08, "attack_interval": 1.6,
		"drops": [{"id": "blue_gel", "chance": 0.50, "count": 1}, {"id": "slime_gel", "chance": 0.25, "count": 1}, {"id": "potion_hp", "chance": 0.12, "count": 1}],
		"desc": "뿔과 팔, 배 등껍질이 돋은 한 단계 진화한 슬라임.",
	},
	"slime_poison": {
		"name": "독 슬라임", "sprite": "monster_slime_poison", "tier": "진화 1",
		"level": 3, "max_hp": 104, "atk": 13, "def": 2, "exp": 38, "gold": 22,
		"speed": 48.0, "scale": 1.05, "attack_interval": 1.6,
		"drops": [{"id": "poison_gel", "chance": 0.50, "count": 1}, {"id": "potion_hp", "chance": 0.14, "count": 1}],
		"desc": "등가시와 독 방울을 단 진화 슬라임. 찡긋 웃는 얼굴이 수상하다.",
	},
	"slime_wing": {
		"name": "날개 슬라임", "sprite": "monster_slime_wing", "tier": "진화 2",
		"level": 4, "max_hp": 168, "atk": 20, "def": 4, "exp": 60, "gold": 35,
		"speed": 58.0, "scale": 1.2, "attack_interval": 1.5,
		"drops": [{"id": "dark_gel", "chance": 0.55, "count": 1}, {"id": "poison_gel", "chance": 0.20, "count": 1}, {"id": "potion_mp", "chance": 0.12, "count": 1}],
		"desc": "박쥐날개와 이마 룬이 빛나는 최상위 진화 슬라임.",
	},
	"slime_king": {
		"name": "왕슬라임", "sprite": "monster_slime_king", "tier": "네임드",
		"level": 5, "max_hp": 440, "atk": 29, "def": 6, "exp": 270, "gold": 110,
		"speed": 36.0, "scale": 1.55, "attack_interval": 1.9, "named": true,
		"drops": [{"id": "slime_crown", "chance": 1.00, "count": 1}, {"id": "dark_gel", "chance": 1.00, "count": 2}, {"id": "potion_hp", "chance": 0.60, "count": 1}, {"id": "warrior_weapon_u5", "chance": 0.10, "count": 1}, {"id": "ranger_weapon_u5", "chance": 0.10, "count": 1}, {"id": "mage_weapon_u5", "chance": 0.10, "count": 1}, {"id": "warrior_helmet_u5", "chance": 0.10, "count": 1}, {"id": "ranger_helmet_u5", "chance": 0.10, "count": 1}, {"id": "mage_helmet_u5", "chance": 0.10, "count": 1}, {"id": "warrior_armor_u5", "chance": 0.10, "count": 1}, {"id": "ranger_armor_u5", "chance": 0.10, "count": 1}, {"id": "mage_armor_u5", "chance": 0.10, "count": 1}, {"id": "warrior_gloves_u5", "chance": 0.10, "count": 1}, {"id": "ranger_gloves_u5", "chance": 0.10, "count": 1}, {"id": "mage_gloves_u5", "chance": 0.10, "count": 1}, {"id": "warrior_boots_u5", "chance": 0.10, "count": 1}, {"id": "ranger_boots_u5", "chance": 0.10, "count": 1}, {"id": "mage_boots_u5", "chance": 0.10, "count": 1}],
		"desc": "황금 왕관을 쓴 네임드 슬라임. 서식지 3 안쪽 호숫가를 지킨다.",
	},
	# --- 돼지 서식지 (Lv.5~10) — 기본 → 진화 1 → 진화 2 → 네임드 ---
	"pig_pink": {
		"name": "분홍 돼지", "sprite": "monster_pig_pink", "tier": "기본",
		"level": 5, "max_hp": 250, "atk": 24, "def": 4, "exp": 65, "gold": 38,
		"speed": 48.0, "scale": 1.0, "attack_interval": 1.7,
		"drops": [{"id": "pig_fur", "chance": 0.55, "count": 1}, {"id": "potion_hp", "chance": 0.10, "count": 1}],
		"desc": "초원 돼지우리의 분홍빛 꼬마 돼지. 삐죽 귀와 돌돌 꼬리가 귀엽다.",
	},
	"pig_spotted": {
		"name": "점박이 돼지", "sprite": "monster_pig_spotted", "tier": "진화 1",
		"level": 7, "max_hp": 270, "atk": 32, "def": 6, "exp": 80, "gold": 55,
		"speed": 50.0, "scale": 1.12, "attack_interval": 1.65,
		"drops": [{"id": "pig_spotted_hide", "chance": 0.52, "count": 1}, {"id": "pig_fur", "chance": 0.25, "count": 1}, {"id": "potion_hp", "chance": 0.12, "count": 1}],
		"desc": "점박이 무늬와 도톰한 몸집, 날카로운 이빨이 자란 진화 1 돼지.",
	},
	"pig_armor": {
		"name": "흙갑옷 돼지", "sprite": "monster_pig_armor", "tier": "진화 2",
		"level": 8, "max_hp": 280, "atk": 46, "def": 8, "exp": 95, "gold": 75,
		"speed": 44.0, "scale": 1.28, "attack_interval": 1.75,
		"drops": [{"id": "pig_mud_plate", "chance": 0.55, "count": 1}, {"id": "pig_spotted_hide", "chance": 0.20, "count": 1}, {"id": "potion_hp", "chance": 0.14, "count": 1}],
		"desc": "말라붙은 흙 투구와 갑옷을 두른 거대 돼지. 들이받기가 묵직하다.",
	},
	"pig_king": {
		"name": "황금 돼지", "sprite": "monster_pig_king", "tier": "네임드",
		"level": 10, "max_hp": 620, "atk": 60, "def": 14, "exp": 430, "gold": 255,
		"speed": 38.0, "scale": 1.55, "attack_interval": 1.9, "named": true,
		"drops": [{"id": "golden_piggy", "chance": 1.00, "count": 1}, {"id": "pig_mud_plate", "chance": 1.00, "count": 2}, {"id": "potion_hp", "chance": 0.60, "count": 1}, {"id": "warrior_weapon_u5", "chance": 0.07, "count": 1}, {"id": "ranger_weapon_u5", "chance": 0.07, "count": 1}, {"id": "mage_weapon_u5", "chance": 0.07, "count": 1}, {"id": "warrior_helmet_u5", "chance": 0.07, "count": 1}, {"id": "ranger_helmet_u5", "chance": 0.07, "count": 1}, {"id": "mage_helmet_u5", "chance": 0.07, "count": 1}, {"id": "warrior_armor_u5", "chance": 0.07, "count": 1}, {"id": "ranger_armor_u5", "chance": 0.07, "count": 1}, {"id": "mage_armor_u5", "chance": 0.07, "count": 1}, {"id": "warrior_gloves_u5", "chance": 0.07, "count": 1}, {"id": "ranger_gloves_u5", "chance": 0.07, "count": 1}, {"id": "mage_gloves_u5", "chance": 0.07, "count": 1}, {"id": "warrior_boots_u5", "chance": 0.07, "count": 1}, {"id": "ranger_boots_u5", "chance": 0.07, "count": 1}, {"id": "mage_boots_u5", "chance": 0.07, "count": 1}, {"id": "knight_longsword", "chance": 0.10, "count": 1}, {"id": "wind_composite_bow", "chance": 0.10, "count": 1}, {"id": "rune_staff", "chance": 0.10, "count": 1}, {"id": "iron_helmet", "chance": 0.10, "count": 1}, {"id": "chain_armor", "chance": 0.10, "count": 1}, {"id": "steel_gauntlets", "chance": 0.10, "count": 1}, {"id": "light_battle_boots", "chance": 0.10, "count": 1}, {"id": "ranger_helmet_u10", "chance": 0.10, "count": 1}, {"id": "ranger_armor_u10", "chance": 0.10, "count": 1}, {"id": "ranger_gloves_u10", "chance": 0.10, "count": 1}, {"id": "ranger_boots_u10", "chance": 0.10, "count": 1}, {"id": "mage_helmet_u10", "chance": 0.10, "count": 1}, {"id": "mage_armor_u10", "chance": 0.10, "count": 1}, {"id": "mage_gloves_u10", "chance": 0.10, "count": 1}, {"id": "mage_boots_u10", "chance": 0.10, "count": 1}],
		"desc": "황금 왕관과 금화 오라를 두른 네임드 돼지. 서식지 3 북쪽 마당을 지킨다.",
	},
	# --- 멧돼지 서식지 (Lv.10~15) — 기본 → 진화 1 → 진화 2 → 네임드 ---
	"boar_basic": {
		"name": "멧돼지", "sprite": "monster_boar", "tier": "기본",
		"level": 10, "max_hp": 420, "atk": 53, "def": 11, "exp": 110, "gold": 85,
		"speed": 52.0, "scale": 1.02, "attack_interval": 1.65,
		"drops": [{"id": "boar_bristle", "chance": 0.55, "count": 1}, {"id": "potion_hp", "chance": 0.10, "count": 1}],
		"desc": "흙먼지 벌판을 달리는 갈색 멧돼지. 작은 엄니를 드러내고 돌진한다.",
	},
	"boar_tusk": {
		"name": "엄니 멧돼지", "sprite": "monster_boar_tusk", "tier": "진화 1",
		"level": 12, "max_hp": 430, "atk": 68, "def": 15, "exp": 135, "gold": 125,
		"speed": 54.0, "scale": 1.18, "attack_interval": 1.6,
		"drops": [{"id": "boar_tusk", "chance": 0.55, "count": 1}, {"id": "boar_bristle", "chance": 0.25, "count": 1}, {"id": "potion_hp", "chance": 0.12, "count": 1}],
		"desc": "거대한 엄니와 갈기가 돋은 진화 1 멧돼지. 돌진 사거리가 길다.",
	},
	"boar_armor": {
		"name": "철갑 멧돼지", "sprite": "monster_boar_armor", "tier": "진화 2",
		"level": 13, "max_hp": 425, "atk": 82, "def": 18, "exp": 170, "gold": 185,
		"speed": 44.0, "scale": 1.32, "attack_interval": 1.75,
		"drops": [{"id": "boar_red_mane", "chance": 0.55, "count": 1}, {"id": "boar_tusk", "chance": 0.22, "count": 1}, {"id": "potion_mp", "chance": 0.12, "count": 1}],
		"desc": "판금 갑옷과 등 가시를 두른 중갑 멧돼지. 붉은 눈이 번뜩인다.",
	},
	"boar_king": {
		"name": "대왕 멧돼지", "sprite": "monster_boar_king", "tier": "네임드",
		"level": 15, "max_hp": 980, "atk": 105, "def": 26, "exp": 765, "gold": 370,
		"speed": 40.0, "scale": 1.55, "attack_interval": 1.9, "named": true,
		"drops": [{"id": "king_boar_tusk", "chance": 1.00, "count": 1}, {"id": "boar_red_mane", "chance": 1.00, "count": 2}, {"id": "potion_hp", "chance": 0.60, "count": 1}, {"id": "knight_longsword", "chance": 0.12, "count": 1}, {"id": "wind_composite_bow", "chance": 0.12, "count": 1}, {"id": "rune_staff", "chance": 0.12, "count": 1}, {"id": "iron_helmet", "chance": 0.12, "count": 1}, {"id": "chain_armor", "chance": 0.12, "count": 1}, {"id": "steel_gauntlets", "chance": 0.12, "count": 1}, {"id": "light_battle_boots", "chance": 0.12, "count": 1}, {"id": "ranger_helmet_u10", "chance": 0.12, "count": 1}, {"id": "ranger_armor_u10", "chance": 0.12, "count": 1}, {"id": "ranger_gloves_u10", "chance": 0.12, "count": 1}, {"id": "ranger_boots_u10", "chance": 0.12, "count": 1}, {"id": "mage_helmet_u10", "chance": 0.12, "count": 1}, {"id": "mage_armor_u10", "chance": 0.12, "count": 1}, {"id": "mage_gloves_u10", "chance": 0.12, "count": 1}, {"id": "mage_boots_u10", "chance": 0.12, "count": 1}],
		"desc": "황금 엄니와 왕관, 붉은 갈기와 오라를 두른 네임드 멧돼지. 숲속 소굴 깊은 곳을 지킨다.",
	},
}

const CODEX_GROUPS := [
	{"id": "slime", "title": "🌿 슬라임 서식지", "species": ["slime_green", "slime_horn", "slime_poison", "slime_wing", "slime_king"]},
	{"id": "pig", "title": "🐖 돼지 서식지", "species": ["pig_pink", "pig_spotted", "pig_armor", "pig_king"]},
	{"id": "boar", "title": "🐗 멧돼지 서식지", "species": ["boar_basic", "boar_tusk", "boar_armor", "boar_king"]},
]

const CODEX_ORDER := ["slime_green", "slime_horn", "slime_poison", "slime_wing", "slime_king", "pig_pink", "pig_spotted", "pig_armor", "pig_king", "boar_basic", "boar_tusk", "boar_armor", "boar_king"]

## 서식지 3종 — 맵 에셋(hunting_field_N.png)과 같은 533 논리 격자 좌표로 충돌 · 포탈 · 몬스터 홈을 정의한다.
## 일반 몬스터 스폰은 2026-12-23 사용자 요청("몬스터분포는 지금은 4배로 늘려줘")으로 기존 수의 4배 — 맵 전체에 균등 배치, 네임드(왕슬라임 · 황금 돼지 · 대왕 멧돼지)는 서식지 3에 1마리 유지.
const ZONES := {
	1: {
		"name": "슬라임 서식지 1",
		"subtitle": "이끼 숲 입구 · 초보자 사냥터",
		"short": "이끼 숲 입구",
		"map": "res://assets/maps/hunting_field_1.png",
		"walk": [[95, 350, 345, 125], [70, 120, 110, 260], [350, 110, 100, 280], [70, 70, 380, 70]],
		"block": [[180, 140, 170, 210], [138, 396, 28, 24], [386, 412, 26, 16], [394, 180, 22, 20]],
		"portals": [
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_2", "kind": "zone", "target": 2, "title": "포탈", "target_name": "슬라임 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 108), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "slime_green", "home": Vector2(330.8, 374.7)},
			{"type": "slime_green", "home": Vector2(372.2, 210.7)},
			{"type": "slime_green", "home": Vector2(352.7, 81.9)},
			{"type": "slime_green", "home": Vector2(146.3, 145.9)},
			{"type": "slime_green", "home": Vector2(408.3, 394.8)},
			{"type": "slime_green", "home": Vector2(404.2, 270.8)},
			{"type": "slime_green", "home": Vector2(243.6, 365.2)},
			{"type": "slime_green", "home": Vector2(98.8, 271.7)},
			{"type": "slime_green", "home": Vector2(206.7, 88.4)},
			{"type": "slime_green", "home": Vector2(149.9, 267.7)},
			{"type": "slime_green", "home": Vector2(204.1, 451)},
			{"type": "slime_green", "home": Vector2(365.6, 323.8)},
			{"type": "slime_green", "home": Vector2(83.5, 348.3)},
			{"type": "slime_green", "home": Vector2(82.1, 183.2)},
			{"type": "slime_green", "home": Vector2(406.6, 446.6)},
			{"type": "slime_green", "home": Vector2(166.4, 194.9)},
			{"type": "slime_green", "home": Vector2(201.9, 396)},
			{"type": "slime_green", "home": Vector2(433.9, 322.3)},
			{"type": "slime_green", "home": Vector2(87.1, 131.5)},
			{"type": "slime_green", "home": Vector2(306.3, 421.4)},
			{"type": "slime_green", "home": Vector2(122.5, 426.7)},
			{"type": "slime_green", "home": Vector2(144, 349.9)},
			{"type": "slime_green", "home": Vector2(117.7, 86)},
			{"type": "slime_green", "home": Vector2(429.5, 155.9)},
			{"type": "slime_green", "home": Vector2(424, 214.8)},
			{"type": "slime_green", "home": Vector2(295, 85.1)},
			{"type": "slime_green", "home": Vector2(412.4, 92.8)},
			{"type": "slime_green", "home": Vector2(356.4, 455.4)},
		],
	},
	2: {
		"name": "슬라임 서식지 2",
		"subtitle": "안개 습지대 · 진화한 슬라임",
		"short": "안개 습지대",
		"map": "res://assets/maps/hunting_field_2.png",
		"walk": [[70, 360, 190, 115], [150, 190, 190, 130], [360, 70, 110, 130], [320, 330, 140, 120], [210, 300, 50, 70], [325, 170, 60, 46], [340, 290, 60, 50]],
		"block": [[382, 372, 72, 64]],
		"portals": [
			{"id": "to_zone_1", "kind": "zone", "target": 1, "title": "포탈", "target_name": "슬라임 서식지 1", "tag": "[필드 포탈]", "pos": Vector2(140, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_3", "kind": "zone", "target": 3, "title": "포탈", "target_name": "슬라임 서식지 3", "tag": "[필드 포탈]", "pos": Vector2(408, 104), "spawn_offset": Vector2(0, 26)},
		],
		"spawns": [
			{"type": "slime_green", "home": Vector2(104, 377.7)},
			{"type": "slime_green", "home": Vector2(323.2, 244.7)},
			{"type": "slime_green", "home": Vector2(215.4, 219.8)},
			{"type": "slime_green", "home": Vector2(165.3, 214.3)},
			{"type": "slime_green", "home": Vector2(427.8, 169.5)},
			{"type": "slime_green", "home": Vector2(270.1, 215.8)},
			{"type": "slime_green", "home": Vector2(197.6, 398.5)},
			{"type": "slime_green", "home": Vector2(335.7, 424.3)},
			{"type": "slime_horn", "home": Vector2(229.1, 346.3)},
			{"type": "slime_horn", "home": Vector2(167.9, 288.5)},
			{"type": "slime_horn", "home": Vector2(281.3, 259.9)},
			{"type": "slime_horn", "home": Vector2(389.5, 187.6)},
			{"type": "slime_horn", "home": Vector2(378.9, 142.3)},
			{"type": "slime_horn", "home": Vector2(264, 293.2)},
			{"type": "slime_horn", "home": Vector2(89, 446.1)},
			{"type": "slime_horn", "home": Vector2(304.3, 216.9)},
			{"type": "slime_horn", "home": Vector2(195.9, 430.4)},
			{"type": "slime_horn", "home": Vector2(219.6, 261.8)},
			{"type": "slime_horn", "home": Vector2(225.6, 456.3)},
			{"type": "slime_horn", "home": Vector2(416, 342.6)},
			{"type": "slime_horn", "home": Vector2(368, 419.7)},
			{"type": "slime_horn", "home": Vector2(177.8, 456.8)},
			{"type": "slime_horn", "home": Vector2(345.9, 192.5)},
			{"type": "slime_horn", "home": Vector2(156.2, 375.7)},
			{"type": "slime_poison", "home": Vector2(86.3, 401.7)},
			{"type": "slime_poison", "home": Vector2(239.7, 396.7)},
			{"type": "slime_poison", "home": Vector2(174.5, 244.4)},
			{"type": "slime_poison", "home": Vector2(299.4, 288.2)},
			{"type": "slime_poison", "home": Vector2(441.2, 87.1)},
			{"type": "slime_poison", "home": Vector2(208.4, 294.7)},
			{"type": "slime_poison", "home": Vector2(371, 314.6)},
			{"type": "slime_poison", "home": Vector2(346.4, 373.5)},
		],
	},
	3: {
		"name": "슬라임 서식지 3",
		"subtitle": "지하 동굴 거대 연못 · 최상위 서식지",
		"short": "지하 동굴 거대 연못",
		"map": "res://assets/maps/hunting_field_3.png",
		"walk": [[70, 360, 395, 120], [70, 65, 395, 95], [70, 140, 90, 240], [375, 140, 90, 240]],
		"block": [[160, 155, 215, 195], [74, 384, 30, 26], [415, 85, 32, 26]],
		"portals": [
			{"id": "to_zone_2", "kind": "zone", "target": 2, "title": "포탈", "target_name": "슬라임 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 28)},
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(118, 446), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "slime_wing", "home": Vector2(137.6, 294.6)},
			{"type": "slime_wing", "home": Vector2(137.7, 183.7)},
			{"type": "slime_wing", "home": Vector2(444.1, 453.7)},
			{"type": "slime_wing", "home": Vector2(444.8, 138.3)},
			{"type": "slime_wing", "home": Vector2(158.4, 427.1)},
			{"type": "slime_wing", "home": Vector2(283.5, 379.2)},
			{"type": "slime_wing", "home": Vector2(83.7, 287.6)},
			{"type": "slime_wing", "home": Vector2(140.4, 349.7)},
			{"type": "slime_wing", "home": Vector2(287.7, 82.6)},
			{"type": "slime_wing", "home": Vector2(396.8, 214.8)},
			{"type": "slime_wing", "home": Vector2(451.4, 189.6)},
			{"type": "slime_wing", "home": Vector2(344.8, 446.5)},
			{"type": "slime_wing", "home": Vector2(267.8, 143.3)},
			{"type": "slime_wing", "home": Vector2(417.7, 295.5)},
			{"type": "slime_wing", "home": Vector2(202.6, 88.9)},
			{"type": "slime_wing", "home": Vector2(228.3, 451.2)},
			{"type": "slime_wing", "home": Vector2(90.4, 144)},
			{"type": "slime_wing", "home": Vector2(345.9, 91.9)},
			{"type": "slime_wing", "home": Vector2(213.6, 371)},
			{"type": "slime_wing", "home": Vector2(105.6, 87.8)},
			{"type": "slime_wing", "home": Vector2(111.9, 236.7)},
			{"type": "slime_wing", "home": Vector2(384.5, 138.4)},
			{"type": "slime_wing", "home": Vector2(170.7, 136.1)},
			{"type": "slime_wing", "home": Vector2(405.2, 378.3)},
			{"type": "slime_king", "home": Vector2(266, 122)},
		],
	},
	# --- 돼지 서식지 (Lv.5~10) ---
	4: {
		"name": "돼지 서식지 1",
		"subtitle": "초원 돼지우리 · 흙마당",
		"short": "초원 돼지우리 · 흙마당",
		"map": "res://assets/maps/hunting_pig_1.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[140, 150, 150, 130], [388, 350, 64, 72], [78, 390, 64, 42]],
		"portals": [
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_5", "kind": "zone", "target": 5, "title": "포탈", "target_name": "돼지 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 108), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "pig_pink", "home": Vector2(441.1, 449.8)},
			{"type": "pig_pink", "home": Vector2(414.1, 138.1)},
			{"type": "pig_pink", "home": Vector2(322.3, 455.2)},
			{"type": "pig_pink", "home": Vector2(86.8, 92)},
			{"type": "pig_pink", "home": Vector2(329.5, 86.3)},
			{"type": "pig_pink", "home": Vector2(150.3, 455.6)},
			{"type": "pig_pink", "home": Vector2(448.8, 183.7)},
			{"type": "pig_pink", "home": Vector2(438.4, 82.1)},
			{"type": "pig_pink", "home": Vector2(229.5, 130)},
			{"type": "pig_pink", "home": Vector2(85.8, 457.2)},
			{"type": "pig_pink", "home": Vector2(96.9, 262.1)},
			{"type": "pig_pink", "home": Vector2(383.4, 239.1)},
			{"type": "pig_pink", "home": Vector2(344.8, 369.7)},
			{"type": "pig_pink", "home": Vector2(147.1, 81.7)},
			{"type": "pig_pink", "home": Vector2(347.9, 185.5)},
			{"type": "pig_pink", "home": Vector2(256.8, 294.5)},
			{"type": "pig_pink", "home": Vector2(82.1, 181.9)},
			{"type": "pig_pink", "home": Vector2(383.6, 85.1)},
			{"type": "pig_pink", "home": Vector2(434.3, 270.6)},
			{"type": "pig_pink", "home": Vector2(334.2, 275.2)},
			{"type": "pig_pink", "home": Vector2(372.5, 418.7)},
			{"type": "pig_pink", "home": Vector2(83.3, 339.9)},
			{"type": "pig_pink", "home": Vector2(245.8, 377.8)},
			{"type": "pig_pink", "home": Vector2(226.4, 457.3)},
			{"type": "pig_pink", "home": Vector2(166.3, 377.4)},
			{"type": "pig_pink", "home": Vector2(182.5, 316.8)},
			{"type": "pig_pink", "home": Vector2(390.4, 326.7)},
			{"type": "pig_pink", "home": Vector2(150.9, 134.7)},
		],
	},
	5: {
		"name": "돼지 서식지 2",
		"subtitle": "과수원 진흙 목욕탕 · 울타리 밭",
		"short": "과수원 진흙 목욕탕",
		"map": "res://assets/maps/hunting_pig_2.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[170, 160, 195, 150], [80, 360, 105, 55], [385, 190, 58, 54]],
		"portals": [
			{"id": "to_zone_4", "kind": "zone", "target": 4, "title": "포탈", "target_name": "돼지 서식지 1", "tag": "[필드 포탈]", "pos": Vector2(140, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_6", "kind": "zone", "target": 6, "title": "포탈", "target_name": "돼지 서식지 3", "tag": "[필드 포탈]", "pos": Vector2(408, 104), "spawn_offset": Vector2(0, 26)},
		],
		"spawns": [
			{"type": "pig_pink", "home": Vector2(226.7, 455.2)},
			{"type": "pig_pink", "home": Vector2(434.3, 271.2)},
			{"type": "pig_pink", "home": Vector2(456.3, 109.3)},
			{"type": "pig_pink", "home": Vector2(427.7, 322.6)},
			{"type": "pig_pink", "home": Vector2(104.4, 259.7)},
			{"type": "pig_pink", "home": Vector2(296.2, 88)},
			{"type": "pig_pink", "home": Vector2(202.9, 393.7)},
			{"type": "pig_pink", "home": Vector2(235.4, 88.9)},
			{"type": "pig_spotted", "home": Vector2(180.2, 79.4)},
			{"type": "pig_spotted", "home": Vector2(170.4, 342.5)},
			{"type": "pig_spotted", "home": Vector2(276.5, 325.8)},
			{"type": "pig_spotted", "home": Vector2(354.3, 141.1)},
			{"type": "pig_spotted", "home": Vector2(122.4, 163.7)},
			{"type": "pig_spotted", "home": Vector2(176, 142.5)},
			{"type": "pig_spotted", "home": Vector2(299.3, 441.3)},
			{"type": "pig_spotted", "home": Vector2(328.9, 352)},
			{"type": "pig_spotted", "home": Vector2(92.1, 317.6)},
			{"type": "pig_spotted", "home": Vector2(340.8, 416)},
			{"type": "pig_spotted", "home": Vector2(399.3, 160.4)},
			{"type": "pig_spotted", "home": Vector2(219.7, 324.3)},
			{"type": "pig_spotted", "home": Vector2(83.4, 92.5)},
			{"type": "pig_spotted", "home": Vector2(258.4, 394.2)},
			{"type": "pig_spotted", "home": Vector2(382.2, 444.3)},
			{"type": "pig_spotted", "home": Vector2(267.1, 129.7)},
			{"type": "pig_spotted", "home": Vector2(88, 455.7)},
			{"type": "pig_spotted", "home": Vector2(353.5, 91.7)},
			{"type": "pig_spotted", "home": Vector2(150, 297.2)},
			{"type": "pig_spotted", "home": Vector2(91.5, 207.6)},
			{"type": "pig_spotted", "home": Vector2(442.4, 449.9)},
			{"type": "pig_spotted", "home": Vector2(131.2, 105.5)},
			{"type": "pig_spotted", "home": Vector2(431.3, 371.5)},
			{"type": "pig_spotted", "home": Vector2(368.9, 323.7)},
		],
	},
	6: {
		"name": "돼지 서식지 3",
		"subtitle": "황금 돼지 왕의 마당 · 최상위 서식지",
		"short": "황금 돼지 왕의 마당",
		"map": "res://assets/maps/hunting_pig_3.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[160, 155, 215, 195], [78, 360, 48, 38], [400, 85, 42, 36]],
		"portals": [
			{"id": "to_zone_5", "kind": "zone", "target": 5, "title": "포탈", "target_name": "돼지 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 28)},
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(118, 446), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "pig_armor", "home": Vector2(444, 138.9)},
			{"type": "pig_armor", "home": Vector2(168.1, 453.8)},
			{"type": "pig_armor", "home": Vector2(82.4, 191.4)},
			{"type": "pig_armor", "home": Vector2(119.5, 140.6)},
			{"type": "pig_armor", "home": Vector2(261.1, 141.3)},
			{"type": "pig_armor", "home": Vector2(313.8, 366.9)},
			{"type": "pig_armor", "home": Vector2(445.2, 193.9)},
			{"type": "pig_armor", "home": Vector2(345.4, 427.6)},
			{"type": "pig_armor", "home": Vector2(216.2, 428.9)},
			{"type": "pig_armor", "home": Vector2(177.5, 85.6)},
			{"type": "pig_armor", "home": Vector2(259.4, 80.8)},
			{"type": "pig_armor", "home": Vector2(387.2, 287.9)},
			{"type": "pig_armor", "home": Vector2(118.5, 240.7)},
			{"type": "pig_armor", "home": Vector2(88.6, 91.6)},
			{"type": "pig_armor", "home": Vector2(441, 351.3)},
			{"type": "pig_armor", "home": Vector2(89.1, 300.2)},
			{"type": "pig_armor", "home": Vector2(451.3, 286.2)},
			{"type": "pig_armor", "home": Vector2(456.2, 425.8)},
			{"type": "pig_armor", "home": Vector2(395, 214.2)},
			{"type": "pig_armor", "home": Vector2(250.8, 367)},
			{"type": "pig_armor", "home": Vector2(331.2, 138)},
			{"type": "pig_armor", "home": Vector2(162.6, 377.4)},
			{"type": "pig_armor", "home": Vector2(145.8, 191.4)},
			{"type": "pig_armor", "home": Vector2(355.1, 84.3)},
			{"type": "pig_king", "home": Vector2(266, 122)},
		],
	},
	# --- 멧돼지 서식지 (Lv.10~15) ---
	7: {
		"name": "멧돼지 서식지 1",
		"subtitle": "흙먼지 벌판 · 마른 풀",
		"short": "흙먼지 벌판",
		"map": "res://assets/maps/hunting_boar_1.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[160, 170, 180, 140], [390, 350, 60, 68], [78, 385, 62, 44]],
		"portals": [
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_8", "kind": "zone", "target": 8, "title": "포탈", "target_name": "멧돼지 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 108), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "boar_basic", "home": Vector2(86.5, 455.8)},
			{"type": "boar_basic", "home": Vector2(437.3, 453.6)},
			{"type": "boar_basic", "home": Vector2(234.5, 134.4)},
			{"type": "boar_basic", "home": Vector2(402.1, 321.5)},
			{"type": "boar_basic", "home": Vector2(164.9, 428.1)},
			{"type": "boar_basic", "home": Vector2(298.6, 144.4)},
			{"type": "boar_basic", "home": Vector2(406.6, 136.6)},
			{"type": "boar_basic", "home": Vector2(142.5, 133.5)},
			{"type": "boar_basic", "home": Vector2(145.1, 195.7)},
			{"type": "boar_basic", "home": Vector2(312.9, 328.1)},
			{"type": "boar_basic", "home": Vector2(124.1, 269.7)},
			{"type": "boar_basic", "home": Vector2(166.7, 81.6)},
			{"type": "boar_basic", "home": Vector2(324.9, 456.9)},
			{"type": "boar_basic", "home": Vector2(225, 443)},
			{"type": "boar_basic", "home": Vector2(80.7, 188.7)},
			{"type": "boar_basic", "home": Vector2(387.3, 248)},
			{"type": "boar_basic", "home": Vector2(435.6, 90.8)},
			{"type": "boar_basic", "home": Vector2(440.5, 190.2)},
			{"type": "boar_basic", "home": Vector2(166.2, 367.4)},
			{"type": "boar_basic", "home": Vector2(355.8, 184.5)},
			{"type": "boar_basic", "home": Vector2(83, 92.1)},
			{"type": "boar_basic", "home": Vector2(291.5, 404.6)},
			{"type": "boar_basic", "home": Vector2(375.6, 93.3)},
			{"type": "boar_basic", "home": Vector2(360.6, 397.6)},
			{"type": "boar_basic", "home": Vector2(455.6, 262.3)},
			{"type": "boar_basic", "home": Vector2(237.3, 348.3)},
			{"type": "boar_basic", "home": Vector2(317.8, 89.6)},
			{"type": "boar_basic", "home": Vector2(89.9, 327.4)},
		],
	},
	8: {
		"name": "멧돼지 서식지 2",
		"subtitle": "바위 협곡 · 가시덤불 길",
		"short": "바위 협곡 가시덤불 길",
		"map": "res://assets/maps/hunting_boar_2.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[165, 150, 205, 170], [80, 355, 100, 45], [400, 75, 55, 45]],
		"portals": [
			{"id": "to_zone_7", "kind": "zone", "target": 7, "title": "포탈", "target_name": "멧돼지 서식지 1", "tag": "[필드 포탈]", "pos": Vector2(140, 446), "spawn_offset": Vector2(0, 24)},
			{"id": "to_zone_9", "kind": "zone", "target": 9, "title": "포탈", "target_name": "멧돼지 서식지 3", "tag": "[필드 포탈]", "pos": Vector2(408, 104), "spawn_offset": Vector2(0, 26)},
		],
		"spawns": [
			{"type": "boar_basic", "home": Vector2(424.4, 377.4)},
			{"type": "boar_basic", "home": Vector2(397.5, 419.4)},
			{"type": "boar_basic", "home": Vector2(97.3, 276)},
			{"type": "boar_basic", "home": Vector2(270.3, 80.6)},
			{"type": "boar_basic", "home": Vector2(270.3, 415.9)},
			{"type": "boar_basic", "home": Vector2(447.4, 138.9)},
			{"type": "boar_basic", "home": Vector2(357.5, 396.7)},
			{"type": "boar_basic", "home": Vector2(86.8, 194.4)},
			{"type": "boar_tusk", "home": Vector2(394.1, 213.8)},
			{"type": "boar_tusk", "home": Vector2(200.5, 441.4)},
			{"type": "boar_tusk", "home": Vector2(411.2, 297.7)},
			{"type": "boar_tusk", "home": Vector2(76.2, 456.1)},
			{"type": "boar_tusk", "home": Vector2(439.8, 447)},
			{"type": "boar_tusk", "home": Vector2(121.7, 117.8)},
			{"type": "boar_tusk", "home": Vector2(144.6, 234.5)},
			{"type": "boar_tusk", "home": Vector2(196.4, 343.3)},
			{"type": "boar_tusk", "home": Vector2(152.5, 167.9)},
			{"type": "boar_tusk", "home": Vector2(230.1, 397.9)},
			{"type": "boar_tusk", "home": Vector2(448.7, 243.1)},
			{"type": "boar_tusk", "home": Vector2(261.5, 345.1)},
			{"type": "boar_tusk", "home": Vector2(446.1, 186.2)},
			{"type": "boar_tusk", "home": Vector2(135.2, 311.9)},
			{"type": "boar_tusk", "home": Vector2(174.7, 83.4)},
			{"type": "boar_tusk", "home": Vector2(76.1, 89.6)},
			{"type": "boar_tusk", "home": Vector2(346.2, 353.6)},
			{"type": "boar_tusk", "home": Vector2(323.9, 134.8)},
			{"type": "boar_tusk", "home": Vector2(307.3, 378.5)},
			{"type": "boar_tusk", "home": Vector2(330.7, 443.7)},
			{"type": "boar_tusk", "home": Vector2(393, 167.8)},
			{"type": "boar_tusk", "home": Vector2(352.1, 83)},
			{"type": "boar_tusk", "home": Vector2(82.3, 340.1)},
			{"type": "boar_tusk", "home": Vector2(224.9, 132.3)},
		],
	},
	9: {
		"name": "멧돼지 서식지 3",
		"subtitle": "숲속 멧돼지 소굴 · 진흙 늪 · 최상위 서식지",
		"short": "숲속 멧돼지 소굴 · 진흙 늪",
		"map": "res://assets/maps/hunting_boar_3.png",
		"walk": [[65, 65, 403, 410]],
		"block": [[160, 155, 215, 195], [74, 382, 46, 36], [402, 86, 42, 36]],
		"portals": [
			{"id": "to_zone_8", "kind": "zone", "target": 8, "title": "포탈", "target_name": "멧돼지 서식지 2", "tag": "[필드 포탈]", "pos": Vector2(266, 446), "spawn_offset": Vector2(0, 28)},
			{"id": "to_town", "kind": "town", "title": "귀환 포탈", "target_name": "마을", "tag": "[귀환 포탈]", "pos": Vector2(118, 446), "spawn_offset": Vector2(0, 28)},
		],
		"spawns": [
			{"type": "boar_armor", "home": Vector2(96.3, 267.1)},
			{"type": "boar_armor", "home": Vector2(80.1, 457.9)},
			{"type": "boar_armor", "home": Vector2(375.9, 143.2)},
			{"type": "boar_armor", "home": Vector2(145.7, 78.1)},
			{"type": "boar_armor", "home": Vector2(88, 347.5)},
			{"type": "boar_armor", "home": Vector2(455.2, 366.8)},
			{"type": "boar_armor", "home": Vector2(153.5, 378.2)},
			{"type": "boar_armor", "home": Vector2(450.2, 212.6)},
			{"type": "boar_armor", "home": Vector2(78.1, 135.9)},
			{"type": "boar_armor", "home": Vector2(267.4, 138.7)},
			{"type": "boar_armor", "home": Vector2(135.6, 160.7)},
			{"type": "boar_armor", "home": Vector2(207.8, 87.6)},
			{"type": "boar_armor", "home": Vector2(388.5, 454.4)},
			{"type": "boar_armor", "home": Vector2(346.5, 82.3)},
			{"type": "boar_armor", "home": Vector2(264, 77.8)},
			{"type": "boar_armor", "home": Vector2(393.9, 263)},
			{"type": "boar_armor", "home": Vector2(203.5, 444)},
			{"type": "boar_armor", "home": Vector2(270.4, 378.2)},
			{"type": "boar_armor", "home": Vector2(447.4, 137.3)},
			{"type": "boar_armor", "home": Vector2(89.8, 79.1)},
			{"type": "boar_armor", "home": Vector2(323, 454.5)},
			{"type": "boar_armor", "home": Vector2(83.6, 189.4)},
			{"type": "boar_armor", "home": Vector2(373.8, 371.5)},
			{"type": "boar_armor", "home": Vector2(144.5, 244.8)},
			{"type": "boar_king", "home": Vector2(266, 122)},
		],
	},
}

# --- 사냥터 상태 ---
var _zone: int = 1
var _zone_cfg: Dictionary = {}
var _fx: HuntingFx = null
var _monsters: Array = []
var _rivals: Array = []
## 라이벌 전용 RNG — 몬스터/드랍의 _rng 스트림을 건드리지 않는다.
var _rival_rng := RandomNumberGenerator.new()
var _monster_portals: Array = []
var _player_attack_cd: float = 0.0
var _player_knock: Vector2 = Vector2.ZERO
var _player_dead: bool = false
var _death_timer: float = 0.0
var _auto_hunt_enabled: bool = false
var _auto_hunt_retarget_cd: float = 0.0
var _auto_hunt_exclude: TownActor = null
var _auto_hunt_wait_hint_cd: float = 0.0
var _kill_count_session: int = 0
var _hunt_seed: int = 1

# --- 사냥터 HUD ---
var _attack_button: Button = null
var _auto_hunt_button: Button = null
var _exp_bar: ProgressBar = null
var _exp_label: Label = null
var _stage_label: Label = null
var _codex_kill_labels: Dictionary = {}
var _crafter_tier: String = ""
var _field_crafter_actor: TownActor = null
var _field_crafter_modal: Control = null
var _field_crafter_body: Label = null
var _field_crafter_status: Label = null
var _field_crafter_list: VBoxContainer = null
var _field_crafter_scroll: ScrollContainer = null
var _field_crafter_tier: String = "field_30"
var _field_crafter_buttons: Dictionary = {}
var _field_talk_button: Button = null
## v18 스킬 상태 — 스킬별 개별 쿨타임 · 슬롯 2페이지 · 버프/보호막/상태이상
var _skill_cooldowns: Dictionary = {}
var _skill_bar: Control = null
var _skill_slots: Array = []
var _skill_page: int = 0
var _skill_page_label: Label = null
var _skill_drag_index: int = -1
var _skill_drag_start: Vector2 = Vector2.ZERO
var _skill_drag_active: bool = false
var _skill_drag_switched: bool = false
var _bloodthirst_time: float = 0.0
var _bloodthirst_heal: int = 0
var _wind_blessing_time: float = 0.0
var _wind_blessing_def_pct: float = 0.0
var _barrier_hp: int = 0
var _barrier_time: float = 0.0
var _fire_ring_tick: float = 0.0
var _fire_ring_angle: float = 0.0
var _pending_meteors: Array = []
var _skill_rng := RandomNumberGenerator.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_zone = clampi(GameSession.hunting_zone, 1, ZONE_COUNT)
	GameSession.hunting_zone = _zone
	_zone_cfg = zone_config(_zone)
	_crafter_tier = _resolve_crafter_tier()
	_hunt_seed = 20261224 + _zone * 101
	_rng.seed = _hunt_seed
	_rival_rng.seed = _hunt_seed + 777
	_build_collision_rects()

	GameSession.ensure_active_character()
	GameSession.cloud_status_changed.connect(_on_cloud_status_changed)
	var character: Dictionary = GameSession.active_character()
	if int(character.get("hp", 1)) <= 0:
		character["hp"] = maxi(1, int(character.get("max_hp", 100)) / 2)

	var map_sprite: Sprite2D = get_node_or_null("MapSprite") as Sprite2D
	if map_sprite != null:
		var map_path: String = str(_zone_cfg["map"])
		if ResourceLoader.exists(map_path):
			map_sprite.texture = load(map_path) as Texture2D
		map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		map_sprite.centered = false
		map_sprite.scale = Vector2(MAP_SPRITE_SCALE, MAP_SPRITE_SCALE)

	_camera = get_node_or_null("Camera2D") as Camera2D
	if _camera != null:
		_camera.position_smoothing_enabled = false
		_camera.position_smoothing_speed = 0.0
		_camera.ignore_rotation = true
		_camera.limit_left = 0
		_camera.limit_top = 0
		_camera.limit_right = int(MAP_SIZE.x)
		_camera.limit_bottom = int(MAP_SIZE.y)
	_hud_root = get_node_or_null("HUD/HudRoot") as Control
	_player = get_node_or_null("Actors/PlayerActor") as TownActor

	var spawn_pos: Vector2 = _resolve_entry_spawn()
	if _player != null:
		_player.configure_as_player(character)
		_player.position = spawn_pos.round()
		_player.z_index = 10

	_spawn_portals()
	_spawn_field_crafter()
	_spawn_monsters_initial()
	_init_presence()

	_fx = HuntingFx.new()
	_fx.name = "FxLayer"
	_fx.z_index = 60
	add_child(_fx)
	_fx.projectile_hit.connect(_on_projectile_hit)

	if _hud_root != null:
		_build_hud()
		_build_stage_label()
		_build_field_crafter_modal()

	_refresh_hud()
	_update_camera()
	_fade_in()

	_append_chat("[시스템] %s (%s)에 입장했습니다." % [str(_zone_cfg["name"]), str(_zone_cfg["subtitle"])])
	_append_chat("[시스템] 왼쪽 조이스틱으로 이동 · 몬스터를 터치하거나 [⚔️ 공격]으로 가장 가까운 몬스터를 자동 타겟팅하세요.")
	_append_chat("[시스템] 시안색 필드 포탈을 터치하면 이웃 서식지 · 마을로 이동합니다. [🤖 자동사냥]으로 자동 사냥도 가능합니다.")
	_append_chat("[시스템] 사냥터에는 같은 서식지에 접속 중인 다른 모험가가 있으면 표시됩니다. 터치해 선택하고 다시 터치하면 PK — 쓰러뜨리면 빨간 닉네임(1시간 · 몬스터 EXP -30%)이 됩니다.")
	_append_chat("[시스템] 스킬은 레벨업으로 열리지 않습니다 — 가방의 스킬북을 사용해 배우면 쓸 수 있고, 패시브는 바로 적용됩니다. 슬롯은 좌우 드래그로 1~4·5~8번 페이지!")
	if _player != null:
		_player.say("%s에 왔어!" % str(_zone_cfg["name"]), 3.0)


# ---------------------------------------------------------------------------
# 구역 데이터 · 충돌
# ---------------------------------------------------------------------------
static func zone_config(zone_id: int) -> Dictionary:
	var key: int = clampi(zone_id, 1, ZONE_COUNT)
	return ZONES[key]


func zone_id() -> int:
	return _zone


## 구역 레벨 → 제작상인 등급 — Lv.40 이상 "field_40" · Lv.30 이상 "field_30" · 그 외 "".
static func crafter_tier_for_level(level: int) -> String:
	if level >= 40:
		return "field_40"
	if level >= 30:
		return "field_30"
	return ""


## 구역의 지역 레벨 — ZONE_REGION_LEVEL 매핑.
static func zone_region_level(zone_number: int) -> int:
	return int(ZONE_REGION_LEVEL.get(zone_number, 0))


## 이 사냥터에 출현하는 제작상인 등급 — 테스트/미리보기용 GameSession.hunting_zone_level_override 가 우선.
func _resolve_crafter_tier() -> String:
	if GameSession.hunting_zone_level_override >= 0:
		return GameSession.field_crafter_tier_for_region_level(GameSession.hunting_zone_level_override)
	return crafter_tier_for_level(zone_region_level(_zone))


func field_crafter_tier() -> String:
	return _crafter_tier


func field_crafter_actor() -> TownActor:
	return _field_crafter_actor


## 11~12구역(천공 신전 · 최종 결전장) 보스 전용 드랍 테이블 — Lv.48 장비 18종(각 12%). 그 외 구역은 빈 배열.
func region_boss_drop_table(region_number: int) -> Array:
	if not FIELD_48_REGION_NUMBERS.has(region_number):
		return []
	return GameSession.FIELD_48_BOSS_DROPS


## 구역 보스 드랍 굴림 — region_boss_drop_table 확률표대로 Lv.48 장비를 뽑는다(테스트 · 전투 공용).
func roll_region_boss_loot(region_number: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for entry in region_boss_drop_table(region_number):
		if rng.randf() <= float(entry.get("chance", 0.0)):
			out.append({"id": str(entry["id"]), "count": int(entry.get("count", 1))})
	return out


func zone_cfg() -> Dictionary:
	return _zone_cfg


func zone_name() -> String:
	return str(_zone_cfg.get("name", ""))


# ---------------------------------------------------------------------------
# 직업별 기본 공격 스타일 · 사거리 · 공격 간격(초/공격) · 공격력 계수
# ---------------------------------------------------------------------------
static func class_attack_style(class_id: String) -> String:
	return str(CLASS_ATTACK_STYLE.get(class_id, "melee"))


## 직업별 공격 간격(초) — 이 시간이 지나야 다음 공격이 나간다.
static func class_attack_interval(class_id: String) -> float:
	return float(CLASS_ATTACK_INTERVAL.get(class_id, ATTACK_COOLDOWN))


## 공격 쿨다운(초) = 공격 간격. 수동 [공격] · 탭 공격 · [자동사냥] 모두 이 값을 쓴다.
static func class_attack_cooldown(class_id: String) -> float:
	return class_attack_interval(class_id)


## 직업별 공격력 계수 — 공격 간격이 기본(1.2초)보다 긴 직업은 한 방을 그만큼 키워
## 세 직업의 초당 피해량(DPS)이 비슷하게 유지된다 (궁수 1.7/1.2 ≈ 1.42배 · 법사 2.2/1.2 ≈ 1.83배).
static func class_damage_scale(class_id: String) -> float:
	return class_attack_interval(class_id) / ATTACK_COOLDOWN


static func class_attack_range(class_id: String) -> float:
	if class_attack_style(class_id) == "melee":
		return ATTACK_RANGE
	return RANGED_ATTACK_RANGE


func player_class_id() -> String:
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return "warrior"
	return str(character.get("class", "warrior"))


func player_attack_style() -> String:
	return class_attack_style(player_class_id())


func player_attack_interval() -> float:
	return class_attack_interval(player_class_id())


func player_attack_cooldown() -> float:
	return class_attack_cooldown(player_class_id())


func player_damage_scale() -> float:
	return class_damage_scale(player_class_id())


func player_attack_range() -> float:
	return class_attack_range(player_class_id())


func _build_collision_rects() -> void:
	_walk_rects.clear()
	_block_rects.clear()
	var cfg: Dictionary = zone_config(_zone)
	for values in cfg["walk"]:
		_walk_rects.append(_logical_rect(values))
	for values in cfg["block"]:
		_block_rects.append(_logical_rect(values))


func _logical_rect(values: Array) -> Rect2:
	return Rect2(float(values[0]) * HUNT_SCALE, float(values[1]) * HUNT_SCALE, float(values[2]) * HUNT_SCALE, float(values[3]) * HUNT_SCALE)


func _logical_pos(x: float, y: float) -> Vector2:
	return Vector2(x, y) * HUNT_SCALE


func _portal_spawn_pos(portal: Dictionary) -> Vector2:
	var lp: Vector2 = portal["pos"] + portal.get("spawn_offset", Vector2(0, 26))
	var p: Vector2 = (lp * HUNT_SCALE).round()
	if is_walkable(p):
		return p
	return _find_nearest_walkable(p)


func _resolve_entry_spawn() -> Vector2:
	var prev_zone: int = GameSession.hunting_prev_zone
	for portal in _zone_cfg["portals"]:
		if prev_zone <= 0 and str(portal["kind"]) == "town":
			return _portal_spawn_pos(portal)
		if prev_zone > 0 and str(portal["kind"]) == "zone" and int(portal.get("target", -1)) == prev_zone:
			return _portal_spawn_pos(portal)
	return _portal_spawn_pos(_zone_cfg["portals"][0])


func _find_nearest_walkable(pos: Vector2) -> Vector2:
	if is_walkable(pos):
		return pos
	for radius in [24.0, 48.0, 72.0, 96.0, 140.0, 200.0]:
		for i in range(12):
			var ang: float = float(i) * TAU / 12.0
			var c: Vector2 = (pos + Vector2(cos(ang), sin(ang)) * radius).round()
			if is_walkable(c):
				return c
	return pos


# ---------------------------------------------------------------------------
# 액터 스폰 — 필드 포탈 · 몬스터
# ---------------------------------------------------------------------------
func _spawn_portals() -> void:
	var actors_root: Node = get_node_or_null("Actors")
	if actors_root == null:
		return
	_monster_portals.clear()
	for def in _zone_cfg["portals"]:
		var actor := TownActor.new()
		actor.name = "Portal_" + str(def["id"])
		actors_root.add_child(actor)
		var display_title: String = "%s → %s" % [str(def.get("title", "포탈")), str(def.get("target_name", ""))]
		actor.configure_as_portal(display_title, str(def.get("tag", "[이동]")))
		actor.position = ((def["pos"] as Vector2) * HUNT_SCALE).round()
		actor.z_index = 6
		actor.set_meta("portal_def", def)
		_monster_portals.append(actor)
		_actor_list.append(actor)


## 사냥터 제작상인 NPC — Lv.30 이상 구역(30제) · Lv.40 이상 구역(40제)에 1명 출현한다.
## 대화하기 또는 터치로 FieldCrafterModal(그 등급의 제작 레시피)을 연다.
func _spawn_field_crafter() -> void:
	_field_crafter_actor = null
	if _crafter_tier == "":
		return
	var actors_root: Node = get_node_or_null("Actors")
	if actors_root == null:
		return
	var actor := TownActor.new()
	actor.name = "Npc_field_crafter"
	actors_root.add_child(actor)
	var title: String = str(FIELD_CRAFTER_TITLES.get(_crafter_tier, "제작상인"))
	actor.configure_as_npc("field_crafter", title, {"class": "warrior", "gender": "male", "hair_style": "super_perm", "hair_color": "black"})
	var entry: Vector2 = _resolve_entry_spawn()
	var spot: Vector2 = entry + Vector2(150.0, 0.0)
	if not is_walkable(spot):
		spot = _find_nearest_walkable(spot)
	actor.position = spot.round()
	actor.z_index = 5
	actor.set_meta("crafter_tier", _crafter_tier)
	_field_crafter_actor = actor
	_npc_actors.append(actor)
	_actor_list.append(actor)


func _spawn_monsters_initial() -> void:
	_monsters.clear()
	for slot in _zone_cfg["spawns"]:
		var mob: TownActor = _create_monster(str(slot["type"]), (slot["home"] as Vector2) * HUNT_SCALE)
		if mob != null:
			_monsters.append(mob)
			_actor_list.append(mob)


func _create_monster(type_id: String, world_home: Vector2) -> TownActor:
	if not SPECIES.has(type_id):
		return null
	var species: Dictionary = SPECIES[type_id]
	var actors_root: Node = get_node_or_null("Actors")
	if actors_root == null:
		return null
	var mob := TownActor.new()
	mob.name = "Monster_%s_%d" % [type_id, _monsters.size()]
	actors_root.add_child(mob)
	var named: bool = bool(species.get("named", false))
	mob.configure_as_monster(type_id, str(species["name"]), str(species["sprite"]), int(species["max_hp"]), float(species.get("scale", 1.0)), named)
	mob.position = _find_nearest_walkable(world_home.round())
	mob.monster_home = mob.position
	mob.monster_bob_phase = _rng.randf_range(0.0, TAU)
	mob.monster_move_timer = _rng.randf_range(0.4, 2.2)
	mob.z_index = 9 if named else 8
	mob.set_meta("level", int(species["level"]))
	return mob


func monster_actors() -> Array:
	return _monsters


func rival_actors() -> Array:
	return _rivals


## 이 구역의 프레즌스 맵 식별자 — 마을("town")과 구분해 같은 서식지의 접속자만 보인다.
func presence_map_id() -> String:
	return "hunt_%d" % _zone


## 라이벌 모험가 스탯 — 레벨 기반 HP · 원시 공격력 · 방어력.
static func rival_max_hp_for(level: int) -> int:
	return 40 + maxi(level, 1) * 6


static func rival_raw_atk_for(level: int) -> int:
	return 40 + maxi(level, 1) * 4


static func rival_defense_for(level: int) -> float:
	return float(maxi(level, 1)) * 0.5


## 프레즌스로 받은 실제 접속자 목록을 사냥터의 _rivals 로 동기화한다.
## 실제 닉네임 · 직업 · 성별 · 헤어 · 레벨 · PK 상태(빨강/갈색 닉네임) · 위치를 그대로 반영한다.
func _apply_online_players(players: Array) -> void:
	var incoming: Array = _normalize_remote_players(players)
	var seen_ids: Dictionary = {}
	var now_ms: int = Time.get_ticks_msec()
	for data in incoming:
		var aid: String = str(data["account_id"])
		seen_ids[aid] = true
		data["seen_at_ms"] = now_ms
		var target_pos: Vector2 = _find_nearest_walkable(Vector2(float(data["x"]), float(data["y"])).round())
		data["target_pos"] = target_pos
		_online_player_data[aid] = data
		var level: int = maxi(1, int(data.get("level", 1)))
		var rival: TownActor = _find_rival_by_account(aid)
		if rival == null or not is_instance_valid(rival):
			var created: TownActor = _create_remote_rival(data, level, target_pos)
			if created != null:
				_rivals.append(created)
		else:
			rival.update_remote_rival(data, level, rival_max_hp_for(level), rival_raw_atk_for(level), rival_defense_for(level))
			rival.rival_home = target_pos
	var to_remove: Array = []
	for r in _rivals:
		var rival := r as TownActor
		if rival == null or not is_instance_valid(rival):
			continue
		var aid: String = str(rival.get_meta("account_id", ""))
		if aid == "" or not seen_ids.has(aid):
			to_remove.append(aid)
	for aid in to_remove:
		_remove_remote_actor(str(aid))


func _find_rival_by_account(account_id: String) -> TownActor:
	for r in _rivals:
		var rival := r as TownActor
		if rival != null and is_instance_valid(rival) and str(rival.get_meta("account_id", rival.remote_account_id)) == account_id:
			return rival
	return null


## 실시간 채팅 말풍선 대상 — 사냥터에서는 라이벌 목록에서 계정을 찾는다.
func _find_remote_actor(account_id: String) -> TownActor:
	return _find_rival_by_account(account_id)


## 실시간 PK 피해 수신 — 내가 대상이면 피해를 입고 HP 0 이면 사망 처리(PK 페널티 포함)까지 실행한다.
func _on_realtime_pk_hit_received(attacker_id: String, target_id: String, damage: int, killed: bool) -> void:
	var my_account: String = str(GameSession.account_id)
	if my_account == "" or target_id != my_account:
		return
	if _player_dead or _player == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var attacker: TownActor = _find_rival_by_account(attacker_id)
	var attacker_name: String = attacker.actor_name if attacker != null else "다른 모험가"
	var from_pos: Vector2 = attacker.position if attacker != null else _player.position
	var hit: int = maxi(1, damage)
	if killed:
		# 상대가 처치를 확정했으면 내 로컬 HP 차이와 관계없이 HP 0 으로 맞춘다.
		hit = maxi(hit, int(character.get("hp", 1)))
	_append_chat("[PK] %s에게 %d 피해!" % [attacker_name, hit])
	_show_action_hint("⚔️ %s의 공격! -%d HP" % [attacker_name, hit])
	_apply_damage_to_player(hit, from_pos)
	_refresh_hud()


func _create_remote_rival(data: Dictionary, rival_level: int, world_pos: Vector2) -> TownActor:
	var actors_root: Node = get_node_or_null("Actors")
	if actors_root == null:
		return null
	var aid: String = str(data.get("account_id", ""))
	var rival := TownActor.new()
	rival.name = "Rival_" + aid
	actors_root.add_child(rival)
	rival.configure_as_rival(data, rival_level, rival_max_hp_for(rival_level), rival_raw_atk_for(rival_level), rival_defense_for(rival_level))
	rival.position = world_pos
	rival.rival_home = world_pos
	rival.rival_move_dir = Vector2.ZERO
	rival.rival_move_timer = 0.0
	rival.z_index = 9
	rival.set_meta("account_id", aid)
	return rival


## 프레즌스에서 사라진(접속 종료 · 다른 구역 이동) 라이벌 요청을 내린다.
func _remove_remote_actor(account_id: String) -> void:
	var rival: TownActor = _find_rival_by_account(account_id)
	if rival != null and is_instance_valid(rival):
		if _target_actor == rival:
			_clear_target()
		if _auto_approach_target == rival:
			_cancel_auto_approach()
		_rivals.erase(rival)
		rival.queue_free()
	_online_player_data.erase(account_id)


func portal_actors() -> Array:
	return _monster_portals


func monster_portal(portal_id: String) -> TownActor:
	for p in _monster_portals:
		var portal := p as TownActor
		if portal != null and str((portal.get_meta("portal_def", {}) as Dictionary).get("id", "")) == portal_id:
			return portal
	return null


func attack_button() -> Button:
	return _attack_button


func auto_hunt_button() -> Button:
	return _auto_hunt_button


func exp_bar() -> ProgressBar:
	return _exp_bar


func exp_label() -> Label:
	return _exp_label


func stage_label() -> Label:
	return _stage_label


func fx_layer() -> HuntingFx:
	return _fx


func is_auto_hunting() -> bool:
	return _auto_hunt_enabled


func is_player_dead() -> bool:
	return _player_dead


func kill_count_session() -> int:
	return _kill_count_session


func _alive_monster_count() -> int:
	var count: int = 0
	for m in _monsters:
		var mob := m as TownActor
		if mob != null and mob.monster_is_alive():
			count += 1
	return count


func _monster_cap() -> int:
	return _zone_cfg["spawns"].size()


func _nearest_living_monster(exclude: TownActor = null) -> TownActor:
	if _player == null:
		return null
	var best: TownActor = null
	var best_dist: float = INF
	for m in _monsters:
		var mob := m as TownActor
		if mob == null or mob == exclude or not mob.monster_is_alive():
			continue
		var d: float = _player.position.distance_to(mob.position)
		if d < best_dist:
			best_dist = d
			best = mob
	return best


func _monsters_sorted_by_distance() -> Array:
	var out: Array = []
	for m in _monsters:
		var mob := m as TownActor
		if mob != null and mob.monster_is_alive():
			out.append(mob)
	var from_pos: Vector2 = _player.position if _player != null else Vector2.ZERO
	out.sort_custom(func(a, b): return from_pos.distance_squared_to(a.position) < from_pos.distance_squared_to(b.position))
	return out


func _find_monster_at_world(world_pos: Vector2) -> TownActor:
	var best: TownActor = null
	var best_dist: float = 99999.0
	for m in _monsters:
		var mob := m as TownActor
		if mob == null or not mob.monster_is_alive():
			continue
		var d: float = world_pos.distance_to(mob.hit_center())
		if d <= mob.hit_radius() and d < best_dist:
			best_dist = d
			best = mob
	return best


func _find_portal_at_world(world_pos: Vector2) -> TownActor:
	var best: TownActor = null
	var best_dist: float = 99999.0
	for p in _monster_portals:
		var portal := p as TownActor
		if portal == null:
			continue
		var d: float = world_pos.distance_to(portal.hit_center())
		if d <= portal.hit_radius() and d < best_dist:
			best_dist = d
			best = portal
	return best


# ---------------------------------------------------------------------------
# 프레임 루프 — 몬스터 AI · 전투 · 자동사냥 · 이동
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_refresh_pk_status_ui()
	_process_presence(delta)
	if _action_hint_time > 0.0:
		_action_hint_time -= delta
		if _action_hint_time <= 0.0:
			_action_hint_time = 0.0
			if _action_hint_label != null:
				_action_hint_label.text = ""
				_action_hint_label.visible = false
	if _player == null:
		return
	if _transitioning:
		_update_camera()
		return
	if _player_dead:
		_update_monsters(delta)
		_update_rivals(delta)
		_death_timer -= delta
		if _death_timer <= 0.0:
			GameSession.hunting_zone = 1
			GameSession.hunting_prev_zone = 0
			_transition_to_scene(TOWN_SCENE)
		_update_camera()
		return

	if _player_attack_cd > 0.0:
		_player_attack_cd = maxf(0.0, _player_attack_cd - delta)
	_tick_skill_cooldowns(delta)
	_tick_buff_timers(delta)
	if _auto_hunt_retarget_cd > 0.0:
		_auto_hunt_retarget_cd = maxf(0.0, _auto_hunt_retarget_cd - delta)
	if _auto_hunt_wait_hint_cd > 0.0:
		_auto_hunt_wait_hint_cd = maxf(0.0, _auto_hunt_wait_hint_cd - delta)

	# 플레이어 넉백
	if _player_knock != Vector2.ZERO:
		var knock_step: Vector2 = _player_knock * delta
		_move_player_axis(Vector2(knock_step.x, 0.0))
		_move_player_axis(Vector2(0.0, knock_step.y))
		_player_knock = _player_knock.move_toward(Vector2.ZERO, 1400.0 * delta)

	_update_monsters(delta)
	_update_rivals(delta)
	_update_skill_passives(delta)
	_update_pending_meteors(delta)

	# 플레이어 조작 — 수동 조이스틱이 최우선, 그 다음 자동사냥, 그 다음 단일 자동 접근.
	var dir: Vector2 = Vector2.ZERO
	if _joystick != null and not _is_modal_open():
		dir = _joystick.direction
	if _is_modal_open():
		_apply_player_move(Vector2.ZERO, delta)
	elif dir != Vector2.ZERO:
		# 수동 조이스틱 입력은 자동 접근을 즉시 취소한다. 자동사냥 토글은 유지되어 손을 떼면 다시 이어서 사냥한다.
		_cancel_auto_approach()
		_apply_player_move(dir, delta)
	elif _auto_hunt_enabled:
		_update_auto_hunt(delta)
	elif _auto_approach_target != null:
		_update_auto_approach(delta)
	else:
		_apply_player_move(Vector2.ZERO, delta)

	_update_camera()


# ---------------------------------------------------------------------------
# 몬스터 AI — 배회 · 어그로(피격 시) · 추격 · 반격 · 리스폰
# ---------------------------------------------------------------------------
func _update_monsters(delta: float) -> void:
	for m in _monsters:
		var mob := m as TownActor
		if mob == null:
			continue
		# 넉백 이동
		if mob.monster_knock != Vector2.ZERO:
			var kstep: Vector2 = mob.monster_knock * delta
			_move_monster_axis(mob, Vector2(kstep.x, 0.0))
			_move_monster_axis(mob, Vector2(0.0, kstep.y))
			mob.monster_knock = mob.monster_knock.move_toward(Vector2.ZERO, 1300.0 * delta)

		if mob.monster_state == "dead":
			mob.monster_respawn_timer -= delta
			if mob.monster_respawn_timer <= 0.0 and _alive_monster_count() < _monster_cap():
				_respawn_monster(mob)
			continue
		if mob.monster_state != "alive":
			continue

		# v18 몬스터 상태이상 타이머 — 기절 · 속박 · 둔화 · 중독(초당 지속 피해)
		if mob.monster_stun_time > 0.0:
			mob.monster_stun_time = maxf(0.0, mob.monster_stun_time - delta)
		if mob.monster_root_time > 0.0:
			mob.monster_root_time = maxf(0.0, mob.monster_root_time - delta)
		if mob.monster_slow_time > 0.0:
			mob.monster_slow_time = maxf(0.0, mob.monster_slow_time - delta)
			if mob.monster_slow_time <= 0.0:
				mob.monster_slow_pct = 0.0
		if mob.monster_poison_time > 0.0:
			mob.monster_poison_time = maxf(0.0, mob.monster_poison_time - delta)
			mob.monster_poison_tick -= delta
			if mob.monster_poison_tick <= 0.0 and mob.monster_poison_time > 0.0:
				mob.monster_poison_tick += POISON_TICK_INTERVAL
				_apply_poison_tick(mob)
				if mob.monster_state != "alive":
					continue
			if mob.monster_poison_time <= 0.0:
				mob.monster_poison_dps = 0.0
				mob.monster_poison_tick = 0.0
		if mob.monster_stun_time > 0.0:
			# 완전 기절 — 움직이지도, 공격하지도 못한다(스킬 · 물약도 불가).
			mob.set_walking(false)
			continue

		if mob.monster_attack_cd > 0.0:
			mob.monster_attack_cd = maxf(0.0, mob.monster_attack_cd - delta)
		if mob.monster_aggro > 0.0:
			mob.monster_aggro = maxf(0.0, mob.monster_aggro - delta)

		var species: Dictionary = SPECIES.get(mob.monster_type_id, {})
		var to_player: Vector2 = _player.position - mob.position
		var dist: float = to_player.length()
		if dist > AGGRO_CHASE_LIMIT:
			mob.monster_aggro = 0.0

		if mob.monster_aggro > 0.0 and not _player_dead and dist <= AGGRO_CHASE_LIMIT:
			# 어그로 상태 — 근접 사거리까지 추격하고 반격한다.
			if dist > MONSTER_ATTACK_RANGE * 0.85:
				if mob.monster_root_time > 0.0:
					# 속박(화염 속박) — 이동 불가.
					mob.set_walking(false)
				else:
					var dir: Vector2 = VirtualJoystick.snap_direction(to_player.normalized())
					var speed: float = float(species.get("speed", 46.0)) * MONSTER_SPEED_SCALE * _monster_speed_mult(mob)
					var moved: bool = _move_monster(mob, dir, speed * delta)
					if not moved:
						moved = _slide_monster(mob, to_player, speed * delta)
					mob.set_facing_x(to_player.x)
					mob.set_walking(moved, delta)
			else:
				mob.set_walking(false)
				if mob.monster_attack_cd <= 0.0:
					mob.monster_attack_cd = float(species.get("attack_interval", 1.7))
					_monster_attack_player(mob, species)
		else:
			# 비선공 — 피격 전에는 홈 주변을 어슬렁거린다.
			if mob.monster_root_time > 0.0:
				mob.set_walking(false)
			else:
				mob.monster_move_timer -= delta
				if mob.monster_move_timer <= 0.0:
					if _rng.randf() < 0.35:
						mob.monster_move_dir = Vector2.ZERO
						mob.monster_move_timer = _rng.randf_range(1.2, 3.0)
					else:
						var ang: float = _rng.randf_range(0.0, TAU)
						mob.monster_move_dir = Vector2(cos(ang), sin(ang) * 0.66)
						mob.monster_move_timer = _rng.randf_range(1.0, 2.4)
				if mob.monster_move_dir != Vector2.ZERO:
					var wander_speed: float = float(species.get("speed", 46.0)) * 0.55 * MONSTER_SPEED_SCALE * _monster_speed_mult(mob)
					var next: Vector2 = (mob.position + mob.monster_move_dir * wander_speed * delta).round()
					if next.distance_to(mob.monster_home) <= ROAM_RADIUS and is_walkable(next):
						mob.position = next
						mob.set_walking(true, delta)
						mob.set_facing_x(mob.monster_move_dir.x)
					else:
						mob.monster_move_dir = Vector2.ZERO
						mob.monster_move_timer = _rng.randf_range(0.4, 1.0)
						mob.set_walking(false)
				else:
					mob.set_walking(false)


func _move_monster(mob: TownActor, dir: Vector2, step_dist: float) -> bool:
	if dir == Vector2.ZERO or step_dist <= 0.0:
		return false
	var before: Vector2 = mob.position
	var step: Vector2 = dir * step_dist
	_move_monster_axis(mob, Vector2(step.x, 0.0))
	_move_monster_axis(mob, Vector2(0.0, step.y))
	return mob.position != before


func _slide_monster(mob: TownActor, to_player: Vector2, step_dist: float) -> bool:
	var dirs: Array = []
	if absf(to_player.x) > 0.5:
		dirs.append(Vector2(signf(to_player.x), 0.0))
	if absf(to_player.y) > 0.5:
		dirs.append(Vector2(0.0, signf(to_player.y)))
	for d in dirs:
		if _move_monster(mob, d, step_dist):
			return true
	return false


func _move_monster_axis(mob: TownActor, offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	var next: Vector2 = (mob.position + offset).round()
	if is_walkable(next):
		mob.position = next


func _respawn_monster(mob: TownActor) -> void:
	var species: Dictionary = SPECIES.get(mob.monster_type_id, {})
	var home: Vector2 = mob.monster_home
	var pos: Vector2 = home
	if _player != null and not _player_dead and pos.distance_to(_player.position) < SPAWN_MARGIN_FROM_PLAYER:
		pos = _random_walkable_near(home, 280.0)
	mob.position = pos.round()
	mob.revive_monster(int(species.get("max_hp", mob.monster_max_hp)))
	mob.monster_bob_phase = _rng.randf_range(0.0, TAU)
	if bool(species.get("named", false)):
		_append_chat("[시스템] 👑 %s이(가) 다시 모습을 드러냈습니다!" % mob.actor_name)
		_show_action_hint("👑 %s 출현!" % mob.actor_name)


func _random_walkable_near(center: Vector2, radius: float) -> Vector2:
	for i in range(28):
		var ang: float = _rng.randf_range(0.0, TAU)
		var d: float = _rng.randf_range(radius * 0.35, radius)
		var p: Vector2 = (center + Vector2(cos(ang), sin(ang)) * d).round()
		if is_walkable(p):
			return p
	return center


# ---------------------------------------------------------------------------
# 라이벌(실제 접속자) — 프레즌스 위치 보간 · 피격 시 추격/반격 · PK 리스폰
# ---------------------------------------------------------------------------
func _update_rivals(delta: float) -> void:
	for r in _rivals:
		var rival := r as TownActor
		if rival == null:
			continue
		if rival.rival_state == "dead":
			rival.rival_respawn_timer -= delta
			if rival.rival_respawn_timer <= 0.0:
				_respawn_rival(rival)
			continue
		# 넉백 이동
		if rival.rival_knock != Vector2.ZERO:
			var kstep: Vector2 = rival.rival_knock * delta
			_move_rival_axis(rival, Vector2(kstep.x, 0.0))
			_move_rival_axis(rival, Vector2(0.0, kstep.y))
			rival.rival_knock = rival.rival_knock.move_toward(Vector2.ZERO, 1300.0 * delta)
		if rival.rival_attack_cd > 0.0:
			rival.rival_attack_cd = maxf(0.0, rival.rival_attack_cd - delta)
		if rival.rival_aggro > 0.0:
			rival.rival_aggro = maxf(0.0, rival.rival_aggro - delta)
		var to_player: Vector2 = _player.position - rival.position
		var dist: float = to_player.length()
		if rival.rival_aggro > 0.0 and not _player_dead and dist <= RIVAL_CHASE_LIMIT:
			# 피격 당한 라이벌 — 플레이어를 추격해 PK 피해(원시 공격력 10%)로 반격한다.
			if dist > RIVAL_ATTACK_RANGE * 0.85:
				var dir: Vector2 = VirtualJoystick.snap_direction(to_player.normalized())
				var step: float = RIVAL_CHASE_SPEED * delta
				var moved: bool = _move_rival(rival, dir, step)
				if not moved:
					moved = _slide_rival(rival, to_player, step)
				rival.set_facing_x(to_player.x)
				rival.set_walking(moved, delta)
			else:
				rival.set_walking(false)
				rival.set_facing_x(to_player.x)
				if rival.rival_attack_cd <= 0.0:
					rival.rival_attack_cd = RIVAL_ATTACK_INTERVAL
					_rival_attack_player(rival)
		else:
			if rival.rival_aggro > 0.0 and dist > RIVAL_CHASE_LIMIT:
				rival.rival_aggro = 0.0
			# 비선공 — 스스로 배회하지 않고, 서버 프레즌스 좌표로 부드럽게 따라간다.
			if rival.rival_knock == Vector2.ZERO:
				_interpolate_remote_rival(rival, delta)


func _interpolate_remote_rival(rival: TownActor, delta: float) -> void:
	var data: Dictionary = _online_player_data.get(rival.remote_account_id, {})
	var target_pos: Vector2 = data.get("target_pos", rival.rival_home)
	_move_remote_actor(rival, target_pos, delta)


func _move_rival(rival: TownActor, dir: Vector2, step_dist: float) -> bool:
	if dir == Vector2.ZERO or step_dist <= 0.0:
		return false
	var before: Vector2 = rival.position
	var step: Vector2 = dir * step_dist
	_move_rival_axis(rival, Vector2(step.x, 0.0))
	_move_rival_axis(rival, Vector2(0.0, step.y))
	return rival.position != before


func _slide_rival(rival: TownActor, to_player: Vector2, step_dist: float) -> bool:
	var dirs: Array = []
	if absf(to_player.x) > 0.5:
		dirs.append(Vector2(signf(to_player.x), 0.0))
	if absf(to_player.y) > 0.5:
		dirs.append(Vector2(0.0, signf(to_player.y)))
	for d in dirs:
		if _move_rival(rival, d, step_dist):
			return true
	return false


func _move_rival_axis(rival: TownActor, offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	var next: Vector2 = (rival.position + offset).round()
	if is_walkable(next):
		rival.position = next


func _respawn_rival(rival: TownActor) -> void:
	rival.position = rival.rival_home.round()
	rival.rival_state = "alive"
	rival.rival_hp = rival.rival_max_hp
	rival.rival_aggro = 0.0
	rival.rival_attack_cd = 0.0
	rival.rival_knock = Vector2.ZERO
	rival.rival_move_dir = Vector2.ZERO
	rival.rival_move_timer = 0.0
	rival.rival_respawn_timer = 0.0
	rival.set_targeted(false)
	rival.queue_redraw()
	_append_chat("[PK] %s이(가) 다시 모습을 드러냈습니다." % rival.actor_name)


## 라이벌의 반격 — 원시 공격력의 10% (PK 피해 공식)만 플레이어에게 들어간다.
func _rival_attack_player(rival: TownActor) -> void:
	if _player_dead or _player == null or rival == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var dir: Vector2 = (_player.position - rival.position).normalized()
	var style: String = class_attack_style(str(rival.class_id))
	rival.play_attack_motion(dir if dir != Vector2.ZERO else Vector2(float(rival.facing), 0.0), style)
	var defense: float = player_defense_value(character)
	var raw: float = float(rival.rival_raw_atk) * _rival_rng.randf_range(0.85, 1.15)
	var dmg: int = GameSession.calculate_pk_damage(raw, defense, str(rival.class_id), float(GameSession.character_fire_resistance(character)))
	_append_chat("[PK] %s의 반격! %d 피해" % [rival.actor_name, dmg])
	_apply_damage_to_player(dmg, rival.position)


func _find_rival_at_world(world_pos: Vector2) -> TownActor:
	var best: TownActor = null
	var best_dist: float = 99999.0
	for r in _rivals:
		var rival := r as TownActor
		if rival == null or not rival.rival_is_alive():
			continue
		var d: float = world_pos.distance_to(rival.hit_center())
		if d <= rival.hit_radius() and d < best_dist:
			best_dist = d
			best = rival
	return best


# ---------------------------------------------------------------------------
# 전투 — 몬스터 공격 · 플레이어 공격 · 처치 보상 · 기절
# ---------------------------------------------------------------------------
func _monster_attack_player(mob: TownActor, species: Dictionary) -> void:
	if _player_dead or _player == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var defense: float = player_defense_value(character)
	## TWOM(아이모)식 방어 스케일링 — 몬스터의 피해는 int(총 방어력 / 5) 만큼 감소한다(최소 1).
	var defense_flat: int = int(floor(defense / 5.0))
	var raw: float = float(species.get("atk", 5)) * _rng.randf_range(0.85, 1.15) - float(defense_flat)
	var dmg: int = maxi(1, int(round(raw)))
	_apply_damage_to_player(dmg, mob.position)


func _apply_damage_to_player(dmg: int, from_pos: Vector2 = Vector2.ZERO) -> void:
	if _player_dead:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var amount: int = maxi(dmg, 1)
	# v18 배리어 — 보호막이 남아 있으면 피해를 먼저 흡수한다.
	if _barrier_hp > 0 and _barrier_time > 0.0:
		var absorbed: int = mini(_barrier_hp, amount)
		_barrier_hp -= absorbed
		amount -= absorbed
		if _barrier_hp <= 0:
			_barrier_time = 0.0
		if _fx != null and _player != null:
			_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(0.55, 0.8, 1.0, 1.0))
		if amount <= 0:
			_refresh_hud()
			return
	character["hp"] = maxi(0, int(character.get("hp", 1)) - amount)
	if _player != null:
		_player.flash_hit(0.18)
		var away: Vector2 = _player.position - from_pos
		if away.length() > 0.5:
			_player_knock = away.normalized() * PLAYER_KNOCKBACK_SPEED
	if _fx != null and _player != null:
		_fx.spawn_damage(_player.position + Vector2(0.0, -78.0), amount, false, true)
		_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(1.0, 0.42, 0.42, 1.0))
	_refresh_hud()
	if int(character["hp"]) <= 0:
		_handle_player_death()
	elif _auto_hunt_enabled:
		var max_hp: int = int(character.get("max_hp", 100))
		var hp: int = int(character.get("hp", 0))
		if float(hp) / float(maxi(max_hp, 1)) <= AUTO_HUNT_LOW_HP_RATIO:
			_set_auto_hunt(false)
			_append_chat("[자동사냥] HP가 낮아 자동사냥을 중지했습니다. (%d/%d)" % [hp, max_hp])
			_show_action_hint("HP가 낮아 자동사냥 중지")


func _handle_player_death() -> void:
	if _player_dead:
		return
	_player_dead = true
	_set_auto_hunt(false)
	_cancel_auto_approach()
	_clear_target()
	_player_knock = Vector2.ZERO
	var character: Dictionary = GameSession.active_character()
	if not character.is_empty():
		var max_hp: int = int(character.get("max_hp", 100))
		character["hp"] = maxi(1, int(round(float(max_hp) * DEATH_REVIVE_HP_RATIO)))
	_append_chat("[전투] 쓰러졌습니다... 정신을 차려 보니 마을로 돌아왔습니다. (HP %d%%)" % int(DEATH_REVIVE_HP_RATIO * 100))
	# PK 페널티 — 빨간 닉네임 상태로 몬스터·사람에게 죽으면 갈색 닉네임 · 사망 시점부터 1시간 · EXP -50%.
	var death_result: Dictionary = GameSession.on_player_death()
	if bool(death_result.get("changed", false)) and str(death_result.get("status", "")) == GameSession.PK_STATUS_BROWN:
		_append_chat("[PK] 빨간 닉네임 상태로 쓰러졌습니다 — 갈색 닉네임 · 1시간 동안 몬스터 사냥 EXP -50%%.")
		_show_action_hint("🟤 갈색 닉네임 — 사망 -50% EXP (1시간)")
	if _player != null:
		_player.say("으악... 쓰러졌다!", 2.4)
	GameSession.sync_to_cloud()
	_refresh_hud()
	_death_timer = DEATH_RETURN_DELAY


## 기본 공격 1회 — 직업별 방식(근접 검 / 궁수 화살 / 법사 매직미사일)으로 공격한다.
## 공격 간격(초/공격)은 전사·노비스 1.2 · 궁수 1.7 · 법사 2.2 로 직업마다 다르고,
## 간격이 긴 직업은 한 방이 그만큼 무겁다(class_damage_scale).
## 원거리 직업은 투사체를 날려 명중 시점에 피해를 주고, 근접 직업은 즉시 피해를 준다.
func _attack_monster(monster: TownActor) -> bool:
	if monster == null or not is_instance_valid(monster) or not monster.monster_is_alive() or _player_dead or _player == null:
		return false
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return false
	var class_id: String = str(character.get("class", "warrior"))
	var style: String = class_attack_style(class_id)
	var attack_range: float = class_attack_range(class_id)
	if _player.position.distance_to(monster.position) > attack_range + 8.0:
		return false
	if _player_attack_cd > 0.0:
		return false
	_player_attack_cd = class_attack_cooldown(class_id)
	var to_monster: Vector2 = monster.position - _player.position
	var attack_dir: Vector2 = to_monster.normalized() if to_monster.length() > 0.01 else Vector2(float(_player.facing), 0.0)
	_player.set_facing_x(to_monster.x)
	# 직업별 공격 모션 — 검 휘두름 / 활 겨눔·시위 / 지팡이 시전
	_player.play_attack_motion(attack_dir, style)

	var power: float = GameSession.character_attack_power(character) * class_damage_scale(class_id)
	var crit_chance: float = _player_crit_chance(character)
	var is_crit: bool = _rng.randf() < crit_chance
	var species: Dictionary = SPECIES.get(monster.monster_type_id, {})
	var defense: float = float(species.get("def", 0))
	var dmg: int = maxi(1, int(round(power * _rng.randf_range(0.85, 1.15) - defense)))
	if is_crit:
		dmg *= 2

	if style == "melee":
		if _fx != null:
			var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
			var ang: float = (monster.position + Vector2(0.0, -34.0) - origin).angle()
			_fx.spawn_slash(origin, ang)
		_apply_monster_damage(monster, dmg, is_crit, style)
		# v18 다중 베기 패시브 — 평타가 전방 여러 마리를 동시에 벤다.
		_apply_multi_slash_passive(monster, character, class_id, style, power)
	else:
		# 원거리 — 화살(궁수) · 매직미사일(법사) 투사체를 날린다. 명중 시 피해.
		var kind: String = "arrow" if style == "bow" else "magic_missile"
		var from_pos: Vector2 = _player.position + Vector2(0.0, -38.0) + attack_dir * 22.0
		var target_pos: Vector2 = monster.position + Vector2(0.0, -36.0)
		if _fx != null:
			var payload: Dictionary = {"target": monster, "damage": dmg, "crit": is_crit, "style": style, "kind": kind}
			_fx.spawn_projectile(kind, from_pos, target_pos, 0.0, payload)
		# v18 연속 사격 패시브 — 궁수 평타 시 가끔 화살 한 발 더.
		if style == "bow":
			_apply_follow_up_passive(monster, character, class_id, from_pos, target_pos, power, defense)
	return true


## 투사체 명중 — 화살/매직미사일이 대상을 맞힌 순간의 버스트 + 피해 적용 (몬스터 · 라이벌 모험가).
func _on_projectile_hit(payload: Dictionary, hit_pos: Vector2) -> void:
	var target = payload.get("target", null)
	if target == null or not is_instance_valid(target):
		return
	if _player_dead:
		return
	var kind: String = str(payload.get("kind", "arrow"))
	var rival := target as TownActor
	if rival != null and rival.is_rival:
		if not rival.rival_is_alive():
			return
		if _fx != null:
			if kind == "fireball":
				_fx.spawn_magic_burst(hit_pos, Color(1.0, 0.55, 0.2, 1.0))
			elif kind == "magic_missile":
				_fx.spawn_magic_burst(hit_pos)
			elif kind == "arrow":
				_fx.spawn_arrow_hit(hit_pos)
		_apply_rival_damage(rival, int(payload.get("damage", 1)), bool(payload.get("crit", false)), str(payload.get("style", "melee")))
		return
	var mob := target as TownActor
	if mob == null or not mob.monster_is_alive():
		return
	if _fx != null:
		if kind == "fireball":
			_fx.spawn_magic_burst(hit_pos, Color(1.0, 0.55, 0.2, 1.0))
		elif kind == "magic_missile":
			_fx.spawn_magic_burst(hit_pos)
		elif kind == "arrow":
			_fx.spawn_arrow_hit(hit_pos)
	_apply_monster_damage(mob, int(payload.get("damage", 1)), bool(payload.get("crit", false)), str(payload.get("style", "melee")))
	# v18 스킬 투사체 효과 — 둔화(발목 사격) · 완전 기절(스턴 샷) · 속박(화염 속박) · 중독(독화살)
	var effect = payload.get("effect", {})
	if typeof(effect) == TYPE_DICTIONARY and not (effect as Dictionary).is_empty():
		_apply_skill_effect_to_monster(mob, effect)


## 몬스터 1마리에게 피해 적용 — 피격 스파크·데미지 숫자·넉백·플래시·어그로·처치.
func _apply_monster_damage(monster: TownActor, dmg: int, is_crit: bool, style: String = "melee") -> void:
	if monster == null or not is_instance_valid(monster) or not monster.monster_is_alive():
		return
	if _fx != null:
		var spark_color: Color = Color(1.0, 0.86, 0.5, 1.0) if is_crit else Color(1.0, 0.95, 0.75, 1.0)
		if style == "magic":
			spark_color = Color(0.76, 0.58, 1.0, 1.0)
		elif style == "bow":
			spark_color = Color(1.0, 0.9, 0.6, 1.0)
		_fx.spawn_spark(monster.position + Vector2(0.0, -52.0 * monster.monster_scale), spark_color)
		_fx.spawn_damage(monster.position + Vector2(0.0, -120.0 * monster.monster_scale), dmg, is_crit, false)
	var away: Vector2 = monster.position - _player.position
	if away.length() > 0.5:
		monster.monster_knock = away.normalized() * MONSTER_KNOCKBACK_SPEED
	monster.monster_hp = maxi(0, monster.monster_hp - dmg)
	monster.flash_hit(0.16)
	monster.monster_aggro = AGGRO_DURATION
	monster.set_walking(false)
	# v18 피의 갈증 — 버프 지속 중 적을 때리면 체력 회복.
	if _bloodthirst_time > 0.0 and _bloodthirst_heal > 0 and _player != null and not _player_dead:
		var bt_character: Dictionary = GameSession.active_character()
		if not bt_character.is_empty():
			var bt_max_hp: int = int(bt_character.get("max_hp", 1))
			var bt_hp_now: int = int(bt_character.get("hp", 0))
			if bt_hp_now < bt_max_hp:
				var heal: int = mini(_bloodthirst_heal, bt_max_hp - bt_hp_now)
				bt_character["hp"] = bt_hp_now + heal
				if _fx != null:
					_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(1.0, 0.4, 0.45, 1.0))
				_refresh_hud()
	if monster.monster_hp <= 0:
		_kill_monster(monster)


## 플레이어의 수동 공격 — 라이벌 모험가에게 PK 피해를 준다.
## 직업별 사거리(근접 125px / 궁수·법사 360px) · 공격 간격(1.2/1.7/2.2초) · 공격 모션을 몬스터 공격과 동일하게 쓰고,
## 피해는 원시 공격력(±15% · 크리티컬 ×2)의 10% (GameSession.calculate_pk_damage) 만 들어간다.
func _attack_rival(rival: TownActor) -> bool:
	if rival == null or not is_instance_valid(rival) or not rival.rival_is_alive() or _player_dead or _player == null:
		return false
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return false
	var class_id: String = str(character.get("class", "warrior"))
	var style: String = class_attack_style(class_id)
	var attack_range: float = class_attack_range(class_id)
	if _player.position.distance_to(rival.position) > attack_range + 8.0:
		return false
	if _player_attack_cd > 0.0:
		return false
	_player_attack_cd = class_attack_cooldown(class_id)
	var to_rival: Vector2 = rival.position - _player.position
	var attack_dir: Vector2 = to_rival.normalized() if to_rival.length() > 0.01 else Vector2(float(_player.facing), 0.0)
	_player.set_facing_x(to_rival.x)
	_player.play_attack_motion(attack_dir, style)

	var power: float = GameSession.character_attack_power(character) * class_damage_scale(class_id)
	var crit_chance: float = _player_crit_chance(character)
	var is_crit: bool = _rival_rng.randf() < crit_chance
	var raw_damage: float = power * _rival_rng.randf_range(0.85, 1.15)
	if is_crit:
		raw_damage *= 2.0
	var dmg: int = GameSession.calculate_pk_damage(raw_damage, rival.rival_defense, class_id)

	if style == "melee":
		if _fx != null:
			var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
			var ang: float = (rival.position + Vector2(0.0, -34.0) - origin).angle()
			_fx.spawn_slash(origin, ang)
		_apply_rival_damage(rival, dmg, is_crit, style)
	else:
		var kind: String = "arrow" if style == "bow" else "magic_missile"
		if _fx != null:
			var from_pos: Vector2 = _player.position + Vector2(0.0, -38.0) + attack_dir * 22.0
			var target_pos: Vector2 = rival.position + Vector2(0.0, -36.0)
			var payload: Dictionary = {"target": rival, "damage": dmg, "crit": is_crit, "style": style, "kind": kind}
			_fx.spawn_projectile(kind, from_pos, target_pos, 0.0, payload)
		else:
			_apply_rival_damage(rival, dmg, is_crit, style)
	return true


## 라이벌 1명에게 PK 피해 적용 — 스파크 · 데미지 숫자 · 넉백 · 피격 플래시 · 어그로 · PK 킬 처리.
func _apply_rival_damage(rival: TownActor, dmg: int, is_crit: bool, style: String = "melee") -> void:
	if rival == null or not is_instance_valid(rival) or not rival.rival_is_alive():
		return
	if _fx != null:
		var spark_color: Color = Color(1.0, 0.86, 0.5, 1.0) if is_crit else Color(1.0, 0.56, 0.32, 1.0)
		if style == "magic":
			spark_color = Color(0.76, 0.58, 1.0, 1.0)
		_fx.spawn_spark(rival.position + Vector2(0.0, -46.0), spark_color)
		_fx.spawn_damage(rival.position + Vector2(0.0, -128.0), dmg, is_crit, false)
	var away: Vector2 = rival.position - _player.position
	if away.length() > 0.5:
		rival.rival_knock = away.normalized() * RIVAL_KNOCKBACK_SPEED
	rival.rival_hp = maxi(0, rival.rival_hp - dmg)
	rival.flash_hit(0.16)
	rival.rival_aggro = RIVAL_AGGRO_DURATION
	rival.set_walking(false)
	_append_chat("[PK] %s에게 %d 피해! (남은 HP %d/%d)" % [rival.actor_name, dmg, rival.rival_hp, rival.rival_max_hp])
	if rival.rival_hp <= 0:
		_kill_rival(rival)
	# 실시간 PK — 상대(실제 접속자)에게 피해 · 사망을 브로드캐스트해 상대 화면에도 바로 반영한다.
	if GameSession.cloud != null:
		var target_id: String = str(rival.get_meta("account_id", rival.remote_account_id))
		GameSession.cloud.realtime_broadcast_pk_hit(str(GameSession.account_id), target_id, dmg, rival.rival_hp <= 0)


## 라이벌 모험가를 쓰러뜨렸다 — PK 킬: 빨간 닉네임(1시간) · 몬스터 사냥 EXP -30%, 15초 뒤 리스폰.
func _kill_rival(rival: TownActor) -> void:
	if rival == null:
		return
	if _target_actor == rival:
		_clear_target()
	rival.rival_state = "dead"
	rival.rival_hp = 0
	rival.rival_aggro = 0.0
	rival.rival_knock = Vector2.ZERO
	rival.rival_respawn_timer = RIVAL_RESPAWN_TIME
	rival.set_targeted(false)
	rival.queue_redraw()
	GameSession.on_pk_kill()
	_append_chat("[PK] %s을(를) 쓰러뜨렸습니다! 닉네임이 빨간색이 되었고 1시간 동안 몬스터 사냥 EXP가 30%% 줄어듭니다." % rival.actor_name)
	_show_action_hint("⚔️ PK 킬! 빨간 닉네임 · 몬스터 EXP -30% (1시간)")
	_refresh_hud()
	GameSession.sync_to_cloud()

func _kill_monster(monster: TownActor) -> void:
	if monster == null:
		return
	var species: Dictionary = SPECIES.get(monster.monster_type_id, {})
	var named: bool = bool(species.get("named", false))
	var base_exp: int = int(species.get("exp", 0))
	# PK 페널티 — 빨간 닉네임 -30% (×0.70) · 갈색 닉네임 -50% (×0.50).
	var pk_mult: float = GameSession.hunting_exp_multiplier()
	var pk_percent: int = GameSession.pk_penalty_percent()
	var exp_gain: int = GameSession.monster_exp_gain(base_exp)
	var pk_suffix: String = (" (PK 페널티 -%d%%)" % pk_percent) if pk_mult < 1.0 and pk_percent > 0 else ""
	var gold_gain: int = maxi(1, int(round(float(species.get("gold", 0)) * _rng.randf_range(0.9, 1.15))))

	if _target_actor == monster:
		_clear_target()
	monster.start_monster_death()

	GameSession.add_gold(gold_gain)
	var exp_result: Dictionary = GameSession.gain_exp(exp_gain)
	var kill_total: int = GameSession.record_monster_kill(monster.monster_type_id)
	_kill_count_session += 1

	var drops: Array = roll_loot(monster.monster_type_id, _rng)
	var dropped_items: Array = []
	for drop in drops:
		var item_id: String = str(drop["id"])
		var count: int = int(drop.get("count", 1))
		if GameSession.grant_item(item_id, count):
			dropped_items.append({"id": item_id, "count": count})
		else:
			_append_chat("[전투] 가방이 가득 차 %s을(를) 놓쳤습니다." % GameSession.item_name(item_id))

	var drop_parts: Array = []
	for d in dropped_items:
		var drop_id: String = str(d["id"])
		var drop_name: String = GameSession.item_name(drop_id)
		if GameSession.is_equipment_item(drop_id):
			# 드랍 장비 이름은 등급 색(초록 고급 · 파랑 희귀 · 보라 유니크 · 검붉은 전설)으로 채팅 로그에 표시한다.
			var grade_key: String = GameSession.item_grade(drop_id).to_upper()
			drop_name = "{{%s}}%s{{/%s}}" % [grade_key, drop_name, grade_key]
		drop_parts.append("%s x%d" % [drop_name, int(d["count"])])
	var drop_text: String = (" · 획득: " + ", ".join(drop_parts)) if not drop_parts.is_empty() else ""
	_append_chat("[전투] %s 처치! +%d EXP%s · +%d G%s (도감 %d마리)" % [monster.actor_name, exp_gain, pk_suffix, gold_gain, drop_text, kill_total])

	monster.monster_respawn_timer = NAMED_RESPAWN_TIME if named else _rng.randf_range(MONSTER_RESPAWN_MIN, MONSTER_RESPAWN_MAX)
	if named:
		_show_action_hint("👑 %s 처치! +%d EXP%s · +%d G" % [monster.actor_name, exp_gain, pk_suffix, gold_gain])

	if bool(exp_result.get("leveled_up", false)):
		var new_level: int = int(exp_result.get("new_level", 1))
		var hp_gained: float = float(exp_result.get("hp_gained", 0.0))
		var mp_gained: float = float(exp_result.get("mp_gained", 0.0))
		_append_chat("[레벨업] Lv.%d 달성! 최대 HP +%s · 최대 MP +%s (HP/MP 완전 회복 · 스탯·공격력은 그대로)" % [new_level, GameSession.format_growth_amount(hp_gained), GameSession.format_growth_amount(mp_gained)])
		if _player != null:
			_player.say("레벨 업! Lv.%d" % new_level, 3.0)
		_show_action_hint("✨ 레벨 업! Lv.%d" % new_level)

	_refresh_hud()
	GameSession.sync_to_cloud()


## 드랍 굴림 — 종족별 확률표(drops)대로 실제 드랍 목록을 돌려준다(테스트 · 전투 공용).
func roll_loot(monster_type_id: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if not SPECIES.has(monster_type_id):
		return out
	for entry in SPECIES[monster_type_id].get("drops", []):
		if rng.randf() <= float(entry.get("chance", 0.0)):
			out.append({"id": str(entry["id"]), "count": int(entry.get("count", 1))})
	return out


# ---------------------------------------------------------------------------
# 입력 — 몬스터 터치 · 포탈 터치 (Town 의 _unhandled_input / 조이스틱 secondary_tap 이 그대로 호출)
# ---------------------------------------------------------------------------
func handle_tap_world(world_pos: Vector2) -> void:
	if _is_modal_open() or _player == null or _player_dead or _transitioning:
		return
	var rival: TownActor = _find_rival_at_world(world_pos)
	if rival != null:
		# 라이벌 모험가 — 첫 터치로 PK 대상 선택(주황빛 빨간 링), 다시 터치하면 공격.
		if _target_actor == rival:
			_press_attack_on_rival(rival)
		else:
			_set_target(rival)
			if _player.position.distance_to(rival.position) <= player_attack_range():
				_show_action_hint("[PK] %s 선택 — 다시 터치하면 공격합니다" % rival.actor_name)
			else:
				_show_action_hint("[PK] %s 선택 — 다시 터치하면 다가가 공격합니다" % rival.actor_name)
		return
	var monster: TownActor = _find_monster_at_world(world_pos)
	if monster != null:
		if _target_actor == monster:
			# 이미 대상인 몬스터를 다시 터치 — 사거리 안이면 공격, 밖이면 자동 접근 후 공격.
			_press_attack_on_target(monster)
		else:
			_set_target(monster)
			var species: Dictionary = SPECIES.get(monster.monster_type_id, {})
			var prefix: String = "👑 " if bool(species.get("named", false)) else ""
			if _player.position.distance_to(monster.position) <= player_attack_range():
				_show_action_hint("%s%s 선택 — 다시 터치하면 공격합니다" % [prefix, monster.actor_name])
			else:
				_show_action_hint("%s%s 선택 — 다시 터치하면 다가가 공격합니다" % [prefix, monster.actor_name])
		return
	var portal: TownActor = _find_portal_at_world(world_pos)
	if portal != null:
		_handle_portal_interaction(portal)
		return
	if _field_crafter_actor != null and is_instance_valid(_field_crafter_actor):
		var crafter_dist: float = world_pos.distance_to(_field_crafter_actor.hit_center())
		if crafter_dist <= _field_crafter_actor.hit_radius():
			if _target_actor == _field_crafter_actor:
				_interact_with_target(_field_crafter_actor)
			else:
				_set_target(_field_crafter_actor)
				if _player.position.distance_to(_field_crafter_actor.position) <= INTERACT_RANGE:
					_show_action_hint("%s 선택 — 다시 터치하면 대화합니다" % _field_crafter_actor.nameplate_text())
				else:
					_show_action_hint("%s 선택 — [대화]로 다가가세요" % _field_crafter_actor.nameplate_text())
			return
	if _target_actor != null:
		_clear_target()


# ---------------------------------------------------------------------------
# 타겟팅 · 자동 접근 · 포탈 이동
# ---------------------------------------------------------------------------
func _on_attack_pressed() -> void:
	if _is_modal_open() or _player == null or _player_dead or _transitioning:
		return
	if _target_actor != null and _target_actor.is_rival and _target_actor.rival_is_alive():
		_press_attack_on_rival(_target_actor)
		return
	if _target_actor != null and _target_actor.is_monster and _target_actor.monster_is_alive():
		_press_attack_on_target(_target_actor)
		return
	var nearest: TownActor = _nearest_living_monster()
	if nearest == null:
		_show_action_hint("가까이에 몬스터가 없습니다")
		return
	_set_target(nearest)
	_press_attack_on_target(nearest)


## [공격] / 대상 몬스터 재터치 — 사거리 안이면 즉시 공격, 밖이면 자동 접근 후 공격한다.
func _press_attack_on_target(monster: TownActor) -> void:
	if monster == null or not is_instance_valid(monster) or not monster.monster_is_alive() or _player == null:
		return
	_set_target(monster)
	var dist: float = _player.position.distance_to(monster.position)
	if dist <= player_attack_range():
		_cancel_auto_approach()
		_attack_monster(monster)
	else:
		_start_auto_approach(monster)
		var prefix: String = "👑 " if monster.monster_named else ""
		_show_action_hint("%s%s에게 자동 접근" % [prefix, monster.actor_name])


## 수동 공격 — 라이벌 모험가 대상. 사거리 안이면 즉시 PK 공격, 밖이면 자동 접근 후 공격한다.
## (자동사냥은 라이벌을 절대 타겟하지 않는다 — 수동 [⚔️ 공격] · 라이벌 재터치로만 PK 한다.)
func _press_attack_on_rival(rival: TownActor) -> void:
	if rival == null or not is_instance_valid(rival) or not rival.rival_is_alive() or _player == null:
		return
	_set_target(rival)
	var dist: float = _player.position.distance_to(rival.position)
	if dist <= player_attack_range():
		_cancel_auto_approach()
		_attack_rival(rival)
	else:
		_start_auto_approach(rival)
		_show_action_hint("[PK] %s에게 자동 접근" % rival.actor_name)


func _on_target_pressed() -> void:
	if _is_modal_open() or _player == null or _player_dead or _transitioning:
		return
	var ordered: Array = _monsters_sorted_by_distance()
	if ordered.is_empty():
		_show_action_hint("가까이에 몬스터가 없습니다")
		return
	var index: int = ordered.find(_target_actor)
	var next_monster: TownActor = ordered[(index + 1) % ordered.size()] if index >= 0 else ordered[0]
	_set_target(next_monster)
	var species: Dictionary = SPECIES.get(next_monster.monster_type_id, {})
	var prefix: String = "👑 " if next_monster.monster_named else ""
	_show_action_hint("%s%s · Lv.%d · %s" % [prefix, next_monster.actor_name, int(species.get("level", 1)), str(species.get("tier", ""))])


## Town 의 자동 접근을 사냥터용으로 확장 — 몬스터는 공격 사거리까지, 포탈은 상호작용 거리까지 걸어간다.
func _update_auto_approach(delta: float) -> void:
	var target: TownActor = _auto_approach_target
	if target == null or not is_instance_valid(target) or not target.is_targetable():
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		return
	var is_talk_target: bool = target.is_portal or target.is_npc
	var stop_dist: float = INTERACT_RANGE * 0.82 if is_talk_target else player_attack_range() * APPROACH_STOP_RATIO
	var to_target: Vector2 = target.position - _player.position
	var dist: float = to_target.length()
	if dist <= stop_dist:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		if target.is_portal:
			_travel_through_portal(target)
		elif target.is_npc:
			_interact_with_target(target)
		elif target.is_rival:
			_attack_rival(target)
		else:
			_attack_monster(target)
		return
	_auto_approach_time += delta
	if _auto_approach_time > AUTO_APPROACH_TIMEOUT:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		_show_action_hint("길이 막혀 있습니다 — 다른 길로 이동해 보세요")
		if _auto_hunt_enabled:
			_auto_hunt_retarget_cd = 1.0
			_auto_hunt_exclude = target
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
		_show_action_hint("길이 막혀 있습니다 — 다른 길로 이동해 보세요")
		if _auto_hunt_enabled:
			_auto_hunt_retarget_cd = 1.0
			_auto_hunt_exclude = target


func _handle_portal_interaction(portal: TownActor) -> void:
	if portal == null:
		return
	var def: Dictionary = portal.get_meta("portal_def", {})
	var target_name: String = str(def.get("target_name", ""))
	if _player.position.distance_to(portal.position) <= INTERACT_RANGE:
		_travel_through_portal(portal)
		return
	_set_target(portal)
	_start_auto_approach(portal)
	_show_action_hint("포탈로 이동 — %s" % target_name)


func _travel_through_portal(portal: TownActor) -> void:
	if _transitioning or portal == null:
		return
	var def: Dictionary = portal.get_meta("portal_def", {})
	if def.is_empty():
		return
	_cancel_auto_approach()
	_clear_target()
	_set_auto_hunt(false)
	var kind: String = str(def.get("kind", ""))
	if kind == "town":
		GameSession.hunting_zone = 1
		GameSession.hunting_prev_zone = 0
		_transition_to_scene(TOWN_SCENE)
		return
	var target_zone: int = clampi(int(def.get("target", 1)), 1, ZONE_COUNT)
	GameSession.hunting_prev_zone = _zone
	GameSession.hunting_zone = target_zone
	_transition_to_scene(HUNTING_GROUND_SCENE)


# ---------------------------------------------------------------------------
# 자동사냥 (AUTO) — 가장 가까운 몬스터를 찾아가 자동으로 공격
# ---------------------------------------------------------------------------
func _on_auto_hunt_pressed() -> void:
	if _is_modal_open() or _player == null or _player_dead or _transitioning:
		return
	_set_auto_hunt(not _auto_hunt_enabled)


## 자동사냥 토글. 켜면 가장 가까운 몬스터를 타겟하고 접근해 공격한다.
## - 조이스틱을 잡으면 그 순간 수동 이동이 우선이고, 놓으면 토글이 켜져 있는 한 다시 이어서 사냥한다.
## - 수동 [공격] · [타겟]으로 대상을 바꿔도 토글은 유지된다.
## - 몬스터가 없으면 리스폰을 기다리고, HP가 25% 이하가 되면 자동으로 꺼진다.
func _set_auto_hunt(enabled: bool) -> void:
	if _auto_hunt_enabled == enabled:
		_refresh_auto_hunt_button()
		return
	_auto_hunt_enabled = enabled
	_auto_hunt_exclude = null
	if enabled:
		# 자동사냥은 몬스터만 타겟한다 — 라이벌 모험가를 대상으로 잡혀 있었다면 즉시 해제.
		if _target_actor != null and not (_target_actor.is_monster and _target_actor.monster_is_alive()):
			_clear_target()
		var character: Dictionary = GameSession.active_character()
		var max_hp: int = int(character.get("max_hp", 100))
		var hp: int = int(character.get("hp", max_hp))
		if float(hp) / float(maxi(max_hp, 1)) <= AUTO_HUNT_LOW_HP_RATIO:
			_auto_hunt_enabled = false
			_show_action_hint("HP가 낮아 자동사냥을 시작할 수 없습니다")
			_append_chat("[자동사냥] HP가 %d%% 이하라 시작할 수 없습니다." % int(AUTO_HUNT_LOW_HP_RATIO * 100))
		else:
			_show_action_hint("🤖 자동사냥 시작 — 조이스틱을 잡으면 잠시 멈추고 놓으면 다시 이어서 사냥합니다")
			_append_chat("[자동사냥] 시작 — 가장 가까운 몬스터를 찾아 자동으로 사냥합니다.")
	else:
		_cancel_auto_approach()
		_show_action_hint("자동사냥 중지")
		_append_chat("[자동사냥] 중지")
	_refresh_auto_hunt_button()


func _update_auto_hunt(delta: float) -> void:
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		_set_auto_hunt(false)
		return
	var max_hp: int = int(character.get("max_hp", 100))
	var hp: int = int(character.get("hp", max_hp))
	if float(hp) / float(maxi(max_hp, 1)) <= AUTO_HUNT_LOW_HP_RATIO:
		_set_auto_hunt(false)
		_show_action_hint("HP가 낮아 자동사냥 중지")
		_apply_player_move(Vector2.ZERO, delta)
		return
	if _auto_hunt_retarget_cd > 0.0:
		_apply_player_move(Vector2.ZERO, delta)
		return

	var target: TownActor = _target_actor
	if target == null or not is_instance_valid(target) or not (target.is_monster and target.monster_is_alive()):
		_auto_hunt_exclude = null
		target = _nearest_living_monster(_auto_hunt_exclude if _auto_hunt_exclude != null else null)
		if target == null:
			_apply_player_move(Vector2.ZERO, delta)
			if _auto_hunt_wait_hint_cd <= 0.0:
				_show_action_hint("주변에 몬스터가 없습니다 — 리스폰을 기다리는 중")
				_auto_hunt_wait_hint_cd = 2.0
			return
		_set_target(target)

	# 멀리 있는 대상을 쫓는 중 더 가까운 몬스터가 있으면 갈아탄다.
	var nearest: TownActor = _nearest_living_monster(_auto_hunt_exclude)
	if nearest != null and nearest != target and target.position.distance_to(_player.position) > 480.0 and nearest.position.distance_to(_player.position) < 340.0:
		target = nearest
		_set_target(target)

	var to_target: Vector2 = target.position - _player.position
	var dist: float = to_target.length()
	if dist <= player_attack_range() * APPROACH_STOP_RATIO:
		_cancel_auto_approach()
		_apply_player_move(Vector2.ZERO, delta)
		_player.set_facing_x(to_target.x)
		# v18 자동사냥 — 배워 둔 액티브 스킬을 각자 쿨타임마다 자동 발동한다(패시브는 상시 적용).
		_auto_cast_skills()
		if _player_attack_cd <= 0.0:
			_attack_monster(target)
	else:
		if _auto_approach_target != target:
			_start_auto_approach(target)
		_update_auto_approach(delta)


# ---------------------------------------------------------------------------
# 사냥터 HUD — EXP 바 · 액션 패드(공격/타겟/자동사냥) · 구역명 · 몬스터 도감
# ---------------------------------------------------------------------------
func _add_badge_extra_rows(info_box: VBoxContainer) -> void:
	var exp_row := HBoxContainer.new()
	exp_row.name = "ExpRow"
	exp_row.add_theme_constant_override("separation", 6)
	exp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_box.add_child(exp_row)
	exp_row.add_child(_make_label("EXP", 14, Color(1.0, 0.86, 0.45, 1.0)))
	_exp_bar = _make_bar("EXPBar", Color(0.98, 0.78, 0.28, 1.0), Color(0.2, 0.17, 0.12, 1.0), 190.0, 13.0)
	exp_row.add_child(_exp_bar)
	_exp_label = _make_label("0/%d" % GameSession.exp_to_next_level(1), 14, C_TEXT)
	_exp_label.name = "EXPLabel"
	exp_row.add_child(_exp_label)
	# EXP 줄이 붙어 길어진 배지 높이를 맞춘다.
	var badge: Control = info_box.get_parent().get_parent() as Control
	if badge != null:
		badge.custom_minimum_size = Vector2(478.0, 174.0)
		badge.size = Vector2(478.0, 174.0)


func _refresh_badge_extra() -> void:
	if _exp_bar == null or _exp_label == null:
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var level: int = int(character.get("level", 1))
	var exp: int = int(character.get("exp", 0))
	var need: int = GameSession.exp_to_next_level(level)
	_exp_bar.max_value = float(maxi(need, 1))
	_exp_bar.value = float(clampi(exp, 0, maxi(need, 1)))
	_exp_label.text = "%d/%d" % [exp, need]


func _refresh_hud() -> void:
	super._refresh_hud()
	_refresh_auto_hunt_button()
	_refresh_skill_bar()


## 사냥터는 캐릭터 배지가 EXP 줄만큼 높아서(실측 190px) PK 페널티 배지를 그 아래에 붙인다.
func _pk_status_badge_top() -> float:
	return 206.0


func _build_action_pad() -> void:
	# 왼쪽 아래 조이스틱과 좌우 대칭인 오른쪽 아래 엄지 영역.
	_action_pad = Control.new()
	_action_pad.name = "ActionPad"
	_action_pad.anchor_left = 1.0
	_action_pad.anchor_right = 1.0
	_action_pad.anchor_top = 1.0
	_action_pad.anchor_bottom = 1.0
	_action_pad.offset_left = -238.0
	_action_pad.offset_top = -390.0
	_action_pad.offset_right = -16.0
	_action_pad.offset_bottom = -186.0
	_action_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_action_pad)

	_attack_button = _make_action_button("AttackButton", "⚔️\n공격", Vector2(140.0, 140.0), 24)
	_attack_button.position = Vector2(82.0, 60.0)
	_attack_button.tooltip_text = "가장 가까운 몬스터 자동 타겟팅 · 사거리 밖이면 자동 접근 후 공격"
	_attack_button.pressed.connect(_on_attack_pressed)
	_enable_touch_fallback(_attack_button, _on_attack_pressed)
	_action_pad.add_child(_attack_button)

	_target_button = _make_action_button("TargetButton", "🎯 타겟", Vector2(96.0, 44.0), 16)
	_target_button.position = Vector2(126.0, 6.0)
	_target_button.tooltip_text = "가까운 순서대로 몬스터 대상 전환"
	_target_button.pressed.connect(_on_target_pressed)
	_enable_touch_fallback(_target_button, _on_target_pressed)
	_action_pad.add_child(_target_button)

	_field_talk_button = _make_action_button("FieldTalkButton", "💬\n대화하기", Vector2(76.0, 84.0), 14)
	_field_talk_button.position = Vector2(0.0, 104.0)
	_field_talk_button.tooltip_text = "제작상인과 대화해 30제·40제 장비를 제작합니다"
	_field_talk_button.pressed.connect(_on_talk_pressed)
	_enable_touch_fallback(_field_talk_button, _on_talk_pressed)
	_field_talk_button.visible = _crafter_tier != ""
	_action_pad.add_child(_field_talk_button)

	_auto_hunt_button = _make_action_button("AutoHuntButton", "🤖 자동사냥", Vector2(118.0, 44.0), 15)
	_auto_hunt_button.position = Vector2(4.0, 6.0)
	_auto_hunt_button.tooltip_text = "자동사냥 켜기/끄기 — 몬스터를 찾아가 자동으로 공격합니다"
	_auto_hunt_button.pressed.connect(_on_auto_hunt_pressed)
	_enable_touch_fallback(_auto_hunt_button, _on_auto_hunt_pressed)
	_action_pad.add_child(_auto_hunt_button)
	_refresh_auto_hunt_button()

	_action_hint_label = _make_label("", 18, Color(1.0, 0.92, 0.66, 1.0))
	_action_hint_label.name = "ActionHintLabel"
	_action_hint_label.anchor_left = 1.0
	_action_hint_label.anchor_right = 1.0
	_action_hint_label.anchor_top = 1.0
	_action_hint_label.anchor_bottom = 1.0
	_action_hint_label.offset_left = -460.0
	_action_hint_label.offset_top = -436.0
	_action_hint_label.offset_right = -16.0
	_action_hint_label.offset_bottom = -398.0
	_action_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_action_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action_hint_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1, 0.95))
	_action_hint_label.add_theme_constant_override("outline_size", 6)
	_action_hint_label.visible = false
	_hud_root.add_child(_action_hint_label)

	_build_skill_bar()


## ---------------------------------------------------------------------------
## v18 직업별 스킬 21종 — 슬롯 2페이지(4칸 × 2) · 소모품 슬롯 · 발동 · 쿨타임 · 상태이상
## ---------------------------------------------------------------------------
func _build_skill_bar() -> void:
	if _hud_root == null:
		return
	_skill_bar = Control.new()
	_skill_bar.name = "SkillBar"
	_skill_bar.anchor_left = 1.0
	_skill_bar.anchor_right = 1.0
	_skill_bar.anchor_top = 1.0
	_skill_bar.anchor_bottom = 1.0
	var total_w: float = SKILL_SLOT_SIZE * float(GameSession.SKILL_PAGE_SIZE) + SKILL_SLOT_GAP * float(GameSession.SKILL_PAGE_SIZE - 1)
	_skill_bar.offset_left = -SKILL_BAR_RIGHT_MARGIN - total_w
	_skill_bar.offset_top = -SKILL_BAR_BOTTOM - SKILL_SLOT_SIZE - SKILL_PAGE_LABEL_H
	_skill_bar.offset_right = -SKILL_BAR_RIGHT_MARGIN
	_skill_bar.offset_bottom = -SKILL_BAR_BOTTOM
	_skill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_skill_bar)
	_skill_page_label = _make_label("", 12, Color(0.86, 0.9, 1.0, 0.95))
	_skill_page_label.name = "SkillPageLabel"
	_skill_page_label.position = Vector2(0.0, 0.0)
	_skill_page_label.size = Vector2(total_w, SKILL_PAGE_LABEL_H)
	_skill_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skill_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skill_page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_page_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1, 0.95))
	_skill_page_label.add_theme_constant_override("outline_size", 4)
	_skill_bar.add_child(_skill_page_label)
	_skill_slots.clear()
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var slot_name: String = "SkillSlot%d" % (i + 1)
		var button: Button = _make_action_button(slot_name, "🔒", Vector2(SKILL_SLOT_SIZE, SKILL_SLOT_SIZE), 12)
		button.position = Vector2(float(i % GameSession.SKILL_PAGE_SIZE) * (SKILL_SLOT_SIZE + SKILL_SLOT_GAP), SKILL_PAGE_LABEL_H)
		button.pressed.connect(_on_skill_slot_pressed.bind(i))
		_enable_touch_fallback(button, _on_skill_slot_pressed.bind(i))
		_skill_bar.add_child(button)
		_skill_slots.append(button)
	_skill_page = 0
	_refresh_skill_bar()


func skill_bar() -> Control:
	return _skill_bar


func skill_slots() -> Array:
	return _skill_slots


func skill_slot_button(index: int) -> Button:
	if index < 0 or index >= _skill_slots.size():
		return null
	return _skill_slots[index] as Button


func skill_page() -> int:
	return _skill_page


func skill_page_count() -> int:
	return GameSession.SKILL_PAGE_COUNT


## 슬롯 페이지 전환(0 = 1~4번 · 1 = 5~8번). 드래그 · 테스트 모두 이 함수를 쓴다.
func set_skill_page(page: int) -> void:
	_skill_page = clampi(page, 0, GameSession.SKILL_PAGE_COUNT - 1)
	_refresh_skill_bar()


## v17 호환 — 배운 첫 액티브 스킬(1번 슬롯 우선)의 남은 쿨타임.
func skill_cooldown() -> float:
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var skill: Dictionary = GameSession.character_slot_skill(i)
		if not skill.is_empty():
			return skill_cooldown_for(str(skill.get("id", "")))
	return 0.0


func skill_cooldown_for(skill_id: String) -> float:
	return float(_skill_cooldowns.get(skill_id, 0.0))


func reset_skill_cooldowns() -> void:
	_skill_cooldowns.clear()
	_refresh_skill_bar()


func skill_balance(skill_id: String) -> Dictionary:
	return SKILL_BALANCE.get(skill_id, {})


func active_skill() -> Dictionary:
	return GameSession.active_skill()


func _skill_icon(skill_id: String) -> String:
	return str(GameSession.skill_def(skill_id).get("icon", "✨"))


func _item_slot_icon(item_id: String) -> String:
	if item_id == "potion_mp":
		return "💧"
	return "🧪"


func _style_skill_slot(button: Button, learned: bool, cooling: bool, item_slot: bool = false) -> void:
	var radius: int = int(SKILL_SLOT_SIZE * 0.5)
	var base := Color(0.14, 0.19, 0.36, 0.94)
	var border := Color(0.96, 0.79, 0.34, 0.95)
	var font_color := Color(0.95, 0.96, 1.0, 1.0)
	if not learned:
		base = Color(0.1, 0.12, 0.22, 0.9)
		border = Color(0.42, 0.46, 0.6, 0.75)
		font_color = Color(0.62, 0.66, 0.78, 0.9)
	elif item_slot:
		base = Color(0.12, 0.3, 0.22, 0.95)
		border = Color(0.52, 0.92, 0.64, 0.95)
		font_color = Color(0.92, 1.0, 0.94, 1.0)
	elif cooling:
		base = Color(0.12, 0.14, 0.24, 0.94)
		border = Color(0.5, 0.58, 0.78, 0.9)
		font_color = Color(0.78, 0.82, 0.94, 0.95)
	button.add_theme_stylebox_override("normal", _stylebox(base, border, 4, radius, 4.0, 4.0))
	button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.12), border.lightened(0.14), 4, radius, 4.0, 4.0))
	button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.12), Color(1.0, 0.9, 0.56, 1.0), 5, radius, 4.0, 4.0))
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.96, 0.82, 1))
	button.add_theme_color_override("font_focus_color", font_color)


func _refresh_skill_bar() -> void:
	if _skill_slots.is_empty():
		return
	var slots: Array = GameSession.character_skill_slots()
	for i in range(_skill_slots.size()):
		var button: Button = _skill_slots[i] as Button
		if button == null:
			continue
		var on_page: bool = (i / GameSession.SKILL_PAGE_SIZE) == _skill_page
		button.visible = on_page
		var entry = slots[i] if i < slots.size() else null
		var item_id: String = ""
		var skill_id: String = ""
		var tier: int = 1
		if typeof(entry) == TYPE_DICTIONARY:
			item_id = str((entry as Dictionary).get("item", ""))
			skill_id = str((entry as Dictionary).get("id", ""))
			tier = int((entry as Dictionary).get("tier", 1))
		if item_id != "":
			# 소모품이 끼어 있으면 터치 시 소모품 우선 — 슬롯 표시도 소모품을 보여 준다.
			var count: int = GameSession.inventory_item_count(item_id)
			var item_label: String = GameSession.item_name(item_id)
			button.text = "%s\n%s x%d" % [_item_slot_icon(item_id), item_label.replace(" 물약", "약"), count]
			var skill_suffix: String = (" (스킬 %s %d단)" % [GameSession.skill_name(skill_id), tier]) if skill_id != "" else ""
			button.tooltip_text = "%s x%d — 터치하면 바로 사용합니다%s" % [item_label, count, skill_suffix]
			button.set_meta("learned", true)
			button.set_meta("skill_id", skill_id)
			button.set_meta("item_id", item_id)
			_style_skill_slot(button, true, false, true)
		elif skill_id != "":
			var def: Dictionary = GameSession.skill_def(skill_id)
			var skill_label: String = str(def.get("name", skill_id))
			var cooling: bool = skill_cooldown_for(skill_id) > 0.0
			if cooling:
				button.text = "⏳\n%.1f" % skill_cooldown_for(skill_id)
			else:
				button.text = "%s\n%s %d단" % [_skill_icon(skill_id), skill_label, tier]
			button.tooltip_text = "%s %d단 — %s" % [skill_label, tier, GameSession.skill_description(skill_id, tier)]
			button.set_meta("skill_id", skill_id)
			button.set_meta("item_id", "")
			button.set_meta("learned", true)
			_style_skill_slot(button, true, cooling)
		else:
			button.text = "🔒"
			button.tooltip_text = "스킬북을 사용해 배우세요" if i == 0 else "잠긴 스킬 슬롯 — 스킬북을 사용해 배우세요"
			button.set_meta("skill_id", "")
			button.set_meta("item_id", "")
			button.set_meta("learned", false)
			_style_skill_slot(button, false, false)
	if _skill_page_label != null:
		_skill_page_label.text = "◀ 스킬 %d/%d ▶" % [_skill_page + 1, GameSession.SKILL_PAGE_COUNT]


## ---------------------------------------------------------------------------
## Android 터치 — 스킬 슬롯 페이지 드래그(좌우로 끌면 다음/이전 4칸 페이지)
## ---------------------------------------------------------------------------
## Town._input 은 모달 스크롤만 다루므로, 사냥터에서는 스킬 바 드래그를 먼저 감지한다.
## · 드래그로 페이지가 넘어가면 그 손가락의 드래그·해제 이벤트를 소비해 버튼 오클릭을 막는다.
func _input(event: InputEvent) -> void:
	if _handle_skill_bar_touch(event):
		return
	super._input(event)


func _handle_skill_bar_touch(event: InputEvent) -> bool:
	if _skill_bar == null or not is_instance_valid(_skill_bar):
		return false
	if _is_modal_open() or _player_dead or _transitioning:
		if _skill_drag_index != -1:
			_reset_skill_drag()
		return false
	var bar_rect: Rect2 = _skill_bar.get_global_rect()
	if event is InputEventScreenTouch:
		if event.pressed:
			if _skill_drag_index == -1 and bar_rect.has_point(event.position):
				_skill_drag_index = event.index
				_skill_drag_start = event.position
				_skill_drag_active = false
				_skill_drag_switched = false
			return false
		if event.index == _skill_drag_index:
			var was_drag: bool = _skill_drag_active
			_reset_skill_drag()
			if was_drag:
				get_viewport().set_input_as_handled()
				return true
		return false
	if event is InputEventScreenDrag:
		if event.index == _skill_drag_index:
			var total: Vector2 = event.position - _skill_drag_start
			if not _skill_drag_active:
				if absf(total.x) >= SKILL_DRAG_THRESHOLD and absf(total.x) > absf(total.y):
					_skill_drag_active = true
					_switch_skill_page_by_drag(total.x)
			if _skill_drag_active:
				get_viewport().set_input_as_handled()
				return true
	return false


func _switch_skill_page_by_drag(delta_x: float) -> void:
	if _skill_drag_switched:
		return
	_skill_drag_switched = true
	if delta_x < 0.0:
		if _skill_page < GameSession.SKILL_PAGE_COUNT - 1:
			set_skill_page(_skill_page + 1)
			_show_action_hint("스킬 페이지 %d/%d" % [_skill_page + 1, GameSession.SKILL_PAGE_COUNT])
	else:
		if _skill_page > 0:
			set_skill_page(_skill_page - 1)
			_show_action_hint("스킬 페이지 %d/%d" % [_skill_page + 1, GameSession.SKILL_PAGE_COUNT])


func _reset_skill_drag() -> void:
	_skill_drag_index = -1
	_skill_drag_active = false
	_skill_drag_switched = false


## 스킬 슬롯 버튼(1~8번 = 0~7) — 터치/클릭 모두 이 핸들러로 들어온다.
## 소모품이 끼어 있으면 그 물약을 먼저 사용하고, 없으면 스킬을 발동한다.
func _on_skill_slot_pressed(slot_index: int) -> void:
	if _player == null or _player_dead or _transitioning or _is_modal_open():
		return
	if _skill_drag_active:
		return
	var item_id: String = GameSession.character_slot_item(slot_index)
	if item_id != "":
		_use_slot_consumable(slot_index)
		return
	var skill: Dictionary = GameSession.character_slot_skill(slot_index)
	if skill.is_empty():
		if slot_index == 0:
			_show_action_hint("🔒 스킬북을 사용해 스킬을 배우세요")
			_append_chat("[스킬] 아직 배운 스킬이 없습니다 — 가방에서 스킬북을 사용해 배우세요.")
		else:
			_show_action_hint("🔒 아직 잠긴 스킬 슬롯입니다")
		return
	_cast_skill_slot(slot_index, false)


## 슬롯에 끼운 소모품을 바로 사용한다 — 가방의 같은 물약 1개를 소모한다.
func _use_slot_consumable(slot_index: int) -> bool:
	var item_id: String = GameSession.character_slot_item(slot_index)
	if item_id == "":
		return false
	var result: Dictionary = GameSession.use_slot_consumable(slot_index)
	if not bool(result.get("ok", false)):
		var err_text: String = str(result.get("error", "사용할 수 없습니다."))
		_show_action_hint(err_text)
		_append_chat("[스킬] %s" % err_text)
		_refresh_hud()
		return false
	var parts: Array = []
	if int(result.get("restored_hp", 0)) > 0:
		parts.append("HP +%d" % int(result["restored_hp"]))
	if int(result.get("restored_mp", 0)) > 0:
		parts.append("MP +%d" % int(result["restored_mp"]))
	var detail: String = (" (%s)" % " · ".join(parts)) if not parts.is_empty() else ""
	var used_name: String = str(result.get("name", GameSession.item_name(item_id)))
	_append_chat("[스킬] %d번 슬롯 — %s 사용%s" % [slot_index + 1, used_name, detail])
	_show_action_hint("%d번 슬롯 — %s 사용%s" % [slot_index + 1, used_name, detail])
	_refresh_hud()
	return true


## 사거리 안의 적을 고른다. 스킬 target 정의에 따라 전방(front) · 범위(area) 등을 판정한다.
func _find_skill_target(skill_id: String) -> TownActor:
	if _player == null:
		return null
	var def: Dictionary = GameSession.skill_def(skill_id)
	var target_kind: String = str(def.get("target", "enemy"))
	if target_kind == "area_self":
		var ring_tier: int = GameSession.character_skill_tier(skill_id)
		var radius: float = SkillDataScript.value(skill_id, ring_tier, "radius", 170.0)
		var nearby: Array = _monsters_in_radius(_player.position, radius)
		return nearby[0] if not nearby.is_empty() else null
	var attack_range: float = player_attack_range() + 8.0
	if skill_id == "meteor":
		attack_range = maxf(attack_range, 420.0)
	var melee: bool = target_kind == "enemy_front"
	var face: float = float(_player.facing)
	if face == 0.0:
		face = 1.0
	if _target_actor != null and is_instance_valid(_target_actor) and _target_actor.is_monster and _target_actor.monster_is_alive():
		var to_t: Vector2 = _target_actor.position - _player.position
		if to_t.length() <= attack_range and (not melee or to_t.x * face >= -4.0):
			return _target_actor
	var best: TownActor = null
	var best_dist: float = INF
	for m in _monsters:
		var mob := m as TownActor
		if mob == null or not mob.monster_is_alive():
			continue
		var to_m: Vector2 = mob.position - _player.position
		var d: float = to_m.length()
		if d > attack_range:
			continue
		if melee and to_m.x * face < -4.0:
			continue
		if d < best_dist:
			best_dist = d
			best = mob
	return best


func _monsters_in_radius(center: Vector2, radius: float, exclude: TownActor = null) -> Array:
	var out: Array = []
	for m in _monsters:
		var mob := m as TownActor
		if mob == null or not mob.monster_is_alive() or mob == exclude:
			continue
		if mob.position.distance_to(center) <= radius:
			out.append(mob)
	out.sort_custom(func(a, b): return a.position.distance_to(center) < b.position.distance_to(center))
	return out


## v18 크리티컬 확률 — 기본 5% + LUK×0.4% + 급소 간파(weak_point) 패시브 보너스.
func _player_crit_chance(character: Dictionary) -> float:
	var stats: Dictionary = character.get("stats", {})
	var luk: int = int(stats.get("luk", GameSession.BASE_STAT_VALUE))
	var chance: float = 0.05 + float(luk) * 0.004
	var weak_tier: int = GameSession.passive_skill_tier("weak_point", character)
	if weak_tier > 0:
		chance += SkillDataScript.value("weak_point", weak_tier, "crit_bonus_pct") / 100.0
	return clampf(chance, 0.0, 0.75)


## v18 플레이어 방어력 — 장비 방어력 + 바람의 가호(방어력 %) 버프.
func player_defense_value(character = null) -> float:
	var ch: Dictionary = GameSession.active_character() if character == null else character
	var total: float = GameSession.character_defense(ch)
	if _wind_blessing_time > 0.0:
		total *= 1.0 + _wind_blessing_def_pct / 100.0
	return snappedf(total, 0.1)


## 스킬 1회 피해 굴림 — 기존 기본 공격 공식(공격력 × 직업 계수 · ±15% · 크리티컬 ×2 · 방어 차감)을 그대로 쓴다.
func _roll_skill_damage(monster: TownActor, character: Dictionary, class_id: String, damage_mult: float) -> Dictionary:
	var power: float = GameSession.character_attack_power(character) * class_damage_scale(class_id)
	var crit_chance: float = _player_crit_chance(character)
	var is_crit: bool = _rng.randf() < crit_chance
	var species: Dictionary = SPECIES.get(monster.monster_type_id, {})
	var defense: float = float(species.get("def", 0))
	var dmg: int = maxi(1, int(round(power * damage_mult * _rng.randf_range(0.85, 1.15) - defense)))
	if is_crit:
		dmg *= 2
	return {"damage": dmg, "crit": is_crit}


## 스킬 1회 발동 — v17 호환 래퍼(배운 첫 액티브 스킬).
func _cast_skill(from_auto: bool = false) -> bool:
	for i in range(GameSession.SKILL_SLOT_COUNT):
		if not GameSession.character_slot_skill(i).is_empty():
			return _cast_skill_slot(i, from_auto)
	return false


## 자동사냥 — 쿨타임이 돌아온 액티브 스킬을 슬롯 순서대로 1개 발동한다(패시브는 상시 적용).
func _auto_cast_skills() -> bool:
	for i in range(GameSession.SKILL_SLOT_COUNT):
		var skill: Dictionary = GameSession.character_slot_skill(i)
		if skill.is_empty():
			continue
		if _cast_skill_slot(i, true):
			return true
	return false


## 슬롯(0~7)의 스킬을 발동한다 — MP(또는 MP 이터로 HP) 차감 → 개별 쿨타임 → 스킬별 효과.
## from_auto 가 true면 자동사냥 루프가 부른다(자원 부족 안내를 채팅에 쏟지 않는다).
func _cast_skill_slot(slot_index: int, from_auto: bool = false) -> bool:
	if _player == null or _player_dead or _transitioning:
		return false
	var slots: Array = GameSession.character_skill_slots()
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var entry = slots[slot_index]
	if typeof(entry) != TYPE_DICTIONARY or str((entry as Dictionary).get("id", "")) == "":
		return false
	var skill_id: String = str((entry as Dictionary)["id"])
	var tier: int = int((entry as Dictionary).get("tier", 1))
	var def: Dictionary = GameSession.skill_def(skill_id)
	if def.is_empty() or not bool(def.get("active", false)):
		return false
	var skill_label: String = str(def.get("name", skill_id))
	var cooldown_left: float = skill_cooldown_for(skill_id)
	if cooldown_left > 0.0:
		if not from_auto:
			_show_action_hint("⏳ %s 쿨타임 %.1f초" % [skill_label, cooldown_left])
		return false
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return false
	var class_id: String = str(character.get("class", "warrior"))
	var mp_cost: int = SkillDataScript.value_int(skill_id, tier, "mp_cost", 0)
	var mp_eater: bool = GameSession.character_has_passive("mp_eater")
	var resource_key: String = "MP"
	var cost_paid: int = mp_cost
	if mp_eater:
		var eater_tier: int = GameSession.passive_skill_tier("mp_eater")
		var ratio: int = SkillDataScript.value_int("mp_eater", eater_tier, "hp_cost_pct", 100)
		cost_paid = int(ceil(float(mp_cost) * float(ratio) / 100.0))
		if int(character.get("hp", 0)) <= cost_paid:
			if not from_auto:
				_show_action_hint("HP가 부족합니다 — %s (필요 HP %d · 현재 HP %d)" % [skill_label, cost_paid, int(character.get("hp", 0))])
				_append_chat("[스킬] HP가 부족합니다 — %s (필요 HP %d · 현재 HP %d)" % [skill_label, cost_paid, int(character.get("hp", 0))])
			return false
		resource_key = "HP"
	else:
		if int(character.get("mana", 0)) < mp_cost:
			if not from_auto:
				_show_action_hint("MP가 부족합니다 — %s (필요 MP %d · 현재 MP %d)" % [skill_label, mp_cost, int(character.get("mana", 0))])
				_append_chat("[스킬] MP가 부족합니다 — %s (필요 MP %d · 현재 MP %d)" % [skill_label, mp_cost, int(character.get("mana", 0))])
			return false
	var target_kind: String = str(def.get("target", "enemy"))
	var target: TownActor = null
	if target_kind == "enemy" or target_kind == "enemy_front" or target_kind == "area_target":
		target = _find_skill_target(skill_id)
		if target == null:
			if not from_auto:
				var none_text: String = "앞에 적이 없습니다" if target_kind == "enemy_front" else "사거리 안에 적이 없습니다"
				_show_action_hint("%s — %s" % [none_text, skill_label])
				_append_chat("[스킬] %s — %s" % [none_text, skill_label])
			return false
	elif target_kind == "area_self":
		if _find_skill_target(skill_id) == null:
			if not from_auto:
				_show_action_hint("주위에 적이 없습니다 — %s" % skill_label)
				_append_chat("[스킬] 주위에 적이 없습니다 — %s" % skill_label)
			return false
	# 자원 소모 + 개별 쿨타임 시작
	if mp_eater:
		character["hp"] = maxi(1, int(character.get("hp", 0)) - cost_paid)
	else:
		character["mana"] = int(character.get("mana", 0)) - mp_cost
	_skill_cooldowns[skill_id] = SkillDataScript.value(skill_id, tier, "cooldown", 0.0)
	var log_detail: String = ""
	match skill_id:
		"slash":
			var to_t: Vector2 = target.position - _player.position
			var dir: Vector2 = to_t.normalized() if to_t.length() > 0.01 else Vector2(float(_player.facing), 0.0)
			_player.set_facing_x(to_t.x)
			_player.play_attack_motion(dir, "melee")
			var roll: Dictionary = _roll_skill_damage(target, character, class_id, SkillDataScript.value(skill_id, tier, "damage_mult", 1.0))
			if _fx != null:
				var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
				var ang: float = (target.position + Vector2(0.0, -34.0) - origin).angle()
				_fx.spawn_slash(origin, ang, Color(1.0, 0.97, 0.82, 1.0), 1.35)
			_apply_monster_damage(target, int(roll["damage"]), bool(roll["crit"]), "melee")
			log_detail = "%s에게 %d 피해" % [target.actor_name, int(roll["damage"])]
		"double_shot", "ankle_shot", "stun_shot", "poison_arrow":
			var mult: float = SkillDataScript.value(skill_id, tier, "damage_mult", 1.0)
			var hits: int = SkillDataScript.value_int(skill_id, tier, "hits", 2 if skill_id == "double_shot" else 1)
			var to_t: Vector2 = target.position - _player.position
			var dir: Vector2 = to_t.normalized() if to_t.length() > 0.01 else Vector2(float(_player.facing), 0.0)
			_player.set_facing_x(to_t.x)
			_player.play_attack_motion(dir, "bow")
			var effects: Dictionary = {}
			if skill_id == "ankle_shot":
				effects = {"slow_pct": SkillDataScript.value(skill_id, tier, "slow_pct"), "slow_time": SkillDataScript.value(skill_id, tier, "slow_time")}
			elif skill_id == "stun_shot":
				effects = {"stun_time": SkillDataScript.value(skill_id, tier, "stun_time")}
			elif skill_id == "poison_arrow":
				effects = {"poison_dps": SkillDataScript.value(skill_id, tier, "poison_dps"), "poison_time": SkillDataScript.value(skill_id, tier, "poison_time")}
			var total_dmg: int = 0
			for i in range(hits):
				var arrow_roll: Dictionary = _roll_skill_damage(target, character, class_id, mult)
				total_dmg += int(arrow_roll["damage"])
				if _fx != null:
					var from_pos: Vector2 = _player.position + Vector2(0.0, -38.0) + dir * 22.0
					var target_pos: Vector2 = target.position + Vector2(0.0, -36.0) + Vector2(0.0, 3.0 * float(i))
					var payload: Dictionary = {"target": target, "damage": int(arrow_roll["damage"]), "crit": bool(arrow_roll["crit"]), "style": "bow", "kind": "arrow", "skill": true, "skill_id": skill_id, "effect": effects}
					_fx.spawn_projectile("arrow", from_pos + Vector2(-6.0 * float(i), 6.0 * float(i)), target_pos, 980.0 - 80.0 * float(i), payload)
				else:
					_apply_monster_damage(target, int(arrow_roll["damage"]), bool(arrow_roll["crit"]), "bow")
					_apply_skill_effect_to_monster(target, effects)
			if skill_id == "double_shot":
				log_detail = "%s에게 %d연발 (합 %d)" % [target.actor_name, hits, total_dmg]
			else:
				log_detail = "%s에게 %d 피해" % [target.actor_name, total_dmg]
		"fireball", "flame_bind":
			var mult: float = SkillDataScript.value(skill_id, tier, "damage_mult", 1.0)
			var to_t: Vector2 = target.position - _player.position
			var dir: Vector2 = to_t.normalized() if to_t.length() > 0.01 else Vector2(float(_player.facing), 0.0)
			_player.set_facing_x(to_t.x)
			_player.play_attack_motion(dir, "magic")
			var roll: Dictionary = _roll_skill_damage(target, character, class_id, mult)
			var effects: Dictionary = {}
			if skill_id == "flame_bind":
				effects = {"root_time": SkillDataScript.value(skill_id, tier, "root_time")}
			if _fx != null:
				var fire_from: Vector2 = _player.position + Vector2(0.0, -38.0) + dir * 22.0
				var fire_target: Vector2 = target.position + Vector2(0.0, -36.0)
				var fire_payload: Dictionary = {"target": target, "damage": int(roll["damage"]), "crit": bool(roll["crit"]), "style": "magic", "kind": "fireball", "skill": true, "skill_id": skill_id, "effect": effects}
				_fx.spawn_projectile("fireball", fire_from, fire_target, 0.0, fire_payload)
			else:
				_apply_monster_damage(target, int(roll["damage"]), bool(roll["crit"]), "magic")
				_apply_skill_effect_to_monster(target, effects)
			log_detail = "%s에게 %s (%d 피해 예정)" % [target.actor_name, skill_label, int(roll["damage"])]
		"dash":
			_player.play_attack_motion(Vector2(float(_player.facing), 0.0), "melee")
			log_detail = _perform_dash(skill_id, tier, character, class_id)
		"whirlwind":
			var radius: float = SkillDataScript.value(skill_id, tier, "radius", 170.0)
			var mult: float = SkillDataScript.value(skill_id, tier, "damage_mult", 1.0)
			var targets: Array = _monsters_in_radius(_player.position, radius)
			var total_dmg: int = 0
			_player.play_attack_motion(Vector2(float(_player.facing), 0.0), "melee")
			for mob in targets:
				var roll: Dictionary = _roll_skill_damage(mob, character, class_id, mult)
				total_dmg += int(roll["damage"])
				_apply_monster_damage(mob, int(roll["damage"]), bool(roll["crit"]), "melee")
			if _fx != null:
				var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
				for ang_i in range(4):
					_fx.spawn_slash(origin, float(ang_i) * PI * 0.5 + PI * 0.25, Color(1.0, 0.86, 0.55, 1.0), 1.5)
			log_detail = "주위 %d마리에게 피해 (합 %d)" % [targets.size(), total_dmg]
		"bloodthirst":
			var duration: float = SkillDataScript.value(skill_id, tier, "duration", 8.0)
			_bloodthirst_time = duration
			_bloodthirst_heal = SkillDataScript.value_int(skill_id, tier, "heal_per_hit", 8)
			if _fx != null:
				_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(1.0, 0.3, 0.3, 1.0))
			log_detail = "%.1f초 동안 적 타격 시 체력 +%d" % [duration, _bloodthirst_heal]
		"wind_blessing":
			var duration: float = SkillDataScript.value(skill_id, tier, "duration", 8.0)
			_wind_blessing_time = duration
			_wind_blessing_def_pct = SkillDataScript.value(skill_id, tier, "defense_pct", 30.0)
			if _fx != null:
				_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(0.6, 0.95, 0.7, 1.0))
			log_detail = "%.1f초 동안 방어력 +%d%%" % [duration, int(round(_wind_blessing_def_pct))]
		"barrier":
			var duration: float = SkillDataScript.value(skill_id, tier, "duration", 8.0)
			var shield: int = SkillDataScript.value_int(skill_id, tier, "shield_amount", 40)
			_barrier_time = duration
			_barrier_hp = shield
			if _fx != null:
				_fx.spawn_spark(_player.position + Vector2(0.0, -42.0), Color(0.5, 0.8, 1.0, 1.0))
			log_detail = "%.1f초 동안 %d 피해 보호막" % [duration, shield]
		"teleport":
			log_detail = _perform_teleport(skill_id, tier)
		"meteor":
			var radius: float = SkillDataScript.value(skill_id, tier, "radius", 200.0)
			var delay: float = SkillDataScript.value(skill_id, tier, "delay", 0.5)
			var mult: float = SkillDataScript.value(skill_id, tier, "damage_mult", 3.0)
			_pending_meteors.append({"pos": target.position.round(), "time": delay, "radius": radius, "damage_mult": mult, "skill_id": skill_id, "tier": tier, "class_id": class_id})
			if _fx != null:
				_fx.spawn_spark(target.position + Vector2(0.0, -40.0), Color(1.0, 0.55, 0.15, 1.0))
			log_detail = "%s 위치에 메테오 낙하 예고 (반경 %dpx)" % [target.actor_name, int(radius)]
		_:
			return false
	_append_chat("[스킬] %s %d단! %s (%s -%d)" % [skill_label, tier, log_detail, resource_key, cost_paid])
	_refresh_hud()
	return true


## 돌진 — 바라보는 방향으로 달려가 처음 부딪힌 적에게 피해 + 기절.
func _perform_dash(skill_id: String, tier: int, character: Dictionary, class_id: String) -> String:
	var distance: float = SkillDataScript.value(skill_id, tier, "distance", 280.0)
	var mult: float = SkillDataScript.value(skill_id, tier, "damage_mult", 1.6)
	var stun_time: float = SkillDataScript.value(skill_id, tier, "stun_time", 1.2)
	var face: float = float(_player.facing)
	if face == 0.0:
		face = 1.0
	var dir: Vector2 = Vector2(face, 0.0)
	var hit: TownActor = null
	var travelled: float = 0.0
	while travelled < distance:
		var step: float = minf(DASH_STEP, distance - travelled)
		var next: Vector2 = (_player.position + dir * step).round()
		if not is_walkable(next):
			break
		_player.position = next
		travelled += step
		var near: Array = _monsters_in_radius(_player.position, DASH_HIT_RANGE)
		if not near.is_empty():
			hit = near[0]
			break
	if _fx != null:
		_fx.spawn_spark(_player.position + Vector2(0.0, -36.0), Color(0.85, 0.9, 1.0, 1.0))
	if hit == null:
		return "앞으로 %dpx 돌진 — 적과 부딪히지 않음" % int(round(travelled))
	var roll: Dictionary = _roll_skill_damage(hit, character, class_id, mult)
	_apply_monster_damage(hit, int(roll["damage"]), bool(roll["crit"]), "melee")
	_apply_monster_effect(hit, "stun", stun_time)
	if _fx != null:
		var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
		var ang: float = (hit.position + Vector2(0.0, -34.0) - origin).angle()
		_fx.spawn_slash(origin, ang, Color(1.0, 0.9, 0.7, 1.0), 1.2)
	return "%s에게 %d 피해 · %.1f초 기절" % [hit.actor_name, int(roll["damage"]), stun_time]


## 텔레포트 — 바라보는 방향으로 짧은 거리 순간이동(걸을 수 있는 곳까지).
func _perform_teleport(skill_id: String, tier: int) -> String:
	var distance: float = SkillDataScript.value(skill_id, tier, "distance", 240.0)
	var face: float = float(_player.facing)
	if face == 0.0:
		face = 1.0
	var origin: Vector2 = _player.position
	var best: Vector2 = origin
	var travelled: float = 0.0
	while travelled < distance:
		var step: float = minf(DASH_STEP, distance - travelled)
		var next: Vector2 = (best + Vector2(face * step, 0.0)).round()
		if not is_walkable(next):
			break
		best = next
		travelled += step
	_player.position = best
	if _fx != null:
		_fx.spawn_spark(origin + Vector2(0.0, -36.0), Color(0.75, 0.7, 1.0, 1.0))
		_fx.spawn_spark(best + Vector2(0.0, -36.0), Color(0.75, 0.7, 1.0, 1.0))
	return "정면으로 %dpx 순간이동" % int(round(travelled))


## 투사체 payload 의 effect(둔화 · 기절 · 속박 · 중독)를 맞은 몬스터에게 적용한다.
func _apply_skill_effect_to_monster(mob: TownActor, effects: Dictionary) -> void:
	if mob == null or not is_instance_valid(mob) or not mob.monster_is_alive() or effects.is_empty():
		return
	if effects.has("stun_time"):
		_apply_monster_effect(mob, "stun", float(effects["stun_time"]))
	if effects.has("root_time"):
		_apply_monster_effect(mob, "root", float(effects["root_time"]))
	if effects.has("slow_time") and effects.has("slow_pct"):
		_apply_monster_effect(mob, "slow", float(effects["slow_time"]), float(effects["slow_pct"]))
	if effects.has("poison_time") and effects.has("poison_dps"):
		_apply_monster_effect(mob, "poison", float(effects["poison_time"]), float(effects["poison_dps"]))


## 몬스터 상태이상 부여 — stun(완전 기절) · root(속박) · slow(둔화) · poison(중독 지속 피해).
func _apply_monster_effect(mob: TownActor, kind: String, duration: float, power: float = 0.0) -> void:
	if mob == null or not is_instance_valid(mob):
		return
	match kind:
		"stun":
			mob.monster_stun_time = maxf(mob.monster_stun_time, duration)
			mob.set_walking(false)
		"root":
			mob.monster_root_time = maxf(mob.monster_root_time, duration)
		"slow":
			var prev_pct: float = mob.monster_slow_pct if mob.monster_slow_time > 0.0 else 0.0
			mob.monster_slow_time = maxf(mob.monster_slow_time, duration)
			mob.monster_slow_pct = maxf(prev_pct, power)
		"poison":
			mob.monster_poison_time = maxf(mob.monster_poison_time, duration)
			mob.monster_poison_dps = maxf(mob.monster_poison_dps, power)
			if mob.monster_poison_tick <= 0.0:
				mob.monster_poison_tick = POISON_TICK_INTERVAL


func _monster_speed_mult(mob: TownActor) -> float:
	return 1.0 - clampf(mob.monster_slow_pct / 100.0, 0.0, 0.9)


func _apply_poison_tick(mob: TownActor) -> void:
	if mob == null or not mob.monster_is_alive():
		return
	var dmg: int = maxi(1, int(round(mob.monster_poison_dps)))
	if _fx != null:
		_fx.spawn_spark(mob.position + Vector2(0.0, -52.0 * mob.monster_scale), Color(0.55, 0.9, 0.35, 1.0))
		_fx.spawn_damage(mob.position + Vector2(0.0, -120.0 * mob.monster_scale), dmg, false, false)
	mob.flash_hit(0.1)
	mob.monster_hp = maxi(0, mob.monster_hp - dmg)
	_append_chat("[중독] %s에게 %d 지속 피해 (남은 HP %d)" % [mob.actor_name, dmg, mob.monster_hp])
	if mob.monster_hp <= 0:
		_kill_monster(mob)


## 연속 사격 패시브 — 평타(활) 시 확률로 화살 한 발 더.
func _apply_follow_up_passive(target: TownActor, character: Dictionary, _class_id: String, from_pos: Vector2, target_pos: Vector2, power: float, defense: float) -> void:
	var tier: int = GameSession.passive_skill_tier("follow_up", character)
	if tier <= 0:
		return
	var chance: float = SkillDataScript.value("follow_up", tier, "proc_chance_pct", 25.0) / 100.0
	if _skill_rng.randf() >= chance:
		return
	var dmg_pct: float = SkillDataScript.value("follow_up", tier, "damage_pct", 55.0) / 100.0
	var is_crit: bool = _rng.randf() < _player_crit_chance(character)
	var dmg: int = maxi(1, int(round(power * dmg_pct * _rng.randf_range(0.85, 1.15) - defense)))
	if is_crit:
		dmg *= 2
	if _fx != null:
		var payload: Dictionary = {"target": target, "damage": dmg, "crit": is_crit, "style": "bow", "kind": "arrow", "skill": true, "skill_id": "follow_up"}
		_fx.spawn_projectile("arrow", from_pos + Vector2(0.0, 12.0), target_pos + Vector2(0.0, 10.0), 1080.0, payload)
	else:
		_apply_monster_damage(target, dmg, is_crit, "bow")
	if _player != null:
		_append_chat("[스킬] 연속 사격! 화살 한 발 더 (%d 피해 예정)" % dmg)


## 다중 베기 패시브 — 워리어 평타가 전방의 적 여러 마리를 동시에 벤다.
func _apply_multi_slash_passive(primary: TownActor, character: Dictionary, class_id: String, style: String, power: float) -> void:
	if style != "melee":
		return
	var tier: int = GameSession.passive_skill_tier("multi_slash", character)
	if tier <= 0:
		return
	var max_targets: int = SkillDataScript.value_int("multi_slash", tier, "max_targets", 2)
	if max_targets <= 1:
		return
	var face: float = float(_player.facing)
	if face == 0.0:
		face = 1.0
	var attack_range: float = player_attack_range() + 8.0
	var extras: Array = []
	for m in _monsters:
		var mob := m as TownActor
		if mob == null or not mob.monster_is_alive() or mob == primary:
			continue
		var to_m: Vector2 = mob.position - _player.position
		if to_m.length() > attack_range:
			continue
		if to_m.x * face < -4.0:
			continue
		extras.append(mob)
	extras.sort_custom(func(a, b): return a.position.distance_to(_player.position) < b.position.distance_to(_player.position))
	var count: int = mini(max_targets - 1, extras.size())
	for i in range(count):
		var mob: TownActor = extras[i]
		var species: Dictionary = SPECIES.get(mob.monster_type_id, {})
		var defense: float = float(species.get("def", 0))
		var extra_crit: bool = _rng.randf() < _player_crit_chance(character)
		var extra_dmg: int = maxi(1, int(round(power * _rng.randf_range(0.85, 1.15) - defense)))
		if extra_crit:
			extra_dmg *= 2
		if _fx != null:
			var origin: Vector2 = _player.position + Vector2(0.0, -36.0)
			var ang: float = (mob.position + Vector2(0.0, -34.0) - origin).angle()
			_fx.spawn_slash(origin, ang, Color(0.9, 0.95, 1.0, 1.0), 1.0)
		_apply_monster_damage(mob, extra_dmg, extra_crit, style)


## 화염의 고리 패시브 — 몸 주변을 맴도는 화염구가 일정 간격으로 반경 안의 적을 태운다.
func _update_skill_passives(delta: float) -> void:
	var tier: int = GameSession.passive_skill_tier("fire_ring")
	if tier <= 0 or _player == null or _player_dead:
		return
	_fire_ring_angle = fmod(_fire_ring_angle + delta * 4.0, TAU)
	_fire_ring_tick -= delta
	if _fire_ring_tick > 0.0:
		return
	_fire_ring_tick = maxf(0.1, SkillDataScript.value("fire_ring", tier, "tick_interval", 0.7))
	var radius: float = SkillDataScript.value("fire_ring", tier, "radius", 120.0)
	var mult: float = SkillDataScript.value("fire_ring", tier, "damage_mult", 0.8)
	var targets: Array = _monsters_in_radius(_player.position, radius)
	if targets.is_empty():
		return
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var class_id: String = str(character.get("class", "mage"))
	for mob in targets:
		var roll: Dictionary = _roll_skill_damage(mob, character, class_id, mult)
		_apply_monster_damage(mob, int(roll["damage"]), bool(roll["crit"]), "magic")
		if _fx != null:
			_fx.spawn_spark(mob.position + Vector2(0.0, -40.0), Color(1.0, 0.55, 0.2, 1.0))


func _update_pending_meteors(delta: float) -> void:
	if _pending_meteors.is_empty():
		return
	var remaining: Array = []
	for m in _pending_meteors:
		var meteor: Dictionary = m
		meteor["time"] = float(meteor.get("time", 0.0)) - delta
		if float(meteor["time"]) > 0.0:
			remaining.append(meteor)
		else:
			_explode_meteor(meteor)
	_pending_meteors = remaining


func _explode_meteor(meteor: Dictionary) -> void:
	var pos: Vector2 = meteor.get("pos", Vector2.ZERO)
	var radius: float = float(meteor.get("radius", 200.0))
	var mult: float = float(meteor.get("damage_mult", 3.0))
	var character: Dictionary = GameSession.active_character()
	if character.is_empty():
		return
	var class_id: String = str(character.get("class", "mage"))
	var targets: Array = _monsters_in_radius(pos, radius)
	var total: int = 0
	for mob in targets:
		var roll: Dictionary = _roll_skill_damage(mob, character, class_id, mult)
		total += int(roll["damage"])
		_apply_monster_damage(mob, int(roll["damage"]), bool(roll["crit"]), "magic")
	if _fx != null:
		_fx.spawn_magic_burst(pos, Color(1.0, 0.5, 0.12, 1.0))
		_fx.spawn_slash(pos + Vector2(0.0, -20.0), 0.0, Color(1.0, 0.6, 0.25, 1.0), 2.4)
	_append_chat("[스킬] 메테오 폭발! 반경 %dpx · %d마리에게 피해 (합 %d)" % [int(radius), targets.size(), total])
	_refresh_hud()


func barrier_hp() -> int:
	return _barrier_hp


func barrier_time() -> float:
	return _barrier_time


func bloodthirst_time() -> float:
	return _bloodthirst_time


func wind_blessing_time() -> float:
	return _wind_blessing_time


func pending_meteor_count() -> int:
	return _pending_meteors.size()


func set_skill_rng_seed(seed_value: int) -> void:
	_skill_rng.seed = seed_value


func _tick_buff_timers(delta: float) -> void:
	if _bloodthirst_time > 0.0:
		_bloodthirst_time = maxf(0.0, _bloodthirst_time - delta)
		if _bloodthirst_time <= 0.0:
			_bloodthirst_heal = 0
	if _wind_blessing_time > 0.0:
		_wind_blessing_time = maxf(0.0, _wind_blessing_time - delta)
		if _wind_blessing_time <= 0.0:
			_wind_blessing_def_pct = 0.0
	if _barrier_time > 0.0:
		_barrier_time = maxf(0.0, _barrier_time - delta)
		if _barrier_time <= 0.0:
			_barrier_hp = 0


func _tick_skill_cooldowns(delta: float) -> void:
	if _skill_cooldowns.is_empty():
		return
	var changed: bool = false
	for sid in _skill_cooldowns.keys():
		var remain: float = float(_skill_cooldowns[sid])
		if remain > 0.0:
			_skill_cooldowns[sid] = maxf(0.0, remain - delta)
			changed = true
	if changed:
		_refresh_skill_bar()


func _refresh_auto_hunt_button() -> void:
	if _auto_hunt_button == null:
		return
	var radius: int = 22
	if _auto_hunt_enabled:
		_auto_hunt_button.text = "🤖 자동사냥 ON"
		var on_base := Color(0.16, 0.42, 0.32, 0.96)
		var on_border := Color(0.56, 0.95, 0.68, 1.0)
		_auto_hunt_button.add_theme_stylebox_override("normal", _stylebox(on_base, on_border, 4, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_stylebox_override("hover", _stylebox(on_base.lightened(0.12), on_border.lightened(0.1), 4, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_stylebox_override("pressed", _stylebox(on_base.darkened(0.12), Color(0.8, 1.0, 0.86, 1.0), 5, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_color_override("font_color", Color(0.9, 1.0, 0.92, 1.0))
	else:
		_auto_hunt_button.text = "🤖 자동사냥"
		var base := Color(0.14, 0.19, 0.36, 0.94)
		var border := Color(0.96, 0.79, 0.34, 0.95)
		_auto_hunt_button.add_theme_stylebox_override("normal", _stylebox(base, border, 4, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.14), border.lightened(0.16), 4, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_stylebox_override("pressed", _stylebox(base.darkened(0.14), Color(1.0, 0.9, 0.56, 1.0), 5, radius, 6.0, 6.0))
		_auto_hunt_button.add_theme_color_override("font_color", C_TEXT)


func _chat_placeholder_text() -> String:
	return "전투 기록 — 자동으로 쌓입니다 (채팅 입력도 가능)"


func _build_stage_label() -> void:
	if _hud_root == null:
		return
	_stage_label = _make_label("%s — %s" % [str(_zone_cfg["name"]), str(_zone_cfg.get("short", _zone_cfg["subtitle"]))], 16, Color(0.86, 0.96, 1.0, 1.0))
	_stage_label.name = "StageLabel"
	_stage_label.anchor_left = 1.0
	_stage_label.anchor_right = 1.0
	_stage_label.anchor_top = 0.0
	_stage_label.anchor_bottom = 0.0
	_stage_label.offset_left = -420.0
	_stage_label.offset_right = -12.0
	_stage_label.offset_top = 190.0
	_stage_label.offset_bottom = 216.0
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stage_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1, 0.95))
	_stage_label.add_theme_constant_override("outline_size", 6)
	_stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_label.z_index = 190
	_hud_root.add_child(_stage_label)


func _build_codex_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("CodexTab", false)
	var page: PanelContainer = made[0]
	var body: VBoxContainer = made[1]
	parent.add_child(page)

	var title := _make_label("📖 몬스터 도감", 24, C_UI_NAVY)
	title.name = "CodexTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)

	var sub := _make_label("모든 서식지에서 처치한 몬스터가 기록됩니다. (처치 수는 저장됩니다)", 14, C_UI_TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.name = "CodexScroll"
	scroll.custom_minimum_size = Vector2(0.0, 300.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var list := VBoxContainer.new()
	list.name = "CodexList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_setup_touch_scroll(scroll)

	_codex_kill_labels.clear()
	for group in CODEX_GROUPS:
		var group_label := _make_label(str(group["title"]), 18, Color(0.20, 0.36, 0.62, 1.0))
		group_label.name = "CodexGroup_" + str(group["id"])
		list.add_child(group_label)
		for species_id in group["species"]:
			var species: Dictionary = SPECIES[species_id]
			var is_named: bool = bool(species.get("named", false))
			var card := PanelContainer.new()
			card.name = "CodexCard_" + str(species_id)
			card.add_theme_stylebox_override("panel", _stylebox(
				Color(1.0, 0.96, 0.84, 1.0) if is_named else Color(0.97, 0.98, 1.0, 1.0),
				Color(0.94, 0.72, 0.24, 1.0) if is_named else C_UI_CARD_BORDER, 2, 12, 10.0, 8.0))
			list.add_child(card)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)

			var icon_rect := TextureRect.new()
			icon_rect.name = "CodexIcon_" + str(species_id)
			icon_rect.custom_minimum_size = Vector2(64.0, 64.0)
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var sprite_path: String = "res://assets/sprites/monsters/%s.png" % str(species["sprite"])
			if ResourceLoader.exists(sprite_path):
				icon_rect.texture = load(sprite_path) as Texture2D
			row.add_child(icon_rect)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 2)
			row.add_child(info)
			var name_text: String = "%s  ·  Lv.%d  ·  %s" % [str(species["name"]), int(species["level"]), str(species["tier"])]
			var name_label := _make_label(name_text, 18, Color(0.62, 0.34, 0.02, 1.0) if is_named else C_UI_TEXT_DARK)
			info.add_child(name_label)
			var desc_label := _make_label(str(species.get("desc", "")), 14, C_UI_TEXT_DIM)
			desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(desc_label)
			var kill_label := _make_label("", 15, Color(0.58, 0.92, 0.7, 1.0))
			kill_label.name = "CodexKills_" + str(species_id)
			info.add_child(kill_label)
			_codex_kill_labels[species_id] = kill_label
	_refresh_codex_tab()
	return page


func _refresh_codex_tab() -> void:
	for species_id in _codex_kill_labels:
		var label: Label = _codex_kill_labels[species_id]
		if label == null:
			continue
		var kills: int = GameSession.codex_kill_count(str(species_id))
		if kills > 0:
			label.text = "처치 %d마리 · 도감 등록 ✓" % kills
			label.add_theme_color_override("font_color", Color(0.58, 0.92, 0.7, 1.0))
		else:
			label.text = "미발견 — 아직 처치하지 않았습니다"
			label.add_theme_color_override("font_color", C_UI_TEXT_DIM)


func _build_settings_tab(parent: VBoxContainer) -> Control:
	var made: Array = _make_menu_page("SettingsTab", false)
	var page: PanelContainer = made[0]
	var content: VBoxContainer = made[1]
	parent.add_child(page)

	var guide_title := _make_label("🗺️ 사냥터 안내 — " + str(_zone_cfg["name"]), 21, C_UI_NAVY)
	content.add_child(guide_title)

	var scroll := ScrollContainer.new()
	scroll.name = "GuideScroll"
	scroll.custom_minimum_size = Vector2(0.0, 280.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var body_lines := [
		"챕터 1~6 × 2구역, 총 12개 구역 중 현재 3개 구역 오픈 (슬라임 · 돼지 · 멧돼지 서식지)",
		"",
		"🌿 슬라임 서식지 (Lv.1~5 · 초보자 사냥터)",
		"· 슬라임 서식지 1 — 이끼 숲 입구 (기본 초록 슬라임)",
		"· 슬라임 서식지 2 — 안개 습지대 (초록 · 뿔 · 독 슬라임)",
		"· 슬라임 서식지 3 — 지하 동굴 거대 연못 (날개 슬라임 + 네임드 왕슬라임)",
		"",
		"🐖 돼지 서식지 (Lv.5~10 · 초보자 사냥터)",
		"· 돼지 서식지 1 — 초원 돼지우리 · 흙마당 (기본 분홍 돼지)",
		"· 돼지 서식지 2 — 과수원 진흙 목욕탕 · 울타리 밭 (분홍 · 점박이 돼지)",
		"· 돼지 서식지 3 — 황금 돼지 왕의 마당 (흙갑옷 돼지 + 네임드 황금 돼지)",
		"",
		"🐗 멧돼지 서식지 (Lv.10~15 · 중급 사냥터)",
		"· 멧돼지 서식지 1 — 흙먼지 벌판 · 마른 풀 (기본 멧돼지)",
		"· 멧돼지 서식지 2 — 바위 협곡 · 가시덤불 길 (멧돼지 · 엄니 멧돼지)",
		"· 멧돼지 서식지 3 — 숲속 멧돼지 소굴 · 진흙 늪 (철갑 멧돼지 + 네임드 대왕 멧돼지)",
		"",
		"🗺️ 사냥터 지도 — 마을 사냥터 포탈(또는 아래 [사냥터 지도 보기])에서 전체 12개 구역 중 입장할 곳을 고릅니다. (현재 3개 구역 오픈 · 나머지 9개 구역은 준비 중)",
		"🌀 시안색 필드 포탈을 터치하면 이웃 서식지 · 마을로 이동합니다.",
		"⚔️ [공격] — 대상이 없으면 가장 가까운 몬스터를 자동 타겟팅(빨간 링)하고, 사거리 밖이면 다가가 공격합니다.",
		"⏱️ 공격 간격 — 전사·노비스 1.2초 · 궁수 1.7초 · 법사 2.2초에 1회 (간격이 긴 직업일수록 한 방이 무겁습니다).",
		"👆 몬스터를 직접 터치해 선택하고, 대상인 몬스터를 다시 터치하면 공격합니다.",
		"🎯 [타겟] — 가까운 순서대로 몬스터를 바꿔 선택합니다.",
		"🤖 [자동사냥] — 가장 가까운 몬스터를 찾아가 자동으로 공격합니다. 조이스틱을 잡으면 잠시 멈추고 놓으면 다시 이어서 사냥합니다. HP가 25% 이하가 되면 자동으로 꺼집니다.",
		"💚 몬스터를 처치하면 EXP · 골드 · 서식지별 재료를 얻고, 레벨업하면 최대 HP는 체력(VIT) × HP 배율, 최대 MP는 마나(MP) × MP 배율을 중심값으로 ±1(25%/50%/25%)만큼 오르며 소수점까지 누적 · HP/MP가 완전 회복됩니다.",
		"⚖️ 레벨업 배율 — 최대 HP: 전사·노비스 1.3× · 궁수 1.0× · 법사 0.7× / 최대 MP: 전사·노비스 0.7× · 궁수 1.0× · 법사 1.3× (예: 스탯 7 → 전사 HP 8.1/9.1/10.1 · 궁수 6/7/8 · 법사 HP 3.9/4.9/5.9 · 법사 MP 8.1/9.1/10.1). 스탯 · 공격력은 오르지 않고 장비로 성장합니다.",
		"☠️ HP가 0이 되면 기절해 마을로 귀환합니다. (HP 50%로 회복)",
		"",
		"현재 구역: %s (%s)" % [str(_zone_cfg["name"]), str(_zone_cfg["subtitle"])],
	]
	_guide_body_label = _make_label("\n".join(body_lines), 17, C_UI_TEXT_DARK)
	_guide_body_label.name = "GuideBody"
	_guide_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_body_label.add_theme_constant_override("line_spacing", 5)
	scroll.add_child(_guide_body_label)
	_setup_touch_scroll(scroll)

	_logout_note_label = _make_label("게스트 모드 — 이 플레이는 저장되지 않습니다.", 15, C_UI_TEXT_DIM)
	_logout_note_label.name = "LogoutNoteLabel"
	content.add_child(_logout_note_label)

	var map_button := _make_dark_button("FieldMapOpenButton", "🗺️ 사냥터 지도 보기", 21, Vector2(0.0, 54.0))
	map_button.pressed.connect(open_field_map)
	_enable_touch_fallback(map_button, open_field_map)
	content.add_child(map_button)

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


# ---------------------------------------------------------------------------
# ⚒ 사냥터 제작상인 (30제 · 40제 장비 제작) — FieldCrafterModal
# ---------------------------------------------------------------------------
## [대화] 버튼 — 제작상인을 대상으로 잡고 사거리 안이면 바로 대화, 밖이면 자동으로 다가간다.
func _on_talk_pressed() -> void:
	if _is_modal_open() or _player == null or _player_dead or _transitioning:
		return
	if _field_crafter_actor == null or not is_instance_valid(_field_crafter_actor):
		_show_action_hint("이 구역에는 제작상인이 없습니다")
		return
	_set_target(_field_crafter_actor)
	if _is_in_interact_range(_field_crafter_actor):
		_interact_with_target(_field_crafter_actor)
	else:
		_start_auto_approach(_field_crafter_actor)
		_show_action_hint("%s에게 다가갑니다" % _field_crafter_actor.nameplate_text())


## 제작상인 상호작용 — 타운의 NPC 대화 대신 FieldCrafterModal 을 연다.
func _interact_with_target(actor: TownActor) -> void:
	if actor != null and is_instance_valid(actor) and actor.is_npc and actor.npc_kind == "field_crafter":
		if _player == null:
			return
		if not _is_in_interact_range(actor):
			_show_action_hint("조금 더 가까이 가세요")
			return
		_cancel_auto_approach()
		_hide_action_hint()
		open_field_crafter_modal(str(actor.get_meta("crafter_tier", _crafter_tier)))
		return
	super._interact_with_target(actor)


func _close_all_modals() -> void:
	if _field_crafter_modal != null:
		_field_crafter_modal.visible = false
	super._close_all_modals()


func _build_field_crafter_modal() -> void:
	var built: Dictionary = _create_overlay("FieldCrafterModal", C_DARK_BG, C_DARK_BORDER, 660.0)
	_field_crafter_modal = built["overlay"]
	var content: VBoxContainer = built["content"]
	var header: Dictionary = _make_header_row(content, "⚒ 사냥터 제작상인", C_GOLD, "FieldCrafterCloseButton")
	var close_button: Button = header["close"]
	close_button.pressed.connect(_close_all_modals)
	_enable_touch_fallback(close_button, _close_all_modals)

	_field_crafter_body = _make_label("", 17, C_TEXT)
	_field_crafter_body.name = "FieldCrafterBody"
	_field_crafter_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_field_crafter_body.add_theme_constant_override("line_spacing", 4)
	content.add_child(_field_crafter_body)

	var scroll := ScrollContainer.new()
	scroll.name = "FieldCrafterScroll"
	scroll.custom_minimum_size = Vector2(0.0, 300.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)
	_field_crafter_scroll = scroll

	_field_crafter_list = VBoxContainer.new()
	_field_crafter_list.name = "FieldCrafterList"
	_field_crafter_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field_crafter_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_field_crafter_list)
	_setup_touch_scroll(scroll)

	_field_crafter_status = _make_label("", 17, Color(0.58, 0.92, 0.7, 1.0))
	_field_crafter_status.name = "FieldCrafterStatus"
	_field_crafter_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_field_crafter_status)

	var footer_close := _make_dark_button("FieldCrafterFooterCloseButton", "닫기", 22, Vector2(200.0, 56.0))
	footer_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer_close.pressed.connect(_close_all_modals)
	_enable_touch_fallback(footer_close, _close_all_modals)
	content.add_child(footer_close)


func field_crafter_modal() -> Control:
	return _field_crafter_modal


func field_crafter_body_text() -> String:
	return _field_crafter_body.text if _field_crafter_body != null else ""


func field_crafter_status_text() -> String:
	return _field_crafter_status.text if _field_crafter_status != null else ""


func field_crafter_recipe_button(recipe_id: String) -> Button:
	return _field_crafter_buttons.get(recipe_id, null)


## 사냥터 제작상인 모달 열기 — tier("field_30" / "field_40")의 레시피만 보여 준다.
func open_field_crafter_modal(tier: String = "") -> void:
	if _field_crafter_modal == null:
		return
	if tier != "field_30" and tier != "field_40":
		tier = _crafter_tier if _crafter_tier != "" else "field_30"
	_field_crafter_tier = tier
	if _field_crafter_status != null:
		_field_crafter_status.text = ""
	_refresh_field_crafter_list()
	_show_overlay(_field_crafter_modal)


func _refresh_field_crafter_list() -> void:
	if _field_crafter_list == null:
		return
	_clear_container(_field_crafter_list)
	_field_crafter_buttons.clear()
	var tier: String = _field_crafter_tier
	var level_label: String = str(FIELD_CRAFTER_LEVEL_LABELS.get(tier, "Lv.30"))
	var tier_title: String = str(FIELD_CRAFTER_TITLES.get(tier, "제작상인"))
	if _field_crafter_body != null:
		_field_crafter_body.text = "%s — 사냥터에서 얻은 재료와 골드로 %s 장비(무기 · 보조 · 투구 · 갑옷 · 장갑 · 신발)를 만듭니다!\n· %s 장비는 이 사냥터 제작상인에게서만 제작할 수 있습니다.\n· Lv.48 장비는 11~12구역(천공 신전 · 최종 결전장) 보스 전용 드랍입니다." % [tier_title, level_label, level_label]
	var character: Dictionary = GameSession.active_character()
	var class_id: String = str(character.get("class", "warrior"))
	var class_label_text: String = GameSession.class_label(class_id)
	var gold_now: int = int(character.get("gold", 0))
	var recipes: Array = GameSession.craft_recipes_for_tier(tier, class_id)
	if recipes.is_empty():
		var none_label := _make_label("%s 제작 레시피가 없습니다." % level_label, 16, C_TEXT_DIM)
		_field_crafter_list.add_child(none_label)
		return
	var section := _make_label("── %s (%s 전용) ──" % [level_label, class_label_text], 15, Color(0.98, 0.82, 0.45, 1.0))
	_field_crafter_list.add_child(section)
	for recipe in recipes:
		var recipe_id: String = str(recipe.get("id", ""))
		var result_id: String = str(recipe.get("result", ""))
		var mat_parts: Array = []
		for mat in GameSession.craft_material_status(recipe_id):
			var mark: String = "✓" if bool(mat["ok"]) else "✗"
			mat_parts.append("%s %s %d/%d" % [mark, str(mat["name"]), int(mat["have"]), int(mat["need"])])
		var gold_cost: int = int(recipe.get("gold", 0))
		var gold_ok: bool = gold_now >= gold_cost
		var label: String = "⚒ %s  —  %s  ·  %s G %s" % [GameSession.item_name(result_id), " · ".join(mat_parts), _format_gold(gold_cost), "✓" if gold_ok else "✗"]
		var button := _make_dark_button("FieldCraftRecipeButton_" + recipe_id, label, 15, Vector2(0.0, 52.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var can_make: bool = GameSession.can_craft(recipe_id, tier)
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
		button.pressed.connect(_on_field_craft_recipe_pressed.bind(recipe_id))
		_enable_touch_fallback(button, _on_field_craft_recipe_pressed.bind(recipe_id))
		_field_crafter_list.add_child(button)
		_field_crafter_buttons[recipe_id] = button
	if _field_crafter_modal != null:
		_apply_touch_scrolls(_field_crafter_modal)


func _on_field_craft_recipe_pressed(recipe_id: String) -> void:
	var result: Dictionary = GameSession.craft_item(recipe_id, _field_crafter_tier)
	if not bool(result.get("ok", false)):
		_field_crafter_status.text = str(result.get("error", "제작할 수 없습니다."))
		_field_crafter_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.55, 1.0))
	else:
		var made_name: String = str(result.get("name", ""))
		_append_chat("[제작상인] %s 제작 완성! (재료 소모 · %s G)" % [made_name, _format_gold(int(result.get("gold", 0)))])
		_field_crafter_status.text = "⚒ 제작 완성! %s" % made_name
		_field_crafter_status.add_theme_color_override("font_color", Color(0.58, 0.92, 0.7, 1.0))
		_refresh_hud()
	var keep_status: String = _field_crafter_status.text
	var keep_color: Color = _field_crafter_status.get_theme_color("font_color")
	_refresh_field_crafter_list()
	_field_crafter_status.text = keep_status
	_field_crafter_status.add_theme_color_override("font_color", keep_color)


# ---------------------------------------------------------------------------
# 씬 페이드 인
# ---------------------------------------------------------------------------
func _fade_in() -> void:
	if _hud_root == null:
		return
	var rect: ColorRect = _ensure_fade_rect()
	rect.visible = true
	rect.modulate = Color(1, 1, 1, 1)
	var tween := create_tween()
	tween.tween_property(rect, "modulate", Color(1, 1, 1, 0), FADE_DURATION)
	tween.tween_callback(func(): rect.visible = false)
