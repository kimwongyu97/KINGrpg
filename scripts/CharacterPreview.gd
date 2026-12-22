class_name CharacterPreview
extends Control

## KINGrpg 캐릭터 미리보기.
## 32x32 픽셀 그리드에 어두운 실루엣을 그리고, 직업별 무기(검 · 활 · 지팡이)와
## 은은한 직업별 외곽 하이라이트를 픽셀 블록 스타일로 그린다.
## 성별(남 / 여)에 따라 체형 실루엣이 달라지고, 성별별 헤어 스타일(남 4종 · 여 4종)과
## 헤어 색상(6색)이 머리에 즉시 반영된다.

const GRID_SIZE := 32.0

const BODY_COLOR := Color(0.086, 0.1, 0.176, 1)
const BODY_SHADE := Color(0.055, 0.065, 0.118, 1)
const EYE_COLOR := Color(0.98, 0.9, 0.62, 1)
const STEEL_COLOR := Color(0.82, 0.86, 0.95, 1)
const WOOD_COLOR := Color(0.55, 0.4, 0.24, 1)
const STRING_COLOR := Color(0.85, 0.88, 0.96, 0.8)
const ORB_CORE_COLOR := Color(1, 0.92, 0.72, 1)
const HAIR_SPARKLE_COLOR := Color(1, 0.98, 0.86, 0.95)

const ACCENTS := {
	"": Color(0.62, 0.68, 0.85, 1),
	"warrior": Color(0.960784, 0.788235, 0.337255, 1),
	"ranger": Color(0.45, 0.86, 0.55, 1),
	"mage": Color(0.98, 0.58, 0.28, 1),
}

var current_class: String = ""
var gender: String = "male"
var hair_style: String = "short_cut"
var hair_color: String = "black"


func _ready() -> void:
	resized.connect(queue_redraw)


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


## 테스트 · 검증용: 현재 성별의 몸 실루엣 블록 목록을 돌려준다.
func body_silhouette_blocks() -> Array[Rect2]:
	var silhouette: Array[Rect2] = []
	var shade: Array[Rect2] = []
	_build_body(silhouette, shade)
	return silhouette


## 테스트 · 검증용: 현재 헤어 스타일의 머리카락 블록 목록을 돌려준다.
func hair_blocks() -> Array[Rect2]:
	var hair: Array[Rect2] = []
	var highlights: Array[Rect2] = []
	_build_hair(hair, highlights)
	return hair


## 테스트 · 검증용: 현재 직업의 무기 블록 목록을 돌려준다.
func weapon_blocks() -> Array[Rect2]:
	var metal: Array[Rect2] = []
	var wood: Array[Rect2] = []
	var accent_parts: Array[Rect2] = []
	_build_weapon(metal, wood, accent_parts)
	var blocks: Array[Rect2] = []
	blocks.append_array(metal)
	blocks.append_array(wood)
	blocks.append_array(accent_parts)
	return blocks


func _draw() -> void:
	var cell: float = floor(min(size.x, size.y) / GRID_SIZE)
	if cell < 1.0:
		return
	var origin := Vector2(
		floor((size.x - GRID_SIZE * cell) * 0.5),
		floor((size.y - GRID_SIZE * cell) * 0.5)
	)
	var accent: Color = ACCENTS.get(current_class, ACCENTS[""])
	var rim := Color(accent.r, accent.g, accent.b, 0.5)
	var glow := Color(accent.r, accent.g, accent.b, 0.1)

	# 은은한 배경 후광
	var center := Vector2(size.x * 0.5, size.y * 0.48)
	draw_circle(center, min(size.x, size.y) * 0.46, glow)
	draw_circle(Vector2(size.x * 0.5, size.y * 0.42), min(size.x, size.y) * 0.3, glow)

	var silhouette: Array[Rect2] = []
	var shade: Array[Rect2] = []
	var hair: Array[Rect2] = []
	var hair_highlights: Array[Rect2] = []
	var headgear: Array[Rect2] = []
	var metal: Array[Rect2] = []
	var wood: Array[Rect2] = []
	var accent_parts: Array[Rect2] = []
	var eyes: Array[Rect2] = []

	_build_body(silhouette, shade)
	_build_hair(hair, hair_highlights)
	_build_headgear(headgear, accent_parts)
	_build_weapon(metal, wood, accent_parts)
	eyes.append(Rect2(13, 8, 2, 2))
	eyes.append(Rect2(17, 8, 2, 2))

	# 1) 외곽 하이라이트 — 실루엣과 무기 블록보다 1픽셀 크게
	var rimmed: Array[Rect2] = []
	rimmed.append_array(silhouette)
	rimmed.append_array(hair)
	rimmed.append_array(headgear)
	rimmed.append_array(metal)
	rimmed.append_array(wood)
	rimmed.append_array(accent_parts)
	for block in rimmed:
		draw_rect(Rect2(
			origin.x + (block.position.x - 1.0) * cell,
			origin.y + (block.position.y - 1.0) * cell,
			(block.size.x + 2.0) * cell,
			(block.size.y + 2.0) * cell
		), rim)

	# 2) 어두운 몸 실루엣
	for block in silhouette:
		draw_rect(_to_px(block, origin, cell), BODY_COLOR)
	for block in shade:
		draw_rect(_to_px(block, origin, cell), BODY_SHADE)

	# 3) 머리카락 — 선택한 헤어 색상 + 픽셀 음영 · 하이라이트
	var hair_base: Color = GameSession.hair_color_value(hair_color)
	var hair_shade: Color = hair_base.darkened(0.24)
	var hair_light: Color = hair_base.lightened(0.22)
	for block in hair:
		draw_rect(_to_px(block, origin, cell), hair_base)
	for block in hair:
		if block.size.y >= 2.0:
			var bottom_row := Rect2(block.position.x, block.position.y + block.size.y - 1.0, block.size.x, 1.0)
			draw_rect(_to_px(bottom_row, origin, cell), hair_shade)
		if block.position.y <= 4.0 and block.size.x >= 4.0 and block.size.y >= 2.0:
			var top_row := Rect2(block.position.x, block.position.y, block.size.x, 1.0)
			draw_rect(_to_px(top_row, origin, cell), hair_light)
	for block in hair_highlights:
		draw_rect(_to_px(block, origin, cell), HAIR_SPARKLE_COLOR)

	# 4) 두건 · 모자 실루엣 (머리카락 위에 덮는다)
	for block in headgear:
		draw_rect(_to_px(block, origin, cell), BODY_COLOR)

	# 5) 빛나는 눈
	for block in eyes:
		draw_rect(_to_px(block, origin, cell), EYE_COLOR)

	# 6) 무기 — 픽셀 블록
	for block in wood:
		draw_rect(_to_px(block, origin, cell), WOOD_COLOR)
	for block in metal:
		draw_rect(_to_px(block, origin, cell), STEEL_COLOR)
	for block in accent_parts:
		draw_rect(_to_px(block, origin, cell), accent)

	# 7) 직업별 추가 디테일
	match current_class:
		"ranger":
			# 활시위 + 화살
			var string_top := Vector2(origin.x + 25.0 * cell, origin.y + 5.0 * cell)
			var string_bottom := Vector2(origin.x + 25.0 * cell, origin.y + 22.0 * cell)
			draw_line(string_top, string_bottom, STRING_COLOR, max(1.0, cell * 0.4))
			draw_rect(_to_px(Rect2(15, 13, 11, 1), origin, cell), STEEL_COLOR)
			draw_rect(_to_px(Rect2(13, 12, 2, 3), origin, cell), accent)
		"mage":
			# 지팡이 구슬의 밝은 핵
			draw_rect(_to_px(Rect2(25, 3, 2, 2), origin, cell), ORB_CORE_COLOR)
			# 흩날리는 마력 불티
			draw_rect(_to_px(Rect2(21, 2, 1, 1), origin, cell), accent)
			draw_rect(_to_px(Rect2(29, 5, 1, 1), origin, cell), accent)
			draw_rect(_to_px(Rect2(22, 7, 1, 1), origin, cell), accent)
		"warrior":
			# 검이 빛나는 날 끝
			draw_rect(_to_px(Rect2(25, 2, 2, 2), origin, cell), Color(1, 1, 1, 0.92))


func _to_px(block: Rect2, origin: Vector2, cell: float) -> Rect2:
	return Rect2(
		origin.x + block.position.x * cell,
		origin.y + block.position.y * cell,
		block.size.x * cell,
		block.size.y * cell
	)


func _build_body(silhouette: Array[Rect2], shade: Array[Rect2]) -> void:
	if gender == "female":
		_build_female_body(silhouette, shade)
	else:
		_build_male_body(silhouette, shade)


func _build_male_body(silhouette: Array[Rect2], shade: Array[Rect2]) -> void:
	# 머리 · 턱 · 목 (머리카락은 헤어 스타일 레이어가 그린다)
	silhouette.append(Rect2(11, 6, 10, 6))
	silhouette.append(Rect2(12, 12, 8, 1))
	silhouette.append(Rect2(14, 13, 4, 2))
	# 넓은 어깨 · 두꺼운 몸통 · 일자 허리
	silhouette.append(Rect2(8, 14, 16, 3))
	silhouette.append(Rect2(9, 17, 14, 6))
	silhouette.append(Rect2(10, 23, 12, 2))
	# 양팔
	silhouette.append(Rect2(6, 15, 3, 9))
	silhouette.append(Rect2(23, 15, 3, 6))
	silhouette.append(Rect2(22, 21, 3, 2))
	# 다리 · 부츠
	silhouette.append(Rect2(10, 25, 5, 5))
	silhouette.append(Rect2(17, 25, 5, 5))
	silhouette.append(Rect2(9, 29, 6, 2))
	silhouette.append(Rect2(17, 29, 6, 2))
	# 음영
	shade.append(Rect2(16, 17, 3, 6))
	shade.append(Rect2(17, 25, 2, 5))
	shade.append(Rect2(6, 20, 3, 2))


func _build_female_body(silhouette: Array[Rect2], shade: Array[Rect2]) -> void:
	# 머리 · 가느다란 턱 · 목
	silhouette.append(Rect2(11, 6, 10, 6))
	silhouette.append(Rect2(13, 12, 6, 1))
	silhouette.append(Rect2(14, 13, 4, 2))
	# 좁은 어깨 · 잘록한 허리 · 곡선 몸통
	silhouette.append(Rect2(10, 14, 12, 3))
	silhouette.append(Rect2(11, 17, 10, 4))
	silhouette.append(Rect2(13, 21, 6, 2))
	silhouette.append(Rect2(11, 23, 10, 2))
	# 양팔
	silhouette.append(Rect2(8, 15, 3, 9))
	silhouette.append(Rect2(22, 15, 3, 6))
	silhouette.append(Rect2(21, 21, 3, 2))
	# 다리 · 부츠
	silhouette.append(Rect2(11, 25, 4, 5))
	silhouette.append(Rect2(17, 25, 4, 5))
	silhouette.append(Rect2(10, 29, 5, 2))
	silhouette.append(Rect2(17, 29, 5, 2))
	# 음영
	shade.append(Rect2(16, 17, 2, 4))
	shade.append(Rect2(18, 25, 1, 5))
	shade.append(Rect2(8, 20, 3, 2))


func _build_hair(hair: Array[Rect2], highlights: Array[Rect2]) -> void:
	match hair_style:
		"buzz":
			# 빡빡이 — 민머리 위 얇은 잔머리 + 반짝 하이라이트
			hair.append(Rect2(13, 3, 6, 1))
			hair.append(Rect2(12, 4, 8, 1))
			hair.append(Rect2(11, 5, 10, 2))
			highlights.append(Rect2(13, 3, 1, 1))
			highlights.append(Rect2(18, 3, 1, 1))
			highlights.append(Rect2(15, 4, 1, 1))
		"super_perm":
			# 왕파마 — 둥글게 부풀어 오른 곱슬 실루엣
			hair.append(Rect2(11, 1, 2, 2))
			hair.append(Rect2(14, 1, 2, 2))
			hair.append(Rect2(17, 1, 2, 2))
			hair.append(Rect2(20, 1, 2, 2))
			hair.append(Rect2(10, 2, 12, 3))
			hair.append(Rect2(9, 4, 14, 3))
			hair.append(Rect2(8, 5, 2, 4))
			hair.append(Rect2(22, 5, 2, 4))
			hair.append(Rect2(9, 9, 2, 4))
			hair.append(Rect2(21, 9, 2, 4))
			hair.append(Rect2(10, 7, 12, 1))
		"part":
			# 가르마 — 7:3 으로 갈라진 앞머리와 갈라진 틈
			hair.append(Rect2(11, 3, 5, 4))
			hair.append(Rect2(17, 3, 4, 4))
			hair.append(Rect2(12, 7, 4, 1))
			hair.append(Rect2(17, 7, 3, 1))
			hair.append(Rect2(10, 4, 2, 5))
			hair.append(Rect2(20, 4, 2, 4))
		"bob":
			# 단발 — 턱선까지 내려오는 둥근 단발
			hair.append(Rect2(12, 3, 8, 4))
			hair.append(Rect2(11, 4, 2, 3))
			hair.append(Rect2(19, 4, 2, 3))
			hair.append(Rect2(9, 4, 2, 7))
			hair.append(Rect2(21, 4, 2, 7))
			hair.append(Rect2(9, 11, 2, 3))
			hair.append(Rect2(21, 11, 2, 3))
			hair.append(Rect2(11, 7, 10, 1))
		"straight":
			# 생머리 — 허리 근처까지 곧게 떨어지는 긴 머리
			hair.append(Rect2(12, 3, 8, 4))
			hair.append(Rect2(11, 4, 2, 3))
			hair.append(Rect2(19, 4, 2, 3))
			hair.append(Rect2(9, 4, 2, 18))
			hair.append(Rect2(21, 4, 2, 18))
			hair.append(Rect2(11, 7, 10, 1))
		"ponytail":
			# 포니테일 — 왼쪽으로 길게 흐르는 꼬리
			hair.append(Rect2(12, 3, 8, 4))
			hair.append(Rect2(11, 4, 2, 3))
			hair.append(Rect2(19, 4, 2, 3))
			hair.append(Rect2(10, 4, 2, 2))
			hair.append(Rect2(7, 5, 2, 5))
			hair.append(Rect2(6, 10, 2, 6))
			hair.append(Rect2(7, 16, 2, 4))
			hair.append(Rect2(21, 4, 2, 4))
		"wave":
			# 웨이브 — S자로 굽이치는 풍성한 머리
			hair.append(Rect2(12, 3, 8, 4))
			hair.append(Rect2(11, 4, 2, 3))
			hair.append(Rect2(19, 4, 2, 3))
			hair.append(Rect2(9, 4, 2, 4))
			hair.append(Rect2(8, 8, 2, 4))
			hair.append(Rect2(9, 12, 2, 3))
			hair.append(Rect2(8, 15, 2, 4))
			hair.append(Rect2(9, 19, 2, 3))
			hair.append(Rect2(21, 4, 2, 4))
			hair.append(Rect2(22, 8, 2, 4))
			hair.append(Rect2(21, 12, 2, 3))
			hair.append(Rect2(22, 15, 2, 4))
		_:
			# 숏컷 (남자 기본) — 깔끔한 짧은 머리
			hair.append(Rect2(12, 3, 8, 4))
			hair.append(Rect2(11, 4, 2, 4))
			hair.append(Rect2(19, 4, 2, 4))


func _build_headgear(headgear: Array[Rect2], accent_parts: Array[Rect2]) -> void:
	match current_class:
		"warrior":
			# 투구 볏 장식
			accent_parts.append(Rect2(15, 1, 2, 3))
		"ranger":
			# 두건 꼭지
			headgear.append(Rect2(14, 2, 4, 2))
			headgear.append(Rect2(15, 1, 2, 1))
		"mage":
			# 뾰족모자
			headgear.append(Rect2(15, 0, 2, 2))
			headgear.append(Rect2(13, 2, 6, 1))
			headgear.append(Rect2(10, 3, 12, 1))
			accent_parts.append(Rect2(15, 2, 2, 1))


func _build_weapon(metal: Array[Rect2], wood: Array[Rect2], accent_parts: Array[Rect2]) -> void:
	match current_class:
		"warrior":
			# 검 — 날 · 끝 · 가드 · 손잡이 · 손잡이 끝
			metal.append(Rect2(25, 4, 2, 13))
			metal.append(Rect2(25, 2, 2, 2))
			accent_parts.append(Rect2(22, 17, 8, 2))
			wood.append(Rect2(25, 18, 2, 4))
			accent_parts.append(Rect2(24, 22, 3, 1))
		"ranger":
			# 활 — 오른쪽으로 굽은 활대
			wood.append(Rect2(24, 4, 2, 2))
			wood.append(Rect2(26, 5, 2, 2))
			wood.append(Rect2(27, 7, 2, 2))
			wood.append(Rect2(28, 9, 2, 2))
			wood.append(Rect2(28, 12, 2, 4))
			wood.append(Rect2(28, 16, 2, 2))
			wood.append(Rect2(27, 18, 2, 2))
			wood.append(Rect2(26, 20, 2, 2))
			wood.append(Rect2(24, 21, 2, 2))
			accent_parts.append(Rect2(28, 13, 2, 2))
		"mage":
			# 지팡이 — 자루 · 금장식 · 구슬
			wood.append(Rect2(25, 8, 2, 21))
			accent_parts.append(Rect2(24, 8, 4, 1))
			accent_parts.append(Rect2(24, 2, 4, 4))
			accent_parts.append(Rect2(25, 1, 2, 1))
			accent_parts.append(Rect2(25, 6, 2, 1))
