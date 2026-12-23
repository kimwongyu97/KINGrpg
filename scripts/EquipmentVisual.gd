class_name EquipmentVisual
extends RefCounted

## KINGrpg v14 — 장착 장비 외형 오버레이 (도트 픽셀 아트).
##
## 캐릭터 스프라이트(128×128 논리 좌표) 위에 무기 · 보조 · 투구 · 갑옷을 장비 티어별로 직접 그린다.
##  · Tier 0 (Lv.1~5):  허름한 천/가죽 튜닉 · 나무/녹슨 무기 · 작은 나무 방패/구식 화살통/투명 유리 보주
##  · Tier 1 (Lv.10):   조금 더 갖춰진 철제/가죽 아머 · 사냥꾼 망토/어깨패드 · 깔끔한 무기/보조
##  · Tier 2 (Lv.20):   기사단/윈드/아케인 세트 (투구 깃털·뿔장식, 망토, 빛나는 검/장궁/룬 지팡이)
##  · Tier 3 (Lv.30~48): 정예/황금/마력 오라 세트 (화려한 투구·어깨갑주·망토·빛나는 무기 이펙트)
##
## 시각 티어는 착용 아이템의 요구 레벨(req_level)에서 나온다: Lv.1~5 → 0 · Lv.10 → 1 · Lv.20 → 2 · Lv.30+ → 3.
## TownActor · CharacterPreview · CharacterPortrait 가 모두 이 파일의 draw_overlays() 를 공유한다.

const SPRITE_SIZE := 128.0
const VISIBLE_SLOTS := ["weapon", "offhand", "helmet", "armor"]

## 직업별 티어 팔레트 — main(천/가죽/판금), trim(테두리), metal(금속/광택), accent(포인트), glow(오라).
const PALETTES := {
	"warrior": {
		0: {"main": Color(0.50, 0.38, 0.27, 1.0), "trim": Color(0.34, 0.25, 0.17, 1.0), "metal": Color(0.60, 0.58, 0.52, 1.0), "accent": Color(0.42, 0.36, 0.3, 1.0)},
		1: {"main": Color(0.52, 0.56, 0.66, 1.0), "trim": Color(0.32, 0.36, 0.48, 1.0), "metal": Color(0.80, 0.84, 0.92, 1.0), "accent": Color(0.72, 0.2, 0.18, 1.0)},
		2: {"main": Color(0.56, 0.66, 0.86, 1.0), "trim": Color(0.26, 0.36, 0.62, 1.0), "metal": Color(0.9, 0.95, 1.0, 1.0), "accent": Color(0.9, 0.24, 0.22, 1.0), "glow": Color(0.55, 0.8, 1.0, 0.42)},
		3: {"main": Color(0.82, 0.64, 0.22, 1.0), "trim": Color(0.55, 0.16, 0.12, 1.0), "metal": Color(1.0, 0.93, 0.62, 1.0), "accent": Color(1.0, 0.32, 0.24, 1.0), "glow": Color(1.0, 0.84, 0.32, 0.5)},
	},
	"ranger": {
		0: {"main": Color(0.36, 0.5, 0.3, 1.0), "trim": Color(0.28, 0.34, 0.2, 1.0), "metal": Color(0.62, 0.5, 0.32, 1.0), "accent": Color(0.5, 0.36, 0.22, 1.0)},
		1: {"main": Color(0.3, 0.52, 0.36, 1.0), "trim": Color(0.42, 0.3, 0.18, 1.0), "metal": Color(0.72, 0.62, 0.42, 1.0), "accent": Color(0.86, 0.78, 0.5, 1.0)},
		2: {"main": Color(0.34, 0.62, 0.58, 1.0), "trim": Color(0.2, 0.4, 0.46, 1.0), "metal": Color(0.82, 0.96, 0.9, 1.0), "accent": Color(0.94, 0.92, 0.7, 1.0), "glow": Color(0.5, 0.95, 0.8, 0.4)},
		3: {"main": Color(0.24, 0.5, 0.34, 1.0), "trim": Color(0.78, 0.62, 0.2, 1.0), "metal": Color(0.98, 0.94, 0.6, 1.0), "accent": Color(0.9, 0.85, 0.4, 1.0), "glow": Color(0.55, 1.0, 0.55, 0.45)},
	},
	"mage": {
		0: {"main": Color(0.44, 0.36, 0.56, 1.0), "trim": Color(0.32, 0.26, 0.42, 1.0), "metal": Color(0.68, 0.72, 0.9, 1.0), "accent": Color(0.56, 0.7, 0.9, 1.0)},
		1: {"main": Color(0.42, 0.32, 0.66, 1.0), "trim": Color(0.3, 0.2, 0.48, 1.0), "metal": Color(0.72, 0.8, 1.0, 1.0), "accent": Color(0.5, 0.82, 1.0, 1.0)},
		2: {"main": Color(0.36, 0.3, 0.78, 1.0), "trim": Color(0.22, 0.16, 0.5, 1.0), "metal": Color(0.82, 0.9, 1.0, 1.0), "accent": Color(0.55, 0.95, 1.0, 1.0), "glow": Color(0.5, 0.75, 1.0, 0.42)},
		3: {"main": Color(0.5, 0.24, 0.72, 1.0), "trim": Color(0.85, 0.66, 0.24, 1.0), "metal": Color(1.0, 0.94, 0.66, 1.0), "accent": Color(0.78, 0.92, 1.0, 1.0), "glow": Color(0.75, 0.55, 1.0, 0.5)},
	},
	"novice": {
		0: {"main": Color(0.5, 0.52, 0.6, 1.0), "trim": Color(0.36, 0.38, 0.48, 1.0), "metal": Color(0.72, 0.74, 0.82, 1.0), "accent": Color(0.5, 0.62, 0.86, 1.0)},
		1: {"main": Color(0.48, 0.56, 0.72, 1.0), "trim": Color(0.32, 0.4, 0.58, 1.0), "metal": Color(0.82, 0.86, 0.94, 1.0), "accent": Color(0.62, 0.76, 1.0, 1.0)},
		2: {"main": Color(0.46, 0.6, 0.84, 1.0), "trim": Color(0.28, 0.42, 0.66, 1.0), "metal": Color(0.9, 0.94, 1.0, 1.0), "accent": Color(0.72, 0.88, 1.0, 1.0), "glow": Color(0.6, 0.82, 1.0, 0.4)},
		3: {"main": Color(0.72, 0.64, 0.36, 1.0), "trim": Color(0.5, 0.32, 0.18, 1.0), "metal": Color(1.0, 0.94, 0.66, 1.0), "accent": Color(1.0, 0.82, 0.42, 1.0), "glow": Color(1.0, 0.86, 0.4, 0.46)},
	},
}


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


static func palette_for(class_id: String, tier: int) -> Dictionary:
	var cls: String = class_id if PALETTES.has(class_id) else "novice"
	var pal: Dictionary = PALETTES[cls]
	return pal.get(clampi(tier, 0, 3), pal[0])


## 스프라이트 128 좌표계의 픽셀 사각형을 그린다.
static func _px(canvas: CanvasItem, sprite_rect: Rect2, x: float, y: float, w: float, h: float, color: Color) -> void:
	var s: float = sprite_rect.size.x / SPRITE_SIZE
	canvas.draw_rect(Rect2(sprite_rect.position + Vector2(x, y) * s, Vector2(w, h) * s), color)


## 장착 장비 오버레이 전체를 그린다.
## visual 예: {"weapon": 2, "offhand": 1, "helmet": 2, "armor": 2}
static func draw_overlays(canvas: CanvasItem, sprite_rect: Rect2, class_id: String, visual: Dictionary) -> void:
	if visual.is_empty():
		return
	var cls: String = class_id if class_id != "" else str(visual.get("class", ""))
	if cls == "" or not PALETTES.has(cls):
		cls = "novice"
	var armor_tier: int = int(visual.get("armor", -1))
	var helmet_tier: int = int(visual.get("helmet", -1))
	var weapon_tier: int = int(visual.get("weapon", -1))
	var offhand_tier: int = int(visual.get("offhand", -1))
	# 1) 망토 (Tier 1 이상 갑옷 — Tier 2+ 는 더 길고 화려하게)
	if armor_tier >= 1:
		_draw_cape(canvas, sprite_rect, cls, armor_tier)
	# 2) 갑옷 (몸통 · 어깨 · 허리)
	if armor_tier >= 0:
		_draw_armor(canvas, sprite_rect, cls, armor_tier)
	# 3) 투구 (머리 위)
	if helmet_tier >= 0:
		_draw_helmet(canvas, sprite_rect, cls, helmet_tier)
	# 4) 보조 장비 (왼쪽 손 — 방패/화살통/보주)
	if offhand_tier >= 0:
		_draw_offhand(canvas, sprite_rect, cls, offhand_tier)
	# 5) 무기 (오른쪽 손 — 검/활/지팡이)
	if weapon_tier >= 0:
		_draw_weapon(canvas, sprite_rect, cls, weapon_tier)


static func _draw_cape(canvas: CanvasItem, r: Rect2, cls: String, tier: int) -> void:
	var pal: Dictionary = palette_for(cls, tier)
	var main: Color = pal["main"]
	var trim: Color = pal["trim"]
	# 뒷등 망토 — 몸 뒤쪽(왼쪽)으로 살짝 펄럭이게 그린다.
	if tier >= 2:
		var glow: Color = pal.get("glow", Color(1, 1, 1, 0.3))
		_px(canvas, r, 34, 68, 26, 38, Color(main.r, main.g, main.b, 0.55))
		_px(canvas, r, 30, 72, 6, 30, Color(glow.r, glow.g, glow.b, 0.5))
		_px(canvas, r, 38, 68, 22, 34, Color(main.r * 0.72, main.g * 0.72, main.b * 0.72, 0.95))
		_px(canvas, r, 38, 98, 24, 5, trim)
		_px(canvas, r, 40, 72, 3, 24, Color(main.r * 1.25, main.g * 1.25, main.b * 1.25, 0.8))
	else:
		# Tier 1 — 짧은 사냥꾼 망토 (어깨 뒤)
		_px(canvas, r, 38, 68, 18, 20, Color(main.r * 0.7, main.g * 0.7, main.b * 0.7, 0.95))
		_px(canvas, r, 38, 86, 20, 4, trim)


static func _draw_armor(canvas: CanvasItem, r: Rect2, cls: String, tier: int) -> void:
	var pal: Dictionary = palette_for(cls, tier)
	var main: Color = pal["main"]
	var trim: Color = pal["trim"]
	var metal: Color = pal["metal"]
	var accent: Color = pal["accent"]
	var glow = pal.get("glow", null)
	# Tier 2+ 오라
	if glow != null:
		_px(canvas, r, 40, 64, 52, 44, Color(glow.r, glow.g, glow.b, 0.16))
	# 몸판 — 가슴 ~ 허리
	if cls == "mage":
		# 로브: 아래로 길게 흘러내리는 원피스형
		_px(canvas, r, 50, 68, 32, 40, main)
		_px(canvas, r, 46, 98, 40, 12, main)
		_px(canvas, r, 46, 106, 40, 4, trim)
		_px(canvas, r, 62, 70, 6, 40, trim)
		_px(canvas, r, 64, 76, 4, 4, accent)
		if tier >= 2:
			_px(canvas, r, 44, 94, 6, 16, Color(main.r * 0.8, main.g * 0.8, main.b * 0.8, 1.0))
			_px(canvas, r, 82, 94, 6, 16, Color(main.r * 0.8, main.g * 0.8, main.b * 0.8, 1.0))
		if tier >= 3:
			_px(canvas, r, 52, 100, 28, 3, metal)
			_px(canvas, r, 66, 82, 8, 8, Color(glow.r, glow.g, glow.b, 0.85))
	else:
		# 튜닉/판금 상의
		_px(canvas, r, 50, 68, 32, 32, main)
		_px(canvas, r, 50, 100, 34, 6, trim)
		# 어깨패드 — Tier 1+ 는 금속, Tier 2+ 는 뾰족하게
		_px(canvas, r, 42, 68, 10, 12, trim if tier == 0 else metal)
		_px(canvas, r, 86, 68, 10, 12, trim if tier == 0 else metal)
		if tier >= 2:
			_px(canvas, r, 40, 64, 12, 6, metal)
			_px(canvas, r, 86, 64, 12, 6, metal)
			_px(canvas, r, 40, 64, 4, 4, accent)
			_px(canvas, r, 94, 64, 4, 4, accent)
		if tier >= 3:
			_px(canvas, r, 38, 60, 16, 5, metal)
			_px(canvas, r, 84, 60, 16, 5, metal)
			_px(canvas, r, 44, 58, 4, 4, accent)
			_px(canvas, r, 90, 58, 4, 4, accent)
		# 가슴 장식 / 벨트
		if tier >= 1:
			_px(canvas, r, 58, 76, 16, 4, metal if tier >= 2 else trim)
			_px(canvas, r, 52, 94, 28, 5, trim)
			_px(canvas, r, 62, 93, 8, 7, metal)
		if tier >= 2:
			_px(canvas, r, 64, 78, 4, 14, accent)
			_px(canvas, r, 54, 70, 4, 24, Color(main.r * 1.3, main.g * 1.3, main.b * 1.3, 0.9))
		if tier >= 3:
			_px(canvas, r, 44, 72, 4, 28, Color(glow.r, glow.g, glow.b, 0.7))
			_px(canvas, r, 90, 72, 4, 28, Color(glow.r, glow.g, glow.b, 0.7))


static func _draw_helmet(canvas: CanvasItem, r: Rect2, cls: String, tier: int) -> void:
	var pal: Dictionary = palette_for(cls, tier)
	var main: Color = pal["main"]
	var trim: Color = pal["trim"]
	var metal: Color = pal["metal"]
	var accent: Color = pal["accent"]
	var glow = pal.get("glow", null)
	if cls == "mage":
		# 마법모자 — 뾰족한 원뿔 + 챙
		_px(canvas, r, 40, 26, 48, 6, trim)
		_px(canvas, r, 54, 20, 22, 8, main)
		_px(canvas, r, 58, 12, 14, 10, main)
		_px(canvas, r, 62, 4, 8, 10, main)
		_px(canvas, r, 44, 24, 40, 3, main)
		_px(canvas, r, 64, 24, 6, 6, accent)
		if tier >= 2:
			_px(canvas, r, 62, 2, 8, 4, metal)
			_px(canvas, r, 50, 20, 30, 3, accent)
		if tier >= 3:
			_px(canvas, r, 44, 26, 40, 3, metal)
			_px(canvas, r, 60, 8, 12, 4, Color(glow.r, glow.g, glow.b, 0.8))
	elif cls == "ranger":
		# 가죽 두건/모자 — 머리 윗부분 + 짧은 챙
		_px(canvas, r, 40, 22, 48, 14, main)
		_px(canvas, r, 38, 32, 54, 5, trim)
		_px(canvas, r, 36, 35, 10, 4, trim)
		_px(canvas, r, 58, 20, 14, 4, trim if tier == 0 else metal)
		if tier >= 2:
			_px(canvas, r, 60, 12, 4, 10, accent)
			_px(canvas, r, 66, 10, 4, 12, accent)
			_px(canvas, r, 72, 12, 4, 10, accent)
		if tier >= 3:
			_px(canvas, r, 42, 22, 44, 3, metal)
			_px(canvas, r, 54, 26, 20, 4, Color(glow.r, glow.g, glow.b, 0.75))
	else:
		# 철제/판금 투구 — 돔 + 챙 + 볼가드
		_px(canvas, r, 44, 22, 42, 10, main)
		_px(canvas, r, 40, 28, 50, 8, main)
		_px(canvas, r, 36, 32, 58, 5, trim)
		_px(canvas, r, 38, 36, 8, 14, main)
		_px(canvas, r, 84, 36, 8, 14, main)
		_px(canvas, r, 64, 20, 4, 14, metal)
		if tier >= 1:
			_px(canvas, r, 42, 26, 46, 3, metal)
			_px(canvas, r, 62, 34, 8, 6, metal)
		if tier >= 2:
			# 깃털/뿔장식
			_px(canvas, r, 36, 16, 5, 12, accent)
			_px(canvas, r, 88, 16, 5, 12, accent)
			_px(canvas, r, 30, 10, 6, 8, metal)
			_px(canvas, r, 93, 10, 6, 8, metal)
		if tier >= 3:
			# 황금 왕관 뿔 + 오라
			_px(canvas, r, 38, 30, 54, 3, metal)
			_px(canvas, r, 46, 10, 5, 14, metal)
			_px(canvas, r, 78, 10, 5, 14, metal)
			_px(canvas, r, 62, 8, 6, 16, metal)
			_px(canvas, r, 64, 14, 2, 6, accent)
			if glow != null:
				_px(canvas, r, 44, 14, 42, 4, Color(glow.r, glow.g, glow.b, 0.6))


static func _draw_offhand(canvas: CanvasItem, r: Rect2, cls: String, tier: int) -> void:
	var pal: Dictionary = palette_for(cls, tier)
	var main: Color = pal["main"]
	var trim: Color = pal["trim"]
	var metal: Color = pal["metal"]
	var accent: Color = pal["accent"]
	var glow = pal.get("glow", null)
	if cls == "warrior":
		# 방패 — 왼쪽 손. Tier 0 작은 나무 → Tier 3 커다란 황금 테두리
		var w: float = 12.0 + 3.0 * float(tier)
		var h: float = 14.0 + 4.0 * float(tier)
		var x: float = 44.0 - w
		var y: float = 82.0 - h * 0.5
		_px(canvas, r, x, y, w, h, main)
		_px(canvas, r, x + 2.0, y + 2.0, w - 4.0, h - 4.0, Color(main.r * 0.78, main.g * 0.78, main.b * 0.78, 1.0))
		_px(canvas, r, x, y, w, 2.0, metal if tier >= 1 else trim)
		_px(canvas, r, x, y + h - 2.0, w, 2.0, metal if tier >= 1 else trim)
		_px(canvas, r, x + w * 0.5 - 2.0, y + h * 0.5 - 2.0, 4.0, 4.0, accent)
		if tier >= 2:
			_px(canvas, r, x - 2.0, y - 2.0, w + 4.0, 2.0, metal)
			_px(canvas, r, x - 2.0, y + h, w + 4.0, 2.0, metal)
		if tier >= 3 and glow != null:
			_px(canvas, r, x - 4.0, y - 4.0, w + 8.0, h + 8.0, Color(glow.r, glow.g, glow.b, 0.35))
			_px(canvas, r, x + w * 0.5 - 3.0, y + h * 0.3, 6.0, 6.0, metal)
	elif cls == "ranger":
		# 등 뒤 화살통 — 왼쪽 어깨 뒤, 화살촉이 위로 솟는다
		var x: float = 34.0 - 2.0 * float(tier)
		var y: float = 62.0 - 2.0 * float(tier)
		var w: float = 10.0 + 2.0 * float(tier)
		var h: float = 24.0 + 3.0 * float(tier)
		_px(canvas, r, x, y, w, h, trim if tier == 0 else main)
		_px(canvas, r, x + 1.0, y + 2.0, w - 2.0, h - 4.0, Color(main.r * 0.75, main.g * 0.75, main.b * 0.75, 1.0))
		_px(canvas, r, x, y, w, 3.0, metal if tier >= 1 else trim)
		# 화살 3·4·5발
		var arrows: int = 3 + tier
		for i in range(arrows):
			var ax: float = x + 1.0 + float(i) * ((w - 2.0) / float(maxi(arrows - 1, 1)))
			_px(canvas, r, ax, y - 6.0, 2.0, 7.0, metal if tier >= 1 else accent)
			_px(canvas, r, ax - 1.0, y - 8.0, 4.0, 2.0, accent)
		if tier >= 2 and glow != null:
			_px(canvas, r, x - 2.0, y - 4.0, w + 4.0, h + 8.0, Color(glow.r, glow.g, glow.b, 0.25))
		if tier >= 3:
			_px(canvas, r, x, y + h - 4.0, w, 4.0, metal)
	else:
		# 보주 — 왼쪽 손 위에 둥둥 뜬 구슬
		var size: float = 10.0 + 2.0 * float(tier)
		var x: float = 34.0 - size * 0.5
		var y: float = 72.0 - size * 0.5
		if glow != null:
			_px(canvas, r, x - 3.0, y - 3.0, size + 6.0, size + 6.0, Color(glow.r, glow.g, glow.b, 0.32))
		_px(canvas, r, x, y, size, size, main if tier > 0 else Color(0.76, 0.9, 1.0, 0.8))
		_px(canvas, r, x + size * 0.5 - 1.0, y + 1.0, 2.0, size - 2.0, trim)
		_px(canvas, r, x + 1.0, y + size * 0.5 - 1.0, size - 2.0, 2.0, trim)
		_px(canvas, r, x + 2.0, y + 2.0, 3.0, 3.0, Color(1, 1, 1, 0.9))
		if tier >= 1:
			_px(canvas, r, x + size * 0.5 - 2.0, y + size * 0.5 - 2.0, 4.0, 4.0, accent)
		if tier >= 3:
			_px(canvas, r, x - 1.0, y - 1.0, size + 2.0, 2.0, metal)
			_px(canvas, r, x - 1.0, y + size - 1.0, size + 2.0, 2.0, metal)


static func _draw_weapon(canvas: CanvasItem, r: Rect2, cls: String, tier: int) -> void:
	var pal: Dictionary = palette_for(cls, tier)
	var main: Color = pal["main"]
	var trim: Color = pal["trim"]
	var metal: Color = pal["metal"]
	var accent: Color = pal["accent"]
	var glow = pal.get("glow", null)
	if cls == "ranger":
		# 활 — 오른손에 세로로 든 곡궁
		var top: float = 56.0 - 4.0 * float(tier)
		var bottom: float = 98.0 + 2.0 * float(tier)
		var x: float = 98.0 + 2.0 * float(tier)
		var wood: Color = trim if tier == 0 else main
		# 활채 (위·아래로 휘는 곡선)
		_px(canvas, r, x, top, 3, 8, wood)
		_px(canvas, r, x + 3, top + 8, 3, 12, wood)
		_px(canvas, r, x + 6, top + 20, 3, (bottom - top - 32.0), wood)
		_px(canvas, r, x + 3, bottom - 12, 3, 12, wood)
		_px(canvas, r, x, bottom - 8, 3, 8, wood)
		# 활시위
		_px(canvas, r, x + 1, top + 2, 1.5, bottom - top - 4, Color(0.95, 0.95, 1.0, 0.8))
		# 손잡이 그립
		_px(canvas, r, x + 4, 82, 6, 6, accent)
		if tier >= 1:
			_px(canvas, r, x, top - 2, 6, 4, metal)
			_px(canvas, r, x, bottom - 2, 6, 4, metal)
		if tier >= 2:
			_px(canvas, r, x + 5, top + 16, 5, 6, accent)
			_px(canvas, r, x + 5, bottom - 20, 5, 6, accent)
		if tier >= 3 and glow != null:
			_px(canvas, r, x - 2, top, 12, bottom - top, Color(glow.r, glow.g, glow.b, 0.28))
			_px(canvas, r, x + 2, 80, 10, 10, metal)
	elif cls == "mage":
		# 지팡이 — 세로 기둥 + 끝의 수정 구슬
		var x: float = 98.0
		var top: float = 40.0 - 3.0 * float(tier)
		_px(canvas, r, x, top + 10.0, 4, 92.0 - top, trim if tier == 0 else main)
		_px(canvas, r, x, top + 10.0, 4, 4, metal if tier >= 1 else trim)
		# 수정/보주
		var orb: float = 8.0 + 2.0 * float(tier)
		if glow != null:
			_px(canvas, r, x + 2.0 - orb * 0.5 - 3.0, top - orb * 0.5 - 3.0, orb + 6.0, orb + 6.0, Color(glow.r, glow.g, glow.b, 0.4))
		_px(canvas, r, x + 2.0 - orb * 0.5, top - orb * 0.5, orb, orb, main if tier > 0 else Color(0.72, 0.9, 1.0, 0.85))
		_px(canvas, r, x + 2.0 - orb * 0.5 + 2.0, top - orb * 0.5 + 2.0, 3.0, 3.0, Color(1, 1, 1, 0.95))
		if tier >= 2:
			_px(canvas, r, x - 2.0, top + 14.0, 8.0, 4.0, metal)
			_px(canvas, r, x - 2.0, 92.0, 8.0, 4.0, metal)
		if tier >= 3:
			_px(canvas, r, x + 2.0 - orb * 0.5, top - orb * 0.5, orb, 2.0, metal)
			_px(canvas, r, x + 2.0 - orb * 0.5, top + orb * 0.5 - 2.0, orb, 2.0, metal)
	else:
		# 검 — 오른손에 치켜든 세로 검
		var x: float = 98.0
		var top: float = 44.0 - 6.0 * float(tier)
		var blade: Color = metal if tier >= 1 else Color(0.62, 0.6, 0.52, 1.0)
		var blade_edge: Color = accent if tier >= 2 else Color(0.85, 0.86, 0.9, 1.0)
		if tier >= 2 and glow != null:
			_px(canvas, r, x - 4.0, top - 2.0, 12.0, 46.0, Color(glow.r, glow.g, glow.b, 0.3))
		# 검날
		_px(canvas, r, x, top, 6.0, 4.0, blade)
		_px(canvas, r, x, top + 4.0, 6.0, 34.0 + 4.0 * float(tier), blade)
		_px(canvas, r, x + 5.0, top + 4.0, 1.5, 34.0 + 4.0 * float(tier), blade_edge)
		# 가드
		_px(canvas, r, x - 5.0, 82.0, 16.0, 3.0, metal if tier >= 1 else trim)
		if tier >= 2:
			_px(canvas, r, x - 5.0, 80.0, 3.0, 7.0, metal)
			_px(canvas, r, x + 8.0, 80.0, 3.0, 7.0, metal)
		# 손잡이
		_px(canvas, r, x + 1.0, 85.0, 4.0, 9.0, trim)
		_px(canvas, r, x + 1.0, 93.0, 4.0, 3.0, accent)
		if tier >= 1:
			_px(canvas, r, x, top, 6.0, 3.0, accent)
		if tier >= 3:
			_px(canvas, r, x - 2.0, top - 2.0, 10.0, 2.0, metal)
			_px(canvas, r, x + 2.0, 76.0, 2.0, 8.0, accent)
