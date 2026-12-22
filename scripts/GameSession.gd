extends Node

## KINGrpg 세션 상태 (자동 로드).
## 타이틀에서 고른 로그인 모드와 계정당 3칸 캐릭터 슬롯을 보관한다.
## 게스트 모드는 데이터를 저장하지 않으므로 앱이 종료되면 모두 초기화된다.

const MODE_GUEST := "guest"
const MODE_GOOGLE := "google"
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

var login_mode: String = MODE_GUEST
var characters: Array = [{}, {}, {}]


func _ready() -> void:
	while characters.size() < SLOT_COUNT:
		characters.append({})


func is_guest() -> bool:
	return login_mode == MODE_GUEST


func mode_label() -> String:
	if login_mode == MODE_GUEST:
		return "게스트 모드 (저장 안 됨)"
	return "구글 로그인"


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
	}
	return true


func delete_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if character_in_slot(slot_index).is_empty():
		return false
	characters[slot_index] = {}
	return true


func reset_session(mode: String) -> void:
	login_mode = mode
	characters = [{}, {}, {}]
