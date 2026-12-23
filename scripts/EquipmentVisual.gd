class_name EquipmentVisual
extends RefCounted

## KINGrpg v15 — AI 도트 장비 외형 레이어 (PNG 텍스처 합성).
##
## 캐릭터 스프라이트(128×128 · 64×64 논리 도트 2×2 블록) 위에 장비별 투명 PNG 레이어를
## 그대로 겹쳐 그린다. 코드로 사각형을 그리던 v14 오버레이는 전부 제거했다.
##
## 레이어 파일: res://assets/sprites/equip/equip_<slot>_<class>_t<tier>_<gender>.png
##  · slot:   armor(갑옷) · helmet(투구) · offhand(보조) · weapon(무기)
##  · class:  warrior · ranger · mage
##  · tier:   0(Lv.1~5 허름) · 1(Lv.10) · 2(Lv.20) · 3(Lv.30+)
##  · gender: male · female
## 성별 파일이 없으면 성별 없는 equip_<slot>_<class>_t<tier>.png 로 폴백하고,
## 둘 다 없으면 그 부위는 그리지 않는다(안전).
##
## 시각 티어는 착용 아이템의 요구 레벨(req_level)에서 나온다: Lv.1~5 → 0 · Lv.10 → 1 · Lv.20 → 2 · Lv.30+ → 3.
## 기본 바디는 성별 공용 속옷 바디(base_male_underwear / base_female_underwear)를 쓰고,
## 그 위에 헤어 오버레이 → 갑옷 → 투구 → 보조 → 무기 순서로 합성한다.
## TownActor · CharacterPreview · CharacterPortrait 가 모두 이 파일의 draw_overlays() 를 공유한다.

const SPRITE_DIR := "res://assets/sprites/"
const EQUIP_DIR := "res://assets/sprites/equip/"
const SPRITE_SIZE := 128.0
## 요약·정규화 대상이 되는 보이는 4부위.
const VISIBLE_SLOTS := ["weapon", "offhand", "helmet", "armor"]
## 실제로 그리는 순서 — 갑옷(망토·몸통) → 투구 → 보조 → 무기 (헤어는 호출부가 먼저 그린다).
const DRAW_ORDER := ["armor", "helmet", "offhand", "weapon"]
## 직업별 장비 레이어가 존재하는 직업.
const CLASS_KEYS := ["warrior", "ranger", "mage"]

## 텍스처 캐시 — key: 리소스 경로, value: Texture2D 또는 null(없음).
static var _texture_cache: Dictionary = {}


## 요구 레벨 → 외형 티어. Lv.1~5 → 0 · Lv.10 → 1 · Lv.20 → 2 · Lv.30 이상 → 3.
static func tier_for_req_level(req_level: int) -> int:
	if req_level >= 30:
		return 3
	if req_level >= 20:
		return 2
	if req_level >= 10:
		return 1
	return 0


## 아이템 ID → 외형 티어 (장비가 아니면 -1).
static func tier_for_item(item_id: String) -> int:
	if item_id == "" or not GameSession.is_equipment_item(item_id):
		return -1
	return tier_for_req_level(GameSession.item_req_level(item_id))


## 장비 딕셔너리에서 보이는 4부위(무기·보조·투구·갑옷)의 티어 요약을 만든다.
## 예: {"weapon": 1, "offhand": 1, "helmet": 1, "armor": 1}
static func summary_for_equipment(equipment) -> Dictionary:
	if typeof(equipment) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = {}
	for slot_key in VISIBLE_SLOTS:
		var item = (equipment as Dictionary).get(slot_key, null)
		if typeof(item) != TYPE_DICTIONARY or item.is_empty():
			continue
		var item_id: String = str(item.get("id", ""))
		if item_id == "" or not GameSession.is_equipment_item(item_id):
			continue
		out[slot_key] = tier_for_req_level(GameSession.item_req_level(item_id))
	return out


## 클라우드/프레즌스로 들어온 외형 요약을 정규화한다 — 알 수 없는 값은 무시하고 티어는 0~3 으로 자른다.
static func normalize_visual(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var src: Dictionary = raw
	var out: Dictionary = {}
	if src.has("class"):
		var cls: String = str(src.get("class", ""))
		if cls != "":
			out["class"] = cls
	for slot_key in VISIBLE_SLOTS:
		if not src.has(slot_key):
			continue
		var value = src.get(slot_key, -1)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			continue
		var tier: int = int(value)
		if tier < 0:
			continue
		out[slot_key] = clampi(tier, 0, 3)
	return out


## 보이는 부위 중 가장 높은 티어 (없으면 -1). UI 뱃지·테스트용.
static func max_tier(visual: Dictionary) -> int:
	var best: int = -1
	for slot_key in VISIBLE_SLOTS:
		if visual.has(slot_key):
			best = maxi(best, int(visual[slot_key]))
	return best


## 성별 문자열을 male / female 로 정규화한다.
static func gender_key(gender_id: String) -> String:
	return "female" if gender_id == "female" else "male"


## 직업 문자열 → 장비 레이어 직업 키. 노비스·알 수 없는 값은 warrior 레이어로 폴백한다.
static func class_key(class_id: String) -> String:
	if CLASS_KEYS.has(class_id):
		return class_id
	var from_visual: String = class_id
	if from_visual == "novice" or from_visual == "":
		return "warrior"
	return "warrior"


## 직업·성별이 확정된 장비 외형 요약에서 직업 키를 찾는다 — 인자 class_id 우선, 없으면 visual["class"].
static func resolve_class(class_id: String, visual: Dictionary) -> String:
	var cls: String = class_id
	if cls == "" or not CLASS_KEYS.has(cls):
		cls = str(visual.get("class", ""))
	if CLASS_KEYS.has(cls):
		return cls
	return "warrior"


## 플레이어 캐릭터의 기본 바디(속옷) 스프라이트 이름 — 맨손 · 속옷 차림 기본 바디.
static func base_body_sprite_name(gender_id: String) -> String:
	return "base_%s_underwear" % gender_key(gender_id)


## 레이어 스프라이트 리소스 이름 (예: equip_armor_warrior_t2_male).
static func layer_sprite_name(slot: String, class_id: String, tier: int, gender_id: String) -> String:
	return "equip_%s_%s_t%d_%s" % [slot, class_key(class_id), clampi(tier, 0, 3), gender_key(gender_id)]


## 레이어 텍스처 리소스 경로 목록 — 성별 전용 → 성별 공용(유니섹스) 순서.
static func layer_candidate_paths(slot: String, class_id: String, tier: int, gender_id: String) -> Array:
	return [
		EQUIP_DIR + layer_sprite_name(slot, class_id, tier, gender_id) + ".png",
		EQUIP_DIR + "equip_%s_%s_t%d.png" % [slot, class_key(class_id), clampi(tier, 0, 3)],
	]


## 슬롯·직업·티어·성별에 해당하는 장비 레이어 텍스처 (없으면 null).
static func texture_for(slot: String, class_id: String, tier: int, gender_id: String) -> Texture2D:
	if tier < 0 or not VISIBLE_SLOTS.has(slot):
		return null
	for path in layer_candidate_paths(slot, class_id, tier, gender_id):
		if _texture_cache.has(path):
			var cached = _texture_cache[path]
			if cached != null:
				return cached
			continue
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		_texture_cache[path] = tex
		if tex != null:
			return tex
	return null


## 존재하는 레이어의 리소스 경로 (테스트 · 검증용). 없으면 "".
static func texture_path_for(slot: String, class_id: String, tier: int, gender_id: String) -> String:
	if tier < 0 or not VISIBLE_SLOTS.has(slot):
		return ""
	for path in layer_candidate_paths(slot, class_id, tier, gender_id):
		if ResourceLoader.exists(path):
			return path
	return ""


## 지금 그려야 할 장비 레이어 목록(그리는 순서). 각 항목: {"slot", "tier", "sprite", "path"}.
## visual 예: {"weapon": 2, "offhand": 1, "helmet": 2, "armor": 2}
static func layers_for(class_id: String, visual: Dictionary, gender_id: String = "male") -> Array:
	var out: Array = []
	if visual.is_empty():
		return out
	var cls: String = resolve_class(class_id, visual)
	for slot_key in DRAW_ORDER:
		if not visual.has(slot_key):
			continue
		var tier: int = int(visual[slot_key])
		if tier < 0:
			continue
		var path: String = texture_path_for(slot_key, cls, tier, gender_id)
		if path == "":
			continue
		out.append({
			"slot": slot_key,
			"tier": clampi(tier, 0, 3),
			"sprite": layer_sprite_name(slot_key, cls, tier, gender_id),
			"path": path,
		})
	return out


## 갑옷(상의)을 입었는지 — 없으면 속옷 기본 바디가 그대로 보인다.
static func has_armor(visual: Dictionary) -> bool:
	return visual.has("armor") and int(visual["armor"]) >= 0


## 무기를 들었는지 — 없으면 맨손(무기 레이어를 그리지 않는다).
static func has_weapon(visual: Dictionary) -> bool:
	return visual.has("weapon") and int(visual["weapon"]) >= 0


## 장착 장비 PNG 레이어를 스프라이트 사각형에 순서대로 합성한다.
## visual 예: {"weapon": 2, "offhand": 1, "helmet": 2, "armor": 2}
static func draw_overlays(canvas: CanvasItem, sprite_rect: Rect2, class_id: String, visual: Dictionary, gender_id: String = "male") -> void:
	if visual.is_empty():
		return
	for layer in layers_for(class_id, visual, gender_id):
		var tex: Texture2D = texture_for(str(layer["slot"]), resolve_class(class_id, visual), int(layer["tier"]), gender_id)
		if tex != null:
			canvas.draw_texture_rect(tex, sprite_rect, false)


## 텍스처 캐시 비우기 (테스트용).
static func clear_cache() -> void:
	_texture_cache.clear()
