class_name CharacterPreview
extends Control

## KINGrpg 캐릭터 미리보기 — 메이플스토리풍 2등신 SD 도트 스프라이트.
## 64x64 논리 픽셀 아트 스프라이트(128x128 PNG, 2x2 블록 스냅 + 제한 팔레트 · 기본 바디 + 직업별 무기) 위에
## 헤어 오버레이를 얹고, 헤어 색상(검은색 · 흰색 · 갈색)에 맞춰 헤어 레이어를 modulate 틴트한다.
## 모든 바디는 같은 우측 방향을 보고, 헤어는 눈썹 기준으로 정렬되어 있다.
## TEXTURE_FILTER_NEAREST 로 정수배 확대해 도트 픽셀을 또렷하게 유지하고,
## 은은한 직업별 후광 · 둥실거리는 대기 모션 · 반짝임을 그린다.
## - 직업: 워리어(검) · 레인저(활) · 메이지(지팡이) · 직업 선택 전에는 노비스
## - 성별: 남성 / 여성 (기본 바디 스프라이트가 다르다)
## - 헤어: 남성 4종(댄디 숏컷 · 버즈 컷 · 볼륨 펌 · 애즈 펌) / 여성 4종(보브 컷 · 실키 롱 · 하이 포니테일 · 글램 웨이브)
## - 헤어 색상: 검은색 · 흰색 · 갈색 3종

const SPRITE_SIZE := 128
const SPRITE_DIR := "res://assets/sprites/"

const ACCENTS := {
	"": Color(0.62, 0.68, 0.85, 1),
	"warrior": Color(0.960784, 0.788235, 0.337255, 1),
	"ranger": Color(0.45, 0.86, 0.55, 1),
	"mage": Color(0.98, 0.58, 0.28, 1),
}

## 헤어 스타일 ID → 헤어 오버레이 스프라이트 이름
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

var current_class: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"

var _textures: Dictionary = {}
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	set_process(true)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func set_class(class_id: String) -> void:
	current_class = class_id
	queue_redraw()


func set_gender(gender_id: String) -> void:
	gender = "female" if gender_id == "female" else "male"
	queue_redraw()


func set_hair_style(style_id: String) -> void:
	if GameSession.is_valid_hair_style(style_id):
		hair_style = style_id
	queue_redraw()


func set_hair_color(color_id: String) -> void:
	if GameSession.is_valid_hair_color(color_id):
		hair_color = color_id
	queue_redraw()


## 현재 선택(직업 · 성별)에 맞는 기본 바디 스프라이트 이름.
func base_sprite_name() -> String:
	var class_part: String = current_class if ACCENTS.has(current_class) and current_class != "" else "novice"
	return "base_%s_%s" % [class_part, gender]


## 현재 선택(성별 · 헤어 스타일)에 맞는 헤어 오버레이 스프라이트 이름.
func hair_sprite_name() -> String:
	var style_id: String = hair_style
	if not GameSession.HAIR_STYLES.has(style_id) or str(GameSession.HAIR_STYLES[style_id]["gender"]) != gender:
		style_id = GameSession.default_hair_style_for(gender)
	return str(HAIR_SPRITES.get(style_id, "hair_m_shortcut"))


## 테스트 · 검증용: 현재 성별의 몸 실루엣 블록 목록을 돌려준다.
func body_silhouette_blocks() -> Array[Rect2]:
	if gender == "female":
		return [Rect2(40, 28, 48, 80), Rect2(36, 62, 56, 46)]
	return [Rect2(38, 28, 52, 84), Rect2(32, 62, 64, 46)]


## 테스트 · 검증용: 현재 헤어 스타일의 머리카락 블록 목록을 돌려준다.
func hair_blocks() -> Array[Rect2]:
	match hair_style:
		"buzz":
			return [Rect2(44, 14, 40, 14)]
		"super_perm":
			return [Rect2(34, 6, 60, 34), Rect2(36, 24, 56, 22)]
		"bob":
			return [Rect2(36, 10, 56, 34), Rect2(34, 30, 10, 24), Rect2(84, 30, 10, 24)]
		"straight":
			return [Rect2(36, 10, 56, 34), Rect2(30, 20, 10, 74), Rect2(88, 20, 10, 74)]
		"ponytail":
			return [Rect2(36, 10, 56, 34), Rect2(28, 14, 16, 44)]
		"wave":
			return [Rect2(36, 10, 56, 34), Rect2(26, 26, 14, 60), Rect2(88, 26, 14, 60)]
		"part":
			return [Rect2(38, 10, 52, 28), Rect2(36, 22, 12, 18), Rect2(82, 22, 10, 18)]
		_:
			return [Rect2(38, 10, 52, 28), Rect2(36, 20, 8, 16), Rect2(84, 20, 8, 16)]


## 테스트 · 검증용: 현재 직업의 무기 블록 목록을 돌려준다.
func weapon_blocks() -> Array[Rect2]:
	match current_class:
		"warrior":
			return [Rect2(14, 16, 14, 52), Rect2(10, 52, 24, 8)]
		"ranger":
			return [Rect2(78, 38, 14, 40), Rect2(52, 56, 32, 4)]
		"mage":
			return [Rect2(82, 24, 10, 70), Rect2(78, 12, 18, 16)]
		_:
			return []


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
	var scale_factor: int = int(floor(min(size.x, size.y) / float(SPRITE_SIZE)))
	if scale_factor < 1:
		return
	var sprite_px: float = float(SPRITE_SIZE * scale_factor)
	var origin := Vector2(
		floor((size.x - sprite_px) * 0.5),
		floor((size.y - sprite_px) * 0.5)
	)
	var accent: Color = ACCENTS.get(current_class, ACCENTS[""])
	var center := origin + Vector2(sprite_px * 0.5, sprite_px * 0.52)
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.2)

	# 1) 은은한 직업별 배경 후광 (맥동)
	draw_circle(center, sprite_px * 0.46, Color(accent.r, accent.g, accent.b, 0.07 + 0.035 * pulse))
	draw_circle(center - Vector2(0.0, sprite_px * 0.05), sprite_px * 0.30, Color(accent.r, accent.g, accent.b, 0.08 + 0.04 * pulse))
	# 2) 바닥 그림자
	draw_circle(
		Vector2(origin.x + sprite_px * 0.5, origin.y + sprite_px * 0.88),
		sprite_px * 0.21,
		Color(0.0, 0.0, 0.0, 0.30)
	)

	# 3) 둥실거리는 대기 모션 — 도트 픽셀 격자에 맞춰 정수 스텝으로 이동
	var bob_step: float = round(sin(_time * 2.4) * 1.6)
	var sprite_origin := origin + Vector2(0.0, bob_step * float(scale_factor))
	var sprite_rect := Rect2(sprite_origin, Vector2(sprite_px, sprite_px))

	# 4) 기본 바디 스프라이트 (직업 무기 포함)
	var base_tex: Texture2D = _sprite_texture(base_sprite_name())
	if base_tex != null:
		draw_texture_rect(base_tex, sprite_rect, false)

	# 5) 헤어 오버레이 — 선택한 헤어 색상으로 틴트
	var hair_tex: Texture2D = _sprite_texture(hair_sprite_name())
	if hair_tex != null:
		var tint: Color = GameSession.hair_color_value(hair_color)
		var hair_mod := Color(
			minf(tint.r * 1.30, 1.0),
			minf(tint.g * 1.30, 1.0),
			minf(tint.b * 1.30, 1.0),
			1.0
		)
		draw_texture_rect(hair_tex, sprite_rect, false, hair_mod)

	# 6) 직업 색 반짝임
	var sparkle_size: float = maxf(2.0, floor(sprite_px * 0.022))
	for i in range(4):
		var phase: float = _time * 0.9 + float(i) * 1.7
		var sx: float = origin.x + sprite_px * (0.16 + 0.08 * float(i)) + sin(phase * 0.7 + float(i)) * sprite_px * 0.03
		var sy: float = origin.y + sprite_px * (0.34 - 0.05 * float(i)) + cos(phase * 0.5 + float(i) * 2.0) * sprite_px * 0.04
		var twinkle: float = 0.30 + 0.30 * sin(phase * 1.3)
		if twinkle > 0.05:
			draw_rect(
				Rect2(floor(sx), floor(sy), sparkle_size, sparkle_size),
				Color(accent.r, accent.g, accent.b, twinkle)
			)
