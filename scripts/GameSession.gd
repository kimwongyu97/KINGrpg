extends Node

const CloudSaveScript := preload("res://scripts/CloudSave.gd")

## KINGrpg 세션 상태 (자동 로드).
## 타이틀에서 고른 로그인 모드와 계정당 3칸 캐릭터 슬롯을 보관한다.
## 게스트 모드는 데이터를 저장하지 않으므로 앱이 종료되면 모두 초기화된다.

signal cloud_login_finished(result: Dictionary)
signal cloud_status_changed(status: String)
signal pk_status_changed(status: String)

const MODE_GUEST := "guest"
const MODE_CLOUD := "cloud"
const MODE_GOOGLE := "cloud"  # 이전 이름 호환용

const STATUS_GUEST := "guest"
const STATUS_IDLE := "idle"
const STATUS_SAVING := "saving"
const STATUS_SAVED := "saved"
const STATUS_ERROR := "error"
const STATUS_OFFLINE := "offline"
const ACCOUNT_MIN_LENGTH := 2
const ACCOUNT_MAX_LENGTH := 20
const PASSWORD_MIN_LENGTH := 4
const SLOT_COUNT := 3
const STAT_BONUS_POINTS := 10
const NICKNAME_MAX_LENGTH := 10
const GENDER_MALE := "male"
const GENDER_FEMALE := "female"
const GENDERS := [GENDER_MALE, GENDER_FEMALE]

const GENDER_INFO := {
	"male": {"label": "남", "name": "남성"},
	"female": {"label": "여", "name": "여성"},
}

const DEFAULT_HAIR_COLOR := "black"
const HAIR_STYLE_ORDER_MALE := ["short_cut", "buzz", "super_perm", "part"]
const HAIR_STYLE_ORDER_FEMALE := ["bob", "straight", "ponytail", "wave"]
const HAIR_STYLES := {
	"short_cut": {"label": "댄디 숏컷", "gender": "male"},
	"buzz": {"label": "버즈 컷", "gender": "male"},
	"super_perm": {"label": "볼륨 펌", "gender": "male"},
	"part": {"label": "애즈 펌", "gender": "male"},
	"bob": {"label": "보브 컷", "gender": "female"},
	"straight": {"label": "실키 롱", "gender": "female"},
	"ponytail": {"label": "하이 포니테일", "gender": "female"},
	"wave": {"label": "글램 웨이브", "gender": "female"},
}

const HAIR_COLOR_ORDER := ["black", "white", "brown"]
const HAIR_COLORS := {
	"black": {"label": "검은색", "color": Color(0.141176, 0.141176, 0.172549, 1), "dark_text": false, "button": "HairBlackButton"},
	"white": {"label": "흰색", "color": Color(0.94902, 0.956863, 0.972549, 1), "dark_text": true, "button": "HairWhiteButton"},
	"brown": {"label": "갈색", "color": Color(0.486275, 0.290196, 0.156863, 1), "dark_text": false, "button": "HairBrownButton"},
}

const CLASS_INFO := {
	"warrior": {"name": "워리어", "weapon": "검", "button": "WarriorButton"},
	"ranger": {"name": "레인저", "weapon": "활", "button": "RangerButton"},
	"mage": {"name": "메이지", "weapon": "지팡이", "button": "MageButton"},
}

const STAT_ORDER := ["str", "vit", "int", "dex", "mp", "luk"]

const STAT_INFO := {
	"str": {"label": "힘", "short": "STR", "node": "Str"},
	"vit": {"label": "체력", "short": "VIT", "node": "Vit"},
	"int": {"label": "지능", "short": "INT", "node": "Int"},
	"dex": {"label": "민첩", "short": "DEX", "node": "Dex"},
	"mp": {"label": "마나", "short": "MP", "node": "Mp"},
	"luk": {"label": "행운", "short": "LUK", "node": "Luk"},
}

## 6대 스탯 기본값 — 힘·체력·지능·민첩·마나·행운 모두 7에서 시작한다 (직업별 차등 없음).
## 여기에 초기 보너스 10pt를 직접 분배한다.
const BASE_STAT_VALUE := 7
const BASE_STATS := {
	"warrior": {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7},
	"ranger": {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7},
	"mage": {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7},
}

## ---------------------------------------------------------------------------
## 마을 광장 · 인벤토리(9칸 장비) · 1:1 거래
## ---------------------------------------------------------------------------
const EQUIP_SLOTS := ["weapon", "offhand", "hat", "top", "bottom", "glove", "shoes", "belt", "cape"]
const EQUIP_SLOT_LABELS := {
	"weapon": "무기",
	"offhand": "보조",
	"hat": "모자",
	"top": "상의",
	"bottom": "하의",
	"glove": "장갑",
	"shoes": "신발",
	"belt": "벨트",
	"cape": "망토",
}

## 아이템 종류(부위) 라벨 — 아이템 정보 패널 표시용.
const ITEM_SLOT_LABELS := {
	"consumable": "소모품",
	"weapon": "무기",
	"offhand": "보조 장비",
	"hat": "모자",
	"top": "상의",
	"bottom": "하의",
	"glove": "장갑",
	"shoes": "신발",
	"belt": "벨트",
	"cape": "망토",
	"misc": "기타",
}

## 가방 칸 수 — 기본 32칸(8×4), 캐시 상점 확장으로 최대 64칸까지 늘릴 수 있다.
const DEFAULT_BAG_CAPACITY := 32
const MAX_BAG_CAPACITY := 64
const BAG_EXPANSION_STEP := 8
const BAG_EXPANSION_NOTICE := "가방 확장(+8칸)은 캐시 상점 연동 후 사용할 수 있습니다. (최대 64칸)" 

const STARTER_WEAPON := {
	"warrior": "starter_sword",
	"ranger": "starter_bow",
	"mage": "starter_staff",
}

const ITEM_INFO := {
	"potion_hp": {"name": "체력 물약", "slot": "consumable", "stackable": true, "tier": "일반", "desc": "HP 50 회복", "effect": {"hp": 50}, "flavor": "붉게 빚어낸 체력 회복 물약. 한 병 마시면 상처가 아물고 기력이 돌아온다.", "price": 80, "color": Color(0.86, 0.27, 0.3, 1)},
	"potion_mp": {"name": "마력 물약", "slot": "consumable", "stackable": true, "tier": "일반", "desc": "MP 30 회복", "effect": {"mp": 30}, "flavor": "푸른빛이 감도는 마력 회복 물약. 마나를 채워 마법을 이어 쓸 수 있게 한다.", "price": 100, "color": Color(0.27, 0.5, 0.9, 1)},
	"starter_sword": {"name": "견습생의 검", "slot": "weapon", "class": "warrior", "tier": "일반", "desc": "공격 +4", "flavor": "견습 모험가에게 지급되는 기본 검. 가볍고 단단해 손에 잘 맞는다.", "price": 350, "color": Color(0.8, 0.82, 0.88, 1)},
	"starter_bow": {"name": "견습생의 활", "slot": "weapon", "class": "ranger", "tier": "일반", "desc": "공격 +3", "flavor": "유연한 나무로 만든 기본 활. 초보 궁수의 첫 사냥을 돕는다.", "price": 350, "color": Color(0.62, 0.45, 0.26, 1)},
	"starter_staff": {"name": "견습생의 지팡이", "slot": "weapon", "class": "mage", "tier": "일반", "desc": "마공 +4", "flavor": "작은 수정구가 달린 기본 지팡이. 마나의 흐름을 느낄 수 있다.", "price": 350, "color": Color(0.72, 0.45, 0.85, 1)},
	"iron_glove": {"name": "무쇠 장갑", "slot": "glove", "tier": "일반", "desc": "방어 +2", "flavor": "두꺼운 무쇠를 두른 장갑. 주먹을 감싸 단단하게 지켜 준다.", "price": 220, "color": Color(0.62, 0.65, 0.7, 1)},
	"cloth_hat": {"name": "천 모자", "slot": "hat", "tier": "일반", "desc": "방어 +1", "flavor": "부드러운 천으로 만든 모자. 가볍지만 챙이 넓어 볕을 가려 준다.", "price": 250, "color": Color(0.85, 0.75, 0.5, 1)},
	"cloth_top": {"name": "수련생 상의", "slot": "top", "tier": "일반", "desc": "방어 +2", "flavor": "수련생들에게 나눠 주는 소박한 상의. 움직이기 편하다.", "price": 180, "color": Color(0.82, 0.84, 0.9, 1)},
	"leather_shoes": {"name": "가죽 신발", "slot": "shoes", "tier": "일반", "desc": "방어 +1", "flavor": "길쭉한 가죽 신발. 광장을 걸어 다니기 좋다.", "price": 120, "color": Color(0.5, 0.34, 0.2, 1)},
	"leather_belt": {"name": "가죽 벨트", "slot": "belt", "tier": "일반", "desc": "방어 +1", "flavor": "허리에 두르는 가죽 벨트. 금속 버클이 포인트다.", "price": 150, "color": Color(0.55, 0.36, 0.2, 1)},
	"traveler_cape": {"name": "초보 망토", "slot": "cape", "tier": "일반", "desc": "방어 +1", "flavor": "여행을 떠나는 초보 모험가의 푸른 망토.", "price": 200, "color": Color(0.3, 0.42, 0.7, 1)},
	"oak_shield": {"name": "참나무 방패", "slot": "offhand", "class": "warrior", "tier": "일반", "desc": "방어 +3", "flavor": "두툼한 참나무판을 엮은 방패. 묵직하지만 믿음직스럽다.", "price": 300, "color": Color(0.6, 0.45, 0.25, 1)},
	"leather_quiver": {"name": "가죽 화살통", "slot": "offhand", "class": "ranger", "tier": "일반", "desc": "명중 +2", "flavor": "화살을 꽂아 두는 가죽 화살통. 등에 메고 다닌다.", "price": 300, "color": Color(0.55, 0.38, 0.22, 1)},
	"apprentice_orb": {"name": "견습 보주", "slot": "offhand", "class": "mage", "tier": "일반", "desc": "마공 +2", "flavor": "푸른빛이 맴도는 견습 보주. 손끝에서 마력을 모아 준다.", "price": 300, "color": Color(0.45, 0.7, 0.92, 1)},
	"steel_sword": {"name": "+3 강철 검", "slot": "weapon", "class": "warrior", "tier": "일반", "desc": "공격 +22", "flavor": "대장장이가 벼려 낸 강철 검. 날카로운 푸른빛이 흐른다.", "price": 4200, "color": Color(0.78, 0.85, 0.95, 1)},
	"sharp_boots": {"name": "+5 민첩의 장화", "slot": "shoes", "tier": "일반", "desc": "방어 +9 · 민첩 +3", "flavor": "가벼운 초록 장화. 발놀림이 빨라져 민첩함이 오른다.", "price": 3800, "color": Color(0.42, 0.55, 0.35, 1)},
	# --- 슬라임 서식지 드랍 재료 ---
	"slime_gel": {"name": "슬라임 젤리", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 초록 슬라임에게서 얻는 말랑한 젤리", "flavor": "탱글탱글한 초록빛 젤리. 손에 쥐면 아직도 미끌거린다.", "price": 18, "color": Color(0.55, 0.86, 0.4, 1)},
	"blue_gel": {"name": "푸른 슬라임 젤리", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 뿔 슬라임에게서 얻는 단단한 젤리", "flavor": "푸른빛이 도는 쫄깃한 젤리. 뿔 슬라임의 기운이 엉겨 있다.", "price": 45, "color": Color(0.36, 0.66, 0.95, 1)},
	"poison_gel": {"name": "독 젤리", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 독 슬라임에게서 얻는 보랏빛 젤리", "flavor": "독기가 서린 보랏빛 젤리. 맨손으로 만지면 따끔하다.", "price": 70, "color": Color(0.66, 0.42, 0.9, 1)},
	"dark_gel": {"name": "심연 젤리", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 날개 슬라임에게서 얻는 짙은 젤리", "flavor": "빛을 머금은 듯 짙푸른 젤리. 차가운 기운이 손끝을 간질인다.", "price": 180, "color": Color(0.36, 0.3, 0.72, 1)},
	"slime_crown": {"name": "왕슬라임의 왕관 조각", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 왕슬라임이 떨어뜨린 황금 왕관 조각", "flavor": "왕슬라임이 쓰고 있던 황금 왕관의 파편. 네임드의 위엄이 깃들어 있다.", "price": 600, "color": Color(0.96, 0.8, 0.3, 1)},
	# --- 돼지 서식지 드랍 재료 ---
	"pig_fur": {"name": "부드러운 털", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 분홍 돼지에게서 얻는 보송보송한 털", "flavor": "분홍 돼지의 볼에서 뽑아 온 보송보송한 털. 햇볕 냄새가 난다.", "price": 60, "color": Color(0.96, 0.68, 0.72, 1)},
	"pig_spotted_hide": {"name": "점박이 털가죽", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 점박이 돼지에게서 얻는 도톰한 털가죽", "flavor": "말랑한 점박이 무늬가 찍힌 털가죽. 두툼해서 잘 찢어지지 않는다.", "price": 150, "color": Color(0.8, 0.54, 0.36, 1)},
	"pig_mud_plate": {"name": "흙갑옷 조각", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 흙갑옷 돼지의 단단한 흙판", "flavor": "말라붙은 흙과 자갈이 한데 뭉친 갑옷 조각. 묵직하다.", "price": 320, "color": Color(0.58, 0.41, 0.25, 1)},
	"golden_piggy": {"name": "황금 저금통 조각", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 황금 돼지가 떨어뜨린 황금 조각", "flavor": "황금 돼지의 저금통이 깨지며 나온 반짝이는 조각. 네임드의 위엄이 깃들어 있다.", "price": 1200, "color": Color(0.98, 0.82, 0.3, 1)},
	# --- 멧돼지 서식지 드랍 재료 ---
	"boar_bristle": {"name": "단단한 멧돼지 털", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 멧돼지에게서 얻는 거친 털", "flavor": "정수리에 돋은 뻣뻣한 털. 손으로 쓸면 따갑다.", "price": 110, "color": Color(0.48, 0.32, 0.2, 1)},
	"boar_tusk": {"name": "멧돼지 엄니", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 엄니 멧돼지에게서 얻는 날카로운 엄니", "flavor": "크게 휘어 오른 단단한 엄니. 뿌리에서 뾰족한 빛이 돈다.", "price": 260, "color": Color(0.92, 0.88, 0.76, 1)},
	"boar_red_mane": {"name": "붉은 갈기", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 철갑 멧돼지에게서 얻는 붉은 갈기", "flavor": "불길처럼 붉게 타오르는 등 갈기. 만지면 뜨끔하다.", "price": 520, "color": Color(0.78, 0.2, 0.16, 1)},
	"king_boar_tusk": {"name": "대왕의 엄니", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 대왕 멧돼지가 떨어뜨린 황금 엄니", "flavor": "대왕 멧돼지의 황금빛 엄니. 서식지 전체에 울려 퍼지던 위엄이 담겨 있다.", "price": 1800, "color": Color(0.98, 0.8, 0.28, 1)},
}

## ---------------------------------------------------------------------------
## 성장 · 전투 · 도감 (슬라임 서식지 사냥)
## ---------------------------------------------------------------------------
## 레벨업에 필요한 경험치 — 〈아이모〉(TWOM) 2배속 페이싱 곡선 (엄격 증가).
## Lv.1→2 120 · Lv.2→3 200 · ... · Lv.11→12 3,200 · Lv.19→20 20,000 · Lv.27→28 75,000.
## 각 구간의 목표 처치 수(기준 몹):
##   Lv.1→2 초록 슬라임 6마리 · Lv.2→5 초록/뿔 슬라임 8~15마리 · Lv.5→11 슬라임 20~34마리
##   Lv.12→19 돼지 40~59마리 · Lv.20→27 멧돼지 69~110마리
## Lv.28 이상(미공개 구역)은 Lv.27 값에서 매 레벨 ×1.1 로 이어서 오른다.
const EXP_CURVE := [
	120, 200, 250, 320, 1000, 1350, 1500, 1900, 2300, 2800, 3200,
	5100, 7000, 8000, 9000, 10000, 13500, 15000, 20000,
	30000, 34000, 39000, 43000, 47000, 58000, 65000, 75000,
]
const EXP_CURVE_TAIL_GROWTH := 1.1
const MAX_LEVEL := 50
## 직업별 주 공격 스탯 — 워리어 힘 · 레인저 민첩 · 메이지 지능.
const CLASS_ATTACK_STAT := {"warrior": "str", "ranger": "dex", "mage": "int"}
## 레벨업 최대 HP 성장 배율 — (체력 VIT 스탯 × 배율)을 중심값으로 ±1을 25%/50%/25% 확률로 굴린다.
## 전사·노비스 1.3× (스탯 7 → 8.1 / 9.1 / 10.1) · 궁수 1.0× (6 / 7 / 8) · 법사 0.7× (3.9 / 4.9 / 5.9).
const CLASS_HP_GROWTH_MULT := {"warrior": 1.3, "novice": 1.3, "ranger": 1.0, "mage": 0.7}
## 레벨업 최대 MP 성장 배율 — HP와 반대. (마나 MP 스탯 × 배율)을 중심값으로 ±1 (25%/50%/25%).
## 전사·노비스 0.7× (스탯 7 → 3.9 / 4.9 / 5.9) · 궁수 1.0× (6 / 7 / 8) · 법사 1.3× (8.1 / 9.1 / 10.1).
const CLASS_MP_GROWTH_MULT := {"warrior": 0.7, "novice": 0.7, "ranger": 1.0, "mage": 1.3}
## 사냥터 진행 상태 — 현재 서식지 번호(1~9)와 직전 구역(0 = 마을).
## 1~3 슬라임 · 4~6 돼지 · 7~9 멧돼지 서식지.
## 씬 전환 사이 유지되며 저장 데이터(캐릭터)와 별개로 세션에만 남는다.
var hunting_zone: int = 1
var hunting_prev_zone: int = 0

## ---------------------------------------------------------------------------
## 사냥터 PK · 빨강/갈색 닉네임 페널티
## ---------------------------------------------------------------------------
## PK 피해 = 원시 공격력(raw_damage)의 10%. 몬스터 방어력은 빼지 않는다 — 10 피해면 사람에게 1, 20 → 2, 50 → 5.
## 상대 방어력(target_defense)도 같은 10% 비율로만 빼고, 반올림 후에도 최소 1 피해를 보장한다.
const PK_DAMAGE_RATIO := 0.10
## 상대 캐릭터를 한 번이라도 쓰러뜨리면( PK 킬 ) → 빨간 닉네임(카오) 1시간 · 몬스터 사냥 EXP -30% (×0.70)
## 빨간 닉네임 상태로 몬스터·사람에게 죽으면 → 갈색 닉네임, 죽은 시점부터 1시간 · 몬스터 사냥 EXP -50% (×0.50)
const PK_STATUS_NORMAL := "normal"
const PK_STATUS_RED := "red"
const PK_STATUS_BROWN := "brown"
const PK_STATUSES := [PK_STATUS_NORMAL, PK_STATUS_RED, PK_STATUS_BROWN]
const PK_PENALTY_DURATION := 3600
const PK_RED_EXP_MULT := 0.70
const PK_BROWN_EXP_MULT := 0.50
const PK_RED_EXP_PERCENT := 30
const PK_BROWN_EXP_PERCENT := 50
## 닉네임 색 — normal 은 평소 아이보리, red 는 선명한 빨강, brown 은 갈색.
const PK_NAMEPLATE_COLOR_NORMAL := Color(0.98, 1.0, 0.86, 1.0)
const PK_NAMEPLATE_COLOR_RED := Color(1.0, 0.24, 0.24, 1.0)
const PK_NAMEPLATE_COLOR_BROWN := Color(0.65, 0.42, 0.22, 1.0)
## 테스트 · 결정적 검증용 현재 시각 고정값(유닉스 초). 음수면 실제 시스템 시각을 쓴다.
var pk_now_override: float = -1.0

## 사냥터 전체 지도(구역 선택) 데이터 — 마을 사냥터 포탈 → 사냥터 지도 → 구역 선택.
## 총 12개 구역(챕터 1~6 × 각 2개 구역)을 테이블로 관리한다.
## 새 구역을 열려면 여기에 항목을 추가하고 status 를 "open" · zone 을 서식지 번호로 지정하면 된다.
## (지금 구현된 구역: 슬라임 서식지(1~3) · 돼지 서식지(4~6) · 멧돼지 서식지(7~9))
## 나머지 9개 구역은 잠금(준비 중)·탭하면 "준비 중" 안내만 나타난다.
const FIELD_CHAPTER_COUNT := 6
const FIELD_REGION_COUNT := 12
const FIELD_REGIONS := [
	{
		"id": "slime", "chapter": 1, "icon": "🌿", "name": "슬라임 서식지", "tier": "초보자 사냥터",
		"level_range": "Lv.1~11", "status": "open", "zone": 1,
		"desc": "이끼 숲 입구 → 안개 습지대 → 지하 동굴 거대 연못",
		"maps": ["슬라임 서식지 1", "슬라임 서식지 2", "슬라임 서식지 3"],
	},
	{
		"id": "pig", "chapter": 1, "icon": "🐖", "name": "돼지 서식지", "tier": "초보자 사냥터",
		"level_range": "Lv.12~19", "status": "open", "zone": 4,
		"desc": "초원 돼지우리 → 과수원 진흙 목욕탕 → 황금 돼지 왕의 마당",
		"maps": ["돼지 서식지 1", "돼지 서식지 2", "돼지 서식지 3"],
	},
	{
		"id": "boar", "chapter": 2, "icon": "🐗", "name": "멧돼지 서식지", "tier": "중급 사냥터",
		"level_range": "Lv.20~27", "status": "open", "zone": 7,
		"desc": "흙먼지 벌판 → 바위 협곡 가시덤불 길 → 숲속 멧돼지 소굴",
		"maps": ["멧돼지 서식지 1", "멧돼지 서식지 2", "멧돼지 서식지 3"],
	},
	{
		"id": "skeleton", "chapter": 2, "icon": "💀", "name": "해골 서식지", "tier": "중급 사냥터",
		"level_range": "Lv.28~35", "status": "locked", "zone": 0,
		"desc": "폐허가 된 지하 납골당의 해골 무리 — 준비 중", "maps": [],
	},
	{
		"id": "lizard", "chapter": 3, "icon": "🦎", "name": "도마뱀 서식지", "tier": "상급 사냥터",
		"level_range": "Lv.36~42", "status": "locked", "zone": 0,
		"desc": "뜨거운 사막 협곡의 도마뱀 소굴 — 준비 중", "maps": [],
	},
	{"id": "unknown_6", "chapter": 3, "icon": "❔", "name": "??? 서식지", "tier": "챕터 3 구역", "level_range": "Lv.43~50", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_7", "chapter": 4, "icon": "❔", "name": "??? 서식지", "tier": "챕터 4 구역", "level_range": "Lv.43~50", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_8", "chapter": 4, "icon": "❔", "name": "??? 서식지", "tier": "챕터 4 구역", "level_range": "Lv.43~50", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_9", "chapter": 5, "icon": "❔", "name": "??? 서식지", "tier": "챕터 5 구역", "level_range": "초월 구간", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_10", "chapter": 5, "icon": "❔", "name": "??? 서식지", "tier": "챕터 5 구역", "level_range": "초월 구간", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_11", "chapter": 6, "icon": "❔", "name": "??? 서식지", "tier": "챕터 6 구역", "level_range": "최종 구역", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
	{"id": "unknown_12", "chapter": 6, "icon": "❔", "name": "??? 서식지", "tier": "챕터 6 구역", "level_range": "최종 구역", "status": "locked", "zone": 0, "desc": "아직 알려지지 않은 서식지 — 준비 중", "maps": []},
]


func field_region(region_id: String) -> Dictionary:
	for region in FIELD_REGIONS:
		if str(region.get("id", "")) == region_id:
			return region
	return {}


func is_field_region_open(region_id: String) -> bool:
	return str(field_region(region_id).get("status", "")) == "open"


func field_regions_in_chapter(chapter_number: int) -> Array:
	var out: Array = []
	for region in FIELD_REGIONS:
		if int(region.get("chapter", 0)) == chapter_number:
			out.append(region)
	return out

var login_mode: String = MODE_GUEST
var characters: Array = [{}, {}, {}]
var active_slot: int = -1
var trade_partners: Dictionary = {}
var _next_uid: int = 1

var cloud: Node = null
var account_id: String = ""
var pass_hash: String = ""
var cloud_status: String = STATUS_GUEST
var _pending_login_account: String = ""
var _pending_login_hash: String = ""


func _ready() -> void:
	while characters.size() < SLOT_COUNT:
		characters.append({})
	cloud = CloudSaveScript.new()
	cloud.name = "CloudSave"
	add_child(cloud)
	cloud.login_finished.connect(_on_cloud_login_finished)
	cloud.save_finished.connect(_on_cloud_save_finished)
	cloud.status_changed.connect(_on_cloud_status_changed)
	cloud_status = STATUS_GUEST if is_guest() else STATUS_IDLE
	set_process(true)


## 매 프레임 활성 캐릭터의 PK 페널티 만료를 확인한다 (1시간이 지나면 자동으로 normal 복귀).
func _process(_delta: float) -> void:
	refresh_pk_status()


func is_guest() -> bool:
	return login_mode == MODE_GUEST


func mode_label() -> String:
	if login_mode == MODE_GUEST:
		return "게스트 (저장 X)"
	if not account_id.is_empty():
		return "☁️ 계정: %s" % account_id
	return "☁️ 클라우드 로그인"


func cloud_status_text() -> String:
	if is_guest():
		return "저장 안 됨"
	match cloud_status:
		STATUS_SAVING:
			return "☁️ 저장 중..."
		STATUS_SAVED:
			return "☁️ 저장됨"
		STATUS_ERROR:
			return "☁️ 저장 실패"
		STATUS_OFFLINE:
			return "☁️ 오프라인"
		_:
			return "☁️ 연결됨"


func normalize_account_id(raw: String) -> String:
	return raw.strip_edges().to_lower()


func _is_allowed_account_char(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code: int = ch.unicode_at(0)
	if code >= 48 and code <= 57:
		return true
	if code >= 65 and code <= 90:
		return true
	if code >= 97 and code <= 122:
		return true
	# 한글 음절(가~힣)과 한글 자모
	if code >= 0xAC00 and code <= 0xD7A3:
		return true
	if code >= 0x3131 and code <= 0x318E:
		return true
	return false


func account_error_message(raw: String) -> String:
	var account: String = normalize_account_id(raw)
	if account.is_empty():
		return "아이디를 입력해 주세요."
	if account.length() < ACCOUNT_MIN_LENGTH or account.length() > ACCOUNT_MAX_LENGTH:
		return "아이디는 한글·영문·숫자 2~20자여야 합니다."
	for i in range(account.length()):
		if not _is_allowed_account_char(account.substr(i, 1)):
			return "아이디는 한글·영문·숫자만 입력할 수 있습니다."
	return ""


func password_error_message(password: String) -> String:
	if password.is_empty():
		return "비밀번호를 입력해 주세요."
	if password.length() < PASSWORD_MIN_LENGTH:
		return "비밀번호는 4자 이상 입력해 주세요."
	return ""


func hash_password(account: String, password: String) -> String:
	var normalized: String = normalize_account_id(account)
	return ("kingrpg:%s:%s" % [normalized, password]).sha256_text()


func last_account_id() -> String:
	if cloud == null:
		return ""
	return str(cloud.last_account_id())


## 타이틀 화면에서 호출 — 입력 검증 후 Supabase 로그인/자동가입 요청을 시작한다.
func start_cloud_login(account: String, password: String) -> Dictionary:
	var account_error: String = account_error_message(account)
	if account_error != "":
		return {"ok": false, "error": account_error}
	var password_error: String = password_error_message(password)
	if password_error != "":
		return {"ok": false, "error": password_error}
	if cloud == null:
		return {"ok": false, "error": "네트워크 오류 — 다시 시도해 주세요."}
	var normalized: String = normalize_account_id(account)
	var hashed: String = hash_password(normalized, password)
	_pending_login_account = normalized
	_pending_login_hash = hashed
	cloud.request_login(normalized, hashed)
	return {"ok": true}


func cancel_cloud_login() -> void:
	_pending_login_account = ""
	_pending_login_hash = ""
	if cloud != null:
		cloud.cancel_login()


## 저장된 자동 로그인 정보 (user://kingrpg_prefs.json).
func auto_login_info() -> Dictionary:
	if cloud == null:
		return {"enabled": false, "account_id": "", "pass_hash": ""}
	return cloud.auto_login_info()


## 타이틀 시작 시 저장된 계정/해시로 바로 클라우드 로그인을 시작한다.
## 비밀번호 원문 없이 저장된 SHA-256 해시만으로 요청한다.
func start_auto_login() -> Dictionary:
	if cloud == null:
		return {"ok": false, "error": "네트워크 오류 — 다시 시도해 주세요."}
	var info: Dictionary = cloud.auto_login_info()
	if not bool(info.get("enabled", false)):
		return {"ok": false, "error": "자동 로그인 정보가 없습니다."}
	var normalized: String = normalize_account_id(str(info.get("account_id", "")))
	var hashed: String = str(info.get("pass_hash", ""))
	if account_error_message(normalized) != "" or hashed.is_empty():
		cloud.clear_auto_login()
		return {"ok": false, "error": "자동 로그인 정보가 올바르지 않습니다."}
	_pending_login_account = normalized
	_pending_login_hash = hashed
	cloud.request_login(normalized, hashed)
	return {"ok": true, "account_id": normalized}


## 명시적 로그아웃 — 저장된 자동 로그인을 지우고 게스트 상태로 돌아간다.
## 온라인 접속자(presence) 행도 지워 다른 유저 목록에서 빠지게 한다.
func logout() -> void:
	if cloud != null:
		if not is_guest() and not account_id.is_empty():
			cloud.remove_online_presence(account_id)
		cloud.realtime_leave()
		cloud.clear_auto_login()
		cloud.cancel_login()
	reset_session(MODE_GUEST)


## 앱 창 닫기 · 종료 시 내 presence 행을 지우고 실시간 채널도 정리한다(비동기 fire-and-forget).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if cloud != null:
			cloud.realtime_leave()
			if not is_guest() and not account_id.is_empty():
				cloud.remove_online_presence(account_id)


func has_offline_backup(account: String, password: String) -> bool:
	if cloud == null:
		return false
	if account_error_message(account) != "" or password_error_message(password) != "":
		return false
	var normalized: String = normalize_account_id(account)
	return cloud.local_cache_matches(normalized, hash_password(normalized, password))


## 네트워크가 끊겼을 때 이전에 이 기기에 저장된 백업으로 바로 시작한다.
func start_offline_login(account: String, password: String) -> Dictionary:
	var account_error: String = account_error_message(account)
	if account_error != "":
		return {"ok": false, "error": account_error}
	var password_error: String = password_error_message(password)
	if password_error != "":
		return {"ok": false, "error": password_error}
	if cloud == null:
		return {"ok": false, "error": "로컬 백업을 불러올 수 없습니다."}
	var normalized: String = normalize_account_id(account)
	var hashed: String = hash_password(normalized, password)
	if not cloud.local_cache_matches(normalized, hashed):
		return {"ok": false, "error": "이 계정의 로컬 백업이 없거나 비밀번호가 달라 불러올 수 없습니다."}
	var cache: Dictionary = cloud.read_local_cache()
	if not import_save_data(cache.get("save_data", {})):
		return {"ok": false, "error": "로컬 백업 데이터가 손상되었습니다."}
	login_mode = MODE_CLOUD
	account_id = normalized
	pass_hash = hashed
	cloud.write_auto_login(account_id, hashed)
	_set_cloud_status(STATUS_OFFLINE)
	return {"ok": true, "account_id": account_id}


func _on_cloud_login_finished(result: Dictionary) -> void:
	if not bool(result.get("ok", false)):
		var error_code: String = str(result.get("error_code", ""))
		if error_code == "wrong_password" and cloud != null:
			# 저장된 자동 로그인 해시가 더 이상 맞지 않으므로 자동 로그인을 해제한다.
			cloud.clear_auto_login()
		_pending_login_account = ""
		_pending_login_hash = ""
		cloud_login_finished.emit(result)
		return
	var loaded_data = result.get("save_data", {})
	var normalized: String = _pending_login_account
	var hashed: String = _pending_login_hash
	_pending_login_account = ""
	_pending_login_hash = ""
	login_mode = MODE_CLOUD
	account_id = normalized
	pass_hash = hashed
	var imported_ok: bool = typeof(loaded_data) == TYPE_DICTIONARY and import_save_data(loaded_data)
	if not imported_ok:
		characters = [{}, {}, {}]
		active_slot = -1
		trade_partners = {}
		_next_uid = 1
	if cloud != null:
		cloud.write_auto_login(account_id, hashed)
	_set_cloud_status(STATUS_SAVED)
	cloud_login_finished.emit({
		"ok": true,
		"created": bool(result.get("created", false)),
		"account_id": account_id,
		"imported": imported_ok,
	})


func _on_cloud_save_finished(result: Dictionary) -> void:
	var saved_account: String = str(result.get("account_id", account_id))
	if bool(result.get("ok", false)) and not is_guest() and saved_account == account_id and cloud != null:
		cloud.mark_cache_synced(account_id)


func _on_cloud_status_changed(status: String) -> void:
	_set_cloud_status(status)


func _set_cloud_status(status: String) -> void:
	cloud_status = status
	cloud_status_changed.emit(status)


## 로그인 중이며 게스트가 아닐 때만 클라우드 저장을 요청한다.
func sync_to_cloud() -> bool:
	if is_guest() or account_id.is_empty() or pass_hash.is_empty() or cloud == null:
		return false
	var data: Dictionary = export_save_data()
	cloud.write_local_cache(account_id, pass_hash, data)
	cloud.request_save(account_id, pass_hash, data)
	return true


func character_in_slot(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= characters.size():
		return {}
	var entry = characters[slot_index]
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {}


func class_label(class_id: String) -> String:
	if not CLASS_INFO.has(class_id):
		return ""
	var info: Dictionary = CLASS_INFO[class_id]
	return "%s · %s" % [info["name"], info["weapon"]]


func gender_label(gender_id: String) -> String:
	if not GENDER_INFO.has(gender_id):
		return ""
	return GENDER_INFO[gender_id]["label"]


func gender_name(gender_id: String) -> String:
	if not GENDER_INFO.has(gender_id):
		return ""
	return GENDER_INFO[gender_id]["name"]


func is_valid_gender(gender_id: String) -> bool:
	return GENDERS.has(gender_id)


func hair_style_label(style_id: String) -> String:
	if not HAIR_STYLES.has(style_id):
		return ""
	return HAIR_STYLES[style_id]["label"]


func hair_color_label(color_id: String) -> String:
	if not HAIR_COLORS.has(color_id):
		return ""
	return HAIR_COLORS[color_id]["label"]


func hair_color_value(color_id: String) -> Color:
	if not HAIR_COLORS.has(color_id):
		return HAIR_COLORS[DEFAULT_HAIR_COLOR]["color"]
	return HAIR_COLORS[color_id]["color"]


func hair_styles_for_gender(gender_id: String) -> Array:
	if gender_id == GENDER_FEMALE:
		return HAIR_STYLE_ORDER_FEMALE
	return HAIR_STYLE_ORDER_MALE


func default_hair_style_for(gender_id: String) -> String:
	if gender_id == GENDER_FEMALE:
		return HAIR_STYLE_ORDER_FEMALE[0]
	return HAIR_STYLE_ORDER_MALE[0]


func is_valid_hair_style(style_id: String) -> bool:
	return HAIR_STYLES.has(style_id)


func is_valid_hair_color(color_id: String) -> bool:
	return HAIR_COLORS.has(color_id)


func normalize_nickname(raw: String) -> String:
	return raw.strip_edges()


func nickname_error_message(raw: String) -> String:
	var nickname: String = normalize_nickname(raw)
	if nickname.is_empty():
		return "닉네임을 입력해 주세요."
	if nickname.length() > NICKNAME_MAX_LENGTH:
		return "닉네임은 최대 %d자까지 입력할 수 있습니다." % NICKNAME_MAX_LENGTH
	return ""


func character_name(character: Dictionary) -> String:
	return str(character.get("name", ""))


func character_summary(character: Dictionary) -> String:
	if character.is_empty():
		return ""
	return "%s · %s (%s)" % [
		character_name(character),
		class_label(str(character.get("class", ""))),
		gender_label(str(character.get("gender", ""))),
	]


func stats_summary(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for stat_key in STAT_ORDER:
		parts.append("%s %d" % [STAT_INFO[stat_key]["short"], int(stats.get(stat_key, 0))])
	return " · ".join(parts)


func default_stats_for(class_id: String) -> Dictionary:
	var stats: Dictionary = {}
	if not BASE_STATS.has(class_id):
		for stat_key in STAT_ORDER:
			stats[stat_key] = 0
		return stats
	for stat_key in STAT_ORDER:
		stats[stat_key] = BASE_STAT_VALUE
	return stats


func create_character(slot_index: int, nickname: String, gender: String, class_id: String, hair_style: String, hair_color: String, stats: Dictionary) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if not CLASS_INFO.has(class_id):
		return false
	if not is_valid_gender(gender):
		return false
	if not is_valid_hair_style(hair_style):
		return false
	if str(HAIR_STYLES[hair_style]["gender"]) != gender:
		return false
	if not is_valid_hair_color(hair_color):
		return false
	if nickname_error_message(nickname) != "":
		return false
	if not character_in_slot(slot_index).is_empty():
		return false
	var saved_stats: Dictionary = {}
	for stat_key in STAT_ORDER:
		saved_stats[stat_key] = int(stats.get(stat_key, 0))
	characters[slot_index] = {
		"name": normalize_nickname(nickname),
		"gender": gender,
		"hair_style": hair_style,
		"hair_color": hair_color,
		"class": class_id,
		"stats": saved_stats,
		"pk_status": PK_STATUS_NORMAL,
		"pk_penalty_until": 0,
	}
	sync_to_cloud()
	return true


func delete_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if character_in_slot(slot_index).is_empty():
		return false
	characters[slot_index] = {}
	sync_to_cloud()
	return true


func reset_session(mode: String) -> void:
	login_mode = mode
	characters = [{}, {}, {}]
	active_slot = -1
	trade_partners = {}
	_next_uid = 1
	hunting_zone = 1
	hunting_prev_zone = 0
	_pending_login_account = ""
	_pending_login_hash = ""
	if mode != MODE_CLOUD:
		account_id = ""
		pass_hash = ""
	if cloud != null:
		cloud.cancel_login()
	_set_cloud_status(STATUS_GUEST if mode == MODE_GUEST else STATUS_IDLE)


## 클라우드 저장용 전체 데이터 — 모든 캐릭터 슬롯의 장비·가방·골드·스탯·가방 칸 수를 포함한다.
func export_save_data() -> Dictionary:
	var slots: Array = []
	for i in range(SLOT_COUNT):
		slots.append(character_in_slot(i).duplicate(true))
	return {
		"version": 1,
		"slots": slots,
	}


## 클라우드(JSON)에서 받은 데이터를 세션으로 복원한다. 숫자는 JSON 특성상 float 일 수 있어 정수로 정규화한다.
func import_save_data(data: Dictionary) -> bool:
	if data.is_empty():
		characters = [{}, {}, {}]
		active_slot = -1
		trade_partners = {}
		_next_uid = 1
		return true
	var slots_source = data.get("slots", null)
	if typeof(slots_source) != TYPE_ARRAY:
		return false
	var normalized_slots: Array = [{}, {}, {}]
	var source_size: int = slots_source.size()
	for i in range(mini(SLOT_COUNT, source_size)):
		var entry = slots_source[i]
		if typeof(entry) == TYPE_DICTIONARY and not entry.is_empty():
			normalized_slots[i] = _normalize_loaded_character(entry)
	characters = normalized_slots
	active_slot = -1
	trade_partners = {}
	_next_uid = 1
	var max_uid: int = _max_saved_uid()
	if max_uid > _next_uid:
		_next_uid = max_uid
	for i in range(SLOT_COUNT):
		var character: Dictionary = character_in_slot(i)
		if not character.is_empty():
			ensure_game_data(character)
	return true


func _normalize_loaded_character(raw: Dictionary) -> Dictionary:
	var character: Dictionary = _normalize_saved_value(raw)
	for key in ["name", "gender", "hair_style", "hair_color", "class"]:
		character[key] = str(character.get(key, ""))
	for key in ["level", "exp", "hp", "max_hp", "mana", "max_mana", "gold", "bag_capacity", "pk_penalty_until"]:
		if character.has(key):
			character[key] = int(character[key])
	if not character.has("pk_status"):
		character["pk_status"] = PK_STATUS_NORMAL
	character["pk_status"] = normalized_pk_status(str(character.get("pk_status", PK_STATUS_NORMAL)))
	character["pk_penalty_until"] = maxi(0, int(character.get("pk_penalty_until", 0)))
	# 레벨업 성장 보너스 · 정밀 최대 HP/MP — 소수 첫째 자리(.1/.9)까지 보존해야 하므로 int로 자르지 않는다.
	for key in ["hp_bonus_from_levels", "mp_bonus_from_levels", "max_hp_exact", "max_mana_exact"]:
		if character.has(key):
			character[key] = snappedf(float(character[key]), 0.1)
	if not character.has("mana") and character.has("mp"):
		character["mana"] = int(character["mp"])
	if not character.has("max_mana") and character.has("max_mp"):
		character["max_mana"] = int(character["max_mp"])
	var stats_source = character.get("stats", {})
	var stats: Dictionary = stats_source if typeof(stats_source) == TYPE_DICTIONARY else {}
	var normalized_stats: Dictionary = {}
	for stat_key in stats:
		normalized_stats[str(stat_key)] = int(stats[stat_key])
	var defaults: Dictionary = default_stats_for(str(character.get("class", "")))
	for stat_key in STAT_ORDER:
		if not normalized_stats.has(stat_key):
			normalized_stats[stat_key] = int(defaults.get(stat_key, BASE_STAT_VALUE))
	character["stats"] = normalized_stats

	var equipment_source = character.get("equipment", {})
	var equipment: Dictionary = {}
	if typeof(equipment_source) == TYPE_DICTIONARY:
		for slot_key in EQUIP_SLOTS:
			var item = equipment_source.get(slot_key, null)
			if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
				equipment[slot_key] = _normalize_saved_item(item)
			else:
				equipment[slot_key] = null
		for extra_key in equipment_source:
			if not equipment.has(str(extra_key)):
				equipment[str(extra_key)] = _normalize_saved_value(equipment_source[extra_key])
	else:
		for slot_key in EQUIP_SLOTS:
			equipment[slot_key] = null
	character["equipment"] = equipment

	var inventory_source = character.get("inventory", [])
	var inventory: Array = []
	if typeof(inventory_source) == TYPE_ARRAY:
		for entry in inventory_source:
			if typeof(entry) == TYPE_DICTIONARY and not entry.is_empty():
				inventory.append(_normalize_saved_item(entry))
	character["inventory"] = inventory
	return character


func _normalize_saved_item(raw: Dictionary) -> Dictionary:
	var item: Dictionary = _normalize_saved_value(raw)
	item["id"] = str(item.get("id", ""))
	item["uid"] = int(item.get("uid", 0))
	item["count"] = int(item.get("count", 1))
	return item


func _normalize_saved_value(value):
	match typeof(value):
		TYPE_FLOAT:
			if is_equal_approx(float(value), round(float(value))):
				return int(value)
			return value
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for key in value.keys():
				out[str(key)] = _normalize_saved_value(value[key])
			return out
		TYPE_ARRAY:
			var out_array: Array = []
			for entry in value:
				out_array.append(_normalize_saved_value(entry))
			return out_array
		_:
			return value


func _max_saved_uid() -> int:
	var max_uid: int = 1
	for i in range(SLOT_COUNT):
		var character: Dictionary = character_in_slot(i)
		if character.is_empty():
			continue
		var inventory = character.get("inventory", [])
		if typeof(inventory) == TYPE_ARRAY:
			for item in inventory:
				if typeof(item) == TYPE_DICTIONARY:
					max_uid = maxi(max_uid, int(item.get("uid", 0)))
		var equipment = character.get("equipment", {})
		if typeof(equipment) == TYPE_DICTIONARY:
			for slot_key in equipment:
				var item = equipment[slot_key]
				if typeof(item) == TYPE_DICTIONARY:
					max_uid = maxi(max_uid, int(item.get("uid", 0)))
	return max_uid


## ---------------------------------------------------------------------------
## 마을 광장 · 인벤토리 · 1:1 거래
## ---------------------------------------------------------------------------
func active_character() -> Dictionary:
	return character_in_slot(active_slot)


func has_active_character() -> bool:
	return not active_character().is_empty()


func set_active_slot(slot_index: int) -> bool:
	if character_in_slot(slot_index).is_empty():
		return false
	active_slot = slot_index
	return true


## 슬롯의 캐릭터로 게임(마을 광장)에 입장한다. 첫 입장 시 시작 장비 · 가방 · 골드를 지급한다.
func enter_game(slot_index: int) -> bool:
	if not set_active_slot(slot_index):
		return false
	ensure_game_data(active_character())
	sync_to_cloud()
	return true


## 마을 씬이 활성 캐릭터 없이 열려도 항상 동작하도록 보장한다.
func ensure_active_character() -> bool:
	if has_active_character():
		ensure_game_data(active_character())
		return true
	for i in range(SLOT_COUNT):
		if not character_in_slot(i).is_empty():
			active_slot = i
			ensure_game_data(active_character())
			return true
	var fallback_stats: Dictionary = default_stats_for("warrior")
	create_character(0, "모험가", GENDER_MALE, "warrior", "short_cut", DEFAULT_HAIR_COLOR, fallback_stats)
	active_slot = 0
	ensure_game_data(active_character())
	return true


func ensure_game_data(character: Dictionary) -> void:
	if character.is_empty():
		return
	# 가방 칸 수 — 기본 32칸(8×4). 캐시로 최대 64칸까지 확장할 수 있다.
	if not character.has("bag_capacity"):
		character["bag_capacity"] = DEFAULT_BAG_CAPACITY
	# 경험치 · 도감 — 사냥터 추가로 기존 세이브에도 기본값을 채운다.
	if not character.has("exp"):
		character["exp"] = 0
	if typeof(character.get("codex", null)) != TYPE_DICTIONARY:
		character["codex"] = {}
	# PK 상태(빨강/갈색 닉네임 페널티) — 기존 세이브에는 기본값 normal · 0 을 채운다.
	if not character.has("pk_status"):
		character["pk_status"] = PK_STATUS_NORMAL
	character["pk_status"] = normalized_pk_status(str(character.get("pk_status", PK_STATUS_NORMAL)))
	if not character.has("pk_penalty_until"):
		character["pk_penalty_until"] = 0
	character["pk_penalty_until"] = maxi(0, int(character.get("pk_penalty_until", 0)))
	# 레벨업 성장 누적값(소수 첫째 자리까지)과 정밀 최대 HP/MP — 기존 세이브에는 없으므로 현재 값으로 채운다.
	if not character.has("hp_bonus_from_levels"):
		character["hp_bonus_from_levels"] = 0.0
	if not character.has("mp_bonus_from_levels"):
		character["mp_bonus_from_levels"] = 0.0
	if not character.has("max_hp_exact"):
		character["max_hp_exact"] = float(character.get("max_hp", 100))
	if not character.has("max_mana_exact"):
		character["max_mana_exact"] = float(character.get("max_mana", 50))
	if character.has("gold"):
		return
	var class_id: String = str(character.get("class", "warrior"))
	var stats: Dictionary = character.get("stats", {})
	var vit: int = int(stats.get("vit", BASE_STAT_VALUE))
	var mp_stat: int = int(stats.get("mp", BASE_STAT_VALUE))
	var max_hp: int = 100 + vit * 10
	var max_mana: int = 40 + mp_stat * 5
	character["level"] = 1
	character["exp"] = int(character.get("exp", 0))
	character["max_hp"] = max_hp
	character["hp"] = max_hp
	character["max_hp_exact"] = float(max_hp)
	character["max_mana"] = max_mana
	character["mana"] = max_mana
	character["max_mana_exact"] = float(max_mana)
	character["hp_bonus_from_levels"] = 0.0
	character["mp_bonus_from_levels"] = 0.0
	character["gold"] = 5000
	var equipment: Dictionary = {}
	for slot_key in EQUIP_SLOTS:
		equipment[slot_key] = null
	var weapon_id: String = str(STARTER_WEAPON.get(class_id, "starter_sword"))
	equipment["weapon"] = make_item(weapon_id, 1)
	equipment["top"] = make_item("cloth_top", 1)
	equipment["shoes"] = make_item("leather_shoes", 1)
	character["equipment"] = equipment
	var inventory: Array = []
	_add_item_to_list(inventory, "potion_hp", 5)
	_add_item_to_list(inventory, "potion_mp", 3)
	_add_item_to_list(inventory, "iron_glove", 1)
	_add_item_to_list(inventory, "cloth_hat", 1)
	character["inventory"] = inventory


func item_info(item_id: String) -> Dictionary:
	if ITEM_INFO.has(item_id):
		return ITEM_INFO[item_id]
	return {"name": item_id, "slot": "misc", "tier": "일반", "desc": "", "price": 0, "color": Color(0.7, 0.72, 0.78, 1)}


func item_name(item_id: String) -> String:
	return str(item_info(item_id).get("name", item_id))


func item_display_name(item: Dictionary) -> String:
	var count: int = int(item.get("count", 1))
	var item_name_text: String = item_name(str(item.get("id", "")))
	if count > 1:
		return "%s x%d" % [item_name_text, count]
	return item_name_text


## 소모품 · 재료처럼 겹쳐 쌓을 수 있는 아이템인지. 장비(무기 · 방어구)는 절대 겹치지 않는다.
func is_stackable(item_id: String) -> bool:
	if not ITEM_INFO.has(item_id):
		return false
	var info: Dictionary = ITEM_INFO[item_id]
	if info.has("stackable"):
		return bool(info["stackable"])
	return str(info.get("slot", "")) == "consumable"


func item_slot_label(item_id: String) -> String:
	var slot_key: String = str(item_info(item_id).get("slot", "misc"))
	return str(ITEM_SLOT_LABELS.get(slot_key, slot_key))


## "+3 강철 검"처럼 이름 앞에 붙은 강화 수치만 읽는다. (장비는 낱개 — 수량 개념 없음)
func item_enhancement(item_id: String) -> int:
	var display_name: String = item_name(item_id)
	if not display_name.begins_with("+"):
		return 0
	var space_idx: int = display_name.find(" ")
	if space_idx <= 1:
		return 0
	var digits: String = display_name.substr(1, space_idx - 1)
	if digits.is_valid_int():
		return int(digits)
	return 0


func make_item(item_id: String, count: int = 1) -> Dictionary:
	if not ITEM_INFO.has(item_id):
		return {}
	_next_uid += 1
	return {"uid": _next_uid, "id": item_id, "count": count}


## 겹칠 수 있는 아이템(소모품 등)만 같은 스택에 합친다. 장비는 똑같은 것이 들어와도
## 낱개(새 uid)로 가방 한 칸씩 차지한다.
func _append_item_to_list(list: Array, item: Dictionary) -> void:
	if item.is_empty():
		return
	var item_id: String = str(item.get("id", ""))
	if is_stackable(item_id):
		for existing in list:
			if typeof(existing) == TYPE_DICTIONARY and str(existing.get("id", "")) == item_id:
				existing["count"] = int(existing.get("count", 1)) + int(item.get("count", 1))
				return
	list.append(item)


func _add_item_to_list(list: Array, item_id: String, count: int) -> Dictionary:
	if is_stackable(item_id):
		for existing in list:
			if typeof(existing) == TYPE_DICTIONARY and str(existing.get("id", "")) == item_id:
				existing["count"] = int(existing.get("count", 1)) + count
				return existing
	var item: Dictionary = make_item(item_id, count)
	if item.is_empty():
		return {}
	list.append(item)
	return item


func active_gold() -> int:
	return int(active_character().get("gold", 0))


## ---------------------------------------------------------------------------
## 성장 · 전투 · 도감
## ---------------------------------------------------------------------------
func exp_to_next_level(level: int) -> int:
	var lv: int = maxi(level, 1)
	if lv <= EXP_CURVE.size():
		return int(EXP_CURVE[lv - 1])
	var last: float = float(EXP_CURVE[EXP_CURVE.size() - 1])
	return int(round(last * pow(EXP_CURVE_TAIL_GROWTH, float(lv - EXP_CURVE.size()))))


## 소수 첫째 자리(0.1 단위)로 반올림 — 부동소수점 누적 오차 없이 .1/.9 소수를 합산한다.
func _round_tenth(value: float) -> float:
	return snappedf(value, 0.1)


## 성장량 표시 문자열 — 정수면 "9", 소수면 "9.1" (사냥터 레벨업 로그 · 테스트용).
func format_growth_amount(value: float) -> String:
	var rounded: float = _round_tenth(value)
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


## 레벨업 시 직업 배율 기반 확률 성장 — (스탯 값 × 직업 배율)을 중심값으로 -1(25%) / 그대로(50%) / +1(25%)을 굴린다.
## 최대 HP는 CLASS_HP_GROWTH_MULT (전사·노비스 1.3× · 궁수 1.0× · 법사 0.7×),
## 최대 MP는 CLASS_MP_GROWTH_MULT (전사·노비스 0.7× · 궁수 1.0× · 법사 1.3×)를 쓴다.
## 예) 스탯 7 — 전사 HP 8.1/9.1/10.1 · 궁수 6.0/7.0/8.0 · 법사 HP 3.9/4.9/5.9 · 법사 MP 8.1/9.1/10.1.
## 최소 성장량은 0.5. rng_roll 이 [0.0, 1.0) 범위로 주어지면 그 값으로 결정적으로 굴린다 (단위 테스트용).
## for_mp 가 false 면 최대 HP 성장(체력 VIT), true 면 최대 MP 성장(마나 MP).
func roll_stat_growth(stat_value: int, class_id: String = "ranger", rng_roll: float = -1.0, for_mp: bool = false) -> float:
	var mult_table: Dictionary = CLASS_MP_GROWTH_MULT if for_mp else CLASS_HP_GROWTH_MULT
	var mult: float = float(mult_table.get(class_id, 1.0))
	var center_tenths: int = int(round(float(stat_value) * mult * 10.0))
	var roll: float = rng_roll
	if roll < 0.0:
		roll = randf()
	var delta_tenths: int = 0
	if roll < 0.25:
		delta_tenths = -10
	elif roll >= 0.75:
		delta_tenths = 10
	return float(maxi(5, center_tenths + delta_tenths)) / 10.0


## 경험치를 넣고 레벨업을 처리한다. 레벨업 시 최대 HP는 체력(VIT) 스탯 × HP 배율, 최대 MP는 마나(MP) 스탯 × MP 배율을 중심값으로
## ±1 (25%/50%/25%)만큼 오르고 HP/MP를 완전 회복한다. 소수(.1/.9) 성장량은 정밀 필드(max_hp_exact · max_mana_exact · hp_bonus_from_levels · mp_bonus_from_levels)에
## 그대로 누적하고, HUD · 전투에서 쓰는 정수 max_hp · max_mana 는 int(round(exact)) 로 맞춘다.
## 레벨업은 최대 HP/MP만 올린다 — 스탯 · 공격력은 오르지 않는다 (장비 · 스탯으로 성장).
## 반환: {"gained": n, "leveled_up": bool, "levels_gained": k, "new_level": L, "exp": 현재 exp,
##        "hp_gained": 이번 레벨업으로 오른 최대 HP(소수 가능), "mp_gained": 이번 레벨업으로 오른 최대 MP(소수 가능)}
func gain_exp(amount: int) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"gained": 0, "leveled_up": false, "levels_gained": 0, "new_level": 1, "exp": 0, "hp_gained": 0.0, "mp_gained": 0.0}
	var gained: int = maxi(amount, 0)
	var level: int = int(character.get("level", 1))
	var exp: int = int(character.get("exp", 0)) + gained
	var levels_gained: int = 0
	while level < MAX_LEVEL and exp >= exp_to_next_level(level):
		exp -= exp_to_next_level(level)
		level += 1
		levels_gained += 1
	var hp_gained: float = 0.0
	var mp_gained: float = 0.0
	if levels_gained > 0:
		var class_id: String = str(character.get("class", "warrior"))
		var stats: Dictionary = character.get("stats", {})
		var vit_stat: int = int(stats.get("vit", BASE_STAT_VALUE))
		var mp_stat: int = int(stats.get("mp", BASE_STAT_VALUE))
		for i in range(levels_gained):
			hp_gained += roll_stat_growth(vit_stat, class_id, -1.0, false)
			mp_gained += roll_stat_growth(mp_stat, class_id, -1.0, true)
		hp_gained = _round_tenth(hp_gained)
		mp_gained = _round_tenth(mp_gained)
		character["level"] = level
		var max_hp_exact: float = _round_tenth(float(character.get("max_hp_exact", float(character.get("max_hp", 100)))) + hp_gained)
		character["max_hp_exact"] = max_hp_exact
		character["max_hp"] = int(round(max_hp_exact))
		character["hp"] = int(character["max_hp"])
		var max_mana_exact: float = _round_tenth(float(character.get("max_mana_exact", float(character.get("max_mana", 50)))) + mp_gained)
		character["max_mana_exact"] = max_mana_exact
		character["max_mana"] = int(round(max_mana_exact))
		character["mana"] = int(character["max_mana"])
		character["hp_bonus_from_levels"] = _round_tenth(float(character.get("hp_bonus_from_levels", 0.0)) + hp_gained)
		character["mp_bonus_from_levels"] = _round_tenth(float(character.get("mp_bonus_from_levels", 0.0)) + mp_gained)
	if level >= MAX_LEVEL:
		exp = 0
	character["exp"] = exp
	return {"gained": gained, "leveled_up": levels_gained > 0, "levels_gained": levels_gained, "new_level": level, "exp": exp, "hp_gained": hp_gained, "mp_gained": mp_gained}


func add_gold(amount: int) -> int:
	var character: Dictionary = active_character()
	if character.is_empty():
		return 0
	character["gold"] = maxi(0, int(character.get("gold", 0)) + amount)
	return int(character["gold"])


func class_attack_stat(class_id: String) -> String:
	return str(CLASS_ATTACK_STAT.get(class_id, "str"))


## 장비 설명문("공격 +4" · "마공 +2" · "방어 +2 · 민첩 +3")에서 해당 키의 +N 수치를 읽는다.
func _parse_equipment_bonus(desc: String, key: String) -> int:
	var idx: int = desc.find(key)
	if idx < 0:
		return 0
	var plus_idx: int = desc.find("+", idx + key.length())
	if plus_idx < 0:
		return 0
	var digits: String = ""
	var i: int = plus_idx + 1
	while i < desc.length() and desc.substr(i, 1).is_valid_int():
		digits += desc.substr(i, 1)
		i += 1
	return int(digits) if digits != "" else 0


## 캐릭터 공격력 — 직업 주 스탯(힘/민첩/지능) * 1.6 + 장착 무기 공격/마공 보너스.
## 레벨은 공격력에 영향을 주지 않는다 — 레벨업은 최대 HP/MP만 상승 (스탯 · 공격력 변화 없음).
func character_attack_power(character: Dictionary) -> float:
	if character.is_empty():
		return 1.0
	var class_id: String = str(character.get("class", "warrior"))
	var stats: Dictionary = character.get("stats", {})
	var stat_key: String = class_attack_stat(class_id)
	var primary: int = int(stats.get(stat_key, BASE_STAT_VALUE))
	var power: float = float(primary) * 1.6
	var equipment = character.get("equipment", {})
	if typeof(equipment) == TYPE_DICTIONARY:
		var weapon = equipment.get("weapon")
		if typeof(weapon) == TYPE_DICTIONARY and not weapon.is_empty():
			var info: Dictionary = item_info(str(weapon.get("id", "")))
			var desc: String = str(info.get("desc", ""))
			power += float(maxi(_parse_equipment_bonus(desc, "공격"), _parse_equipment_bonus(desc, "마공")))
	return power


## 캐릭터 방어력 — 장착 장비의 "방어 +N" 합.
func character_defense(character: Dictionary) -> float:
	if character.is_empty():
		return 0.0
	var total: float = 0.0
	var equipment = character.get("equipment", {})
	if typeof(equipment) == TYPE_DICTIONARY:
		for slot_key in equipment:
			var item = equipment[slot_key]
			if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
				var info: Dictionary = item_info(str(item.get("id", "")))
				total += float(_parse_equipment_bonus(str(info.get("desc", "")), "방어"))
	return total


## ---------------------------------------------------------------------------
## 사냥터 PK · 빨강/갈색 닉네임 페널티 (캐릭터 세이브 · 클라우드 저장에 함께 보존)
## ---------------------------------------------------------------------------
## 현재 시각(유닉스 초). pk_now_override 가 0 이상이면 그 값으로 고정한다(결정적 테스트용).
func pk_now() -> float:
	if pk_now_override >= 0.0:
		return pk_now_override
	return Time.get_unix_time_from_system()


## 테스트 · 결정적 검증용 — 현재 시각(유닉스 초)을 고정한다. 음수로 두면 실제 시스템 시각.
func set_pk_now_override(timestamp: float) -> void:
	pk_now_override = timestamp


func normalized_pk_status(raw: String) -> String:
	return raw if PK_STATUSES.has(raw) else PK_STATUS_NORMAL


## 활성 캐릭터의 PK 상태를 갱신해 돌려준다 — 페널티 시간이 끝나면 자동으로 normal 로 되돌린다.
func refresh_pk_status() -> String:
	var character: Dictionary = active_character()
	if character.is_empty():
		return PK_STATUS_NORMAL
	var status: String = normalized_pk_status(str(character.get("pk_status", PK_STATUS_NORMAL)))
	var until: int = int(character.get("pk_penalty_until", 0))
	if status != PK_STATUS_NORMAL and pk_now() >= float(until):
		character["pk_status"] = PK_STATUS_NORMAL
		character["pk_penalty_until"] = 0
		pk_status_changed.emit(PK_STATUS_NORMAL)
		return PK_STATUS_NORMAL
	if status == PK_STATUS_NORMAL:
		if until != 0:
			character["pk_penalty_until"] = 0
	elif str(character.get("pk_status", "")) != status:
		character["pk_status"] = status
	return status


## 활성 캐릭터의 PK 상태 — "normal" | "red" | "brown".
func active_pk_status() -> String:
	return refresh_pk_status()


func active_pk_penalty_until() -> int:
	refresh_pk_status()
	var character: Dictionary = active_character()
	if character.is_empty():
		return 0
	return int(character.get("pk_penalty_until", 0))


## 남은 페널티 시간(초). normal 이면 0.
func pk_penalty_remaining() -> int:
	if refresh_pk_status() == PK_STATUS_NORMAL:
		return 0
	return maxi(0, int(ceil(float(active_pk_penalty_until()) - pk_now())))


## 몬스터 사냥 EXP 배율 — normal 1.0 · red 0.70 (-30%) · brown 0.50 (-50%).
func hunting_exp_multiplier() -> float:
	match refresh_pk_status():
		PK_STATUS_RED:
			return PK_RED_EXP_MULT
		PK_STATUS_BROWN:
			return PK_BROWN_EXP_MULT
		_:
			return 1.0


## 몬스터 사냥 EXP 감소율(%) — normal 0 · red 30 · brown 50.
func pk_penalty_percent() -> int:
	match refresh_pk_status():
		PK_STATUS_RED:
			return PK_RED_EXP_PERCENT
		PK_STATUS_BROWN:
			return PK_BROWN_EXP_PERCENT
		_:
			return 0


## 몬스터 처치 EXP 에 PK 페널티 배율을 적용한다 (red -30% · brown -50%, 반올림 · 최소 0).
func monster_exp_gain(base_exp: int) -> int:
	return maxi(0, int(round(float(maxi(base_exp, 0)) * hunting_exp_multiplier())))


## PK 피해 계산 — 원시 공격력(raw_damage)의 10% 를 상대에게 준다. 몬스터 방어력은 빼지 않는다.
## 예) raw 10 → 1 · 20 → 2 · 50 → 5 · 5 → 1(최소) · raw 50 · 방어 10 → 4.
func calculate_pk_damage(raw_damage: float, target_defense: float = 0.0) -> int:
	var scaled: float = maxf(raw_damage, 0.0) * PK_DAMAGE_RATIO
	var reduced: float = scaled - maxf(target_defense, 0.0) * PK_DAMAGE_RATIO
	return maxi(1, int(round(reduced)))


## PK 킬 — 상대 캐릭터를 한 번이라도 쓰러뜨리면 빨간 닉네임: 지금부터 1시간(3600초) · 몬스터 사냥 EXP -30%.
func on_pk_kill() -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {}
	var until: int = int(floor(pk_now())) + PK_PENALTY_DURATION
	character["pk_status"] = PK_STATUS_RED
	character["pk_penalty_until"] = until
	pk_status_changed.emit(PK_STATUS_RED)
	sync_to_cloud()
	return {"status": PK_STATUS_RED, "until": until}


## 플레이어 사망(몬스터 · 다른 모험가 모두) — 빨간 닉네임 상태였다면 갈색으로: 죽은 시점부터 1시간 · EXP -50%.
## 갈색 상태에서 또 쓰러지면 남은 시간을 그대로 유지하고, normal 이었다면 변화가 없다.
func on_player_death() -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {}
	var status: String = refresh_pk_status()
	if status != PK_STATUS_RED:
		return {"status": status, "changed": false, "until": int(character.get("pk_penalty_until", 0))}
	var until: int = int(floor(pk_now())) + PK_PENALTY_DURATION
	character["pk_status"] = PK_STATUS_BROWN
	character["pk_penalty_until"] = until
	pk_status_changed.emit(PK_STATUS_BROWN)
	sync_to_cloud()
	return {"status": PK_STATUS_BROWN, "changed": true, "until": until}


## HUD 페널티 문구 — normal 이면 빈 문자열. 예) "🔴 카오 -30% EXP (59:42)" · "🟤 사망 -50% EXP (59:42)".
func pk_status_text() -> String:
	var status: String = refresh_pk_status()
	if status == PK_STATUS_NORMAL:
		return ""
	var remaining: int = pk_penalty_remaining()
	var timer: String = "%02d:%02d" % [remaining / 60, remaining % 60]
	if status == PK_STATUS_RED:
		return "🔴 카오 -%d%% EXP (%s)" % [PK_RED_EXP_PERCENT, timer]
	return "🟤 사망 -%d%% EXP (%s)" % [PK_BROWN_EXP_PERCENT, timer]


## 닉네임 색 — normal 은 평소 아이보리, red 는 밝은 빨강, brown 은 갈색.
func pk_nameplate_color(status: String) -> Color:
	match normalized_pk_status(status):
		PK_STATUS_RED:
			return PK_NAMEPLATE_COLOR_RED
		PK_STATUS_BROWN:
			return PK_NAMEPLATE_COLOR_BROWN
		_:
			return PK_NAMEPLATE_COLOR_NORMAL


## 도감 — 몬스터 처치 수를 기록한다(캐릭터 세이브에 함께 저장).
func record_monster_kill(monster_id: String) -> int:
	var character: Dictionary = active_character()
	if character.is_empty() or monster_id == "":
		return 0
	if typeof(character.get("codex", null)) != TYPE_DICTIONARY:
		character["codex"] = {}
	var codex: Dictionary = character["codex"]
	codex[monster_id] = int(codex.get(monster_id, 0)) + 1
	return int(codex[monster_id])


func codex_kill_count(monster_id: String) -> int:
	var character: Dictionary = active_character()
	var codex = character.get("codex", {})
	if typeof(codex) != TYPE_DICTIONARY:
		return 0
	return int(codex.get(monster_id, 0))


func codex_data() -> Dictionary:
	var character: Dictionary = active_character()
	var codex = character.get("codex", {})
	return codex if typeof(codex) == TYPE_DICTIONARY else {}


func active_inventory() -> Array:
	var character: Dictionary = active_character()
	if not character.has("inventory"):
		character["inventory"] = []
	return character["inventory"]


func active_equipment() -> Dictionary:
	return active_character().get("equipment", {})


func grant_item(item_id: String, count: int = 1) -> bool:
	if not ITEM_INFO.has(item_id):
		return false
	if not inventory_can_accept(item_id):
		return false
	_add_item_to_list(active_inventory(), item_id, count)
	return true


## 현재 가방 칸 수 (캐릭터별 저장, 기본 32 · 최대 64).
func active_bag_capacity() -> int:
	var character: Dictionary = active_character()
	if character.is_empty():
		return DEFAULT_BAG_CAPACITY
	if not character.has("bag_capacity"):
		character["bag_capacity"] = DEFAULT_BAG_CAPACITY
	return clampi(int(character.get("bag_capacity", DEFAULT_BAG_CAPACITY)), DEFAULT_BAG_CAPACITY, MAX_BAG_CAPACITY)


func inventory_can_accept(item_id: String) -> bool:
	if is_stackable(item_id):
		for existing in active_inventory():
			if typeof(existing) == TYPE_DICTIONARY and str(existing.get("id", "")) == item_id:
				return true
	return active_inventory().size() < active_bag_capacity()


## 캐시 상점 연동 시 호출할 가방 확장 — 한 번에 +8칸, 최대 64칸.
func expand_bag_capacity(step: int = BAG_EXPANSION_STEP) -> bool:
	var character: Dictionary = active_character()
	if character.is_empty():
		return false
	var current: int = active_bag_capacity()
	if current >= MAX_BAG_CAPACITY:
		return false
	character["bag_capacity"] = mini(MAX_BAG_CAPACITY, current + maxi(step, 1))
	sync_to_cloud()
	return true


## 가방의 소모품을 하나 사용한다 — HP/MP 회복 후 수량을 1 줄이고, 0이면 가방에서 없앤다.
func use_item(uid: int) -> Dictionary:
	var inventory: Array = active_inventory()
	var index: int = find_item_index(inventory, uid)
	if index < 0:
		return {"ok": false, "error": "가방에서 아이템을 찾을 수 없습니다."}
	var item: Dictionary = inventory[index]
	var item_id: String = str(item.get("id", ""))
	var info: Dictionary = item_info(item_id)
	var effect = info.get("effect", {})
	if typeof(effect) != TYPE_DICTIONARY or effect.is_empty():
		return {"ok": false, "error": "%s은(는) 사용할 수 없습니다." % item_name(item_id)}
	var character: Dictionary = active_character()
	var restored_hp: int = 0
	var restored_mp: int = 0
	if effect.has("hp"):
		var max_hp: int = int(character.get("max_hp", 100))
		var hp: int = int(character.get("hp", max_hp))
		var new_hp: int = mini(max_hp, hp + int(effect["hp"]))
		restored_hp = new_hp - hp
		character["hp"] = new_hp
	if effect.has("mp"):
		var max_mana: int = int(character.get("max_mana", 50))
		var mana: int = int(character.get("mana", max_mana))
		var new_mana: int = mini(max_mana, mana + int(effect["mp"]))
		restored_mp = new_mana - mana
		character["mana"] = new_mana
	var remaining: int = int(item.get("count", 1)) - 1
	if remaining <= 0:
		inventory.remove_at(index)
		remaining = 0
	else:
		item["count"] = remaining
	sync_to_cloud()
	return {
		"ok": true,
		"error": "",
		"item_id": item_id,
		"name": item_name(item_id),
		"restored_hp": restored_hp,
		"restored_mp": restored_mp,
		"remaining": remaining,
	}


func find_item_index(list: Array, uid: int) -> int:
	for i in range(list.size()):
		var entry = list[i]
		if typeof(entry) == TYPE_DICTIONARY and int(entry.get("uid", -1)) == uid:
			return i
	return -1


func remove_item_by_uid(list: Array, uid: int) -> Dictionary:
	var index: int = find_item_index(list, uid)
	if index < 0:
		return {}
	var item: Dictionary = list[index]
	list.remove_at(index)
	return item


## 가방의 장비를 해당 부위에 장착하고, 원래 끼고 있던 장비는 가방으로 돌려보낸다.
func equip_item(uid: int) -> bool:
	var character: Dictionary = active_character()
	if character.is_empty():
		return false
	var inventory: Array = active_inventory()
	var index: int = find_item_index(inventory, uid)
	if index < 0:
		return false
	var item: Dictionary = inventory[index]
	var info: Dictionary = item_info(str(item.get("id", "")))
	var slot_key: String = str(info.get("slot", ""))
	if not EQUIP_SLOTS.has(slot_key):
		return false
	if info.has("class") and str(info["class"]) != str(character.get("class", "")):
		return false
	inventory.remove_at(index)
	var equipment: Dictionary = active_equipment()
	var previous = equipment.get(slot_key)
	if typeof(previous) == TYPE_DICTIONARY and not previous.is_empty():
		inventory.append(previous)
	equipment[slot_key] = item
	sync_to_cloud()
	return true


func unequip_slot(slot_key: String) -> bool:
	if not EQUIP_SLOTS.has(slot_key):
		return false
	var equipment: Dictionary = active_equipment()
	var item = equipment.get(slot_key)
	if typeof(item) != TYPE_DICTIONARY or item.is_empty():
		return false
	equipment[slot_key] = null
	active_inventory().append(item)
	sync_to_cloud()
	return true


## 잡화상인 구매 처리.
func buy_item(item_id: String) -> Dictionary:
	if not ITEM_INFO.has(item_id):
		return {"ok": false, "error": "판매하지 않는 상품입니다."}
	var price: int = int(item_info(item_id).get("price", 0))
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	if int(character.get("gold", 0)) < price:
		return {"ok": false, "error": "골드가 부족합니다."}
	if not inventory_can_accept(item_id):
		return {"ok": false, "error": "가방이 가득 찼습니다. (최대 %d칸)" % active_bag_capacity()}
	character["gold"] = int(character.get("gold", 0)) - price
	_add_item_to_list(active_inventory(), item_id, 1)
	sync_to_cloud()
	return {"ok": true, "error": "", "price": price}


func partner_state(partner_name: String) -> Dictionary:
	if trade_partners.has(partner_name):
		return trade_partners[partner_name]
	return {}


## 실제 접속자(원격 플레이어) 프로필을 1:1 거래 · 정보 보기용 상대 상태로 등록/갱신한다.
## 가짜 AI 모험가를 만들어 내지 않고, 프레즌스 동기화로 들어온 실제 유저 정보만 받는다.
func register_online_player(data: Dictionary) -> Dictionary:
	var nickname: String = str(data.get("name", "")).strip_edges()
	if nickname == "":
		return {}
	var state: Dictionary = trade_partners.get(nickname, {})
	if state.is_empty():
		var class_id: String = str(data.get("class", "warrior"))
		state = {
			"name": nickname,
			"gold": maxi(0, int(data.get("gold", 0))),
			"greeting": str(data.get("greeting", "지금 접속 중인 모험가입니다.")),
			"inventory": [],
			"stats": default_stats_for(class_id),
		}
		for entry in data.get("items", []):
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = make_item(str(entry.get("id", "")), int(entry.get("count", 1)))
			if not item.is_empty():
				state["inventory"].append(item)
		var given_stats = data.get("stats", null)
		if typeof(given_stats) == TYPE_DICTIONARY:
			var merged_stats: Dictionary = state["stats"].duplicate(true)
			for stat_key in STAT_ORDER:
				if given_stats.has(stat_key):
					merged_stats[stat_key] = int(given_stats[stat_key])
			state["stats"] = merged_stats
	state["account_id"] = str(data.get("account_id", state.get("account_id", "")))
	state["class"] = str(data.get("class", state.get("class", "")))
	state["gender"] = str(data.get("gender", state.get("gender", "male")))
	state["hair_style"] = str(data.get("hair_style", state.get("hair_style", "")))
	state["hair_color"] = str(data.get("hair_color", state.get("hair_color", "")))
	state["level"] = maxi(1, int(data.get("level", state.get("level", 1))))
	state["pk_status"] = normalized_pk_status(str(data.get("pk_status", state.get("pk_status", PK_STATUS_NORMAL))))
	state["online"] = true
	state["remote"] = true
	trade_partners[nickname] = state
	return state


## 접속이 끊긴(프레즌스에서 사라진) 원격 플레이어의 거래 프로필을 정리한다.
func unregister_online_player(nickname: String) -> void:
	if nickname == "":
		return
	if trade_partners.has(nickname) and bool(trade_partners[nickname].get("remote", false)):
		trade_partners.erase(nickname)


## 1:1 거래 실행 — 양쪽의 골드와 아이템을 실제로 교환한다.
func execute_trade(partner_name: String, my_gold_offer: int, my_uids: Array, partner_gold_offer: int, partner_uids: Array) -> Dictionary:
	var character: Dictionary = active_character()
	var partner: Dictionary = partner_state(partner_name)
	if character.is_empty() or partner.is_empty():
		return {"ok": false, "error": "거래 상대를 찾을 수 없습니다."}
	if my_gold_offer < 0 or partner_gold_offer < 0:
		return {"ok": false, "error": "골드 금액이 올바르지 않습니다."}
	if my_gold_offer > int(character.get("gold", 0)):
		return {"ok": false, "error": "보유 골드가 부족합니다."}
	if partner_gold_offer > int(partner.get("gold", 0)):
		return {"ok": false, "error": "상대방의 골드가 부족합니다."}
	var my_inventory: Array = active_inventory()
	var partner_inventory: Array = partner["inventory"]
	for uid in my_uids:
		if find_item_index(my_inventory, int(uid)) < 0:
			return {"ok": false, "error": "올린 아이템을 가방에서 찾을 수 없습니다."}
	for uid in partner_uids:
		if find_item_index(partner_inventory, int(uid)) < 0:
			return {"ok": false, "error": "상대방의 아이템을 찾을 수 없습니다."}
	var my_items: Array = []
	for uid in my_uids:
		my_items.append(remove_item_by_uid(my_inventory, int(uid)))
	var partner_items: Array = []
	for uid in partner_uids:
		partner_items.append(remove_item_by_uid(partner_inventory, int(uid)))
	for item in my_items:
		_append_item_to_list(partner_inventory, item)
	for item in partner_items:
		_append_item_to_list(my_inventory, item)
	character["gold"] = int(character.get("gold", 0)) - my_gold_offer + partner_gold_offer
	partner["gold"] = int(partner.get("gold", 0)) - partner_gold_offer + my_gold_offer
	sync_to_cloud()
	return {
		"ok": true,
		"error": "",
		"my_gold": int(character["gold"]),
		"partner_gold": int(partner["gold"]),
		"moved_to_partner": my_items,
		"moved_to_me": partner_items,
	}
