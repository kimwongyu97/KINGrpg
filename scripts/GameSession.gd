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

const STARTER_WEAPON := {
	"warrior": "starter_sword",
	"ranger": "starter_bow",
	"mage": "starter_staff",
}

const ITEM_INFO := {
	"potion_hp": {"name": "체력 물약", "slot": "consumable", "tier": "일반", "desc": "HP 50 회복", "price": 80, "color": Color(0.86, 0.27, 0.3, 1)},
	"potion_mp": {"name": "마력 물약", "slot": "consumable", "tier": "일반", "desc": "MP 30 회복", "price": 100, "color": Color(0.27, 0.5, 0.9, 1)},
	"starter_sword": {"name": "견습생의 검", "slot": "weapon", "class": "warrior", "tier": "일반", "desc": "공격 +4", "price": 350, "color": Color(0.8, 0.82, 0.88, 1)},
	"starter_bow": {"name": "견습생의 활", "slot": "weapon", "class": "ranger", "tier": "일반", "desc": "공격 +3", "price": 350, "color": Color(0.62, 0.45, 0.26, 1)},
	"starter_staff": {"name": "견습생의 지팡이", "slot": "weapon", "class": "mage", "tier": "일반", "desc": "마공 +4", "price": 350, "color": Color(0.72, 0.45, 0.85, 1)},
	"iron_glove": {"name": "무쇠 장갑", "slot": "glove", "tier": "일반", "desc": "방어 +2", "price": 220, "color": Color(0.62, 0.65, 0.7, 1)},
	"cloth_hat": {"name": "천 모자", "slot": "hat", "tier": "일반", "desc": "방어 +1", "price": 250, "color": Color(0.85, 0.75, 0.5, 1)},
	"cloth_top": {"name": "수련생 상의", "slot": "top", "tier": "일반", "desc": "방어 +2", "price": 180, "color": Color(0.82, 0.84, 0.9, 1)},
	"leather_shoes": {"name": "가죽 신발", "slot": "shoes", "tier": "일반", "desc": "방어 +1", "price": 120, "color": Color(0.5, 0.34, 0.2, 1)},
	"leather_belt": {"name": "가죽 벨트", "slot": "belt", "tier": "일반", "desc": "방어 +1", "price": 150, "color": Color(0.55, 0.36, 0.2, 1)},
	"traveler_cape": {"name": "초보 망토", "slot": "cape", "tier": "일반", "desc": "방어 +1", "price": 200, "color": Color(0.3, 0.42, 0.7, 1)},
	"oak_shield": {"name": "참나무 방패", "slot": "offhand", "class": "warrior", "tier": "일반", "desc": "방어 +3", "price": 300, "color": Color(0.6, 0.45, 0.25, 1)},
	"leather_quiver": {"name": "가죽 화살통", "slot": "offhand", "class": "ranger", "tier": "일반", "desc": "명중 +2", "price": 300, "color": Color(0.55, 0.38, 0.22, 1)},
	"apprentice_orb": {"name": "견습 보주", "slot": "offhand", "class": "mage", "tier": "일반", "desc": "마공 +2", "price": 300, "color": Color(0.45, 0.7, 0.92, 1)},
	"steel_sword": {"name": "+3 강철 검", "slot": "weapon", "class": "warrior", "tier": "일반", "desc": "공격 +22", "price": 4200, "color": Color(0.78, 0.85, 0.95, 1)},
	"sharp_boots": {"name": "+5 민첩의 장화", "slot": "shoes", "tier": "일반", "desc": "방어 +9 · 민첩 +3", "price": 3800, "color": Color(0.42, 0.55, 0.35, 1)},
}

## 광장을 거니는 다른 모험가(시뮬레이션). 1:1 거래 상대이자 1:1 거래 시 실제로 골드 · 아이템이 오간다.
const SIM_PLAYERS := [
	{
		"name": "검성민수", "class": "warrior", "gender": "male", "hair_style": "short_cut", "hair_color": "brown",
		"level": 7, "gold": 12400, "greeting": "검 한 자루면 사냥은 식은 죽 먹기지.",
		"stats": {"str": 15, "vit": 12, "int": 7, "dex": 10, "mp": 7, "luk": 9},
		"items": [{"id": "steel_sword", "count": 1}, {"id": "potion_hp", "count": 3}],
	},
	{
		"name": "궁수하린", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black",
		"level": 5, "gold": 8300, "greeting": "바람이 좋네요. 활 쏘기 딱 좋은 날이에요!",
		"stats": {"str": 8, "vit": 9, "int": 7, "dex": 16, "mp": 8, "luk": 11},
		"items": [{"id": "sharp_boots", "count": 1}, {"id": "potion_mp", "count": 2}],
	},
	{
		"name": "법사도니", "class": "mage", "gender": "female", "hair_style": "wave", "hair_color": "white",
		"level": 6, "gold": 15100, "greeting": "불꽃 마법 한 방이면 충분해요.",
		"stats": {"str": 7, "vit": 8, "int": 17, "dex": 8, "mp": 14, "luk": 7},
		"items": [{"id": "apprentice_orb", "count": 1}, {"id": "potion_mp", "count": 4}],
	},
	{
		"name": "초보영수", "class": "warrior", "gender": "male", "hair_style": "buzz", "hair_color": "black",
		"level": 2, "gold": 1200, "greeting": "안녕하세요! 막 마을에 온 초보 모험가예요.",
		"stats": {"str": 10, "vit": 9, "int": 7, "dex": 7, "mp": 7, "luk": 8},
		"items": [{"id": "leather_belt", "count": 1}, {"id": "potion_hp", "count": 2}],
	},
]

var login_mode: String = MODE_GUEST
var characters: Array = [{}, {}, {}]
var active_slot: int = -1
var trade_partners: Dictionary = {}
var _next_uid: int = 1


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
	active_slot = -1
	trade_partners = {}
	_next_uid = 1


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
	if character.is_empty() or character.has("gold"):
		return
	var class_id: String = str(character.get("class", "warrior"))
	var stats: Dictionary = character.get("stats", {})
	var vit: int = int(stats.get("vit", BASE_STAT_VALUE))
	var mp_stat: int = int(stats.get("mp", BASE_STAT_VALUE))
	var max_hp: int = 100 + vit * 10
	var max_mana: int = 40 + mp_stat * 5
	character["level"] = 1
	character["max_hp"] = max_hp
	character["hp"] = max_hp
	character["max_mana"] = max_mana
	character["mana"] = max_mana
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


func make_item(item_id: String, count: int = 1) -> Dictionary:
	if not ITEM_INFO.has(item_id):
		return {}
	_next_uid += 1
	return {"uid": _next_uid, "id": item_id, "count": count}


func _append_item_to_list(list: Array, item: Dictionary) -> void:
	if item.is_empty():
		return
	var info: Dictionary = item_info(str(item.get("id", "")))
	if str(info.get("slot", "")) == "consumable":
		for existing in list:
			if typeof(existing) == TYPE_DICTIONARY and str(existing.get("id", "")) == str(item.get("id", "")):
				existing["count"] = int(existing.get("count", 1)) + int(item.get("count", 1))
				return
	list.append(item)


func _add_item_to_list(list: Array, item_id: String, count: int) -> Dictionary:
	var item: Dictionary = make_item(item_id, count)
	if item.is_empty():
		return {}
	var info: Dictionary = item_info(item_id)
	if str(info.get("slot", "")) == "consumable":
		for existing in list:
			if typeof(existing) == TYPE_DICTIONARY and str(existing.get("id", "")) == item_id:
				existing["count"] = int(existing.get("count", 1)) + count
				return existing
	list.append(item)
	return item


func active_gold() -> int:
	return int(active_character().get("gold", 0))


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
	_add_item_to_list(active_inventory(), item_id, count)
	return true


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
	character["gold"] = int(character.get("gold", 0)) - price
	_add_item_to_list(active_inventory(), item_id, 1)
	return {"ok": true, "error": "", "price": price}


func partner_state(partner_name: String) -> Dictionary:
	if trade_partners.has(partner_name):
		return trade_partners[partner_name]
	for template in SIM_PLAYERS:
		if str(template.get("name", "")) == partner_name:
			var state: Dictionary = template.duplicate(true)
			state.erase("items")
			var inventory: Array = []
			for entry in template.get("items", []):
				inventory.append(make_item(str(entry["id"]), int(entry.get("count", 1))))
			state["inventory"] = inventory
			trade_partners[partner_name] = state
			return state
	return {}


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
	return {
		"ok": true,
		"error": "",
		"my_gold": int(character["gold"]),
		"partner_gold": int(partner["gold"]),
		"moved_to_partner": my_items,
		"moved_to_me": partner_items,
	}
