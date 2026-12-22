extends SceneTree

## 마을 광장(Town) 통합 회귀 테스트 — 캐릭터 생성 → 게임 입장 → 마을 광장.
##
## 실행:
##   godot --headless --path . -s tests/test_town_scene.gd
##
## 720×1280 세로 화면에서 검증한다:
##  - Main 화면의 [게임 입장 ▶] → Town.tscn 전환 · GameSession 활성 캐릭터/시작 아이템
##  - 마을 배경(1600×1600) · Camera2D 경계 고정 · 플레이어 SD 스프라이트 레이어 · 이동/충돌/좌우 반전
##  - 가상 조이스틱 터치 드래그 · HUD(이름 · Lv · HP/MP · 골드) · 하단 채팅/말풍선
##  - NPC 4명 대화(잡화상인 구매 · 대장장이 · 거래소 · 사냥터 포탈)
##  - 다른 모험가 4명 · 가방/장비(9칸) 모달 · 스탯 모달 · 마을 안내 모달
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


## 플레이어를 대상 액터 옆의 걸을 수 있는 칸으로 옮겨 화면 중앙 근처에 오게 한 뒤,
## 실제 화면 좌표를 터치해 액터를 선택한다.
func _tap_actor(town: Node, actor: Node) -> void:
	var player = town.player_actor()
	var offsets := [Vector2(0.0, 96.0), Vector2(0.0, -96.0), Vector2(-96.0, 0.0), Vector2(96.0, 0.0), Vector2(0.0, 0.0)]
	var chosen: Vector2 = actor.position
	for offset in offsets:
		var spot: Vector2 = actor.position + offset
		if town.is_walkable(spot):
			chosen = spot
			break
	player.position = chosen
	await _wait(3)
	var hit_offset := Vector2(0.0, -76.0) if actor.is_portal else Vector2(0.0, -56.0)
	var screen_pos: Vector2 = actor.get_global_transform_with_canvas() * hit_offset
	await _tap(screen_pos)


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
	check((active.get("inventory", []) as Array).size() == 4, "Starter bag items granted (4 stacks)")
	var equipment: Dictionary = active.get("equipment", {})
	check(equipment.get("weapon") != null and str(equipment["weapon"].get("id", "")) == "starter_sword", "Starter weapon 견습생의 검 equipped")
	check(equipment.get("top") != null and equipment.get("shoes") != null, "Starter armor (top/shoes) equipped")

	# =====================================================================
	# 2) 마을 배경 · Camera2D · 플레이어 SD 스프라이트 레이어
	# =====================================================================
	var map_sprite: Sprite2D = town.get_node_or_null("MapSprite")
	check(map_sprite != null and map_sprite.texture != null, "MapSprite with town plaza texture exists")
	if map_sprite != null and map_sprite.texture != null:
		check(map_sprite.texture.get_size() == Vector2(1600.0, 1600.0), "Town plaza map is 1600x1600 (got %s)" % str(map_sprite.texture.get_size()))
	check(map_sprite != null and map_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "MapSprite uses TEXTURE_FILTER_NEAREST")
	check(ResourceLoader.exists("res://assets/maps/town_plaza.png"), "town_plaza.png asset exists")

	var camera: Camera2D = town.get_node_or_null("Camera2D")
	check(camera != null, "Camera2D exists")
	if camera != null:
		check(camera.limit_left == 0 and camera.limit_top == 0 and camera.limit_right == 1600 and camera.limit_bottom == 1600, "Camera2D clamped to map bounds (0,0)-(1600,1600)")
		check(camera.enabled, "Camera2D enabled")

	var player = town.player_actor()
	check(player != null and player.is_player, "Player actor is set up")
	check(player.base_sprite_name() == "base_warrior_male", "Player layers base_warrior_male (got %s)" % player.base_sprite_name())
	check(player.hair_sprite_name() == "hair_m_shortcut", "Player layers hair_m_shortcut overlay (got %s)" % player.hair_sprite_name())
	var brown: Color = gs.hair_color_value("brown")
	var expected_tint := Color(minf(brown.r * 1.30, 1.0), minf(brown.g * 1.30, 1.0), minf(brown.b * 1.30, 1.0), 1.0)
	check(player.hair_modulate().is_equal_approx(expected_tint), "Player hair overlay tinted brown (%s)" % str(player.hair_modulate()))
	check(player.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Player actor uses TEXTURE_FILTER_NEAREST")
	check(player.nameplate_text() == "원규", "Player nameplate shows nickname 원규")
	check(player.roleplate_text() == "[워리어]", "Player roleplate shows [워리어]")
	check(town.is_walkable(player.position), "Player spawns on a walkable tile (%s)" % str(player.position))
	for sprite_name in ["base_warrior_male", "hair_m_shortcut", "base_ranger_female", "hair_f_ponytail", "base_mage_female", "hair_f_wave", "base_warrior_male", "hair_m_buzz"]:
		var path: String = "res://assets/sprites/%s.png" % sprite_name
		check(ResourceLoader.exists(path) and load(path) is Texture2D, "SD sprite texture loads: %s" % sprite_name)
	var player_base_tex = load("res://assets/sprites/base_warrior_male.png")
	check(player_base_tex != null and player_base_tex.get_size() == Vector2(128.0, 128.0), "Player base sprite is 128x128")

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
	var back_button: Button = _find(town, "BackButton")
	var bag_button: Button = _find(town, "BagButton")
	var stats_button: Button = _find(town, "StatsButton")
	var guide_button: Button = _find(town, "GuideButton")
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
	check(hud_portrait != null and hud_portrait.base_sprite_name() == "base_warrior_male" and hud_portrait.hair_sprite_name() == "hair_m_shortcut", "HUD portrait layers base_warrior_male + hair_m_shortcut")
	check(back_button != null and back_button.text.contains("캐릭터 선택"), "← 캐릭터 선택 button exists")
	_check_tappable(back_button, "BackButton")
	_check_tappable(bag_button, "BagButton")
	_check_tappable(stats_button, "StatsButton")
	_check_tappable(guide_button, "GuideButton")
	check(bag_button.text.contains("가방/장비") and stats_button.text.contains("스탯") and guide_button.text.contains("마을 안내"), "Side buttons labelled 가방/장비 · 스탯 · 마을 안내")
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
	check(npc_portal != null and npc_portal.is_portal and npc_portal.roleplate_text() == "[곧 오픈]", "사냥터 포탈 marked as portal with [곧 오픈] tag")
	check(npc_shop != null and npc_shop.base_sprite_name() == "base_novice_male", "잡화상인 uses novice male sprite")
	check(npc_smith != null and npc_smith.base_sprite_name() == "base_warrior_male" and npc_smith.hair_sprite_name() == "hair_m_perm", "대장장이 uses warrior male + hair_m_perm")
	check(npc_exchange != null and npc_exchange.base_sprite_name() == "base_mage_female" and npc_exchange.hair_sprite_name() == "hair_f_bob", "거래소 관리인 uses mage female + hair_f_bob")
	for npc in [npc_shop, npc_smith, npc_exchange]:
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % npc.base_sprite_name()), "NPC base sprite exists: %s" % npc.base_sprite_name())
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % npc.hair_sprite_name()), "NPC hair sprite exists: %s" % npc.hair_sprite_name())

	var partners: Dictionary = town.partner_actors()
	check(partners.size() == 4, "4 simulated online players spawned (got %d)" % partners.size())
	for partner_name in ["검성민수", "궁수하린", "법사도니", "초보영수"]:
		check(partners.has(partner_name), "Simulated player %s present" % partner_name)
	var combos: Dictionary = {}
	for partner_name in partners:
		var actor = partners[partner_name]
		combos["%s|%s|%s" % [actor.class_id, actor.gender, actor.hair_style]] = true
		check(actor.base_sprite_name() != "", "%s has a base sprite" % partner_name)
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % actor.base_sprite_name()), "%s base sprite exists (%s)" % [partner_name, actor.base_sprite_name()])
		check(ResourceLoader.exists("res://assets/sprites/%s.png" % actor.hair_sprite_name()), "%s hair sprite exists (%s)" % [partner_name, actor.hair_sprite_name()])
		check(town.is_walkable(actor.position), "%s stands on walkable plaza tile" % partner_name)
		check(actor.nameplate_text() == partner_name, "%s nameplate shows nickname" % partner_name)
		check(actor.roleplate_text().begins_with("[") and actor.roleplate_text().ends_with("]"), "%s roleplate shows [직업]" % partner_name)
	check(combos.size() == 4, "Simulated players use 4 distinct class/gender/hair combinations")
	check(partners["검성민수"].base_sprite_name() == "base_warrior_male" and partners["검성민수"].hair_sprite_name() == "hair_m_shortcut", "검성민수 = warrior male + hair_m_shortcut")
	check(partners["궁수하린"].base_sprite_name() == "base_ranger_female" and partners["궁수하린"].hair_sprite_name() == "hair_f_ponytail", "궁수하린 = ranger female + hair_f_ponytail")
	check(partners["법사도니"].base_sprite_name() == "base_mage_female" and partners["법사도니"].hair_sprite_name() == "hair_f_wave", "법사도니 = mage female + hair_f_wave")
	check(partners["초보영수"].base_sprite_name() == "base_warrior_male" and partners["초보영수"].hair_sprite_name() == "hair_m_buzz", "초보영수 = warrior male + hair_m_buzz")

	# =====================================================================
	# 5) 이동 · 충돌 경계 · 좌우 반전 · Camera2D 클램프
	# =====================================================================
	for i in range(700):
		town.step_player(Vector2(-1.0, -1.0), 0.05)
	check(town.is_walkable(player.position), "After long up-left walk the player is still on a walkable tile (%s)" % str(player.position))
	check(player.position.x >= 28.0 - 0.5 and player.position.y >= 367.0 - 0.5, "Player clamped at left/top edge of plaza (%s)" % str(player.position))
	check(player.facing_sign() == -1 and player.flip_h(), "Walking left flips the sprite (facing=%d)" % player.facing_sign())
	check(player.is_walking, "Player marked walking while moving")

	for i in range(1200):
		town.step_player(Vector2(1.0, 0.0), 0.05)
	check(player.position.x <= 1572.0 + 0.5, "Player clamped at right edge of plaza (x=%.1f)" % player.position.x)
	check(player.facing_sign() == 1 and not player.flip_h(), "Walking right flips the sprite back (facing=%d)" % player.facing_sign())
	town.step_player(Vector2.ZERO, 0.016)
	check(not player.is_walking, "Player stops walking when direction is zero")

	# 분수대 충돌 — 분수 아래에서 위로 계속 걸어도 분수대를 통과하지 못한다.
	player.position = Vector2(800.0, 1040.0)
	for i in range(240):
		town.step_player(Vector2(0.0, -1.0), 0.05)
	check(player.position.y >= 991.0 - 0.5, "Fountain blocks the player from walking through (y=%.1f)" % player.position.y)
	check(town.is_walkable(player.position), "Player rests on a walkable tile beside the fountain")
	# 위쪽 성문(지도 위쪽 경계)으로 계속 걸어도 광장 밖으로 나가지 못한다.
	player.position = Vector2(800.0, 420.0)
	for i in range(160):
		town.step_player(Vector2(0.0, -1.0), 0.05)
	check(player.position.y >= 367.0 - 0.5, "North plaza edge stops the player before the town wall (y=%.1f)" % player.position.y)

	# Camera2D follow + clamp
	player.position = Vector2(100.0, 760.0)
	await _wait(3)
	check(absf(camera.position.x - player.position.x) <= 1.0 and absf(camera.position.y - (player.position.y - 40.0)) <= 1.0, "Camera2D follows the player (%s)" % str(camera.position))
	check(not camera.position_smoothing_enabled, "Camera2D position smoothing is disabled (crisp instant follow)")
	check(camera.position == camera.position.round(), "Camera2D follows on whole pixels (%s)" % str(camera.position))
	var screen_center: Vector2 = camera.get_screen_center_position()
	check(screen_center.x >= 360.0 - 1.0, "Camera clamped at left map bound (center.x=%.1f)" % screen_center.x)
	player.position = Vector2(1500.0, 700.0)
	await _wait(3)
	screen_center = camera.get_screen_center_position()
	check(screen_center.x <= 1240.0 + 1.0, "Camera clamped at right map bound (center.x=%.1f)" % screen_center.x)
	# 플레이어를 시작 위치로 복귀
	player.position = Vector2(800.0, 1078.0)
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
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(120.0, 810.0)
	drag.relative = Vector2(0.0, -70.0)
	Input.parse_input_event(drag)
	await _wait(3)
	check(joystick.direction.y < -0.3 and absf(joystick.direction.x) < 0.2, "Dragging up gives an upward joystick direction (%s)" % str(joystick.direction))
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
	var open_spot := Vector2(800.0, 1100.0)
	check(town.is_walkable(open_spot), "Open plaza test spot is walkable")
	# 1) 아날로그 세기와 무관하게 데드존 밖이면 누르는 순간 풀 스피드 (가속 램프 없음)
	player.position = open_spot
	town.step_player(Vector2(0.5, 0.0), 0.1)
	var dx_partial: float = player.position.x - open_spot.x
	player.position = open_spot
	town.step_player(Vector2(1.0, 0.0), 0.1)
	var dx_full: float = player.position.x - open_spot.x
	check(dx_partial == dx_full and dx_full >= 28.0 and dx_full <= 29.0, "Partial tilt and full tilt move the same full-speed distance on the first step (%s vs %s)" % [str(dx_partial), str(dx_full)])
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
	check(reversal_dx >= 28.0 and reversal_dx <= 29.0, "Reversing direction moves left at full speed on the very next step (%s -> %s)" % [str(after_right), str(player.position)])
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
	# 플레이어를 시작 위치로 복귀
	player.position = Vector2(800.0, 1078.0)
	await _wait(2)

	# =====================================================================
	# 7) 하단 채팅 — [닉네임]: 메시지 로그 + 머리 위 말풍선
	# =====================================================================
	chat_edit.text = "안녕하세요!"
	await _tap_control(chat_send_button)
	check(chat_log.text.contains("[원규]: 안녕하세요!"), "Chat log shows [원규]: 안녕하세요!")
	check(chat_edit.text == "", "Chat input cleared after sending")
	check(player.has_bubble() and player.bubble_text() == "안녕하세요!", "Player speech bubble shows the chat message (%s)" % player.bubble_text())
	check(town.chat_history().has("[원규]: 안녕하세요!"), "Chat history recorded the message")
	await _tap_control(chat_edit)
	check(chat_edit.has_focus(), "Touching ChatEdit focuses the input")
	chat_edit.text = "두 번째 메시지"
	chat_edit.text_submitted.emit(chat_edit.text)
	await _wait(2)
	check(chat_log.text.contains("[원규]: 두 번째 메시지"), "Submitting the chat edit sends the message")
	check(player.bubble_text() == "두 번째 메시지", "Speech bubble updates to the latest message")
	chat_edit.release_focus()

	# =====================================================================
	# 8) 가방/장비 모달 (〈아이모〉 스타일 9칸 장비 + 가방)
	# =====================================================================
	await _tap_control(bag_button)
	var bag_modal: Control = _find(town, "BagModal")
	check(bag_modal != null and bag_modal.visible, "Tapping 가방/장비 opens the inventory modal")
	var equip_slots: Array = []
	for i in range(9):
		var slot_button: Button = _find(town, "EquipSlot%d" % i)
		check(slot_button != null and slot_button.is_visible_in_tree(), "Equipment slot %d exists" % i)
		equip_slots.append(slot_button)
	check(equip_slots[0].text.contains("무기") and equip_slots[0].text.contains("견습생의 검"), "Weapon slot shows equipped 견습생의 검 (%s)" % equip_slots[0].text)
	check(equip_slots[3].text.contains("상의") and equip_slots[3].text.contains("수련생 상의"), "Top slot shows equipped 수련생 상의")
	check(equip_slots[6].text.contains("신발") and equip_slots[6].text.contains("가죽 신발"), "Shoes slot shows equipped 가죽 신발")
	check(equip_slots[2].text.contains("—"), "Empty hat slot shows —")
	var bag_portrait = _find(town, "BagPortrait")
	check(bag_portrait != null and bag_portrait.base_sprite_name() == "base_warrior_male" and bag_portrait.hair_sprite_name() == "hair_m_shortcut", "Inventory modal center portrait layers the player's SD sprite")
	var bag_gold_label: Label = _find(town, "BagGoldLabel")
	check(bag_gold_label != null and bag_gold_label.text.contains("5,000"), "Inventory modal gold shows 5,000 G (%s)" % (bag_gold_label.text if bag_gold_label != null else "<null>"))
	var bag_items_grid: GridContainer = _find(town, "BagItemsGrid")
	check(bag_items_grid != null, "Bag items grid exists")
	check(bag_items_grid.get_child_count() == gs.active_inventory().size(), "Bag grid lists every inventory item (%d)" % bag_items_grid.get_child_count())
	var bag_texts: Array = []
	for child in bag_items_grid.get_children():
		bag_texts.append(child.text)
	var bag_joined: String = "\n".join(bag_texts)
	check(bag_joined.contains("체력 물약 x5"), "Bag shows 체력 물약 x5")
	check(bag_joined.contains("마력 물약 x3"), "Bag shows 마력 물약 x3")
	check(bag_joined.contains("무쇠 장갑"), "Bag shows 무쇠 장갑")
	check(bag_joined.contains("천 모자"), "Bag shows 천 모자")

	# 가방 아이템 터치 → 장착 → 장비 칸 터치 → 해제
	var glove_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "iron_glove":
			glove_uid = int(item.get("uid", -1))
	check(glove_uid > 0, "무쇠 장갑 uid found")
	var glove_button: Button = _find(town, "BagItemButton_%d" % glove_uid)
	check(glove_button != null, "Bag item button for 무쇠 장갑 exists")
	await _tap_control(glove_button)
	var eq_now: Dictionary = gs.active_equipment()
	check(eq_now.get("glove") != null and str(eq_now["glove"].get("id", "")) == "iron_glove", "Tapping 무쇠 장갑 in bag equips it to the glove slot")
	check(equip_slots[5].text.contains("무쇠 장갑"), "Glove slot now shows 무쇠 장갑")
	await _tap_control(equip_slots[5])
	eq_now = gs.active_equipment()
	check(eq_now.get("glove") == null, "Tapping the glove slot unequips it back to the bag")
	check(gs.find_item_index(gs.active_inventory(), glove_uid) >= 0, "Unequipped 무쇠 장갑 returns to the bag with the same uid")

	var bag_close_button: Button = _find(town, "BagCloseButton")
	_check_tappable(bag_close_button, "BagCloseButton")
	await _tap_control(bag_close_button)
	check(not bag_modal.visible, "BagCloseButton closes the inventory modal")

	# =====================================================================
	# 9) 스탯 모달 · 마을 안내 모달
	# =====================================================================
	await _tap_control(stats_button)
	var stats_modal: Control = _find(town, "StatsModal")
	check(stats_modal != null and stats_modal.visible, "Tapping 스탯 opens the stats modal")
	for pair in [["str", "12"], ["vit", "12"], ["int", "7"], ["dex", "7"], ["mp", "7"], ["luk", "7"]]:
		var stat_label: Label = _find(town, "StatValue_" + str(pair[0]))
		check(stat_label != null and stat_label.text == str(pair[1]), "Stats modal shows %s = %s" % [str(pair[0]), str(pair[1])])
	var stats_grid: GridContainer = _find(town, "StatsGrid")
	check(stats_grid != null and stats_grid.get_child_count() == 6, "Stats modal lists all 6 stats (힘·체력·지능·민첩·마나·행운)")
	var stats_texts: Array = []
	for cell in stats_grid.get_children():
		stats_texts.append(cell.get_child(0).text)
	var stats_joined: String = " | ".join(stats_texts)
	check(stats_joined.contains("힘") and stats_joined.contains("체력") and stats_joined.contains("지능") and stats_joined.contains("민첩") and stats_joined.contains("마나") and stats_joined.contains("행운"), "Stats modal labels 힘·체력·지능·민첩·마나·행운")
	var stats_header: Label = _find(town, "StatsHeaderLabel")
	check(stats_header != null and stats_header.text.contains("원규") and stats_header.text.contains("Lv.1"), "Stats modal header shows nickname and Lv.1")
	await _tap_control(_find(town, "StatsCloseButton"))
	check(not stats_modal.visible, "StatsCloseButton closes the stats modal")

	await _tap_control(guide_button)
	var guide_modal: Control = _find(town, "GuideModal")
	var guide_body: Label = _find(town, "GuideBody")
	check(guide_modal != null and guide_modal.visible, "Tapping 마을 안내 opens the guide modal")
	check(guide_body != null and guide_body.text.contains("잡화상인") and guide_body.text.contains("사냥터 포탈") and guide_body.text.contains("1:1 거래"), "Guide modal lists NPCs and 1:1 trade")
	await _tap_control(_find(town, "GuideCloseButton"))
	check(not guide_modal.visible, "GuideCloseButton closes the guide modal")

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
	await _tap_control(buy_potion)
	check(gs.active_gold() == gold_before_shop - 80, "Buying 체력 물약 deducts 80 G (gold=%d)" % gs.active_gold())
	var potion_count: int = 0
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			potion_count = int(item.get("count", 0))
	check(potion_count == 6, "Purchased 체력 물약 stacks to x6 (got %d)" % potion_count)
	check(npc_status.text.contains("구매 완료"), "Shop status confirms the purchase (%s)" % npc_status.text)
	check(gold_label.text.contains("4,920"), "HUD gold counter updates after purchase (%s)" % gold_label.text)
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "NpcDialogCloseButton closes the dialog")

	await _tap_actor(town, npc_smith)
	check(npc_dialog.visible and npc_title.text.contains("대장장이"), "Tapping 대장장이 opens the enhancement preview dialog")
	check(npc_body.text.contains("강화") and npc_body.text.contains("안전") and npc_body.text.contains("증발"), "대장장이 dialog previews the enhancement rules")
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "Closing 대장장이 dialog")

	await _tap_actor(town, npc_exchange)
	check(npc_dialog.visible and npc_title.text.contains("거래소 관리인"), "Tapping 거래소 관리인 opens the exchange preview dialog")
	check(npc_body.text.contains("거래소") and npc_body.text.contains("1:1 거래"), "거래소 관리인 dialog previews exchange and mentions 1:1 trade")
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "Closing 거래소 관리인 dialog")

	await _tap_actor(town, npc_portal)
	check(npc_dialog.visible and npc_title.text.contains("사냥터 포탈"), "Tapping 사냥터 포탈 opens the hunting ground notice")
	check(npc_body.text.contains("준비 중") or npc_body.text.contains("곧 오픈"), "사냥터 포탈 notice says 준비 중 / 곧 오픈")
	await _tap_control(npc_close)
	check(not npc_dialog.visible, "Closing 사냥터 포탈 dialog")

	# =====================================================================
	# 11) 다른 모험가 터치 → 메뉴(1:1 거래 신청 · 정보 보기) → 정보 보기
	# =====================================================================
	var partner = partners["검성민수"]
	await _tap_actor(town, partner)
	var player_menu: Control = _find(town, "PlayerMenu")
	var player_menu_title: Label = _find(town, "PlayerMenuTitle")
	var trade_request_button: Button = _find(town, "TradeRequestButton")
	var info_button: Button = _find(town, "InfoButton")
	check(player_menu != null and player_menu.visible, "Tapping another player opens the quick player menu")
	check(player_menu_title != null and player_menu_title.text.contains("검성민수") and player_menu_title.text.contains("워리어"), "Player menu title shows 검성민수 [워리어]")
	check(trade_request_button != null and trade_request_button.text == "1:1 거래 신청", "Player menu has 1:1 거래 신청 button")
	check(info_button != null and info_button.text == "정보 보기", "Player menu has 정보 보기 button")
	_check_tappable(trade_request_button, "TradeRequestButton")
	_check_tappable(info_button, "InfoButton")
	await _tap_control(info_button)
	var info_modal: Control = _find(town, "PlayerInfoModal")
	var info_body: Label = _find(town, "PlayerInfoBody")
	check(info_modal != null and info_modal.visible, "정보 보기 opens the player info modal")
	check(info_body.text.contains("6대 스탯") and info_body.text.contains("STR 15"), "Player info shows 검성민수 stats (%s)" % info_body.text)
	var info_title: Label = _find(town, "PlayerInfoTitle")
	check(info_title != null and info_title.text.contains("검성민수"), "Player info title shows 검성민수")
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
	check(trade_title != null and trade_title.text.contains("1:1 거래") and trade_title.text.contains("검성민수"), "Trade modal title shows 1:1 거래 · 검성민수")
	check(gold_button != null and gold_button.text == "골드 입력", "Trade modal has 골드 입력 button")
	check(offer_button != null and offer_button.text.contains("아이템 올리기"), "Trade modal has 아이템 올리기 button")
	check(lock_button != null and lock_button.text == "잠금(Lock)", "Trade modal has 잠금(Lock) button")
	check(confirm_button != null and confirm_button.text == "거래 확정(Confirm)", "Trade modal has 거래 확정(Confirm) button")
	check(confirm_button.disabled, "거래 확정(Confirm) disabled before lock")
	check(lock_button.disabled, "잠금(Lock) disabled while my offer is empty")
	check(partner_gold_label.text.contains("800"), "Partner offer shows 800 G (%s)" % partner_gold_label.text)
	check(partner_items_label.text.contains("+3 강철 검"), "Partner offer shows +3 강철 검 (%s)" % partner_items_label.text)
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
	await _tap_control(offer_button)
	check(picker_panel.visible, "아이템 올리기 opens the bag item picker")
	var pick_button: Button = _find(town, "TradePickButton_%d" % glove_uid_2)
	check(pick_button != null and pick_button.text.contains("무쇠 장갑"), "Picker lists 무쇠 장갑 from my bag")
	await _tap_control(pick_button)
	check((town.trade_state()["my_uids"] as Array).has(glove_uid_2), "Picking 무쇠 장갑 adds it to my offer")
	check(my_items_label.text.contains("무쇠 장갑"), "My offer label lists 무쇠 장갑 (%s)" % my_items_label.text)

	# 잠금(Lock) → 양쪽 잠금 · 거래 확정 활성화
	await _tap_control(lock_button)
	check(bool(town.trade_state()["locked"]) and bool(town.trade_state()["partner_locked"]), "잠금(Lock) locks my offer and the partner's")
	check(not confirm_button.disabled, "거래 확정(Confirm) enabled after both sides lock")
	check(status_label.text.contains("잠금"), "Status label explains both sides are locked")

	var partner_state: Dictionary = gs.partner_state("검성민수")
	var my_gold_before: int = gs.active_gold()
	var partner_gold_before: int = int(partner_state.get("gold", 0))
	var my_inventory_before: Array = gs.active_inventory()
	var partner_inventory_before: Array = partner_state.get("inventory", [])
	check(gs.find_item_index(my_inventory_before, glove_uid_2) >= 0, "무쇠 장갑 still in my bag before confirm")
	var steel_uid: int = -1
	for item in partner_inventory_before:
		if str(item.get("id", "")) == "steel_sword":
			steel_uid = int(item.get("uid", -1))
	check(steel_uid > 0, "Partner holds +3 강철 검 before trade")

	await _tap_control(confirm_button)
	check(not trade_modal.visible, "Trade modal closes after 거래 확정(Confirm)")
	var trade_result: Dictionary = town.last_trade_result()
	check(bool(trade_result.get("ok", false)), "GameSession.execute_trade reported success")
	check(gs.active_gold() == my_gold_before - 1000 + 800, "My gold updated by trade: -1000 +800 (before=%d after=%d)" % [my_gold_before, gs.active_gold()])
	check(int(gs.partner_state("검성민수").get("gold", 0)) == partner_gold_before + 1000 - 800, "Partner gold updated by trade: +1000 -800 (before=%d after=%d)" % [partner_gold_before, int(gs.partner_state("검성민수").get("gold", 0))])
	check(gs.find_item_index(gs.active_inventory(), glove_uid_2) < 0, "Offered 무쇠 장갑 left my bag")
	check(gs.find_item_index(gs.active_inventory(), steel_uid) >= 0, "Received +3 강철 검 entered my bag")
	var partner_after: Dictionary = gs.partner_state("검성민수")
	check(gs.find_item_index(partner_after.get("inventory", []), glove_uid_2) >= 0, "Partner received 무쇠 장갑")
	check(gs.find_item_index(partner_after.get("inventory", []), steel_uid) < 0, "Partner's +3 강철 검 left their bag")
	var expected_gold_text: String = "%s G" % town._format_gold(gs.active_gold())
	check(gold_label.text.contains(expected_gold_text), "HUD gold counter reflects trade result (%s vs %s)" % [gold_label.text, expected_gold_text])
	check(chat_log.text.contains("1:1 거래 완료") and chat_log.text.contains("검성민수"), "Chat log records the completed 1:1 trade")
	check(partner.has_bubble() and partner.bubble_text().contains("거래"), "Partner speech bubble thanks after the trade (%s)" % partner.bubble_text())

	# 거래 후 가방/장비 모달에도 반영되는지
	await _tap_control(bag_button)
	check(bag_modal.visible, "Bag modal reopens after trade")
	var bag_texts_after: Array = []
	for child in bag_items_grid.get_children():
		bag_texts_after.append(child.text)
	var bag_joined_after: String = "\n".join(bag_texts_after)
	check(bag_joined_after.contains("+3 강철 검"), "Bag modal shows the received +3 강철 검")
	check(not bag_joined_after.contains("무쇠 장갑"), "Bag modal no longer lists the traded 무쇠 장갑")
	check((_find(town, "BagGoldLabel") as Label).text.contains(expected_gold_text), "Bag modal gold reflects the trade")
	await _tap_control(bag_close_button)
	check(not bag_modal.visible, "Bag modal closes again")

	# =====================================================================
	# 13) ← 캐릭터 선택 → Main 화면으로 복귀
	# =====================================================================
	await _tap_control(back_button)
	await _wait(5)
	check(current_scene != null and current_scene.name == "Main", "← 캐릭터 선택 returns to the character select scene (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))

	_finish()


func _finish() -> void:
	print("TEST_RESULT passed=%d failures=%d" % [passed, failures.size()])
	for f in failures:
		print(" - ", f)
	quit(0 if failures.is_empty() else 1)
