class_name HairTint
extends RefCounted

## 헤어 오버레이 스프라이트(회색조)를 선택한 헤어 색 팔레트로 다시 칠한다.
##
## 스프라이트는 밝기 단계가 정해진 회색조다: 0(외곽선·머리 결) · ~140(그림자) · ~178(기본) · 247(광택).
## 예전에는 draw_texture_rect 의 modulate 곱셈으로 틴트했는데, 곱셈은 검정(0)을 검정으로 남겨서
## 갈색·흰색 머리에서도 외곽선과 머리 결의 검은 선이 그대로 검게 보였다 — 그래서 밝은 머리의
## 광택 부분이 '검은 머리 광택'처럼 어둡게 보였다.
## 여기서는 픽셀 밝기를 팔레트 색으로 매핑한다:
##  - 갈색: 따뜻한 밤색 기본 + 캐러멜빛 밝은 광택
##  - 흰색/회색: 깨끗한 은회색 기본 + 밝은 흰 광택
##  - 검은색: 칠흑 기본 + 은은한 차가운 짙은 회색 광택
## 머리 내부의 검은 선(외곽선이 아닌 픽셀)은 그림자 색으로 바꿔 밝은 머리에서도 검은 줄이 튀지 않게 한다.

## 밝기 정지점 (소스 회색조 픽셀 값, 0~255)
const STOPS: Array[float] = [0.0, 135.0, 180.0, 247.0]
const STOP_KEYS: Array[String] = ["outline", "shadow", "base", "highlight"]

const PALETTES := {
	"black": {
		"outline": Color(0.08, 0.08, 0.12, 1.0),
		"shadow": Color(0.13, 0.14, 0.20, 1.0),
		"base": Color(0.20, 0.21, 0.29, 1.0),
		"highlight": Color(0.38, 0.40, 0.52, 1.0),
	},
	"brown": {
		"outline": Color(0.23, 0.13, 0.06, 1.0),
		"shadow": Color(0.44, 0.25, 0.11, 1.0),
		"base": Color(0.64, 0.37, 0.17, 1.0),
		"highlight": Color(0.96, 0.72, 0.40, 1.0),
	},
	"white": {
		"outline": Color(0.42, 0.45, 0.52, 1.0),
		"shadow": Color(0.66, 0.69, 0.76, 1.0),
		"base": Color(0.85, 0.87, 0.91, 1.0),
		"highlight": Color(1.0, 1.0, 1.0, 1.0),
	},
}

static var _cache: Dictionary = {}


static func palette_for(color_id: String) -> Dictionary:
	return PALETTES.get(color_id, PALETTES["black"])


## 밝기(luminance 0~255)를 헤어 팔레트 색으로 매핑한다.
## inner_dark: 외곽선이 아닌 머리 내부의 검은 선 → 그림자 색으로 부드럽게.
static func color_for_luminance(lum: float, color_id: String, inner_dark: bool = false) -> Color:
	var pal: Dictionary = palette_for(color_id)
	if inner_dark and lum < 30.0:
		return pal["shadow"]
	if lum <= STOPS[0]:
		return pal["outline"]
	if lum >= STOPS[STOPS.size() - 1]:
		return pal["highlight"]
	for i in range(STOPS.size() - 1):
		if lum <= STOPS[i + 1]:
			var t: float = (lum - STOPS[i]) / (STOPS[i + 1] - STOPS[i])
			var c1: Color = pal[STOP_KEYS[i]]
			var c2: Color = pal[STOP_KEYS[i + 1]]
			return c1.lerp(c2, t)
	return pal["highlight"]


static func recolor_image(source: Image, color_id: String) -> Image:
	var img: Image = source.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var alpha := PackedFloat32Array()
	alpha.resize(w * h)
	for y in range(h):
		for x in range(w):
			alpha[y * w + x] = img.get_pixel(x, y).a
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var a: float = alpha[y * w + x]
			if a <= 0.0:
				continue
			var px: Color = img.get_pixel(x, y)
			var lum: float = px.get_luminance() * 255.0
			var boundary: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
			if not boundary:
				boundary = alpha[y * w + (x - 1)] <= 0.0 or alpha[y * w + (x + 1)] <= 0.0 or alpha[(y - 1) * w + x] <= 0.0 or alpha[(y + 1) * w + x] <= 0.0
			var c: Color = color_for_luminance(lum, color_id, lum < 30.0 and not boundary)
			c.a = a
			out.set_pixel(x, y, c)
	return out


## 원본 헤어 스프라이트 + 헤어 색 → 다시 칠한 텍스처 (캐시).
static func texture_for(source: Texture2D, sprite_name: String, color_id: String) -> Texture2D:
	if source == null:
		return null
	var safe_color: String = color_id if PALETTES.has(color_id) else "black"
	var key: String = "%s|%s" % [sprite_name, safe_color]
	if _cache.has(key):
		return _cache[key]
	var img: Image = source.get_image()
	if img == null:
		return source
	var tex := ImageTexture.create_from_image(recolor_image(img, safe_color))
	_cache[key] = tex
	return tex


static func clear_cache() -> void:
	_cache.clear()
