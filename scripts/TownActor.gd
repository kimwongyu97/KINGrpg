class_name TownActor
extends Node2D

## 마을 광장에 서는 캐릭터(플레이어 · NPC · 다른 모험가).
## CharacterPreview 와 똑같은 128×128 SD 도트 스프라이트(기본 바디 + 헤어 오버레이 틴트)를
## TEXTURE_FILTER_NEAREST 로 그린다.
## - 좌우 방향 전환(flip) · 걷기 통통 바운스 · 바닥 그림자
## - 머리 위 이름표(닉네임 + [직업]) · 채팅 말풍선
## - 사냥터 포탈은 전용 포탈 그래픽으로 그린다.

const SPRITE_SIZE := 128
const SPRITE_DIR := "res://assets/sprites/"

const ACCENTS := {
	"": Color(0.62, 0.68, 0.85, 1),
	"warrior": Color(0.960784, 0.788235, 0.337255, 1),
	"ranger": Color(0.45, 0.86, 0.55, 1),
	"mage": Color(0.98, 0.58, 0.28, 1),
}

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

const TAG_BY_NPC_KIND := {
	"shop": "[잡화상점]",
	"smith": "[대장장이]",
	"exchange": "[거래소]",
	"portal": "[곧 오픈]",
}

var actor_name: String = ""
var class_id: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"
var npc_kind: String = ""
var is_npc: bool = false
var is_portal: bool = false
var is_player: bool = false
var npc_title: String = ""

var facing: int = 1
var is_walking: bool = false
var walk_time: float = 0.0

var _time: float = 0.0
var _textures: Dictionary = {}
var _bubble_text: String = ""
var _bubble_time: float = 0.0
var _name_label: Label = null
var _role_label: Label = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


func set_character_data(data: Dictionary) -> void:
	actor_name = str(data.get("name", ""))
	class_id = str(data.get("class", ""))
	gender = "female" if str(data.get("gender", "male")) == "female" else "male"
	hair_style = str(data.get("hair_style", GameSession.default_hair_style_for(gender)))
	if not GameSession.HAIR_STYLES.has(hair_style) or str(GameSession.HAIR_STYLES[hair_style]["gender"]) != gender:
		hair_style = GameSession.default_hair_style_for(gender)
	hair_color = str(data.get("hair_color", GameSession.DEFAULT_HAIR_COLOR))
	if not GameSession.HAIR_COLORS.has(hair_color):
		hair_color = GameSession.DEFAULT_HAIR_COLOR
	queue_redraw()


func configure_as_player(data: Dictionary) -> void:
	set_character_data(data)
	is_player = true
	is_npc = false
	is_portal = false
	npc_kind = ""
	npc_title = ""
	queue_redraw()


func configure_as_npc(kind: String, title: String, data: Dictionary = {}) -> void:
	set_character_data(data)
	is_npc = true
	is_player = false
	npc_kind = kind
	npc_title = title
	actor_name = title
	is_portal = kind == "portal"
	queue_redraw()


func configure_as_partner(data: Dictionary) -> void:
	set_character_data(data)
	is_npc = false
	is_player = false
	is_portal = false
	npc_kind = ""
	npc_title = ""
	queue_redraw()


## 머리 위 이름표 첫 줄 (플레이어: 닉네임 / NPC: 이름 / 포탈: 사냥터 포탈).
func nameplate_text() -> String:
	if actor_name != "":
		return actor_name
	return "모험가"


## 머리 위 이름표 둘째 줄 ([직업] 또는 NPC 태그).
func roleplate_text() -> String:
	if is_npc:
		return str(TAG_BY_NPC_KIND.get(npc_kind, ""))
	if GameSession.CLASS_INFO.has(class_id):
		return "[%s]" % str(GameSession.CLASS_INFO[class_id]["name"])
	return ""


func accent_color() -> Color:
	if is_npc:
		if npc_kind == "portal":
			return Color(0.62, 0.86, 1.0, 1)
		return Color(0.98, 0.83, 0.42, 1)
	return ACCENTS.get(class_id, ACCENTS[""])


func base_sprite_name() -> String:
	var class_part: String = class_id if ACCENTS.has(class_id) and class_id != "" else "novice"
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


func facing_sign() -> int:
	return facing


func flip_h() -> bool:
	return facing < 0


func set_facing_x(dir_x: float) -> void:
	if dir_x < -0.05:
		facing = -1
	elif dir_x > 0.05:
		facing = 1


func set_walking(walking: bool, delta: float = 0.0) -> void:
	is_walking = walking
	if walking:
		walk_time += delta


## 머리 위 말풍선을 띄운다.
func say(text: String, duration: float = 4.0) -> void:
	_bubble_text = text.strip_edges()
	_bubble_time = duration if _bubble_text != "" else 0.0
	queue_redraw()


func clear_speech() -> void:
	_bubble_text = ""
	_bubble_time = 0.0
	queue_redraw()


func has_bubble() -> bool:
	return _bubble_time > 0.0 and _bubble_text != ""


func bubble_text() -> String:
	return _bubble_text


func hit_center() -> Vector2:
	if is_portal:
		return global_position + Vector2(0, -76)
	return global_position + Vector2(0, -56)


func hit_radius() -> float:
	return 84.0 if is_portal else 68.0


func _sprite_texture(sprite_name: String) -> Texture2D:
	if _textures.has(sprite_name):
		return _textures[sprite_name]
	var path: String = SPRITE_DIR + sprite_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_textures[sprite_name] = tex
	return tex


func _process(delta: float) -> void:
	_time += delta
	if _bubble_time > 0.0:
		_bubble_time -= delta
		if _bubble_time <= 0.0:
			_bubble_time = 0.0
			_bubble_text = ""
	if not is_walking:
		walk_time = 0.0
	queue_redraw()


func _draw() -> void:
	if is_portal:
		_draw_portal()
		_draw_nameplate(-186.0)
		_draw_bubble(-206.0)
		return
	# 바닥 그림자 (납작한 타원)
	draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 30.0, Color(0.05, 0.04, 0.08, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 걷기 바운스(정수 스텝) · 대기 시 미세한 숨쉬기
	var bob: float = 0.0
	if is_walking:
		bob = -round(absf(sin(walk_time * 11.0)) * 5.0)
	else:
		bob = -round((0.5 + 0.5 * sin(_time * 2.2)) * 1.2)

	var sprite_origin := Vector2(-64.0, -112.0 + bob)
	var sprite_rect := Rect2(sprite_origin, Vector2(SPRITE_SIZE, SPRITE_SIZE))
	var flip: float = -1.0 if facing < 0 else 1.0

	# 기본 바디 + 헤어 오버레이(틴트) — 좌우 반전은 x축 스케일 -1 로 처리
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	var base_tex: Texture2D = _sprite_texture(base_sprite_name())
	if base_tex != null:
		draw_texture_rect(base_tex, sprite_rect, false)
	var hair_tex: Texture2D = hair_texture()
	if hair_tex != null:
		draw_texture_rect(hair_tex, sprite_rect, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 다른 모험가·NPC 위쪽의 은은한 표식 (교류 가능 표시)
	if not is_player:
		var accent: Color = accent_color()
		var pulse: float = 0.55 + 0.45 * sin(_time * 2.6)
		draw_circle(Vector2(0.0, 6.0), 26.0, Color(accent.r, accent.g, accent.b, 0.10 + 0.08 * pulse))

	_draw_nameplate(-124.0)
	_draw_bubble(-148.0)


func _draw_portal() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.8)
	var outer := Color(0.35, 0.62, 1.0, 0.55 + 0.25 * pulse)
	var inner := Color(0.72, 0.9, 1.0, 0.6)
	# 바닥 그림자
	draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 46.0, Color(0.05, 0.06, 0.14, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 포탈 타원 (겹친 원으로 발광 표현)
	draw_circle(Vector2(0.0, -78.0), 62.0, Color(0.16, 0.32, 0.72, 0.35))
	draw_set_transform(Vector2(0.0, -78.0), 0.0, Vector2(0.72, 1.0))
	draw_circle(Vector2.ZERO, 54.0, outer)
	draw_set_transform(Vector2(0.0, -78.0), 0.0, Vector2(0.5, 0.72))
	draw_circle(Vector2.ZERO, 44.0, Color(0.12, 0.2, 0.55, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 소용돌이 점들
	for i in range(10):
		var angle: float = _time * 1.4 + float(i) * TAU / 10.0
		var radius: float = 26.0 + 10.0 * sin(_time * 2.0 + float(i))
		var spark := Vector2(cos(angle) * radius * 0.72, -78.0 + sin(angle) * radius)
		draw_rect(Rect2(floor(spark.x), floor(spark.y), 5.0, 5.0), inner)
	# 반짝이는 별
	for i in range(5):
		var phase: float = _time * 1.7 + float(i) * 1.9
		var sx: float = sin(phase) * 54.0
		var sy: float = -78.0 + cos(phase * 0.8) * 60.0
		var tw: float = 0.35 + 0.45 * sin(phase * 1.6)
		if tw > 0.05:
			draw_rect(Rect2(floor(sx), floor(sy), 4.0, 4.0), Color(1.0, 0.95, 0.7, tw))


func _draw_nameplate(baseline_y: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var accent: Color = accent_color()
	var title_text: String = nameplate_text()
	var role_text: String = roleplate_text()
	var title_color: Color = Color(1.0, 0.9, 0.55, 1) if is_npc else Color(1.0, 1.0, 1.0, 1)
	if is_player:
		title_color = Color(0.98, 1.0, 0.86, 1)
	_draw_centered_text(font, title_text, baseline_y, 19, title_color)
	if role_text != "":
		_draw_centered_text(font, role_text, baseline_y + 18.0, 15, accent)


func _draw_centered_text(font: Font, text: String, baseline_y: float, font_size: int, color: Color) -> void:
	var width: float = 260.0
	var x: float = -width * 0.5
	var outline: Color = Color(0.04, 0.04, 0.08, 0.95)
	for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		draw_string(font, Vector2(x + off.x, baseline_y + off.y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, Vector2(x, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw_bubble(bottom_y: float) -> void:
	if not has_bubble():
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var max_w: float = 230.0
	var font_size: int = 16
	var text_size: Vector2 = font.get_multiline_string_size(_bubble_text, HORIZONTAL_ALIGNMENT_CENTER, max_w, font_size)
	var bw: float = minf(max_w, text_size.x) + 24.0
	var bh: float = text_size.y + 16.0
	var rect := Rect2(-bw * 0.5, bottom_y - bh - 8.0, bw, bh)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.99, 0.98, 0.94, 0.97)
	box.border_color = Color(0.12, 0.12, 0.2, 1.0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	draw_style_box(box, rect)
	# 말풍선 꼬리
	var tail := PackedVector2Array([
		Vector2(-9.0, rect.end.y - 1.0),
		Vector2(9.0, rect.end.y - 1.0),
		Vector2(0.0, rect.end.y + 10.0),
	])
	draw_colored_polygon(tail, Color(0.99, 0.98, 0.94, 0.97))
	draw_line(tail[0], tail[2], Color(0.12, 0.12, 0.2, 1.0), 2.0)
	draw_line(tail[1], tail[2], Color(0.12, 0.12, 0.2, 1.0), 2.0)
	var ascent: float = font.get_ascent(font_size)
	draw_multiline_string(
		font,
		Vector2(rect.position.x + 6.0, rect.position.y + 8.0 + ascent),
		_bubble_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		bw - 12.0,
		font_size,
		-1,
		Color(0.1, 0.1, 0.16, 1.0)
	)
