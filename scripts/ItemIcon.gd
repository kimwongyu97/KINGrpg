class_name ItemIcon
extends RefCounted

## 〈아이모〉 감성의 가방 아이콘 — 아이템 종류마다 16×16 도트 픽셀 아트를 코드로 찍어
## ImageTexture 로 캐시한다. (외부 PNG 임포트 없이 어느 아이템 ID든 또렷한 아이콘을 보장)
## - 각 아이콘은 16행 × 16글자 문자열 + 문자별 색 팔레트로 정의한다.
## - texture_for(item_id, pixels) 는 요청한 픽셀 크기(예: 46, 30)로 NEAREST 확대한 텍스처를 돌려준다.
## - 등급(일반/에픽/전설)별 슬롯 배경·테두리 색도 여기서 함께 정의한다.

const SIZE := 16

const TIER_STYLES := {
	"일반": {
		"bg": Color(0.94, 0.96, 1.0, 1.0),
		"border": Color(0.56, 0.64, 0.82, 1.0),
		"label": Color(0.18, 0.28, 0.5, 1.0),
	},
	"에픽": {
		"bg": Color(0.94, 0.89, 1.0, 1.0),
		"border": Color(0.6, 0.36, 0.86, 1.0),
		"label": Color(0.45, 0.2, 0.7, 1.0),
	},
	"전설": {
		"bg": Color(1.0, 0.94, 0.82, 1.0),
		"border": Color(0.92, 0.62, 0.16, 1.0),
		"label": Color(0.72, 0.42, 0.05, 1.0),
	},
}

const ICONS := {
	"potion_hp": {
		"pal": {"k": "#2a1c26", "c": "#b07a42", "g": "#ffd9dd", "r": "#d83c46", "R": "#98202c", "w": "#ffffff"},
		"rows": [
			"................",
			"......kkkk......",
			"......kcck......",
			".....kkkkkk.....",
			".....kggggk.....",
			"....kggggggk....",
			"....kgrrrrgk....",
			"...kgrrrrrrgk...",
			"...krrwwrrrrk...",
			"...krwwrrrRrk...",
			"...krrrrrrrRk...",
			"...krrrrrRRrk...",
			"...krrrrRRRrk...",
			"....krrRRRrk....",
			"....kkkkkkkk....",
			"................",
		],
	},
	"potion_mp": {
		"pal": {"k": "#1c2238", "c": "#b07a42", "g": "#d6e9ff", "r": "#3d7ff0", "R": "#264db0", "w": "#ffffff"},
		"rows": [
			"................",
			"......kkkk......",
			"......kcck......",
			".....kkkkkk.....",
			".....kggggk.....",
			"....kggggggk....",
			"....kgrrrrgk....",
			"...kgrrrrrrgk...",
			"...krrwwrrrrk...",
			"...krwwrrrRrk...",
			"...krrrrrrrRk...",
			"...krrrrrRRrk...",
			"...krrrrRRRrk...",
			"....krrRRRrk....",
			"....kkkkkkkk....",
			"................",
		],
	},
	"starter_sword": {
		"pal": {"k": "#231d2b", "w": "#f2f6fb", "W": "#b8c4d6", "y": "#e3b04a", "b": "#7d4e29", "o": "#a9b6c9"},
		"rows": [
			"................",
			".......kk.......",
			"......kwwk......",
			"......kwWk......",
			"......kwWk......",
			"......kwWk......",
			"......kwWk......",
			"......kwWk......",
			"......kwWk......",
			"......kwWk......",
			".....kkkkkk.....",
			".....kyyyyk.....",
			"......kyyk......",
			"......kbyk......",
			"......kbbk......",
			"......kkkk......",
		],
	},
	"starter_bow": {
		"pal": {"k": "#231d2b", "y": "#c98d47", "Y": "#8f5c2a", "s": "#e6e0d0"},
		"rows": [
			"................",
			".....kkkk.......",
			"....kyyykkk.....",
			"...kyyYk..k.....",
			"...kyk....k.....",
			"..kyk.....k.....",
			"..kyk.....k.....",
			"..kyk.....k.....",
			"..kyk.....k.....",
			"..kyk.....k.....",
			"..kyk.....k.....",
			"...kyk....k.....",
			"...kyyYk..k.....",
			"....kyyykkk.....",
			".....kkkk.......",
			"................",
		],
	},
	"starter_staff": {
		"pal": {"k": "#231d2b", "p": "#b475e6", "P": "#7a44b0", "w": "#f6e8ff", "s": "#a8753f", "S": "#7c5229"},
		"rows": [
			"................",
			"......kkkk......",
			".....kppppk.....",
			"....kpwwppPk....",
			"....kpwppPPk....",
			"....kppppPPk....",
			".....kppPPk.....",
			"......ksSk......",
			"......ksSk......",
			"......ksSk......",
			"......ksSk......",
			"......ksSk......",
			"......ksSk......",
			"......ksSk......",
			"......kSSk......",
			"......kkkk......",
		],
	},
	"iron_glove": {
		"pal": {"k": "#20222b", "m": "#8d95a3", "M": "#5e6674", "w": "#e8edf4", "d": "#3d434e"},
		"rows": [
			"................",
			"...kkkkkkkkkk...",
			"..kmmmmmmmmmmk..",
			"..kmwmmmmmmMdk..",
			"..kmwmmmmmmMdk..",
			"..kmmkmmkmmMdk..",
			"..kmmkmmkmmMdk..",
			"..kmmmmmmmmMdk..",
			"..kmwmmmmmmMdk..",
			"...kmmmmmmmMdk..",
			"....kmmmmmmMk...",
			"....kmmmmmmMk...",
			"....kmmmmmMk....",
			".....kmmMMk.....",
			"......kkkk......",
			"................",
		],
	},
	"cloth_hat": {
		"pal": {"k": "#2b221b", "t": "#d6b071", "T": "#a97f45", "h": "#efd9a3", "H": "#b9914f"},
		"rows": [
			"................",
			".....kkkkkk.....",
			"....ktttttk.....",
			"...ktttttttk....",
			"...kttTTTttk....",
			"..kkkkkkkkkkkk..",
			".khhhhhhhhhhhhk.",
			".khhHHHHHHHHhhk.",
			"..kkkkkkkkkkkk..",
			"................",
			"................",
			"................",
			"................",
			"................",
			"................",
			"................",
		],
	},
	"cloth_top": {
		"pal": {"k": "#232633", "l": "#e8edf6", "L": "#b7c1d4", "y": "#d8a84a", "w": "#ffffff"},
		"rows": [
			"................",
			"....kk....kk....",
			"...kllk..kllk...",
			"..kllllkkllllk..",
			"..klllllllllLk..",
			"..klllllllllLk..",
			"..klllyyyyllLk..",
			"..klllllllllLk..",
			"..klllLllLllLk..",
			"..klllLllLllLk..",
			"..klllllllllLk..",
			"...klllllllLk...",
			"...klllllllLk...",
			"...klllllllLk...",
			"....kkkkkkkk....",
			"................",
		],
	},
	"leather_shoes": {
		"pal": {"k": "#2a1e17", "b": "#a0653a", "d": "#6c3f20", "w": "#e0b98a"},
		"rows": [
			"................",
			"....kkkkkk......",
			"...kbbbbbbk.....",
			"...kbbbbbbk.....",
			"...kbwbbbbk.....",
			"...kbbbbbbk.....",
			"...kbbbbbbk.....",
			"...kbbbbbbkkk...",
			"...kbbbbbbbbbk..",
			"...kbdbbbbbbbk..",
			"...kbbbbbbbbbk..",
			"..kbbbbbbbbbbk..",
			"..kddddddddddk..",
			"..kkkkkkkkkkkk..",
			"................",
			"................",
		],
	},
	"leather_belt": {
		"pal": {"k": "#2a1e17", "b": "#9a5f33", "d": "#6c3f20", "y": "#e0b34a", "Y": "#a67c28"},
		"rows": [
			"................",
			"................",
			"................",
			"..kkkkkkkkkkkk..",
			"..kbbbbbbbbbbk..",
			"..kbddbbbbddbk..",
			"..kbbyyyyyydbk..",
			"..kbbykYYkyybk..",
			"..kbbykYYkyybk..",
			"..kbbyyyyyydbk..",
			"..kbddbbbbddbk..",
			"..kbbbbbbbbbbk..",
			"..kkkkkkkkkkkk..",
			"................",
			"................",
			"................",
		],
	},
	"traveler_cape": {
		"pal": {"k": "#1d2233", "c": "#3f6ac4", "C": "#29478a", "w": "#8fb2f0"},
		"rows": [
			"................",
			"....kkkkkkkk....",
			"...kcccccccck...",
			"...kcwcccccck...",
			"...kcwcccccck...",
			"...kcccccccck...",
			"..kcccccccccck..",
			"..kcccccccccck..",
			"..kcCccccccCck..",
			"..kcCccccccCck..",
			"..kcCccccccCck..",
			"..kcCccccccCck..",
			"..kcCCccccCCck..",
			"..kCCCcCCcCCCk..",
			"..kkkkkkkkkkkk..",
			"................",
		],
	},
	"oak_shield": {
		"pal": {"k": "#2a1e17", "b": "#b47a42", "B": "#7e5127", "w": "#d9b27c", "y": "#e0b34a"},
		"rows": [
			"................",
			"...kkkkkkkkkk...",
			"..kwwwwwwwwwwk..",
			"..kwwbbbbbbwwk..",
			"..kkkkkkkkkkkk..",
			"..kbbbbbbbbbbk..",
			"..kbbBbbbbBbbk..",
			"..kbbbbyybbbbk..",
			"..kbbbbyybbbbk..",
			"..kbbBbyybBbbk..",
			"..kbbbbbbbbbbk..",
			"...kbbbbbbbbk...",
			"....kbbbbbbk....",
			".....kbbbbk.....",
			"......kkkk......",
			"................",
		],
	},
	"leather_quiver": {
		"pal": {"k": "#2a1e17", "b": "#9a5f33", "d": "#6c3f20", "w": "#e8edf4", "y": "#e0b34a"},
		"rows": [
			"................",
			"...k...k...k....",
			"..kwk.kwk.kwk...",
			"..kwk.kwk.kwk...",
			"..kwk.kwk.kwk...",
			"..kkk.kkk.kkk...",
			"..kbbbbbbbbbk...",
			"..kbbbbbbbbbk...",
			"..kbdbbbbbbbk...",
			"...kbbbbbbbk....",
			"...kbbbbbbbk....",
			"...kbbbbbbbk....",
			"....kbbbbbk.....",
			"....kkkkkkk.....",
			"................",
			"................",
		],
	},
	"apprentice_orb": {
		"pal": {"k": "#1f2433", "p": "#58b6ea", "P": "#2f78c4", "w": "#e8f7ff", "c": "#a8753f", "C": "#7c5229"},
		"rows": [
			"................",
			"......kkkk......",
			"....kkppppkk....",
			"...kppppppppk...",
			"..kppwwppppppk..",
			"..kpwwppppppPk..",
			"..kpwppppppPPk..",
			"..kpppppppPPPk..",
			"..kppppppPPPPk..",
			"...kppppPPPPk...",
			"....kppPPPkk....",
			".....kppPk......",
			"......kkk.......",
			"......kck.......",
			"......kCk.......",
			".......k........",
		],
	},
	"steel_sword": {
		"pal": {"k": "#1e2230", "w": "#ffffff", "W": "#cfe0f5", "S": "#7f9cc4", "y": "#e3b04a", "b": "#4a5f86", "o": "#8fa8cc"},
		"rows": [
			"................",
			".......kk....w..",
			"......kwwk..w...",
			"......kwWk.w....",
			"......kwSk......",
			"......kwSk......",
			"......kwSk......",
			"......kwSk......",
			"......kwSk......",
			"......kwSk......",
			".....kkkkkk.....",
			".....kyyyyk.....",
			"......kyyk......",
			"......kbyk......",
			"......kbbk......",
			"......kkkk......",
		],
	},
	"sharp_boots": {
		"pal": {"k": "#1c2a1f", "b": "#4f9a5a", "d": "#2f6b3d", "w": "#c8f2c0", "y": "#e3c04a"},
		"rows": [
			"................",
			"....kkkkkk......",
			"...kbbbbbbk.....",
			"...kbwbbbbk.....",
			"...kbbbbbbk.....",
			"...kbbbbbbk.....",
			"...kbbbbbbkkk...",
			"...kbyybbbbbk...",
			"...kbdbbbbbbk...",
			"...kbbbbbbbbk...",
			"..kbbbbbbbbbbk..",
			"..kddddddddddk..",
			"..kkkkkkkkkkkk..",
			"................",
			"................",
			"................",
		],
	},
	"slime_gel": {
		"pal": {"k": "#1f3a2a", "g": "#7ed957", "w": "#e8ffd0", "G": "#4aa63e"},
		"rows": [
			"................",
			"................",
			"......kkkk......",
			"....kkggggkk....",
			"...kggwwggggk...",
			"..kggwgggggggk..",
			"..kgggggggggGk..",
			"..kggggggggGGk..",
			"..kgggggggGGGk..",
			"...kggggGGGGk...",
			"...kgggGGGGGk...",
			"....kGGGGGGk....",
			".....kkkkkk.....",
			"................",
			"................",
			"................",
		],
	},
	"blue_gel": {
		"pal": {"k": "#162a44", "g": "#5ba8f0", "w": "#e8f6ff", "G": "#2f6fb8"},
		"rows": [
			"................",
			"................",
			"......kkkk......",
			"....kkggggkk....",
			"...kggwwggggk...",
			"..kggwgggggggk..",
			"..kgggggggggGk..",
			"..kggggggggGGk..",
			"..kgggggggGGGk..",
			"...kggggGGGGk...",
			"...kgggGGGGGk...",
			"....kGGGGGGk....",
			".....kkkkkk.....",
			"................",
			"................",
			"................",
		],
	},
	"poison_gel": {
		"pal": {"k": "#2a1c3e", "g": "#a06ae0", "w": "#f0e0ff", "G": "#6a3aa8", "y": "#c8f56a"},
		"rows": [
			"................",
			"................",
			"..k...kkkk...k..",
			".kgk.kggggk.kgk.",
			".kgkkggwwggkkgk.",
			"..kgggwggggggk..",
			"..kgggggggggGk..",
			"..kggggggggGGk..",
			"..kgggggggGGGk..",
			"...kggggGGGGk...",
			"..kgggGGGGGGk...",
			".k.kGGGGGGk.k...",
			".kgk.kkkkk.kgk..",
			"..k...kkkk...k..",
			"................",
			"................",
		],
	},
	"dark_gel": {
		"pal": {"k": "#12142e", "g": "#4a40a0", "w": "#7fe8ff", "G": "#2a2470", "c": "#7fe8ff"},
		"rows": [
			"................",
			"................",
			"......kkkk......",
			"....kkggggkk....",
			"...kggwwggggk...",
			"..kggwgggggggk..",
			"..kgggggggggGk..",
			"..kggggggggGGk..",
			"..kgggggggGGGk..",
			"...kggggGGGGk...",
			"...kgggGGGGGk...",
			"....kGGGGGGk....",
			".....kkkkkk.....",
			"................",
			"................",
			"................",
		],
	},
	"slime_crown": {
		"pal": {"k": "#3a2a12", "y": "#f2c23c", "w": "#fff2b0", "g": "#96e86a"},
		"rows": [
			"................",
			"................",
			"..k..k..k...kk..",
			".kyk.kykyk.kkyk.",
			".kyykyyyyyykyyk.",
			".kyyyyyyyyyyyyk.",
			".kyywywyyywyyyk.",
			".kyyyyyyyyyyyyk.",
			"..kyyyyyyyyyyk..",
			"..kkyyyyyyyykk..",
			"...kkyyyyyykk...",
			"....kkggggkk....",
			".....kkkkkk.....",
			"................",
			"................",
			"................",
		],
	},
	"misc": {
		"pal": {"k": "#2a1e17", "b": "#b07a42", "B": "#7e5127", "y": "#e0b34a", "w": "#e8d4a8"},
		"rows": [
			"................",
			"......kkkk......",
			".....kbbbbk.....",
			"....kbwbbbbk....",
			"...kbbbbbbbbk...",
			"...kbbyyyybbk...",
			"...kbbykkybbk...",
			"...kbbykkybbk...",
			"...kbbyyyybbk...",
			"...kbbbbbbbbk...",
			"...kbbBBBBbbk...",
			"....kbbbbbbk....",
			".....kkkkkk.....",
			"................",
			"................",
			"................",
		],
	},
}

static var _images: Dictionary = {}
static var _textures: Dictionary = {}


static func has_icon(item_id: String) -> bool:
	return ICONS.has(item_id)


static func resolved_id(item_id: String) -> String:
	return item_id if ICONS.has(item_id) else "misc"


static func tier_style(tier: String) -> Dictionary:
	return TIER_STYLES.get(tier, TIER_STYLES["일반"])


## 16×16 원본 픽셀 아트 이미지 (테스트 · 검증용).
static func source_image(item_id: String) -> Image:
	var id: String = resolved_id(item_id)
	if _images.has(id):
		return _images[id]
	var def: Dictionary = ICONS[id]
	var pal: Dictionary = def["pal"]
	var rows: Array = def["rows"]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in range(rows.size()):
		var row: String = str(rows[y])
		for x in range(mini(row.length(), SIZE)):
			var ch: String = row.substr(x, 1)
			if ch == "." or not pal.has(ch):
				continue
			img.set_pixel(x, y, Color(str(pal[ch])))
	_images[id] = img
	return img


## 요청 크기(pixels × pixels)로 NEAREST 확대한 아이콘 텍스처.
static func texture_for(item_id: String, pixels: int = 48) -> ImageTexture:
	var id: String = resolved_id(item_id)
	var px: int = maxi(pixels, 1)
	var key: String = "%s|%d" % [id, px]
	if _textures.has(key):
		return _textures[key]
	var img: Image = source_image(id).duplicate()
	if px != SIZE:
		img.resize(px, px, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


static func clear_cache() -> void:
	_images.clear()
	_textures.clear()
