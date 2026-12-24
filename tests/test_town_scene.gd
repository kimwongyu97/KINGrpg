extends SceneTree

## 마을 광장(Town) 통합 회귀 테스트 — 캐릭터 생성 → 게임 입장 → 마을 광장.
##
## 실행:
##   godot --headless --path . -s tests/test_town_scene.gd
##
## 720×1280 세로 화면에서 검증한다:
##  - Main 화면의 [게임 입장 ▶] → Town.tscn 전환 · GameSession 활성 캐릭터/시작 아이템
##  - 마을 배경(1600×1600 PNG × 2 = 3200×3200 월드) · Camera2D 경계 고정 · 플레이어 SD 스프라이트 레이어 · 이동/충돌/좌우 반전
##  - 가상 조이스틱 터치 드래그 · HUD(이름 · Lv · HP/MP · 골드) · 하단 채팅/말풍선
##  - NPC 4명 대화(잡화상인 구매 · 대장장이 · 거래소 · 사냥터 포탈)
##  - NPC 4명 · 가짜 AI 모험가 0명 · 프레즌스(_apply_online_players)로 주입한 실제 접속자만 표시 · 가방/장비(9칸) 모달 · 스탯 모달 · 마을 안내 모달
##  - 다른 모험가 터치 → 1:1 거래 신청 → 골드 입력 · 아이템 올리기 · 잠금 · 거래 확정 → GameSession 실제 교환

const VIEWPORT_SIZE := Vector2i(720, 1280)

var failures: Array[String] = []
var passed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _initialize() -> void:
	_run()


func _wait(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _find(node: Node, target_name: String) -> Node:
	return node.find_child(target_name, true, false)


## Godot Viewport GUI 히트 테스트를 흉내 낸다.
func _hit_test(node: Node, pos: Vector2) -> Control:
	if node is Control:
		var c: Control = node
		if not c.is_visible_in_tree():
			return null
		if c.clip_contents and not c.get_global_rect().has_point(pos):
			return null
	var kids: Array = node.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var hit: Control = _hit_test(kids[i], pos)
		if hit != null:
			return hit
	if node is Control:
		var self_control: Control = node
		if self_control.mouse_filter != Control.MOUSE_FILTER_IGNORE and self_control.get_global_rect().has_point(pos):
			return self_control
	return null


func _tap(pos: Vector2) -> void:
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = pos
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(2)


func _tap_control(control: Control) -> void:
	await _tap(control.get_global_rect().get_center())


## 멀티터치 재현 — 지정한 터치 index 의 손가락을 누르고 / 끄고 / 끌어 준다.
## (index 0 은 조이스틱, index 1 은 둘째 손가락 — index 1 은 Godot 의 터치→마우스 에뮬레이션을 받지 못한다.)
func _touch_down(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = true
	Input.parse_input_event(ev)


func _touch_up(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = false
	Input.parse_input_event(ev)


func _touch_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.relative = relative
	Input.parse_input_event(ev)


## 모달 ScrollContainer 를 손가락으로 위로 끌어 스크롤한다(Android 터치 드래그 재현).
func _drag_scroll_up(scroll: ScrollContainer, fingers: int = 8, step: float = 24.0) -> void:
	var rect: Rect2 = scroll.get_global_rect()
	var pos: Vector2 = rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.72)
	_touch_down(0, pos)
	await _wait(2)
	for i in range(1, fingers + 1):
		var next_pos: Vector2 = pos + Vector2(0.0, -step * float(i))
		_touch_drag(0, next_pos, Vector2(0.0, -step))
		await _wait(1)
	_touch_up(0, pos + Vector2(0.0, -step * float(fingers)))
	await _wait(3)


## ScrollContainer 내부의 비상호작용 컨테이너들이 MOUSE_FILTER_PASS 로 설정됐는지 검사한다(버튼은 STOP 유지 가능).
func _scroll_containers_pass(scroll: ScrollContainer) -> bool:
	var ok: bool = true
	var stack: Array = [scroll]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child in n.get_children():
			if child is Control:
				var c: Control = child
				if c is BaseButton:
					continue
				if not (c is Label) and not (c is TextureRect) and c.mouse_filter == Control.MOUSE_FILTER_STOP:
					ok = false
			stack.append(child)
	return ok


func _hit_label(control: Control) -> String:
	var hit: Control = _hit_test(control.get_tree().root, control.get_global_rect().get_center())
	if hit == null:
		return "<none>"
	return str(hit.get_path())


func _check_tappable(control: Control, name: String) -> void:
	if control == null:
		check(false, "%s exists" % name)
		return
	var rect: Rect2 = control.get_global_rect()
	check(control.is_visible_in_tree(), "%s is visible" % name)
	check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s has non-zero rect %s" % [name, str(rect)])
	check(_hit_test(root, rect.get_center()) == control, "%s receives the touch at its center (hit=%s)" % [name, _hit_label(control)])
	check(control.mouse_filter == Control.MOUSE_FILTER_STOP, "%s has mouse_filter STOP" % name)
	check(rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= VIEWPORT_SIZE.x + 0.5 and rect.end.y <= VIEWPORT_SIZE.y + 0.5, "%s fits inside the 720x1280 viewport (%s)" % [name, str(rect)])


## 헤어 재칠(HairTint) 결과의 하이라이트 · 기본 밝기 영역 평균 색과 최소 채널, 검은 픽셀 수를 뽑는다.
func _hair_recolor_stats(sprite_name: String, color_id: String) -> Dictionary:
	var source_tex: Texture2D = load("res://assets/sprites/%s.png" % sprite_name)
	if source_tex == null:
		return {}
	var recolored_tex: Texture2D = HairTint.texture_for(source_tex, sprite_name, color_id)
	if recolored_tex == null:
		return {}
	var src: Image = source_tex.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var img: Image = recolored_tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var hl_sum := Vector3.ZERO
	var hl_n: int = 0
	var base_sum := Vector3.ZERO
	var base_n: int = 0
	var min_ch: float = 1.0
	var black_px: int = 0
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var sp: Color = src.get_pixel(x, y)
			if sp.a <= 0.0:
				continue
			var c: Color = img.get_pixel(x, y)
			min_ch = minf(min_ch, minf(c.r, minf(c.g, c.b)))
			if maxf(c.r, maxf(c.g, c.b)) < 0.15:
				black_px += 1
			var lum: float = sp.get_luminance() * 255.0
			if lum >= 230.0:
				hl_sum += Vector3(c.r, c.g, c.b)
				hl_n += 1
			elif lum >= 165.0 and lum <= 195.0:
				base_sum += Vector3(c.r, c.g, c.b)
				base_n += 1
	return {
		"size": recolored_tex.get_size(),
		"highlight": hl_sum / float(maxi(hl_n, 1)),
		"base": base_sum / float(maxi(base_n, 1)),
		"highlight_n": hl_n,
		"base_n": base_n,
		"min_channel": min_ch,
		"black_px": black_px,
	}


func _luma3(v: Vector3) -> float:
	return v.x * 0.3 + v.y * 0.6 + v.z * 0.1


func _bag_grid_texts(grid: GridContainer) -> String:
	var parts: Array = []
	for child in grid.get_children():
		if child is Button and str(child.name).begins_with("BagItemButton_"):
			var uid: int = int(child.get_meta("uid", 0))
			var name_label: Label = child.find_child("BagItemName_%d" % uid, true, false)
			if name_label != null:
				parts.append(name_label.text)
	return "\n".join(parts)


func _unique_count(values: Array) -> int:
	var seen: Dictionary = {}
	for v in values:
		seen[v] = true
	return seen.size()


## 텍스처를 비교 가능한 RGBA8 Image 로 꺼낸다(압축 텍스처는 해제).
func _texture_rgba(tex: Texture2D) -> Image:
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## 플레이어를 대상 액터 옆의 걸을 수 있는 칸으로 옮긴다.
func _place_player_near_actor(town: Node, actor: Node) -> void:
	var player = town.player_actor()
	var offsets := [Vector2(0.0, 96.0), Vector2(0.0, -96.0), Vector2(-96.0, 0.0), Vector2(96.0, 0.0), Vector2(0.0, 0.0)]
	var chosen: Vector2 = actor.position
	for offset in offsets:
		var spot: Vector2 = actor.position + offset
		if town.is_walkable(spot):
			chosen = spot
			break
	player.position = chosen


func _actor_screen_pos(actor: Node) -> Vector2:
	var hit_offset: Vector2 = actor.hit_center() - actor.global_position
	return actor.get_global_transform_with_canvas() * hit_offset


## 실제 접속자(프레즌스 원격 플레이어)들을 흔들리지 않게 서버 좌표에 고정한다(자동 타겟팅 테스트 결정성).
func _freeze_partners(town: Node) -> void:
	var others: Dictionary = town.other_players()
	for account_id in others:
		var actor = others[account_id]
		var data: Dictionary = town._online_player_data.get(account_id, {})
		if data.has("target_pos"):
			actor.position = data["target_pos"]
		actor.set_walking(false)
		actor.clear_speech()


## 프레즌스(_apply_online_players)로 주입할 실제 접속자 4명 — 서로 다른 직업/성별/헤어/레벨/PK 상태.
func _online_player_payloads() -> Array:
	return [
		{
			"account_id": "acc_minsu", "name": "온라인민수", "class": "warrior", "gender": "male",
			"hair_style": "short_cut", "hair_color": "brown", "level": 7, "pk_status": "normal",
			"x": 937.5, "y": 1750.0, "gold": 12400, "greeting": "거래 환영합니다.",
			"stats": {"str": 15, "vit": 12, "int": 7, "dex": 10, "mp": 7, "luk": 9},
			"items": [{"id": "steel_sword", "count": 1}, {"id": "potion_hp", "count": 3}],
		},
		{
			"account_id": "acc_harin", "name": "온라인하린", "class": "ranger", "gender": "female",
			"hair_style": "ponytail", "hair_color": "black", "level": 5, "pk_status": "normal",
			"x": 2046.875, "y": 2203.125,
		},
		{
			"account_id": "acc_doni", "name": "온라인도니", "class": "mage", "gender": "female",
			"hair_style": "wave", "hair_color": "white", "level": 6, "pk_status": "red",
			"x": 2078.125, "y": 937.5,
		},
		{
			"account_id": "acc_youngsu", "name": "온라인영수", "class": "warrior", "gender": "male",
			"hair_style": "buzz", "hair_color": "black", "level": 2, "pk_status": "brown",
			"x": 1006.25, "y": 2237.5,
		},
	]


## 프레즌스가 한 번도 오지 않은 기본 마을 상태를 확인할 때 쓰는 이름들.
const FAKE_AI_NAMES := ["검성민수", "궁수하린", "법사도니", "초보영수"]


## 플레이어를 대상 액터 옆의 걸을 수 있는 칸으로 옮겨 화면 중앙 근처에 오게 한 뒤,
## 실제 화면 좌표를 터치해 액터를 선택한다. 첫 터치가 선택만 했으면 한 번 더 터치해 상호작용한다.
func _tap_actor(town: Node, actor: Node) -> void:
	_place_player_near_actor(town, actor)
	await _wait(3)
	await _tap(_actor_screen_pos(actor))
	if town.active_overlay() == null:
		await _tap(_actor_screen_pos(actor))


func _run() -> void:
	await _wait(2)
	root.size = VIEWPORT_SIZE
	await _wait(2)
	check(root.get_visible_rect().size == Vector2(VIEWPORT_SIZE), "Viewport is 720x1280 (got %s)" % str(root.get_visible_rect().size))

	var gs: Node = root.get_node("GameSession")
	gs.reset_session(gs.MODE_GUEST)
	var starter_stats := {"str": 12, "vit": 12, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", starter_stats), "GameSession character created in slot 0")
	check(gs.active_slot == -1, "No active character before entering game")

	# =====================================================================
	# 1) Main 화면 → [게임 입장 ▶] → Town.tscn 전환
	# =====================================================================
	var main: Control = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(3)

	var enter_button: Button = main.get_node("%EnterGameButton")
	check(enter_button != null, "Main has EnterGameButton (게임 입장)")
	check(enter_button.text.contains("게임 입장"), "EnterGameButton text mentions 게임 입장")
	check(enter_button.disabled, "EnterGameButton disabled before selecting a filled slot")
	await _tap_control(main.get_node("%Slot1Button"))
	check(not enter_button.disabled, "Selecting a filled slot enables EnterGameButton")
	_check_tappable(enter_button, "EnterGameButton")
	await _tap_control(enter_button)
	await _wait(5)

	var town: Node = current_scene
	check(town != null and town.name == "Town", "Tapping 게임 입장 transitions to Town.tscn (current=%s)" % (str(town.name) if town != null else "<null>"))
	if town == null or town.name != "Town":
		_finish()
		return
	check(gs.active_slot == 0 and gs.has_active_character(), "GameSession now holds active slot 0 character")
	var active: Dictionary = gs.active_character()
	check(active.get("name", "") == "원규", "Active character nickname is 원규")
	check(int(active.get("gold", 0)) == 5000, "Starter gold granted (5000 G)")
	check((active.get("inventory", []) as Array).size() == 5, "Starter bag items granted (5 stacks — includes the class level-1 skillbook)")
	var equipment: Dictionary = active.get("equipment", {})
	check(equipment.get("weapon") != null and str(equipment["weapon"].get("id", "")) == "starter_sword", "Starter weapon 초보자의 검 equipped")
	check(equipment.get("armor") != null and equipment.get("boots") != null, "Starter armor (armor/boots) equipped")

	# =====================================================================
	# 2) 마을 배경 · Camera2D · 플레이어 SD 스프라이트 레이어
	# =====================================================================
	var map_sprite: Sprite2D = town.get_node_or_null("MapSprite")
	check(map_sprite != null and map_sprite.texture != null, "MapSprite with town plaza texture exists")
	if map_sprite != null and map_sprite.texture != null:
		check(map_sprite.texture.get_size() == Vector2(1600.0, 1600.0), "Town plaza map PNG is 1600x1600 (got %s)" % str(map_sprite.texture.get_size()))
		check(map_sprite.scale == Vector2(2.0, 2.0) and map_sprite.texture.get_size() * map_sprite.scale == Vector2(3200.0, 3200.0), "Town map is drawn 2x NEAREST for a 3200x3200 world (scale %s)" % str(map_sprite.scale))
	check(map_sprite != null and map_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "MapSprite uses TEXTURE_FILTER_NEAREST")
	check(ResourceLoader.exists("res://assets/maps/town_plaza.png"), "town_plaza.png asset exists")

	var camera: Camera2D = town.get_node_or_null("Camera2D")
	check(camera != null, "Camera2D exists")
	if camera != null:
		check(camera.limit_left == 0 and camera.limit_top == 0 and camera.limit_right == 3200 and camera.limit_bottom == 3200, "Camera2D clamped to map bounds (0,0)-(3200,3200)")
		check(camera.enabled, "Camera2D enabled")

	var player = town.player_actor()
	check(player != null and player.is_player, "Player actor is set up")
	check(player.base_sprite_name() == "base_male_underwear", "Player layers base_male_underwear (got %s)" % player.base_sprite_name())
	check(player.hair_sprite_name() == "hair_m_shortcut", "Player layers hair_m_shortcut overlay (got %s)" % player.hair_sprite_name())
	var brown: Color = gs.hair_color_value("brown")
	var expected_tint := Color(minf(brown.r * 1.30, 1.0), minf(brown.g * 1.30, 1.0), minf(brown.b * 1.30, 1.0), 1.0)
	check(player.hair_modulate().is_equal_approx(expected_tint), "Player hair overlay keeps legacy tint helper (%s)" % str(player.hair_modulate()))
	var player_hair_tex: Texture2D = player.hair_texture()
	check(player_hair_tex != null and player_hair_tex.get_size() == Vector2(128.0, 128.0), "Player brown hair overlay is a recolored 128x128 texture")
	check(player_hair_tex == HairTint.texture_for(load("res://assets/sprites/hair_m_shortcut.png"), "hair_m_shortcut", "brown"), "TownActor hair_texture() uses the HairTint brown palette texture")
	check(player.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Player actor uses TEXTURE_FILTER_NEAREST")
	check(player.nameplate_text() == "원규", "Player nameplate shows nickname 원규")
	check(player.roleplate_text() == "[워리어]", "Player roleplate shows [워리어]")
	check(town.is_walkable(player.position), "Player spawns on a walkable tile (%s)" % str(player.position))
	for sprite_name in ["base_male_underwear", "base_female_underwear", "base_warrior_male", "hair_m_shortcut", "base_ranger_female", "hair_f_ponytail", "base_mage_female", "hair_f_wave", "base_warrior_male", "hair_m_buzz"]:
		var path: String = "res://assets/sprites/%s.png" % sprite_name
		check(ResourceLoader.exists(path) and load(path) is Texture2D, "SD sprite texture loads: %s" % sprite_name)
	var player_base_tex = load("res://assets/sprites/base_male_underwear.png")
	check(player_base_tex != null and player_base_tex.get_size() == Vector2(128.0, 128.0), "Player base sprite is 128x128")

	# --- 헤어 팔레트 재칠 — 갈색/흰색 머리에 검은 머리 광택이 섞이지 않는다 ---
	for hair_sprite in ["hair_m_shortcut", "hair_m_buzz", "hair_m_perm", "hair_m_part", "hair_f_bob", "hair_f_long", "hair_f_ponytail", "hair_f_wave"]:
		for color_id in ["black", "brown", "white"]:
			var recolored: Texture2D = HairTint.texture_for(load("res://assets/sprites/%s.png" % hair_sprite), hair_sprite, color_id)
			check(recolored != null and recolored.get_size() == Vector2(128.0, 128.0), "HairTint builds 128x128 texture for %s / %s" % [hair_sprite, color_id])
	var black_stats: Dictionary = _hair_recolor_stats("hair_m_shortcut", "black")
	var brown_stats: Dictionary = _hair_recolor_stats("hair_m_shortcut", "brown")
	var brown_long_stats: Dictionary = _hair_recolor_stats("hair_f_long", "brown")
	var white_stats: Dictionary = _hair_recolor_stats("hair_f_long", "white")
	var white_short_stats: Dictionary = _hair_recolor_stats("hair_m_perm", "white")
	check(black_stats.get("highlight_n", 0) > 0 and black_stats.get("base_n", 0) > 0, "Black hair recolor sampled highlight and base pixels")
	# 검은색: 칠흑 기본 + 은은한 차가운 짙은 회색 하이라이트
	var blk_hl: Vector3 = black_stats.get("highlight", Vector3.ZERO)
	var blk_base: Vector3 = black_stats.get("base", Vector3.ZERO)
	check(blk_base.x < 0.30 and blk_base.z < 0.40, "Black hair base stays crisp dark (%s)" % str(blk_base))
	check(blk_hl.z > blk_hl.x and maxf(blk_hl.x, maxf(blk_hl.y, blk_hl.z)) < 0.60, "Black hair highlight is a subtle cool dark gray (%s)" % str(blk_hl))
	check(_luma3(blk_hl) > _luma3(blk_base) + 0.05, "Black hair highlight is slightly brighter than its base")
	# 갈색: 따뜻한 밤색 기본 + 캐러멜빛 밝은 하이라이트, 검은 픽셀 없음
	for bstats in [brown_stats, brown_long_stats]:
		var br_hl: Vector3 = bstats.get("highlight", Vector3.ZERO)
		var br_base: Vector3 = bstats.get("base", Vector3.ZERO)
		check(br_base.x > 0.55 and br_base.x > br_base.y and br_base.y > br_base.z and br_base.z < 0.30, "Brown hair base is warm chestnut (%s)" % str(br_base))
		check(br_hl.x > 0.85 and br_hl.y > 0.55 and br_hl.z < 0.55 and br_hl.x > br_hl.y and br_hl.y > br_hl.z, "Brown hair highlight is bright warm caramel, not dark (%s)" % str(br_hl))
		check(_luma3(br_hl) > _luma3(br_base) + 0.20, "Brown hair highlight is clearly brighter than the base")
		check(int(bstats.get("black_px", -1)) == 0 and float(bstats.get("min_channel", 0.0)) > 0.04, "Brown hair has no black-looking pixels (min channel %.2f)" % float(bstats.get("min_channel", 0.0)))
	# 흰색/회색: 깨끗한 은회색 기본 + 밝은 흰 하이라이트, 검은 픽셀 없음
	for wstats in [white_stats, white_short_stats]:
		var wh_hl: Vector3 = wstats.get("highlight", Vector3.ZERO)
		var wh_base: Vector3 = wstats.get("base", Vector3.ZERO)
		check(wh_hl.x > 0.95 and wh_hl.y > 0.95 and wh_hl.z > 0.95, "White hair highlight is bright white/silver (%s)" % str(wh_hl))
		check(wh_base.x > 0.75 and wh_base.y > 0.75 and wh_base.z > 0.75 and (wh_base.z - wh_base.x) < 0.15, "White hair base is clean silver-gray (%s)" % str(wh_base))
		check(_luma3(wh_hl) > _luma3(wh_base) + 0.03, "White hair highlight is brighter than its base")
		check(int(wstats.get("black_px", -1)) == 0 and float(wstats.get("min_channel", 0.0)) > 0.30, "White hair has no black-looking pixels (min channel %.2f)" % float(wstats.get("min_channel", 0.0)))
	# CharacterPreview 도 같은 재칠 텍스처를 쓴다
	var preview_script = load("res://scripts/CharacterPreview.gd")
	var preview_check = preview_script.new()
	preview_check.visible = false
	preview_check.gender = "male"
	preview_check.hair_style = "short_cut"
	preview_check.hair_color = "white"
	root.add_child(preview_check)
	check(preview_check.hair_texture() == HairTint.texture_for(load("res://assets/sprites/hair_m_shortcut.png"), "hair_m_shortcut", "white"), "CharacterPreview uses the HairTint white palette texture")
	preview_check.queue_free()
	await _wait(1)

	# =====================================================================
	# 3) HUD — 이름 · Lv.1 · HP/MP · 골드 · ← 캐릭터 선택 · 사이드 버튼
	# =====================================================================
	var player_name_label: Label = _find(town, "PlayerNameLabel")
	var class_name_label: Label = _find(town, "ClassNameLabel")
	var level_label: Label = _find(town, "LevelLabel")
	var hp_bar = _find(town, "HPBar")
	var hp_label: Label = _find(town, "HPLabel")
	var mp_bar = _find(town, "MPBar")
	var mp_label: Label = _find(town, "MPLabel")
	var gold_label: Label = _find(town, "GoldLabel")
	var menu_button: Button = _find(town, "MenuButton")
	var chat_edit: LineEdit = _find(town, "ChatEdit")
	var chat_send_button: Button = _find(town, "ChatSendButton")
	var chat_log: RichTextLabel = _find(town, "ChatLog")
	var joystick = _find(town, "Joystick")
	var hud_portrait = _find(town, "HudPortrait")

	check(player_name_label != null and player_name_label.text == "원규", "HUD badge shows nickname 원규")
	check(class_name_label != null and class_name_label.text == "[워리어]", "HUD badge shows [워리어]")
	check(level_label != null and level_label.text == "Lv.1", "HUD badge shows Lv.1")
	check(hp_bar != null and int(hp_bar.max_value) == 220 and int(hp_bar.value) == 220, "HUD HP bar shows 220/220 (VIT 12 → 100 + 120)")
	check(hp_label != null and hp_label.text == "220/220", "HUD HP label text 220/220")
	check(mp_bar != null and int(mp_bar.max_value) == 75 and int(mp_bar.value) == 75, "HUD MP bar shows 75/75 (MP 7 → 40 + 35)")
	check(mp_label != null and mp_label.text == "75/75", "HUD MP label text 75/75")
	check(gold_label != null and gold_label.text.contains("5,000"), "HUD gold counter shows 5,000 G")
	check(hud_portrait != null and hud_portrait.base_sprite_name() == "base_male_underwear" and hud_portrait.hair_sprite_name() == "hair_m_shortcut", "HUD portrait layers base_male_underwear + hair_m_shortcut")
	check(_find(town, "BackButton") == null, "Old BackButton is removed from the top HUD")
	check(_find(town, "BagButton") == null, "Old BagButton is removed from the top HUD")
	check(_find(town, "StatsButton") == null, "Old StatsButton is removed from the top HUD")
	check(_find(town, "GuideButton") == null, "Old GuideButton is removed from the top HUD")
	check(_find(town, "MenuButtons") == null, "Old side MenuButtons column is removed")
	check(menu_button != null and menu_button.text.contains("메뉴"), "Single ☰ 메뉴 MenuButton exists on the top HUD")
	_check_tappable(menu_button, "MenuButton")
	var menu_rect: Rect2 = menu_button.get_global_rect()
	check(menu_rect.position.x > 360.0 and menu_rect.end.y <= 220.0, "MenuButton sits compactly on the top-right (%s)" % str(menu_rect))
	var badge_node: Control = _find(town, "CharacterBadge") as Control
	check(badge_node != null and not badge_node.get_global_rect().intersects(menu_rect), "MenuButton does not overlap the character status badge")
	check(badge_node != null and badge_node.get_global_rect().end.y <= 170.0, "Character status badge stays compact in the top bar (%s)" % (str(badge_node.get_global_rect()) if badge_node != null else "<null>"))
	check(joystick != null and joystick.mouse_filter == Control.MOUSE_FILTER_STOP, "Virtual joystick exists and takes touch input")
	var joy_rect: Rect2 = joystick.get_global_rect()
	check(joy_rect.position.x <= 1.0 and joy_rect.position.y >= 600.0 and joy_rect.end.x >= 350.0 and joy_rect.end.y <= 1110.0, "Joystick covers the left-bottom quadrant area (%s)" % str(joy_rect))
	_check_tappable(chat_send_button, "ChatSendButton")
	check(chat_edit != null and chat_edit.mouse_filter == Control.MOUSE_FILTER_STOP, "Chat input exists and takes touch input")
	check(chat_log != null and chat_log.text.contains("마을 광장"), "Chat log starts with system welcome lines")

	# =====================================================================
	# 4) NPC 4명 · 다른 모험가 4명
	# =====================================================================
	var npcs: Array = town.npc_actors()
	check(npcs.size() == 4, "4 town NPCs spawned (got %d)" % npcs.size())
	var npc_titles: Array = []
	var npc_shop = null
	var npc_smith = null
	var npc_exchange = null
	var npc_portal = null
	for npc in npcs:
		npc_titles.append(npc.nameplate_text())
		check(npc.is_npc, "NPC %s flagged as npc" % npc.nameplate_text())
		match npc.npc_kind:
			"shop":
				npc_shop = npc
			"smith":
				npc_smith = npc
			"exchange":
				npc_exchange = npc
			"portal":
				npc_portal = npc
	check(npc_titles.has("잡화상인"), "NPC 잡화상인 placed")
	check(npc_titles.has("대장장이"), "NPC 대장장이 placed")
	check(npc_titles.has("거래소 관리인"), "NPC 거래소 관리인 placed")
	check(npc_titles.has("사냥터 포탈"), "NPC 사냥터 포탈 placed")
	check(npc_portal != null and npc_portal.is_portal and npc_portal.roleplate_text() == "[사냥터]", "사냥터 포탈 marked as portal with [사냥터] tag")
	check(npc_shop != null and npc_shop.base_sprite_name() == "base_novice_male", "잡화상인 uses novice male sprite")
	check(npc_smith != null and npc_smith.base_sprite_name() == "base_warrior_male" and npc_smith.hair_sprite_name() == "hair_m_perm", "대장장이 uses warrior male + hair_m_perm")
	check(npc_exchange != null and npc_exchange.base_sprite_name() == "base_mage_female" and npc_exchange.hair_sprite_name() == "hair_f_bob", "거래소 관리인 uses mage female + hair_f_bob")
	for npc in [npc_shop, npc_smith, npc_exchange]:
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % npc.base_sprite_name()), "NPC base sprite exists: %s" % npc.base_sprite_name())
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % npc.hair_sprite_name()), "NPC hair sprite exists: %s" % npc.hair_sprite_name())

	var partners: Dictionary = town.other_players()
	# 가짜 AI 모험가는 기본으로 0명 — 게스트(프레즌스 없음) 상태에서는 NPC 4명만 있다.
	check(partners.size() == 0, "0 fake AI adventurers spawn in Town by default (got %d)" % partners.size())
	check(town.all_town_actors().size() == 4, "Town has only the 4 real NPCs before any real player connects (got %d)" % town.all_town_actors().size())
	var town_script_consts: Dictionary = town.get_script().get_script_constant_map()
	var gs_script_consts: Dictionary = gs.get_script().get_script_constant_map()
	check(not town_script_consts.has("PARTNER_DEFS") and not gs_script_consts.has("SIM_PLAYERS"), "Fake AI adventurer tables (PARTNER_DEFS · SIM_PLAYERS) are removed")
	for old_name in FAKE_AI_NAMES:
		var old_found: bool = false
		for town_actor in town.all_town_actors():
			if town_actor.actor_name == old_name:
				old_found = true
		check(not old_found, "Fake AI adventurer %s no longer exists in Town" % old_name)
	check(gs.partner_state("검성민수").is_empty(), "No trade partner profile exists for the removed fake adventurer")

	# 다른 맵에서 온 프레즌스는 무시하고, Town 맵 프레즌스로 온 실제 접속자만 표시한다.
	town._on_online_players_fetched("hunt_1", [{
		"account_id": "acc_other_map", "name": "다른맵유저", "class": "warrior", "gender": "male",
		"hair_style": "short_cut", "hair_color": "black", "level": 3, "pk_status": "normal", "x": 1600.0, "y": 2156.0,
	}])
	check(town.other_players().size() == 0, "Presence fetched for another map_id is ignored in Town")
	town._apply_online_players(_online_player_payloads())
	partners = town.other_players()
	check(partners.size() == 4, "4 real online players injected via _apply_online_players appear in Town (got %d)" % partners.size())
	var combos: Dictionary = {}
	for account_id in partners:
		var actor = partners[account_id]
		var data: Dictionary = town._online_player_data[account_id]
		combos["%s|%s|%s" % [actor.class_id, actor.gender, actor.hair_style]] = true
		check(actor.is_online_player and not actor.is_npc and not actor.is_player, "%s is flagged as an online player (not NPC/player)" % actor.nameplate_text())
		check(actor.base_sprite_name() != "", "%s has a base sprite" % actor.nameplate_text())
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % actor.base_sprite_name()), "%s base sprite exists (%s)" % [actor.nameplate_text(), actor.base_sprite_name()])
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % actor.hair_sprite_name()), "%s hair sprite exists (%s)" % [actor.nameplate_text(), actor.hair_sprite_name()])
		check(town.is_walkable(actor.position), "%s stands on walkable plaza tile" % actor.nameplate_text())
		check(actor.nameplate_text() == str(data["name"]), "%s nameplate shows the real nickname" % actor.nameplate_text())
		check(actor.roleplate_text().begins_with("[") and actor.roleplate_text().ends_with("]"), "%s roleplate shows [직업]" % actor.nameplate_text())
		check(actor.online_level == int(data["level"]) and actor.remote_account_id == str(data["account_id"]), "%s keeps its real level %d and account id" % [actor.nameplate_text(), int(data["level"])])
	check(combos.size() == 4, "Real online players use 4 distinct class/gender/hair combinations")
	check(partners["acc_minsu"].base_sprite_name() == "base_male_underwear" and partners["acc_minsu"].hair_sprite_name() == "hair_m_shortcut", "온라인민수 = male underwear base + hair_m_shortcut")
	check(partners["acc_harin"].base_sprite_name() == "base_female_underwear" and partners["acc_harin"].hair_sprite_name() == "hair_f_ponytail", "온라인하린 = female underwear base + hair_f_ponytail")
	check(partners["acc_doni"].base_sprite_name() == "base_female_underwear" and partners["acc_doni"].hair_sprite_name() == "hair_f_wave", "온라인도니 = female underwear base + hair_f_wave")
	check(partners["acc_youngsu"].base_sprite_name() == "base_male_underwear" and partners["acc_youngsu"].hair_sprite_name() == "hair_m_buzz", "온라인영수 = male underwear base + hair_m_buzz")
	# 닉네임 색 — 실제 접속자의 PK 상태(빨강/갈색)를 그대로 반영한다.
	check(partners["acc_minsu"].nameplate_title_color() == Color(1.0, 1.0, 1.0, 1.0), "Normal online player nameplate in Town is white")
	check(partners["acc_doni"].pk_status == "red" and partners["acc_doni"].nameplate_title_color() == Color(1.0, 0.24, 0.24, 1.0), "Red-status online player nameplate is bright red")
	check(partners["acc_youngsu"].pk_status == "brown" and partners["acc_youngsu"].nameplate_title_color() == Color(0.65, 0.42, 0.22, 1.0), "Brown-status online player nameplate is brown")
	# 실제 접속자 프로필이 1:1 거래 · 정보 보기 상대로 등록된다.
	var min_su_profile: Dictionary = gs.partner_state("온라인민수")
	check(not min_su_profile.is_empty() and str(min_su_profile.get("class", "")) == "warrior" and int(min_su_profile.get("level", 0)) == 7 and bool(min_su_profile.get("remote", false)), "Real online player is registered as a trade profile (온라인민수 warrior Lv.7)")
	check(int(min_su_profile.get("gold", 0)) == 12400 and gs.find_item_index(min_su_profile.get("inventory", []), int(min_su_profile.get("inventory", [])[0].get("uid", -1))) >= 0, "Registered profile keeps injected gold/items for trade tests")

	# =====================================================================
	# 5) 이동 · 충돌 경계 · 좌우 반전 · Camera2D 클램프
	# =====================================================================
	for i in range(700):
		town.step_player(Vector2(-1.0, -1.0), 0.05)
	check(town.is_walkable(player.position), "After long up-left walk the player is still on a walkable tile (%s)" % str(player.position))
	check(player.position.x >= 56.25 - 0.5 and player.position.y >= 734.375 - 0.5, "Player clamped at left/top edge of plaza (%s)" % str(player.position))
	check(player.facing_sign() == -1 and player.flip_h(), "Walking left flips the sprite (facing=%d)" % player.facing_sign())
	check(player.is_walking, "Player marked walking while moving")

	for i in range(1200):
		town.step_player(Vector2(1.0, 0.0), 0.05)
	check(player.position.x <= 3143.75 + 0.5, "Player clamped at right edge of plaza (x=%.1f)" % player.position.x)
	check(player.facing_sign() == 1 and not player.flip_h(), "Walking right flips the sprite back (facing=%d)" % player.facing_sign())
	town.step_player(Vector2.ZERO, 0.016)
	check(not player.is_walking, "Player stops walking when direction is zero")

	# 분수대 충돌 — 분수대 돌 수반 본체만 막고, 뒤쪽(위쪽) 바깥 타일 링은 지나갈 수 있다.
	player.position = Vector2(1600.0, 2080.0)
	for i in range(240):
		town.step_player(Vector2(0.0, -1.0), 0.05)
	# 새 분수대 충돌 박스(ref y 462..604) → 월드 y 1443.75..1887.5. 수반 아래 모서리(1887.5)에서 멈춘다.
	check(player.position.y >= 1887.5 - 0.5, "Fountain basin blocks the player from walking through (y=%.1f)" % player.position.y)
	check(player.position.y <= 1887.5 + 20.0, "Player stops right at the stone basin edge, not out on the shadow ring (y=%.1f)" % player.position.y)
	check(town.is_walkable(player.position), "Player rests on a walkable tile beside the fountain")
	# 분수대 바로 뒤(ref 512,448 → 월드 800,700)를 가로질러 걸을 수 있다 — 예전처럼 크게 돌아가지 않는다.
	var behind_fountain_y: float = 448.0 * 3.125
	check(town.is_walkable(Vector2(1600.0, behind_fountain_y)), "Tile right behind the fountain (ref 512,448) is walkable")
	player.position = Vector2(1200.0, behind_fountain_y)
	for i in range(35):
		town.step_player(Vector2(1.0, 0.0), 0.05)
	check(player.position.x >= 1200.0 + 420.0 * 0.05 * 35.0 - 1.5 and absf(player.position.y - behind_fountain_y) <= 0.5, "Player walks cleanly across behind the fountain without detour (pos=%s)" % str(player.position))
	# 돌 수반 한가운데(ref 512,535 → 월드 800,835.9)는 여전히 막혀 있다.
	check(not town.is_walkable(Vector2(512.0, 535.0) * 3.125), "Stone basin center (ref 512,535) is still blocked")
	# 예전에는 막혔던 수반 위쪽 물줄기·바깥 타일 링(ref 512,400)은 이제 통행 가능하다.
	check(town.is_walkable(Vector2(512.0, 400.0) * 3.125), "Upper fountain ring above the basin (ref 512,400) is walkable")
	# 위쪽 성문(지도 위쪽 경계)으로 계속 걸어도 광장 밖으로 나가지 못한다.
	player.position = Vector2(1600.0, 840.0)
	for i in range(160):
		town.step_player(Vector2(0.0, -1.0), 0.05)
	check(player.position.y >= 734.375 - 0.5, "North plaza edge stops the player before the town wall (y=%.1f)" % player.position.y)

	# Camera2D follow + clamp
	player.position = Vector2(200.0, 1520.0)
	await _wait(3)
	check(absf(camera.position.x - player.position.x) <= 1.0 and absf(camera.position.y - (player.position.y - 40.0)) <= 1.0, "Camera2D follows the player (%s)" % str(camera.position))
	check(not camera.position_smoothing_enabled, "Camera2D position smoothing is disabled (crisp instant follow)")
	check(camera.position == camera.position.round(), "Camera2D follows on whole pixels (%s)" % str(camera.position))
	var screen_center: Vector2 = camera.get_screen_center_position()
	check(screen_center.x >= 360.0 - 1.0, "Camera clamped at left map bound (center.x=%.1f)" % screen_center.x)
	player.position = Vector2(3000.0, 1400.0)
	await _wait(3)
	screen_center = camera.get_screen_center_position()
	check(screen_center.x <= 2840.0 + 1.0, "Camera clamped at right map bound (center.x=%.1f)" % screen_center.x)
	# 플레이어를 시작 위치로 복귀
	player.position = Vector2(1600.0, 2156.0)
	player.clear_speech()
	await _wait(3)

	# =====================================================================
	# 6) 가상 조이스틱 — 왼쪽 아래 사분면 터치 드래그로 이동
	# =====================================================================
	var start_y: float = player.position.y
	var touch_start := Vector2(120.0, 880.0)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.position = touch_start
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	check(joystick.active, "Touching the left-bottom quadrant activates the joystick")
	# 터치 지점 정확도 — 조이스틱 그래픽 중심(_origin)이 손가락이 닿은 화면 좌표에 그대로 있어야 한다.
	var joy_xform: Transform2D = joystick.get_global_transform()
	var origin_global: Vector2 = joy_xform * joystick._origin
	check(origin_global.distance_to(touch_start) <= 1.0, "Joystick graphic origin sits at the touch point, not above it (origin=%s touch=%s)" % [str(origin_global), str(touch_start)])
	check(joystick._origin.is_equal_approx(touch_start - joy_rect.position), "Joystick _origin is stored in control-local coordinates (%s)" % str(joystick._origin))
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(120.0, 810.0)
	drag.relative = Vector2(0.0, -70.0)
	Input.parse_input_event(drag)
	await _wait(3)
	check(joystick.direction.y < -0.3 and absf(joystick.direction.x) < 0.2, "Dragging up gives an upward joystick direction (%s)" % str(joystick.direction))
	var knob_global: Vector2 = joy_xform * joystick._knob
	var expected_knob_global: Vector2 = touch_start + Vector2(0.0, -VirtualJoystick.STICK_RADIUS)
	check(knob_global.distance_to(expected_knob_global) <= 1.0, "Joystick knob clamps toward the finger at STICK_RADIUS (%s vs %s)" % [str(knob_global), str(expected_knob_global)])
	var walked := false
	for i in range(240):
		await process_frame
		if player.position.y < start_y - 2.0:
			walked = true
			break
	check(walked, "Holding the joystick walks the player up (start_y=%.1f now=%.1f)" % [start_y, player.position.y])
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = Vector2(120.0, 810.0)
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(3)
	check(not joystick.active and joystick.direction == Vector2.ZERO, "Releasing the joystick stops movement")
	var stop_pos: Vector2 = player.position
	await _wait(4)
	check(player.position == stop_pos, "Player position is frozen the frame the joystick is released (no slide, %s -> %s)" % [str(stop_pos), str(player.position)])

	# =====================================================================
	# 6-b) 수동 조작감 — 즉시 정지 · 즉시 방향 전환 · 8방향 디지털 · 데드존
	# =====================================================================
	var open_spot := Vector2(1600.0, 2200.0)
	check(town.is_walkable(open_spot), "Open plaza test spot is walkable")
	# 1) 아날로그 세기와 무관하게 데드존 밖이면 누르는 순간 풀 스피드 (가속 램프 없음)
	player.position = open_spot
	town.step_player(Vector2(0.5, 0.0), 0.1)
	var dx_partial: float = player.position.x - open_spot.x
	player.position = open_spot
	town.step_player(Vector2(1.0, 0.0), 0.1)
	var dx_full: float = player.position.x - open_spot.x
	check(dx_partial == dx_full and dx_full >= 41.0 and dx_full <= 43.0, "Partial tilt and full tilt move the same full-speed distance on the first step (%s vs %s)" % [str(dx_partial), str(dx_full)])
	# 2) 입력 0 → 그 호출에서 바로 정지 (관성 · 감속 · 밀림 없음)
	var stopped_at: Vector2 = player.position
	town.step_player(Vector2.ZERO, 0.5)
	check(player.position == stopped_at and not player.is_walking, "Zero input stops immediately even with a long delta (no coasting, %s -> %s)" % [str(stopped_at), str(player.position)])
	# 3) 방향 전환은 다음 스텝에서 즉시 반대쪽으로 — 이전 방향 관성 없음
	player.position = open_spot
	town.step_player(Vector2(1.0, 0.0), 0.1)
	var after_right: Vector2 = player.position
	town.step_player(Vector2(-1.0, 0.0), 0.1)
	var reversal_dx: float = after_right.x - player.position.x
	check(reversal_dx >= 41.0 and reversal_dx <= 43.0, "Reversing direction moves left at full speed on the very next step (%s -> %s)" % [str(after_right), str(player.position)])
	check(player.facing_sign() == -1, "Facing flips immediately on reversal")
	# 4) 데드존 안 입력은 무시, 비스듬한 입력은 45° 대각선으로 스냅
	player.position = open_spot
	town.step_player(Vector2(0.25, 0.0), 0.1)
	check(player.position == open_spot and not player.is_walking, "Input inside the dead zone (0.25) does not move the player")
	town.step_player(Vector2(0.8, 0.6), 0.1)
	var diag_delta: Vector2 = player.position - open_spot
	check(diag_delta.x > 0.0 and diag_delta.y > 0.0 and absf(absf(diag_delta.x) - absf(diag_delta.y)) <= 1.0, "Off-angle input snaps to a 45-degree diagonal (%s)" % str(diag_delta))
	# 5) 조이스틱: 손떨림 데드존 · 8방향 스냅 · 둘째 손가락 무시 · 영역 밖 해제 · reset
	var touch_again := Vector2(140.0, 900.0)
	down = InputEventScreenTouch.new()
	down.index = 0
	down.position = touch_again
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	drag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = touch_again + Vector2(10.0, 0.0)
	drag.relative = Vector2(10.0, 0.0)
	Input.parse_input_event(drag)
	await _wait(2)
	check(joystick.direction == Vector2.ZERO, "Tiny thumb jitter inside the dead zone outputs zero (%s)" % str(joystick.direction))
	drag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = touch_again + Vector2(45.0, 0.0)
	drag.relative = Vector2(35.0, 0.0)
	Input.parse_input_event(drag)
	await _wait(2)
	check(joystick.direction == Vector2(1.0, 0.0), "Stick pushed right snaps to exact full-speed (1,0) (%s)" % str(joystick.direction))
	drag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = touch_again + Vector2(56.0, -56.0)
	drag.relative = Vector2(11.0, -56.0)
	Input.parse_input_event(drag)
	await _wait(2)
	var diag_unit := Vector2(1.0, -1.0).normalized()
	check(joystick.direction == diag_unit, "Diagonal drag snaps to the normalized 45-degree diagonal (%s)" % str(joystick.direction))
	var drag2 := InputEventScreenDrag.new()
	drag2.index = 1
	drag2.position = touch_again + Vector2(-56.0, 0.0)
	drag2.relative = Vector2(-112.0, 56.0)
	Input.parse_input_event(drag2)
	await _wait(2)
	check(joystick.direction == diag_unit, "A second finger's drag does not steer the stick (%s)" % str(joystick.direction))
	var release_out := InputEventScreenTouch.new()
	release_out.index = 0
	release_out.position = Vector2(600.0, 400.0)
	release_out.pressed = false
	Input.parse_input_event(release_out)
	await _wait(2)
	check(not joystick.active and joystick.direction == Vector2.ZERO, "Releasing the touch outside the stick area still stops input (%s, active=%s)" % [str(joystick.direction), str(joystick.active)])
	joystick.active = true
	joystick.set_direction(Vector2(1.0, 0.0))
	joystick.reset()
	check(not joystick.active and joystick.direction == Vector2.ZERO, "reset() clears active state and direction")

	# 6-c) VirtualJoystick._gui_input 단위 검증 — _gui_input 의 좌표는 이미 로컬 좌표다.
	#      터치 (x, y) 를 넣으면 _origin 이 정확히 (x, y) 여야 하고, make_input_local 을 또 태우면 안 된다.
	var js := VirtualJoystick.new()
	js.position = Vector2(0.0, 640.0)
	js.size = Vector2(360.0, 458.0)
	root.add_child(js)
	await _wait(1)
	var local_touch := InputEventScreenTouch.new()
	local_touch.index = 0
	local_touch.position = Vector2(137.0, 211.0)
	local_touch.pressed = true
	js._gui_input(local_touch)
	check(js.active and js._origin == Vector2(137.0, 211.0), "VirtualJoystick._gui_input places _origin at the local touch (x, y) (%s)" % str(js._origin))
	check(not js._origin.is_equal_approx(Vector2(137.0, 211.0 - 640.0)), "VirtualJoystick._gui_input does not shift the origin upward by global_position.y")
	var local_drag := InputEventScreenDrag.new()
	local_drag.index = 0
	local_drag.position = Vector2(137.0, 150.0)
	local_drag.relative = Vector2(0.0, -61.0)
	js._gui_input(local_drag)
	check(js.direction == Vector2(0.0, -1.0), "VirtualJoystick._gui_input drag steers toward the local finger position (%s)" % str(js.direction))
	check(js._knob == Vector2(137.0, 150.0), "VirtualJoystick._gui_input knob follows the local drag position (%s)" % str(js._knob))
	var local_up := InputEventScreenTouch.new()
	local_up.index = 0
	local_up.position = Vector2(137.0, 150.0)
	local_up.pressed = false
	js._gui_input(local_up)
	check(not js.active and js.direction == Vector2.ZERO, "VirtualJoystick._gui_input release ends the touch")
	js.queue_free()
	await _wait(2)
	# 플레이어를 시작 위치로 복귀
	player.position = Vector2(1600.0, 2156.0)
	await _wait(2)

	# =====================================================================
	# 6-d) 걷기 모션 — 4프레임 다리 보폭 · 홉 · 기울기 · 그림자 · 발밑 먼지
	# =====================================================================
	var walk_spot := Vector2(1600.0, 2200.0)
	check(town.is_walkable(walk_spot), "Walk-motion test spot is walkable")
	player.set_walking(false)
	player.position = walk_spot
	check(player.walk_phase == 0 and player.walk_visual_offset() == Vector2.ZERO and player.walk_tilt_degrees() == 0.0 and player.walk_shadow_scale_x() == 1.0, "Idle actor has zero walk offset, zero tilt and full shadow")
	check(player.current_base_texture() == player.idle_base_texture(), "Idle actor draws the clean base sprite")

	# 걷기 시작 → 즉시 0프레임 접지 자세 + 첫 먼지 퍼프
	town.step_player(Vector2(1.0, 0.0), 0.05)
	check(player.is_walking and player.walk_phase == 0, "Starting to walk begins on phase 0 (phase=%d)" % player.walk_phase)
	check(player.walk_visual_offset() != Vector2.ZERO, "Walking phase 0 has a non-zero visual step offset (%s)" % str(player.walk_visual_offset()))
	check(player.dust_puff_count() > 0, "Starting to walk kicks up pixel dust puffs at the feet (%d)" % player.dust_puff_count())

	var seen_phases: Array = [player.walk_phase]
	var seen_offsets: Array = []
	var seen_tilts: Array = []
	var seen_shadows: Array = []
	var zero_offset_phase: bool = false
	for i in range(12):
		player.position = walk_spot
		town.step_player(Vector2(1.0, 0.0), 0.04)
		if not seen_phases.has(player.walk_phase):
			seen_phases.append(player.walk_phase)
		var walk_off: Vector2 = player.walk_visual_offset()
		if walk_off == Vector2.ZERO:
			zero_offset_phase = true
		if not seen_offsets.has(walk_off):
			seen_offsets.append(walk_off)
		var walk_tilt: float = player.walk_tilt_degrees()
		if not seen_tilts.has(walk_tilt):
			seen_tilts.append(walk_tilt)
		var walk_shadow: float = player.walk_shadow_scale_x()
		if not seen_shadows.has(walk_shadow):
			seen_shadows.append(walk_shadow)
	check(seen_phases.size() == 4 and seen_phases.has(0) and seen_phases.has(1) and seen_phases.has(2) and seen_phases.has(3), "Walk cycle advances through all 4 phases (%s)" % str(seen_phases))
	check(not zero_offset_phase, "Every walk phase has a non-zero visual step offset (seen=%s)" % str(seen_offsets))
	check(seen_offsets.size() >= 3, "Walk phases shift the body to distinct step offsets (%s)" % str(seen_offsets))
	check(seen_tilts.size() == 3 and seen_tilts.has(-2.5) and seen_tilts.has(0.0) and seen_tilts.has(2.5), "Walk cycle sways the body ±2.5° (%s)" % str(seen_tilts))
	check(seen_shadows.size() == 2 and seen_shadows.has(1.0) and seen_shadows.has(0.84), "Ground shadow shrinks and widens in sync with the hop (%s)" % str(seen_shadows))

	# 파생 보폭 프레임 — 머리·몸통·무기 픽셀은 그대로, 다리 픽셀만 보폭 이동
	check(player.has_walk_frames(), "Player base sprite generates 4 derived walk stride frames")
	var leg_band: Dictionary = player.walk_leg_band()
	check(leg_band.has("top") and leg_band.has("bottom") and int(leg_band["top"]) >= 100 and int(leg_band["bottom"]) <= 119, "Leg band detected in the lower body (%s)" % str(leg_band))
	var base_img: Image = _texture_rgba(player.idle_base_texture())
	var frame0_img: Image = _texture_rgba(player.walk_frame_texture(0))
	var frame2_img: Image = _texture_rgba(player.walk_frame_texture(2))
	var leg_top_y: int = int(leg_band.get("top", 100))
	var changed_upper: int = 0
	var changed_legs: int = 0
	for y in range(base_img.get_height()):
		for x in range(base_img.get_width()):
			if not base_img.get_pixel(x, y).is_equal_approx(frame0_img.get_pixel(x, y)):
				if y < leg_top_y:
					changed_upper += 1
				else:
					changed_legs += 1
	check(changed_upper == 0, "Walk frame keeps head/torso/weapon pixels identical so hair never detaches (%d px changed above the legs)" % changed_upper)
	check(changed_legs >= 40, "Walk frame re-poses the legs with a pixel stride (%d leg px changed)" % changed_legs)
	check(frame0_img.get_data() != frame2_img.get_data(), "Opposite step frames (phase 0 vs 2) are different stride poses")
	check(player.walk_frame_texture(1).get_image().get_size() == Vector2i(128, 128), "Walk frames stay 128x128 pixel art")
	check(player.walk_phase == 0 and player.current_base_texture() == player.walk_frame_texture(0), "Walking player draws the current stride frame instead of the standing frame")

	var puffs: Array = player.dust_puff_positions()
	var puffs_near_feet: bool = puffs.size() > 0
	for puff_pos in puffs:
		if absf(puff_pos.x) > 40.0 or puff_pos.y > 0.0 or puff_pos.y < -40.0:
			puffs_near_feet = false
	check(puffs_near_feet, "Dust puffs spawn around the character's feet (%s)" % str(puffs))

	# 정지 → 즉시 대기 자세로 스냅 복귀 (walk_phase 0 · 오프셋 0)
	town.step_player(Vector2.ZERO, 0.016)
	check(not player.is_walking and player.walk_phase == 0, "Stopping resets walk_phase to 0 (phase=%d)" % player.walk_phase)
	check(player.walk_visual_offset() == Vector2.ZERO and player.walk_tilt_degrees() == 0.0 and player.walk_shadow_scale_x() == 1.0 and player.walk_shadow_alpha() > 0.31, "Stopping zeroes step offset, tilt and restores the full shadow")
	check(player.current_base_texture() == player.idle_base_texture(), "Stopping snaps back to the clean idle standing frame")
	player._update_dust(1.0)
	check(player.dust_puff_count() == 0, "Dust puffs fade out quickly after the player stops (%d left)" % player.dust_puff_count())
	# 다시 걷기 시작하면 0프레임부터 새로 시작
	player.position = walk_spot
	town.step_player(Vector2(1.0, 0.0), 0.02)
	check(player.walk_phase == 0 and player.walk_visual_offset() != Vector2.ZERO, "Walking again restarts the cycle from phase 0")
	town.step_player(Vector2.ZERO, 0.016)

	# 다른 모험가(실제 접속자)도 서버 좌표로 부드럽게 보간 이동하며 같은 걷기 모션을 쓴다.
	var walker = partners["acc_minsu"]
	var walker_home: Vector2 = town._online_player_data["acc_minsu"]["target_pos"]
	walker.position = walker_home
	walker.set_walking(false)
	check(walker.walk_phase == 0 and walker.walk_visual_offset() == Vector2.ZERO, "Idle online player stands in the clean idle pose")
	var move_target: Vector2 = town._find_walkable_near(walker_home + Vector2(240.0, 0.0))
	check(move_target != walker_home, "Online player gets a new walkable synced position for the interpolation check (%s → %s)" % [str(walker_home), str(move_target)])
	var moved_payloads: Array = _online_player_payloads()
	moved_payloads[0]["x"] = move_target.x
	moved_payloads[0]["y"] = move_target.y
	town._apply_online_players(moved_payloads)
	var online_phases: Array = []
	for i in range(9):
		town._update_other_players(0.04)
		if not online_phases.has(walker.walk_phase):
			online_phases.append(walker.walk_phase)
	check(walker.is_walking, "Online player is marked walking while interpolating toward the synced position")
	check(walker.position != move_target and walker.position.distance_to(walker_home) < walker_home.distance_to(move_target), "Online player moves gradually toward the synced position (interpolated, not teleported) (%s)" % str(walker.position))
	check(online_phases.has(0) and online_phases.has(1) and online_phases.has(2) and online_phases.has(3), "Online player cycles through all walk frames while moving (%s)" % str(online_phases))
	check(walker.current_base_texture() == walker.walk_frame_texture(walker.walk_phase), "Online player draws its walk frame while moving")
	for i in range(30):
		town._update_other_players(0.1)
	town._update_other_players(0.1)
	check(walker.position.distance_to(move_target) <= 1.5, "Online player converges on the synced position (%s vs %s)" % [str(walker.position), str(move_target)])
	check(not walker.is_walking and walker.walk_phase == 0 and walker.walk_visual_offset() == Vector2.ZERO and walker.walk_tilt_degrees() == 0.0, "Online player snaps back to idle when it arrives")
	# 원래 서버 좌표로 되돌리고 다음 테스트를 위해 고정한다.
	town._apply_online_players(_online_player_payloads())
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	await _wait(2)

	# =====================================================================
	# 6-e) 30% 축소(0.7×) · 고퀄리티 포탈 팔레트 · 직업별 공격 모션 상태
	# =====================================================================
	var actor_script = load("res://scripts/TownActor.gd")
	check(actor_script.ACTOR_SCALE == 0.7 and actor_script.MONSTER_SCALE_FACTOR == 0.7, "Characters and monsters are shrunk to 0.7x (30%% smaller)")
	check(player.hit_radius() == 52.0 and npc_portal.hit_radius() == 88.0, "Tap hit radii follow the 0.7x character / portal sizes (%s / %s)" % [str(player.hit_radius()), str(npc_portal.hit_radius())])
	var portal_pal: Dictionary = npc_portal._portal_palette()
	check(portal_pal.has("glow") and portal_pal.has("rune") and portal_pal.has("core"), "Portal exposes a rich rune/vortex color palette")
	check(npc_portal.nameplate_text() == "사냥터 포탈" and npc_portal.roleplate_text() == "[사냥터]", "Portal floating label still carries name and tag")
	# --- 워리어 검 휘두름 모션 ---
	player.position = Vector2(1600.0, 2156.0)
	player.play_attack_motion(Vector2.RIGHT, "melee")
	check(player.is_attack_motion_active() and player.attack_motion_style() == "melee", "워리어 play_attack_motion starts the melee sword-swing motion")
	check(player.attack_motion_progress() == 0.0 and player.attack_motion_remaining() > 0.0, "Attack motion starts at progress 0 with a running timer")
	player._process(0.1)
	check(player.is_attack_motion_active() and player.attack_motion_progress() > 0.2 and player.attack_motion_progress() < 0.5, "Melee attack motion advances over time (%.2f)" % player.attack_motion_progress())
	player._process(0.5)
	check(not player.is_attack_motion_active() and player.attack_motion_remaining() == 0.0 and player.attack_motion_style() == "", "Attack motion ends and clears itself when the timer runs out")
	# --- 궁수 활 겨눔/시위 모션 ---
	player.play_attack_motion(Vector2.LEFT, "bow")
	check(player.is_attack_motion_active() and player.attack_motion_style() == "bow" and player.facing_sign() == -1, "궁수 play_attack_motion faces the target and starts the bow draw motion")
	player._process(0.1)
	check(player.attack_motion_progress() > 0.2 and player.is_attack_motion_active(), "Bow motion advances (%.2f)" % player.attack_motion_progress())
	player._process(0.5)
	check(not player.is_attack_motion_active(), "Bow motion ends when the timer runs out")
	# --- 법사 지팡이 시전 모션 ---
	player.play_attack_motion(Vector2.UP, "magic")
	check(player.is_attack_motion_active() and player.attack_motion_style() == "magic", "법사 play_attack_motion starts the staff-cast motion")
	player._process(0.5)
	check(not player.is_attack_motion_active(), "Magic cast motion ends when the timer runs out")
	# 직업으로 기본 스타일이 자동 선택된다 (워리어 → melee)
	player.play_attack_motion(Vector2.RIGHT)
	check(player.attack_motion_style() == "melee", "play_attack_motion picks the style from class_id when omitted")
	player.cancel_attack_motion()
	check(not player.is_attack_motion_active(), "cancel_attack_motion resets the motion state")
	player.position = Vector2(1600.0, 2156.0)
	await _wait(2)

	# =====================================================================
	# 7) 하단 채팅 — [닉네임]: 메시지 로그 + 머리 위 말풍선
	# =====================================================================
	chat_edit.text = "안녕하세요!"
	await _tap_control(chat_send_button)
	check(chat_log.text.replace("[lb]", "[").replace("[rb]", "]").contains("[원규]: 안녕하세요!"), "Chat log shows [원규]: 안녕하세요!")
	check(chat_edit.text == "", "Chat input cleared after sending")
	check(player.has_bubble() and player.bubble_text() == "안녕하세요!", "Player speech bubble shows the chat message (%s)" % player.bubble_text())
	check(town.chat_history().has("[원규]: 안녕하세요!"), "Chat history recorded the message")
	await _tap_control(chat_edit)
	check(chat_edit.has_focus(), "Touching ChatEdit focuses the input")
	chat_edit.text = "두 번째 메시지"
	chat_edit.text_submitted.emit(chat_edit.text)
	await _wait(2)
	check(chat_log.text.replace("[lb]", "[").replace("[rb]", "]").contains("[원규]: 두 번째 메시지"), "Submitting the chat edit sends the message")
	check(player.bubble_text() == "두 번째 메시지", "Speech bubble updates to the latest message")
	chat_edit.release_focus()

	# =====================================================================
	# 8) 통합 메뉴 모달(☰ 메뉴) — 🎒 가방 탭 (〈아이모〉 스타일 9칸 장비 + 8×4 = 32칸 아이콘 가방 + 아이템 정보 패널)
	# =====================================================================
	await _tap_control(menu_button)
	var menu_modal: Control = _find(town, "MenuModal")
	var bag_tab: Control = _find(town, "BagTab")
	var stats_tab: Control = _find(town, "StatsTab")
	var codex_tab: Control = _find(town, "CodexTab")
	var settings_tab: Control = _find(town, "SettingsTab")
	var menu_close_button: Button = _find(town, "MenuCloseButton")
	check(menu_modal != null and menu_modal.visible, "Tapping ☰ 메뉴 opens the unified MenuModal")
	check(menu_close_button != null, "MenuModal has a ✕ close button")
	check(bag_tab != null and bag_tab.is_visible_in_tree(), "MenuModal opens on the 가방 tab")
	check(stats_tab != null and not stats_tab.is_visible_in_tree(), "Stats tab stays hidden until selected")
	check(codex_tab != null and not codex_tab.is_visible_in_tree(), "Codex tab stays hidden until selected")
	check(settings_tab != null and not settings_tab.is_visible_in_tree(), "Settings tab stays hidden until selected")
	check(town.menu_active_tab() == "bag", "Active menu tab defaults to bag")
	var equip_slots: Array = []
	for i in range(9):
		var slot_button: Button = _find(town, "EquipSlot%d" % i)
		check(slot_button != null and slot_button.is_visible_in_tree(), "Equipment slot %d exists" % i)
		equip_slots.append(slot_button)
	check(equip_slots[0].text.contains("무기") and equip_slots[0].text.contains("초보자의 검"), "Weapon slot shows equipped 초보자의 검 (%s)" % equip_slots[0].text)
	check(equip_slots[1].text.contains("방패") and equip_slots[1].text.contains("—"), "Warrior offhand slot shows 방패 (%s)" % equip_slots[1].text)
	check(equip_slots[3].text.contains("갑옷") and equip_slots[3].text.contains("수련생 상의"), "Armor slot shows equipped 수련생 상의")
	check(equip_slots[5].text.contains("신발") and equip_slots[5].text.contains("가죽 신발"), "Boots slot shows equipped 가죽 신발")
	check(equip_slots[8].text.contains("벨트") and equip_slots[8].text.contains("—"), "Belt slot sits in the center column and shows 벨트 (%s)" % equip_slots[8].text)
	check(equip_slots[2].text.contains("투구") and equip_slots[2].text.contains("—"), "Empty helmet slot shows 투구 and —")
	check(equip_slots[6].text.contains("반지") and equip_slots[7].text.contains("목걸이"), "Ring and necklace slots exist with 반지 / 목걸이 labels")
	# 장비 칸 아이콘
	var weapon_icon: TextureRect = equip_slots[0].get_node_or_null("EquipIcon_weapon") as TextureRect
	check(weapon_icon != null and weapon_icon.visible and weapon_icon.texture != null, "Weapon equip slot shows an item icon")
	check(weapon_icon != null and weapon_icon.texture == ItemIcon.texture_for("starter_sword", 30), "Weapon equip slot icon matches 초보자의 검 icon texture")
	var helmet_icon: TextureRect = equip_slots[2].get_node_or_null("EquipIcon_helmet") as TextureRect
	check(helmet_icon != null and not helmet_icon.visible, "Empty helmet slot hides its item icon")
	var bag_portrait = _find(town, "BagPortrait")
	check(bag_portrait != null and bag_portrait.base_sprite_name() == "base_male_underwear" and bag_portrait.hair_sprite_name() == "hair_m_shortcut", "Inventory modal center portrait layers the player's SD sprite")
	var bag_gold_label: Label = _find(town, "BagGoldLabel")
	check(bag_gold_label != null and bag_gold_label.text.contains("5,000"), "Inventory modal gold shows 5,000 G (%s)" % (bag_gold_label.text if bag_gold_label != null else "<null>"))
	var bag_count_label: Label = _find(town, "BagCountLabel")
	check(bag_count_label != null and bag_count_label.text == "가방 5/32", "Bag capacity label shows 가방 5/32 (%s)" % (bag_count_label.text if bag_count_label != null else "<null>"))
	var bag_items_grid: GridContainer = _find(town, "BagItemsGrid")
	check(bag_items_grid != null, "Bag items grid exists")
	check(bag_items_grid.columns == 5, "v19: Bag grid uses 5 columns per row (got %d)" % (bag_items_grid.columns if bag_items_grid != null else -1))
	var bag_scroll: ScrollContainer = _find(town, "BagScroll")
	check(bag_scroll != null and bag_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "BagScroll disables horizontal scrolling")
	# 32칸(사용 중 4 + 빈 칸 28) + 32칸 끝의 캐시 확장 자리 1 = 33
	check(bag_items_grid.get_child_count() == 33, "Bag grid renders 32 unlocked slots + expansion slot (got %d)" % bag_items_grid.get_child_count())
	var occupied_slots: int = 0
	var empty_slots: int = 0
	var grid_expand_slot: Button = null
	for child in bag_items_grid.get_children():
		var child_name: String = str(child.name)
		if child_name.begins_with("BagItemButton_"):
			occupied_slots += 1
		elif child_name.begins_with("BagEmptySlot_"):
			empty_slots += 1
		elif child_name == "BagExpandSlot":
			grid_expand_slot = child
	check(occupied_slots == gs.active_inventory().size(), "Bag grid has one slot per inventory entry (%d)" % occupied_slots)
	check(empty_slots == 27, "Bag grid draws 27 subtle empty square slots (got %d)" % empty_slots)
	check(grid_expand_slot != null and grid_expand_slot.visible, "Bag expansion slot sits right after slot 32 in the grid")
	var first_slot: Control = bag_items_grid.get_child(0)
	check(first_slot.size.x >= 64.0 and first_slot.size.x <= 76.0 and absf(first_slot.size.x - first_slot.size.y) <= 2.0, "Bag slot is a compact square (~70x70) (got %s)" % str(first_slot.size))
	check(bag_items_grid.size.x + 16.0 <= bag_scroll.size.x, "v19: 5-column grid fits inside BagScroll width with room for a vertical scrollbar (%s vs %s)" % [str(bag_items_grid.size), str(bag_scroll.size)])
	check(bag_items_grid.get_child(4).position.y == first_slot.position.y and bag_items_grid.get_child(5).position.y > first_slot.position.y, "v19: Bag grid lays out 5 square slots per row")

	# 아이콘 · 이름 · 수량 배지 — 소모품만 xN 배지, 장비는 배지 없음 (x1 금지)
	var bag_joined: String = _bag_grid_texts(bag_items_grid)
	check(bag_joined.contains("체력 물약"), "Bag shows 체력 물약 slot")
	check(bag_joined.contains("마력 물약"), "Bag shows 마력 물약 slot")
	check(bag_joined.contains("무쇠 장갑"), "Bag shows 무쇠 장갑 slot")
	check(bag_joined.contains("천 모자"), "Bag shows 천 모자 slot")
	var hp_uid: int = -1
	var mp_uid: int = -1
	var glove_uid: int = -1
	var hat_uid: int = -1
	for item in gs.active_inventory():
		match str(item.get("id", "")):
			"potion_hp": hp_uid = int(item.get("uid", -1))
			"potion_mp": mp_uid = int(item.get("uid", -1))
			"iron_glove": glove_uid = int(item.get("uid", -1))
			"cloth_hat": hat_uid = int(item.get("uid", -1))
	check(hp_uid > 0 and mp_uid > 0 and glove_uid > 0 and hat_uid > 0, "Starter bag uids found")
	var hp_button: Button = _find(town, "BagItemButton_%d" % hp_uid)
	var hp_icon: TextureRect = _find(town, "BagItemIcon_%d" % hp_uid)
	var hp_count: Label = _find(town, "BagItemCount_%d" % hp_uid)
	check(hp_icon != null and hp_icon.texture != null and hp_icon.texture == ItemIcon.texture_for("potion_hp", 42), "체력 물약 slot has its red potion icon texture")
	check(hp_count != null and hp_count.visible and hp_count.text == "x5", "체력 물약 slot shows quantity badge x5 (%s)" % (hp_count.text if hp_count != null else "<null>"))
	var mp_count: Label = _find(town, "BagItemCount_%d" % mp_uid)
	check(mp_count != null and mp_count.visible and mp_count.text == "x3", "마력 물약 slot shows quantity badge x3")
	var glove_button: Button = _find(town, "BagItemButton_%d" % glove_uid)
	var glove_icon: TextureRect = _find(town, "BagItemIcon_%d" % glove_uid)
	check(glove_icon != null and glove_icon.texture != null and glove_icon.texture == ItemIcon.texture_for("iron_glove", 42), "무쇠 장갑 slot has its gauntlet icon texture")
	check(glove_button.find_child("BagItemCount_%d" % glove_uid, true, false) == null, "Equipment slot has no quantity badge (never x1)")
	check(_find(town, "BagItemCount_%d" % hat_uid) == null, "천 모자 equipment slot has no quantity badge")
	# 모든 아이템 아이콘이 그려져 있다 — ITEM_INFO 전종
	for item_id in gs.ITEM_INFO.keys():
		var icon_img: Image = ItemIcon.texture_for(str(item_id), 16).get_image()
		var opaque_px: int = 0
		for y in range(16):
			for x in range(16):
				if icon_img.get_pixel(x, y).a > 0.0:
					opaque_px += 1
		check(opaque_px >= 40, "ItemIcon has pixel art for %s (%d opaque px)" % [str(item_id), opaque_px])
	check(ItemIcon.texture_for("unknown_item_xyz", 16).get_image().get_pixel(8, 8).a > 0.0, "Unknown item falls back to the misc pouch icon")

	# 아이템을 누르면 바로 장착하지 않고 정보 패널이 뜬다 — [장착하기] 로 장착
	var info_panel: PanelContainer = _find(town, "BagItemInfoPanel")
	check(info_panel != null and not info_panel.visible, "Item info panel starts hidden")
	_check_tappable(glove_button, "BagItemButton (무쇠 장갑)")
	await _tap_control(glove_button)
	var eq_now: Dictionary = gs.active_equipment()
	check(eq_now.get("gloves") == null, "Tapping a bag item only selects it — does not equip immediately")
	check(gs.find_item_index(gs.active_inventory(), glove_uid) >= 0, "무쇠 장갑 stays in the bag until 장착하기 is pressed")
	info_panel = _find(town, "BagItemInfoPanel")
	check(info_panel != null and info_panel.visible, "Tapping a bag item opens the item info panel")
	var bag_panel: Control = menu_modal.find_child("Panel", true, false) as Control
	var bag_panel_rect: Rect2 = bag_panel.get_global_rect()
	check(bag_panel_rect.position.x >= 0.0 and bag_panel_rect.position.y >= 0.0 and bag_panel_rect.end.x <= 720.5 and bag_panel_rect.end.y <= 1280.5, "Menu modal with bag item info panel fits inside 720x1280 (%s)" % str(bag_panel_rect))
	var info_name: Label = _find(town, "BagInfoNameLabel")
	var info_tier: Label = _find(town, "BagInfoTierLabel")
	var info_type: Label = _find(town, "BagInfoTypeLabel")
	var info_stats: Label = _find(town, "BagInfoStatsLabel")
	var info_qty: Label = _find(town, "BagInfoQtyLabel")
	var info_desc: Label = _find(town, "BagInfoDescLabel")
	var info_req: Label = _find(town, "BagInfoReqLabel")
	var info_icon: TextureRect = _find(town, "BagInfoIcon")
	var info_action: Button = _find(town, "BagInfoActionButton")
	var info_close: Button = _find(town, "BagInfoCloseButton")
	check(info_name != null and info_name.text == "무쇠 장갑", "Info panel shows item name 무쇠 장갑 (%s)" % (info_name.text if info_name != null else "<null>"))
	check(info_name != null and info_name.get_theme_color("font_color") == gs.ITEM_GRADE_COLORS_LIGHT["normal"], "Shop/starter item name uses the default (normal) grade color")
	check(info_tier != null and info_tier.text.contains("일반"), "Info panel shows tier 일반 (%s)" % (info_tier.text if info_tier != null else "<null>"))
	check(info_type != null and info_type.text.contains("장갑"), "Info panel shows slot type 장갑 (%s)" % (info_type.text if info_type != null else "<null>"))
	check(info_req != null and info_req.visible and info_req.text == "요구 레벨: Lv.1", "Info panel shows 요구 레벨: Lv.1 (%s)" % (info_req.text if info_req != null else "<null>"))
	check(info_stats != null and info_stats.text.contains("방어 +2"), "Info panel shows effect 방어 +2 (%s)" % (info_stats.text if info_stats != null else "<null>"))
	check(info_qty == null or not info_qty.visible, "Info panel hides quantity line for equipment")
	check(info_desc != null and info_desc.text.contains("손을 감싸는"), "Info panel shows item description (%s)" % (info_desc.text if info_desc != null else "<null>"))
	check(info_icon != null and info_icon.texture == ItemIcon.texture_for("iron_glove", 72), "Info panel shows the item icon")
	check(info_action != null and info_action.text == "장착하기" and not info_action.disabled, "Info panel shows enabled [장착하기] action for equipment")
	check(info_close != null and info_close.text == "닫기", "Info panel has [닫기] button")
	_check_tappable(info_action, "BagInfoActionButton")
	_check_tappable(info_close, "BagInfoCloseButton")
	var selected_slot_btn: Button = _find(town, "BagItemButton_%d" % glove_uid)
	var selected_slot_style: StyleBoxFlat = selected_slot_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check(selected_slot_style != null and selected_slot_style.border_width_left == 4, "Selected bag slot is highlighted with a thick gold border")
	await _tap_control(info_action)
	eq_now = gs.active_equipment()
	check(eq_now.get("gloves") != null and str(eq_now["gloves"].get("id", "")) == "iron_glove", "Pressing [장착하기] equips 무쇠 장갑 to the gloves slot")
	check(gs.find_item_index(gs.active_inventory(), glove_uid) < 0, "Equipped 무쇠 장갑 left the bag")
	check(equip_slots[4].text.contains("무쇠 장갑"), "Gloves slot now shows 무쇠 장갑")
	var glove_equip_icon: TextureRect = equip_slots[4].get_node_or_null("EquipIcon_gloves") as TextureRect
	check(glove_equip_icon != null and glove_equip_icon.visible and glove_equip_icon.texture == ItemIcon.texture_for("iron_glove", 30), "Glove equip slot now shows the gauntlet icon")
	check(not info_panel.visible, "Info panel closes after equipping")

	# 착용 칸 터치 → 정보 패널 + [장착 해제]
	await _tap_control(equip_slots[4])
	check(info_panel.visible, "Tapping an equipped slot opens its info panel instead of unequipping immediately")
	eq_now = gs.active_equipment()
	check(eq_now.get("gloves") != null, "Equipped item stays equipped while inspecting")
	info_action = _find(town, "BagInfoActionButton")
	check(info_action.text == "장착 해제" and not info_action.disabled, "Equipped item info panel offers [장착 해제]")
	var selected_eq_style: StyleBoxFlat = equip_slots[4].get_theme_stylebox("normal") as StyleBoxFlat
	check(selected_eq_style != null and selected_eq_style.border_width_left == 3, "Selected equipped slot is highlighted")
	await _tap_control(info_action)
	eq_now = gs.active_equipment()
	check(eq_now.get("gloves") == null, "Pressing [장착 해제] unequips the glove back to the bag")
	check(gs.find_item_index(gs.active_inventory(), glove_uid) >= 0, "Unequipped 무쇠 장갑 returns to the bag with the same uid")
	check(not info_panel.visible, "Info panel closes after unequipping")

	# 소모품: 정보 패널 → [사용하기] → HP 회복 + 수량 감소
	var character: Dictionary = gs.active_character()
	character["hp"] = 120
	town._refresh_hud()
	hp_button = _find(town, "BagItemButton_%d" % hp_uid)
	check(hp_button != null, "체력 물약 slot button exists in the rebuilt grid")
	await _tap_control(hp_button)
	info_name = _find(town, "BagInfoNameLabel")
	info_stats = _find(town, "BagInfoStatsLabel")
	info_qty = _find(town, "BagInfoQtyLabel")
	info_action = _find(town, "BagInfoActionButton")
	check(info_panel.visible, "Tapping 체력 물약 opens the info panel")
	check(info_name.text.contains("체력 물약"), "Potion info panel shows 체력 물약 (%s)" % info_name.text)
	check(info_stats.text.contains("HP 50 회복"), "Potion info panel shows HP 50 회복")
	check(info_qty.visible and info_qty.text.contains("보유 수량: 5개"), "Potion info panel shows 보유 수량: 5개 (%s)" % info_qty.text)
	check(info_action.text == "사용하기" and not info_action.disabled, "Potion info panel offers [사용하기]")
	var hp_after_select: int = int(gs.active_character().get("hp", 0))
	var hp_count_after_select: int = int((_find(town, "BagItemCount_%d" % hp_uid) as Label).text.trim_prefix("x"))
	check(hp_after_select == 120 and hp_count_after_select == 5, "Selecting a potion does not consume it yet (hp=%d, x%d)" % [hp_after_select, hp_count_after_select])
	await _tap_control(info_action)
	check(int(gs.active_character().get("hp", 0)) == 170, "Pressing [사용하기] restores HP 50 (120 → 170, got %d)" % int(gs.active_character().get("hp", 0)))
	var hp_count_label: Label = _find(town, "BagItemCount_%d" % hp_uid)
	check(hp_count_label != null and hp_count_label.text == "x4", "Potion stack count drops to x4 (%s)" % (hp_count_label.text if hp_count_label != null else "<null>"))
	check(hp_label.text == "170/220", "HUD HP label updates after using a potion (%s)" % hp_label.text)
	check(chat_log.text.contains("체력 물약") and chat_log.text.contains("HP +50"), "Chat log records potion use with HP +50")
	check(info_qty.text.contains("보유 수량: 4개"), "Info panel quantity updates to 4개 (%s)" % info_qty.text)
	info_close = _find(town, "BagInfoCloseButton")
	await _tap_control(info_close)
	check(not info_panel.visible, "Info panel [닫기] closes the panel")

	# 다른 직업 장비는 정보 패널의 [장착하기] 가 비활성화되고 안내가 뜬다
	check(gs.grant_item("starter_bow", 1), "grant_item(starter_bow) for the class-lock check")
	var bow_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "starter_bow":
			bow_uid = int(item.get("uid", -1))
	town._refresh_bag_modal()
	await _wait(2)
	await _tap_control(_find(town, "BagItemButton_%d" % bow_uid))
	info_action = _find(town, "BagInfoActionButton")
	var info_status: Label = _find(town, "BagInfoStatusLabel")
	check(info_action.text == "장착하기" and info_action.disabled, "Class-locked equipment disables [장착하기] in the info panel")
	check(info_status.text.contains("착용할 수 없습니다"), "Class-locked equipment shows a warning in the info panel (%s)" % info_status.text)
	await _tap_control(_find(town, "BagInfoCloseButton"))
	gs.remove_item_by_uid(gs.active_inventory(), bow_uid)
	town._refresh_bag_modal()
	await _wait(2)

	# 장비 낱개 중복 — 똑같은 장비를 두 개 얻으면 스택되지 않고 가방 두 칸을 차지 / 소모품은 스택
	var inv_size_before: int = gs.active_inventory().size()
	check(gs.grant_item("iron_glove", 1), "grant_item(iron_glove) succeeds")
	check(gs.grant_item("iron_glove", 1), "grant_item(iron_glove) second copy succeeds")
	check(gs.active_inventory().size() == inv_size_before + 2, "Two identical equipment items occupy two separate bag entries (%d → %d)" % [inv_size_before, gs.active_inventory().size()])
	var glove_uids: Array = []
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "iron_glove":
			glove_uids.append(int(item.get("uid", 0)))
	check(glove_uids.size() == 3 and glove_uids.size() == _unique_count(glove_uids), "Every iron_glove copy has its own unique uid (%s)" % str(glove_uids))
	check(gs.grant_item("potion_hp", 2), "grant_item(potion_hp, 2) succeeds")
	var hp_stack_count: int = 0
	var hp_stacks: int = 0
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			hp_stacks += 1
			hp_stack_count = int(item.get("count", 0))
	check(hp_stacks == 1 and hp_stack_count == 6, "Potions stack into a single entry (x6) (stacks=%d count=%d)" % [hp_stacks, hp_stack_count])
	town._refresh_bag_modal()
	check(bag_items_grid.get_child_count() == 33, "Bag grid still shows 32 slots + expand (%d)" % bag_items_grid.get_child_count())
	for uid in glove_uids:
		var glove_slot_btn: Button = _find(town, "BagItemButton_%d" % int(uid))
		check(glove_slot_btn != null, "Bag slot exists for iron_glove uid %d" % int(uid))
		check(glove_slot_btn == null or glove_slot_btn.find_child("BagItemCount_%d" % int(uid), true, false) == null, "iron_glove uid %d slot shows no quantity badge" % int(uid))
	var hp_badge: Label = _find(town, "BagItemCount_%d" % hp_uid)
	check(hp_badge != null and hp_badge.text == "x6", "체력 물약 slot shows updated x6 badge after stacking (%s)" % (hp_badge.text if hp_badge != null else "<null>"))

	# =====================================================================
	# 8-b) v13 9칸 장비 — 등급 이름 색(상점 normal 흰색 · 드랍 uncommon 초록) · 요구 레벨 · 직업 제한 UI
	# =====================================================================
	check(gs.grant_item("knight_longsword", 1), "grant knight_longsword (Lv.10 uncommon drop weapon)")
	var grade_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "knight_longsword":
			grade_uid = int(item.get("uid", -1))
	town._refresh_bag_modal()
	await _wait(2)
	var g_iid: String = "knight_longsword"
	var g_grade: String = "uncommon"
	var g_btn: Button = _find(town, "BagItemButton_%d" % grade_uid)
	var g_lbl: Label = g_btn.find_child("BagItemName_%d" % grade_uid, true, false) as Label if g_btn != null else null
	check(g_lbl != null and g_lbl.text == gs.item_name(g_iid) and g_lbl.get_theme_color("font_color") == gs.ITEM_GRADE_COLORS_LIGHT[g_grade], "Bag name for %s uses the %s grade color" % [g_iid, g_grade])
	await _tap_control(_find(town, "BagItemButton_%d" % grade_uid))
	info_name = _find(town, "BagInfoNameLabel")
	info_tier = _find(town, "BagInfoTierLabel")
	info_type = _find(town, "BagInfoTypeLabel")
	info_req = _find(town, "BagInfoReqLabel")
	var info_status_req: Label = _find(town, "BagInfoStatusLabel")
	info_action = _find(town, "BagInfoActionButton")
	check(info_name.get_theme_color("font_color") == gs.ITEM_GRADE_COLORS_LIGHT["uncommon"], "Info panel name uses uncommon green for drop gear")
	check(info_tier.text == "등급 · 고급" and info_tier.get_theme_color("font_color") == ItemIcon.tier_style("고급")["label"], "Info panel shows 등급 · 고급 in green tier color (%s)" % info_tier.text)
	check(info_type.text.contains("무기") and info_type.text.contains("워리어 전용"), "Info panel shows slot + class restriction (%s)" % info_type.text)
	check(info_req.text == "요구 레벨: Lv.10", "Info panel shows 요구 레벨: Lv.10 (%s)" % info_req.text)
	check(info_req.get_theme_color("font_color") == Color(0.78, 0.12, 0.18, 1.0), "Below-level 요구 레벨 label is highlighted red")
	check(info_action.disabled and info_status_req.text.contains("Lv.10 이상 착용 가능합니다."), "Equipping below req_level is blocked with a clear message (%s)" % info_status_req.text)
	check(info_stats.text.contains("공격 +18") and info_stats.text.contains("공격 범위 15~21"), "Info panel shows all stat bonuses and min-max range of the drop weapon (%s)" % info_stats.text)
	await _tap_control(_find(town, "BagInfoCloseButton"))
	gs.remove_item_by_uid(gs.active_inventory(), grade_uid)
	# 장신구 화염저항 — 루비 반지 정보 패널에 '화염저항 +6' 표시
	check(gs.grant_item("ruby_ring", 1), "grant ruby_ring (fire_res +6)")
	var ring_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "ruby_ring":
			ring_uid = int(item.get("uid", -1))
	town._refresh_bag_modal()
	await _wait(2)
	await _tap_control(_find(town, "BagItemButton_%d" % ring_uid))
	info_stats = _find(town, "BagInfoStatsLabel")
	check(info_stats != null and info_stats.text.contains("화염저항 +6"), "Accessory info panel shows 화염저항 +6 (%s)" % (info_stats.text if info_stats != null else "<null>"))
	await _tap_control(_find(town, "BagInfoCloseButton"))
	gs.remove_item_by_uid(gs.active_inventory(), ring_uid)
	town._refresh_bag_modal()
	await _wait(2)

	# 캐시 가방 확장 자리 — 최대 64칸, 탭하면 안내
	var expand_button: Button = _find(town, "BagExpandButton")
	check(expand_button != null and expand_button.visible and expand_button.text.contains("+8칸 확장"), "BagExpandButton labels +8칸 확장 (%s)" % (expand_button.text if expand_button != null else "<null>"))
	_check_tappable(expand_button, "BagExpandButton")
	await _tap_control(expand_button)
	var expand_notice: Label = _find(town, "BagExpandNoticeLabel")
	check(expand_notice != null and expand_notice.visible, "Tapping the expansion button shows the expansion notice")
	check(expand_notice != null and expand_notice.text.contains("캐시 상점") and expand_notice.text.contains("최대 64칸"), "Expansion notice mentions cash shop integration and 최대 64칸 (%s)" % (expand_notice.text if expand_notice != null else "<null>"))
	check(gs.active_bag_capacity() == 32 and gs.DEFAULT_BAG_CAPACITY == 32 and gs.MAX_BAG_CAPACITY == 64, "Bag capacity is 32 by default with MAX_BAG_CAPACITY 64")
	check(int(gs.active_character().get("bag_capacity", 0)) == 32, "Character stores bag_capacity = 32")

	# 가방 확장 데이터 모델 — 확장되면 칸이 늘고(BagScroll 세로 스크롤), 최대 64칸
	check(gs.expand_bag_capacity(), "expand_bag_capacity() grows the bag by +8")
	check(gs.active_bag_capacity() == 40, "Bag capacity becomes 40 (%d)" % gs.active_bag_capacity())
	town._refresh_bag_modal()
	check(bag_items_grid.get_child_count() == 41, "Expanded bag grid renders 40 slots + expansion slot (%d)" % bag_items_grid.get_child_count())
	check(_find(town, "BagEmptySlot_39") != null, "Expanded bag renders slot index 39")
	check(bag_items_grid.size.y > bag_scroll.size.y, "Expanded bag grid exceeds BagScroll height so it scrolls vertically (%s vs %s)" % [str(bag_items_grid.size), str(bag_scroll.size)])
	check(bag_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED, "BagScroll keeps vertical scrolling enabled")
	for i in range(3):
		gs.expand_bag_capacity()
	check(gs.active_bag_capacity() == 64, "Bag capacity caps at MAX_BAG_CAPACITY 64 (%d)" % gs.active_bag_capacity())
	check(not gs.expand_bag_capacity(), "expand_bag_capacity() refuses to grow past 64")
	town._refresh_bag_modal()
	check(_find(town, "BagExpandSlot") == null and not (_find(town, "BagExpandButton") as Button).visible, "At 64 slots the expansion affordance is hidden")
	check(bag_items_grid.get_child_count() == 64, "At 64 slots the grid renders 64 squares (%d)" % bag_items_grid.get_child_count())
	# 원복 (다음 테스트 흐름을 위해 32칸으로)
	gs.active_character()["bag_capacity"] = gs.DEFAULT_BAG_CAPACITY
	town._refresh_bag_modal()

	_check_tappable(menu_close_button, "MenuCloseButton")
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "MenuCloseButton (✕) closes the unified MenuModal")
	check(not bag_tab.is_visible_in_tree(), "Bag tab is hidden after closing the menu")

	# =====================================================================
	# 9) 통합 메뉴 탭 전환 — 📊 스탯 · 📖 도감 · ⚙️ 안내·설정 + 닫기(✕ · 바깥 · 다시 ☰ 메뉴 · ESC)
	# =====================================================================
	await _tap_control(menu_button)
	check(menu_modal.visible and bag_tab.is_visible_in_tree(), "Tapping ☰ 메뉴 reopens the menu on the bag tab")
	await _tap_control(_find(town, "MenuTab_stats"))
	check(stats_tab.is_visible_in_tree() and not bag_tab.is_visible_in_tree(), "Tapping 📊 스탯 switches the menu to the stats tab")
	check(town.menu_active_tab() == "stats", "Active menu tab is stats (%s)" % town.menu_active_tab())
	for pair in [["str", "12"], ["vit", "12"], ["int", "7"], ["dex", "7"], ["mp", "7"], ["luk", "7"]]:
		var stat_label: Label = _find(town, "StatValue_" + str(pair[0]))
		check(stat_label != null and stat_label.text == str(pair[1]), "Stats tab shows %s = %s" % [str(pair[0]), str(pair[1])])
	var stats_grid: GridContainer = _find(town, "StatsGrid")
	check(stats_grid != null and stats_grid.get_child_count() == 7, "Stats tab lists all 6 stats + 화염저항 (7 cells, got %d)" % (stats_grid.get_child_count() if stats_grid != null else -1))
	var stats_texts: Array = []
	for cell in stats_grid.get_children():
		stats_texts.append(cell.get_child(0).text)
	var stats_joined: String = " | ".join(stats_texts)
	check(stats_joined.contains("힘") and stats_joined.contains("체력") and stats_joined.contains("지능") and stats_joined.contains("민첩") and stats_joined.contains("마나") and stats_joined.contains("행운") and stats_joined.contains("화염저항"), "Stats tab labels 힘·체력·지능·민첩·마나·행운 + 화염저항")
	var fire_res_label: Label = _find(town, "StatValue_fire_res")
	check(fire_res_label != null and fire_res_label.text == str(gs.character_fire_resistance()), "Stats tab shows 화염저항 = %d" % gs.character_fire_resistance())
	var stats_header: Label = _find(town, "StatsHeaderLabel")
	check(stats_header != null and stats_header.text.contains("원규") and stats_header.text.contains("Lv.1"), "Stats tab header shows nickname and Lv.1")
	var stats_note: Label = _find(town, "StatsNoteLabel")
	check(stats_note != null and stats_note.text.contains("HP 배율") and stats_note.text.contains("전사·노비스 1.3×") and stats_note.text.contains("법사 1.3×") and stats_note.text.contains("25%/50%/25%") and stats_note.text.contains("8.1/9.1/10.1") and not stats_note.text.contains("+20"), "Stats tab note shows class-multiplied ±1 (25%%/50%%/25%%) level-up HP/MP growth (HP 1.3/1.0/0.7 · MP 0.7/1.0/1.3) (%s)" % (stats_note.text if stats_note != null else "<null>"))

	await _tap_control(_find(town, "MenuTab_codex"))
	check(codex_tab.is_visible_in_tree() and not stats_tab.is_visible_in_tree(), "Tapping 📖 도감 switches the menu to the codex tab")
	check(town.menu_active_tab() == "codex", "Active menu tab is codex (%s)" % town.menu_active_tab())
	var codex_placeholder: Label = _find(town, "CodexPlaceholder")
	check(codex_placeholder != null and codex_placeholder.text.contains("몬스터 · 아이템 도감") and codex_placeholder.text.contains("사냥터 추가 시 오픈"), "Codex tab shows the placeholder preview (%s)" % (codex_placeholder.text if codex_placeholder != null else "<null>"))

	await _tap_control(_find(town, "MenuTab_settings"))
	check(settings_tab.is_visible_in_tree() and not codex_tab.is_visible_in_tree(), "Tapping ⚙️ 안내·설정 switches the menu to the settings tab")
	check(town.menu_active_tab() == "settings", "Active menu tab is settings (%s)" % town.menu_active_tab())
	var guide_body: Label = _find(town, "GuideBody")
	check(guide_body != null and guide_body.text.contains("잡화상인") and guide_body.text.contains("사냥터 포탈") and guide_body.text.contains("1:1 거래"), "Settings tab lists town guide NPCs and 1:1 trade")
	var back_to_select_button: Button = _find(town, "BackToSelectButton")
	check(back_to_select_button != null and back_to_select_button.text.contains("캐릭터 선택창으로"), "Settings tab has 캐릭터 선택창으로 button (%s)" % (back_to_select_button.text if back_to_select_button != null else "<null>"))
	_check_tappable(back_to_select_button, "BackToSelectButton")
	var logout_button: Button = _find(town, "LogoutButton")
	check(logout_button != null and logout_button.text == "로그아웃", "Settings tab has LogoutButton")
	check(logout_button != null and not logout_button.visible, "LogoutButton is hidden for guest mode (not logged in)")

	await _tap_control(_find(town, "MenuTab_bag"))
	check(bag_tab.is_visible_in_tree() and not settings_tab.is_visible_in_tree() and town.menu_active_tab() == "bag", "Tapping 🎒 가방 switches back to the bag tab")

	# 바깥(딤) 터치로 닫기
	var menu_panel_rect: Rect2 = bag_panel.get_global_rect()
	var outside_pos := Vector2(8.0, menu_panel_rect.get_center().y)
	check(not menu_panel_rect.has_point(outside_pos), "Outside tap point sits outside the menu panel (%s)" % str(outside_pos))
	await _tap(outside_pos)
	check(not menu_modal.visible, "Tapping outside the menu panel closes the MenuModal")

	# ☰ 메뉴 버튼을 다시 누르면 닫힌다
	await _tap_control(menu_button)
	check(menu_modal.visible, "☰ 메뉴 reopens the modal after outside-close")
	await _tap_control(menu_button)
	check(not menu_modal.visible, "Tapping ☰ 메뉴 again closes the MenuModal")

	# ESC(ui_cancel)로 닫힌다
	await _tap_control(menu_button)
	check(menu_modal.visible, "☰ 메뉴 reopens the modal before the ESC check")
	var esc_event := InputEventAction.new()
	esc_event.action = "ui_cancel"
	esc_event.pressed = true
	Input.parse_input_event(esc_event)
	await _wait(2)
	check(not menu_modal.visible, "ESC (ui_cancel) closes the MenuModal")

	await _tap_control(menu_button)
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "MenuCloseButton closes the MenuModal again")

	# =====================================================================
	# 9-b) 우측 대화하기 버튼 · 발밑 타겟 링 · 자동 타겟팅 · 자동 접근
	# =====================================================================
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.step_player(Vector2.ZERO, 0.016)
	town.clear_target()
	await _wait(2)

	var action_pad: Control = _find(town, "ActionPad")
	var talk_button: Button = _find(town, "TalkButton")
	var target_button: Button = _find(town, "TargetButton")
	var action_hint: Label = _find(town, "ActionHintLabel")
	check(action_pad != null and talk_button != null and target_button != null, "Right-side action pad holds 대화하기 and 타겟 buttons")
	check(talk_button != null and talk_button.text.contains("대화하기"), "Talk button is labelled 대화하기 (%s)" % (talk_button.text if talk_button != null else "<null>"))
	check(target_button != null and target_button.text.contains("타겟"), "Target cycle button is labelled 타겟 (%s)" % (target_button.text if target_button != null else "<null>"))
	_check_tappable(talk_button, "TalkButton")
	_check_tappable(target_button, "TargetButton")
	var talk_rect: Rect2 = talk_button.get_global_rect()
	var pad_rect: Rect2 = action_pad.get_global_rect()
	check(talk_rect.position.x > 360.0 and talk_rect.position.y > 640.0, "Talk button sits in the right-bottom thumb zone opposite the joystick (%s)" % str(talk_rect))
	check(pad_rect.end.y <= 1280.0 - 174.0 + 0.5 and pad_rect.end.x <= 720.5, "Action pad stays above the chat panel inside the viewport (%s)" % str(pad_rect))
	check(talk_rect.size.x >= 120.0 and talk_rect.size.y >= 120.0, "Talk button is big enough for a thumb tap (%s)" % str(talk_rect.size))

	# --- TownActor 발밑 타겟 링 상태 ---
	# (-s 테스트 스크립트는 오토로드 등록 전에 class_name 스크립트를 정적으로 컴파일하므로 런타임에 불러온다.)
	var actor_consts = load("res://scripts/TownActor.gd")
	check(not npc_shop.is_targeted and not player.is_targeted, "Actors start without a target ring")
	check(npc_shop.default_target_ring_color() == actor_consts.TARGET_RING_COLOR_NPC, "NPC target ring defaults to warm gold")
	check(npc_portal.default_target_ring_color() == actor_consts.TARGET_RING_COLOR_PORTAL, "Portal target ring defaults to cyan")
	check(partners["acc_minsu"].default_target_ring_color() == actor_consts.TARGET_RING_COLOR_PLAYER, "Other player target ring defaults to sky blue")
	check(actor_consts.TARGET_RING_COLOR_NPC.r > actor_consts.TARGET_RING_COLOR_NPC.b and actor_consts.TARGET_RING_COLOR_PORTAL.b > actor_consts.TARGET_RING_COLOR_PORTAL.r and actor_consts.TARGET_RING_COLOR_PLAYER.b > actor_consts.TARGET_RING_COLOR_PLAYER.r and actor_consts.TARGET_RING_COLOR_ENEMY.r > actor_consts.TARGET_RING_COLOR_ENEMY.g, "Target ring colors distinguish NPC / portal / player and reserve red for enemies")
	check(not player.is_targetable() and npc_shop.is_targetable() and npc_portal.is_targetable() and partners["acc_minsu"].is_targetable(), "Targetable flags cover NPC/portal/player but not the player themself")
	npc_shop.set_targeted(true, actor_consts.TARGET_RING_COLOR_NPC)
	check(npc_shop.is_targeted and npc_shop.target_ring_color == actor_consts.TARGET_RING_COLOR_NPC, "set_targeted(true) turns the target ring on with the given color")
	npc_shop.set_targeted(false, actor_consts.TARGET_RING_COLOR_NPC)
	check(not npc_shop.is_targeted, "set_targeted(false) turns the target ring off")
	npc_shop.set_targeted(true)
	check(npc_shop.is_targeted and npc_shop.target_ring_color == actor_consts.TARGET_RING_COLOR_NPC, "set_targeted(true) without a color uses the NPC default")
	npc_shop.set_targeted(false)

	# --- find_nearest_target 헬퍼 ---
	var nearest_npc = town.find_nearest_target(player.position, town.npc_actors())
	check(nearest_npc == npc_exchange, "find_nearest_target picks the nearest NPC from the player position (%s)" % (nearest_npc.nameplate_text() if nearest_npc != null else "<null>"))
	var nearest_any = town.find_nearest_target(player.position, town.all_town_actors())
	check(nearest_any == partners["acc_harin"], "find_nearest_target searches NPCs, portals and other players together (%s)" % (nearest_any.nameplate_text() if nearest_any != null else "<null>"))
	check(not town.all_town_actors().has(player), "Player actor is not part of the target candidate list")
	check(town.find_nearest_target(Vector2(-5000.0, -5000.0), []) == null, "find_nearest_target returns null when no candidates exist")

	# --- 직접 터치: 첫 터치는 선택 + 발밑 링, 두 번째 터치(이미 대상 + 사거리 안)는 상호작용 ---
	_place_player_near_actor(town, npc_shop)
	await _wait(3)
	await _tap(_actor_screen_pos(npc_shop))
	var ring_dialog: Control = _find(town, "NpcDialog")
	check(town.target_actor() == npc_shop, "First direct tap selects the NPC as the current target")
	check(npc_shop.is_targeted and npc_shop.target_ring_color == actor_consts.TARGET_RING_COLOR_NPC, "Selected NPC shows the target ring under its feet")
	check(ring_dialog != null and not ring_dialog.visible, "First direct tap only selects — the dialog does not open yet")
	await _tap(_actor_screen_pos(npc_shop))
	check(ring_dialog.visible and (_find(town, "NpcDialogTitle") as Label).text.contains("잡화상인"), "Second tap on the already-targeted NPC in range opens the dialog")
	await _tap_control(_find(town, "NpcDialogCloseButton"))
	check(not ring_dialog.visible, "NPC dialog closes after the direct-tap interaction")
	town.clear_target()
	check(not npc_shop.is_targeted and town.target_actor() == null, "clear_target() removes the ring and current target")

	# --- 대화하기: 대상 없음 → 가장 가까운 NPC 자동 타겟 + 사거리 안이면 바로 상호작용 ---
	_place_player_near_actor(town, npc_shop)
	await _wait(3)
	town.clear_target()
	await _tap_control(talk_button)
	await _wait(2)
	check(town.target_actor() == npc_shop, "대화하기 with no target auto-targets the nearest NPC")
	check(npc_shop.is_targeted and npc_shop.target_ring_color == actor_consts.TARGET_RING_COLOR_NPC, "Auto-targeted NPC displays the target ring under its feet")
	check(ring_dialog.visible and (_find(town, "NpcDialogTitle") as Label).text.contains("잡화상인"), "In-range 대화하기 opens the nearest NPC's dialog")
	await _tap_control(_find(town, "NpcDialogCloseButton"))

	# --- 대화하기: 대상 없음 → 가장 가까운 포탈 자동 타겟 + 상호작용 ---
	_place_player_near_actor(town, npc_portal)
	await _wait(3)
	town.clear_target()
	await _tap_control(talk_button)
	await _wait(2)
	check(town.target_actor() == npc_portal, "대화하기 near the portal auto-targets the portal")
	check(npc_portal.is_targeted and npc_portal.target_ring_color == actor_consts.TARGET_RING_COLOR_PORTAL, "Portal target ring uses cyan")
	var field_map_check: Control = _find(town, "FieldMapModal")
	check(field_map_check != null and field_map_check.visible, "Portal auto-target opens the 사냥터 지도 (FieldMapModal) screen instead of the NPC dialog")
	check(_find(town, "FieldRegionButton_slime") != null and _find(town, "FieldRegionButton_boar") != null, "Field map lists region cards (slime / boar)")
	await _tap_control(_find(town, "FieldMapCloseButton"))
	check(field_map_check != null and not field_map_check.visible, "FieldMapCloseButton closes the 사냥터 지도")

	# --- 대화하기: 대상 없음 → 가장 가까운 다른 모험가 자동 타겟 + 1:1 거래 메뉴 ---
	var partner_ring = partners["acc_minsu"]
	partner_ring.position = town._online_player_data["acc_minsu"]["target_pos"]
	_place_player_near_actor(town, partner_ring)
	await _wait(3)
	town.clear_target()
	await _tap_control(talk_button)
	await _wait(2)
	var ring_player_menu: Control = _find(town, "PlayerMenu")
	check(town.target_actor() == partner_ring, "대화하기 near another player auto-targets that player")
	check(partner_ring.is_targeted and partner_ring.target_ring_color == actor_consts.TARGET_RING_COLOR_PLAYER, "Other player target ring uses sky blue")
	check(ring_player_menu.visible and (_find(town, "PlayerMenuTitle") as Label).text.contains("온라인민수"), "In-range 대화하기 on another player opens the 1:1 trade menu")
	await _tap_control(_find(town, "PlayerMenuCloseButton"))

	# --- 타겟 버튼: 가까운 순서대로 대상 전환 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	await _wait(2)
	town.clear_target()
	await _tap_control(target_button)
	await _wait(1)
	check(town.target_actor() == partners["acc_harin"] and partners["acc_harin"].is_targeted, "타겟 button selects the nearest target first (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	await _tap_control(target_button)
	await _wait(1)
	check(town.target_actor() == partners["acc_youngsu"], "타겟 button cycles to the next nearest target (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	check(not partners["acc_harin"].is_targeted and partners["acc_youngsu"].is_targeted, "Cycling moves the target ring from the old target to the new one")
	town.clear_target()

	# --- 대화하기: 사거리 밖 → 안내 문구 + 타겟 링 유지 + 자동 접근, 수동 조이스틱은 즉시 취소 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.step_player(Vector2.ZERO, 0.016)
	town.clear_target()
	await _wait(2)
	town.set_process(false)  # 자동 접근 중 실제 프레임 시간에 흔들리지 않게 수동으로 _process 를 돌린다.
	await _tap_control(talk_button)
	check(town.target_actor() == partners["acc_harin"], "Out-of-range 대화하기 auto-targets the nearest actor before moving")
	check(partners["acc_harin"].is_targeted, "Out-of-range auto-target keeps the target ring visible")
	check(town.is_auto_approaching(), "Out-of-range 대화하기 starts auto-approach toward the target")
	check(action_hint != null and action_hint.visible and action_hint.text.contains("조금 더 가까이 가세요"), "Out-of-range 대화하기 prompts 조금 더 가까이 가세요 (%s)" % (action_hint.text if action_hint != null else "<null>"))
	check(not (ring_player_menu as Control).visible, "Auto-approach has not opened the menu yet while out of range")

	# 수동 조이스틱 입력 — 자동 접근을 그 즉시 취소하고 조이스틱 방향으로만 걷는다.
	var manual_start: Vector2 = player.position
	joystick.set_direction(Vector2(1.0, 0.0))
	town._process(0.1)
	check(not town.is_auto_approaching() and town.auto_approach_target() == null, "Manual joystick input cancels auto-approach immediately")
	check(player.position.x > manual_start.x + 20.0 and absf(player.position.y - manual_start.y) <= 0.5, "After cancelling, the player walks in the joystick direction (%s -> %s)" % [str(manual_start), str(player.position)])
	check(partners["acc_harin"].is_targeted, "Manual movement keeps the target ring on the selected target")
	joystick.reset()
	var stop_manual_pos: Vector2 = player.position
	town._process(0.1)
	check(player.position == stop_manual_pos and not town.is_auto_approaching(), "Releasing the joystick does not resume auto-approach")

	# ☰ 메뉴를 열어도 자동 접근이 취소된다 (다른 모달과 같은 규칙)
	player.position = Vector2(1600.0, 2156.0)
	town.clear_target()
	town.step_player(Vector2.ZERO, 0.016)
	await _tap_control(talk_button)
	check(town.is_auto_approaching(), "Out-of-range 대화하기 starts auto-approach again for the menu-cancel check")
	await _tap_control(menu_button)
	check(menu_modal.visible, "☰ 메뉴 opens while auto-approaching")
	check(not town.is_auto_approaching() and town.auto_approach_target() == null, "Opening the MenuModal cancels auto-approach")
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "Menu closes after the auto-approach cancel check")

	# --- 자동 접근 완료 → 사거리 진입 시 상호작용 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.step_player(Vector2.ZERO, 0.016)
	town.clear_target()
	await _tap_control(talk_button)
	check(town.is_auto_approaching() and town.target_actor() == partners["acc_harin"], "Auto-approach begins toward 온라인하린 from the plaza spawn")
	var approached: bool = false
	for i in range(30):
		town._process(0.1)
		if (ring_player_menu as Control).visible:
			approached = true
			break
	check(approached, "Auto-approach reaches interaction range and opens the target menu (pos=%s)" % str(player.position))
	check(town.target_actor() == partners["acc_harin"] and partners["acc_harin"].is_targeted, "Auto-approach keeps the target selected with its ring")
	check(not town.is_auto_approaching(), "Auto-approach stops once it arrives")
	await _tap_control(_find(town, "PlayerMenuCloseButton"))
	town.clear_target()
	player.position = Vector2(1600.0, 2156.0)
	town.set_process(true)
	town._update_camera()
	await _wait(2)

	# =====================================================================
	# 9-c) 멀티터치 — 조이스틱(index 0)을 잡은 채 둘째 손가락(index 1)으로 타겟 선택 · 액션 버튼
	# =====================================================================
	_freeze_partners(town)
	_place_player_near_actor(town, npc_shop)
	town.clear_target()
	town.set_process(false)
	town._update_camera()
	await _wait(2)

	var stick_origin := Vector2(120.0, 880.0)
	var stick_drag_pos := stick_origin + Vector2(0.0, -70.0)
	_touch_down(0, stick_origin)
	await _wait(2)
	_touch_drag(0, stick_drag_pos, Vector2(0.0, -70.0))
	await _wait(2)
	check(joystick.active and joystick._touch_index == 0 and joystick.direction == Vector2(0.0, -1.0), "Finger 0 holds the joystick and is tracked as touch index 0 (%s)" % str(joystick.direction))
	var before_stick_walk: Vector2 = player.position
	town._process(0.1)
	check(player.position.y < before_stick_walk.y - 20.0, "Holding the joystick walks the player up (%s -> %s)" % [str(before_stick_walk), str(player.position)])
	town._update_camera()
	await _wait(1)

	# 둘째 손가락(index 1)으로 NPC 터치 → 에뮬레이션 마우스 없이 ScreenTouch 로만 도착해도 대상 선택 + 발밑 타겟 링
	var npc_touch_pos: Vector2 = _actor_screen_pos(npc_shop)
	_touch_down(1, npc_touch_pos)
	await _wait(2)
	check(joystick.active and joystick.direction == Vector2(0.0, -1.0) and joystick._touch_index == 0, "Second finger press does not steal or steer the joystick (%s)" % str(joystick.direction))
	_touch_up(1, npc_touch_pos)
	await _wait(2)
	check(town.target_actor() == npc_shop, "Second-finger tap while holding the joystick selects the NPC (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	check(npc_shop.is_targeted and npc_shop.target_ring_color == actor_consts.TARGET_RING_COLOR_NPC, "Second-finger tap shows the target ring under the NPC's feet")
	check(joystick.active and joystick.direction == Vector2(0.0, -1.0) and joystick._touch_index == 0, "Joystick is still held by finger 0 after the second-finger tap")
	var before_continue_walk: Vector2 = player.position
	town._process(0.1)
	check(player.position.y < before_continue_walk.y - 20.0, "Player keeps walking after targeting with the second finger (%s -> %s)" % [str(before_continue_walk), str(player.position)])
	check(town.target_actor() == npc_shop and npc_shop.is_targeted, "Walking with the joystick keeps the selected target ring")
	town._update_camera()
	await _wait(1)

	# 둘째 손가락이 조이스틱 영역 안에서 끌어도 스틱 방향·중심을 바꾸지 않는다
	var stick_origin_local: Vector2 = joystick._origin
	_touch_down(1, Vector2(200.0, 900.0))
	await _wait(2)
	_touch_drag(1, Vector2(260.0, 900.0), Vector2(60.0, 0.0))
	await _wait(2)
	check(joystick._touch_index == 0 and joystick._origin == stick_origin_local and joystick.direction == Vector2(0.0, -1.0), "Second finger dragging inside the joystick rect does not steer or recenter the stick (%s)" % str(joystick.direction))
	_touch_up(1, Vector2(260.0, 900.0))
	await _wait(2)

	# 조이스틱 영역 안에 비친 다른 모험가를 둘째 손가락으로 탭 → 조이스틱이 뺏지 않고 월드 탭으로 넘긴다
	# (플레이어를 남쪽 광장 (640, 1000) 에 세우면 카메라가 y=960 에서 멈춰 온라인영수의 터치 지점이 조이스틱 사각형 안에 들어온다.)
	town.clear_target()
	var joystick_behind_actor = partners["acc_youngsu"]
	player.position = Vector2(1280.0, 2000.0)
	check(town.is_walkable(player.position), "Player spot south of the plaza for the joystick-area tap test is walkable")
	town._update_camera()
	await _wait(2)
	var inside_pos: Vector2 = _actor_screen_pos(joystick_behind_actor)
	check(joy_rect.has_point(inside_pos) and _hit_test(root, inside_pos) == joystick, "Actor touch point sits behind the joystick rect (pos=%s, hit=%s)" % [str(inside_pos), str(_hit_test(root, inside_pos))])
	_touch_down(1, inside_pos)
	await _wait(2)
	_touch_up(1, inside_pos)
	await _wait(2)
	check(town.target_actor() == joystick_behind_actor and joystick_behind_actor.is_targeted, "Second-finger tap inside the joystick rect selects the actor behind it (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	check(joystick.active and joystick._touch_index == 0, "Joystick is not stolen by the tap inside its rect")
	_touch_up(0, stick_drag_pos)
	await _wait(2)
	check(not joystick.active and joystick.direction == Vector2.ZERO, "Releasing finger 0 ends the joystick")

	# --- 조이스틱을 잡은 채 둘째 손가락으로 [타겟] · [대화하기] 버튼 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.clear_target()
	town._update_camera()
	await _wait(2)
	_touch_down(0, stick_origin)
	await _wait(2)
	check(joystick.active and joystick._touch_index == 0, "Finger 0 holds the joystick for the action-button multi-touch test")
	var target_center: Vector2 = target_button.get_global_rect().get_center()
	_touch_down(1, target_center)
	await _wait(2)
	_touch_up(1, target_center)
	await _wait(2)
	check(town.target_actor() == partners["acc_harin"] and partners["acc_harin"].is_targeted, "Second-finger tap on 타겟 while holding the joystick selects the nearest target (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	check(joystick.active and joystick._touch_index == 0, "Joystick stays active after the second-finger 타겟 tap")
	_touch_down(1, target_center)
	await _wait(2)
	_touch_up(1, target_center)
	await _wait(2)
	check(town.target_actor() == partners["acc_youngsu"], "Second-finger 타겟 tap cycles exactly one target (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	check(not partners["acc_harin"].is_targeted and partners["acc_youngsu"].is_targeted, "Second-finger 타겟 tap moves the ring once")

	_place_player_near_actor(town, npc_shop)
	town.clear_target()
	town._update_camera()
	await _wait(2)
	var talk_center: Vector2 = talk_button.get_global_rect().get_center()
	_touch_down(1, talk_center)
	await _wait(2)
	_touch_up(1, talk_center)
	await _wait(2)
	check(town.target_actor() == npc_shop and npc_shop.is_targeted, "Second-finger tap on 대화하기 auto-targets the nearest NPC (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	var multi_dialog: Control = _find(town, "NpcDialog")
	check(multi_dialog != null and multi_dialog.visible and (_find(town, "NpcDialogTitle") as Label).text.contains("잡화상인"), "Second-finger tap on 대화하기 opens the NPC dialog while the joystick is held")
	_touch_up(0, stick_drag_pos)
	await _wait(2)
	await _tap_control(_find(town, "NpcDialogCloseButton"))
	check(not multi_dialog.visible, "NPC dialog closes after the multi-touch talk test")

	# --- 다른 손가락 없이 index 1 단독 탭 — 에뮬레이션 마우스로 Button 이 처리, 폴백은 중복 실행하지 않는다 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.clear_target()
	town._update_camera()
	await _wait(2)
	_touch_down(1, target_center)
	await _wait(2)
	_touch_up(1, target_center)
	await _wait(2)
	check(town.target_actor() == partners["acc_harin"], "Standalone index-1 tap on 타겟 selects only the first target (no double fire) (%s)" % (town.target_actor().nameplate_text() if town.target_actor() != null else "<null>"))
	town.clear_target()
	player.position = Vector2(1600.0, 2156.0)
	town.set_process(true)
	town._update_camera()
	await _wait(2)

	# --- 조이스틱을 잡은 채 둘째 손가락으로 [☰ 메뉴] 버튼 ---
	_freeze_partners(town)
	player.position = Vector2(1600.0, 2156.0)
	town.clear_target()
	town._update_camera()
	await _wait(2)
	_touch_down(0, stick_origin)
	await _wait(2)
	check(joystick.active and joystick._touch_index == 0, "Finger 0 holds the joystick for the MenuButton multi-touch test")
	var menu_center: Vector2 = menu_button.get_global_rect().get_center()
	_touch_down(1, menu_center)
	await _wait(2)
	_touch_up(1, menu_center)
	await _wait(2)
	check(menu_modal != null and menu_modal.visible, "Second-finger tap on ☰ 메뉴 opens the MenuModal while the joystick is held")
	check(bag_tab.is_visible_in_tree() and town.menu_active_tab() == "bag", "Multi-touch ☰ 메뉴 opens on the 가방 tab")
	check(not joystick.active and joystick.direction == Vector2.ZERO, "Opening the menu resets the held joystick")
	_touch_up(0, stick_drag_pos)
	await _wait(2)
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "Menu closes after the MenuButton multi-touch test")
	player.position = Vector2(1600.0, 2156.0)
	town._update_camera()
	await _wait(2)

	# =====================================================================
	# 10) NPC 터치 → 대화 모달 (잡화상인 구매 · 대장장이 · 거래소 · 사냥터 포탈)
	# =====================================================================
	await _tap_actor(town, npc_shop)
	var npc_dialog: Control = _find(town, "NpcDialog")
	var npc_title: Label = _find(town, "NpcDialogTitle")
	var npc_body: Label = _find(town, "NpcDialogBody")
	var npc_status: Label = _find(town, "NpcDialogStatus")
	var npc_close: Button = _find(town, "NpcDialogCloseButton")
	check(npc_dialog != null and npc_dialog.visible, "Tapping 잡화상인 opens the NPC dialog")
	check(npc_title != null and npc_title.text.contains("잡화상인"), "NPC dialog title is 잡화상인")
	check(npc_body.text.contains("물약") and npc_body.text.contains("장비"), "잡화상인 dialog mentions potions and starter gear")
	var buy_potion: Button = _find(town, "ShopBuyButton_potion_hp")
	check(buy_potion != null and buy_potion.text.contains("체력 물약") and buy_potion.text.contains("80"), "Shop lists 체력 물약 for 80 G")
	var gold_before_shop: int = gs.active_gold()
	var potion_count_before: int = 0
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			potion_count_before = int(item.get("count", 0))
	await _tap_control(buy_potion)
	check(gs.active_gold() == gold_before_shop - 80, "Buying 체력 물약 deducts 80 G (gold=%d)" % gs.active_gold())
	var potion_count: int = 0
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			potion_count = int(item.get("count", 0))
	check(potion_count == potion_count_before + 1, "Purchased 체력 물약 stacks by 1 (x%d → x%d)" % [potion_count_before, potion_count])
	check(npc_status.text.contains("구매 완료"), "Shop status confirms the purchase (%s)" % npc_status.text)
	check(gold_label.text.contains("4,920"), "HUD gold counter updates after purchase (%s)" % gold_label.text)
	# 상점 = 소모품 + 상점 전용 기본 장비(Lv.1·Lv.5)만. 고급/희귀/유니크/전설 드랍 장비는 팔지 않는다.
	var buy_starter: Button = _find(town, "ShopBuyButton_starter_sword")
	var buy_steel: Button = _find(town, "ShopBuyButton_steel_sword")
	check(buy_starter != null and buy_starter.text.contains("초보자의 검") and buy_starter.text.contains("요구 레벨 Lv.1"), "Shop lists Lv.1 starter gear with 요구 레벨 Lv.1 (%s)" % (buy_starter.text if buy_starter != null else "<null>"))
	check(buy_starter != null and buy_starter.get_theme_color("font_color") == gs.ITEM_GRADE_COLORS["normal"], "Shop starter gear name uses the default white/ivory normal color")
	check(buy_steel != null and buy_steel.text.contains("강철 검") and buy_steel.text.contains("요구 레벨 Lv.5"), "Shop lists Lv.5 basic gear with 요구 레벨 Lv.5 (%s)" % (buy_steel.text if buy_steel != null else "<null>"))
	check(buy_steel != null and buy_steel.get_theme_color("font_color") == Color(1.0, 0.42, 0.42, 1.0), "Shop gear above the player's level is highlighted red")
	check(_find(town, "ShopBuyButton_knight_longsword") == null and _find(town, "ShopBuyButton_iron_helmet") == null and _find(town, "ShopBuyButton_ruby_ring") == null and _find(town, "ShopBuyButton_iron_kite_shield") == null, "Shop does NOT sell Lv.10 uncommon drop-exclusive equipment")
	var shop_bad_tier: Array = []
	var shop_tiers_seen: Dictionary = {}
	var shop_gear_count: int = 0
	for shop_id in gs.SHOP_ITEM_IDS:
		if gs.is_stackable(str(shop_id)):
			continue
		shop_gear_count += 1
		shop_tiers_seen[gs.item_req_level(str(shop_id))] = true
		if gs.item_grade(str(shop_id)) != "normal" or not [1, 5, 10, 20, 30, 40, 48].has(gs.item_req_level(str(shop_id))):
			shop_bad_tier.append(str(shop_id))
	check(shop_bad_tier.is_empty() and shop_gear_count == 60 and shop_tiers_seen.size() == 4 and shop_tiers_seen.has(1) and shop_tiers_seen.has(5) and shop_tiers_seen.has(10) and shop_tiers_seen.has(20), "v16: Town Shop sells 60 normal pieces = 5 slots × 3 classes × Lv.1·5·10·20 (count %d · tiers %d · bad %s)" % [shop_gear_count, shop_tiers_seen.size(), str(shop_bad_tier)])
	var shop_offhand_or_high: Array = []
	for shop_id2 in gs.SHOP_ITEM_IDS:
		if gs.is_stackable(str(shop_id2)):
			continue
		var s_info2: Dictionary = gs.item_info(str(shop_id2))
		if str(s_info2.get("slot", "")) == "offhand" or gs.item_req_level(str(shop_id2)) >= 30:
			shop_offhand_or_high.append(str(shop_id2))
	check(shop_offhand_or_high.is_empty(), "v16: No offhand and no Lv.30/40/48 gear is sold in the Town Shop — bad: %s" % str(shop_offhand_or_high))
	check(not gs.SHOP_ITEM_IDS.has("oak_shield") and not gs.SHOP_ITEM_IDS.has("leather_quiver") and not gs.SHOP_ITEM_IDS.has("apprentice_orb") and not gs.SHOP_ITEM_IDS.has("warrior_shield_20") and not gs.SHOP_ITEM_IDS.has("warrior_sword_30") and not gs.SHOP_ITEM_IDS.has("warrior_sword_40") and not gs.SHOP_ITEM_IDS.has("warrior_sword_48"), "v16: Offhand (방패·화살통·보주) and Lv.30·40·48 gear are removed from SHOP_ITEM_IDS")
	check(not gs.SHOP_ITEM_IDS.has("copper_ring") and not gs.SHOP_ITEM_IDS.has("silver_ring") and not gs.SHOP_ITEM_IDS.has("ruby_ring") and not gs.SHOP_ITEM_IDS.has("wood_necklace") and not gs.SHOP_ITEM_IDS.has("bronze_necklace") and not gs.SHOP_ITEM_IDS.has("silver_pendant") and not gs.SHOP_ITEM_IDS.has("leather_belt") and not gs.SHOP_ITEM_IDS.has("sturdy_belt") and not gs.SHOP_ITEM_IDS.has("battle_belt"), "v14: Accessories (ring · necklace · belt) are crafting-only — not in SHOP_ITEM_IDS")
	# 가방 아이템 팔기 (구매가의 50%) — 체력 물약 1개 판매 → +40 G
	var sell_potion_btn: Button = _find(town, "ShopSellButton_%d" % hp_uid)
	check(sell_potion_btn != null and sell_potion_btn.text.contains("체력 물약") and sell_potion_btn.text.contains("40"), "Shop sell list offers 체력 물약 for its 50%% value (%s)" % (sell_potion_btn.text if sell_potion_btn != null else "<null>"))
	sell_potion_btn.pressed.emit()
	await _wait(3)
	check(gs.active_gold() == gold_before_shop - 80 + 40, "Selling 체력 물약 adds 40 G (gold=%d)" % gs.active_gold())
	check(npc_status.text.contains("판매 완료"), "Shop status confirms the sale (%s)" % npc_status.text)
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "NpcDialogCloseButton closes the dialog")

	# 대장장이용 추가 장비 (강화 UI 검증)
	check(gs.grant_item("steel_sword", 1), "grant steel_sword for blacksmith UI")
	var smith_steel_uid: int = -1
	var smith_cloth_uid: int = -1
	for item in gs.active_inventory():
		var s_iid: String = str(item.get("id", ""))
		if s_iid == "steel_sword":
			smith_steel_uid = int(item.get("uid", -1))
		elif s_iid == "cloth_hat":
			smith_cloth_uid = int(item.get("uid", -1))

	await _tap_actor(town, npc_smith)
	check(npc_dialog.visible and npc_title.text.contains("대장장이"), "Tapping 대장장이 opens the enhancement dialog")
	check(npc_body.text.contains("강화") and npc_body.text.contains("안전") and npc_body.text.contains("증발"), "대장장이 dialog previews the enhancement rules")
	check(npc_body.text.contains("+1~+4강 100%") and npc_body.text.contains("+5강 30%") and npc_body.text.contains("+6강 15%") and npc_body.text.contains("+7강 이상 10%"), "대장장이 dialog shows exact armor enhancement rates (%s)" % npc_body.text)
	check(npc_body.text.contains("+1~+6강 100%") and npc_body.text.contains("+7강 30%") and npc_body.text.contains("+8강 15%") and npc_body.text.contains("+9강 이상 10%"), "대장장이 dialog shows exact weapon enhancement rates (%s)" % npc_body.text)
	var smith_weapon_btn: Button = _find(town, "SmithItemButton_equip_weapon")
	var smith_detail: Label = _find(town, "SmithDetailLabel")
	var smith_enhance_btn: Button = _find(town, "SmithEnhanceButton")
	check(smith_weapon_btn != null and smith_weapon_btn.text.contains("초보자의 검") and smith_weapon_btn.text.contains("성공률 100%") and smith_weapon_btn.text.contains("(안전)"), "Smith list shows the equipped weapon with 100%% safe rate (%s)" % (smith_weapon_btn.text if smith_weapon_btn != null else "<null>"))
	check(smith_detail != null and smith_detail.visible and smith_enhance_btn != null and smith_enhance_btn.disabled, "Smith detail/enhance button start disabled until an item is selected")
	var attack_before_smith: float = gs.character_attack_power(gs.active_character())
	await _tap_control(smith_weapon_btn)
	check(smith_detail.text.contains("성공 확률: 100%") and smith_detail.text.contains("안전 구간"), "Selecting a safe target shows exact 100%% chance and no destruction warning (%s)" % smith_detail.text)
	check(not smith_enhance_btn.disabled and smith_enhance_btn.text == "강화하기 (+0 → +1)", "Enhance button shows the target level (+0 → +1) (%s)" % smith_enhance_btn.text)
	await _tap_control(smith_enhance_btn)
	await _wait(3)
	var weapon_after_smith = gs.active_equipment().get("weapon")
	check(weapon_after_smith != null and int(weapon_after_smith.get("enhance", 0)) == 1, "Safe weapon enhancement succeeds on the equipped weapon (+1)")
	check(npc_status.text.contains("강화 성공") and npc_status.text.contains("100%"), "Smith status confirms the success with the rate (%s)" % npc_status.text)
	check(is_equal_approx(gs.character_attack_power(gs.active_character()), attack_before_smith - 4.0 + gs.item_effective_value(weapon_after_smith, "atk")), "Weapon +1 applies TWOM +11%% scaling (4 → %.1f) (%.1f → %.1f)" % [gs.item_effective_value(weapon_after_smith, "atk"), attack_before_smith, gs.character_attack_power(gs.active_character())])
	var smith_weapon_btn2: Button = _find(town, "SmithItemButton_equip_weapon")
	check(smith_weapon_btn2 != null and smith_weapon_btn2.text.contains("+1 초보자의 검") and smith_weapon_btn2.text.contains("성공률 100%"), "Smith list reflects the enhanced name +1 초보자의 검 (%s)" % (smith_weapon_btn2.text if smith_weapon_btn2 != null else "<null>"))
	# 위험 구간 — 무기 +6 → +7 (30% · 실패 시 증발) 경고 표시 후 실패 시 파괴
	for item in gs.active_inventory():
		if int(item.get("uid", 0)) == smith_steel_uid:
			item["enhance"] = 6
	town._open_npc_dialog("smith")
	await _wait(2)
	var smith_steel_btn: Button = _find(town, "SmithItemButton_bag_%d" % smith_steel_uid)
	check(smith_steel_btn != null and smith_steel_btn.text.contains("성공률 30%") and smith_steel_btn.text.contains("실패 시 증발"), "Smith list warns weapon +6 → +7 has 30%% chance and destroys on failure (%s)" % (smith_steel_btn.text if smith_steel_btn != null else "<null>"))
	smith_steel_btn.pressed.emit()
	await _wait(1)
	smith_detail = _find(town, "SmithDetailLabel")
	smith_enhance_btn = _find(town, "SmithEnhanceButton")
	check(smith_detail.text.contains("성공 확률: 30%") and smith_detail.text.contains("⚠ 실패 시 장비가 파괴(증발)됩니다!"), "Smith detail shows exact 30%% chance and destruction warning before enhancing (%s)" % smith_detail.text)
	check(smith_enhance_btn.text.contains("+6 → +7"), "Enhance button shows +6 → +7 for the risky target (%s)" % smith_enhance_btn.text)
	gs.set_enhance_roll_override(0.99)
	smith_enhance_btn.pressed.emit()
	await _wait(3)
	check(gs.find_item_index(gs.active_inventory(), smith_steel_uid) < 0, "Failed +7 weapon enhancement evaporates the steel_sword")
	check(npc_status.text.contains("증발") and npc_status.text.contains("강화 실패"), "Smith status reports the evaporated weapon (%s)" % npc_status.text)
	gs.set_enhance_roll_override(-1.0)
	# 방어구 +4 → +5 (30%) 위험 경고 확인
	for item in gs.active_inventory():
		if int(item.get("uid", 0)) == smith_cloth_uid:
			item["enhance"] = 4
	town._open_npc_dialog("smith")
	await _wait(2)
	var smith_cloth_btn: Button = _find(town, "SmithItemButton_bag_%d" % smith_cloth_uid)
	check(smith_cloth_btn != null and smith_cloth_btn.text.contains("성공률 30%") and smith_cloth_btn.text.contains("실패 시 증발"), "Smith list warns armor +4 → +5 has 30%% chance and destroys on failure (%s)" % (smith_cloth_btn.text if smith_cloth_btn != null else "<null>"))
	for item in gs.active_inventory():
		if int(item.get("uid", 0)) == smith_cloth_uid:
			item["enhance"] = 0
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "Closing 대장장이 dialog")

	# =====================================================================
	# 10-b) v14: 직업 전용 6부위 · normal 7티어 상점 · 장신구 제작 탭 · 장비 외형 오버레이
	# =====================================================================
	var v14_saved_level: int = int(gs.active_character().get("level", 1))
	var v14_saved_gold: int = int(gs.active_character().get("gold", 0))
	var v14_saved_inventory: Array = gs.active_inventory().duplicate(true)
	var v14_saved_equipment: Dictionary = gs.active_equipment().duplicate(true)
	var v14_saved_hp: int = int(gs.active_character().get("hp", 0))
	var v14_saved_mana: int = int(gs.active_character().get("mana", 0))

	# (1) 6개 전투 부위(무기·보조·투구·갑옷·장갑·신발) 모두 직업 전용 — 다른 직업은 착용 불가
	var v14_combat_slots: Array = ["weapon", "offhand", "helmet", "armor", "gloves", "boots"]
	for cls in ["warrior", "ranger", "mage"]:
		var probe_ch: Dictionary = {"class": cls, "level": 50, "equipment": {}}
		for slot_key in v14_combat_slots:
			var sample_id: String = ""
			for iid in gs.ITEM_INFO.keys():
				var info_x: Dictionary = gs.ITEM_INFO[iid]
				if gs.is_equipment_item(str(iid)) and str(info_x.get("slot", "")) == slot_key and str(info_x.get("class", "")) == cls and gs.item_grade(str(iid)) == "normal" and int(info_x.get("req_level", 0)) == 20:
					sample_id = str(iid)
					break
			check(sample_id != "" and str(gs.ITEM_INFO[sample_id].get("class", "")) == cls, "v14: %s has a class-exclusive normal Lv.20 %s (%s)" % [cls, slot_key, sample_id])
		var other_cls: String = "ranger" if cls != "ranger" else "warrior"
		var wrong_blocked: bool = true
		for slot_key in v14_combat_slots:
			var wrong_id: String = ""
			for iid in gs.ITEM_INFO.keys():
				var info_w: Dictionary = gs.ITEM_INFO[iid]
				if gs.is_equipment_item(str(iid)) and str(info_w.get("slot", "")) == slot_key and str(info_w.get("class", "")) == other_cls and gs.item_grade(str(iid)) == "normal" and int(info_w.get("req_level", 0)) == 20:
					wrong_id = str(iid)
					break
			if wrong_id == "" or not gs.equip_block_reason(wrong_id, probe_ch).contains("착용할 수 없습니다"):
				wrong_blocked = false
		check(wrong_blocked, "v14: %s cannot equip any of the other class's 6 combat gear slots (명확한 직업 제한 메시지)" % cls)
	# 모든 상점·드랍 전투 장비에 class 필드가 있다
	var v14_missing_class: Array = []
	for iid in gs.ITEM_INFO.keys():
		var info_c: Dictionary = gs.ITEM_INFO[iid]
		if not gs.is_equipment_item(str(iid)):
			continue
		if not v14_combat_slots.has(str(info_c.get("slot", ""))):
			continue
		if str(info_c.get("class", "")) == "":
			v14_missing_class.append(str(iid))
	check(v14_missing_class.is_empty(), "v14: Every combat gear item (weapon/offhand/helmet/armor/gloves/boots) has a class requirement — bad: %s" % str(v14_missing_class))

	# (2) 상점: 직업 필터 · normal Lv.1·5·10·20 섹션 · 보조/장신구/Lv.30+ 미판매
	await _tap_actor(town, npc_shop)
	await _wait(1)
	var v14_missing_sections: Array = []
	for req_tier in [1, 5, 10, 20]:
		if _find(town, "ShopSection_%d" % int(req_tier)) == null:
			v14_missing_sections.append(req_tier)
	check(v14_missing_sections.is_empty(), "v16: Shop lists normal tiers Lv.1·5·10·20 sections for the warrior (missing %s)" % str(v14_missing_sections))
	check(_find(town, "ShopSection_30") == null and _find(town, "ShopSection_40") == null and _find(town, "ShopSection_48") == null, "v16: Shop has no Lv.30/40/48 sections (field crafter / boss drop only)")
	var buy_sword_20: Button = _find(town, "ShopBuyButton_warrior_sword_20") as Button
	check(buy_sword_20 != null and buy_sword_20.text.contains("중갑 기사의 검") and buy_sword_20.text.contains("요구 레벨 Lv.20"), "v16: Shop lists the Lv.20 normal warrior weapon (ShopBuyButton_warrior_sword_20 · %s)" % (buy_sword_20.text if buy_sword_20 != null else "<null>"))
	check(_find(town, "ShopBuyButton_warrior_sword_30") == null and _find(town, "ShopBuyButton_warrior_sword_40") == null and _find(town, "ShopBuyButton_warrior_sword_48") == null, "v16: Shop does not sell Lv.30/40/48 gear (ShopBuyButton_warrior_sword_30/40/48 absent)")
	check(_find(town, "ShopBuyButton_oak_shield") == null and _find(town, "ShopBuyButton_warrior_shield_10") == null and _find(town, "ShopBuyButton_warrior_shield_20") == null, "v16: Offhand (방패) is not sold in the Town Shop — crafting only")
	check(_find(town, "ShopBuyButton_ranger_bow_20") == null and _find(town, "ShopBuyButton_mage_staff_1") == null, "v14: Shop only shows the player's own class (warrior) gear — other class gear hidden")
	check(_find(town, "ShopBuyButton_copper_ring") == null and _find(town, "ShopBuyButton_bronze_necklace") == null and _find(town, "ShopBuyButton_leather_belt") == null, "v14: Accessories are not sold in the Town Shop (crafting only)")
	check(int(gs.item_bonus("warrior_sword_10").get("atk", 0)) < int(gs.item_bonus("knight_longsword").get("atk", 0)) and int(gs.item_bonus("warrior_helm_10").get("def", 0)) < int(gs.item_bonus("iron_helmet").get("def", 0)), "v14: normal Lv.10 shop gear is strictly weaker than uncommon Lv.10 boss-drop gear")
	await _tap_control(npc_close)

	# (3) 대장장이 [제작] 탭 — 장신구 제작 (사냥터 재료 + 골드 소모)
	check(gs.grant_item("slime_gel", 5) and gs.grant_item("blue_gel", 2), "v14: grant slime_gel x5 + blue_gel x2 for the copper_ring recipe")
	var gold_before_craft: int = int(gs.active_character().get("gold", 0))
	var slime_before_craft: int = gs.inventory_item_count("slime_gel")
	var blue_before_craft: int = gs.inventory_item_count("blue_gel")
	await _tap_actor(town, npc_smith)
	check(_find(town, "SmithTabButton_enhance") != null and _find(town, "SmithTabButton_craft") != null, "v14: Blacksmith modal has 강화 and 제작 tabs")
	await _tap_control(_find(town, "SmithTabButton_craft"))
	check(town.smith_active_tab() == "craft", "v14: SmithTabButton_craft switches the blacksmith to the crafting tab (%s)" % town.smith_active_tab())
	var craft_btn: Button = _find(town, "CraftRecipeButton_copper_ring") as Button
	check(craft_btn != null and craft_btn.text.contains("구리 반지") and craft_btn.text.contains("슬라임 젤리 5/5") and craft_btn.text.contains("200 G"), "v14: Craft row shows the recipe name, material counts and gold cost (%s)" % (craft_btn.text if craft_btn != null else "<null>"))
	check(craft_btn != null and bool(craft_btn.get_meta("craftable", false)), "v14: copper_ring recipe is marked craftable when materials + gold suffice")
	for acc_id_recipe in ["copper_ring", "silver_ring", "ruby_ring", "wood_necklace", "bronze_necklace", "silver_pendant", "leather_belt", "sturdy_belt", "battle_belt"]:
		check(_find(town, "CraftRecipeButton_" + str(acc_id_recipe)) != null, "v14: Craft tab lists recipe %s" % str(acc_id_recipe))
	check(gs.CRAFT_RECIPES.size() == 63 and gs.craft_recipe("ruby_ring").get("grade", "") == "uncommon" and gs.craft_recipe("copper_ring").get("grade", "") == "normal", "v16: CRAFT_RECIPES has 63 recipes = 27 town (9 accessories + 18 offhand) + 18 field_30 + 18 field_40 (got %d)" % gs.CRAFT_RECIPES.size())
	for off_recipe_id in ["craft_oak_shield", "craft_sturdy_shield", "craft_warrior_shield_10", "craft_warrior_shield_20", "craft_warrior_offhand_u5", "craft_iron_kite_shield"]:
		var off_btn_craft: Button = _find(town, "CraftRecipeButton_" + str(off_recipe_id)) as Button
		check(off_btn_craft != null, "v16: Blacksmith [제작] lists warrior offhand recipe %s" % str(off_recipe_id))
	check(_find(town, "CraftRecipeButton_craft_leather_quiver") == null and _find(town, "CraftRecipeButton_craft_apprentice_orb") == null, "v16: Blacksmith [제작] hides other-class offhand recipes for the warrior")
	check(_find(town, "CraftRecipeButton_craft_30_warrior_sword_30") == null and _find(town, "CraftRecipeButton_craft_40_warrior_sword_40") == null, "v16: Lv.30/40 field recipes are not craftable at the Town Blacksmith")
	await _tap_control(craft_btn)
	await _wait(2)
	var crafted_ring_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "copper_ring":
			crafted_ring_uid = int(item.get("uid", -1))
	check(crafted_ring_uid > 0, "v14: Crafting copper_ring adds the ring item to the bag")
	check(gs.inventory_item_count("slime_gel") == slime_before_craft - 5 and gs.inventory_item_count("blue_gel") == blue_before_craft - 2, "v14: Crafting consumes monster materials (slime_gel -5 · blue_gel -2 → %d / %d)" % [gs.inventory_item_count("slime_gel"), gs.inventory_item_count("blue_gel")])
	check(int(gs.active_character().get("gold", 0)) == gold_before_craft - 200, "v14: Crafting deducts 200 G for copper_ring (gold %d → %d)" % [gold_before_craft, int(gs.active_character().get("gold", 0))])
	check(npc_status.text.contains("제작 완성") and npc_status.text.contains("구리 반지"), "v14: Craft status confirms 제작 완성 · 구리 반지 (%s)" % npc_status.text)
	var bag_size_before_fail: int = gs.active_inventory().size()
	var ruby_btn_craft: Button = _find(town, "CraftRecipeButton_ruby_ring") as Button
	check(ruby_btn_craft != null and not bool(ruby_btn_craft.get_meta("craftable", true)), "v14: ruby_ring recipe is not craftable without boss materials")
	await _tap_control(ruby_btn_craft)
	check(npc_status.text.contains("재료가 부족"), "v14: Crafting without materials shows a 재료가 부족 notice (%s)" % npc_status.text)
	check(gs.active_inventory().size() == bag_size_before_fail, "v14: A failed craft adds nothing to the bag")
	await _tap_control(npc_close)

	# (3-b) v16 보조무기 제작 (대장장이 [제작]) + Android 터치 스크롤 (모든 모달 ScrollContainer)
	check(gs.grant_item("slime_gel", 6), "v16: grant slime_gel for the Lv.1 offhand recipe")
	await _tap_actor(town, npc_smith)
	check(npc_dialog.visible and town.smith_active_tab() == "enhance", "v16: Blacksmith reopens on the enhance tab")
	await _tap_control(_find(town, "SmithTabButton_craft"))
	var smith_scroll_ui_0: ScrollContainer = _find(town, "NpcDialogScroll") as ScrollContainer
	check(smith_scroll_ui_0 != null and bool(smith_scroll_ui_0.get_meta("touch_scroll_ready", false)), "v16 scroll: NpcDialogScroll is set up for touch scroll")
	check(smith_scroll_ui_0 != null and smith_scroll_ui_0.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and smith_scroll_ui_0.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and not smith_scroll_ui_0.follow_focus, "v16 scroll: NpcDialogScroll has horizontal DISABLED · vertical AUTO · follow_focus off")
	check(smith_scroll_ui_0 != null and smith_scroll_ui_0.mouse_filter == Control.MOUSE_FILTER_PASS and _scroll_containers_pass(smith_scroll_ui_0), "v16 scroll: NpcDialogScroll and its child containers use MOUSE_FILTER_PASS")
	check(_find(town, "NpcDialogList") != null and (_find(town, "NpcDialogList") as Control).mouse_filter == Control.MOUSE_FILTER_PASS, "v16 scroll: NpcDialogList container is MOUSE_FILTER_PASS")
	# 보조 레시피는 장신구 9개 아래에 있다 — 터치 드래그로 스크롤해서 보이는지 확인
	var smith_gold_before_drag: int = int(gs.active_character().get("gold", 0))
	var smith_slime_before_drag: int = gs.inventory_item_count("slime_gel")
	var smith_scroll_start: int = smith_scroll_ui_0.scroll_vertical
	await _drag_scroll_up(smith_scroll_ui_0, 16, 24.0)
	check(smith_scroll_ui_0.scroll_vertical > smith_scroll_start, "v16 scroll: Dragging up on the Smith [제작] list scrolls it (scroll_vertical %d → %d)" % [smith_scroll_start, smith_scroll_ui_0.scroll_vertical])
	check(int(gs.active_character().get("gold", 0)) == smith_gold_before_drag and gs.inventory_item_count("slime_gel") == smith_slime_before_drag, "v16 scroll: Drag-scrolling does NOT trigger an accidental craft on the recipe button row")
	var off_craft_btn: Button = _find(town, "CraftRecipeButton_craft_oak_shield") as Button
	check(off_craft_btn != null and off_craft_btn.text.contains("나무 방패") and off_craft_btn.text.contains("슬라임 젤리") and bool(off_craft_btn.get_meta("craftable", false)), "v16: Craft tab offers the craftable Lv.1 나무 방패 offhand recipe (%s)" % (off_craft_btn.text if off_craft_btn != null else "<null>"))
	check(off_craft_btn != null and smith_scroll_ui_0.get_global_rect().intersects(off_craft_btn.get_global_rect()), "v16 scroll: After dragging, the 나무 방패 offhand recipe row is inside the visible scroll window")
	var off_gold_before: int = int(gs.active_character().get("gold", 0))
	var off_slime_before: int = gs.inventory_item_count("slime_gel")
	var oak_before: int = gs.inventory_item_count("oak_shield")
	await _tap_control(off_craft_btn)
	await _wait(2)
	check(gs.inventory_item_count("oak_shield") == oak_before + 1 and gs.inventory_item_count("slime_gel") == off_slime_before - 4, "v16: Crafting craft_oak_shield adds 나무 방패 to the bag and consumes 4 slime_gel")
	check(int(gs.active_character().get("gold", 0)) == off_gold_before - 100, "v16: Crafting craft_oak_shield deducts 100 G")
	check(npc_status.text.contains("제작 완성") and npc_status.text.contains("나무 방패"), "v16: Blacksmith status confirms 나무 방패 제작 완성 (%s)" % npc_status.text)
	var oak_uid_ui: int = -1
	for item_o in gs.active_inventory():
		if str(item_o.get("id", "")) == "oak_shield":
			oak_uid_ui = int(item_o.get("uid", -1))
	check(oak_uid_ui > 0 and gs.equip_item(oak_uid_ui) and str(gs.active_equipment().get("offhand", {}).get("id", "")) == "oak_shield", "v16: Crafted 나무 방패 equips into the warrior 방패 slot")
	# 거래 고르기 목록이 스크롤될 만큼 가방에 아이템이 있도록 몇 개 더 넣어 둔다
	check(gs.grant_item("leather_shoes", 1) and gs.grant_item("wood_necklace", 1) and gs.grant_item("leather_belt", 1), "v16: grant 3 extra bag items so the Trade picker overflows and scrolls")

	await _tap_control(npc_close)

	# --- Android 터치 스크롤: 잡화상인 Shop (NpcDialogScroll) ---
	await _tap_actor(town, npc_shop)
	await _wait(1)
	var shop_scroll: ScrollContainer = _find(town, "NpcDialogScroll") as ScrollContainer
	check(shop_scroll != null and bool(shop_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(shop_scroll), "v16 scroll: Shop NpcDialogScroll is touch-scroll ready and children are PASS")
	var shop_vertical_before: int = shop_scroll.scroll_vertical
	var shop_gold_before_drag: int = int(gs.active_character().get("gold", 0))
	await _drag_scroll_up(shop_scroll, 10, 24.0)
	check(shop_scroll.scroll_vertical > shop_vertical_before, "v16 scroll: Dragging up on the Shop list scrolls it (scroll_vertical %d → %d)" % [shop_vertical_before, shop_scroll.scroll_vertical])
	check(int(gs.active_character().get("gold", 0)) == shop_gold_before_drag, "v16 scroll: Drag-scrolling on the Shop list does NOT buy an item")
	await _tap_control(npc_close)

	# --- Android 터치 스크롤: 거래소 Exchange (NpcDialogScroll) ---
	town._open_npc_dialog("exchange")
	await _wait(2)
	var exchange_scroll: ScrollContainer = _find(town, "NpcDialogScroll") as ScrollContainer
	check(npc_dialog.visible and _find(town, "NpcDialogList").get_child_count() >= 10 and bool(exchange_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(exchange_scroll), "v16 scroll: Exchange dialog lists preview items in a touch-scroll-ready NpcDialogScroll")
	var exchange_vertical_before: int = exchange_scroll.scroll_vertical
	await _drag_scroll_up(exchange_scroll, 10, 22.0)
	check(exchange_scroll.scroll_vertical > exchange_vertical_before, "v16 scroll: Dragging up on the Exchange list scrolls it (scroll_vertical %d → %d)" % [exchange_vertical_before, exchange_scroll.scroll_vertical])
	await _tap_control(npc_close)

	# --- Android 터치 스크롤: MenuModal 탭 (가방 · 스탯 · 도감 · 안내/설정) ---
	await _tap_control(menu_button)
	await _wait(1)
	check(menu_modal.visible, "v16 scroll: Menu modal opens for the scroll test")
	var bag_scroll_ui: ScrollContainer = _find(town, "BagScroll") as ScrollContainer
	check(bag_scroll_ui != null and bool(bag_scroll_ui.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(bag_scroll_ui), "v16 scroll: Menu 가방 BagScroll is touch-scroll ready with PASS child containers")
	var bag_scroll_before: int = bag_scroll_ui.scroll_vertical
	await _drag_scroll_up(bag_scroll_ui, 10, 22.0)
	if bag_scroll_ui.get_v_scroll_bar().max_value > bag_scroll_ui.get_v_scroll_bar().page + 1.0:
		check(bag_scroll_ui.scroll_vertical > bag_scroll_before, "v16 scroll: Dragging up on the 메뉴 가방 grid scrolls it (scroll_vertical %d → %d)" % [bag_scroll_before, bag_scroll_ui.scroll_vertical])
	else:
		check(true, "v16 scroll: Menu 가방 grid fits without overflow (BagScroll ready but nothing to scroll)")
	# 가방 탭에서 드래그해도 아이템 선택(정보 패널)이 바뀌지 않는다 — 선택 전 상태 확인
	check(not (town._bag_selected_item() as Dictionary).has("source"), "v16 scroll: Bag drag did not accidentally select a bag item")
	await _tap_control(_find(town, "MenuTab_stats"))
	await _wait(1)
	var stats_scroll: ScrollContainer = _find(town, "StatsScroll") as ScrollContainer
	check(stats_scroll != null and bool(stats_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(stats_scroll), "v16 scroll: Menu 스탯 StatsScroll is touch-scroll ready with PASS child containers")
	await _tap_control(_find(town, "MenuTab_codex"))
	await _wait(1)
	var codex_scroll_ui: ScrollContainer = _find(town, "TownCodexScroll") as ScrollContainer
	check(codex_scroll_ui != null and bool(codex_scroll_ui.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(codex_scroll_ui), "v16 scroll: Menu 도감 TownCodexScroll is touch-scroll ready with PASS child containers")
	await _tap_control(_find(town, "MenuTab_settings"))
	await _wait(1)
	var guide_scroll_ui: ScrollContainer = _find(town, "GuideScroll") as ScrollContainer
	check(guide_scroll_ui != null and bool(guide_scroll_ui.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(guide_scroll_ui), "v16 scroll: Menu 안내·설정 GuideScroll is touch-scroll ready with PASS child containers")
	var guide_vertical_before: int = guide_scroll_ui.scroll_vertical
	await _drag_scroll_up(guide_scroll_ui, 10, 22.0)
	check(guide_scroll_ui.scroll_vertical > guide_vertical_before, "v16 scroll: Dragging up on the 안내·설정 guide scrolls it (scroll_vertical %d → %d)" % [guide_vertical_before, guide_scroll_ui.scroll_vertical])
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "v16 scroll: Menu closes after the scroll tests")

	# (4) 장비 외형 오버레이 — Lv.5(0) → Lv.10(1) → Lv.20(2) → Lv.30+(3) 티어 상승
	gs.active_character()["level"] = 48
	var player_actor = town.player_actor()
	town._refresh_hud()
	check(player_actor != null and player_actor.equipment_visual_tier() >= 0, "v14: TownActor carries an equipment visual summary from equipped gear (tier %d)" % (player_actor.equipment_visual_tier() if player_actor != null else -9))
	var tier_expect: Array = [["steel_sword", 0, "Lv.5"], ["warrior_sword_10", 1, "Lv.10"], ["warrior_sword_20", 2, "Lv.20"], ["warrior_sword_30", 3, "Lv.30+"]]
	for step_t in tier_expect:
		var tid: String = str(step_t[0])
		check(gs.grant_item(tid, 1), "v14: grant %s" % tid)
		var tuid: int = -1
		for item in gs.active_inventory():
			if str(item.get("id", "")) == tid:
				tuid = int(item.get("uid", -1))
		check(gs.equip_item(tuid), "v14: equip %s at Lv.48" % tid)
		town._refresh_hud()
		check(int(player_actor.equip_visual.get("weapon", -1)) == int(step_t[1]), "v14: equipping %s (%s) sets TownActor weapon overlay tier to %d (got %s)" % [tid, str(step_t[2]), int(step_t[1]), str(player_actor.equip_visual.get("weapon", -1))])
	for equip_id in ["warrior_armor_20", "warrior_helm_20", "warrior_shield_20"]:
		check(gs.grant_item(equip_id, 1), "v14: grant %s" % equip_id)
		var euid: int = -1
		for item in gs.active_inventory():
			if str(item.get("id", "")) == equip_id:
				euid = int(item.get("uid", -1))
		check(gs.equip_item(euid), "v14: equip %s" % equip_id)
	town._refresh_hud()
	check(int(player_actor.equip_visual.get("armor", -1)) == 2 and int(player_actor.equip_visual.get("helmet", -1)) == 2 and int(player_actor.equip_visual.get("offhand", -1)) == 2, "v14: Lv.20 armor/helmet/shield show tier-2 overlays (%s)" % str(player_actor.equip_visual))
	check(player_actor.equipment_visual_tier() == 3, "v14: max overlay tier reflects the Lv.30+ weapon (3)")
	town._refresh_bag_modal()
	check(int(town._bag_portrait.equip_visual.get("armor", -1)) == 2 and int(town._bag_portrait.equip_visual.get("weapon", -1)) == 3, "v14: 9-slot equipment center portrait shows the same overlay tiers (%s)" % str(town._bag_portrait.equip_visual))
	# 프레즌스 char_data 의 equip_visual — 실제 온라인 접속자 외형 표시
	var equip_payloads: Array = _online_player_payloads()
	for payload_x in equip_payloads:
		if str(payload_x.get("account_id", "")) == "acc_harin":
			payload_x["equip_visual"] = {"class": "ranger", "weapon": 3, "offhand": 2, "helmet": 2, "armor": 3}
	town._apply_online_players(equip_payloads)
	await _wait(1)
	var harin_actor = town.other_player_actor("acc_harin")
	check(harin_actor != null and int(harin_actor.equip_visual.get("weapon", -1)) == 3 and int(harin_actor.equip_visual.get("armor", -1)) == 3 and harin_actor.equipment_visual_tier() == 3, "v14: online player equip_visual from presence char_data renders on their TownActor (%s)" % (str(harin_actor.equip_visual) if harin_actor != null else "<null>"))
	var presence_cd: Dictionary = town._presence_char_data(gs.active_character())
	check(typeof(presence_cd.get("equip_visual", null)) == TYPE_DICTIONARY and int(presence_cd["equip_visual"].get("weapon", -1)) == 3 and int(presence_cd["equip_visual"].get("armor", -1)) == 2, "v14: _presence_char_data includes the lightweight equip_visual summary (%s)" % str(presence_cd.get("equip_visual", null)))

	# --- v15: AI 도트 장비 PNG 레이어(갑옷·투구·보조·무기) + 맨손·속옷 기본 바디 ---
	# 1) 3직업 × 4부위 × 4티어 × 남/여 = 96개 레이어 PNG 가 모두 128×128 텍스처로 로드되고 티어끼리 서로 다르다
	# EquipmentVisual.gd 는 GameSession 오토로드를 참조하므로 런타임에 로드한다 (테스트 스크립트 컴파일 시점 오토로드 미등록 방지)
	var v15_ev: Script = load("res://scripts/EquipmentVisual.gd")
	var v15_layers_ok: bool = true
	var v15_checked: int = 0
	var v15_nonempty_ok: bool = true
	for v15_class in ["warrior", "ranger", "mage"]:
		for v15_slot in ["armor", "helmet", "weapon", "offhand"]:
			var v15_tier_textures: Array = []
			for v15_tier in range(4):
				for v15_gender in ["male", "female"]:
					var v15_path: String = v15_ev.texture_path_for(str(v15_slot), str(v15_class), v15_tier, str(v15_gender))
					var v15_tex: Texture2D = v15_ev.texture_for(str(v15_slot), str(v15_class), v15_tier, str(v15_gender))
					if v15_path == "" or v15_tex == null or v15_tex.get_size() != Vector2(128.0, 128.0):
						v15_layers_ok = false
					else:
						var v15_img: Image = v15_tex.get_image()
						if v15_img == null or v15_img.get_used_rect().size.x <= 0 or not v15_img.detect_alpha():
							v15_nonempty_ok = false
					v15_checked += 1
				var v15_male_tex: Texture2D = v15_ev.texture_for(str(v15_slot), str(v15_class), v15_tier, "male")
				if v15_male_tex != null and v15_tier_textures.has(v15_male_tex):
					v15_layers_ok = false
				if v15_male_tex != null:
					v15_tier_textures.append(v15_male_tex)
	check(v15_layers_ok and v15_checked == 96, "v15: all 96 equipment layer PNGs (3 classes × 4 slots × 4 tiers × 2 genders) load as distinct 128x128 textures (checked %d)" % v15_checked)
	check(v15_nonempty_ok, "v15: every equipment layer PNG has transparent pixels + drawn pixels (real transparent pixel-art sprite)")
	var v15_base_m: Texture2D = load("res://assets/sprites/base_male_underwear.png")
	var v15_base_f: Texture2D = load("res://assets/sprites/base_female_underwear.png")
	check(v15_base_m != null and v15_base_m.get_size() == Vector2(128.0, 128.0) and v15_base_f != null and v15_base_f.get_size() == Vector2(128.0, 128.0), "v15: base_male_underwear / base_female_underwear are 128x128 base bodies")
	# 2) 맨손: weapon 슬롯을 비우면 무기 레이어를 그리지 않는다 (무기 텍스처 없음)
	var v15_player = town.player_actor()
	check(v15_player != null and v15_ev.has_weapon(v15_player.equip_visual) and v15_ev.has_armor(v15_player.equip_visual), "v15: player starts with weapon + armor layers visible (%s)" % str(v15_player.equip_visual))
	var v15_layers_before: Array = v15_ev.layers_for(str(v15_player.class_id), v15_player.equip_visual, v15_player.gender)
	var v15_slots_before: Array = v15_layers_before.map(func(l): return str(l["slot"]))
	check(v15_slots_before.has("weapon") and v15_slots_before.has("armor") and v15_slots_before.has("helmet") and v15_slots_before.has("offhand"), "v15: fully equipped player draws weapon + armor + helmet + offhand PNG layers (%s)" % str(v15_slots_before))
	check(gs.unequip_slot("weapon"), "v15: unequip weapon succeeds")
	town._refresh_hud()
	var v15_layers_no_weapon: Array = v15_ev.layers_for(str(v15_player.class_id), v15_player.equip_visual, v15_player.gender)
	var v15_slots_no_weapon: Array = v15_layers_no_weapon.map(func(l): return str(l["slot"]))
	check(not v15_ev.has_weapon(v15_player.equip_visual) and not v15_slots_no_weapon.has("weapon"), "v15: unequipping weapon → unarmed (no weapon texture/overlay drawn) (%s)" % str(v15_slots_no_weapon))
	check(v15_layers_no_weapon.size() == v15_layers_before.size() - 1, "v15: unequipping weapon removes exactly the weapon layer")
	# 3) 속옷 기본 바디: armor 슬롯을 비우면 갑옷 레이어가 사라지고 속옷 기본 바디가 드러난다
	check(gs.unequip_slot("armor"), "v15: unequip armor succeeds")
	town._refresh_hud()
	var v15_layers_no_armor: Array = v15_ev.layers_for(str(v15_player.class_id), v15_player.equip_visual, v15_player.gender)
	var v15_slots_no_armor: Array = v15_layers_no_armor.map(func(l): return str(l["slot"]))
	check(not v15_ev.has_armor(v15_player.equip_visual) and not v15_slots_no_armor.has("armor"), "v15: unequipping armor → no armor texture drawn (%s)" % str(v15_slots_no_armor))
	check(v15_player.base_sprite_name() == "base_male_underwear" and v15_player.base_sprite_name() == v15_ev.base_body_sprite_name(v15_player.gender), "v15: unequipping armor shows the underwear base body (%s)")
	check(gs.unequip_slot("helmet") and gs.unequip_slot("offhand"), "v15: unequip helmet and offhand succeed")
	town._refresh_hud()
	check(v15_ev.layers_for(str(v15_player.class_id), v15_player.equip_visual, v15_player.gender).is_empty(), "v15: fully unequipped player draws zero equipment layers — bare-hands underwear base body (%s)" % str(v15_player.equip_visual))
	# 4) 성별 기본 바디 이름 + 직업 매핑
	check(v15_ev.base_body_sprite_name("female") == "base_female_underwear" and v15_ev.base_body_sprite_name("male") == "base_male_underwear", "v15: base body sprite names map by gender (base_male_underwear / base_female_underwear)")
	check(v15_ev.resolve_class("", {"class": "ranger"}) == "ranger" and v15_ev.resolve_class("novice", {}) == "warrior", "v15: class resolution falls back from visual.class then warrior for novice")
	check(v15_ev.texture_path_for("armor", "warrior", 2, "female").ends_with("equip_armor_warrior_t2_female.png"), "v15: armor texture path is per class × tier × gender (%s)" % v15_ev.texture_path_for("armor", "warrior", 2, "female"))

	# --- v14 테스트용 상태 원복 (이후 거래 테스트에 영향 없게) ---
	gs.active_character()["level"] = v14_saved_level
	gs.active_character()["gold"] = v14_saved_gold
	gs.active_character()["inventory"] = v14_saved_inventory
	gs.active_character()["equipment"] = v14_saved_equipment
	gs.recompute_effective_vitals(gs.active_character(), false)
	gs.active_character()["hp"] = v14_saved_hp
	gs.active_character()["mana"] = v14_saved_mana
	town._refresh_hud()
	town._apply_online_players(_online_player_payloads())
	await _wait(1)

	await _tap_actor(town, npc_exchange)
	check(npc_dialog.visible and npc_title.text.contains("거래소 관리인"), "Tapping 거래소 관리인 opens the exchange preview dialog")
	check(npc_body.text.contains("거래소") and npc_body.text.contains("1:1 거래"), "거래소 관리인 dialog previews exchange and mentions 1:1 trade")
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "Closing 거래소 관리인 dialog")

	await _tap_actor(town, npc_portal)
	var field_map_modal: Control = _find(town, "FieldMapModal")
	check(field_map_modal != null and field_map_modal.visible, "Tapping 사냥터 포탈 opens the 사냥터 전체 지도 (FieldMapModal)")
	check(not npc_dialog.visible, "Portal tap no longer opens the old NPC notice dialog")
	var slime_card: Button = _find(town, "FieldRegionButton_slime")
	check(slime_card != null and not bool(slime_card.get_meta("locked", true)), "슬라임 서식지 region card is open/selectable")
	var slime_status: Label = _find(town, "RegionStatus_slime")
	check(slime_status != null and slime_status.text.contains("입장 가능"), "슬라임 서식지 card shows 입장 가능")
	check(_find(town, "FieldRegionButton_pig") != null and not bool((_find(town, "FieldRegionButton_pig") as Button).get_meta("locked", true)) and (_find(town, "RegionStatus_pig") as Label).text.contains("입장 가능"), "돼지 서식지 region card is open/selectable")
	check(_find(town, "FieldRegionButton_boar") != null and not bool((_find(town, "FieldRegionButton_boar") as Button).get_meta("locked", true)) and (_find(town, "RegionStatus_boar") as Label).text.contains("입장 가능"), "멧돼지 서식지 region card is open/selectable")
	check(gs.FIELD_REGIONS.size() == 12, "Field map holds 12 regions (6 chapters x 2)")
	var open_region_count: int = 0
	for region in gs.FIELD_REGIONS:
		if str(region["status"]) == "open":
			open_region_count += 1
	check(open_region_count == 3, "Field map has exactly 3 open regions: slime, pig, boar (got %d)" % open_region_count)
	for locked_id in ["skeleton", "lizard", "unknown_6", "unknown_12"]:
		var locked_card: Button = _find(town, "FieldRegionButton_" + locked_id)
		check(locked_card != null and bool(locked_card.get_meta("locked", false)), "%s region is locked (준비 중)" % locked_id)
		check(locked_card != null and (_find(town, "RegionStatus_" + locked_id) as Label).text.contains("준비 중"), "%s region card shows 준비 중" % locked_id)
	await _tap_control(_find(town, "FieldRegionButton_skeleton"))
	await _wait(2)
	check(field_map_modal.visible and town.field_map_status_text().contains("준비 중") and town.field_map_status_text().contains("해골 서식지"), "Tapping a locked region only shows a 준비 중 notice (%s)" % town.field_map_status_text())
	# --- v14: 일러스트 월드맵 + 지도 위 구역 핀 + 서브존 1·2·3 칩 ---
	var world_tex: TextureRect = _find(town, "WorldMapTexture") as TextureRect
	check(world_tex != null and world_tex.texture != null and world_tex.texture.resource_path.ends_with("world_map.png"), "v14: FieldMapModal displays the illustrated world_map.png texture")
	var map_view: Control = _find(town, "WorldMapView") as Control
	check(map_view != null and map_view.size.x >= 590.0 and map_view.size.y >= 590.0, "v14: WorldMapView is a large square map board (%s)" % (str(map_view.size) if map_view != null else "<null>"))
	var map_rect: Rect2 = map_view.get_global_rect() if map_view != null else Rect2()
	var pins_inside_map: bool = true
	for pin_region in gs.FIELD_REGIONS:
		var pin_btn: Button = _find(town, "FieldRegionButton_" + str(pin_region["id"])) as Button
		if pin_btn == null or not map_rect.has_point(pin_btn.get_global_rect().get_center()):
			pins_inside_map = false
	check(pins_inside_map, "v14: all 12 region pins are positioned on top of the world map area")
	var slime_pin: Button = _find(town, "FieldRegionButton_slime") as Button
	var boar_pin: Button = _find(town, "FieldRegionButton_boar") as Button
	check(slime_pin != null and boar_pin != null and boar_pin.get_global_rect().position.x > slime_pin.get_global_rect().position.x and absf(boar_pin.get_global_rect().position.y - slime_pin.get_global_rect().position.y) > 2.0, "v14: map pins follow their map_pos placements (boar sits to the right of slime)")
	var pig_pin: Button = _find(town, "FieldRegionButton_pig") as Button
	check(pig_pin != null and pig_pin.get_global_rect().position.x > slime_pin.get_global_rect().position.x and pig_pin.get_global_rect().position.y < boar_pin.get_global_rect().position.y, "v14: pig pin sits between slime and boar across the top row")
	for zone_region_id in ["slime", "pig", "boar"]:
		for n_zone in [1, 2, 3]:
			var chip_btn: Button = _find(town, "FieldZoneButton_%s_%d" % [str(zone_region_id), int(n_zone)]) as Button
			var chip_ok: bool = chip_btn != null and str(chip_btn.text) == str(n_zone) and str(chip_btn.get_meta("region_id", "")) == str(zone_region_id) and int(chip_btn.get_meta("zone", 0)) == int(gs.field_region(str(zone_region_id)).get("zone", 0)) + int(n_zone) - 1
			check(chip_ok, "v14: %s pin has a sub-zone %d quick button" % [str(zone_region_id), int(n_zone)])
	check(_find(town, "FieldZoneButton_skeleton_1") == null, "v14: locked region pin has no sub-zone chips")
	var skeleton_status_z: Label = _find(town, "RegionStatus_skeleton") as Label
	check(skeleton_status_z != null and skeleton_status_z.text.contains("🔒") and skeleton_status_z.text.contains("Lv.15~20"), "v14: locked region pin shows 🔒 Lv.15~20 (준비 중) (%s)" % (skeleton_status_z.text if skeleton_status_z != null else "<null>"))
	await _tap_control(_find(town, "FieldMapCancelButton"))
	check(not field_map_modal.visible, "Closing 사냥터 지도 modal with 닫기")

	# =====================================================================
	# 11) 다른 모험가 터치 → 메뉴(1:1 거래 신청 · 정보 보기) → 정보 보기
	# =====================================================================
	var partner = partners["acc_minsu"]
	await _tap_actor(town, partner)
	var player_menu: Control = _find(town, "PlayerMenu")
	var player_menu_title: Label = _find(town, "PlayerMenuTitle")
	var trade_request_button: Button = _find(town, "TradeRequestButton")
	var info_button: Button = _find(town, "InfoButton")
	check(player_menu != null and player_menu.visible, "Tapping another player opens the quick player menu")
	check(player_menu_title != null and player_menu_title.text.contains("온라인민수") and player_menu_title.text.contains("워리어"), "Player menu title shows 온라인민수 [워리어]")
	check(trade_request_button != null and trade_request_button.text == "1:1 거래 신청", "Player menu has 1:1 거래 신청 button")
	check(info_button != null and info_button.text == "정보 보기", "Player menu has 정보 보기 button")
	_check_tappable(trade_request_button, "TradeRequestButton")
	_check_tappable(info_button, "InfoButton")
	await _tap_control(info_button)
	var info_modal: Control = _find(town, "PlayerInfoModal")
	var info_body: Label = _find(town, "PlayerInfoBody")
	check(info_modal != null and info_modal.visible, "정보 보기 opens the player info modal")
	check(info_body.text.contains("6대 스탯") and info_body.text.contains("STR 15"), "Player info shows 온라인민수 stats (%s)" % info_body.text)
	var info_title: Label = _find(town, "PlayerInfoTitle")
	check(info_title != null and info_title.text.contains("온라인민수"), "Player info title shows 온라인민수")
	await _tap_control(_find(town, "PlayerInfoCloseButton"))
	check(not info_modal.visible, "PlayerInfoCloseButton closes info modal")

	# =====================================================================
	# 12) 1:1 거래 — 골드 입력 · 아이템 올리기 · 잠금 · 거래 확정 → GameSession 실제 교환
	# =====================================================================
	await _tap_actor(town, partner)
	check(player_menu.visible, "Player menu reopens on second tap")
	await _tap_control(trade_request_button)
	var trade_modal: Control = _find(town, "TradeModal")
	var trade_title: Label = _find(town, "TradeTitle")
	var my_gold_label: Label = _find(town, "TradeMyGoldLabel")
	var my_items_label: Label = _find(town, "TradeMyItemsLabel")
	var partner_gold_label: Label = _find(town, "TradePartnerGoldLabel")
	var partner_items_label: Label = _find(town, "TradePartnerItemsLabel")
	var gold_edit: LineEdit = _find(town, "TradeGoldEdit")
	var gold_button: Button = _find(town, "TradeGoldButton")
	var offer_button: Button = _find(town, "TradeOfferItemButton")
	var picker_panel: Control = _find(town, "TradeOfferPickerPanel")
	var status_label: Label = _find(town, "TradeStatusLabel")
	var lock_button: Button = _find(town, "TradeLockButton")
	var confirm_button: Button = _find(town, "TradeConfirmButton")
	check(trade_modal != null and trade_modal.visible, "1:1 거래 신청 opens the trade modal")
	check(trade_title != null and trade_title.text.contains("1:1 거래") and trade_title.text.contains("온라인민수"), "Trade modal title shows 1:1 거래 · 온라인민수")
	check(gold_button != null and gold_button.text == "골드 입력", "Trade modal has 골드 입력 button")
	check(offer_button != null and offer_button.text.contains("아이템 올리기"), "Trade modal has 아이템 올리기 button")
	check(lock_button != null and lock_button.text == "잠금(Lock)", "Trade modal has 잠금(Lock) button")
	check(confirm_button != null and confirm_button.text == "거래 확정(Confirm)", "Trade modal has 거래 확정(Confirm) button")
	check(confirm_button.disabled, "거래 확정(Confirm) disabled before lock")
	check(lock_button.disabled, "잠금(Lock) disabled while my offer is empty")
	check(partner_gold_label.text.contains("800"), "Partner offer shows 800 G (%s)" % partner_gold_label.text)
	check(partner_items_label.text.contains("강철 검"), "Partner offer shows 강철 검 (%s)" % partner_items_label.text)
	check(my_gold_label.text.contains("0 G") and my_items_label.text.contains("없음"), "My offer starts empty")

	# 잘못된 골드 입력 → 안내 메시지
	gold_edit.text = "abc"
	await _tap_control(gold_button)
	check(status_label.text.contains("숫자"), "Non-numeric gold input shows a validation message (%s)" % status_label.text)
	# 보유 골드 초과 입력 → 보유 골드로 제한
	gold_edit.text = "999999"
	await _tap_control(gold_button)
	check(int(town.trade_state()["my_gold"]) == gs.active_gold(), "Gold input above balance is clamped to owned gold")
	# 1,000 G 입력
	gold_edit.text = "1000"
	await _tap_control(gold_button)
	check(int(town.trade_state()["my_gold"]) == 1000, "골드 입력 sets my offered gold to 1000")
	check(my_gold_label.text.contains("1,000"), "My offer label shows 1,000 G (%s)" % my_gold_label.text)

	# 아이템 올리기 → 가방에서 무쇠 장갑 선택
	var glove_uid_2: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "iron_glove":
			glove_uid_2 = int(item.get("uid", -1))
	check(glove_uid_2 > 0, "무쇠 장갑 still in bag for trade")
	# v16: 고르기 목록(TradePickerScroll)이 확실히 넘치도록 가방 항목 2개 추가
	check(gs.grant_item("leather_cap", 1) and gs.grant_item("hunter_bow", 1), "v16: grant 2 extra bag items so the Trade picker scrolls")
	await _tap_control(offer_button)
	check(picker_panel.visible, "아이템 올리기 opens the bag item picker")
	var pick_button: Button = _find(town, "TradePickButton_%d" % glove_uid_2)
	check(pick_button != null and pick_button.text.contains("무쇠 장갑"), "Picker lists 무쇠 장갑 from my bag")
	# v17: 기본 지급 스킬북으로 가방 항목이 하나 늘어 무쇠 장갑이 스크롤 아래에 있을 수 있다 — 먼저 보이게 내린다.
	var trade_picker_scroll_peek: ScrollContainer = _find(town, "TradePickerScroll") as ScrollContainer
	if trade_picker_scroll_peek != null and pick_button != null:
		trade_picker_scroll_peek.ensure_control_visible(pick_button)
		await _wait(2)
	await _tap_control(pick_button)
	check((town.trade_state()["my_uids"] as Array).has(glove_uid_2), "Picking 무쇠 장갑 adds it to my offer")
	check(my_items_label.text.contains("무쇠 장갑"), "My offer label lists 무쇠 장갑 (%s)" % my_items_label.text)

	# v16 Android 터치 스크롤: TradeModal 아이템 고르기 목록 (TradePickerScroll)
	var trade_picker_scroll: ScrollContainer = _find(town, "TradePickerScroll") as ScrollContainer
	check(trade_picker_scroll != null and bool(trade_picker_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(trade_picker_scroll), "v16 scroll: TradeModal TradePickerScroll is touch-scroll ready with PASS child containers")
	trade_picker_scroll.scroll_vertical = 0
	await _wait(2)
	var trade_vertical_before: int = trade_picker_scroll.scroll_vertical
	var trade_uids_before_drag: Array = (town.trade_state()["my_uids"] as Array).duplicate()
	await _drag_scroll_up(trade_picker_scroll, 10, 22.0)
	check(trade_picker_scroll.scroll_vertical > trade_vertical_before, "v16 scroll: Dragging up on the Trade item picker scrolls it (scroll_vertical %d → %d)" % [trade_vertical_before, trade_picker_scroll.scroll_vertical])
	check((town.trade_state()["my_uids"] as Array) == trade_uids_before_drag, "v16 scroll: Drag-scrolling the Trade picker does NOT toggle an item offer (%s)" % str(town.trade_state()["my_uids"]))

	# 잠금(Lock) → 양쪽 잠금 · 거래 확정 활성화
	await _tap_control(lock_button)
	check(bool(town.trade_state()["locked"]) and bool(town.trade_state()["partner_locked"]), "잠금(Lock) locks my offer and the partner's")
	check(not confirm_button.disabled, "거래 확정(Confirm) enabled after both sides lock")
	check(status_label.text.contains("잠금"), "Status label explains both sides are locked")

	var partner_state: Dictionary = gs.partner_state("온라인민수")
	var my_gold_before: int = gs.active_gold()
	var partner_gold_before: int = int(partner_state.get("gold", 0))
	var my_inventory_before: Array = gs.active_inventory()
	var partner_inventory_before: Array = partner_state.get("inventory", [])
	check(gs.find_item_index(my_inventory_before, glove_uid_2) >= 0, "무쇠 장갑 still in my bag before confirm")
	var steel_uid: int = -1
	for item in partner_inventory_before:
		if str(item.get("id", "")) == "steel_sword":
			steel_uid = int(item.get("uid", -1))
	check(steel_uid > 0, "Partner holds 강철 검 before trade")

	await _tap_control(confirm_button)
	check(not trade_modal.visible, "Trade modal closes after 거래 확정(Confirm)")
	var trade_result: Dictionary = town.last_trade_result()
	check(bool(trade_result.get("ok", false)), "GameSession.execute_trade reported success")
	check(gs.active_gold() == my_gold_before - 1000 + 800, "My gold updated by trade: -1000 +800 (before=%d after=%d)" % [my_gold_before, gs.active_gold()])
	check(int(gs.partner_state("온라인민수").get("gold", 0)) == partner_gold_before + 1000 - 800, "Partner gold updated by trade: +1000 -800 (before=%d after=%d)" % [partner_gold_before, int(gs.partner_state("온라인민수").get("gold", 0))])
	check(gs.find_item_index(gs.active_inventory(), glove_uid_2) < 0, "Offered 무쇠 장갑 left my bag")
	check(gs.find_item_index(gs.active_inventory(), steel_uid) >= 0, "Received 강철 검 entered my bag")
	var partner_after: Dictionary = gs.partner_state("온라인민수")
	check(gs.find_item_index(partner_after.get("inventory", []), glove_uid_2) >= 0, "Partner received 무쇠 장갑")
	check(gs.find_item_index(partner_after.get("inventory", []), steel_uid) < 0, "Partner's 강철 검 left their bag")
	var expected_gold_text: String = "%s G" % town._format_gold(gs.active_gold())
	check(gold_label.text.contains(expected_gold_text), "HUD gold counter reflects trade result (%s vs %s)" % [gold_label.text, expected_gold_text])
	check(chat_log.text.contains("1:1 거래 완료") and chat_log.text.contains("온라인민수"), "Chat log records the completed 1:1 trade")
	check(partner.has_bubble() and partner.bubble_text().contains("거래"), "Partner speech bubble thanks after the trade (%s)" % partner.bubble_text())

	# 거래 후 가방/장비 모달에도 반영되는지
	await _tap_control(menu_button)
	await _tap_control(_find(town, "MenuTab_bag"))
	check(menu_modal.visible and bag_tab.is_visible_in_tree(), "Menu bag tab reopens after trade")
	var bag_joined_after: String = _bag_grid_texts(bag_items_grid)
	check(bag_joined_after.contains("강철 검"), "Bag tab shows the received 강철 검")
	check(_find(town, "BagItemButton_%d" % glove_uid_2) == null, "Bag modal no longer has the traded 무쇠 장갑 slot (uid %d)" % glove_uid_2)
	var glove_slots_after: int = 0
	for child in bag_items_grid.get_children():
		if child is Button and child.has_meta("item_id") and str(child.get_meta("item_id")) == "iron_glove":
			glove_slots_after += 1
	check(glove_slots_after == 2, "The other two separate 무쇠 장갑 copies remain in their own slots (got %d)" % glove_slots_after)
	var steel_slot_btn: Button = null
	for child in bag_items_grid.get_children():
		if child is Button and child.has_meta("item_id") and str(child.get_meta("item_id")) == "steel_sword":
			steel_slot_btn = child
	check(steel_slot_btn != null, "Received 강철 검 has its own bag slot")
	check(steel_slot_btn != null and steel_slot_btn.find_child("BagItemCount_%d" % int(steel_slot_btn.get_meta("uid")), true, false) == null, "강철 검 equipment slot has no quantity badge")
	var steel_enhance: Label = null
	if steel_slot_btn != null:
		steel_enhance = steel_slot_btn.find_child("BagItemEnhance_%d" % int(steel_slot_btn.get_meta("uid")), true, false) as Label
	check(steel_enhance == null, "Unenhanced 강철 검 slot shows no +N enhancement badge (%s)" % (steel_enhance.text if steel_enhance != null else "<null>"))
	check((_find(town, "BagGoldLabel") as Label).text.contains(expected_gold_text), "Bag tab gold reflects the trade")
	await _tap_control(menu_close_button)
	check(not menu_modal.visible, "Menu modal closes again")

	# 프레즌스에서 사라진 플레이어는 마을에서 내려진다(액터 제거 · 거래 프로필 해제 · 타겟 해제).
	var leaving_actor = partners["acc_harin"]
	town._set_target(leaving_actor)
	town._apply_online_players([])
	check(town.other_players().size() == 0, "Empty presence list removes all real online players from Town")
	check(town.all_town_actors().size() == 4, "Only the 4 town NPCs remain after the real players leave (got %d)" % town.all_town_actors().size())
	check(town.target_actor() == null, "Removing the targeted online player clears the target")
	check(gs.partner_state("온라인민수").is_empty() and gs.partner_state("온라인하린").is_empty(), "Departed players' trade profiles are unregistered")

	# =====================================================================
	# 13) ⚙️ 안내·설정 탭의 [← 캐릭터 선택창으로] → Main 화면으로 복귀
	# =====================================================================
	await _tap_control(menu_button)
	await _tap_control(_find(town, "MenuTab_settings"))
	check(settings_tab.is_visible_in_tree(), "Settings tab opens for the 캐릭터 선택창으로 check")
	await _tap_control(back_to_select_button)
	await _wait(5)
	check(current_scene != null and current_scene.name == "Main", "← 캐릭터 선택창으로 returns to the character select scene (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))

	# =====================================================================
	# 14) 레벨업 직업 배율 확률 성장 — HP/MP 교차 배율(전사·노비스 HP 1.3×·MP 0.7× · 궁수 1.0×/1.0× · 법사 HP 0.7×·MP 1.3×) · 소수점 누적 · JSON 세이브/로드
	# =====================================================================
	var growth_table_ok: bool = true
	var expected_table := {
		"warrior": [["hp", [8.1, 9.1, 10.1]], ["mp", [3.9, 4.9, 5.9]]],
		"novice": [["hp", [8.1, 9.1, 10.1]], ["mp", [3.9, 4.9, 5.9]]],
		"ranger": [["hp", [6.0, 7.0, 8.0]], ["mp", [6.0, 7.0, 8.0]]],
		"mage": [["hp", [3.9, 4.9, 5.9]], ["mp", [8.1, 9.1, 10.1]]],
	}
	var growth_rolls := [0.0, 0.5, 0.9999]
	for class_key in expected_table:
		for pair in expected_table[class_key]:
			var is_mp: bool = str(pair[0]) == "mp"
			var expected_values: Array = pair[1]
			for idx in range(3):
				var got_growth: float = gs.roll_stat_growth(7, str(class_key), float(growth_rolls[idx]), is_mp)
				if not is_equal_approx(got_growth, float(expected_values[idx])):
					growth_table_ok = false
					check(false, "roll_stat_growth(7, %s, %.4f, mp=%s) = %.1f (expected %.1f)" % [str(class_key), float(growth_rolls[idx]), str(is_mp), got_growth, float(expected_values[idx])])
	check(growth_table_ok, "roll_stat_growth stat 7 — HP: warrior·novice 8.1/9.1/10.1 · ranger 6/7/8 · mage 3.9/4.9/5.9 / MP: warrior·novice 3.9/4.9/5.9 · ranger 6/7/8 · mage 8.1/9.1/10.1")
	check(is_equal_approx(gs.roll_stat_growth(7, "warrior", 0.1, true), 3.9) and is_equal_approx(gs.roll_stat_growth(7, "mage", 0.1, false), 3.9), "HP/MP class multipliers are opposite: low roll warrior MP 3.9 and mage HP 3.9")
	check(gs.format_growth_amount(9.1) == "9.1" and gs.format_growth_amount(7.0) == "7" and gs.format_growth_amount(10.1) == "10.1", "format_growth_amount prints int for whole numbers and %.1f for fractions")

	var growth_ch: Dictionary = gs.active_character()
	check(not growth_ch.is_empty() and gs.active_slot == 0, "Town session still has the active warrior (slot %d)" % gs.active_slot)
	growth_ch["class"] = "warrior"
	growth_ch["level"] = 1
	growth_ch["exp"] = 0
	growth_ch["stats"] = {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	growth_ch["max_hp"] = 170
	growth_ch["hp"] = 170
	growth_ch["max_hp_exact"] = 170.0
	growth_ch["max_mana"] = 75
	growth_ch["mana"] = 75
	growth_ch["max_mana_exact"] = 75.0
	growth_ch["hp_bonus_from_levels"] = 0.0
	growth_ch["mp_bonus_from_levels"] = 0.0
	var seven_level_exp: int = 0
	for lv in range(1, 8):
		seven_level_exp += gs.exp_to_next_level(lv)
	var town_seed: int = 20261223
	seed(town_seed)
	var tenths_hp: int = 0
	var tenths_mp: int = 0
	for i in range(7):
		var r_hp: float = randf()
		var r_mp: float = randf()
		tenths_hp += 81 if r_hp < 0.25 else (91 if r_hp < 0.75 else 101)
		tenths_mp += 39 if r_mp < 0.25 else (49 if r_mp < 0.75 else 59)
	var expect_hp_total: float = float(tenths_hp) / 10.0
	var expect_mp_total: float = float(tenths_mp) / 10.0
	seed(town_seed)
	var town_result: Dictionary = gs.gain_exp(seven_level_exp)
	check(int(town_result.get("levels_gained", 0)) == 7 and int(growth_ch["level"]) == 8, "Town warrior gains 7 levels at once (Lv.%d)" % int(growth_ch["level"]))
	check(is_equal_approx(float(town_result.get("hp_gained", 0.0)), expect_hp_total) and is_equal_approx(float(town_result.get("mp_gained", 0.0)), expect_mp_total), "7 warrior level-ups sum fractional HP %.1f and MP %.1f exactly" % [expect_hp_total, expect_mp_total])
	check(absf(expect_hp_total - round(expect_hp_total)) > 0.001, "Fractional growth actually occurred in the 7-level HP sum (%.1f)" % expect_hp_total)
	check(is_equal_approx(float(growth_ch["max_hp_exact"]), 170.0 + expect_hp_total) and int(growth_ch["max_hp"]) == int(round(170.0 + expect_hp_total)) and int(growth_ch["hp"]) == int(growth_ch["max_hp"]), "Exact max HP accumulates (170 + %.1f = %.1f → int %d)" % [expect_hp_total, float(growth_ch["max_hp_exact"]), int(growth_ch["max_hp"])])
	check(is_equal_approx(float(growth_ch["max_mana_exact"]), 75.0 + expect_mp_total) and int(growth_ch["max_mana"]) == int(round(75.0 + expect_mp_total)) and int(growth_ch["mana"]) == int(growth_ch["max_mana"]), "Exact max MP accumulates (75 + %.1f = %.1f → int %d)" % [expect_mp_total, float(growth_ch["max_mana_exact"]), int(growth_ch["max_mana"])])
	check(gs.format_growth_amount(expect_hp_total) == ("%.1f" % expect_hp_total), "Fractional level-up gain formats with one decimal (%s)" % gs.format_growth_amount(expect_hp_total))
	var town_json = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	check(typeof(town_json) == TYPE_DICTIONARY and gs.import_save_data(town_json), "Save data with fractional level-up HP/MP survives export → JSON → import")
	gs.set_active_slot(0)
	var reloaded: Dictionary = gs.character_in_slot(0)
	check(int(reloaded.get("level", 0)) == 8 and int(reloaded.get("max_hp", 0)) == int(round(170.0 + expect_hp_total)) and int(reloaded.get("hp", 0)) == int(reloaded.get("max_hp", 0)), "Reloaded warrior keeps Lv.8 and max HP %d with full HP" % int(reloaded.get("max_hp", 0)))
	check(is_equal_approx(float(reloaded.get("max_hp_exact", -1.0)), 170.0 + expect_hp_total) and is_equal_approx(float(reloaded.get("hp_bonus_from_levels", -1.0)), expect_hp_total), "Reloaded warrior keeps fractional HP exact %.1f / bonus %.1f" % [float(reloaded.get("max_hp_exact", 0.0)), float(reloaded.get("hp_bonus_from_levels", 0.0))])
	check(is_equal_approx(float(reloaded.get("max_mana_exact", -1.0)), 75.0 + expect_mp_total) and is_equal_approx(float(reloaded.get("mp_bonus_from_levels", -1.0)), expect_mp_total) and int(reloaded.get("max_mana", 0)) == int(round(75.0 + expect_mp_total)), "Reloaded warrior keeps fractional MP exact %.1f / bonus %.1f" % [float(reloaded.get("max_mana_exact", 0.0)), float(reloaded.get("mp_bonus_from_levels", 0.0))])

	# =====================================================================
	# PK 닉네임 펠티 — 마을 안전 지대 · 빨간/갈색 닉네임 색 · HUD 펠티 배지
	# =====================================================================
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await _wait(2)
	gs.set_pk_now_override(-1.0)
	gs.set_active_slot(0)
	var pk_ch: Dictionary = gs.active_character()
	pk_ch["level"] = 1
	pk_ch["exp"] = 0
	pk_ch["max_hp"] = 500
	pk_ch["hp"] = 500
	pk_ch["max_hp_exact"] = 500.0
	pk_ch["pk_status"] = "normal"
	pk_ch["pk_penalty_until"] = 0
	var pk_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(pk_town)
	current_scene = pk_town
	await _wait(4)
	pk_town.set_process(false)
	var pk_player = pk_town.player_actor()
	var pk_badge: PanelContainer = _find(pk_town, "PkStatusBadge") as PanelContainer
	var pk_label: Label = _find(pk_town, "PkStatusLabel") as Label
	var ivory := Color(0.98, 1.0, 0.86, 1.0)
	var red_col := Color(1.0, 0.24, 0.24, 1.0)
	var brown_col := Color(0.65, 0.42, 0.22, 1.0)
	check(gs.active_pk_status() == "normal" and pk_player.nameplate_title_color() == ivory, "Town player nameplate is ivory while normal")
	check(pk_badge != null and pk_label != null and not pk_badge.visible and pk_label.text == "", "PK penalty HUD badge exists but is hidden while normal")
	var town_enemy_actors: int = 0
	for town_actor in pk_town.all_town_actors():
		if town_actor.is_rival or town_actor.is_enemy or town_actor.is_monster:
			town_enemy_actors += 1
	check(town_enemy_actors == 0, "Town is a safe zone: no PK rival/enemy actors spawn in the plaza (%d)" % town_enemy_actors)
	check(pk_town.other_players().size() == 0, "Fresh Town with no presence shows 0 other players (no fake AI bots)")
	check(not pk_town.has_method("_attack_rival") and pk_town.talk_button() != null, "Town has no PK attack action — only talk/trade")

	# PK 킬 → 빨간 닉네임 · 남은 시간 카운트다운
	var pk_fixed_now: int = 1770000000
	gs.set_pk_now_override(float(pk_fixed_now))
	var pk_kill_result: Dictionary = gs.on_pk_kill()
	check(str(pk_kill_result.get("status", "")) == "red" and int(pk_kill_result.get("until", 0)) == pk_fixed_now + 3600, "on_pk_kill() sets red status until now + 3600")
	pk_town._refresh_hud()
	check(pk_player.pk_status == "red" and pk_player.nameplate_title_color() == red_col, "Town nameplate turns bright red (1.0, 0.24, 0.24) after a PK kill")
	check(pk_badge.visible and pk_label.text == "🔴 카오 -30% EXP (60:00)", "Town HUD shows 🔴 카오 -30%% EXP (60:00) (%s)" % pk_label.text)
	var char_badge_rect: Rect2 = (_find(pk_town, "CharacterBadge") as Control).get_global_rect()
	var pk_badge_rect: Rect2 = pk_badge.get_global_rect()
	check(pk_badge_rect.position.y >= char_badge_rect.end.y - 1.0 and pk_badge_rect.end.x <= VIEWPORT_SIZE.x and pk_badge_rect.end.y <= 220.0, "PK badge sits right below the town character badge inside the viewport (%s vs %s)" % [str(pk_badge_rect), str(char_badge_rect)])
	gs.set_pk_now_override(float(pk_fixed_now) + 18.0)
	pk_town._refresh_pk_status_ui()
	check(pk_label.text == "🔴 카오 -30% EXP (59:42)", "Countdown ticks down with remaining time (%s)" % pk_label.text)

	# 빨간 상태로 사망 → 갈색 닉네임 (죽은 시점부터 1시간) · -50%
	var death_now: int = pk_fixed_now + 600
	gs.set_pk_now_override(float(death_now))
	var pk_death_result: Dictionary = gs.on_player_death()
	check(str(pk_death_result.get("status", "")) == "brown" and bool(pk_death_result.get("changed", false)) and int(pk_death_result.get("until", 0)) == death_now + 3600, "Dying while red in Town turns the nickname brown for 1 hour from the death moment")
	pk_town._refresh_hud()
	check(pk_player.pk_status == "brown" and pk_player.nameplate_title_color() == brown_col, "Town nameplate turns brown (0.65, 0.42, 0.22) after dying while red")
	check(pk_badge.visible and pk_label.text == "🟤 사망 -50% EXP (60:00)", "Town HUD shows 🟤 사망 -50%% EXP (60:00) (%s)" % pk_label.text)

	# 1시간 만료 → 아이보리 복귀 · 배지 숨김
	gs.set_pk_now_override(float(death_now + 3600))
	pk_town._refresh_hud()
	check(gs.active_pk_status() == "normal" and is_equal_approx(gs.hunting_exp_multiplier(), 1.0), "After 1 hour the brown penalty expires back to normal (×1.0 EXP)")
	check(not pk_badge.visible and pk_label.text == "" and pk_player.nameplate_title_color() == ivory, "Expired penalty hides the HUD badge and restores the ivory nameplate")

	# normal 상태 사망 → 펠티 없음
	var normal_death: Dictionary = gs.on_player_death()
	check(str(normal_death.get("status", "")) == "normal" and not bool(normal_death.get("changed", true)) and gs.active_pk_status() == "normal", "Dying while normal grants no PK penalty")

	# 갈색 재사망 → 남은 타이머 유지
	gs.set_pk_now_override(float(pk_fixed_now))
	gs.on_pk_kill()
	gs.set_pk_now_override(float(pk_fixed_now + 100))
	gs.on_player_death()
	var brown_keep_until: int = gs.active_pk_penalty_until()
	check(brown_keep_until == pk_fixed_now + 100 + 3600, "Red → brown restarts the hour from the death moment (%d)" % brown_keep_until)
	gs.set_pk_now_override(float(pk_fixed_now + 400))
	var second_death: Dictionary = gs.on_player_death()
	check(str(second_death.get("status", "")) == "brown" and not bool(second_death.get("changed", true)) and gs.active_pk_penalty_until() == brown_keep_until, "Dying again while brown keeps the remaining timer (%d)" % gs.active_pk_penalty_until())

	# 플레이어 액터 _process 가 세이브의 PK 상태를 매 프레임 반영한다
	gs.set_pk_now_override(float(pk_fixed_now + 400))
	pk_ch["pk_status"] = "normal"
	pk_ch["pk_penalty_until"] = 0
	pk_player._process(0.016)
	check(pk_player.pk_status == "normal" and pk_player.nameplate_title_color() == ivory, "Player actor syncs its nickname color from the save each frame")
	gs.set_pk_now_override(float(pk_fixed_now + 400))
	gs.on_pk_kill()
	pk_player._process(0.016)
	check(pk_player.pk_status == "red" and pk_player.nameplate_title_color() == red_col, "Player actor turns red on the frame after a PK kill without a HUD refresh")
	gs.set_pk_now_override(-1.0)
	pk_ch["pk_status"] = "normal"
	pk_ch["pk_penalty_until"] = 0


	# =====================================================================
	# 실시간(WebSocket) 마을 동기화 — presence_diff · broadcast move/chat/leave
	# =====================================================================
	var realtime_cloud: Node = gs.cloud
	realtime_cloud.rpc_mock = func(rpc_name, body):
		return {}
	realtime_cloud.realtime_outbox.clear()
	realtime_cloud.realtime_leave()
	realtime_cloud.realtime_outbox.clear()
	var rt_char := {"name": "원규", "class": "warrior", "gender": "male", "hair_style": "short_cut", "hair_color": "brown", "level": int(pk_ch.get("level", 1))}
	realtime_cloud.realtime_join("acc_me", rt_char, "town", pk_player.position, "normal")
	var town_join_ref: String = realtime_cloud.realtime_join_ref()
	check(str(realtime_cloud.realtime_map_id()) == "town" and not realtime_cloud.is_realtime_connected(), "Town realtime_join targets realtime:kingrpg:town and waits for phx_reply ok")
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "phx_reply", "ref": town_join_ref, "payload": {"status": "ok", "response": {}}}))
	check(realtime_cloud.is_realtime_connected() and realtime_cloud.realtime_map_id() == "town", "mock realtime channel joins realtime:kingrpg:town for the Town scene")
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "presence_diff", "ref": null, "payload": {"joins": {"acc_rt_harin": {"metas": [{"phx_ref": "rt_ref_harin", "account_id": "acc_rt_harin", "map_id": "town", "pos_x": 1500.0, "pos_y": 2100.0, "pk_status": "normal", "char_data": {"name": "실시간하린", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 11}}]}}, "leaves": {}}}))
	await _wait(2)
	check(pk_town.other_players().has("acc_rt_harin") and pk_town.other_player_actor("acc_rt_harin") != null, "realtime presence_diff join adds the player to Town immediately")
	var rt_harin = pk_town.other_player_actor("acc_rt_harin")
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "chat", "payload": {"account_id": "acc_rt_harin", "nickname": "실시간하린", "text": "반가워요"}}}))
	await _wait(1)
	check(rt_harin != null and rt_harin.has_bubble() and rt_harin.bubble_text() == "반가워요", "realtime chat displays the speech bubble on the remote TownActor")
	check("\n".join(pk_town.chat_history()).contains("[실시간하린]: 반가워요"), "realtime chat appends to the Town chat log")
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "move", "payload": {"account_id": "acc_rt_harin", "map_id": "town", "pos_x": 1700.0, "pos_y": 2200.0, "pk_status": "red", "char_data": {"name": "실시간하린", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 11}}}}))
	await _wait(1)
	var rt_town_target: Vector2 = pk_town._online_player_data.get("acc_rt_harin", {}).get("target_pos", Vector2.ZERO)
	check(is_equal_approx(rt_town_target.x, 1700.0) and is_equal_approx(rt_town_target.y, 2200.0) and rt_harin != null and rt_harin.pk_status == "red", "realtime move updates the remote player's target position and pk_status in Town")
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "presence_diff", "ref": null, "payload": {"joins": {}, "leaves": {"acc_rt_harin": {"metas": [{"phx_ref": "rt_ref_harin", "account_id": "acc_rt_harin"}]}}}}))
	await _wait(2)
	check(not pk_town.other_players().has("acc_rt_harin"), "realtime presence_diff leave removes the player from Town immediately")
	var hp_before_town_pk: int = int(pk_ch.get("hp", 0))
	realtime_cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "pk_hit", "payload": {"attacker_id": "acc_rt_harin", "target_id": "acc_me", "damage": 99, "killed": false}}}))
	await _wait(1)
	check(int(pk_ch.get("hp", 0)) == hp_before_town_pk, "Town is a safe zone — pk_hit broadcasts do not hurt the player in the plaza")
	realtime_cloud.realtime_leave()
	check(not realtime_cloud.is_realtime_connected() and realtime_cloud.realtime_map_id() == "", "realtime_leave closes the Town channel")
	realtime_cloud.realtime_outbox.clear()
	realtime_cloud.rpc_mock = Callable()

	# =====================================================================
	# 15) v19 — 〈아이모〉 스타일 스킬창 · 인벤토리창 UI 개편
	#     공통 모달(밝은 하늘색 프레임 · 네이비 헤더 · 왼쪽 세로 아이콘 탭) ·
	#     스킬창 2분할(부채꼴 퀵슬롯 아크 + 7스킬 단계 칸 + 상세 팝업 [장착]) ·
	#     인벤토리 2분할(캐릭터+9칸 장비 + 3서브탭 + 5열 가방 그리드)
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	var v19_stats := {"str": 12, "vit": 12, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", v19_stats), "v19: fresh warrior character created")
	gs.enter_game(0)
	gs.active_character()["level"] = 30
	gs.ensure_character_skills(gs.active_character())
	check(bool(gs.learn_skill("slash", 1).get("ok", false)) and bool(gs.learn_skill("slash", 2).get("ok", false)), "v19: learn 슬래시 1단 → 2단")
	check(bool(gs.learn_skill("dash", 1).get("ok", false)), "v19: learn 돌진 1단")
	check(bool(gs.learn_skill("mp_eater", 1).get("ok", false)), "v19: learn passive MP 이터 1단")
	check(str(gs.character_slot_skill(0).get("id", "")) == "slash" and int(gs.character_slot_skill(0).get("tier", 0)) == 2 and str(gs.character_slot_skill(1).get("id", "")) == "dash", "v19: 슬래시 2단 in slot 1 · 돌진 1단 in slot 2 (auto-placed)")
	if current_scene != null:
		current_scene.queue_free()
		await _wait(2)
	var v19_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(v19_town)
	current_scene = v19_town
	await _wait(4)
	v19_town.set_process(false)
	var v19_menu_button: Button = _find(v19_town, "MenuButton") as Button
	await _tap_control(v19_menu_button)
	await _wait(2)
	var v19_modal: Control = _find(v19_town, "MenuModal") as Control
	check(v19_modal != null and v19_modal.visible, "v19: ☰ 메뉴 opens the redesigned MenuModal")

	# --- 공통 모달 스타일: 밝은 하늘색 프레임 + 진한 네이비 헤더 바 + 왼쪽 세로 아이콘 탭 ---
	var v19_panel: Control = v19_modal.find_child("Panel", true, false) as Control
	var v19_panel_style: StyleBoxFlat = v19_panel.get_theme_stylebox("panel") as StyleBoxFlat
	check(v19_panel_style != null and v19_panel_style.bg_color.get_luminance() > 0.75, "v19: modal frame uses a light sky-blue/grey fill (%s)" % str(v19_panel_style.bg_color if v19_panel_style != null else Color.BLACK))
	var v19_header_bar: PanelContainer = _find(v19_town, "MenuHeaderBar") as PanelContainer
	var v19_header_style: StyleBoxFlat = v19_header_bar.get_theme_stylebox("panel") as StyleBoxFlat if v19_header_bar != null else null
	check(v19_header_style != null and _v19_col_close(v19_header_style.bg_color, Color(0.24, 0.28, 0.40, 1.0)) and v19_header_style.bg_color.get_luminance() < 0.4, "v19: top header bar is dark navy (0.24, 0.28, 0.40) (%s)" % str(v19_header_style.bg_color if v19_header_style != null else Color.BLACK))
	var v19_close: Button = _find(v19_town, "MenuCloseButton") as Button
	check(v19_close != null and v19_header_bar != null and v19_header_bar.is_ancestor_of(v19_close), "v19: ✕ MenuCloseButton sits inside the navy header bar")
	_check_tappable(v19_close, "v19 MenuCloseButton")
	var v19_rail: Control = _find(v19_town, "MenuTabRail") as Control
	check(v19_rail != null, "v19: vertical icon tab rail exists on the left")
	var v19_tab_ids := ["stats", "bag", "skills", "codex", "settings"]
	var v19_rail_ok: bool = true
	var v19_prev_y: float = -1.0
	var v19_rail_x: float = -1.0
	for tid in v19_tab_ids:
		var tb: Button = _find(v19_town, "MenuTab_" + str(tid)) as Button
		if tb == null or v19_rail == null or tb.get_parent() != v19_rail:
			v19_rail_ok = false
			continue
		var tr: Rect2 = tb.get_global_rect()
		if v19_rail_x < 0.0:
			v19_rail_x = tr.position.x
		if absf(tr.position.x - v19_rail_x) > 1.0 or tr.position.y <= v19_prev_y:
			v19_rail_ok = false
		v19_prev_y = tr.position.y
	check(v19_rail_ok, "v19: all 5 MenuTab_* buttons stack vertically in the left icon rail")
	var v19_bag_tab_btn: Button = _find(v19_town, "MenuTab_bag") as Button
	var v19_bag_tab_style: StyleBoxFlat = v19_bag_tab_btn.get_theme_stylebox("normal") as StyleBoxFlat
	var v19_skills_tab_btn_style: StyleBoxFlat = (_find(v19_town, "MenuTab_skills") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	check(v19_bag_tab_style != null and _v19_col_close(v19_bag_tab_style.bg_color, Color(0.23, 0.55, 0.91, 1.0)), "v19: active rail tab (가방) is highlighted blue (%s)" % str(v19_bag_tab_style.bg_color if v19_bag_tab_style != null else Color.BLACK))
	check(v19_skills_tab_btn_style != null and v19_skills_tab_btn_style.bg_color.get_luminance() > 0.6, "v19: inactive rail tabs are pale lavender/sky (%s)" % str(v19_skills_tab_btn_style.bg_color if v19_skills_tab_btn_style != null else Color.BLACK))
	check((_find(v19_town, "MenuHeaderTitle") as Label).text == "인벤토리" and (_find(v19_town, "MenuHeaderCaption") as Label).text == "INVENTORY", "v19: bag tab header shows INVENTORY / 인벤토리")
	check(v19_panel.get_global_rect().end.x <= 720.5 and v19_panel.get_global_rect().end.y <= 1280.5 and v19_panel.get_global_rect().position.x >= 0.0, "v19: modal frame fits inside the 720x1280 viewport (%s)" % str(v19_panel.get_global_rect()))

	# --- 인벤토리창: 좌우 2분할 (왼쪽 장비·캐릭터·3서브탭 / 오른쪽 가방 그리드) ---
	var v19_bag_tab: Control = _find(v19_town, "BagTab") as Control
	var v19_bag_split: Control = _find(v19_town, "BagSplit") as Control
	var v19_bag_left: Control = _find(v19_town, "BagLeftPanel") as Control
	var v19_bag_right: Control = _find(v19_town, "BagRightPanel") as Control
	check(v19_bag_split != null and v19_bag_left != null and v19_bag_right != null, "v19: inventory has BagSplit with BagLeftPanel + BagRightPanel")
	check(v19_bag_left.get_global_rect().end.x <= v19_bag_right.get_global_rect().position.x + 0.5, "v19: inventory left panel sits left of the right bag panel")
	check(v19_bag_tab.is_visible_in_tree() and v19_bag_tab.get_child_count() >= 1, "v19: BagTab is the visible page on open")
	var v19_portrait_frame: Control = _find(v19_town, "BagPortraitFrame") as Control
	var v19_portrait = _find(v19_town, "BagPortrait")
	var v19_equip: Array = []
	for i in range(9):
		v19_equip.append(_find(v19_town, "EquipSlot%d" % i) as Button)
	check(v19_portrait != null and v19_portrait.is_visible_in_tree() and v19_portrait.base_sprite_name() == "base_male_underwear" and v19_portrait.hair_sprite_name() == "hair_m_shortcut", "v19: center BagPortrait previews the player's standing SD character (body + hair)")
	check(v19_portrait != null and not v19_portrait.equip_visual.is_empty() and int(v19_portrait.equip_visual.get("weapon", -1)) >= 0 and int(v19_portrait.equip_visual.get("armor", -1)) >= 0, "v19: BagPortrait reflects currently equipped gear overlays (%s)" % str(v19_portrait.equip_visual if v19_portrait != null else {}))
	var v19_equip_all_in_left: bool = true
	for i in range(9):
		var eb: Button = v19_equip[i]
		if eb == null or not eb.is_visible_in_tree() or not v19_bag_left.get_global_rect().encloses(eb.get_global_rect()):
			v19_equip_all_in_left = false
	check(v19_equip_all_in_left, "v19: all 9 equipment slots (EquipSlot0-8) sit inside BagLeftPanel around the character")
	var v19_left_x: float = v19_equip[2].get_global_rect().position.x
	check(absf(v19_equip[3].get_global_rect().position.x - v19_left_x) < 1.0 and absf(v19_equip[4].get_global_rect().position.x - v19_left_x) < 1.0, "v19: left column stacks helmet/armor/gloves (EquipSlot2,3,4)")
	var v19_right_x: float = v19_equip[6].get_global_rect().position.x
	check(absf(v19_equip[7].get_global_rect().position.x - v19_right_x) < 1.0 and absf(v19_equip[5].get_global_rect().position.x - v19_right_x) < 1.0 and v19_left_x < v19_right_x, "v19: right column stacks necklace/ring/boots (EquipSlot6,7,5)")
	var v19_pf_rect: Rect2 = v19_portrait_frame.get_global_rect()
	check(v19_equip[0].get_global_rect().end.y <= v19_pf_rect.position.y + 1.0 and v19_equip[1].get_global_rect().end.y <= v19_pf_rect.position.y + 1.0, "v19: weapon + offhand slots sit above the character preview")
	check(v19_equip[8].get_global_rect().position.y >= v19_pf_rect.end.y - 1.0 and v19_equip[8].get_global_rect().size.x <= 60.0 and absf(v19_equip[8].get_global_rect().get_center().x - v19_pf_rect.get_center().x) <= 2.0, "v19: belt slot (EquipSlot8) is a square slot centered below the preview (%s)" % str(v19_equip[8].get_global_rect()))
	# 착용 장비 강화 +N 배지
	gs.active_character()["equipment"]["weapon"]["enhance"] = 3
	v19_town._refresh_bag_modal()
	await _wait(2)
	var v19_enh: Label = v19_equip[0].get_node_or_null("EquipEnhance_weapon") as Label
	check(v19_enh != null and v19_enh.visible and v19_enh.text == "+3", "v19: equipped weapon slot shows the +3 enhancement badge (%s)" % (v19_enh.text if v19_enh != null else "<null>"))
	gs.active_character()["equipment"]["weapon"]["enhance"] = 0
	v19_town._refresh_bag_modal()
	await _wait(2)
	check(v19_enh != null and not v19_enh.visible, "v19: +N badge hides for unenhanced gear")
	# 오른쪽 정보 바 — 가방 칸 수 · 골드 · 젬
	check((_find(v19_town, "BagCountLabel") as Label).text == "가방 5/32", "v19: BagCountLabel shows 가방 5/32")
	check((_find(v19_town, "BagGoldLabel") as Label).text.contains("5,000"), "v19: BagGoldLabel shows gold 5,000")
	check((_find(v19_town, "BagGemLabel") as Label).text == "💎 0", "v19: BagGemLabel shows 💎 0 (gem currency placeholder)")
	check(_find(v19_town, "BagInfoBar").get_global_rect().position.y < _find(v19_town, "BagHeaderBar").get_global_rect().position.y and _find(v19_town, "BagHeaderBar").get_global_rect().position.y < _find(v19_town, "BagScroll").get_global_rect().position.y, "v19: right panel orders info bar → 가방 header → bag grid")
	var v19_bag_grid: GridContainer = _find(v19_town, "BagItemsGrid") as GridContainer
	var v19_bag_scroll: ScrollContainer = _find(v19_town, "BagScroll") as ScrollContainer
	var v19_bag_slot0: Button = _find(v19_town, "BagItemButton_%d" % int(gs.active_inventory()[0].get("uid", 0))) as Button
	check(v19_bag_grid.columns == 5 and v19_bag_grid.size.x + 16.0 <= v19_bag_scroll.size.x, "v19: square bag grid uses 5 columns and fits BagScroll width (%s vs %s)" % [str(v19_bag_grid.size), str(v19_bag_scroll.size)])
	check(v19_bag_slot0 != null and v19_bag_slot0.size.x == 64.0 and is_equal_approx(v19_bag_slot0.size.x, v19_bag_slot0.size.y), "v19: each bag slot is a 64x64 square (%s)" % str(v19_bag_slot0.size if v19_bag_slot0 != null else Vector2.ZERO))
	check(v19_bag_scroll.get_global_rect().position.x >= v19_bag_right.get_global_rect().position.x and v19_bag_right.get_global_rect().encloses(v19_bag_scroll.get_global_rect()), "v19: BagScroll sits inside the right BagRightPanel")
	check(_find(v19_town, "BagScroll").get_global_rect().end.y <= v19_panel.get_global_rect().end.y, "v19: bag grid and expand button stay inside the modal frame")
	# 하단 3서브탭
	var v19_sub_quick: Button = _find(v19_town, "BagSubTab_quick") as Button
	var v19_sub_stats: Button = _find(v19_town, "BagSubTab_stats") as Button
	var v19_sub_auto: Button = _find(v19_town, "BagSubTab_auto") as Button
	check(v19_sub_quick != null and v19_sub_stats != null and v19_sub_auto != null, "v19: 3 sub-tabs exist — 퀵슬롯 · 스탯정보 · 자동사용")
	check(v19_sub_quick.text == "퀵슬롯" and v19_sub_stats.text == "스탯정보" and v19_sub_auto.text == "자동사용", "v19: sub-tab labels are 퀵슬롯 / 스탯정보 / 자동사용")
	check((_find(v19_town, "BagSubPage_quick") as Control).is_visible_in_tree() and not (_find(v19_town, "BagSubPage_stats") as Control).is_visible_in_tree(), "v19: 퀵슬롯 sub-tab is open by default")
	check(v19_bag_left.get_global_rect().encloses((_find(v19_town, "BagSubTabHost") as Control).get_global_rect()), "v19: 3 sub-tabs and their content sit inside the left panel")
	# 퀵슬롯 서브탭 — 원형 4칸 + 페이지 1,2
	check((_find(v19_town, "BagQuickSlot_0") as Control).is_visible_in_tree() and (_find(v19_town, "BagQuickSlot_3") as Control).is_visible_in_tree() and not (_find(v19_town, "BagQuickSlot_4") as Control).is_visible_in_tree(), "v19: 퀵슬롯 sub-tab shows 4 slots of page 1 and hides page 2")
	check((_find(v19_town, "BagQuickPageButton_0") as Button).text == "1" and (_find(v19_town, "BagQuickPageButton_1") as Button).text == "2", "v19: 퀵슬롯 sub-tab has page buttons 1 and 2")
	var v19_bq0: Button = _find(v19_town, "BagQuickSlot_0") as Button
	check(v19_bq0.text == "⚔️" and (v19_bq0.get_node("QuickBadge") as Label).text == "LV2", "v19: 퀵슬롯 1 shows 슬래시 icon + LV2 badge (%s / %s)" % [v19_bq0.text, (v19_bq0.get_node("QuickBadge") as Label).text])
	await _tap_control(_find(v19_town, "BagQuickPageButton_1") as Button)
	await _wait(2)
	check((_find(v19_town, "BagQuickSlot_4") as Control).is_visible_in_tree() and not (_find(v19_town, "BagQuickSlot_0") as Control).is_visible_in_tree(), "v19: 퀵슬롯 page 2 button shows slots 5–8")
	var v19_bq4: Button = _find(v19_town, "BagQuickSlot_4") as Button
	check(v19_bq4.text == "🔒" or v19_bq4.text == "", "v19: empty quick slot on page 2 shows a lock/empty circle (%s)" % v19_bq4.text)
	await _tap_control(_find(v19_town, "BagQuickPageButton_0") as Button)
	await _wait(2)
	# 스탯정보 서브탭
	await _tap_control(v19_sub_stats)
	await _wait(2)
	check((_find(v19_town, "BagSubPage_stats") as Control).is_visible_in_tree() and not (_find(v19_town, "BagSubPage_quick") as Control).is_visible_in_tree(), "v19: tapping 스탯정보 switches the sub-tab page")
	var v19_s_lv: Label = _find(v19_town, "BagStatLine_Lv") as Label
	var v19_s_hp: Label = _find(v19_town, "BagStatLine_HP") as Label
	var v19_s_mp: Label = _find(v19_town, "BagStatLine_MP") as Label
	var v19_s_atk: Label = _find(v19_town, "BagStatLine_ATK") as Label
	var v19_s_def: Label = _find(v19_town, "BagStatLine_DEF") as Label
	var v19_s_crit: Label = _find(v19_town, "BagStatLine_CRIT") as Label
	var v19_s_fire: Label = _find(v19_town, "BagStatLine_FireRes") as Label
	check(v19_s_lv.text.contains("Lv.30") and v19_s_lv.text.contains("워리어"), "v19: 스탯정보 shows 레벨 + 직업 (%s)" % v19_s_lv.text)
	check(v19_s_hp.text.contains("/") and v19_s_mp.text.contains("/"), "v19: 스탯정보 shows HP · MP (%s · %s)" % [v19_s_hp.text, v19_s_mp.text])
	check(v19_s_atk.text != "-" and v19_s_def.text != "-" and v19_s_crit.text.contains("%") and v19_s_fire.text == "0", "v19: 스탯정보 shows 공격력 · 방어력 · 크리티컬% · 화염저항 (%s · %s · %s · %s)" % [v19_s_atk.text, v19_s_def.text, v19_s_crit.text, v19_s_fire.text])
	var v19_stats_summary: Label = _find(v19_town, "BagStatsLabel") as Label
	var v19_stats_ok: bool = true
	for token in ["STR 12", "VIT 12", "INT 7", "DEX 7", "MP 7", "LUK 7"]:
		if not v19_stats_summary.text.contains(token):
			v19_stats_ok = false
	check(v19_stats_ok, "v19: 스탯정보 lists all 6 stats STR/VIT/INT/DEX/MP/LUK (%s)" % v19_stats_summary.text)
	# 자동사용 서브탭
	await _tap_control(v19_sub_auto)
	await _wait(2)
	check((_find(v19_town, "BagSubPage_auto") as Control).is_visible_in_tree(), "v19: tapping 자동사용 switches the sub-tab page")
	var v19_auto_body: Label = _find(v19_town, "BagAutoUseBody") as Label
	check(v19_auto_body != null and v19_auto_body.text.contains("자동 발동") and v19_auto_body.text.contains("물약") and v19_auto_body.text.contains("25%") and v19_auto_body.text.contains("준비 중"), "v19: 자동사용 explains auto-hunt skill casting, potion touching (auto potion 미구현) and the 25% HP stop")

	# --- 인벤토리 퀵슬롯을 탭하면 스킬창으로 넘어가 그 슬롯을 선택한 채 연다 ---
	await _tap_control(v19_sub_quick)
	await _wait(2)
	await _tap_control(v19_bq0)
	await _wait(3)
	check(v19_town.menu_active_tab() == "skills" and v19_town.skill_selected_slot() == 0 and v19_town.skill_quick_page() == 0, "v19: tapping a bag quick slot jumps to the 스킬 tab with that slot selected")
	check((_find(v19_town, "MenuHeaderTitle") as Label).text == "스킬" and (_find(v19_town, "MenuHeaderCaption") as Label).text == "SKILL", "v19: skills tab header shows SKILL / 스킬")

	# --- 스킬창: 좌우 2분할 — 왼쪽 부채꼴 퀵슬롯 아크 / 오른쪽 7스킬 목록 ---
	var v19_skills_tab: Control = _find(v19_town, "SkillsTab") as Control
	var v19_skills_split: Control = _find(v19_town, "SkillsSplit") as Control
	var v19_quick_panel: Control = _find(v19_town, "SkillsQuickPanel") as Control
	var v19_list_panel: Control = _find(v19_town, "SkillsListPanel") as Control
	check(v19_skills_split != null and v19_quick_panel != null and v19_list_panel != null and v19_skills_tab.is_visible_in_tree(), "v19: SkillsTab has SkillsSplit with SkillsQuickPanel + SkillsListPanel")
	check(v19_quick_panel.get_global_rect().end.x <= v19_list_panel.get_global_rect().position.x + 0.5, "v19: skills quick-slot preview panel sits left of the skill list panel")
	var v19_arc: Control = v19_town.skill_quick_arc()
	check(v19_arc != null and v19_arc.is_visible_in_tree() and v19_arc.has_method("set_weapon_kind") and str(v19_arc.get("weapon_kind")) == "sword", "v19: arc canvas exists and shows the warrior sword as default weapon (%s)" % str(v19_arc.get("weapon_kind") if v19_arc != null else "<null>"))
	check((_find(v19_town, "SkillPageButton_0") as Button).text == "1" and (_find(v19_town, "SkillPageButton_1") as Button).text == "2", "v19: skill quick-slot page buttons 1 and 2 exist")
	var v19_page0_btn: Button = _find(v19_town, "SkillPageButton_0") as Button
	var v19_page0_style: StyleBoxFlat = v19_page0_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check(v19_page0_style != null and _v19_col_close(v19_page0_style.bg_color, Color(0.23, 0.55, 0.91, 1.0)), "v19: selected quick-slot page button is blue (%s)" % str(v19_page0_style.bg_color if v19_page0_style != null else Color.BLACK))
	var v19_arc_origin: Vector2 = v19_arc.get_global_rect().position
	var v19_arc_center := Vector2(145.0, 188.0)
	var v19_arc_ok: bool = true
	var v19_prev_angle: float = -999.0
	for i in range(4):
		var qs: Button = v19_town.skill_quick_slot_button(i)
		if qs == null or not qs.is_visible_in_tree():
			v19_arc_ok = false
			continue
		var local_center: Vector2 = qs.get_global_rect().get_center() - v19_arc_origin
		var dist: float = local_center.distance_to(v19_arc_center)
		if absf(dist - 98.0) > 3.0:
			v19_arc_ok = false
		var ang: float = fposmod(rad_to_deg(atan2(local_center.y - v19_arc_center.y, local_center.x - v19_arc_center.x)), 360.0)
		if ang <= v19_prev_angle:
			v19_arc_ok = false
		v19_prev_angle = ang
	check(v19_arc_ok, "v19: 4 circular quick slots sit on an arc (radius ~98px) around the weapon circle, bottom-left → upper-right")
	var v19_sq0: Button = v19_town.skill_quick_slot_button(0)
	var v19_sq3: Button = v19_town.skill_quick_slot_button(3)
	var v19_c0: Vector2 = v19_sq0.get_global_rect().get_center() - v19_arc_origin
	var v19_c3: Vector2 = v19_sq3.get_global_rect().get_center() - v19_arc_origin
	check(v19_c0.y > v19_arc_center.y and v19_c3.x > v19_arc_center.x and v19_c0.x < v19_arc_center.x, "v19: slot 1 sits lower-left and slot 4 upper-right of the weapon circle (c0=%s c3=%s)" % [str(v19_c0), str(v19_c3)])
	check(v19_sq0.text == "⚔️" and (v19_sq0.get_node("QuickBadge") as Label).text == "LV2", "v19: arc slot 1 shows 슬래시 icon + LV2 badge (%s / %s)" % [v19_sq0.text, (v19_sq0.get_node("QuickBadge") as Label).text])
	var v19_sq1: Button = v19_town.skill_quick_slot_button(1)
	check(v19_sq1.text == "💨" and (v19_sq1.get_node("QuickBadge") as Label).text == "LV1", "v19: arc slot 2 shows 돌진 icon + LV1 badge (%s / %s)" % [v19_sq1.text, (v19_sq1.get_node("QuickBadge") as Label).text])
	var v19_sq2: Button = v19_town.skill_quick_slot_button(2)
	check(v19_sq2.text == "🔒", "v19: empty arc slot shows a lock (%s)" % v19_sq2.text)
	check(not v19_town.skill_quick_slot_button(4).is_visible_in_tree(), "v19: page 2 slots stay hidden until the 2nd page button is tapped")
	# 오른쪽 — 진한 네이비 '스킬' 헤더 + 7스킬 원형 아이콘 + 단계 칸
	var v19_list_header: Control = _find(v19_town, "SkillsListHeader") as Control
	var v19_list_header_style: StyleBoxFlat = (v19_list_header as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	check(v19_list_header != null and v19_list_header_style != null and _v19_col_close(v19_list_header_style.bg_color, Color(0.24, 0.28, 0.40, 1.0)), "v19: right skill list has its dark navy 스킬 header bar")
	check((_find(v19_town, "SkillsListHeaderLabel") as Label).text == "스킬", "v19: right list header reads 스킬")
	var v19_skill_ids := ["slash", "mp_eater", "dash", "iron_body", "multi_slash", "bloodthirst", "whirlwind"]
	var v19_icons_ok: bool = true
	for sid in v19_skill_ids:
		var ib: Button = v19_town.skill_icon_button(str(sid))
		if ib == null or not ib.is_visible_in_tree() or ib.text != str(gs.skill_def(str(sid)).get("icon", "")):
			v19_icons_ok = false
	check(v19_icons_ok, "v19: right panel shows all 7 warrior skill icons with their class icons")
	var v19_grid: GridContainer = _find(v19_town, "SkillsGrid") as GridContainer
	check(v19_grid.columns == 4 and v19_grid.get_child_count() == 7, "v19: 7 skill cells are laid out in a 4-column grid (%d cols · %d cells)" % [v19_grid.columns, v19_grid.get_child_count()])
	check(v19_town.skill_pip_count("slash") == 4 and v19_town.skill_pip_count("mp_eater") == 4 and v19_town.skill_pip_count("dash") == 3 and v19_town.skill_pip_count("whirlwind") == 3, "v19: tier pips count equals max_tier — 4 for Lv1/Lv5 skills, 3 for the rest")
	var v19_pip_style = func(node_name: String) -> StyleBoxFlat:
		var p: PanelContainer = _find(v19_town, node_name) as PanelContainer
		return p.get_theme_stylebox("panel") as StyleBoxFlat if p != null else null
	var v19_pip_slash1: StyleBoxFlat = v19_pip_style.call("SkillPip_slash_1")
	var v19_pip_slash2: StyleBoxFlat = v19_pip_style.call("SkillPip_slash_2")
	var v19_pip_slash3: StyleBoxFlat = v19_pip_style.call("SkillPip_slash_3")
	var v19_pip_eater1: StyleBoxFlat = v19_pip_style.call("SkillPip_mp_eater_1")
	var v19_pip_eater2: StyleBoxFlat = v19_pip_style.call("SkillPip_mp_eater_2")
	var v19_pip_dash1: StyleBoxFlat = v19_pip_style.call("SkillPip_dash_1")
	var v19_pip_dash2: StyleBoxFlat = v19_pip_style.call("SkillPip_dash_2")
	check(v19_town.skill_pip_filled("slash", 0) and v19_town.skill_pip_filled("slash", 1) and not v19_town.skill_pip_filled("slash", 2) and not v19_town.skill_pip_filled("slash", 3), "v19: 슬래시 2단 fills 2 of 4 pips and leaves the rest grey")
	check(v19_pip_slash1 != null and _v19_col_close(v19_pip_slash1.bg_color, Color(0.97, 0.80, 0.26, 1.0)) and v19_pip_slash2 != null and _v19_col_close(v19_pip_slash2.bg_color, Color(0.97, 0.80, 0.26, 1.0)), "v19: learned active-skill pips are gold/yellow (%s)" % str(v19_pip_slash1.bg_color if v19_pip_slash1 != null else Color.BLACK))
	check(v19_pip_slash3 != null and _v19_col_close(v19_pip_slash3.bg_color, Color(0.74, 0.79, 0.87, 1.0)), "v19: unlearned tier pips are grey (%s)" % str(v19_pip_slash3.bg_color if v19_pip_slash3 != null else Color.BLACK))
	check(v19_pip_eater1 != null and _v19_col_close(v19_pip_eater1.bg_color, Color(0.34, 0.64, 0.96, 1.0)) and v19_pip_eater2 != null and _v19_col_close(v19_pip_eater2.bg_color, Color(0.74, 0.79, 0.87, 1.0)), "v19: learned passive-skill pip is blue and the next is grey (%s)" % str(v19_pip_eater1.bg_color if v19_pip_eater1 != null else Color.BLACK))
	check(v19_town.skill_pip_filled("dash", 0) and not v19_town.skill_pip_filled("dash", 1) and not v19_town.skill_pip_filled("dash", 2) and v19_pip_dash1 != null and v19_pip_dash2 != null, "v19: 돌진 1단 fills 1 of 3 pips")
	check(v19_town.skill_icon_button("slash").modulate.a >= 0.99 and v19_town.skill_icon_button("whirlwind").modulate.a < 0.99, "v19: unlearned skill icons are dimmed (modulate a=%.2f) while learned ones stay bright" % v19_town.skill_icon_button("whirlwind").modulate.a)
	check(v19_town.skill_info_text("slash").contains("피해 260%") and v19_town.skill_info_head_label("slash").text.contains("습득 · 2단"), "v19: legacy skill info accessors still expose updated 슬래시 2단 data")

	# --- 상세 툴팁 팝업 (어두운 반투명 카드) ---
	await _tap_control(v19_town.skill_icon_button("dash"))
	await _wait(2)
	check(v19_town.skill_detail_visible(), "v19: tapping a skill icon opens the dark translucent detail popup")
	var v19_layer: Control = v19_town.skill_detail_layer()
	var v19_card: Control = _find(v19_town, "SkillDetailCard") as Control
	var v19_card_style: StyleBoxFlat = (v19_card as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	check(v19_card_style != null and v19_card_style.bg_color.r < 0.25 and v19_card_style.bg_color.a >= 0.85 and v19_card_style.bg_color.a < 1.0, "v19: detail popup card is dark and slightly translucent (%s)" % str(v19_card_style.bg_color if v19_card_style != null else Color.BLACK))
	check(v19_town.skill_detail_title_label().text == "돌진 1/3", "v19: popup title shows 스킬명 현재단/최대단 — %s" % v19_town.skill_detail_title_label().text)
	check((_find(v19_town, "SkillDetailReqLabel") as Label).text == "요구 레벨 10" and (_find(v19_town, "SkillDetailTypeLabel") as Label).text == "액티브", "v19: popup meta shows 요구 레벨 10 · 액티브")
	check((_find(v19_town, "SkillDetailDesc") as Label).text.contains("달려가"), "v19: popup shows the one-line skill description")
	check(v19_town.skill_detail_tier_visible(0) and v19_town.skill_detail_tier_visible(1) and v19_town.skill_detail_tier_visible(2) and not v19_town.skill_detail_tier_visible(3), "v19: 돌진 (max 3) shows I–III tiers and hides IV")
	var v19_t1: Label = _find(v19_town, "SkillDetailTier_1") as Label
	var v19_t2: Label = _find(v19_town, "SkillDetailTier_2") as Label
	check(v19_t1.text.begins_with("I. ") and v19_t1.text.contains("피해 160%") and v19_t1.text.contains("1.2초 기절") and v19_t1.text.contains("Lv.10"), "v19: tier I line shows BALANCE numbers (%s)" % v19_t1.text)
	check(v19_t2.text.begins_with("II. ") and v19_t2.text.contains("피해 210%"), "v19: tier II line shows next-tier BALANCE numbers (%s)" % v19_t2.text)
	check(v19_t1.get_theme_color("font_color").g > v19_t1.get_theme_color("font_color").r and v19_t1.get_theme_color("font_color").g > 0.85, "v19: learned tier line is bright green (%s)" % str(v19_t1.get_theme_color("font_color")))
	check(v19_t2.get_theme_color("font_color").g < 0.75 and v19_t2.get_theme_color("font_color").g < v19_t1.get_theme_color("font_color").g, "v19: unlearned tier line is grey/dim (%s)" % str(v19_t2.get_theme_color("font_color")))
	var v19_equip_btn: Button = v19_town.skill_detail_equip_button()
	check(v19_equip_btn.visible and v19_equip_btn.text == "장착", "v19: learned active skill shows the blue [장착] button")
	_check_tappable(v19_equip_btn, "v19 SkillDetailEquipButton")
	var v19_equip_style: StyleBoxFlat = v19_equip_btn.get_theme_stylebox("normal") as StyleBoxFlat
	check(v19_equip_style != null and _v19_col_close(v19_equip_style.bg_color, Color(0.23, 0.55, 0.91, 1.0)), "v19: [장착] button is blue (%s)" % str(v19_equip_style.bg_color if v19_equip_style != null else Color.BLACK))
	check(v19_town.skill_detail_note_label().visible and v19_town.skill_detail_note_label().text.contains("1번 슬롯에 장착"), "v19: popup [장착] targets the selected slot 1 (%s)" % v19_town.skill_detail_note_label().text)
	# 닫기 ✕
	await _tap_control(_find(v19_town, "SkillDetailCloseButton") as Button)
	await _wait(2)
	check(not v19_town.skill_detail_visible(), "v19: popup ✕ closes the detail card")

	# --- 페이지 2로 이동해 슬롯 선택 → [장착] 으로 돌진을 5번 슬롯에 옮긴다 ---
	await _tap_control(_find(v19_town, "SkillPageButton_1") as Button)
	await _wait(2)
	check(v19_town.skill_quick_page() == 1 and v19_town.skill_quick_slot_button(4).is_visible_in_tree() and not v19_town.skill_quick_slot_button(0).is_visible_in_tree(), "v19: page button 2 switches the arc to slots 5–8")
	check(v19_town.skill_selected_slot() == -1, "v19: changing page clears the quick-slot selection")
	var v19_p2_btn_style: StyleBoxFlat = (_find(v19_town, "SkillPageButton_1") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	check(v19_p2_btn_style != null and _v19_col_close(v19_p2_btn_style.bg_color, Color(0.23, 0.55, 0.91, 1.0)), "v19: page 2 button becomes the blue active button")
	await _tap_control(v19_town.skill_quick_slot_button(4))
	await _wait(2)
	check(v19_town.skill_selected_slot() == 4 and (v19_town.skill_quick_slot_button(4).get_theme_stylebox("normal") as StyleBoxFlat).border_width_left == 4, "v19: tapping an arc slot selects it with a thick gold ring")
	check((_find(v19_town, "SkillQuickStatusLabel") as Label).text.contains("5번 슬롯") and not (_find(v19_town, "SkillClearButton") as Button).visible, "v19: selected empty slot shows '5번 슬롯 · 비어 있음' and hides [해제]")
	await _tap_control(v19_town.skill_icon_button("dash"))
	await _wait(2)
	check(v19_town.skill_detail_note_label().text.contains("5번 슬롯에 장착"), "v19: with slot 5 selected the popup targets 5번 슬롯 (%s)" % v19_town.skill_detail_note_label().text)
	await _tap_control(v19_town.skill_detail_equip_button())
	await _wait(3)
	check(str(gs.character_slot_skill(4).get("id", "")) == "dash" and int(gs.character_slot_skill(4).get("tier", 0)) == 1 and gs.character_slot_skill(1).is_empty(), "v19: [장착] moved 돌진 from slot 2 to the chosen 5번 슬롯 and emptied slot 2")
	check(not v19_town.skill_detail_visible(), "v19: detail popup closes after equipping")
	check(v19_town.skill_selected_slot() == 4, "v19: the equipped slot stays selected")
	check(" ".join(v19_town.chat_history()).contains("[시스템] 돌진 1단을 5번 퀵슬롯에 장착했습니다."), "v19: equip is logged in chat (%s)" % " | ".join(v19_town.chat_history().slice(-1)))
	check(v19_town.skill_quick_slot_button(4).text == "💨" and (v19_town.skill_quick_slot_button(4).get_node("QuickBadge") as Label).text == "LV1", "v19: arc slot 5 now shows 돌진 + LV1 badge")
	check((_find(v19_town, "SkillQuickStatusLabel") as Label).text.contains("돌진 1단") and (_find(v19_town, "SkillClearButton") as Button).visible, "v19: selected occupied slot shows its skill and reveals [해제]")
	# 해제 — 슬롯은 비지만 배운 단계는 유지
	await _tap_control(_find(v19_town, "SkillClearButton") as Button)
	await _wait(3)
	check(gs.character_slot_skill(4).is_empty() and gs.character_skill_tier("dash") == 1 and gs.character_has_skill("dash"), "v19: [해제] empties the slot while the learned 돌진 1단 stays in active_skills")
	check(not (_find(v19_town, "SkillClearButton") as Button).visible and (_find(v19_town, "SkillQuickStatusLabel") as Label).text.contains("비어 있음"), "v19: [해제] hides again and the status reads 비어 있음 for the empty slot")
	await _tap_control(v19_town.skill_icon_button("dash"))
	await _wait(2)
	check(v19_town.skill_detail_title_label().text == "돌진 1/3" and v19_town.skill_detail_equip_button().visible, "v19: after unequip the skill is still learned — popup shows 돌진 1/3 with [장착]")
	await _tap_control(v19_town.skill_detail_equip_button())
	await _wait(3)
	check(str(gs.character_slot_skill(4).get("id", "")) == "dash", "v19: [장착] re-equips the learned, unequipped 돌진 into the selected slot")
	# 패시브 팝업
	await _tap_control(v19_town.skill_icon_button("mp_eater"))
	await _wait(2)
	check(v19_town.skill_detail_title_label().text == "MP 이터 1/4" and (_find(v19_town, "SkillDetailTypeLabel") as Label).text == "패시브", "v19: passive popup title MP 이터 1/4 · 패시브")
	check(not v19_town.skill_detail_equip_button().visible and v19_town.skill_detail_passive_label().visible and v19_town.skill_detail_passive_label().text == "패시브 (자동 적용)", "v19: passive popup hides [장착] and shows '패시브 (자동 적용)'")
	check(v19_town.skill_detail_tier_visible(3) and v19_town.skill_detail_tier_text(0).contains("100%") and v19_town.skill_detail_tier_text(1).contains("90%"), "v19: MP 이터 popup lists 4 tiers with BALANCE numbers (100% · 90%)")
	# 미습득 액티브 팝업
	await _tap(Vector2(20.0, 640.0))
	await _wait(2)
	check(not v19_town.skill_detail_visible(), "v19: tapping the dark scrim closes the popup")
	await _tap_control(v19_town.skill_icon_button("whirlwind"))
	await _wait(2)
	check(v19_town.skill_detail_title_label().text == "회전 베기 0/3" and not v19_town.skill_detail_equip_button().visible and v19_town.skill_detail_note_label().visible and v19_town.skill_detail_note_label().text.contains("미습득"), "v19: unlearned skill popup shows 0/3, hides [장착] and says 미습득")
	check(v19_town.skill_detail_tier_visible(2) and not v19_town.skill_detail_tier_visible(3) and (_find(v19_town, "SkillDetailTier_1") as Label).get_theme_color("font_color").g < 0.75, "v19: unlearned skill's tier lines are all grey")
	await _tap_control(v19_town.skill_icon_button("whirlwind"))
	await _wait(2)
	await _tap_control(_find(v19_town, "SkillDetailCloseButton") as Button)
	await _wait(2)
	# 직업별 기본 무기 — 레인저 활 · 메이지 지팡이
	gs.create_character(1, "하린", "female", "ranger", "bob", "black", v19_stats)
	gs.create_character(2, "도니", "female", "mage", "wave", "white", v19_stats)
	check(gs.set_active_slot(1), "v19: switch active character to ranger slot")
	v19_town._refresh_skills_tab()
	await _wait(2)
	check(str(v19_arc.get("weapon_kind")) == "bow" and v19_town.skill_icon_button("double_shot") != null and v19_town.skill_icon_button("slash") == null, "v19: ranger skills tab draws a bow weapon circle and lists ranger skills")
	check(gs.set_active_slot(2), "v19: switch active character to mage slot")
	v19_town._refresh_skills_tab()
	await _wait(2)
	check(str(v19_arc.get("weapon_kind")) == "staff" and v19_town.skill_icon_button("fireball") != null and v19_town.skill_icon_button("double_shot") == null, "v19: mage skills tab draws a staff weapon circle and lists mage skills")
	check(gs.set_active_slot(0), "v19: restore active character to the warrior slot")
	v19_town._refresh_hud()
	v19_town._refresh_skills_tab()
	await _wait(2)
	check(str(v19_arc.get("weapon_kind")) == "sword", "v19: restoring the warrior switches the weapon circle back to a sword")
	# 터치 스크롤 — 새 2분할 UI 의 스크롤들도 v16 터치 스크롤 준비 완료
	var v19_skills_scroll: ScrollContainer = _find(v19_town, "SkillsScroll") as ScrollContainer
	check(v19_skills_scroll != null and bool(v19_skills_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(v19_skills_scroll), "v19: SkillsScroll is touch-scroll ready with PASS children")
	await _tap_control(_find(v19_town, "MenuTab_bag") as Button)
	await _wait(2)
	var v19_bag_stats_scroll: ScrollContainer = _find(v19_town, "BagStatsScroll") as ScrollContainer
	var v19_bag_auto_scroll: ScrollContainer = _find(v19_town, "BagAutoUseScroll") as ScrollContainer
	check(v19_bag_stats_scroll != null and bool(v19_bag_stats_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(v19_bag_stats_scroll), "v19: BagStatsScroll (스탯정보) is touch-scroll ready")
	check(v19_bag_auto_scroll != null and bool(v19_bag_auto_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(v19_bag_auto_scroll), "v19: BagAutoUseScroll (자동사용) is touch-scroll ready")
	var v19_bag_scroll2: ScrollContainer = _find(v19_town, "BagScroll") as ScrollContainer
	check(v19_bag_scroll2 != null and bool(v19_bag_scroll2.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(v19_bag_scroll2), "v19: 5-column BagScroll is touch-scroll ready")
	var v19_scroll_before: int = v19_bag_scroll2.scroll_vertical
	await _drag_scroll_up(v19_bag_scroll2, 8, 22.0)
	check(v19_bag_scroll2.scroll_vertical > v19_scroll_before, "v19: dragging up on the 5-column bag grid scrolls it (%d → %d)" % [v19_scroll_before, v19_bag_scroll2.scroll_vertical])
	v19_bag_scroll2.scroll_vertical = 0
	await _wait(2)
	# 아이템 정보 팝업(오버레이) — 가방 페이지 위에 뜨고 닫힌다
	var v19_pot_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			v19_pot_uid = int(item.get("uid", -1))
	check(v19_pot_uid > 0, "v19: starter bag has 체력 물약 for the overlay check")
	await _tap_control(_find(v19_town, "BagItemButton_%d" % v19_pot_uid) as Button)
	await _wait(2)
	var v19_overlay: Control = _find(v19_town, "BagItemInfoOverlay") as Control
	var v19_info_card: PanelContainer = _find(v19_town, "BagItemInfoPanel") as PanelContainer
	check(v19_overlay != null and v19_overlay.visible and v19_info_card != null and v19_info_card.visible, "v19: tapping a bag item opens the BagItemInfoPanel overlay card")
	check(v19_info_card.get_global_rect().position.x >= 0.0 and v19_info_card.get_global_rect().end.x <= 720.5 and v19_info_card.get_global_rect().position.y >= 0.0 and v19_info_card.get_global_rect().end.y <= 1280.5, "v19: item info card fits inside the 720x1280 viewport (%s)" % str(v19_info_card.get_global_rect()))
	_check_tappable(_find(v19_town, "BagInfoActionButton") as Button, "v19 BagInfoActionButton")
	await _tap(Vector2(85.0, 420.0))
	await _wait(2)
	check(not v19_overlay.visible and not v19_info_card.visible, "v19: tapping the dark info backdrop closes the item info card")
	check(v19_modal.visible, "v19: closing the item info card keeps the inventory modal open")
	# 닫기 · 다시 열기
	await _tap_control(_find(v19_town, "MenuCloseButton") as Button)
	await _wait(2)
	check(not v19_modal.visible, "v19: ✕ closes the redesigned menu modal")

	_finish()


func _v19_col_close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.002 and absf(a.g - b.g) < 0.002 and absf(a.b - b.b) < 0.002 and absf(a.a - b.a) < 0.01


func _finish() -> void:
	print("TEST_RESULT passed=%d failures=%d" % [passed, failures.size()])
	for f in failures:
		print(" - ", f)
	quit(0 if failures.is_empty() else 1)
