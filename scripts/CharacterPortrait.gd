class_name CharacterPortrait
extends Control

## HUD 캐릭터 배지 · 인벤토리(장비창) 중앙용 초상화.
## CharacterPreview 와 같은 기본 바디 + 헤어 오버레이 틴트 레이어를 TEXTURE_FILTER_NEAREST 로 그린다.

const SPRITE_SIZE := 128
const SPRITE_DIR := "res://assets/sprites/"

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

var class_id: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"
## 장착 장비 외형 요약 — 9칸 장비 중앙 초상화 · HUD 배지 · 캐릭터 선택창 슬롯에 장비 외형을 그린다.
var equip_visual: Dictionary = {}
var _textures: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_character_data(data: Dictionary) -> void:
	class_id = str(data.get("class", ""))
	gender = "female" if str(data.get("gender", "male")) == "female" else "male"
	hair_style = str(data.get("hair_style", GameSession.default_hair_style_for(gender)))
	if not GameSession.HAIR_STYLES.has(hair_style) or str(GameSession.HAIR_STYLES[hair_style]["gender"]) != gender:
		hair_style = GameSession.default_hair_style_for(gender)
	hair_color = str(data.get("hair_color", GameSession.DEFAULT_HAIR_COLOR))
	if not GameSession.HAIR_COLORS.has(hair_color):
		hair_color = GameSession.DEFAULT_HAIR_COLOR
	# 장비 외형 — equip_visual 요약 우선, 없으면 캐릭터 equipment 에서 계산한다.
	var raw_visual = data.get("equip_visual", null)
	if typeof(raw_visual) == TYPE_DICTIONARY and not (raw_visual as Dictionary).is_empty():
		equip_visual = EquipmentVisual.normalize_visual(raw_visual)
	elif typeof(data.get("equipment", null)) == TYPE_DICTIONARY:
		equip_visual = EquipmentVisual.summary_for_equipment(data.get("equipment"))
	else:
		equip_visual = {}
	if not equip_visual.is_empty():
		equip_visual["class"] = class_id
	queue_redraw()


## 장비 외형 요약을 직접 설정한다.
func set_equipment_visual(visual: Dictionary) -> void:
	equip_visual = EquipmentVisual.normalize_visual(visual)
	queue_redraw()


func base_sprite_name() -> String:
	var class_part: String = class_id if class_id != "" else "novice"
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


func _sprite_texture(sprite_name: String) -> Texture2D:
	if _textures.has(sprite_name):
		return _textures[sprite_name]
	var path: String = SPRITE_DIR + sprite_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[sprite_name] = tex
	return tex


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if side <= 0.0:
		return
	var px: float = side
	var origin := Vector2(floor((size.x - px) * 0.5), floor((size.y - px) * 0.5))
	var rect := Rect2(origin, Vector2(px, px))
	var base_tex: Texture2D = _sprite_texture(base_sprite_name())
	if base_tex != null:
		draw_texture_rect(base_tex, rect, false)
	var hair_tex: Texture2D = hair_texture()
	if hair_tex != null:
		draw_texture_rect(hair_tex, rect, false)
	if not equip_visual.is_empty():
		EquipmentVisual.draw_overlays(self, rect, class_id, equip_visual)
