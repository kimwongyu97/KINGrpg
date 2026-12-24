extends Node

const CloudSaveScript := preload("res://scripts/CloudSave.gd")
const SkillDataScript := preload("res://scripts/SkillData.gd")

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

## ---------------------------------------------------------------------------
## v18 직업별 스킬 — 21종(직업당 7개) · 스킬북 습득 · 1~4단 · 슬롯 2페이지(8칸)
## ---------------------------------------------------------------------------
## 스킬 정의·밸런스·설명은 scripts/SkillDataScript.gd 한 곳에 모은다(SkillDataScript.DEFS · SkillDataScript.BALANCE).
## 모든 스킬은 스킬북 아이템으로만 배워지며, 패시브 스킬은 슬롯 없이 즉시 자동 적용된다.
## 스킬 슬롯은 4칸 단위 페이지 × 2페이지 = 8칸(액티브 스킬은 슬롯 1개씩, 소모품은 슬롯에 끼워 우선 사용).
const SKILL_PAGE_SIZE := 4
const SKILL_PAGE_COUNT := 2
const SKILL_SLOT_COUNT := SKILL_PAGE_SIZE * SKILL_PAGE_COUNT
var SKILL_DEFS: Dictionary = SkillDataScript.DEFS
const STARTER_SKILLBOOK := {"warrior": "skillbook_slash_t1", "ranger": "skillbook_double_shot_t1", "mage": "skillbook_fireball_t1"}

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
## 9칸 장비 — 직업별 보조 칸(offhand) 라벨만 달라진다.
## 전사: 무기·방패·투구·갑옷·장갑·신발·반지·목걸이·벨트
## 궁수: 무기·화살통·투구·갑옷·장갑·신발·반지·목걸이·벨트
## 법사: 무기·보주·투구·갑옷·장갑·신발·반지·목걸이·벨트
const EQUIP_SLOTS := ["weapon", "offhand", "helmet", "armor", "gloves", "boots", "ring", "necklace", "belt"]
const EQUIP_SLOT_LABELS := {
	"weapon": "무기",
	"offhand": "보조",
	"helmet": "투구",
	"armor": "갑옷",
	"gloves": "장갑",
	"boots": "신발",
	"ring": "반지",
	"necklace": "목걸이",
	"belt": "벨트",
}
## 직업별 보조 칸 라벨 — 전사/노비스 방패 · 궁수 화살통 · 법사 보주.
const OFFHAND_SLOT_LABELS := {"warrior": "방패", "novice": "방패", "ranger": "화살통", "mage": "보주"}
## 공격력에 합산되는 장비 칸 — 무기 + 보조 + 장갑 + 벨트 + 반지.
const ATTACK_BONUS_SLOTS := ["weapon", "offhand", "gloves", "belt", "ring"]
## 방어력에 합산되는 장비 칸 — 투구·갑옷·장갑·신발·벨트·보조·반지·목걸이.
const DEFENSE_BONUS_SLOTS := ["offhand", "helmet", "armor", "gloves", "boots", "belt", "necklace", "ring"]
## 무기(검·활·지팡이)를 뺀 나머지 장비 칸 — 방어구 강화 성공률 표를 적용한다.
const ARMOR_ENHANCE_SLOTS := ["offhand", "helmet", "armor", "gloves", "boots", "ring", "necklace", "belt"]
## 장비 요구 레벨 단계 — 사용자 지정: 5 · 10 · 20 · 30 · 40 · 48 (시작 장비는 Lv.1).
const EQUIP_REQ_LEVEL_TIERS := [5, 10, 20, 30, 40, 48]
## 강화 성공률 — 사용자 지정 표.
## 무기: +1~+6 100% · +7 30% · +8 15% · +9 이상 10% 고정.
## 방어구(투구·갑옷·장갑·신발·벨트·보조·반지·목걸이): +1~+4 100% · +5 30% · +6 15% · +7 이상 10% 고정.
const WEAPON_ENHANCE_SAFE_MAX := 6
const ARMOR_ENHANCE_SAFE_MAX := 4
const WEAPON_ENHANCE_RATES := {7: 0.30, 8: 0.15}
const WEAPON_ENHANCE_HIGH_RATE := 0.10
const ARMOR_ENHANCE_RATES := {5: 0.30, 6: 0.15}
const ARMOR_ENHANCE_HIGH_RATE := 0.10
## TWOM(아이모) 공식 강화 스케일링 — 사용자 제공.
## · 무기(전사/궁수): 0~6강 +11%/강 · 7강+ +22%/강 (2배 성장) → +6 66% · +7 88% · +8 110% · +9 132% · +10 154%
## · 무기(법사 지팡이): 요구 레벨(티어)별 1~6강 +14%~23%/강 · 7강+ 2배
## · 방어구(무기를 제외한 모든 장비): 1~4강 +10%/강 · 5강+ +20%/강
##   실효 스탯 = 기본값 × (1 + 강화 % / 100)
const WEAPON_ENHANCE_PCT_PER_LEVEL := 11.0
const WEAPON_ENHANCE_PCT_PER_LEVEL_HIGH := 22.0
const ARMOR_ENHANCE_PCT_PER_LEVEL := 10.0
const ARMOR_ENHANCE_PCT_PER_LEVEL_HIGH := 20.0
const MAGE_STAFF_ENHANCE_PCT_BY_REQ := {1: 14.0, 5: 15.0, 10: 16.0, 20: 18.0, 30: 20.0, 40: 22.0, 48: 23.0}
## 이전 저장(레거시) 부위 키 → 새 9칸 부위 키.
const LEGACY_SLOT_MIGRATION := {
	"hat": "helmet",
	"top": "armor",
	"bottom": "armor",
	"glove": "gloves",
	"shoes": "boots",
	"cape": "necklace",
	"ring1": "ring",
	"ring2": "ring",
}
## 이전 아이템 ID → 새 아이템 ID (초보 망토 → 나무 목걸이).
const LEGACY_ITEM_MIGRATION := {
	"traveler_cape": "wood_necklace",
}

## 아이템 종류(부위) 라벨 — 아이템 정보 패널 표시용.
const ITEM_SLOT_LABELS := {
	"consumable": "소모품",
	"skillbook": "스킬북",
	"weapon": "무기",
	"offhand": "보조 장비",
	"helmet": "투구",
	"armor": "갑옷",
	"gloves": "장갑",
	"boots": "신발",
	"ring": "반지",
	"necklace": "목걸이",
	"belt": "벨트",
	"misc": "기타",
}

## 장비 등급(출처) — 이름 색: 상점·기본(흰색) · 몬스터 드랍(초록) · 희귀(파랑) · 유니크(보라) · 전설(검붉은색).
const ITEM_GRADE_NORMAL := "normal"
const ITEM_GRADE_UNCOMMON := "uncommon"
const ITEM_GRADE_RARE := "rare"
const ITEM_GRADE_UNIQUE := "unique"
const ITEM_GRADE_LEGENDARY := "legendary"
const ITEM_GRADE_ORDER := ["normal", "uncommon", "rare", "unique", "legendary"]
const ITEM_GRADE_LABELS := {"normal": "일반", "uncommon": "고급", "rare": "희귀", "unique": "유니크", "legendary": "전설"}
## 어두운 배경(상점 · 대장장이 · 채팅 드랍 로그) 위 장비 이름 색 — 사용자 지정.
const ITEM_GRADE_COLORS := {
	"normal": Color(0.95, 0.96, 0.98, 1.0),
	"uncommon": Color(0.35, 0.92, 0.45, 1.0),
	"rare": Color(0.35, 0.68, 1.0, 1.0),
	"unique": Color(0.75, 0.40, 1.0, 1.0),
	"legendary": Color(0.78, 0.12, 0.18, 1.0),
}
## 밝은 카드 배경(가방 · 장착 칸 · 정보 패널) 위에서 읽히는 같은 계열의 어두운 색.
const ITEM_GRADE_COLORS_LIGHT := {
	"normal": Color(0.12, 0.18, 0.34, 1.0),
	"uncommon": Color(0.06, 0.52, 0.22, 1.0),
	"rare": Color(0.08, 0.36, 0.84, 1.0),
	"unique": Color(0.44, 0.14, 0.82, 1.0),
	"legendary": Color(0.52, 0.05, 0.11, 1.0),
}
## 채팅 드랍 로그용 RichTextLabel 색상(html rgb).
const ITEM_GRADE_BBCODE := {
	"normal": "f2f4fb",
	"uncommon": "59eb73",
	"rare": "59adff",
	"unique": "bf66ff",
	"legendary": "c71f2e",
}
## 잡화상인 판매 목록 — 소모품 + 상점 전용 normal 등급 장비 (Lv.1·5·10·20 · 무기·투구·갑옷·장갑·신발 5부위 × 3직업 = 60종).
## 상점 장비는 같은 티어의 uncommon(고급) 보스 드랍 장비보다 항상 약하다. uncommon 장비는 상점에서 팔지 않는다.
## 보조(방패·화살통·보주)는 전 티어 대장장이 [제작] 전용, Lv.30·40 장비는 사냥터 제작상인 전용, Lv.48 장비는 11~12구역 보스 전용 드랍이다.
const SHOP_ITEM_IDS := [
	"potion_hp", "potion_mp",
	# Lv.1 직업 전용 normal 장비 (15종 = 5부위 × 3직업)
	"starter_sword", "starter_bow", "starter_staff", "cloth_hat", "ranger_helm_1", "mage_helm_1", "cloth_top", "ranger_armor_1", "mage_armor_1", "iron_glove", "ranger_gloves_1", "mage_gloves_1", "leather_shoes", "ranger_boots_1", "mage_boots_1",
	# Lv.5 직업 전용 normal 장비 (15종 = 5부위 × 3직업)
	"steel_sword", "hunter_bow", "oak_staff", "warrior_helm_5", "leather_cap", "mage_helm_5", "warrior_armor_5", "leather_armor", "mage_armor_5", "warrior_gloves_5", "leather_gloves", "mage_gloves_5", "warrior_boots_5", "traveler_boots", "mage_boots_5",
	# Lv.10 직업 전용 normal 장비 (15종 = 5부위 × 3직업)
	"warrior_sword_10", "ranger_bow_10", "mage_staff_10", "warrior_helm_10", "ranger_helm_10", "mage_helm_10", "warrior_armor_10", "ranger_armor_10", "mage_armor_10", "warrior_gloves_10", "ranger_gloves_10", "mage_gloves_10", "warrior_boots_10", "ranger_boots_10", "mage_boots_10",
	# Lv.20 직업 전용 normal 장비 (15종 = 5부위 × 3직업)
	"warrior_sword_20", "ranger_bow_20", "mage_staff_20", "warrior_helm_20", "ranger_helm_20", "mage_helm_20", "warrior_armor_20", "ranger_armor_20", "mage_armor_20", "warrior_gloves_20", "ranger_gloves_20", "mage_gloves_20", "warrior_boots_20", "ranger_boots_20", "mage_boots_20",
]
## 최대 강화 실패 증발 안내 등 대장장이용 규칙 문자열은 Town.gd 와 GDD 참조.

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

## 직업별 시작 장비 — 6개 전투 부위(무기·보조·투구·갑옷·장갑·신발)는 모두 직업 전용이다.
## 시작 시 무기·갑옷·신발을 착용하고, 장갑·투구는 가방에 들어 있다. 보조(방패·화살통·보주)는 시작 장비에 없고 Lv.1부터 대장장이 [제작]으로 만든다.
const STARTER_GEAR := {
	"warrior": {"weapon": "starter_sword", "helmet": "cloth_hat", "armor": "cloth_top", "gloves": "iron_glove", "boots": "leather_shoes"},
	"ranger": {"weapon": "starter_bow", "helmet": "ranger_helm_1", "armor": "ranger_armor_1", "gloves": "ranger_gloves_1", "boots": "ranger_boots_1"},
	"mage": {"weapon": "starter_staff", "helmet": "mage_helm_1", "armor": "mage_armor_1", "gloves": "mage_gloves_1", "boots": "mage_boots_1"},
}
const ITEM_INFO := {
	"potion_hp": {"name": "체력 물약", "slot": "consumable", "stackable": true, "tier": "일반", "desc": "HP 50 회복", "effect": {"hp": 50}, "flavor": "붉게 빚어낸 체력 회복 물약. 한 병 마시면 상처가 아물고 기력이 돌아온다.", "price": 80, "color": Color(0.86, 0.27, 0.3, 1)},
	"potion_mp": {"name": "마력 물약", "slot": "consumable", "stackable": true, "tier": "일반", "desc": "MP 30 회복", "effect": {"mp": 30}, "flavor": "푸른빛이 감도는 마력 회복 물약. 마나를 채워 마법을 이어 쓸 수 있게 한다.", "price": 100, "color": Color(0.27, 0.5, 0.9, 1)},
	# --- v18 스킬북 — 21종 스킬 × 단계(1~4단 · 1·5레벨 스킬만 4단) = 69종. 획득처(드랍·상점·제작)는 미정 — 어디에도 배치하지 않는다 ---
	"skillbook_slash_t1": {"name": "슬래시 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "slash", "skill_tier": 1, "req_level": 1, "desc": "워리어 스킬 · 슬래시 1단 습득 (Lv.1)", "flavor": "앞의 적 하나를 크게 베는 기본기. 슬래시 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_slash_t2": {"name": "슬래시 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "slash", "skill_tier": 2, "req_level": 5, "desc": "워리어 스킬 · 슬래시 2단 습득 (Lv.5)", "flavor": "앞의 적 하나를 크게 베는 기본기. 슬래시 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_slash_t3": {"name": "슬래시 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "slash", "skill_tier": 3, "req_level": 10, "desc": "워리어 스킬 · 슬래시 3단 습득 (Lv.10)", "flavor": "앞의 적 하나를 크게 베는 기본기. 슬래시 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_slash_t4": {"name": "슬래시 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "slash", "skill_tier": 4, "req_level": 35, "desc": "워리어 스킬 · 슬래시 4단 습득 (Lv.35)", "flavor": "앞의 적 하나를 크게 베는 기본기. 슬래시 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_mp_eater_t1": {"name": "MP 이터 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "mp_eater", "skill_tier": 1, "req_level": 5, "desc": "워리어 스킬 · MP 이터 1단 습득 (Lv.5)", "flavor": "스킬 사용 시 마나 대신 체력을 소모한다. MP 이터 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_mp_eater_t2": {"name": "MP 이터 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "mp_eater", "skill_tier": 2, "req_level": 10, "desc": "워리어 스킬 · MP 이터 2단 습득 (Lv.10)", "flavor": "스킬 사용 시 마나 대신 체력을 소모한다. MP 이터 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_mp_eater_t3": {"name": "MP 이터 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "mp_eater", "skill_tier": 3, "req_level": 15, "desc": "워리어 스킬 · MP 이터 3단 습득 (Lv.15)", "flavor": "스킬 사용 시 마나 대신 체력을 소모한다. MP 이터 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_mp_eater_t4": {"name": "MP 이터 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "mp_eater", "skill_tier": 4, "req_level": 35, "desc": "워리어 스킬 · MP 이터 4단 습득 (Lv.35)", "flavor": "스킬 사용 시 마나 대신 체력을 소모한다. MP 이터 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_dash_t1": {"name": "돌진 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "dash", "skill_tier": 1, "req_level": 10, "desc": "워리어 스킬 · 돌진 1단 습득 (Lv.10)", "flavor": "앞으로 달려가 부딪히며 기절시킨다. 돌진 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_dash_t2": {"name": "돌진 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "dash", "skill_tier": 2, "req_level": 15, "desc": "워리어 스킬 · 돌진 2단 습득 (Lv.15)", "flavor": "앞으로 달려가 부딪히며 기절시킨다. 돌진 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_dash_t3": {"name": "돌진 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "dash", "skill_tier": 3, "req_level": 20, "desc": "워리어 스킬 · 돌진 3단 습득 (Lv.20)", "flavor": "앞으로 달려가 부딪히며 기절시킨다. 돌진 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_iron_body_t1": {"name": "아이언 바디 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "iron_body", "skill_tier": 1, "req_level": 15, "desc": "워리어 스킬 · 아이언 바디 1단 습득 (Lv.15)", "flavor": "최대 체력이 증가한다. 아이언 바디 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_iron_body_t2": {"name": "아이언 바디 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "iron_body", "skill_tier": 2, "req_level": 20, "desc": "워리어 스킬 · 아이언 바디 2단 습득 (Lv.20)", "flavor": "최대 체력이 증가한다. 아이언 바디 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_iron_body_t3": {"name": "아이언 바디 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "iron_body", "skill_tier": 3, "req_level": 25, "desc": "워리어 스킬 · 아이언 바디 3단 습득 (Lv.25)", "flavor": "최대 체력이 증가한다. 아이언 바디 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_multi_slash_t1": {"name": "다중 베기 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "multi_slash", "skill_tier": 1, "req_level": 20, "desc": "워리어 스킬 · 다중 베기 1단 습득 (Lv.20)", "flavor": "평타가 여러 마리를 동시에 타격한다. 다중 베기 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_multi_slash_t2": {"name": "다중 베기 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "multi_slash", "skill_tier": 2, "req_level": 25, "desc": "워리어 스킬 · 다중 베기 2단 습득 (Lv.25)", "flavor": "평타가 여러 마리를 동시에 타격한다. 다중 베기 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_multi_slash_t3": {"name": "다중 베기 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "multi_slash", "skill_tier": 3, "req_level": 30, "desc": "워리어 스킬 · 다중 베기 3단 습득 (Lv.30)", "flavor": "평타가 여러 마리를 동시에 타격한다. 다중 베기 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_bloodthirst_t1": {"name": "피의 갈증 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "bloodthirst", "skill_tier": 1, "req_level": 25, "desc": "워리어 스킬 · 피의 갈증 1단 습득 (Lv.25)", "flavor": "잠시 동안 적을 때리면 체력 회복. 피의 갈증 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_bloodthirst_t2": {"name": "피의 갈증 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "bloodthirst", "skill_tier": 2, "req_level": 30, "desc": "워리어 스킬 · 피의 갈증 2단 습득 (Lv.30)", "flavor": "잠시 동안 적을 때리면 체력 회복. 피의 갈증 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_bloodthirst_t3": {"name": "피의 갈증 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "bloodthirst", "skill_tier": 3, "req_level": 35, "desc": "워리어 스킬 · 피의 갈증 3단 습득 (Lv.35)", "flavor": "잠시 동안 적을 때리면 체력 회복. 피의 갈증 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_whirlwind_t1": {"name": "회전 베기 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "whirlwind", "skill_tier": 1, "req_level": 30, "desc": "워리어 스킬 · 회전 베기 1단 습득 (Lv.30)", "flavor": "주위를 한 바퀴 휘두르는 광역 공격. 회전 베기 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_whirlwind_t2": {"name": "회전 베기 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "whirlwind", "skill_tier": 2, "req_level": 35, "desc": "워리어 스킬 · 회전 베기 2단 습득 (Lv.35)", "flavor": "주위를 한 바퀴 휘두르는 광역 공격. 회전 베기 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_whirlwind_t3": {"name": "회전 베기 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "warrior", "skill_id": "whirlwind", "skill_tier": 3, "req_level": 40, "desc": "워리어 스킬 · 회전 베기 3단 습득 (Lv.40)", "flavor": "주위를 한 바퀴 휘두르는 광역 공격. 회전 베기 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.9, 0.42, 0.36, 1)},
	"skillbook_double_shot_t1": {"name": "더블 샷 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "double_shot", "skill_tier": 1, "req_level": 1, "desc": "레인저 스킬 · 더블 샷 1단 습득 (Lv.1)", "flavor": "빠르게 두 발 쏜다. 더블 샷 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_double_shot_t2": {"name": "더블 샷 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "double_shot", "skill_tier": 2, "req_level": 5, "desc": "레인저 스킬 · 더블 샷 2단 습득 (Lv.5)", "flavor": "빠르게 두 발 쏜다. 더블 샷 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_double_shot_t3": {"name": "더블 샷 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "double_shot", "skill_tier": 3, "req_level": 10, "desc": "레인저 스킬 · 더블 샷 3단 습득 (Lv.10)", "flavor": "빠르게 두 발 쏜다. 더블 샷 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_double_shot_t4": {"name": "더블 샷 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "double_shot", "skill_tier": 4, "req_level": 35, "desc": "레인저 스킬 · 더블 샷 4단 습득 (Lv.35)", "flavor": "빠르게 두 발 쏜다. 더블 샷 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_ankle_shot_t1": {"name": "발목 사격 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "ankle_shot", "skill_tier": 1, "req_level": 5, "desc": "레인저 스킬 · 발목 사격 1단 습득 (Lv.5)", "flavor": "적을 느려지게 한다. 발목 사격 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_ankle_shot_t2": {"name": "발목 사격 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "ankle_shot", "skill_tier": 2, "req_level": 10, "desc": "레인저 스킬 · 발목 사격 2단 습득 (Lv.10)", "flavor": "적을 느려지게 한다. 발목 사격 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_ankle_shot_t3": {"name": "발목 사격 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "ankle_shot", "skill_tier": 3, "req_level": 15, "desc": "레인저 스킬 · 발목 사격 3단 습득 (Lv.15)", "flavor": "적을 느려지게 한다. 발목 사격 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_ankle_shot_t4": {"name": "발목 사격 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "ankle_shot", "skill_tier": 4, "req_level": 35, "desc": "레인저 스킬 · 발목 사격 4단 습득 (Lv.35)", "flavor": "적을 느려지게 한다. 발목 사격 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_stun_shot_t1": {"name": "스턴 샷 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "stun_shot", "skill_tier": 1, "req_level": 10, "desc": "레인저 스킬 · 스턴 샷 1단 습득 (Lv.10)", "flavor": "적을 완전 스턴 상태로 만든다. 스턴 샷 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_stun_shot_t2": {"name": "스턴 샷 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "stun_shot", "skill_tier": 2, "req_level": 15, "desc": "레인저 스킬 · 스턴 샷 2단 습득 (Lv.15)", "flavor": "적을 완전 스턴 상태로 만든다. 스턴 샷 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_stun_shot_t3": {"name": "스턴 샷 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "stun_shot", "skill_tier": 3, "req_level": 20, "desc": "레인저 스킬 · 스턴 샷 3단 습득 (Lv.20)", "flavor": "적을 완전 스턴 상태로 만든다. 스턴 샷 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_weak_point_t1": {"name": "급소 간파 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "weak_point", "skill_tier": 1, "req_level": 15, "desc": "레인저 스킬 · 급소 간파 1단 습득 (Lv.15)", "flavor": "크리티컬 확률이 증가한다. 급소 간파 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_weak_point_t2": {"name": "급소 간파 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "weak_point", "skill_tier": 2, "req_level": 20, "desc": "레인저 스킬 · 급소 간파 2단 습득 (Lv.20)", "flavor": "크리티컬 확률이 증가한다. 급소 간파 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_weak_point_t3": {"name": "급소 간파 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "weak_point", "skill_tier": 3, "req_level": 25, "desc": "레인저 스킬 · 급소 간파 3단 습득 (Lv.25)", "flavor": "크리티컬 확률이 증가한다. 급소 간파 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_wind_blessing_t1": {"name": "바람의 가호 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "wind_blessing", "skill_tier": 1, "req_level": 20, "desc": "레인저 스킬 · 바람의 가호 1단 습득 (Lv.20)", "flavor": "일정 시간 방어력이 증가한다. 바람의 가호 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_wind_blessing_t2": {"name": "바람의 가호 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "wind_blessing", "skill_tier": 2, "req_level": 25, "desc": "레인저 스킬 · 바람의 가호 2단 습득 (Lv.25)", "flavor": "일정 시간 방어력이 증가한다. 바람의 가호 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_wind_blessing_t3": {"name": "바람의 가호 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "wind_blessing", "skill_tier": 3, "req_level": 30, "desc": "레인저 스킬 · 바람의 가호 3단 습득 (Lv.30)", "flavor": "일정 시간 방어력이 증가한다. 바람의 가호 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_poison_arrow_t1": {"name": "독화살 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "poison_arrow", "skill_tier": 1, "req_level": 25, "desc": "레인저 스킬 · 독화살 1단 습득 (Lv.25)", "flavor": "맞으면 일정 시간 중독 지속 피해. 독화살 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_poison_arrow_t2": {"name": "독화살 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "poison_arrow", "skill_tier": 2, "req_level": 30, "desc": "레인저 스킬 · 독화살 2단 습득 (Lv.30)", "flavor": "맞으면 일정 시간 중독 지속 피해. 독화살 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_poison_arrow_t3": {"name": "독화살 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "poison_arrow", "skill_tier": 3, "req_level": 35, "desc": "레인저 스킬 · 독화살 3단 습득 (Lv.35)", "flavor": "맞으면 일정 시간 중독 지속 피해. 독화살 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_follow_up_t1": {"name": "연속 사격 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "follow_up", "skill_tier": 1, "req_level": 30, "desc": "레인저 스킬 · 연속 사격 1단 습득 (Lv.30)", "flavor": "평타 시 가끔 화살 한 발 더. 연속 사격 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_follow_up_t2": {"name": "연속 사격 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "follow_up", "skill_tier": 2, "req_level": 35, "desc": "레인저 스킬 · 연속 사격 2단 습득 (Lv.35)", "flavor": "평타 시 가끔 화살 한 발 더. 연속 사격 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_follow_up_t3": {"name": "연속 사격 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "ranger", "skill_id": "follow_up", "skill_tier": 3, "req_level": 40, "desc": "레인저 스킬 · 연속 사격 3단 습득 (Lv.40)", "flavor": "평타 시 가끔 화살 한 발 더. 연속 사격 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.4, 0.72, 0.44, 1)},
	"skillbook_fireball_t1": {"name": "파이어볼 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fireball", "skill_tier": 1, "req_level": 1, "desc": "메이지 스킬 · 파이어볼 1단 습득 (Lv.1)", "flavor": "가장 가까운 적에게 불덩이를 날린다. 파이어볼 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fireball_t2": {"name": "파이어볼 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fireball", "skill_tier": 2, "req_level": 5, "desc": "메이지 스킬 · 파이어볼 2단 습득 (Lv.5)", "flavor": "가장 가까운 적에게 불덩이를 날린다. 파이어볼 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fireball_t3": {"name": "파이어볼 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fireball", "skill_tier": 3, "req_level": 10, "desc": "메이지 스킬 · 파이어볼 3단 습득 (Lv.10)", "flavor": "가장 가까운 적에게 불덩이를 날린다. 파이어볼 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fireball_t4": {"name": "파이어볼 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fireball", "skill_tier": 4, "req_level": 35, "desc": "메이지 스킬 · 파이어볼 4단 습득 (Lv.35)", "flavor": "가장 가까운 적에게 불덩이를 날린다. 파이어볼 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_flame_bind_t1": {"name": "화염 속박 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "flame_bind", "skill_tier": 1, "req_level": 5, "desc": "메이지 스킬 · 화염 속박 1단 습득 (Lv.5)", "flavor": "상대방을 못 움직이게 한다. 화염 속박 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_flame_bind_t2": {"name": "화염 속박 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "flame_bind", "skill_tier": 2, "req_level": 10, "desc": "메이지 스킬 · 화염 속박 2단 습득 (Lv.10)", "flavor": "상대방을 못 움직이게 한다. 화염 속박 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_flame_bind_t3": {"name": "화염 속박 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "flame_bind", "skill_tier": 3, "req_level": 15, "desc": "메이지 스킬 · 화염 속박 3단 습득 (Lv.15)", "flavor": "상대방을 못 움직이게 한다. 화염 속박 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_flame_bind_t4": {"name": "화염 속박 스킬북 (4단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "flame_bind", "skill_tier": 4, "req_level": 35, "desc": "메이지 스킬 · 화염 속박 4단 습득 (Lv.35)", "flavor": "상대방을 못 움직이게 한다. 화염 속박 4단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_teleport_t1": {"name": "텔레포트 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "teleport", "skill_tier": 1, "req_level": 10, "desc": "메이지 스킬 · 텔레포트 1단 습득 (Lv.10)", "flavor": "짧은 거리 순간이동. 텔레포트 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_teleport_t2": {"name": "텔레포트 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "teleport", "skill_tier": 2, "req_level": 15, "desc": "메이지 스킬 · 텔레포트 2단 습득 (Lv.15)", "flavor": "짧은 거리 순간이동. 텔레포트 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_teleport_t3": {"name": "텔레포트 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "teleport", "skill_tier": 3, "req_level": 20, "desc": "메이지 스킬 · 텔레포트 3단 습득 (Lv.20)", "flavor": "짧은 거리 순간이동. 텔레포트 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_mana_spring_t1": {"name": "마력의 샘 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "mana_spring", "skill_tier": 1, "req_level": 15, "desc": "메이지 스킬 · 마력의 샘 1단 습득 (Lv.15)", "flavor": "최대 마나가 증가한다. 마력의 샘 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_mana_spring_t2": {"name": "마력의 샘 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "mana_spring", "skill_tier": 2, "req_level": 20, "desc": "메이지 스킬 · 마력의 샘 2단 습득 (Lv.20)", "flavor": "최대 마나가 증가한다. 마력의 샘 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_mana_spring_t3": {"name": "마력의 샘 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "mana_spring", "skill_tier": 3, "req_level": 25, "desc": "메이지 스킬 · 마력의 샘 3단 습득 (Lv.25)", "flavor": "최대 마나가 증가한다. 마력의 샘 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fire_ring_t1": {"name": "화염의 고리 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fire_ring", "skill_tier": 1, "req_level": 20, "desc": "메이지 스킬 · 화염의 고리 1단 습득 (Lv.20)", "flavor": "몸 주변을 맴도는 화염구. 화염의 고리 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fire_ring_t2": {"name": "화염의 고리 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fire_ring", "skill_tier": 2, "req_level": 25, "desc": "메이지 스킬 · 화염의 고리 2단 습득 (Lv.25)", "flavor": "몸 주변을 맴도는 화염구. 화염의 고리 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_fire_ring_t3": {"name": "화염의 고리 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "fire_ring", "skill_tier": 3, "req_level": 30, "desc": "메이지 스킬 · 화염의 고리 3단 습득 (Lv.30)", "flavor": "몸 주변을 맴도는 화염구. 화염의 고리 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_barrier_t1": {"name": "배리어 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "barrier", "skill_tier": 1, "req_level": 25, "desc": "메이지 스킬 · 배리어 1단 습득 (Lv.25)", "flavor": "일정량의 데미지를 흡수하는 보호막. 배리어 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_barrier_t2": {"name": "배리어 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "barrier", "skill_tier": 2, "req_level": 30, "desc": "메이지 스킬 · 배리어 2단 습득 (Lv.30)", "flavor": "일정량의 데미지를 흡수하는 보호막. 배리어 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_barrier_t3": {"name": "배리어 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "barrier", "skill_tier": 3, "req_level": 35, "desc": "메이지 스킬 · 배리어 3단 습득 (Lv.35)", "flavor": "일정량의 데미지를 흡수하는 보호막. 배리어 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_meteor_t1": {"name": "메테오 스킬북 (1단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "meteor", "skill_tier": 1, "req_level": 30, "desc": "메이지 스킬 · 메테오 1단 습득 (Lv.30)", "flavor": "하늘에서 큰 화염 덩어리가 떨어져 넓게 터진다. 메테오 1단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_meteor_t2": {"name": "메테오 스킬북 (2단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "meteor", "skill_tier": 2, "req_level": 35, "desc": "메이지 스킬 · 메테오 2단 습득 (Lv.35)", "flavor": "하늘에서 큰 화염 덩어리가 떨어져 넓게 터진다. 메테오 2단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	"skillbook_meteor_t3": {"name": "메테오 스킬북 (3단)", "slot": "skillbook", "stackable": true, "tier": "일반", "class": "mage", "skill_id": "meteor", "skill_tier": 3, "req_level": 40, "desc": "메이지 스킬 · 메테오 3단 습득 (Lv.40)", "flavor": "하늘에서 큰 화염 덩어리가 떨어져 넓게 터진다. 메테오 3단을 익힐 수 있는 기술서. 가방에서 사용하면 배우거나 더 높은 단으로 올라간다.", "price": 0, "color": Color(0.92, 0.56, 0.22, 1)},
	# --- v14 직업 전용 장비 카탈로그 — 상점 normal Lv.1·5·10·20·30·40·48 (전사·궁수·법사 전용) ---
	# weapon — normal 상점 장비
	"starter_sword": {"name": "초보자의 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 4}, "desc": "공격 +4", "flavor": "초보 모험가에게 어울리는 소박한 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 350, "color": Color(0.95, 0.96, 0.98, 1)},
	"steel_sword": {"name": "강철 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 10}, "desc": "공격 +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 900, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_sword_10": {"name": "견습 기사의 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"atk": 15}, "desc": "공격 +15", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 2000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_sword_20": {"name": "중갑 기사의 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"atk": 24}, "desc": "공격 +24", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 5000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_sword_30": {"name": "왕국 기사의 대검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"atk": 35}, "desc": "공격 +35", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 10000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_sword_40": {"name": "철벽 기사의 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"atk": 48}, "desc": "공격 +48", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_sword_48": {"name": "기사왕의 성검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"atk": 62}, "desc": "공격 +62", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 32000, "color": Color(0.95, 0.96, 0.98, 1)},
	"starter_bow": {"name": "초보자의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 3}, "desc": "공격 +3", "flavor": "초보 모험가에게 어울리는 소박한 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 350, "color": Color(0.95, 0.96, 0.98, 1)},
	"hunter_bow": {"name": "사냥꾼의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 9}, "desc": "공격 +9", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 900, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_bow_10": {"name": "견습 사냥꾼의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"atk": 14}, "desc": "공격 +14", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 2000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_bow_20": {"name": "바람 추적자의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"atk": 22}, "desc": "공격 +22", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 5000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_bow_30": {"name": "폭풍 사냥꾼의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"atk": 32}, "desc": "공격 +32", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 10000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_bow_40": {"name": "유성 추적자의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"atk": 44}, "desc": "공격 +44", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_bow_48": {"name": "천공의 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"atk": 56}, "desc": "공격 +56", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 32000, "color": Color(0.95, 0.96, 0.98, 1)},
	"starter_staff": {"name": "초보자의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 4}, "desc": "공격 +4", "flavor": "초보 모험가에게 어울리는 소박한 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 350, "color": Color(0.95, 0.96, 0.98, 1)},
	"oak_staff": {"name": "참나무 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 10}, "desc": "공격 +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 900, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_staff_10": {"name": "견습 마법사의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"atk": 15}, "desc": "공격 +15", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 2000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_staff_20": {"name": "비전 마법사의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"atk": 24}, "desc": "공격 +24", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 5000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_staff_30": {"name": "대마법사의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"atk": 34}, "desc": "공격 +34", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 10000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_staff_40": {"name": "현자의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"atk": 47}, "desc": "공격 +47", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_staff_48": {"name": "성광의 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"atk": 60}, "desc": "공격 +60", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 32000, "color": Color(0.95, 0.96, 0.98, 1)},
	# offhand — normal 상점 장비
	"oak_shield": {"name": "나무 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 3}, "desc": "방어 +3", "flavor": "초보 모험가에게 어울리는 소박한 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 300, "color": Color(0.95, 0.96, 0.98, 1)},
	"sturdy_shield": {"name": "단단한 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 6, "hp": 10}, "desc": "방어 +6 · HP +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_shield_10": {"name": "견습 기사의 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 7, "hp": 12}, "desc": "방어 +7 · HP +12", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 1800, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_shield_20": {"name": "중갑 기사의 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 14, "hp": 30}, "desc": "방어 +14 · HP +30", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 4500, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_shield_30": {"name": "왕국 기사의 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 22, "hp": 48}, "desc": "방어 +22 · HP +48", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 9000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_shield_40": {"name": "철벽 기사의 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 32, "hp": 72}, "desc": "방어 +32 · HP +72", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 18000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_shield_48": {"name": "기사왕의 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 44, "hp": 104}, "desc": "방어 +44 · HP +104", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 28000, "color": Color(0.95, 0.96, 0.98, 1)},
	"leather_quiver": {"name": "가죽 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 2}, "desc": "공격 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 300, "color": Color(0.95, 0.96, 0.98, 1)},
	"sturdy_quiver": {"name": "튼튼한 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 5}, "desc": "공격 +5", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_quiver_10": {"name": "견습 사냥꾼의 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"atk": 7}, "desc": "공격 +7", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 1800, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_quiver_20": {"name": "바람 추적자의 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"atk": 12, "dex": 1}, "desc": "공격 +12 · 민첩 +1", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 4500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_quiver_30": {"name": "폭풍 사냥꾼의 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"atk": 18, "dex": 2}, "desc": "공격 +18 · 민첩 +2", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 9000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_quiver_40": {"name": "유성 추적자의 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"atk": 25, "dex": 3}, "desc": "공격 +25 · 민첩 +3", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 18000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_quiver_48": {"name": "천공의 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"atk": 33, "dex": 4}, "desc": "공격 +33 · 민첩 +4", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 28000, "color": Color(0.95, 0.96, 0.98, 1)},
	"apprentice_orb": {"name": "유리 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 2}, "desc": "공격 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 300, "color": Color(0.95, 0.96, 0.98, 1)},
	"crystal_shard_orb": {"name": "수정 조각 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 5, "mp": 10}, "desc": "공격 +5 · MP +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_orb_10": {"name": "견습 마법사의 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"atk": 7, "mp": 14}, "desc": "공격 +7 · MP +14", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 1800, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_orb_20": {"name": "비전 마법사의 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"atk": 12, "mp": 28}, "desc": "공격 +12 · MP +28", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 4500, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_orb_30": {"name": "대마법사의 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"atk": 18, "mp": 46}, "desc": "공격 +18 · MP +46", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 9000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_orb_40": {"name": "현자의 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"atk": 25, "mp": 68}, "desc": "공격 +25 · MP +68", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 18000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_orb_48": {"name": "성광의 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"atk": 33, "mp": 96}, "desc": "공격 +33 · MP +96", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 28000, "color": Color(0.95, 0.96, 0.98, 1)},
	# helmet — normal 상점 장비
	"cloth_hat": {"name": "천 모자", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 250, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_5": {"name": "무쇠 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "hp": 5}, "desc": "방어 +3 · HP +5", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_10": {"name": "견습 기사의 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "hp": 8}, "desc": "방어 +4 · HP +8", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 1400, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_20": {"name": "중갑 기사의 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "hp": 18}, "desc": "방어 +8 · HP +18", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 3500, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_30": {"name": "왕국 기사의 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "hp": 30}, "desc": "방어 +12 · HP +30", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 7000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_40": {"name": "철벽 기사의 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 17, "hp": 45}, "desc": "방어 +17 · HP +45", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 14000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_helm_48": {"name": "기사왕의 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 23, "hp": 60}, "desc": "방어 +23 · HP +60", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 22000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_1": {"name": "낡은 가죽 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 250, "color": Color(0.95, 0.96, 0.98, 1)},
	"leather_cap": {"name": "가죽 모자", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "hp": 5}, "desc": "방어 +3 · HP +5", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_10": {"name": "견습 사냥꾼의 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "hp": 8}, "desc": "방어 +4 · HP +8", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 1400, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_20": {"name": "바람 추적자의 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "hp": 18}, "desc": "방어 +8 · HP +18", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 3500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_30": {"name": "폭풍 사냥꾼의 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "hp": 30}, "desc": "방어 +12 · HP +30", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 7000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_40": {"name": "유성 추적자의 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 17, "hp": 45}, "desc": "방어 +17 · HP +45", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 14000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_helm_48": {"name": "천공의 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 23, "hp": 60}, "desc": "방어 +23 · HP +60", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 22000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_1": {"name": "낡은 마법모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 250, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_5": {"name": "수련생 마법모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "hp": 5}, "desc": "방어 +3 · HP +5", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_10": {"name": "견습 마법사의 모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "hp": 8}, "desc": "방어 +4 · HP +8", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 1400, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_20": {"name": "비전 마법사의 모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "hp": 18}, "desc": "방어 +8 · HP +18", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 3500, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_30": {"name": "대마법사의 모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "hp": 30}, "desc": "방어 +12 · HP +30", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 7000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_40": {"name": "현자의 모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 17, "hp": 45}, "desc": "방어 +17 · HP +45", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 14000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_helm_48": {"name": "성광의 관", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 23, "hp": 60}, "desc": "방어 +23 · HP +60", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 22000, "color": Color(0.95, 0.96, 0.98, 1)},
	# armor — normal 상점 장비
	"cloth_top": {"name": "수련생 상의", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 180, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_5": {"name": "무쇠 판금갑", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_10": {"name": "견습 기사의 갑옷", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 7, "hp": 14}, "desc": "방어 +7 · HP +14", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1700, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_20": {"name": "중갑 기사의 판금갑", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 12, "hp": 28}, "desc": "방어 +12 · HP +28", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 4200, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_30": {"name": "왕국 기사의 판금갑", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 18, "hp": 44}, "desc": "방어 +18 · HP +44", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 8500, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_40": {"name": "철벽 기사의 판금갑", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 25, "hp": 64}, "desc": "방어 +25 · HP +64", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_armor_48": {"name": "기사왕의 판금갑", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 33, "hp": 88}, "desc": "방어 +33 · HP +88", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 26000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_1": {"name": "낡은 가죽 조끼", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 180, "color": Color(0.95, 0.96, 0.98, 1)},
	"leather_armor": {"name": "가죽 갑옷", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_10": {"name": "견습 사냥꾼의 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 7, "hp": 14}, "desc": "방어 +7 · HP +14", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1700, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_20": {"name": "바람 추적자의 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 12, "hp": 28}, "desc": "방어 +12 · HP +28", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 4200, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_30": {"name": "폭풍 사냥꾼의 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 18, "hp": 44}, "desc": "방어 +18 · HP +44", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 8500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_40": {"name": "유성 추적자의 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 25, "hp": 64}, "desc": "방어 +25 · HP +64", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_armor_48": {"name": "천공의 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 33, "hp": 88}, "desc": "방어 +33 · HP +88", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 26000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_1": {"name": "낡은 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 180, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_5": {"name": "수련생 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 800, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_10": {"name": "견습 마법사의 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 7, "hp": 14}, "desc": "방어 +7 · HP +14", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1700, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_20": {"name": "비전 마법사의 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 12, "hp": 28}, "desc": "방어 +12 · HP +28", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 4200, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_30": {"name": "대마법사의 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 18, "hp": 44}, "desc": "방어 +18 · HP +44", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 8500, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_40": {"name": "현자의 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 25, "hp": 64}, "desc": "방어 +25 · HP +64", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_armor_48": {"name": "성광의 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 33, "hp": 88}, "desc": "방어 +33 · HP +88", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 26000, "color": Color(0.95, 0.96, 0.98, 1)},
	# gloves — normal 상점 장비
	"iron_glove": {"name": "무쇠 장갑", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 220, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_5": {"name": "무쇠 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "atk": 1}, "desc": "공격 +1 · 방어 +3", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_10": {"name": "견습 기사의 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "atk": 1}, "desc": "공격 +1 · 방어 +4", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 1300, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_20": {"name": "중갑 기사의 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "atk": 3}, "desc": "공격 +3 · 방어 +8", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 3200, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_30": {"name": "왕국 기사의 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "atk": 5}, "desc": "공격 +5 · 방어 +12", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 6500, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_40": {"name": "철벽 기사의 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 16, "atk": 7}, "desc": "공격 +7 · 방어 +16", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 13000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_gloves_48": {"name": "기사왕의 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 21, "atk": 9}, "desc": "공격 +9 · 방어 +21", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_1": {"name": "낡은 가죽 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 220, "color": Color(0.95, 0.96, 0.98, 1)},
	"leather_gloves": {"name": "가죽 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "atk": 1}, "desc": "공격 +1 · 방어 +3", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_10": {"name": "견습 사냥꾼의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "atk": 1}, "desc": "공격 +1 · 방어 +4", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 1300, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_20": {"name": "바람 추적자의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "atk": 3}, "desc": "공격 +3 · 방어 +8", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 3200, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_30": {"name": "폭풍 사냥꾼의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "atk": 5}, "desc": "공격 +5 · 방어 +12", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 6500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_40": {"name": "유성 추적자의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 16, "atk": 7}, "desc": "공격 +7 · 방어 +16", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 13000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_gloves_48": {"name": "천공의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 21, "atk": 9}, "desc": "공격 +9 · 방어 +21", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_1": {"name": "낡은 천 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "초보 모험가에게 어울리는 소박한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 220, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_5": {"name": "수련생 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 3, "atk": 1}, "desc": "공격 +1 · 방어 +3", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_10": {"name": "견습 마법사의 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 4, "atk": 1}, "desc": "공격 +1 · 방어 +4", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 1300, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_20": {"name": "비전 마법사의 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 8, "atk": 3}, "desc": "공격 +3 · 방어 +8", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 3200, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_30": {"name": "대마법사의 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 12, "atk": 5}, "desc": "공격 +5 · 방어 +12", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 6500, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_40": {"name": "현자의 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 16, "atk": 7}, "desc": "공격 +7 · 방어 +16", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 13000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_gloves_48": {"name": "성광의 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 21, "atk": 9}, "desc": "공격 +9 · 방어 +21", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 20000, "color": Color(0.95, 0.96, 0.98, 1)},
	# boots — normal 상점 장비
	"leather_shoes": {"name": "가죽 신발", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 120, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_5": {"name": "무쇠 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 500, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_10": {"name": "견습 기사의 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 3}, "desc": "방어 +3", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1100, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_20": {"name": "중갑 기사의 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 7, "dex": 1}, "desc": "방어 +7 · 민첩 +1", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 2800, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_30": {"name": "왕국 기사의 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 11, "dex": 2}, "desc": "방어 +11 · 민첩 +2", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 5600, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_40": {"name": "철벽 기사의 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 15, "dex": 3}, "desc": "방어 +15 · 민첩 +3", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 11000, "color": Color(0.95, 0.96, 0.98, 1)},
	"warrior_boots_48": {"name": "기사왕의 철화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 20, "dex": 4}, "desc": "방어 +20 · 민첩 +4", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_1": {"name": "낡은 가죽 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 120, "color": Color(0.95, 0.96, 0.98, 1)},
	"traveler_boots": {"name": "여행자의 부츠", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_10": {"name": "견습 사냥꾼의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 3}, "desc": "방어 +3", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1100, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_20": {"name": "바람 추적자의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 7, "dex": 1}, "desc": "방어 +7 · 민첩 +1", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 2800, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_30": {"name": "폭풍 사냥꾼의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 11, "dex": 2}, "desc": "방어 +11 · 민첩 +2", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 5600, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_40": {"name": "유성 추적자의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 15, "dex": 3}, "desc": "방어 +15 · 민첩 +3", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 11000, "color": Color(0.95, 0.96, 0.98, 1)},
	"ranger_boots_48": {"name": "천공의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 20, "dex": 4}, "desc": "방어 +20 · 민첩 +4", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_1": {"name": "낡은 천 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1}, "desc": "방어 +1", "flavor": "초보 모험가에게 어울리는 소박한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 120, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_5": {"name": "수련생 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 2}, "desc": "방어 +2", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 500, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_10": {"name": "견습 마법사의 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 10, "bonus": {"def": 3}, "desc": "방어 +3", "flavor": "견습을 마친 모험가가 쓰기 좋은 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1100, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_20": {"name": "비전 마법사의 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 20, "bonus": {"def": 7, "dex": 1}, "desc": "방어 +7 · 민첩 +1", "flavor": "숙련된 모험가에게 어울리는 든든한 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 2800, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_30": {"name": "대마법사의 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 30, "bonus": {"def": 11, "dex": 2}, "desc": "방어 +11 · 민첩 +2", "flavor": "정예 모험가만이 다룰 수 있는 중량급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 5600, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_40": {"name": "현자의 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 40, "bonus": {"def": 15, "dex": 3}, "desc": "방어 +15 · 민첩 +3", "flavor": "전장을 휩쓸던 장인의 걸작 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 11000, "color": Color(0.95, 0.96, 0.98, 1)},
	"mage_boots_48": {"name": "성광의 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 48, "bonus": {"def": 20, "dex": 4}, "desc": "방어 +20 · 민첩 +4", "flavor": "전설 속 영웅만이 다룬다는 최강의 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 17000, "color": Color(0.95, 0.96, 0.98, 1)},
	# --- 보스 전용 드랍 장비 (uncommon 고급 · 상점 미판매) — Lv.5 왕슬라임/황금 돼지 · Lv.10 황금 돼지/대왕 멧돼지 ---
	# uncommon Lv.5 보스 드랍 장비
	"warrior_weapon_u5": {"name": "단단한 강철 검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 14}, "desc": "공격 +14", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 1400, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_weapon_u5": {"name": "탄력 있는 사냥 활", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 13}, "desc": "공격 +13", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 1400, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_weapon_u5": {"name": "빛나는 수정 지팡이", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 14}, "desc": "공격 +14", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 1400, "color": Color(0.35, 0.92, 0.45, 1)},
	"warrior_offhand_u5": {"name": "단단한 강철 방패", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 8, "hp": 14}, "desc": "방어 +8 · HP +14", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 1200, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_offhand_u5": {"name": "탄력 있는 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 7, "dex": 1}, "desc": "공격 +7 · 민첩 +1", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 1200, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_offhand_u5": {"name": "빛나는 수정 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 7, "mp": 16}, "desc": "공격 +7 · MP +16", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 1200, "color": Color(0.35, 0.92, 0.45, 1)},
	"warrior_helmet_u5": {"name": "단단한 강철 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 5, "hp": 12}, "desc": "방어 +5 · HP +12", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_helmet_u5": {"name": "탄력 있는 가죽 두건", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 5, "hp": 12}, "desc": "방어 +5 · HP +12", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_helmet_u5": {"name": "빛나는 수정 모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 5, "hp": 12}, "desc": "방어 +5 · HP +12", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"warrior_armor_u5": {"name": "단단한 사슬 갑옷", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 7, "hp": 20}, "desc": "방어 +7 · HP +20", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1100, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_armor_u5": {"name": "탄력 있는 가죽 경갑", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 7, "hp": 20}, "desc": "방어 +7 · HP +20", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1100, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_armor_u5": {"name": "빛나는 수정 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 7, "hp": 20}, "desc": "방어 +7 · HP +20", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 1100, "color": Color(0.35, 0.92, 0.45, 1)},
	"warrior_gloves_u5": {"name": "단단한 강철 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 2, "def": 4}, "desc": "공격 +2 · 방어 +4", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_gloves_u5": {"name": "탄력 있는 가죽 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 2, "def": 4}, "desc": "공격 +2 · 방어 +4", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_gloves_u5": {"name": "빛나는 수정 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"atk": 2, "def": 4}, "desc": "공격 +2 · 방어 +4", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 900, "color": Color(0.35, 0.92, 0.45, 1)},
	"warrior_boots_u5": {"name": "단단한 강철 부츠", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 3, "dex": 1}, "desc": "방어 +3 · 민첩 +1", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 800, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_boots_u5": {"name": "탄력 있는 가죽 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 3, "dex": 1}, "desc": "방어 +3 · 민첩 +1", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 800, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_boots_u5": {"name": "빛나는 수정 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 5, "bonus": {"def": 3, "dex": 1}, "desc": "방어 +3 · 민첩 +1", "flavor": "왕슬라임의 기운이 깃든 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 800, "color": Color(0.35, 0.92, 0.45, 1)},
	# uncommon Lv.10 보스 드랍 장비
	"knight_longsword": {"name": "기사단의 장검", "slot": "weapon", "class": "warrior", "icon": "sword", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 18}, "desc": "공격 +18", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 묵직한 검날이 단단한 위용을 뽐낸다.", "price": 3000, "color": Color(0.35, 0.92, 0.45, 1)},
	"wind_composite_bow": {"name": "바람의 컴포지트 보우", "slot": "weapon", "class": "ranger", "icon": "bow", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 17}, "desc": "공격 +17", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 팽팽한 활시위가 날카로운 울림을 낸다.", "price": 3000, "color": Color(0.35, 0.92, 0.45, 1)},
	"rune_staff": {"name": "룬 스태프", "slot": "weapon", "class": "mage", "icon": "staff", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 18}, "desc": "공격 +18", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 지팡이 끝의 수정이 은은한 마력을 머금고 있다.", "price": 3000, "color": Color(0.35, 0.92, 0.45, 1)},
	"iron_kite_shield": {"name": "철제 카이트 실드", "slot": "offhand", "class": "warrior", "icon": "shield", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 10, "hp": 20}, "desc": "방어 +10 · HP +20", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 두툼한 방패면이 든든하게 몸을 지켜 준다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"feather_quiver": {"name": "깃털 화살통", "slot": "offhand", "class": "ranger", "icon": "quiver", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 8, "dex": 1}, "desc": "공격 +8 · 민첩 +1", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 가지런히 꽂힌 화살이 등 뒤에서 흔들린다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"mana_crystal_orb": {"name": "마력 수정 보주", "slot": "offhand", "class": "mage", "icon": "orb", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 8, "mp": 20}, "desc": "공격 +8 · MP +20", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 둥근 보주 안에서 푸른 빛이 일렁인다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"iron_helmet": {"name": "철제 투구", "slot": "helmet", "class": "warrior", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"chain_armor": {"name": "사슬 갑옷", "slot": "armor", "class": "warrior", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 8, "hp": 20}, "desc": "방어 +8 · HP +20", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"steel_gauntlets": {"name": "강철 건틀릿", "slot": "gloves", "class": "warrior", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 2, "def": 5}, "desc": "공격 +2 · 방어 +5", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"light_battle_boots": {"name": "경량 전투화", "slot": "boots", "class": "warrior", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 4, "dex": 1}, "desc": "방어 +4 · 민첩 +1", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1800, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_helmet_u10": {"name": "매의 가죽 투구", "slot": "helmet", "class": "ranger", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_armor_u10": {"name": "매의 경량 갑옷", "slot": "armor", "class": "ranger", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 8, "hp": 20}, "desc": "방어 +8 · HP +20", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_gloves_u10": {"name": "매의 장갑", "slot": "gloves", "class": "ranger", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 2, "def": 5}, "desc": "공격 +2 · 방어 +5", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"ranger_boots_u10": {"name": "매의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 4, "dex": 1}, "desc": "방어 +4 · 민첩 +1", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1800, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_helmet_u10": {"name": "룬 마법모자", "slot": "helmet", "class": "mage", "icon": "helmet", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 5, "hp": 10}, "desc": "방어 +5 · HP +10", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 머리를 감싸는 투구가 묵직하게 자리한다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_armor_u10": {"name": "룬 로브", "slot": "armor", "class": "mage", "icon": "armor", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 8, "hp": 20}, "desc": "방어 +8 · HP +20", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 몸판을 감싸는 갑옷이 단단하게 버텨 준다.", "price": 2600, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_gloves_u10": {"name": "룬 장갑", "slot": "gloves", "class": "mage", "icon": "gloves", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 2, "def": 5}, "desc": "공격 +2 · 방어 +5", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 손을 감싸는 장비가 생채기를 막아 준다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"mage_boots_u10": {"name": "룬 신발", "slot": "boots", "class": "mage", "icon": "boots", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 4, "dex": 1}, "desc": "방어 +4 · 민첩 +1", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 발걸음을 가볍게 받쳐 주는 신발이다.", "price": 1800, "color": Color(0.35, 0.92, 0.45, 1)},
	# --- 장신구 (제작 전용 · 상점 미판매 · 드랍 없음) — 반지 · 목걸이 · 벨트 normal/uncommon ---
	"copper_ring": {"name": "구리 반지", "slot": "ring", "icon": "ring", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"atk": 1, "hp": 10, "luk": 1, "fire_res": 3}, "desc": "공격 +1 · HP +10 · 행운 +1 · 화염저항 +3", "flavor": "초보 모험가에게 어울리는 소박한 장비. 손가락에 끼우면 은은한 기운이 돈다.", "price": 180, "color": Color(0.95, 0.96, 0.98, 1)},
	"silver_ring": {"name": "은 반지", "slot": "ring", "icon": "ring", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"atk": 1, "hp": 15, "luk": 1, "fire_res": 4}, "desc": "공격 +1 · HP +15 · 행운 +1 · 화염저항 +4", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 손가락에 끼우면 은은한 기운이 돈다.", "price": 500, "color": Color(0.95, 0.96, 0.98, 1)},
	"ruby_ring": {"name": "루비 반지", "slot": "ring", "icon": "ring", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"atk": 2, "luk": 2, "fire_res": 6}, "desc": "공격 +2 · 행운 +2 · 화염저항 +6", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 손가락에 끼우면 은은한 기운이 돈다.", "price": 1800, "color": Color(0.35, 0.92, 0.45, 1)},
	"wood_necklace": {"name": "나무 목걸이", "slot": "necklace", "icon": "necklace", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1, "hp": 10, "mp": 5, "fire_res": 3}, "desc": "방어 +1 · HP +10 · MP +5 · 화염저항 +3", "flavor": "초보 모험가에게 어울리는 소박한 장비. 가슴께에서 반짝이는 장신구다.", "price": 200, "color": Color(0.95, 0.96, 0.98, 1)},
	"bronze_necklace": {"name": "청동 목걸이", "slot": "necklace", "icon": "necklace", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 1, "hp": 10, "mp": 5, "fire_res": 4}, "desc": "방어 +1 · HP +10 · MP +5 · 화염저항 +4", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 가슴께에서 반짝이는 장신구다.", "price": 600, "color": Color(0.95, 0.96, 0.98, 1)},
	"silver_pendant": {"name": "은빛 팬던트", "slot": "necklace", "icon": "necklace", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 2, "hp": 20, "mp": 10, "fire_res": 8}, "desc": "방어 +2 · HP +20 · MP +10 · 화염저항 +8", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 가슴께에서 반짝이는 장신구다.", "price": 2000, "color": Color(0.35, 0.92, 0.45, 1)},
	"leather_belt": {"name": "가죽 벨트", "slot": "belt", "icon": "belt", "tier": "일반", "grade": "normal", "req_level": 1, "bonus": {"def": 1, "hp": 10, "fire_res": 3}, "desc": "방어 +1 · HP +10 · 화염저항 +3", "flavor": "초보 모험가에게 어울리는 소박한 장비. 허리를 단단히 조여 주는 허리띠다.", "price": 150, "color": Color(0.95, 0.96, 0.98, 1)},
	"sturdy_belt": {"name": "튼튼한 벨트", "slot": "belt", "icon": "belt", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 2, "hp": 5, "mp": 5, "fire_res": 4}, "desc": "방어 +2 · HP +5 · MP +5 · 화염저항 +4", "flavor": "사냥에 익숙해진 모험가가 쓰기 좋은 장비. 허리를 단단히 조여 주는 허리띠다.", "price": 550, "color": Color(0.95, 0.96, 0.98, 1)},
	"battle_belt": {"name": "전투 벨트", "slot": "belt", "icon": "belt", "tier": "고급", "grade": "uncommon", "req_level": 10, "bonus": {"def": 3, "hp": 10, "fire_res": 6}, "desc": "방어 +3 · HP +10 · 화염저항 +6", "flavor": "제법 단단하고 균형 잡힌 고급 장비. 허리를 단단히 조여 주는 허리띠다.", "price": 1900, "color": Color(0.35, 0.92, 0.45, 1)},
	# --- 레거시 장비 (이전 세이브 호환) ---
	"sharp_boots": {"name": "민첩의 장화", "slot": "boots", "class": "ranger", "icon": "boots", "tier": "일반", "grade": "normal", "req_level": 5, "bonus": {"def": 9, "dex": 3}, "desc": "방어 +9 · 민첩 +3", "flavor": "가벼운 초록 장화. 발놀림이 빨라져 민첩함이 오른다.", "price": 3800, "color": Color(0.42, 0.55, 0.35, 1)},
	# --- 슬라임 서식지 드랍 재료 ---
	"slime_gel": {"name": "슬라임 젤리", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 초록 슬라임에게서 얻는 말랑한 젤리", "flavor": "탱글탱글한 초록빛 젤리. 손에 쥐면 아직도 미끌거린다.", "price": 18, "color": Color(0.55, 0.86, 0.4, 1)},
	"blue_gel": {"name": "뿔슬라임 파편", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 뿔 슬라임에게서 얻는 단단한 파편", "flavor": "푸른빛이 도는 쫄깃한 파편. 뿔 슬라임의 기운이 엉겨 있다.", "price": 45, "color": Color(0.36, 0.66, 0.95, 1)},
	"poison_gel": {"name": "독 젤리", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 독 슬라임에게서 얻는 보랏빛 젤리", "flavor": "독기가 서린 보랏빛 젤리. 맨손으로 만지면 따끔하다.", "price": 70, "color": Color(0.66, 0.42, 0.9, 1)},
	"dark_gel": {"name": "심연 젤리", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 날개 슬라임에게서 얻는 짙은 젤리", "flavor": "빛을 머금은 듯 짙푸른 젤리. 차가운 기운이 손끝을 간질인다.", "price": 180, "color": Color(0.36, 0.3, 0.72, 1)},
	"slime_crown": {"name": "왕슬라임 핵", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 왕슬라임이 떨어뜨린 황금 핵", "flavor": "왕슬라임 몸속에서 떨어져 나온 황금빛 핵. 네임드의 위엄이 깃들어 있다.", "price": 600, "color": Color(0.96, 0.8, 0.3, 1)},
	# --- 돼지 서식지 드랍 재료 ---
	"pig_fur": {"name": "분홍 돼지 가죽", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 분홍 돼지에게서 얻는 부드러운 가죽", "flavor": "분홍 돼지에게서 벗겨 온 보송보송한 가죽. 햇볕 냄새가 난다.", "price": 60, "color": Color(0.96, 0.68, 0.72, 1)},
	"pig_spotted_hide": {"name": "점박이 털가죽", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 점박이 돼지에게서 얻는 도톰한 털가죽", "flavor": "말랑한 점박이 무늬가 찍힌 털가죽. 두툼해서 잘 찢어지지 않는다.", "price": 150, "color": Color(0.8, 0.54, 0.36, 1)},
	"pig_mud_plate": {"name": "흙갑옷 조각", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 흙갑옷 돼지의 단단한 흙판", "flavor": "말라붙은 흙과 자갈이 한데 뭉친 갑옷 조각. 묵직하다.", "price": 320, "color": Color(0.58, 0.41, 0.25, 1)},
	"golden_piggy": {"name": "황금 돼지 송곳니", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 황금 돼지가 떨어뜨린 황금 송곳니", "flavor": "황금 돼지의 입에서 빠진 반짝이는 송곳니. 네임드의 위엄이 깃들어 있다.", "price": 1200, "color": Color(0.98, 0.82, 0.3, 1)},
	# --- 멧돼지 서식지 드랍 재료 ---
	"boar_bristle": {"name": "단단한 멧돼지 털", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 멧돼지에게서 얻는 거친 털", "flavor": "정수리에 돋은 뻣뻣한 털. 손으로 쓸면 따갑다.", "price": 110, "color": Color(0.48, 0.32, 0.2, 1)},
	"boar_tusk": {"name": "멧돼지 어금니", "slot": "misc", "stackable": true, "tier": "일반", "desc": "재료 — 엄니 멧돼지에게서 얻는 날카로운 어금니", "flavor": "크게 휘어 오른 단단한 어금니. 뿌리에서 뾰족한 빛이 돈다.", "price": 260, "color": Color(0.92, 0.88, 0.76, 1)},
	"boar_red_mane": {"name": "대왕 멧돼지 철갑", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "재료 — 철갑 멧돼지에게서 얻는 붉은 철갑", "flavor": "불길처럼 붉게 타오르는 등 철갑. 만지면 뜨끔하다.", "price": 520, "color": Color(0.78, 0.2, 0.16, 1)},
	"king_boar_tusk": {"name": "대왕의 엄니", "slot": "misc", "stackable": true, "tier": "에픽", "desc": "네임드 — 대왕 멧돼지가 떨어뜨린 황금 엄니", "flavor": "대왕 멧돼지의 황금빛 엄니. 서식지 전체에 울려 퍼지던 위엄이 담겨 있다.", "price": 1800, "color": Color(0.98, 0.8, 0.28, 1)},
}

## 장비 제작 레시피 — crafter_tier 로 제작 장소를 구분한다.
## · "town"    : 마을 대장장이 [제작] 탭 — 장신구(반지·목걸이·벨트) + 보조(방패·화살통·보주) Lv.1~20 (normal + 보스 재료 uncommon)
## · "field_30": Lv.30 사냥터 제작상인 — Lv.30 장비 6부위 × 3직업 (normal)
## · "field_40": Lv.40 사냥터 제작상인 — Lv.40 장비 6부위 × 3직업 (normal)
## Lv.48 장비는 제작 레시피에 없다 — 11~12구역 보스 전용 드랍(FIELD_48_BOSS_DROPS).
const CRAFT_RECIPES := [
	# --- 마을 대장장이 [제작] · 장신구 (반지 · 목걸이 · 벨트) ---
	{"id": "copper_ring", "result": "copper_ring", "slot": "ring", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 200, "materials": {"slime_gel": 5, "blue_gel": 2}},
	{"id": "silver_ring", "result": "silver_ring", "slot": "ring", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 500, "materials": {"slime_gel": 6, "blue_gel": 4, "pig_fur": 4}},
	{"id": "ruby_ring", "result": "ruby_ring", "slot": "ring", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 1800, "materials": {"slime_crown": 1, "pig_spotted_hide": 3, "boar_tusk": 2}},
	{"id": "wood_necklace", "result": "wood_necklace", "slot": "necklace", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 150, "materials": {"slime_gel": 4, "blue_gel": 1}},
	{"id": "bronze_necklace", "result": "bronze_necklace", "slot": "necklace", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 450, "materials": {"blue_gel": 4, "pig_fur": 4}},
	{"id": "silver_pendant", "result": "silver_pendant", "slot": "necklace", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 2000, "materials": {"golden_piggy": 1, "pig_spotted_hide": 4, "poison_gel": 4}},
	{"id": "leather_belt", "result": "leather_belt", "slot": "belt", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 120, "materials": {"slime_gel": 3, "pig_fur": 2}},
	{"id": "sturdy_belt", "result": "sturdy_belt", "slot": "belt", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 400, "materials": {"blue_gel": 3, "pig_fur": 5}},
	{"id": "battle_belt", "result": "battle_belt", "slot": "belt", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "accessory", "gold": 1900, "materials": {"king_boar_tusk": 1, "boar_tusk": 4, "boar_red_mane": 2}},
	# --- 마을 대장장이 [제작] · 보조 Lv.1~20 normal (전사 방패 · 궁수 화살통 · 법사 보주) ---
	{"id": "craft_oak_shield", "result": "oak_shield", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 100, "materials": {"slime_gel": 4}},
	{"id": "craft_sturdy_shield", "result": "sturdy_shield", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 400, "materials": {"slime_gel": 5, "blue_gel": 3}},
	{"id": "craft_warrior_shield_10", "result": "warrior_shield_10", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 900, "materials": {"blue_gel": 4, "pig_fur": 4}},
	{"id": "craft_warrior_shield_20", "result": "warrior_shield_20", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2200, "materials": {"pig_spotted_hide": 3, "boar_tusk": 3, "pig_fur": 5}},
	{"id": "craft_leather_quiver", "result": "leather_quiver", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 100, "materials": {"slime_gel": 4}},
	{"id": "craft_sturdy_quiver", "result": "sturdy_quiver", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 400, "materials": {"slime_gel": 5, "blue_gel": 3}},
	{"id": "craft_ranger_quiver_10", "result": "ranger_quiver_10", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 900, "materials": {"blue_gel": 4, "pig_fur": 4}},
	{"id": "craft_ranger_quiver_20", "result": "ranger_quiver_20", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2200, "materials": {"pig_spotted_hide": 3, "boar_tusk": 3, "pig_fur": 5}},
	{"id": "craft_apprentice_orb", "result": "apprentice_orb", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 100, "materials": {"slime_gel": 4}},
	{"id": "craft_crystal_shard_orb", "result": "crystal_shard_orb", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 400, "materials": {"slime_gel": 5, "blue_gel": 3}},
	{"id": "craft_mage_orb_10", "result": "mage_orb_10", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 900, "materials": {"blue_gel": 4, "pig_fur": 4}},
	{"id": "craft_mage_orb_20", "result": "mage_orb_20", "slot": "offhand", "grade": "normal", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2200, "materials": {"pig_spotted_hide": 3, "boar_tusk": 3, "pig_fur": 5}},
	# --- 마을 대장장이 [제작] · 보조 uncommon (보스 재료 — 드랍 없음) ---
	{"id": "craft_warrior_offhand_u5", "result": "warrior_offhand_u5", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 1200, "materials": {"slime_crown": 1, "dark_gel": 2, "slime_gel": 6}},
	{"id": "craft_ranger_offhand_u5", "result": "ranger_offhand_u5", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 1200, "materials": {"slime_crown": 1, "dark_gel": 2, "slime_gel": 6}},
	{"id": "craft_mage_offhand_u5", "result": "mage_offhand_u5", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 1200, "materials": {"slime_crown": 1, "dark_gel": 2, "slime_gel": 6}},
	{"id": "craft_iron_kite_shield", "result": "iron_kite_shield", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2600, "materials": {"golden_piggy": 1, "pig_mud_plate": 2, "boar_tusk": 3}},
	{"id": "craft_feather_quiver", "result": "feather_quiver", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2600, "materials": {"golden_piggy": 1, "pig_mud_plate": 2, "boar_tusk": 3}},
	{"id": "craft_mana_crystal_orb", "result": "mana_crystal_orb", "slot": "offhand", "grade": "uncommon", "crafter_tier": "town", "region_level": 0, "category": "offhand", "gold": 2600, "materials": {"golden_piggy": 1, "pig_mud_plate": 2, "boar_tusk": 3}},
	# --- Lv.30 사냥터 제작상인 (crafter_tier "field_30" · region_level 30) — 6부위 × 3직업 ---
	{"id": "craft_30_warrior_sword_30", "result": "warrior_sword_30", "slot": "weapon", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 10000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_bow_30", "result": "ranger_bow_30", "slot": "weapon", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 10000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_staff_30", "result": "mage_staff_30", "slot": "weapon", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 10000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_warrior_shield_30", "result": "warrior_shield_30", "slot": "offhand", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 9000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_quiver_30", "result": "ranger_quiver_30", "slot": "offhand", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 9000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_orb_30", "result": "mage_orb_30", "slot": "offhand", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 9000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_warrior_helm_30", "result": "warrior_helm_30", "slot": "helmet", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 7000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_helm_30", "result": "ranger_helm_30", "slot": "helmet", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 7000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_helm_30", "result": "mage_helm_30", "slot": "helmet", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 7000, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_warrior_armor_30", "result": "warrior_armor_30", "slot": "armor", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 8500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_armor_30", "result": "ranger_armor_30", "slot": "armor", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 8500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_armor_30", "result": "mage_armor_30", "slot": "armor", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 8500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_warrior_gloves_30", "result": "warrior_gloves_30", "slot": "gloves", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 6500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_gloves_30", "result": "ranger_gloves_30", "slot": "gloves", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 6500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_gloves_30", "result": "mage_gloves_30", "slot": "gloves", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 6500, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_warrior_boots_30", "result": "warrior_boots_30", "slot": "boots", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 5600, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_ranger_boots_30", "result": "ranger_boots_30", "slot": "boots", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 5600, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	{"id": "craft_30_mage_boots_30", "result": "mage_boots_30", "slot": "boots", "grade": "normal", "crafter_tier": "field_30", "region_level": 30, "category": "field_30", "gold": 5600, "materials": {"king_boar_tusk": 1, "boar_red_mane": 3, "boar_tusk": 5}},
	# --- Lv.40 사냥터 제작상인 (crafter_tier "field_40" · region_level 40) — 6부위 × 3직업 ---
	{"id": "craft_40_warrior_sword_40", "result": "warrior_sword_40", "slot": "weapon", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 20000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_bow_40", "result": "ranger_bow_40", "slot": "weapon", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 20000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_staff_40", "result": "mage_staff_40", "slot": "weapon", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 20000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_warrior_shield_40", "result": "warrior_shield_40", "slot": "offhand", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 18000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_quiver_40", "result": "ranger_quiver_40", "slot": "offhand", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 18000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_orb_40", "result": "mage_orb_40", "slot": "offhand", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 18000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_warrior_helm_40", "result": "warrior_helm_40", "slot": "helmet", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 14000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_helm_40", "result": "ranger_helm_40", "slot": "helmet", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 14000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_helm_40", "result": "mage_helm_40", "slot": "helmet", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 14000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_warrior_armor_40", "result": "warrior_armor_40", "slot": "armor", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 17000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_armor_40", "result": "ranger_armor_40", "slot": "armor", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 17000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_armor_40", "result": "mage_armor_40", "slot": "armor", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 17000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_warrior_gloves_40", "result": "warrior_gloves_40", "slot": "gloves", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 13000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_gloves_40", "result": "ranger_gloves_40", "slot": "gloves", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 13000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_gloves_40", "result": "mage_gloves_40", "slot": "gloves", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 13000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_warrior_boots_40", "result": "warrior_boots_40", "slot": "boots", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 11000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_ranger_boots_40", "result": "ranger_boots_40", "slot": "boots", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 11000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
	{"id": "craft_40_mage_boots_40", "result": "mage_boots_40", "slot": "boots", "grade": "normal", "crafter_tier": "field_40", "region_level": 40, "category": "field_40", "gold": 11000, "materials": {"king_boar_tusk": 2, "boar_red_mane": 5, "dark_gel": 5}},
]

## 제작 장소 등급 라벨 — UI · 안내 문구용.
const CRAFTER_TIER_TOWN := "town"
const CRAFTER_TIER_FIELD_30 := "field_30"
const CRAFTER_TIER_FIELD_40 := "field_40"
const CRAFTER_TIER_LABELS := {"town": "마을 대장장이 [제작]", "field_30": "Lv.30 사냥터 제작상인", "field_40": "Lv.40 사냥터 제작상인"}
## Lv.48 장비 전용 — 11~12사냥터(천공 신전 · 최종 결전장) 보스 드랍 테이블. 상점 미판매 · 제작 불가.
const FIELD_48_BOSS_DROPS := [
	{"id": "warrior_sword_48", "chance": 0.12, "count": 1}, {"id": "ranger_bow_48", "chance": 0.12, "count": 1}, {"id": "mage_staff_48", "chance": 0.12, "count": 1},
	{"id": "warrior_shield_48", "chance": 0.12, "count": 1}, {"id": "ranger_quiver_48", "chance": 0.12, "count": 1}, {"id": "mage_orb_48", "chance": 0.12, "count": 1},
	{"id": "warrior_helm_48", "chance": 0.12, "count": 1}, {"id": "ranger_helm_48", "chance": 0.12, "count": 1}, {"id": "mage_helm_48", "chance": 0.12, "count": 1},
	{"id": "warrior_armor_48", "chance": 0.12, "count": 1}, {"id": "ranger_armor_48", "chance": 0.12, "count": 1}, {"id": "mage_armor_48", "chance": 0.12, "count": 1},
	{"id": "warrior_gloves_48", "chance": 0.12, "count": 1}, {"id": "ranger_gloves_48", "chance": 0.12, "count": 1}, {"id": "mage_gloves_48", "chance": 0.12, "count": 1},
	{"id": "warrior_boots_48", "chance": 0.12, "count": 1}, {"id": "ranger_boots_48", "chance": 0.12, "count": 1}, {"id": "mage_boots_48", "chance": 0.12, "count": 1},
]

## ---------------------------------------------------------------------------
## 성장 · 전투 · 도감 (슬라임 서식지 사냥)
## ---------------------------------------------------------------------------
## 레벨업에 필요한 경험치 — 〈아이모〉(TWOM) 2배속 페이싱 곡선 (엄격 증가).
## Lv.1→2 120 · Lv.2→3 200 · ... · Lv.11→12 3,200 · Lv.19→20 20,000 · Lv.27→28 75,000.
## 각 구간의 목표 처치 수(기준 몹):
##   Lv.1→5 슬라임 서식지 (Lv.1~5): 초록/뿔/독/날개 슬라임 6~20마리
##   Lv.5→10 돼지 서식지: 분홍/점박이/흙갑옷 돼지 19~25마리
##   Lv.10→15 멧돼지 서식지: 멧돼지/엄니/철갑 멧돼지 26~48마리
##   구역 레벨 5단계 진행: 슬라임 Lv.1~5 · 돼지 Lv.5~10 · 멧돼지 Lv.10~15 · 해골 Lv.15~20 · 도마뱀 Lv.20~25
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
## 테스트 · 미래 구역 미리보기용 구역 레벨 강제값 — 0 이상이면 HuntingGround 가 이 레벨로 제작상인 등급을 계산한다(기본 -1 = ZONE_REGION_LEVEL 사용).
var hunting_zone_level_override: int = -1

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
## 월드맵(world_map.png) 위 구역 핀의 정규화 좌표(0~1) — 이미지의 각 지형 중앙에 맞췄다.
##  1행: 슬라임 숲(좌) · 돼지 초원(중) · 멧돼지 협곡(우)
##  2행: 해골 납골당(좌) · 도마뱀 늪(중) · 화산 지대(우)
##  3행: 설원 산맥(좌) · 황금 성채(중) · 용의 둥지(우)
##  4행: 심연 균열(좌) · 천공 신전(중) · 최종 결전장(우)
const FIELD_REGIONS := [
	{
		"id": "slime", "chapter": 1, "icon": "🌿", "name": "슬라임 서식지", "tier": "초보자 사냥터",
		"level_range": "Lv.1~5", "region_level": 1, "crafter_tier": "", "status": "open", "zone": 1, "map_pos": Vector2(0.20, 0.20),
		"desc": "이끼 숲 입구 → 안개 습지대 → 지하 동굴 거대 연못",
		"maps": ["슬라임 서식지 1", "슬라임 서식지 2", "슬라임 서식지 3"],
	},
	{
		"id": "pig", "chapter": 1, "icon": "🐖", "name": "돼지 서식지", "tier": "초보자 사냥터",
		"level_range": "Lv.5~10", "region_level": 5, "crafter_tier": "", "status": "open", "zone": 4, "map_pos": Vector2(0.52, 0.17),
		"desc": "초원 돼지우리 → 과수원 진흙 목욕탕 → 황금 돼지 왕의 마당",
		"maps": ["돼지 서식지 1", "돼지 서식지 2", "돼지 서식지 3"],
	},
	{
		"id": "boar", "chapter": 2, "icon": "🐗", "name": "멧돼지 서식지", "tier": "중급 사냥터",
		"level_range": "Lv.10~15", "region_level": 10, "crafter_tier": "", "status": "open", "zone": 7, "map_pos": Vector2(0.82, 0.22),
		"desc": "흙먼지 벌판 → 바위 협곡 가시덤불 길 → 숲속 멧돼지 소굴",
		"maps": ["멧돼지 서식지 1", "멧돼지 서식지 2", "멧돼지 서식지 3"],
	},
	{
		"id": "skeleton", "chapter": 2, "icon": "💀", "name": "해골 서식지", "tier": "중급 사냥터",
		"level_range": "Lv.15~20", "region_level": 15, "crafter_tier": "", "status": "locked", "zone": 0, "map_pos": Vector2(0.19, 0.41),
		"desc": "폐허가 된 지하 납골당의 해골 무리 — 준비 중", "maps": [],
	},
	{
		"id": "lizard", "chapter": 3, "icon": "🦎", "name": "도마뱀 서식지", "tier": "상급 사냥터",
		"level_range": "Lv.20~25", "region_level": 20, "crafter_tier": "", "status": "locked", "zone": 0, "map_pos": Vector2(0.50, 0.40),
		"desc": "안개 낀 보랏빛 늪지의 도마뱀 소굴 — 준비 중", "maps": [],
	},
	{"id": "unknown_6", "chapter": 3, "icon": "🌋", "name": "화산 서식지", "tier": "챕터 3 구역", "level_range": "Lv.25~30", "region_level": 25, "crafter_tier": "", "status": "locked", "zone": 0, "map_pos": Vector2(0.79, 0.40), "desc": "불길이 솟는 화산 지대의 몬스터 — 준비 중", "maps": []},
	{"id": "unknown_7", "chapter": 4, "icon": "❄️", "name": "설원 서식지", "tier": "챕터 4 구역", "level_range": "Lv.30~35", "region_level": 30, "crafter_tier": "field_30", "status": "locked", "zone": 0, "map_pos": Vector2(0.20, 0.60), "desc": "눈보라가 몰아치는 설원 산맥 — 준비 중", "maps": []},
	{"id": "unknown_8", "chapter": 4, "icon": "🏰", "name": "황금 성채", "tier": "챕터 4 구역", "level_range": "Lv.35~40", "region_level": 35, "crafter_tier": "field_30", "status": "locked", "zone": 0, "map_pos": Vector2(0.50, 0.59), "desc": "황금빛 고대 성채를 지키는 수호자 — 준비 중", "maps": []},
	{"id": "unknown_9", "chapter": 5, "icon": "🐉", "name": "용의 둥지", "tier": "챕터 5 구역", "level_range": "Lv.40~45", "region_level": 40, "crafter_tier": "field_40", "status": "locked", "zone": 0, "map_pos": Vector2(0.80, 0.60), "desc": "붉은 산맥 깊은 곳의 용의 둥지 — 준비 중", "maps": []},
	{"id": "unknown_10", "chapter": 5, "icon": "🕳️", "name": "심연의 균열", "tier": "챕터 5 구역", "level_range": "Lv.45~48", "region_level": 45, "crafter_tier": "field_40", "status": "locked", "zone": 0, "map_pos": Vector2(0.20, 0.81), "desc": "보랏빛 심연이 갈라진 균열 지대 — 준비 중", "maps": []},
	{"id": "unknown_11", "chapter": 6, "icon": "⛩️", "name": "천공 신전", "tier": "챕터 6 구역", "level_range": "Lv.48~50", "region_level": 48, "crafter_tier": "field_40", "boss_drop_tier": "field_48", "boss_name": "천공의 수호자", "boss_drops": FIELD_48_BOSS_DROPS, "status": "locked", "zone": 0, "map_pos": Vector2(0.50, 0.82), "desc": "구름 위에 떠 있는 천공의 신전 — Lv.48 보스 전용 드랍 — 준비 중", "maps": []},
	{"id": "unknown_12", "chapter": 6, "icon": "👑", "name": "최종 결전장", "tier": "챕터 6 구역", "level_range": "최종 구역", "region_level": 50, "crafter_tier": "field_40", "boss_drop_tier": "field_48", "boss_name": "최종 결전의 군주", "boss_drops": FIELD_48_BOSS_DROPS, "status": "locked", "zone": 0, "map_pos": Vector2(0.80, 0.81), "desc": "흑요석 요새의 최종 결전장 — Lv.48 보스 전용 드랍 — 준비 중", "maps": []},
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


## 구역 레벨 → 사냥터 제작상인 등급. Lv.40 이상 구역은 40제 제작상인, Lv.30 이상 구역은 30제 제작상인.
func field_crafter_tier_for_region_level(level: int) -> String:
	if level >= 40:
		return CRAFTER_TIER_FIELD_40
	if level >= 30:
		return CRAFTER_TIER_FIELD_30
	return ""


func field_region_level(region_id: String) -> int:
	return int(field_region(region_id).get("region_level", 0))


## 구역의 사냥터 제작상인 등급 — FIELD_REGIONS.crafter_tier (없으면 region_level 로 계산).
func field_region_crafter_tier(region_id: String) -> String:
	var region: Dictionary = field_region(region_id)
	if region.is_empty():
		return ""
	if region.has("crafter_tier"):
		return str(region.get("crafter_tier", ""))
	return field_crafter_tier_for_region_level(int(region.get("region_level", 0)))


## 구역 보스 전용 드랍 테이블 — 11~12구역(천공 신전 · 최종 결전장)이 Lv.48 장비 18종을 공유한다.
func field_region_boss_drops(region_id: String) -> Array:
	var region: Dictionary = field_region(region_id)
	if region.is_empty():
		return []
	var drops = region.get("boss_drops", [])
	return drops if typeof(drops) == TYPE_ARRAY else []


## Lv.48 장비 18종 ID — 11~12구역 보스 전용 드랍.
func field_48_drop_ids() -> Array:
	var out: Array = []
	for entry in FIELD_48_BOSS_DROPS:
		out.append(str(entry["id"]))
	return out


## 구역 카드 툴팁 · 잠금 안내용 한 줄 요약 — 미리보기로 30/40 제작 · 48 보스 드랍 위치를 알려 준다.
func field_region_loot_summary(region_id: String) -> String:
	var region: Dictionary = field_region(region_id)
	if region.is_empty():
		return ""
	var parts: Array = []
	var tier: String = field_region_crafter_tier(region_id)
	if tier == CRAFTER_TIER_FIELD_30:
		parts.append("Lv.30 제작상인 — 30제 장비 제작")
	elif tier == CRAFTER_TIER_FIELD_40:
		parts.append("Lv.40 제작상인 — 40제 장비 제작")
	if str(region.get("boss_drop_tier", "")) == "field_48":
		parts.append("Lv.48 보스 전용 드랍 — %s" % str(region.get("boss_name", "보스")))
	if parts.is_empty():
		return ""
	return " · ".join(parts)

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
	for slot_key in EQUIP_SLOTS:
		equipment[slot_key] = null
	var migrated_to_bag: Array = []
	if typeof(equipment_source) == TYPE_DICTIONARY:
		for raw_key in equipment_source:
			var source_key: String = str(raw_key)
			var item = equipment_source[raw_key]
			if typeof(item) != TYPE_DICTIONARY or item.is_empty():
				continue
			var normalized_item: Dictionary = _normalize_saved_item(item)
			if normalized_item.is_empty() or str(normalized_item.get("id", "")) == "":
				continue
			var target_slot: String = source_key
			if LEGACY_SLOT_MIGRATION.has(source_key):
				target_slot = str(LEGACY_SLOT_MIGRATION[source_key])
			if not EQUIP_SLOTS.has(target_slot):
				migrated_to_bag.append(normalized_item)
				continue
			if equipment.get(target_slot) == null:
				equipment[target_slot] = normalized_item
			else:
				# 같은 부위가 이미 차 있으면(예: 옛 ring1·ring2 · 상의/하의) 가방으로 안전하게 옮긴다.
				migrated_to_bag.append(normalized_item)
	character["equipment"] = equipment

	var inventory_source = character.get("inventory", [])
	var inventory: Array = []
	if typeof(inventory_source) == TYPE_ARRAY:
		for entry in inventory_source:
			if typeof(entry) == TYPE_DICTIONARY and not entry.is_empty():
				var normalized_entry: Dictionary = _normalize_saved_item(entry)
				if not normalized_entry.is_empty() and str(normalized_entry.get("id", "")) != "":
					inventory.append(normalized_entry)
	for moved_item in migrated_to_bag:
		_append_item_to_list(inventory, moved_item)
	character["inventory"] = inventory
	return character


func _normalize_saved_item(raw: Dictionary) -> Dictionary:
	var item: Dictionary = _normalize_saved_value(raw)
	item["id"] = str(item.get("id", ""))
	if LEGACY_ITEM_MIGRATION.has(item["id"]):
		item["id"] = str(LEGACY_ITEM_MIGRATION[item["id"]])
	item["uid"] = int(item.get("uid", 0))
	item["count"] = int(item.get("count", 1))
	if ITEM_INFO.has(item["id"]) and not is_stackable(item["id"]):
		var info: Dictionary = ITEM_INFO[item["id"]]
		var def_req: int = int(info.get("req_level", 1))
		if item.has("req_level") and int(item["req_level"]) > 0:
			item["req_level"] = int(item["req_level"])
		else:
			item["req_level"] = def_req
		item["enhance"] = maxi(0, int(item.get("enhance", 0)))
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
	# 스킬슬롯 4칸 — 기존 세이브에는 없으므로 빈 슬롯으로 채운다.
	ensure_character_skills(character)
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
		_migrate_character_equipment_on_ensure(character)
		recompute_effective_vitals(character, true)
		_grant_starter_skillbook_once(character)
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
	var starter: Dictionary = STARTER_GEAR.get(class_id, STARTER_GEAR["warrior"])
	var weapon_id: String = str(STARTER_WEAPON.get(class_id, "starter_sword"))
	equipment["weapon"] = make_item(weapon_id, 1)
	equipment["armor"] = make_item(str(starter.get("armor", "cloth_top")), 1)
	equipment["boots"] = make_item(str(starter.get("boots", "leather_shoes")), 1)
	character["equipment"] = equipment
	var inventory: Array = []
	_add_item_to_list(inventory, "potion_hp", 5)
	_add_item_to_list(inventory, "potion_mp", 3)
	_add_item_to_list(inventory, str(starter.get("gloves", "iron_glove")), 1)
	_add_item_to_list(inventory, str(starter.get("helmet", "cloth_hat")), 1)
	# 게임 첫 시작 — 그 직업의 1레벨 스킬북 1개를 가방에 넣어 준다(사용해서 배운다).
	var starter_book: String = str(STARTER_SKILLBOOK.get(class_id, ""))
	if starter_book != "" and ITEM_INFO.has(starter_book):
		_add_item_to_list(inventory, starter_book, 1)
	character["starter_skillbook_granted"] = true
	character["inventory"] = inventory
	recompute_effective_vitals(character, false)
	character["hp"] = int(character.get("max_hp", max_hp))
	character["mana"] = int(character.get("max_mana", max_mana))


## ---------------------------------------------------------------------------
## v18 스킬 — 스킬북 습득 · 21종 · 1~4단 · 슬롯 2페이지(8칸) · 슬롯 소모품
## ---------------------------------------------------------------------------
func skill_def(skill_id: String) -> Dictionary:
	return SKILL_DEFS.get(skill_id, {})


func skill_name(skill_id: String) -> String:
	return str(skill_def(skill_id).get("name", skill_id))


func skill_required_level(skill_id: String, tier: int) -> int:
	return SkillDataScript.required_level(skill_id, tier)


## 스킬 설명란 — 확정 효과 + 임시 수치(피해 배율 · MP · 쿨타임 · 지속시간 · 회복량 등).
func skill_description(skill_id: String, tier: int = 1) -> String:
	return SkillDataScript.description(skill_id, tier)


## 직업별 1레벨 스킬 ID — 워리어 slash · 레인저 double_shot · 메이지 fireball.
func skill_for_class(class_id: String) -> String:
	return SkillDataScript.class_level_one_skill(class_id)


func skills_for_class(class_id: String) -> Array:
	return SkillDataScript.skills_for_class(class_id)


func skill_name_for_class(class_id: String) -> String:
	var skill_id: String = skill_for_class(class_id)
	if skill_id == "":
		return ""
	return skill_name(skill_id)


func skillbook_for_class(class_id: String) -> String:
	return str(STARTER_SKILLBOOK.get(class_id, ""))


func is_skillbook(item_id: String) -> bool:
	return str(item_info(item_id).get("slot", "")) == "skillbook"


func skillbook_required_level_for_item(item_id: String) -> int:
	var info: Dictionary = item_info(item_id)
	return SkillDataScript.required_level(str(info.get("skill_id", "")), int(info.get("skill_tier", 0)))


## 캐릭터 스킬슬롯 8칸(2페이지 × 4칸)을 항상 보장한다.
## 칸은 null · 스킬 {"id": skill_id, "tier": 1~4} · 소모품 {"item": item_id} 또는 둘 다(소모품 우선).
func ensure_character_skills(character: Dictionary) -> void:
	if character.is_empty():
		return
	var source = character.get("skills", null)
	var out: Array = []
	for i in range(SKILL_SLOT_COUNT):
		var entry = source[i] if typeof(source) == TYPE_ARRAY and i < (source as Array).size() else null
		var normalized = null
		if typeof(entry) == TYPE_DICTIONARY and not (entry as Dictionary).is_empty():
			var slot_dict: Dictionary = {}
			var skill_id: String = str(entry.get("id", ""))
			if SKILL_DEFS.has(skill_id) and bool(skill_def(skill_id).get("active", false)):
				slot_dict["id"] = skill_id
				slot_dict["tier"] = clampi(int(entry.get("tier", 1)), 1, SkillDataScript.max_tier(skill_id))
			var slot_item: String = str(entry.get("item", ""))
			if slot_item != "" and str(item_info(slot_item).get("slot", "")) == "consumable":
				slot_dict["item"] = slot_item
			if not slot_dict.is_empty():
				normalized = slot_dict
		out.append(normalized)
	character["skills"] = out
	# 패시브 스킬 — 슬롯 없이 {skill_id: tier} 로 보관한다.
	var passives_source = character.get("passive_skills", null)
	var passives: Dictionary = {}
	if typeof(passives_source) == TYPE_DICTIONARY:
		for raw_id in passives_source:
			var pid: String = str(raw_id)
			if SKILL_DEFS.has(pid) and not bool(skill_def(pid).get("active", true)):
				passives[pid] = clampi(int(passives_source[raw_id]), 1, SkillDataScript.max_tier(pid))
	character["passive_skills"] = passives
	# v19 — 배운 액티브 스킬 표 {skill_id: tier}. 슬롯(장착)과 분리되어 슬롯에서 해제해도 습득 단계가 유지된다.
	# 옛 세이브(슬롯에만 스킬이 기록됨)는 슬롯의 단계를 그대로 learned 로 옮겨 마이그레이션한다.
	var learned_source = character.get("active_skills", null)
	var learned: Dictionary = {}
	if typeof(learned_source) == TYPE_DICTIONARY:
		for raw_id in learned_source:
			var lid: String = str(raw_id)
			if SKILL_DEFS.has(lid) and bool(skill_def(lid).get("active", false)):
				learned[lid] = clampi(int(learned_source[raw_id]), 1, SkillDataScript.max_tier(lid))
	for entry in out:
		if typeof(entry) == TYPE_DICTIONARY and str((entry as Dictionary).get("id", "")) != "":
			var slot_id: String = str(entry["id"])
			var slot_tier: int = clampi(int(entry.get("tier", 1)), 1, SkillDataScript.max_tier(slot_id))
			learned[slot_id] = maxi(int(learned.get(slot_id, 0)), slot_tier)
			entry["tier"] = learned[slot_id]
	character["active_skills"] = learned


func character_skill_slots(character = null) -> Array:
	var ch: Dictionary = active_character() if character == null else character
	if ch.is_empty():
		return [null, null, null, null, null, null, null, null]
	ensure_character_skills(ch)
	return ch.get("skills", [])


func character_slot_skill(slot_index: int, character = null) -> Dictionary:
	var slots: Array = character_skill_slots(character)
	if slot_index < 0 or slot_index >= slots.size():
		return {}
	var entry = slots[slot_index]
	if typeof(entry) == TYPE_DICTIONARY and not (entry as Dictionary).is_empty() and str((entry as Dictionary).get("id", "")) != "":
		return entry
	return {}


func character_slot_item(slot_index: int, character = null) -> String:
	var slots: Array = character_skill_slots(character)
	if slot_index < 0 or slot_index >= slots.size():
		return ""
	var entry = slots[slot_index]
	if typeof(entry) == TYPE_DICTIONARY and not (entry as Dictionary).is_empty():
		return str((entry as Dictionary).get("item", ""))
	return ""


## 활성 캐릭터가 배운 첫 번째 스킬(1번 슬롯 우선).
func active_skill() -> Dictionary:
	for entry in character_skill_slots(active_character()):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) != "":
			return entry
	return {}


func passive_skill_tier(skill_id: String, character = null) -> int:
	var ch: Dictionary = active_character() if character == null else character
	if ch.is_empty():
		return 0
	ensure_character_skills(ch)
	return int(ch.get("passive_skills", {}).get(skill_id, 0))


func character_has_passive(skill_id: String, character = null) -> bool:
	return passive_skill_tier(skill_id, character) > 0


## 배운 스킬의 현재 단계(액티브 learned 표 · 슬롯 · 패시브 표) — 미습득이면 0.
func character_skill_tier(skill_id: String, character = null) -> int:
	var ch: Dictionary = active_character() if character == null else character
	if ch.is_empty():
		return 0
	ensure_character_skills(ch)
	for entry in character_skill_slots(ch):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == skill_id:
			return maxi(int(entry.get("tier", 1)), int(ch.get("active_skills", {}).get(skill_id, 0)))
	var active_tier: int = int(ch.get("active_skills", {}).get(skill_id, 0))
	if active_tier > 0:
		return active_tier
	return passive_skill_tier(skill_id, ch)


func character_has_skill(skill_id: String, character = null) -> bool:
	return character_skill_tier(skill_id, character) > 0


func _find_skill_slot(skill_id: String, character: Dictionary) -> int:
	var slots: Array = character_skill_slots(character)
	for i in range(slots.size()):
		var entry = slots[i]
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == skill_id:
			return i
	return -1


## 스킬 습득·단계 상승 규칙
##  - 직업 불일치 거부(미소모) · 레벨 미달 거부(미소모) · 같은/낮은 단 거부(미소모)
##  - 같은 스킬의 더 높은 단이면 그 스킬을 해당 단으로 올린다(같은 스킬 1개를 덮어씀)
##  - 패시브는 슬롯 없이 passive_skills 에 저장되고 즉시 자동 적용된다
##  - 액티브는 빈 스킬 슬롯(1~8번) 중 첫 칸에 들어간다
## 스킬북 아이템 소모는 호출한 쪽(use_item)이 처리한다.
func learn_skill(skill_id: String, tier: int) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	var def: Dictionary = skill_def(skill_id)
	if def.is_empty():
		return {"ok": false, "error": "알 수 없는 스킬입니다."}
	var class_id: String = str(character.get("class", ""))
	var req_class: String = str(def.get("class", ""))
	if req_class != class_id:
		return {"ok": false, "wrong_class": true, "error": "다른 직업(%s)의 스킬북입니다." % str(CLASS_INFO.get(req_class, {}).get("name", req_class))}
	var max_tier_value: int = SkillDataScript.max_tier(skill_id)
	if tier < 1 or tier > max_tier_value:
		return {"ok": false, "error": "스킬 단계는 1~%d단까지입니다." % max_tier_value}
	var skill_label: String = str(def.get("name", skill_id))
	var required_lv: int = SkillDataScript.required_level(skill_id, tier)
	var level_now: int = int(character.get("level", 1))
	if required_lv > 0 and level_now < required_lv:
		return {"ok": false, "level_too_low": true, "required_level": required_lv, "error": "레벨이 부족합니다 — %s %d단은 Lv.%d부터 (현재 Lv.%d)" % [skill_label, tier, required_lv, level_now]}
	ensure_character_skills(character)
	var is_active_skill: bool = bool(def.get("active", false))
	var current_tier: int = character_skill_tier(skill_id, character)
	if current_tier > 0:
		if tier <= current_tier:
			return {"ok": false, "already": true, "error": "이미 %s %d단을 배웠습니다." % [skill_label, current_tier]}
		if is_active_skill:
			character["active_skills"][skill_id] = tier
			var slot_i: int = _find_skill_slot(skill_id, character)
			if slot_i >= 0:
				(character["skills"][slot_i] as Dictionary)["tier"] = tier
			return {"ok": true, "learned": false, "upgraded": true, "passive": false, "skill_id": skill_id, "skill_name": skill_label, "name": skill_label, "tier": tier, "slot": slot_i}
		character["passive_skills"][skill_id] = tier
		recompute_effective_vitals(character, false)
		return {"ok": true, "learned": false, "upgraded": true, "passive": true, "skill_id": skill_id, "skill_name": skill_label, "name": skill_label, "tier": tier, "slot": -1}
	if not is_active_skill:
		character["passive_skills"][skill_id] = tier
		recompute_effective_vitals(character, false)
		return {"ok": true, "learned": true, "upgraded": false, "passive": true, "skill_id": skill_id, "skill_name": skill_label, "name": skill_label, "tier": tier, "slot": -1}
	# v19 — 습득 자체는 active_skills 에 기록하고, 빈 퀵슬롯이 있으면 자동으로 장착한다.
	# 슬롯 8칸이 모두 차 있어도 습득은 되고 slot = -1(미장착) 로 돌려준다 — 스킬창 [장착]으로 옮길 수 있다.
	character["active_skills"][skill_id] = tier
	var slots: Array = character["skills"]
	var target_slot: int = -1
	for i in range(slots.size()):
		var entry = slots[i]
		if entry == null:
			target_slot = i
			break
		if typeof(entry) == TYPE_DICTIONARY and str((entry as Dictionary).get("id", "")) == "":
			target_slot = i
			break
	if target_slot < 0:
		return {"ok": true, "learned": true, "upgraded": false, "passive": false, "unequipped": true, "skill_id": skill_id, "skill_name": skill_label, "name": skill_label, "tier": tier, "slot": -1}
	if typeof(slots[target_slot]) == TYPE_DICTIONARY:
		(slots[target_slot] as Dictionary)["id"] = skill_id
		(slots[target_slot] as Dictionary)["tier"] = tier
	else:
		slots[target_slot] = {"id": skill_id, "tier": tier}
	return {"ok": true, "learned": true, "upgraded": false, "passive": false, "skill_id": skill_id, "skill_name": skill_label, "name": skill_label, "tier": tier, "slot": target_slot}


## v19 — 배운 액티브 스킬을 지정한 퀵슬롯(0~7)에 장착한다(스킬창 상세 팝업 [장착]).
## · 그 슬롯에 다른 스킬이 있으면 자리만 바꾼다(밀려난 스킬은 learned 로 남아 다시 장착 가능)
## · 슬롯에 끼워 둔 소모품은 그대로 둔다(사냥터에서 터치 시 소모품 우선)
## · 슬롯 딕셔너리는 {"id", "tier"} (+ 있으면 "item") 형태를 유지한다.
func assign_skill_to_slot(slot_index: int, skill_id: String) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	if slot_index < 0 or slot_index >= SKILL_SLOT_COUNT:
		return {"ok": false, "error": "없는 스킬 슬롯입니다."}
	var def: Dictionary = skill_def(skill_id)
	if def.is_empty():
		return {"ok": false, "error": "알 수 없는 스킬입니다."}
	if not bool(def.get("active", false)):
		return {"ok": false, "passive": true, "error": "패시브 스킬은 슬롯 없이 자동 적용됩니다."}
	var tier: int = character_skill_tier(skill_id, character)
	if tier <= 0:
		return {"ok": false, "unlearned": true, "error": "아직 배우지 않은 스킬입니다 — 스킬북으로 먼저 배우세요."}
	var slots: Array = character_skill_slots(character)
	var replaced_id: String = ""
	var replaced_tier: int = 0
	var target_entry = slots[slot_index]
	var target_item: String = ""
	if typeof(target_entry) == TYPE_DICTIONARY:
		replaced_id = str((target_entry as Dictionary).get("id", ""))
		replaced_tier = int((target_entry as Dictionary).get("tier", 1))
		target_item = str((target_entry as Dictionary).get("item", ""))
	# 주의 — character_skill_slots() 는 ensure_character_skills() 로 배열을 새로 만든다.
	# 여기서 _find_skill_slot() 을 다시 부르면 배열이 갈아끼워져 위 slots 참조가 무효화되므로 직접 훑는다.
	var old_slot: int = -1
	for i in range(slots.size()):
		var slot_entry = slots[i]
		if typeof(slot_entry) == TYPE_DICTIONARY and str((slot_entry as Dictionary).get("id", "")) == skill_id:
			old_slot = i
			break
	if old_slot == slot_index:
		return {"ok": true, "slot": slot_index, "skill_id": skill_id, "skill_name": str(def.get("name", skill_id)), "tier": tier, "replaced": ""}
	if old_slot >= 0:
		# 옮기기: 원래 슬롯에는 (있으면) 그 슬롯에 있던 다른 스킬을 맞바꿔 넣고, 슬롯 소모품은 유지한다.
		var old_entry = slots[old_slot]
		var old_item: String = str((old_entry as Dictionary).get("item", "")) if typeof(old_entry) == TYPE_DICTIONARY else ""
		if replaced_id != "":
			var swapped: Dictionary = {"id": replaced_id, "tier": replaced_tier}
			if old_item != "":
				swapped["item"] = old_item
			slots[old_slot] = swapped
		elif old_item != "":
			slots[old_slot] = {"item": old_item}
		else:
			slots[old_slot] = null
	var placed: Dictionary = {"id": skill_id, "tier": tier}
	if target_item != "":
		placed["item"] = target_item
	slots[slot_index] = placed
	return {"ok": true, "slot": slot_index, "skill_id": skill_id, "skill_name": str(def.get("name", skill_id)), "tier": tier, "replaced": replaced_id}


## v19 — 퀵슬롯 하나를 비운다(스킬 + 끼워 둔 소모품 모두 해제). 배운 스킬은 learned 로 남는다.
func clear_quick_slot(slot_index: int) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	if slot_index < 0 or slot_index >= SKILL_SLOT_COUNT:
		return {"ok": false, "error": "없는 스킬 슬롯입니다."}
	var slots: Array = character_skill_slots(character)
	var entry = slots[slot_index]
	if typeof(entry) != TYPE_DICTIONARY or (entry as Dictionary).is_empty():
		return {"ok": false, "error": "이 슬롯은 이미 비어 있습니다."}
	var removed_skill: String = str((entry as Dictionary).get("id", ""))
	var removed_item: String = str((entry as Dictionary).get("item", ""))
	slots[slot_index] = null
	return {"ok": true, "slot": slot_index, "skill_id": removed_skill, "item_id": removed_item, "skill_name": skill_name(removed_skill) if removed_skill != "" else "", "item_name": item_name(removed_item) if removed_item != "" else ""}


## 슬롯에 소모품(물약 등)을 끼운다 — 스킬 칸이든 빈 칸이든 소모품을 붙일 수 있고, 터치 시 소모품이 우선이다.
func assign_consumable_to_slot(slot_index: int, item_id: String) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	if slot_index < 0 or slot_index >= SKILL_SLOT_COUNT:
		return {"ok": false, "error": "없는 스킬 슬롯입니다."}
	var info: Dictionary = item_info(item_id)
	if str(info.get("slot", "")) != "consumable":
		return {"ok": false, "error": "소모품만 슬롯에 장착할 수 있습니다."}
	if inventory_item_count(item_id) <= 0:
		return {"ok": false, "error": "가방에 %s이(가) 없습니다." % item_name(item_id)}
	var slots: Array = character_skill_slots(character)
	var entry = slots[slot_index]
	if typeof(entry) == TYPE_DICTIONARY:
		(entry as Dictionary)["item"] = item_id
	else:
		slots[slot_index] = {"item": item_id}
	return {"ok": true, "slot": slot_index, "item_id": item_id, "name": item_name(item_id)}


func clear_slot_consumable(slot_index: int) -> bool:
	var character: Dictionary = active_character()
	if character.is_empty():
		return false
	var slots: Array = character_skill_slots(character)
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var entry = slots[slot_index]
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	if not (entry as Dictionary).has("item"):
		return false
	(entry as Dictionary).erase("item")
	if (entry as Dictionary).is_empty():
		slots[slot_index] = null
	return true


## 슬롯의 소모품을 사용한다 — 가방의 같은 물약 스택 1개를 소모하고, 재고가 0이면 슬롯에서 해제한다.
func use_slot_consumable(slot_index: int) -> Dictionary:
	var item_id: String = character_slot_item(slot_index)
	if item_id == "":
		return {"ok": false, "error": "이 슬롯에는 소모품이 없습니다."}
	var uid: int = -1
	for item in active_inventory():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == item_id and int(item.get("count", 0)) > 0:
			uid = int(item.get("uid", -1))
			break
	if uid < 0:
		clear_slot_consumable(slot_index)
		return {"ok": false, "error": "%s이(가) 가방에 없어 슬롯에서 해제했습니다." % item_name(item_id)}
	var result: Dictionary = use_item(uid)
	result["slot"] = slot_index
	if bool(result.get("ok", false)) and inventory_item_count(item_id) <= 0:
		clear_slot_consumable(slot_index)
		result["slot_cleared"] = true
	return result


## 기존 세이브(스킬북 지급 전) 첫 입장 시 직업에 맞는 1레벨 스킬북을 1번만 지급한다.
func _grant_starter_skillbook_once(character: Dictionary) -> void:
	if character.is_empty() or bool(character.get("starter_skillbook_granted", false)):
		return
	character["starter_skillbook_granted"] = true
	var book_id: String = str(STARTER_SKILLBOOK.get(str(character.get("class", "")), ""))
	if book_id == "" or not ITEM_INFO.has(book_id):
		return
	var inventory = character.get("inventory", null)
	if typeof(inventory) != TYPE_ARRAY:
		inventory = []
		character["inventory"] = inventory
	_add_item_to_list(inventory, book_id, 1)


## 이미 메모리에 올라온 캐릭터(구버전 세이브 직접 조작 등)의 장비 부위를 새 9칸 키로 안전하게 정리한다.
## 옛 부위(hat·top·bottom·glove·shoes·cape·ring1·ring2)는 새 부위로 옮기고,
## 같은 부위가 이미 차 있으면(ring2 등) 가방으로 옮긴다.
func _migrate_character_equipment_on_ensure(character: Dictionary) -> void:
	var equipment_source = character.get("equipment", {})
	if typeof(equipment_source) != TYPE_DICTIONARY:
		return
	var equipment: Dictionary = {}
	for slot_key in EQUIP_SLOTS:
		equipment[slot_key] = null
	var migrated_to_bag: Array = []
	for raw_key in equipment_source:
		var source_key: String = str(raw_key)
		var item = equipment_source[raw_key]
		if typeof(item) != TYPE_DICTIONARY or item.is_empty():
			continue
		var norm: Dictionary = _normalize_saved_item(item)
		if norm.is_empty() or str(norm.get("id", "")) == "":
			continue
		var target_slot: String = str(LEGACY_SLOT_MIGRATION.get(source_key, source_key))
		if not EQUIP_SLOTS.has(target_slot):
			migrated_to_bag.append(norm)
			continue
		if equipment.get(target_slot) == null:
			equipment[target_slot] = norm
		else:
			migrated_to_bag.append(norm)
	character["equipment"] = equipment
	var inventory = character.get("inventory", [])
	if typeof(inventory) != TYPE_ARRAY:
		inventory = []
		character["inventory"] = inventory
	for moved in migrated_to_bag:
		_append_item_to_list(inventory, moved)


## 직업별 보조 칸 라벨 — warrior/novice 방패 · ranger 화살통 · mage 보주.
func offhand_slot_label(class_id: String) -> String:
	return str(OFFHAND_SLOT_LABELS.get(class_id, "방패"))


## 9칸 부위 라벨 — offhand 는 직업에 따라 달라진다.
func equip_slot_label(slot_key: String, class_id: String) -> String:
	if slot_key == "offhand":
		return offhand_slot_label(class_id)
	return str(EQUIP_SLOT_LABELS.get(slot_key, slot_key))


## 아이콘 종류(검·활·지팡이·방패·화살통·보주·투구·갑옷·장갑·신발·반지·목걸이·벨트).
func item_icon_type(item_id: String) -> String:
	var info: Dictionary = item_info(item_id)
	var icon: String = str(info.get("icon", ""))
	if icon != "":
		return icon
	var slot_key: String = str(info.get("slot", "misc"))
	if slot_key == "weapon":
		match str(info.get("class", "")):
			"ranger":
				return "bow"
			"mage":
				return "staff"
			_:
				return "sword"
	if slot_key == "offhand":
		match str(info.get("class", "")):
			"ranger":
				return "quiver"
			"mage":
				return "orb"
			_:
				return "shield"
	if EQUIP_SLOTS.has(slot_key):
		return slot_key
	if item_id == "potion_hp" or item_id == "potion_mp":
		return item_id
	return "misc"


func item_req_level(item_id: String) -> int:
	return maxi(1, int(item_info(item_id).get("req_level", 1)))


func item_required_level(item: Dictionary) -> int:
	if item.has("req_level") and int(item["req_level"]) > 0:
		return int(item["req_level"])
	return item_req_level(str(item.get("id", "")))


func item_bonus(item_id: String) -> Dictionary:
	var bonus = item_info(item_id).get("bonus", {})
	return bonus if typeof(bonus) == TYPE_DICTIONARY else {}


## 장비 인스턴스의 현재 강화 수치(+N).
func item_enhance_level(item: Dictionary) -> int:
	return maxi(0, int(item.get("enhance", 0)))


## 법사 지팡이의 요구 레벨(티어)별 1~6강 강화 %/강 — 14%(Lv.1) ~ 23%(Lv.48).
func mage_enhance_pct_for_req(req: int) -> float:
	var best: float = float(MAGE_STAFF_ENHANCE_PCT_BY_REQ[1])
	for tier in MAGE_STAFF_ENHANCE_PCT_BY_REQ.keys():
		if req >= int(tier):
			best = float(MAGE_STAFF_ENHANCE_PCT_BY_REQ[tier])
	return best


func mage_enhance_pct_per_level(item_id: String) -> float:
	return mage_enhance_pct_for_req(item_req_level(item_id))


## 강화 단계(enhance)에 따른 보너스 % — TWOM 공식.
## · 무기(전사/궁수): 0~6강 +11%/강 · 7강+ +22%/강 → +6 66% · +7 88% · +8 110% · +9 132% · +10 154%
## · 무기(법사): 티어별 1~6강 14%~23%/강 · 7강+ 2배
## · 방어구(무기 제외 전부): 1~4강 +10%/강 · 5강+ +20%/강 → +4 40% · +5 60% · +6 80% · +7 100%
func enhancement_bonus_percent(item_id: String, enhance_level: int) -> float:
	var level: int = maxi(0, enhance_level)
	if level <= 0:
		return 0.0
	if enhancement_is_weapon(item_id):
		var is_mage_staff: bool = str(item_info(item_id).get("class", "")) == "mage"
		var per_low: float = mage_enhance_pct_per_level(item_id) if is_mage_staff else WEAPON_ENHANCE_PCT_PER_LEVEL
		var low_levels: int = mini(level, WEAPON_ENHANCE_SAFE_MAX)
		var high_levels: int = maxi(level - WEAPON_ENHANCE_SAFE_MAX, 0)
		return per_low * float(low_levels) + (per_low * 2.0) * float(high_levels)
	var low_armor: int = mini(level, ARMOR_ENHANCE_SAFE_MAX)
	var high_armor: int = maxi(level - ARMOR_ENHANCE_SAFE_MAX, 0)
	return ARMOR_ENHANCE_PCT_PER_LEVEL * float(low_armor) + ARMOR_ENHANCE_PCT_PER_LEVEL_HIGH * float(high_armor)


func format_stat_value(value: float) -> String:
	var rounded: float = snappedf(value, 0.1)
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


## TWOM(아이모) 방어구 강화 DEF 공식 — 사용자 제공 (Naver Cafe 참조).
## · 1~4강: 각 강화당 max(1.0, base × 0.10) 누적 가산
## · 5강+: 각 강화당 max(1.0, base × 0.20) 누적 가산
## · 실제 적용값 = int(floor(누적값)) (소수점 절사)
##   예) base 16 → +1 17(17.6) · +2 19(19.2) · +3 20(20.8) · +4 22(22.4) · +5 25(25.6) · +6 28(28.8) · +7 32(32.0)
## 무기를 제외한 장비의 def 뿐 아니라 atk(장갑·반지·보조 등)에도 같은 가산 규칙을 적용한다.
func armor_enhanced_stat(base_value: float, enhance_level: int) -> int:
	var level: int = maxi(0, enhance_level)
	if level <= 0:
		return int(floor(base_value))
	var accumulated: float = base_value
	var low_levels: int = mini(level, ARMOR_ENHANCE_SAFE_MAX)
	var high_levels: int = maxi(level - ARMOR_ENHANCE_SAFE_MAX, 0)
	accumulated += float(low_levels) * maxf(1.0, base_value * ARMOR_ENHANCE_PCT_PER_LEVEL / 100.0)
	accumulated += float(high_levels) * maxf(1.0, base_value * ARMOR_ENHANCE_PCT_PER_LEVEL_HIGH / 100.0)
	return int(floor(accumulated))


## 강화 스케일링을 반영한 실효 보너스(무기 atk 는 소수 첫째 자리, 방어구 atk/def 는 소수점 절사 정수).
## 무기 atk = base_atk × (1 + weapon_pct / 100), 무기 제외 장비의 atk/def = armor_enhanced_stat(base, level).
func item_effective_value(item: Dictionary, key: String) -> float:
	var item_id: String = str(item.get("id", ""))
	var bonus: Dictionary = item_bonus(item_id)
	var value: float = float(int(bonus.get(key, 0)))
	if value <= 0.0:
		return 0.0
	var level: int = item_enhance_level(item)
	if level <= 0:
		return value
	var slot_key: String = str(item_info(item_id).get("slot", ""))
	if key == "atk" and slot_key == "weapon":
		var pct: float = enhancement_bonus_percent(item_id, level)
		return snappedf(value * (1.0 + pct / 100.0), 0.1)
	if key == "atk" or (key == "def" and slot_key != "weapon"):
		return float(armor_enhanced_stat(value, level))
	return value


## 반올림 정수 버전 (요약 · 호환용).
func item_effective_bonus(item: Dictionary, key: String) -> int:
	return int(round(item_effective_value(item, key)))


## 강화까지 반영한 스탯 설명문 — 정보 패널 표시용 (예: "공격 +33.3 · 공격 범위 28~38").
func item_stats_text(item: Dictionary) -> String:
	var item_id: String = str(item.get("id", ""))
	if is_stackable(item_id):
		return str(item_info(item_id).get("desc", ""))
	var bonus: Dictionary = item_bonus(item_id)
	if bonus.is_empty():
		return str(item_info(item_id).get("desc", ""))
	var order: Array = [["atk", "공격"], ["def", "방어"], ["hp", "HP"], ["mp", "MP"], ["str", "힘"], ["vit", "체력"], ["int", "지능"], ["dex", "민첩"], ["mp_stat", "마나"], ["luk", "행운"], ["fire_res", "화염저항"]]
	var parts: Array = []
	for pair in order:
		var value: float = item_effective_value(item, str(pair[0]))
		if value > 0.0:
			parts.append("%s +%s" % [str(pair[1]), format_stat_value(value)])
	if str(item_info(item_id).get("slot", "")) == "weapon" and item_effective_value(item, "atk") > 0.0:
		var atk_value: float = item_effective_value(item, "atk")
		parts.append("공격 범위 %d~%d" % [int(floor(atk_value * 0.85)), int(ceil(atk_value * 1.15))])
	return " · ".join(parts)


func item_base_name(item: Dictionary) -> String:
	return item_name(str(item.get("id", "")))


## 강화 접두사(+N )를 붙인 짧은 이름 — 가방/장착 칸 · 채팅 표시용.
func item_short_name(item: Dictionary) -> String:
	var level: int = item_enhance_level(item)
	var base: String = item_base_name(item)
	if level > 0:
		return "+%d %s" % [level, base]
	return base


func item_info(item_id: String) -> Dictionary:
	if ITEM_INFO.has(item_id):
		return ITEM_INFO[item_id]
	return {"name": item_id, "slot": "misc", "tier": "일반", "desc": "", "price": 0, "color": Color(0.7, 0.72, 0.78, 1)}


func item_name(item_id: String) -> String:
	return str(item_info(item_id).get("name", item_id))


func item_display_name(item: Dictionary) -> String:
	var count: int = int(item.get("count", 1))
	var item_name_text: String = item_short_name(item)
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


## 아이템 종류 라벨 — 보조 칸은 방패 · 화살통 · 보주로 표시한다.
func item_slot_label(item_id: String) -> String:
	var info: Dictionary = item_info(item_id)
	var slot_key: String = str(info.get("slot", "misc"))
	if slot_key == "offhand":
		return offhand_slot_label(str(info.get("class", "warrior")))
	return str(ITEM_SLOT_LABELS.get(slot_key, slot_key))


## 아이템 종류 라벨 — 직업 제한 문구 포함 (예: "활 · 궁수 전용").
func item_slot_label_with_class(item_id: String) -> String:
	var label: String = item_slot_label(item_id)
	var cls: String = str(item_info(item_id).get("class", ""))
	if cls != "":
		label += " · %s 전용" % str(CLASS_INFO.get(cls, {}).get("name", cls))
	return label


## 장비 등급(출처) — normal(상점·기본) · uncommon(몬스터 드랍) · rare(희귀) · unique(유니크) · legendary(전설).
func item_grade(item_id: String) -> String:
	var grade: String = str(item_info(item_id).get("grade", ITEM_GRADE_NORMAL))
	return grade if ITEM_GRADE_COLORS.has(grade) else ITEM_GRADE_NORMAL


func item_grade_label(item_id: String) -> String:
	return str(ITEM_GRADE_LABELS.get(item_grade(item_id), "일반"))


## 장비 이름 색 — on_dark_background=true 면 상점·대장장이·채팅(어두운 배경)용 정확한 등급 색,
## false 면 가방·장착 칸·정보 패널 같은 밝은 카드 위에서 읽히는 같은 계열의 어두운 색.
func item_grade_color(item_id: String, on_dark_background: bool = true) -> Color:
	var grade: String = item_grade(item_id)
	if on_dark_background:
		return ITEM_GRADE_COLORS[grade]
	return ITEM_GRADE_COLORS_LIGHT[grade]


## 잡화상인 판매 목록에 있는 장비인지 (소모품 제외).
func item_is_shop_equipment(item_id: String) -> bool:
	return SHOP_ITEM_IDS.has(item_id) and not is_stackable(item_id)


## 레거시 이름("+3 강철 검" 등) 앞의 강화 수치만 읽는다 — 새 장비는 인스턴스의 enhance 필드를 쓴다.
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
	var item: Dictionary = {"uid": _next_uid, "id": item_id, "count": count}
	if not is_stackable(item_id):
		item["req_level"] = item_req_level(item_id)
		item["enhance"] = 0
	return item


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
		var max_mana_exact: float = _round_tenth(float(character.get("max_mana_exact", float(character.get("max_mana", 50)))) + mp_gained)
		character["max_mana_exact"] = max_mana_exact
		recompute_effective_vitals(character, false)
		character["hp"] = int(character["max_hp"])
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


## 장비 한 칸의 실효 보너스 합계 (강화 스케일링 포함, 소수 가능).
func equipment_bonus_total(character: Dictionary, key: String) -> float:
	var total: float = 0.0
	var equipment = character.get("equipment", {})
	if typeof(equipment) != TYPE_DICTIONARY:
		return 0.0
	for slot_key in EQUIP_SLOTS:
		var item = equipment.get(slot_key)
		if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
			total += item_effective_value(item, key)
	return snappedf(total, 0.1)


## 장비 6대 스탯 보너스 (무기·방어구의 str/vit/int/dex/mp_stat/luk).
func equipment_stat_bonus(character: Dictionary, stat_key: String) -> int:
	var bonus_key: String = "mp_stat" if stat_key == "mp" else stat_key
	return int(round(equipment_bonus_total(character, bonus_key)))


func equipment_hp_bonus(character: Dictionary) -> int:
	return int(round(equipment_bonus_total(character, "hp")))


func equipment_mp_bonus(character: Dictionary) -> int:
	return int(round(equipment_bonus_total(character, "mp")))


## 장비의 +HP / +MP 보너스를 반영해 실효 max_hp · max_mana 를 다시 계산한다.
## max_hp_exact / max_mana_exact 는 레벨업 성장분(소수 포함)까지 담은 '장비 제외' 기준값이다.
func recompute_effective_vitals(character: Dictionary, clamp_vitals: bool = true) -> void:
	if character.is_empty():
		return
	var hp_exact: float = float(character.get("max_hp_exact", float(character.get("max_hp", 100))))
	var mp_exact: float = float(character.get("max_mana_exact", float(character.get("max_mana", 50))))
	var max_hp: int = maxi(1, int(round(hp_exact)) + equipment_hp_bonus(character))
	var max_mana: int = maxi(0, int(round(mp_exact)) + equipment_mp_bonus(character))
	# v18 패시브 — 아이언 바디(최대 체력 %) · 마력의 샘(최대 마나 %). 미습득이면 0% 로 기존 값 그대로.
	var hp_pct: int = 0
	var mp_pct: int = 0
	var passives = character.get("passive_skills", null)
	if typeof(passives) == TYPE_DICTIONARY:
		var iron_tier: int = int(passives.get("iron_body", 0))
		if iron_tier > 0:
			hp_pct = SkillDataScript.value_int("iron_body", iron_tier, "max_hp_pct")
		var spring_tier: int = int(passives.get("mana_spring", 0))
		if spring_tier > 0:
			mp_pct = SkillDataScript.value_int("mana_spring", spring_tier, "max_mp_pct")
	if hp_pct > 0:
		max_hp = maxi(1, int(round(float(max_hp) * (1.0 + float(hp_pct) / 100.0))))
	if mp_pct > 0:
		max_mana = maxi(0, int(round(float(max_mana) * (1.0 + float(mp_pct) / 100.0))))
	character["max_hp"] = max_hp
	character["max_mana"] = max_mana
	if clamp_vitals:
		character["hp"] = clampi(int(character.get("hp", max_hp)), 0, max_hp)
		character["mana"] = clampi(int(character.get("mana", max_mana)), 0, max_mana)


## 캐릭터 공격력 — (직업 주 스탯 + 장비 스탯 보너스) * 1.6 + 무기·보조·장갑·벨트·반지의 실효 공격 보너스(강화 스케일링 포함).
## 레벨은 공격력에 영향을 주지 않는다 — 레벨업은 최대 HP/MP만 상승 (스탯 · 공격력 변화 없음).
func character_attack_power(character: Dictionary) -> float:
	if character.is_empty():
		return 1.0
	var class_id: String = str(character.get("class", "warrior"))
	var stats: Dictionary = character.get("stats", {})
	var stat_key: String = class_attack_stat(class_id)
	var primary: int = int(stats.get(stat_key, BASE_STAT_VALUE)) + equipment_stat_bonus(character, stat_key)
	var power: float = float(primary) * 1.6
	var equipment = character.get("equipment", {})
	if typeof(equipment) == TYPE_DICTIONARY:
		for slot_key in ATTACK_BONUS_SLOTS:
			var item = equipment.get(slot_key)
			if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
				power += item_effective_value(item, "atk")
	return snappedf(power, 0.1)


## 캐릭터 방어력 — 착용 장비 전체(투구·갑옷·장갑·신발·벨트·보조·반지·목걸이)의 실효 방어 보너스 합(강화 스케일링 포함).
func character_defense(character: Dictionary) -> float:
	if character.is_empty():
		return 0.0
	return equipment_bonus_total(character, "def")


## 화염저항 합계 — 장신구(반지·목걸이·벨트) 중심으로 장착 장비의 fire_res 보너스 합.
## 법사 PK 시 상대 방어력 대신 이 수치(%)만큼 피해를 줄인다(최대 75%). character 생략 시 활성 캐릭터.
func character_fire_resistance(character = null) -> int:
	var ch: Dictionary = active_character() if character == null else character
	if ch.is_empty():
		return 0
	var total: float = 0.0
	var equipment = ch.get("equipment", {})
	if typeof(equipment) == TYPE_DICTIONARY:
		for slot_key in EQUIP_SLOTS:
			var item = equipment.get(slot_key)
			if typeof(item) == TYPE_DICTIONARY and not item.is_empty():
				total += item_effective_value(item, "fire_res")
	return int(round(total))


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
func calculate_pk_damage(raw_damage: float, target_defense: float = 0.0, attacker_class: String = "", target_fire_res: float = 0.0) -> int:
	var scaled: float = maxf(raw_damage, 0.0) * PK_DAMAGE_RATIO
	## 법사는 PK 시 상대 방어력을 무시하고, 대신 대상의 화염저항(%)만큼 피해를 줄인다(최대 75%).
	if attacker_class == "mage":
		var resist: float = clampf(maxf(target_fire_res, 0.0) / 100.0, 0.0, 0.75)
		return maxi(1, int(round(scaled * (1.0 - resist))))
	## 전사/궁수는 대상 방어력으로만 감소(화염저항 무시).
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
	# v18 스킬북 — 사용하면 해당 스킬을 배우거나 더 높은 단으로 올린다(직업·레벨 미달 · 낮은 단 거부 · 미소모).
	var skill_id: String = str(info.get("skill_id", ""))
	if skill_id != "":
		var book_tier: int = int(info.get("skill_tier", 1))
		var learn_result: Dictionary = learn_skill(skill_id, book_tier)
		if not bool(learn_result.get("ok", false)):
			return learn_result
		var book_left: int = int(item.get("count", 1)) - 1
		if book_left <= 0:
			inventory.remove_at(index)
			book_left = 0
		else:
			item["count"] = book_left
		sync_to_cloud()
		learn_result["remaining"] = book_left
		learn_result["item_id"] = item_id
		learn_result["name"] = item_name(item_id)
		return learn_result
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


## 착용 가능 여부 — 빈 문자열이면 착용 가능, 아니면 보여 줄 안내 문구.
## 직업 제한(class) → 요구 레벨(req_level) 순서로 검사한다.
func equip_block_reason(item_id: String, character: Dictionary) -> String:
	if character.is_empty():
		return "캐릭터 정보를 찾을 수 없습니다."
	var info: Dictionary = item_info(item_id)
	var slot_key: String = str(info.get("slot", ""))
	if not EQUIP_SLOTS.has(slot_key):
		return "착용할 수 없는 아이템입니다."
	var class_id: String = str(character.get("class", ""))
	if info.has("class") and str(info["class"]) != class_id:
		var class_name_text: String = str(CLASS_INFO.get(class_id, {}).get("name", ""))
		return "이 직업(%s)은 착용할 수 없습니다." % class_name_text
	var req: int = item_req_level(item_id)
	var level: int = int(character.get("level", 1))
	if level < req:
		return "Lv.%d 이상 착용 가능합니다." % req
	return ""


## 가방 장비(uid) 기준 착용 불가 사유 — 빈 문자열이면 착용 가능.
func equip_item_block_reason(uid: int) -> String:
	var inventory: Array = active_inventory()
	var index: int = find_item_index(inventory, uid)
	if index < 0:
		return "가방에서 아이템을 찾을 수 없습니다."
	return equip_block_reason(str(inventory[index].get("id", "")), active_character())


var last_equip_error: String = ""


## 가방의 장비를 해당 부위에 장착하고, 원래 끼고 있던 장비는 가방으로 돌려보낸다.
## 직업 제한 · 요구 레벨(req_level)을 만족하지 못하면 장착하지 않고 last_equip_error 에 안내를 남긴다.
func equip_item(uid: int) -> bool:
	last_equip_error = ""
	var character: Dictionary = active_character()
	if character.is_empty():
		last_equip_error = "캐릭터 정보를 찾을 수 없습니다."
		return false
	var inventory: Array = active_inventory()
	var index: int = find_item_index(inventory, uid)
	if index < 0:
		last_equip_error = "가방에서 아이템을 찾을 수 없습니다."
		return false
	var item: Dictionary = inventory[index]
	var item_id: String = str(item.get("id", ""))
	var block_reason: String = equip_block_reason(item_id, character)
	if block_reason != "":
		last_equip_error = block_reason
		return false
	var slot_key: String = str(item_info(item_id).get("slot", ""))
	inventory.remove_at(index)
	var equipment: Dictionary = active_equipment()
	var previous = equipment.get(slot_key)
	if typeof(previous) == TYPE_DICTIONARY and not previous.is_empty():
		inventory.append(previous)
	equipment[slot_key] = item
	recompute_effective_vitals(character, true)
	sync_to_cloud()
	return true


func unequip_slot(slot_key: String) -> bool:
	if not EQUIP_SLOTS.has(slot_key):
		return false
	var character: Dictionary = active_character()
	if character.is_empty():
		return false
	var equipment: Dictionary = active_equipment()
	var item = equipment.get(slot_key)
	if typeof(item) != TYPE_DICTIONARY or item.is_empty():
		return false
	equipment[slot_key] = null
	active_inventory().append(item)
	recompute_effective_vitals(character, true)
	sync_to_cloud()
	return true


## 상점 판매 목록에 있는 상품인지 — 소모품 + 상점 전용 기본 장비(Lv.1 · Lv.5)만.
func is_shop_item(item_id: String) -> bool:
	return SHOP_ITEM_IDS.has(item_id)


## 잡화상인 구매 처리. 상점 목록에 없는 장비(드랍 전용 Lv.10 이상 등)는 판매하지 않는다.
func buy_item(item_id: String) -> Dictionary:
	if not ITEM_INFO.has(item_id) or not is_shop_item(item_id):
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


## 판매가 — 상점 구매가의 50% (최소 1 G).
func sell_price(item_id: String) -> int:
	var price: int = int(item_info(item_id).get("price", 0))
	return maxi(1, int(price / 2.0))


## 가방 아이템을 잡화상인에게 판다 — 1개 단위(소모품은 1개씩, 장비는 낱개).
func sell_item(uid: int) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	var inventory: Array = active_inventory()
	var index: int = find_item_index(inventory, uid)
	if index < 0:
		return {"ok": false, "error": "가방에서 아이템을 찾을 수 없습니다."}
	var item: Dictionary = inventory[index]
	var item_id: String = str(item.get("id", ""))
	var price: int = sell_price(item_id)
	var display: String = item_short_name(item)
	var remaining: int = int(item.get("count", 1)) - 1
	if remaining <= 0:
		inventory.remove_at(index)
		remaining = 0
	else:
		item["count"] = remaining
	character["gold"] = int(character.get("gold", 0)) + price
	sync_to_cloud()
	return {"ok": true, "error": "", "item_id": item_id, "name": display, "price": price, "remaining": remaining}


## ---------------------------------------------------------------------------
## 대장장이 — 장비 강화 (무기·방어구 성공률 표 · 안전 구간 초과 실패 시 증발)
## ---------------------------------------------------------------------------
## 테스트 · 결정적 검증용 강화 굴림 고정값 — 0 이상이면 randf() 대신 이 값을 쓴다.
var enhance_roll_override: float = -1.0


func set_enhance_roll_override(value: float) -> void:
	enhance_roll_override = value


func is_equipment_item(item_id: String) -> bool:
	return ITEM_INFO.has(item_id) and EQUIP_SLOTS.has(str(item_info(item_id).get("slot", "")))


func enhancement_is_weapon(item_id: String) -> bool:
	return str(item_info(item_id).get("slot", "")) == "weapon"


## 강화 성공률 — current_level 에서 한 번 더 강화(target = current + 1)했을 때의 확률.
## 무기: +1~+6 100% · +7 30% · +8 15% · +9 이상 10% 고정.
## 방어구(투구·갑옷·장갑·신발·벨트·보조·반지·목걸이): +1~+4 100% · +5 30% · +6 15% · +7 이상 10% 고정.
func enhancement_success_rate(item_id: String, current_level: int) -> float:
	var target: int = maxi(0, current_level) + 1
	if enhancement_is_weapon(item_id):
		if target <= WEAPON_ENHANCE_SAFE_MAX:
			return 1.0
		if WEAPON_ENHANCE_RATES.has(target):
			return float(WEAPON_ENHANCE_RATES[target])
		return WEAPON_ENHANCE_HIGH_RATE
	if target <= ARMOR_ENHANCE_SAFE_MAX:
		return 1.0
	if ARMOR_ENHANCE_RATES.has(target):
		return float(ARMOR_ENHANCE_RATES[target])
	return ARMOR_ENHANCE_HIGH_RATE


func enhancement_percent(rate: float) -> int:
	return int(round(rate * 100.0))


## 안전 구간을 넘어 실패하면 장비가 파괴(증발)되는지.
func enhancement_destroys_on_failure(item_id: String, current_level: int) -> bool:
	return enhancement_success_rate(item_id, current_level) < 1.0


func enhancement_info(item: Dictionary) -> Dictionary:
	var item_id: String = str(item.get("id", ""))
	var current: int = item_enhance_level(item)
	var target: int = current + 1
	var rate: float = enhancement_success_rate(item_id, current)
	return {
		"item_id": item_id,
		"name": item_short_name(item),
		"level": current,
		"target": target,
		"rate": rate,
		"percent": enhancement_percent(rate),
		"will_destroy": rate < 1.0,
		"is_weapon": enhancement_is_weapon(item_id),
		"is_armor": not enhancement_is_weapon(item_id),
	}


## 장비 강화 실행 — source "equip"(ref = slot_key) 또는 "bag"(ref = uid).
## 성공하면 item["enhance"] 가 +1 되고(공격력/방어력 반영), 안전 구간을 넘겨 실패하면 장비가 증발한다.
func enhance_item(source: String, ref) -> Dictionary:
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	var item: Dictionary = {}
	var bag_index: int = -1
	var slot_key: String = ""
	if source == "equip":
		slot_key = str(ref)
		if not EQUIP_SLOTS.has(slot_key):
			return {"ok": false, "error": "알 수 없는 장비 부위입니다."}
		var equipped = active_equipment().get(slot_key)
		if typeof(equipped) != TYPE_DICTIONARY or equipped.is_empty():
			return {"ok": false, "error": "장착 중인 장비가 없습니다."}
		item = equipped
	elif source == "bag":
		bag_index = find_item_index(active_inventory(), int(ref))
		if bag_index < 0:
			return {"ok": false, "error": "가방에서 장비를 찾을 수 없습니다."}
		item = active_inventory()[bag_index]
	else:
		return {"ok": false, "error": "강화 대상이 올바르지 않습니다."}
	var item_id: String = str(item.get("id", ""))
	if not is_equipment_item(item_id):
		return {"ok": false, "error": "강화할 수 없는 아이템입니다."}
	var info: Dictionary = enhancement_info(item)
	var before_name: String = str(info["name"])
	var roll: float = enhance_roll_override if enhance_roll_override >= 0.0 else randf()
	var success: bool = roll < float(info["rate"])
	if success:
		item["enhance"] = int(info["target"])
		recompute_effective_vitals(character, true)
		sync_to_cloud()
		return {
			"ok": true, "error": "", "success": true, "destroyed": false,
			"item_id": item_id, "name": before_name, "new_name": item_short_name(item),
			"level": int(info["target"]), "target": int(info["target"]),
			"rate": float(info["rate"]), "percent": int(info["percent"]),
			"is_weapon": bool(info["is_weapon"]),
		}
	# 실패 — 안전 구간을 넘었으므로 장비가 파괴(증발)된다.
	if source == "equip":
		active_equipment()[slot_key] = null
	else:
		active_inventory().remove_at(bag_index)
	recompute_effective_vitals(character, true)
	sync_to_cloud()
	return {
		"ok": true, "error": "", "success": false, "destroyed": true,
		"item_id": item_id, "name": before_name, "new_name": "",
		"level": int(info["level"]), "target": int(info["target"]),
		"rate": float(info["rate"]), "percent": int(info["percent"]),
		"is_weapon": bool(info["is_weapon"]),
	}


## ---------------------------------------------------------------------------
## 장신구 제작 (반지 · 목걸이 · 벨트 — 제작 전용 · 상점 미판매 · 드랍 없음)
## ---------------------------------------------------------------------------
## 사냥터 몬스터 재료 + 골드로 normal/uncommon 장신구를 만든다. 레시피는 CRAFT_RECIPES 상수 참조.
func craft_recipe(recipe_id: String) -> Dictionary:
	for recipe in CRAFT_RECIPES:
		if str(recipe.get("id", "")) == recipe_id:
			return recipe
	return {}


## 제작 장소 등급별 레시피 목록 — class_id 를 주면 직업 전용 레시피(보조·30제·40제 장비)는 그 직업 것만, 공용(장신구)은 모두 돌려준다.
func craft_recipes_for_tier(tier: String, class_id: String = "") -> Array:
	var out: Array = []
	for recipe in CRAFT_RECIPES:
		if str(recipe.get("crafter_tier", CRAFTER_TIER_TOWN)) != tier:
			continue
		var result_id: String = str(recipe.get("result", ""))
		var item_class: String = str(item_info(result_id).get("class", ""))
		if class_id != "" and item_class != "" and item_class != class_id:
			continue
		out.append(recipe)
	return out


## 레시피가 요구하는 제작 장소 등급 — "town" · "field_30" · "field_40".
func recipe_crafter_tier(recipe_id: String) -> String:
	return str(craft_recipe(recipe_id).get("crafter_tier", CRAFTER_TIER_TOWN))


## 아이템 획득 경로 — "shop" · "craft_town" · "field_craft" · "boss_drop" · "boss_drop_region_11_12" · ""(장비 외).
func item_acquisition(item_id: String) -> String:
	if not ITEM_INFO.has(item_id):
		return ""
	var info: Dictionary = item_info(item_id)
	var slot_key: String = str(info.get("slot", ""))
	if not EQUIP_SLOTS.has(slot_key):
		return ""
	var req: int = item_req_level(item_id)
	if req >= 48:
		return "boss_drop_region_11_12"
	if req >= 30:
		return "field_craft"
	if slot_key == "offhand":
		return "craft_town"
	if [ "ring", "necklace", "belt" ].has(slot_key):
		return "craft_town"
	if SHOP_ITEM_IDS.has(item_id):
		return "shop"
	if item_grade(item_id) == ITEM_GRADE_UNCOMMON:
		return "boss_drop"
	return ""


## 아이템의 제작 장소 등급 — 마을 제작은 "town", 30제·40제 제작은 "field_30"/"field_40", 그 외 "".
func item_crafter_tier(item_id: String) -> String:
	var acq: String = item_acquisition(item_id)
	if acq == "craft_town":
		return CRAFTER_TIER_TOWN
	if acq == "field_craft":
		var req: int = item_req_level(item_id)
		return CRAFTER_TIER_FIELD_30 if req < 40 else CRAFTER_TIER_FIELD_40
	return ""


## 아이템의 지역 레벨 태그 — 30제 30 · 40제 40 · 48제 48 · 그 외 0.
func item_region_level(item_id: String) -> int:
	var req: int = item_req_level(item_id)
	return req if req >= 30 else 0


## 획득 경로 한국어 라벨 — 정보 패널 · 도감 · 안내용.
func item_acquisition_label(item_id: String) -> String:
	match item_acquisition(item_id):
		"shop":
			return "잡화상인 판매"
		"craft_town":
			return "대장장이 [제작]"
		"field_craft":
			return "%s 전용 제작" % str(CRAFTER_TIER_LABELS.get(item_crafter_tier(item_id), "사냥터 제작상인"))
		"boss_drop":
			return "보스 드랍"
		"boss_drop_region_11_12":
			return "11~12구역 보스 전용 드랍"
		_:
			return ""


## 가방 안의 특정 아이템 총 보유 수량 (재료는 겹쳐 쌓이는 stackable).
func inventory_item_count(item_id: String) -> int:
	var total: int = 0
	for entry in active_inventory():
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == item_id:
			total += int(entry.get("count", 1))
	return total


## 레시피 재료 목록을 [{id, name, need, have, ok}] 배열로 돌려준다 — 제작 UI 표시용.
func craft_material_status(recipe_id: String) -> Array:
	var recipe: Dictionary = craft_recipe(recipe_id)
	var out: Array = []
	if recipe.is_empty():
		return out
	var mats: Dictionary = recipe.get("materials", {})
	for mat_id in mats.keys():
		var need: int = int(mats[mat_id])
		var have: int = inventory_item_count(str(mat_id))
		out.append({"id": str(mat_id), "name": item_name(str(mat_id)), "need": need, "have": have, "ok": have >= need})
	return out


## 레시피 제작 가능 여부 — 빈 문자열이면 제작 가능, 아니면 안내 문구.
func craft_block_reason(recipe_id: String, via_tier: String = CRAFTER_TIER_TOWN) -> String:
	var recipe: Dictionary = craft_recipe(recipe_id)
	if recipe.is_empty():
		return "제작 레시피를 찾을 수 없습니다."
	var required_tier: String = str(recipe.get("crafter_tier", CRAFTER_TIER_TOWN))
	if required_tier != via_tier:
		if required_tier == CRAFTER_TIER_FIELD_30 or required_tier == CRAFTER_TIER_FIELD_40:
			return "이 제작법은 Lv.%d 사냥터 제작상인에게서만 만들 수 있습니다." % int(recipe.get("region_level", 0))
		return "이 제작법은 마을 대장장이 [제작]에서만 만들 수 있습니다."
	var character: Dictionary = active_character()
	if character.is_empty():
		return "캐릭터 정보를 찾을 수 없습니다."
	for mat in craft_material_status(recipe_id):
		if not bool(mat["ok"]):
			return "재료가 부족합니다: %s (%d/%d)" % [str(mat["name"]), int(mat["have"]), int(mat["need"])]
	var gold_cost: int = int(recipe.get("gold", 0))
	if int(character.get("gold", 0)) < gold_cost:
		return "골드가 부족합니다. (%s/%s G)" % [_format_number(int(character.get("gold", 0))), _format_number(gold_cost)]
	var result_id: String = str(recipe.get("result", ""))
	if not inventory_can_accept(result_id):
		return "가방이 가득 찼습니다. (최대 %d칸)" % active_bag_capacity()
	return ""


func can_craft(recipe_id: String, via_tier: String = CRAFTER_TIER_TOWN) -> bool:
	return craft_block_reason(recipe_id, via_tier) == ""


## 장신구 제작 실행 — 재료(몬스터 드랍)와 골드를 소모하고 result 아이템 1개를 가방에 넣는다.
func craft_item(recipe_id: String, via_tier: String = CRAFTER_TIER_TOWN) -> Dictionary:
	var recipe: Dictionary = craft_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "error": "제작 레시피를 찾을 수 없습니다."}
	var character: Dictionary = active_character()
	if character.is_empty():
		return {"ok": false, "error": "캐릭터 정보를 찾을 수 없습니다."}
	var block: String = craft_block_reason(recipe_id, via_tier)
	if block != "":
		return {"ok": false, "error": block}
	var result_id: String = str(recipe.get("result", ""))
	var gold_cost: int = int(recipe.get("gold", 0))
	var mats: Dictionary = recipe.get("materials", {})
	var inventory: Array = active_inventory()
	# 재료 차감 — stackable 항목의 count 를 줄이고 0 이면 제거한다.
	for mat_id in mats.keys():
		var remaining: int = int(mats[mat_id])
		var i: int = 0
		while i < inventory.size() and remaining > 0:
			var entry = inventory[i]
			if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == str(mat_id):
				var take: int = mini(remaining, int(entry.get("count", 1)))
				remaining -= take
				entry["count"] = int(entry.get("count", 1)) - take
				if int(entry["count"]) <= 0:
					inventory.remove_at(i)
					continue
			i += 1
	character["gold"] = int(character.get("gold", 0)) - gold_cost
	_add_item_to_list(inventory, result_id, 1)
	sync_to_cloud()
	return {
		"ok": true, "error": "", "recipe_id": recipe_id, "item_id": result_id,
		"name": item_name(result_id), "gold": gold_cost, "materials": mats.duplicate(true),
	}


func _format_number(value: int) -> String:
	var s: String = str(maxi(0, value))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out


## ---------------------------------------------------------------------------
## 장비 외형 요약 — 착용한 6개 전투 장비의 외형 등급(0~3)을 온라인 접속자에게도 전달한다.
## ---------------------------------------------------------------------------
## 요구 레벨 → 외형 티어: Lv.1~5 0(허름한 장비) · Lv.10 1 · Lv.20 2 · Lv.30+ 3(정예/황금/오라).
## 반환 예: {"weapon": 2, "offhand": 1, "helmet": 2, "armor": 2} — 장착하지 않은 부위는 생략.
func equipment_visual_summary(character: Dictionary) -> Dictionary:
	if character.is_empty():
		return {}
	var equipment = character.get("equipment", null)
	if typeof(equipment) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = {}
	var class_id: String = str(character.get("class", ""))
	if class_id != "":
		out["class"] = class_id
	for slot_key in ["weapon", "offhand", "helmet", "armor"]:
		var item = (equipment as Dictionary).get(slot_key, null)
		if typeof(item) != TYPE_DICTIONARY or item.is_empty():
			continue
		var item_id: String = str(item.get("id", ""))
		if item_id == "" or not is_equipment_item(item_id):
			continue
		out[slot_key] = equipment_visual_tier_for_req(item_req_level(item_id))
	return out


## 요구 레벨 → 외형 티어 (0: Lv.1~5 · 1: Lv.10 · 2: Lv.20 · 3: Lv.30 이상).
func equipment_visual_tier_for_req(req_level: int) -> int:
	if req_level >= 30:
		return 3
	if req_level >= 20:
		return 2
	if req_level >= 10:
		return 1
	return 0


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
