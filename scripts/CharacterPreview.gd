class_name CharacterPreview
extends Control

## KINGrpg 캐릭터 미리보기.
## 32x32 픽셀 그리드에 어두운 실루엣을 그리고, 직업별 무기(검 · 활 · 지팡이)와
## 은은한 직업별 외곽 하이라이트를 픽셀 블록 스타일로 그린다.

const GRID_SIZE := 32.0

const BODY_COLOR := Color(0.086, 0.1, 0.176, 1)
const BODY_SHADE := Color(0.055, 0.065, 0.118, 1)
const EYE_COLOR := Color(0.98, 0.9, 0.62, 1)
const STEEL_COLOR := Color(0.82, 0.86, 0.95, 1)
const WOOD_COLOR := Color(0.55, 0.4, 0.24, 1)
const STRING_COLOR := Color(0.85, 0.88, 0.96, 0.8)
const ORB_CORE_COLOR := Color(1, 0.92, 0.72, 1)

const ACCENTS := {
	"": Color(0.62, 0.68, 0.85, 1),
	"warrior": Color(0.960784, 0.788235, 0.337255, 1),
	"ranger": Color(0.45, 0.86, 0.55, 1),
	"mage": Color(0.98, 0.58, 0.28, 1),
}

var current_class: String = ""


func _ready() -> void:
	resized.connect(queue_redraw)


func set_class(class_id: String) -> void:
	current_class = class_id
	queue_redraw()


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
	var metal: Array[Rect2] = []
	var wood: Array[Rect2] = []
	var accent_parts: Array[Rect2] = []
	var eyes: Array[Rect2] = []

	_build_body(silhouette, shade)
	_build_headgear(silhouette, accent_parts)
	_build_weapon(metal, wood, accent_parts)
	eyes.append(Rect2(13, 8, 2, 2))
	eyes.append(Rect2(17, 8, 2, 2))

	# 1) 외곽 하이라이트 — 실루엣과 무기 블록보다 1픽셀 크게
	var rimmed: Array[Rect2] = []
	rimmed.append_array(silhouette)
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

	# 2) 어두운 실루엣
	for block in silhouette:
		draw_rect(_to_px(block, origin, cell), BODY_COLOR)
	for block in shade:
		draw_rect(_to_px(block, origin, cell), BODY_SHADE)

	# 3) 빛나는 눈
	for block in eyes:
		draw_rect(_to_px(block, origin, cell), EYE_COLOR)

	# 4) 무기 — 픽셀 블록
	for block in wood:
		draw_rect(_to_px(block, origin, cell), WOOD_COLOR)
	for block in metal:
		draw_rect(_to_px(block, origin, cell), STEEL_COLOR)
	for block in accent_parts:
		draw_rect(_to_px(block, origin, cell), accent)

	# 5) 직업별 추가 디테일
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
	# 머리카락 · 머리 · 턱 · 목
	silhouette.append(Rect2(12, 4, 8, 2))
	silhouette.append(Rect2(11, 6, 10, 6))
	silhouette.append(Rect2(12, 12, 8, 1))
	silhouette.append(Rect2(14, 13, 4, 2))
	# 어깨 · 몸통 · 허리
	silhouette.append(Rect2(9, 14, 14, 3))
	silhouette.append(Rect2(10, 17, 12, 6))
	silhouette.append(Rect2(11, 23, 10, 2))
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
	shade.append(Rect2(11, 7, 10, 1))
	shade.append(Rect2(16, 17, 3, 6))
	shade.append(Rect2(17, 25, 2, 5))
	shade.append(Rect2(6, 20, 3, 2))


func _build_headgear(silhouette: Array[Rect2], accent_parts: Array[Rect2]) -> void:
	match current_class:
		"warrior":
			# 투구 볏 장식
			accent_parts.append(Rect2(15, 1, 2, 3))
		"ranger":
			# 두건 꼭지
			silhouette.append(Rect2(14, 2, 4, 2))
			silhouette.append(Rect2(15, 1, 2, 1))
		"mage":
			# 뾰족모자
			silhouette.append(Rect2(15, 0, 2, 2))
			silhouette.append(Rect2(13, 2, 6, 1))
			silhouette.append(Rect2(10, 3, 12, 1))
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
