extends Node

## KINGrpg 세션 상태 (자동 로드).
## 타이틀에서 고른 로그인 모드와 계정당 3칸 캐릭터 슬롯을 보관한다.
## 게스트 모드는 데이터를 저장하지 않으므로 앱이 종료되면 모두 초기화된다.

const MODE_GUEST := "guest"
const MODE_GOOGLE := "google"
const SLOT_COUNT := 3
const STAT_BONUS_POINTS := 10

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


func create_character(slot_index: int, class_id: String, stats: Dictionary) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if not CLASS_INFO.has(class_id):
		return false
	if not character_in_slot(slot_index).is_empty():
		return false
	var saved_stats: Dictionary = {}
	for stat_key in STAT_ORDER:
		saved_stats[stat_key] = int(stats.get(stat_key, 0))
	characters[slot_index] = {"class": class_id, "stats": saved_stats}
	return true


func reset_session(mode: String) -> void:
	login_mode = mode
	characters = [{}, {}, {}]
