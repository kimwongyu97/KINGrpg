extends SceneTree

## Android 터치 회귀 테스트 — 캐릭터 생성 화면 버튼 먹통 버그.
##
## 실행:
##   godot --headless --path . -s tests/test_character_creation_touch.gd
##
## 720x1280 세로 화면에서 실제 InputEventScreenTouch(탭)를 Input 파이프라인에 넣어
## 캐릭터 생성 화면(ClassView)의 모든 버튼이 실제로 눌리는지 검증한다.
## 터치가 화면의 어느 Control 에 닿는지(최상단 히트 테스트)도 함께 검사한다.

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


## Godot Viewport GUI 히트 테스트를 흉내 낸다.
## 나중 자식이 위에 그려지므로 역순으로 내려가고, visible_in_tree · clip_contents ·
## mouse_filter(IGNORE 는 통과) · 전역 사각형을 모두 반영한다.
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


## Android 손가락 탭 — InputEventScreenTouch 를 Input 파이프라인에 넣는다.
## (Godot 는 emulate_mouse_from_touch 로 마우스 클릭을 합성해 GUI 로 전달함)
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
	var rect: Rect2 = control.get_global_rect()
	check(control.is_visible_in_tree(), "%s is visible" % name)
	check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s has non-zero rect %s" % [name, str(rect)])
	var hit: Control = _hit_test(root, rect.get_center())
	check(hit == control, "%s receives the touch at its center (hit=%s)" % [name, _hit_label(control)])
	check(control.mouse_filter == Control.MOUSE_FILTER_STOP, "%s has mouse_filter STOP" % name)


func _run() -> void:
	await _wait(2)
	# Android 세로 화면(720x1280)과 같은 캔버스 크기로 맞춘다.
	root.size = VIEWPORT_SIZE
	await _wait(2)
	check(root.get_visible_rect().size == Vector2(VIEWPORT_SIZE), "Viewport is 720x1280 (got %s)" % str(root.get_visible_rect().size))

	# -s 로 실행한 SceneTree 스크립트는 컴파일 시점에 오토로드 식별자를 모르므로 런타임에 찾는다.
	var gs: Node = root.get_node("GameSession")

	var main: Control = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(3)

	var center_overlay: Control = main.get_node("Center")
	var slot_view: Control = main.get_node("%SlotView")
	var class_scroll: ScrollContainer = main.get_node("%ClassScroll")
	var class_view: Control = main.get_node("%ClassView")
	check(center_overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "SlotView wrapper Center has mouse_filter IGNORE")
	check(slot_view.mouse_filter == Control.MOUSE_FILTER_IGNORE, "SlotView has mouse_filter IGNORE")

	# ---------- 슬롯 화면: 터치로 슬롯 선택 → [캐릭터 생성] 탭 ----------
	var slot1: Button = main.get_node("%Slot1Button")
	var slot2: Button = main.get_node("%Slot2Button")
	var slot3: Button = main.get_node("%Slot3Button")
	var create_btn: Button = main.get_node("%CreateCharacterButton")
	var delete_btn: Button = main.get_node("%DeleteCharacterButton")
	var back_btn: Button = main.get_node("%BackButton")
	for pair in [[slot1, "Slot1Button"], [slot2, "Slot2Button"], [slot3, "Slot3Button"], [back_btn, "BackButton"]]:
		_check_tappable(pair[0], pair[1])
	check(create_btn.disabled, "Create button disabled before slot select")

	# ---------- 빈 슬롯: 스프라이트 미리보기는 숨기고 + 표시를 보여 준다 ----------
	var slot1_portrait = slot1.find_child("SlotPortrait1", true, false)
	var slot2_portrait = slot2.find_child("SlotPortrait2", true, false)
	var slot3_portrait = slot3.find_child("SlotPortrait3", true, false)
	check(slot1_portrait != null and slot2_portrait != null and slot3_portrait != null, "Each slot card has a CharacterPortrait sprite preview child")
	for p in [slot1_portrait, slot2_portrait, slot3_portrait]:
		check(p != null and not p.visible, "Empty slot hides its sprite preview")
		check(p != null and p.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Slot sprite preview ignores the mouse so it never blocks slot taps")
		check(p != null and p.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Slot sprite preview uses nearest-neighbor filtering for crisp pixels")
	var slot1_empty_mark: Label = slot1.find_child("SlotEmptyMark1", true, false) as Label
	check(slot1_empty_mark != null and slot1_empty_mark.visible and slot1_empty_mark.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Empty slot shows a clean + placeholder that ignores touches")

	await _tap_control(slot1)
	check(main._selected_slot == 0, "Tapping Slot1Button selects slot 1 via touch")
	check(not create_btn.disabled and delete_btn.disabled, "Empty slot: create enabled, delete disabled")
	_check_tappable(create_btn, "CreateCharacterButton")

	await _tap_control(create_btn)
	check(class_view.visible and class_scroll.visible and not slot_view.visible, "Tapping CreateCharacterButton opens class creation view via touch")
	await _wait(2)

	# ---------- 생성 화면: 전면 오버레이가 터치를 가로채지 않는지 ----------
	# ClassView 위 임의 지점(버튼 사이·글자 위 포함)을 훑어, 히트가 Center/SlotView 같은
	# 슬롯 화면 래퍼가 아니라 ClassScroll 하위 컨트롤에만 닿는지 확인한다.
	var class_rect: Rect2 = class_view.get_global_rect()
	var stray_hits: Array[String] = []
	for gx in range(4):
		for gy in range(12):
			var pos := Vector2(class_rect.position.x + class_rect.size.x * (gx + 0.5) / 4.0, class_rect.position.y + class_rect.size.y * (gy + 0.5) / 12.0)
			var hit: Control = _hit_test(root, pos)
			if hit == null:
				stray_hits.append("null@%s" % str(pos))
				continue
			if not class_view.is_ancestor_of(hit) and hit != class_view and hit != class_scroll and hit != main.get_node("ClassScroll/ClassCenter"):
				stray_hits.append("%s@%s" % [hit.get_path(), str(pos)])
	check(stray_hits.is_empty(), "No stray overlay captures touches over ClassView (stray=%s)" % str(stray_hits))

	# ---------- 생성 화면 버튼/입력칸 히트 테스트 ----------
	var buttons := {
		"WarriorButton": main.get_node("%WarriorButton"),
		"RangerButton": main.get_node("%RangerButton"),
		"MageButton": main.get_node("%MageButton"),
		"MaleButton": main.get_node("%MaleButton"),
		"FemaleButton": main.get_node("%FemaleButton"),
		"HairStyle1Button": main.get_node("%HairStyle1Button"),
		"HairStyle2Button": main.get_node("%HairStyle2Button"),
		"HairStyle3Button": main.get_node("%HairStyle3Button"),
		"HairStyle4Button": main.get_node("%HairStyle4Button"),
		"HairBlackButton": main.get_node("%HairBlackButton"),
		"HairWhiteButton": main.get_node("%HairWhiteButton"),
		"HairBrownButton": main.get_node("%HairBrownButton"),
		"ResetStatsButton": main.get_node("%ResetStatsButton"),
		"ConfirmButton": main.get_node("%ConfirmButton"),
		"ClassBackButton": main.get_node("%ClassBackButton"),
	}
	for stat_key in gs.STAT_ORDER:
		var prefix: String = gs.STAT_INFO[stat_key]["node"]
		buttons[prefix + "MinusButton"] = main.get_node("%" + prefix + "MinusButton")
		buttons[prefix + "PlusButton"] = main.get_node("%" + prefix + "PlusButton")
	var nickname_edit: LineEdit = main.get_node("%NicknameEdit")
	for key in buttons:
		var button: Button = buttons[key]
		_check_tappable(button, key)
	var edit_rect: Rect2 = nickname_edit.get_global_rect()
	check(nickname_edit.mouse_filter == Control.MOUSE_FILTER_STOP and edit_rect.size.x > 0.0 and edit_rect.size.y > 0.0, "NicknameEdit has rect and STOP mouse_filter")
	check(_hit_test(root, edit_rect.get_center()) == nickname_edit, "NicknameEdit receives the touch at its center (hit=%s)" % _hit_label(nickname_edit))
	for key in buttons:
		var r: Rect2 = buttons[key].get_global_rect()
		check(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= VIEWPORT_SIZE.x and r.end.y <= VIEWPORT_SIZE.y, "%s fits inside the 720x1280 viewport (%s)" % [key, str(r)])

	# 직업 선택 전 상태
	check(buttons["ConfirmButton"].disabled, "Confirm disabled before class selection")
	check(buttons["ResetStatsButton"].disabled, "Reset disabled before class selection")
	check(buttons["StrPlusButton"].disabled and buttons["StrMinusButton"].disabled, "Stat buttons disabled before class selection")

	# ---------- 직업 버튼 3종 — 실제 터치로 눌리는지 ----------
	var preview: Node = main.get_node("%CharacterPreview")
	var preview_label: Label = main.get_node("%PreviewLabel")
	# SD 도트 스프라이트 에셋(기본 바디 8종 + 헤어 오버레이 8종)이 임포트되어 로드 가능한지 확인
	var expected_sprites: Array[String] = [
		"base_novice_male", "base_novice_female",
		"base_warrior_male", "base_warrior_female",
		"base_ranger_male", "base_ranger_female",
		"base_mage_male", "base_mage_female",
		"base_male_underwear", "base_female_underwear",
		"hair_m_shortcut", "hair_m_buzz", "hair_m_perm", "hair_m_part",
		"hair_f_bob", "hair_f_long", "hair_f_ponytail", "hair_f_wave",
	]
	for sprite_name in expected_sprites:
		var sprite_path: String = "res://assets/sprites/%s.png" % sprite_name
		check(ResourceLoader.exists(sprite_path) and load(sprite_path) is Texture2D, "Sprite texture loads: %s" % sprite_name)
	check(preview.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "CharacterPreview uses nearest-neighbor texture filter for crisp pixels")
	check(preview.base_sprite_name() == "base_male_underwear", "Before class pick, preview shows the male underwear default base body")
	await _tap_control(buttons["WarriorButton"])
	check(main._selected_class == "warrior" and preview.current_class == "warrior", "Touch on WarriorButton selects warrior")
	check(preview.base_sprite_name() == "base_male_underwear" and preview.hair_sprite_name() == "hair_m_shortcut", "Warrior male preview layers base_male_underwear + hair_m_shortcut")
	check(preview_label.text == "워리어 · 검", "Preview label updates to 워리어 · 검")
	check(not buttons["ConfirmButton"].disabled and not buttons["ResetStatsButton"].disabled, "Confirm/Reset enabled after class picked")
	check(not buttons["StrPlusButton"].disabled and buttons["StrMinusButton"].disabled, "Stat + enabled (10 pt), stat - still disabled at base")

	await _tap_control(buttons["RangerButton"])
	check(main._selected_class == "ranger" and preview.current_class == "ranger" and preview_label.text == "레인저 · 활", "Touch on RangerButton selects ranger")
	check(preview.base_sprite_name() == "base_male_underwear", "Ranger male preview uses base_male_underwear")
	await _tap_control(buttons["MageButton"])
	check(main._selected_class == "mage" and preview.current_class == "mage" and preview_label.text == "메이지 · 지팡이", "Touch on MageButton selects mage")
	check(preview.base_sprite_name() == "base_male_underwear", "Mage male preview uses base_male_underwear")

	# ---------- 성별 · 헤어 스타일 · 머리색 — 실제 터치 ----------
	await _tap_control(buttons["FemaleButton"])
	check(main._selected_gender == "female" and preview.gender == "female", "Touch on FemaleButton selects female")
	check(buttons["FemaleButton"].button_pressed and not buttons["MaleButton"].button_pressed, "Female toggle is pressed")
	check(preview.base_sprite_name() == "base_female_underwear" and preview.hair_sprite_name() == "hair_f_bob", "Female mage preview uses base_female_underwear + hair_f_bob")
	check(buttons["HairStyle1Button"].text == "보브 컷" and buttons["HairStyle4Button"].text == "글램 웨이브", "Female hair styles shown: 보브 컷 ... 글램 웨이브")
	await _tap_control(buttons["HairStyle4Button"])
	check(preview.hair_style == "wave" and preview.hair_sprite_name() == "hair_f_wave", "Touch on HairStyle4Button selects wave (hair_f_wave overlay)")
	await _tap_control(buttons["MaleButton"])
	check(main._selected_gender == "male" and preview.gender == "male", "Touch on MaleButton selects male back")
	check(preview.base_sprite_name() == "base_male_underwear" and preview.hair_sprite_name() == "hair_m_shortcut", "Male mage preview uses base_male_underwear + hair_m_shortcut")
	check(buttons["HairStyle1Button"].text == "댄디 숏컷" and buttons["HairStyle2Button"].text == "버즈 컷", "Male hair styles shown: 댄디 숏컷 · 버즈 컷")
	await _tap_control(buttons["HairStyle2Button"])
	check(preview.hair_style == "buzz" and preview.hair_sprite_name() == "hair_m_buzz", "Touch on HairStyle2Button selects buzz (hair_m_buzz overlay)")
	await _tap_control(buttons["HairWhiteButton"])
	check(preview.hair_color == "white" and buttons["HairWhiteButton"].button_pressed, "Touch on HairWhiteButton selects white hair")
	await _tap_control(buttons["HairBrownButton"])
	check(preview.hair_color == "brown", "Touch on HairBrownButton selects brown hair")
	await _tap_control(buttons["HairBlackButton"])
	check(preview.hair_color == "black", "Touch on HairBlackButton selects black hair")

	# ---------- 닉네임 입력칸 · 스탯 +/- · 초기화 — 실제 터치 ----------
	await _tap_control(nickname_edit)
	check(nickname_edit.has_focus(), "Touch on NicknameEdit focuses the field")
	nickname_edit.text = "터치테스트"
	await _wait(1)

	var str_value: Label = main.get_node("%StrValueLabel")
	var remaining_label: Label = main.get_node("%RemainingPointsLabel")
	await _tap_control(buttons["StrPlusButton"])
	check(str_value.text == "8" and main._remaining_points == 9, "Touch on StrPlusButton raises STR to 8, remaining 9")
	check(not buttons["StrMinusButton"].disabled, "StrMinusButton enabled after spending a point")
	await _tap_control(buttons["VitPlusButton"])
	check(main.get_node("%VitValueLabel").text == "8" and main._remaining_points == 8, "Touch on VitPlusButton raises VIT to 8, remaining 8")
	check(remaining_label.text == "남은 포인트: 8", "Remaining points label updated")
	await _tap_control(buttons["StrMinusButton"])
	check(str_value.text == "7" and main._remaining_points == 9, "Touch on StrMinusButton lowers STR back to 7, remaining 9")
	await _tap_control(buttons["ResetStatsButton"])
	check(str_value.text == "7" and main.get_node("%VitValueLabel").text == "7" and main._remaining_points == 10, "Touch on ResetStatsButton resets stats")

	# ---------- 완료 버튼 — 실제 터치로 캐릭터 생성 ----------
	await _tap_control(buttons["ConfirmButton"])
	check(slot_view.visible and not class_scroll.visible and not class_view.visible, "Tapping ConfirmButton creates character and returns to slot view")
	var created: Dictionary = gs.character_in_slot(0)
	check(created.get("name", "") == "터치테스트", "Created character saved with nickname 터치테스트")
	check(created.get("class", "") == "mage" and created.get("gender", "") == "male", "Created character saved as male mage")
	check(main.get_node("%StatusLabel").text.contains("생성 완료"), "Status label shows creation result")
	check(slot1.text.contains("터치테스트"), "Slot 1 button shows new character")
	# ---------- 슬롯 카드 안 캐릭터 SD 도트 스프라이트 미리보기 ----------
	check(slot1_portrait != null and slot1_portrait.visible, "Occupied slot shows a character sprite preview inside the card")
	check(slot1_portrait != null and slot1_portrait.base_sprite_name() == "base_male_underwear", "Slot preview layers the character's gender base body (base_male_underwear) (%s)" % (slot1_portrait.base_sprite_name() if slot1_portrait != null else "<null>"))
	check(slot1_portrait != null and slot1_portrait.hair_sprite_name() == "hair_m_buzz", "Slot preview layers the character's hair sprite (hair_m_buzz) (%s)" % (slot1_portrait.hair_sprite_name() if slot1_portrait != null else "<null>"))
	check(slot1_portrait != null and slot1_portrait.hair_color == "black", "Slot preview uses the character's hair color (%s)" % (slot1_portrait.hair_color if slot1_portrait != null else "<null>"))
	check(slot1_portrait != null and slot1_portrait.size.x >= 64.0 and slot1_portrait.size.y >= 64.0, "Slot preview sprite is big enough to read (%s)" % (str(slot1_portrait.size) if slot1_portrait != null else "<null>"))
	check(slot1_portrait != null and slot1.get_global_rect().encloses(slot1_portrait.get_global_rect()), "Slot preview sits inside the slot card")
	check(slot1_empty_mark != null and not slot1_empty_mark.visible, "Occupied slot hides the + placeholder")
	check(slot2_portrait != null and not slot2_portrait.visible, "Empty slot 2 keeps its sprite preview hidden")
	var slot1_preview_center: Vector2 = slot1_portrait.get_global_rect().get_center() if slot1_portrait != null else Vector2.ZERO
	check(slot1_portrait != null and _hit_test(root, slot1_preview_center) == slot1, "Touch over the slot sprite preview still hits the slot button (%s)" % _hit_label(slot1))
	await _tap(slot1_preview_center)
	check(main._selected_slot == 0, "Tapping right on the slot sprite preview selects the slot")
	check((slot1_portrait != null and slot1_portrait.get_global_rect().size.x <= 128.0), "Slot preview draws the 128px sprite region without overflowing the card")

	# ---------- 슬롯 화면 복귀 후 삭제 다이얼로그 — 실제 터치 ----------
	await _tap_control(slot1)
	check(main._selected_slot == 0 and not delete_btn.disabled and create_btn.disabled, "Selecting filled slot enables delete, disables create")
	await _tap_control(delete_btn)
	check(main.get_node("%DeleteConfirm").visible, "Touch on DeleteCharacterButton opens confirm dialog")
	var cancel_btn: Button = main.get_node("%DeleteCancelButton")
	var confirm_delete_btn: Button = main.get_node("%DeleteConfirmButton")
	_check_tappable(cancel_btn, "DeleteCancelButton")
	_check_tappable(confirm_delete_btn, "DeleteConfirmButton")
	await _tap_control(cancel_btn)
	check(not main.get_node("%DeleteConfirm").visible and not gs.character_in_slot(0).is_empty(), "Touch on Cancel closes dialog without deleting")
	await _tap_control(delete_btn)
	await _tap_control(confirm_delete_btn)
	check(not main.get_node("%DeleteConfirm").visible and gs.character_in_slot(0).is_empty(), "Touch on Delete confirms deletion")
	check(slot1.text.contains("빈 슬롯"), "Slot 1 back to empty")
	check(slot1_portrait != null and not slot1_portrait.visible, "Deleting the character hides the slot sprite preview again")
	check(slot1_empty_mark != null and slot1_empty_mark.visible, "Deleting the character restores the + placeholder")

	# ---------- 두 번째 캐릭터 생성 → 뒤로가기 버튼 터치 ----------
	await _tap_control(slot1)
	await _tap_control(create_btn)
	check(class_view.visible and class_scroll.visible, "Class view opens again via touch")
	await _tap(buttons["WarriorButton"].get_global_rect().get_center())
	check(main._selected_class == "warrior", "Buttons still respond after re-entering class view")
	await _tap_control(buttons["ClassBackButton"])
	check(slot_view.visible and not class_scroll.visible and not class_view.visible, "Touch on ClassBackButton returns to slot view")
	check(slot1.text.contains("빈 슬롯"), "Backing out leaves slot empty")

	# ---------- 슬롯 화면 버튼이 여전히 잘 눌리는지 ----------
	await _tap_control(slot2)
	check(main._selected_slot == 1, "Slot2Button still tappable after round trips")

	_finish()


func _finish() -> void:
	print("TEST_RESULT passed=%d failures=%d" % [passed, failures.size()])
	for f in failures:
		print(" - ", f)
	quit(0 if failures.is_empty() else 1)
