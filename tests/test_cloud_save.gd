extends SceneTree

## KINGrpg 클라우드 저장 · 계정 로그인 회귀 테스트.
##
## 실행:
##   godot --headless --path . -s tests/test_cloud_save.gd
##
## 검증 항목:
##  - export_save_data() / import_save_data() 왕복(3슬롯 · 장비 · 가방 · uid · 골드 · 스탯 · 가방 칸 수)
##  - SHA-256 비밀번호 해시 결정성 · 계정/비밀번호 입력 검증
##  - 게스트 모드는 클라우드 저장을 요청하지 않음
##  - 타이틀 클라우드 로그인 패널: 짧은 아이디/비밀번호 거부 · 틀린 비밀번호 안내 · 정상 로그인 후 Main 진입
##  - 클라우드 모드의 생성/삭제/장착/사용/구매/거래 자동 저장 요청 · 계정 배지/저장 상태 표시

const VIEWPORT_SIZE := Vector2i(720, 1280)
const TEST_PREF_PATH := "user://test_cloud_save_prefs.json"
const TEST_CACHE_PATH := "user://test_cloud_save_cache.json"
const MAIN_SCENE := "res://scenes/Main.tscn"
const TITLE_SCENE := "res://scenes/Title.tscn"
const TOWN_SCENE := "res://scenes/Town.tscn"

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


func _wait_seconds(sec: float) -> void:
	await create_timer(sec).timeout


func _find(node: Node, target_name: String) -> Node:
	return node.find_child(target_name, true, false)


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


func _check_tappable(control: Control, name: String) -> void:
	if control == null:
		check(false, "%s exists" % name)
		return
	var rect: Rect2 = control.get_global_rect()
	check(control.is_visible_in_tree(), "%s is visible" % name)
	check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s has non-zero rect %s" % [name, str(rect)])
	check(_hit_test(root, rect.get_center()) == control, "%s receives the touch at its center" % name)
	check(control.mouse_filter == Control.MOUSE_FILTER_STOP, "%s has mouse_filter STOP" % name)
	check(rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= VIEWPORT_SIZE.x + 0.5 and rect.end.y <= VIEWPORT_SIZE.y + 0.5, "%s fits inside the 720x1280 viewport (%s)" % [name, str(rect)])


func _slot_map(slots: Array) -> Dictionary:
	var by_name: Dictionary = {}
	for entry in slots:
		if typeof(entry) == TYPE_DICTIONARY and not entry.is_empty():
			by_name[str(entry.get("name", ""))] = entry
	return by_name


func _inventory_items_with_id(character: Dictionary, item_id: String) -> Array:
	var matches: Array = []
	for item in character.get("inventory", []):
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == item_id:
			matches.append(item)
	return matches


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	await _wait(2)
	root.size = VIEWPORT_SIZE
	await _wait(2)
	check(root.get_visible_rect().size == Vector2(VIEWPORT_SIZE), "Viewport is 720x1280")

	var gs: Node = root.get_node("GameSession")
	check(gs != null, "GameSession autoload is present")
	var cloud: Node = gs.cloud
	check(cloud != null, "CloudSave helper node is attached to GameSession")
	cloud.prefs_path = TEST_PREF_PATH
	cloud.cache_path = TEST_CACHE_PATH
	_remove_file(TEST_PREF_PATH)
	_remove_file(TEST_CACHE_PATH)

	var mock_state: Dictionary = {
		"login_calls": [],
		"save_calls": [],
		"next_login_result": {"ok": false, "error": "wrong_password"},
	}
	cloud.rpc_mock = func(rpc_name, body):
		if rpc_name == "kingrpg_login_or_register":
			mock_state["login_calls"].append(body.duplicate(true))
			return mock_state["next_login_result"].duplicate(true)
		if rpc_name == "kingrpg_save_data":
			mock_state["save_calls"].append(body.duplicate(true))
			return {"ok": true}
		return {"ok": false, "error": "unauthorized"}

	# =====================================================================
	# 1) export_save_data / import_save_data 왕복 — 3슬롯 · 장비 · 가방 · uid · 골드 · 스탯 · 칸수
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", {"str": 12, "vit": 10, "int": 7, "dex": 8, "mp": 7, "luk": 8}), "slot 0 character created for round-trip")
	check(gs.create_character(1, "하린", "female", "ranger", "ponytail", "black", {"str": 8, "vit": 9, "int": 7, "dex": 14, "mp": 8, "luk": 10}), "slot 1 character created for round-trip")
	check(gs.create_character(2, "도니", "female", "mage", "wave", "white", {"str": 7, "vit": 8, "int": 15, "dex": 8, "mp": 12, "luk": 7}), "slot 2 character created for round-trip")

	check(gs.enter_game(0), "slot 0 enters game data setup")
	var c0: Dictionary = gs.character_in_slot(0)
	c0["level"] = 12
	c0["exp"] = 3456
	c0["hp"] = 87
	c0["mana"] = 33
	c0["gold"] = 12345
	check(gs.expand_bag_capacity(), "slot 0 bag expanded")
	check(gs.grant_item("potion_hp", 7), "extra potion stack granted")
	check(gs.grant_item("iron_glove", 1), "second individual iron glove granted")
	check(gs.grant_item("steel_sword", 1), "steel sword granted")
	var steel_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "steel_sword":
			steel_uid = int(item.get("uid", -1))
	check(steel_uid > 0, "steel sword has a uid")
	check(gs.equip_item(steel_uid), "steel sword equipped before export")
	check(gs.enter_game(1), "slot 1 enters game data setup")
	var c1: Dictionary = gs.character_in_slot(1)
	c1["level"] = 5
	c1["exp"] = 220
	c1["gold"] = 8300
	c1["hp"] = 55
	check(gs.grant_item("sharp_boots", 1), "slot 1 receives sharp boots")
	check(gs.enter_game(2), "slot 2 enters game data setup")
	var c2: Dictionary = gs.character_in_slot(2)
	c2["level"] = 9
	c2["exp"] = 999
	c2["gold"] = 15100
	c2["mana"] = 7
	check(gs.grant_item("apprentice_orb", 1), "slot 2 receives apprentice orb")

	var before: Dictionary = gs.export_save_data()
	check(before.has("slots") and typeof(before["slots"]) == TYPE_ARRAY, "export_save_data returns slots array")
	check((before["slots"] as Array).size() == 3, "export_save_data keeps all 3 slots")
	check(str(before["slots"][0].get("equipment", {}).get("weapon", {}).get("id", "")) == "steel_sword", "exported slot 0 weapon is steel_sword")
	check(int(before["slots"][0].get("bag_capacity", 0)) == gs.DEFAULT_BAG_CAPACITY + gs.BAG_EXPANSION_STEP, "exported slot 0 bag_capacity preserved")
	check(int(before["slots"][0].get("gold", 0)) == 12345, "exported slot 0 gold preserved")
	check(int(before["slots"][0].get("stats", {}).get("str", 0)) == 12, "exported slot 0 stats preserved")

	# JSON 왕복으로 클라우드 저장/복원과 같은 숫자(float) 변환까지 검증한다.
	var through_json = JSON.parse_string(JSON.stringify(before))
	check(typeof(through_json) == TYPE_DICTIONARY, "exported save data survives JSON serialization")
	gs.reset_session(gs.MODE_GUEST)
	check(gs.character_in_slot(0).is_empty(), "reset clears slots before import")
	var imported_ok: bool = gs.import_save_data(through_json)
	check(imported_ok, "import_save_data accepts JSON-round-tripped data")
	var after: Dictionary = gs.export_save_data()
	check(after == before, "export → JSON → import → export round-trip is lossless")
	var by_name: Dictionary = _slot_map(after["slots"])
	check(by_name.has("원규") and by_name.has("하린") and by_name.has("도니"), "all 3 named characters restored")
	var rc0: Dictionary = by_name.get("원규", {})
	check(int(rc0.get("level", 0)) == 12 and int(rc0.get("exp", 0)) == 3456 and int(rc0.get("hp", 0)) == 87 and int(rc0.get("mana", 0)) == 33, "slot 0 level/exp/hp/mana restored")
	check(int(rc0.get("max_hp", 0)) > 0 and int(rc0.get("max_mana", 0)) > 0, "slot 0 max_hp/max_mana restored")
	check(int(rc0.get("gold", 0)) == 12345 and int(rc0.get("bag_capacity", 0)) == 40, "slot 0 gold and bag_capacity restored")
	check(rc0.get("stats", {}).get("str", 0) == 12 and rc0.get("stats", {}).get("luk", 0) == 8, "slot 0 full stats restored")
	check(str(rc0.get("equipment", {}).get("weapon", {}).get("id", "")) == "steel_sword", "slot 0 equipped steel sword restored")
	check(int(rc0.get("equipment", {}).get("weapon", {}).get("uid", 0)) == steel_uid, "slot 0 equipped item uid preserved")
	var potion_stacks: Array = _inventory_items_with_id(rc0, "potion_hp")
	check(potion_stacks.size() == 1 and int(potion_stacks[0].get("count", 0)) == 12, "slot 0 stackable potion x12 restored as one stack")
	var gloves: Array = _inventory_items_with_id(rc0, "iron_glove")
	check(gloves.size() == 2 and int(gloves[0].get("uid", 0)) != int(gloves[1].get("uid", 0)), "slot 0 individual iron gloves restored with distinct uids")
	check(str(by_name.get("하린", {}).get("class", "")) == "ranger" and str(by_name.get("하린", {}).get("hair_style", "")) == "ponytail", "slot 1 class and hair style restored")
	check(_inventory_items_with_id(by_name.get("도니", {}), "apprentice_orb").size() == 1, "slot 2 inventory item restored")
	var max_uid_seen: int = 1
	for entry in after["slots"]:
		for item in entry.get("inventory", []):
			max_uid_seen = maxi(max_uid_seen, int(item.get("uid", 0)))
		for slot_key in entry.get("equipment", {}):
			var eq = entry["equipment"][slot_key]
			if typeof(eq) == TYPE_DICTIONARY and not eq.is_empty():
				max_uid_seen = maxi(max_uid_seen, int(eq.get("uid", 0)))
	var next_item: Dictionary = gs.make_item("potion_hp", 1)
	check(int(next_item.get("uid", 0)) > max_uid_seen, "uid counter advances past highest restored uid")
	check(gs.import_save_data({}), "empty cloud save data imports as a fresh 3-slot account")
	check(gs.character_in_slot(0).is_empty() and gs.character_in_slot(1).is_empty() and gs.character_in_slot(2).is_empty(), "fresh account has 3 empty slots")

	# =====================================================================
	# 1-b) PK 페널티 저장 — pk_status · pk_penalty_until JSON 왕복 · 만료 후 재로드 · 손상 세이브 방어
	# =====================================================================
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", {"str": 12, "vit": 10, "int": 7, "dex": 8, "mp": 7, "luk": 8}), "slot 0 character created for the PK save checks")
	check(gs.enter_game(0), "slot 0 enters game data for the PK save checks")
	var pk_c: Dictionary = gs.active_character()
	check(str(pk_c.get("pk_status", "")) == "normal" and int(pk_c.get("pk_penalty_until", -1)) == 0, "New character starts with pk_status normal / pk_penalty_until 0")
	gs.set_pk_now_override(1770000000.0)
	var pk_kill_result: Dictionary = gs.on_pk_kill()
	check(str(pk_kill_result.get("status", "")) == "red" and str(pk_c.get("pk_status", "")) == "red" and int(pk_c.get("pk_penalty_until", 0)) == 1770003600, "on_pk_kill() persists red / until = now + 3600 on the character")
	gs.set_pk_now_override(1770000900.0)
	var pk_death_result: Dictionary = gs.on_player_death()
	check(str(pk_death_result.get("status", "")) == "brown" and str(pk_c.get("pk_status", "")) == "brown" and int(pk_c.get("pk_penalty_until", 0)) == 1770000900 + 3600, "on_player_death() while red persists brown / until = death + 3600")
	check(is_equal_approx(gs.hunting_exp_multiplier(), 0.50) and gs.pk_penalty_remaining() == 3600, "Brown penalty gives ×0.50 monster EXP with 3600 s remaining")
	var pk_save: Dictionary = gs.export_save_data()
	check(str(pk_save["slots"][0].get("pk_status", "")) == "brown" and int(pk_save["slots"][0].get("pk_penalty_until", 0)) == 1770004500, "export_save_data includes pk_status brown and pk_penalty_until 1770004500")
	var pk_json = JSON.parse_string(JSON.stringify(pk_save))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(pk_json), "Save with brown PK penalty survives export → JSON → import")
	var pk_by_name: Dictionary = _slot_map(gs.export_save_data()["slots"])
	var pk_reloaded: Dictionary = pk_by_name.get("원규", {})
	check(str(pk_reloaded.get("pk_status", "")) == "brown", "Reloaded character keeps pk_status = brown")
	check(int(pk_reloaded.get("pk_penalty_until", 0)) == 1770004500 and typeof(pk_reloaded.get("pk_penalty_until")) == TYPE_INT, "Reloaded pk_penalty_until is an int 1770004500 (JSON float normalized)")
	check(gs.set_active_slot(0) and gs.active_pk_status() == "brown" and gs.pk_penalty_remaining() == 3600 and is_equal_approx(gs.hunting_exp_multiplier(), 0.50), "Reloaded session restores the brown penalty (3600 s remaining · ×0.50 EXP)")
	gs.set_pk_now_override(1770004500.0)
	check(gs.active_pk_status() == "normal" and is_equal_approx(gs.hunting_exp_multiplier(), 1.0), "Reloaded penalty expires when the stored timestamp is reached")
	var pk_corrupt = pk_json.duplicate(true)
	pk_corrupt["slots"][0]["pk_status"] = "purple"
	pk_corrupt["slots"][0]["pk_penalty_until"] = -50
	check(gs.import_save_data(pk_corrupt), "Corrupt pk_status save imports safely")
	check(gs.set_active_slot(0) and gs.active_pk_status() == "normal" and int(gs.active_character().get("pk_penalty_until", -1)) == 0, "Unknown pk_status falls back to normal and negative timers clamp to 0")
	gs.set_pk_now_override(-1.0)
	check(gs.import_save_data({}), "session reset back to empty slots after the PK save checks")

	# =====================================================================
	# 2) SHA-256 해시 결정성 · 입력 검증
	# =====================================================================
	var h1: String = gs.hash_password("WongYu", "pass1234")
	var h2: String = gs.hash_password("  wongyu  ", "pass1234")
	var h3: String = gs.hash_password("wongyu", "pass1235")
	check(h1 == h2, "password hash is deterministic and normalizes account id")
	check(h1.length() == 64, "password hash is a 64-char SHA-256 hex digest")
	check(h1 != "" and not h1.contains("pass1234"), "password hash is non-empty and does not contain plaintext password")
	check(h1 != h3, "different passwords produce different hashes")
	check(gs.account_error_message("a").contains("2~20"), "1-char account id is rejected")
	check(gs.account_error_message("가나다라마바사아자차카타파하가나다라마바사").contains("2~20"), "21-char account id is rejected")
	check(gs.account_error_message("bad id!").contains("한글·영문·숫자"), "account id with spaces/symbols is rejected")
	check(gs.account_error_message("원규123") == "", "Korean + digit account id is accepted")
	check(gs.account_error_message("wongyu") == "", "lowercase alphanumeric account id is accepted")
	check(gs.password_error_message("123").contains("4자"), "3-char password is rejected")
	check(gs.password_error_message("1234") == "", "4-char password is accepted")

	# =====================================================================
	# 3) 게스트 모드 — 클라우드 저장 요청 없음
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	mock_state["login_calls"].clear()
	mock_state["save_calls"].clear()
	check(gs.is_guest(), "guest session reports is_guest() == true")
	check(gs.mode_label().contains("게스트") and gs.mode_label().contains("저장 X"), "guest badge text says 게스트 (저장 X)")
	check(gs.cloud_status_text() == "저장 안 됨", "guest cloud status text is 저장 안 됨")
	check(gs.create_character(0, "게스트", "male", "warrior", "short_cut", "black", {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7}), "guest character created")
	check(gs.enter_game(0), "guest enters game")
	check(bool(gs.buy_item("potion_hp").get("ok", false)), "guest buys an item")
	check(not gs.sync_to_cloud(), "manual sync_to_cloud returns false for guest")
	check(gs.delete_slot(0), "guest character deleted")
	await _wait(3)
	check((mock_state["save_calls"] as Array).is_empty(), "guest mode never triggers a cloud save request (got %d)" % (mock_state["save_calls"] as Array).size())

	# =====================================================================
	# 4) 타이틀 클라우드 로그인 UI 검증 · 정상 로그인 → Main
	# =====================================================================
	cloud.write_last_account("wongyu")
	mock_state["login_calls"].clear()
	mock_state["save_calls"].clear()
	gs.reset_session(gs.MODE_GUEST)

	var title: Control = load(TITLE_SCENE).instantiate()
	root.add_child(title)
	current_scene = title
	await _wait(3)
	var cloud_button: Button = title.get_node("%CloudLoginButton")
	check(cloud_button != null and cloud_button.text.contains("클라우드"), "Title has ☁️ cloud login button")
	var account_edit: LineEdit = title.get_node("%AccountIdEdit")
	var password_edit: LineEdit = title.get_node("%PasswordEdit")
	var submit_button: Button = title.get_node("%CloudSubmitButton")
	var status_label: Label = title.get_node("%LoginStatusLabel")
	var login_panel: Control = title.get_node("%CloudLogin")
	var offline_button: Button = title.get_node("%OfflineBackupButton")
	check(account_edit.text == "wongyu", "Title prefills last signed-in account id from prefs")
	check(password_edit.secret, "PasswordEdit is masked (secret = true)")
	check(not login_panel.visible, "Cloud login panel starts hidden")
	await _tap_control(cloud_button)
	await _wait(2)
	check(login_panel.visible, "Tapping cloud login button opens the login panel")
	_check_tappable(account_edit, "AccountIdEdit")
	_check_tappable(password_edit, "PasswordEdit")
	_check_tappable(submit_button, "CloudSubmitButton")

	account_edit.text = "a"
	password_edit.text = "abcd"
	await _tap_control(submit_button)
	await _wait(1)
	check(status_label.text.contains("2~20"), "Short account id is rejected with clear message (%s)" % status_label.text)
	check((mock_state["login_calls"] as Array).is_empty(), "Short account id does not call login RPC")
	check(not submit_button.disabled, "Submit button re-enabled after validation error")

	account_edit.text = "wongyu"
	password_edit.text = "123"
	await _tap_control(submit_button)
	await _wait(1)
	check(status_label.text.contains("4자"), "Short password is rejected with clear message (%s)" % status_label.text)
	check((mock_state["login_calls"] as Array).is_empty(), "Short password does not call login RPC")

	# 잘못된 비밀번호 응답
	mock_state["next_login_result"] = {"ok": false, "error": "wrong_password"}
	account_edit.text = "WongYu"
	password_edit.text = "wrongpass"
	await _tap_control(submit_button)
	await _wait(3)
	check((mock_state["login_calls"] as Array).size() == 1, "Valid credentials send one login RPC request")
	var call1: Dictionary = mock_state["login_calls"][0] if not (mock_state["login_calls"] as Array).is_empty() else {}
	check(str(call1.get("p_account", "")) == "wongyu", "Login RPC receives lowercase trimmed account id (%s)" % str(call1.get("p_account", "")))
	check(str(call1.get("p_pass_hash", "")) == gs.hash_password("wongyu", "wrongpass"), "Login RPC receives SHA-256 password hash")
	check(status_label.text.contains("비밀번호가 틀렸습니다."), "Wrong password shows clear error (%s)" % status_label.text)
	check(current_scene == title and not submit_button.disabled, "Wrong password stays on Title and re-enables submit")
	check(not offline_button.visible, "Offline backup button stays hidden without a matching local backup")

	# 정상 로그인 응답 — 슬롯 1개를 포함한 클라우드 세이브 복원
	mock_state["next_login_result"] = {
		"ok": true,
		"created": false,
		"save_data": {
			"version": 1,
			"slots": [
				{
					"name": "클라우드",
					"gender": "male",
					"hair_style": "short_cut",
					"hair_color": "brown",
					"class": "warrior",
					"stats": {"str": 10, "vit": 9, "int": 7, "dex": 8, "mp": 7, "luk": 7},
					"level": 3,
					"exp": 45,
					"hp": 100,
					"max_hp": 100,
					"mana": 50,
					"max_mana": 50,
					"gold": 7777,
					"bag_capacity": 32,
					"equipment": {},
					"inventory": [{"uid": 77, "id": "iron_glove", "count": 1}],
				},
				{},
				{},
			],
		},
	}
	account_edit.text = "WongYu"
	password_edit.text = "pass1234"
	await _tap_control(submit_button)
	await _wait(6)
	check((mock_state["login_calls"] as Array).size() == 2, "Successful login sends second login RPC request")
	var call2: Dictionary = mock_state["login_calls"][1] if (mock_state["login_calls"] as Array).size() >= 2 else {}
	check(str(call2.get("p_pass_hash", "")) == gs.hash_password("wongyu", "pass1234"), "Successful login uses matching SHA-256 hash")
	check(current_scene != null and current_scene.name == "Main", "Successful login enters Main character scene (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))
	check(gs.login_mode == gs.MODE_CLOUD and gs.account_id == "wongyu", "GameSession is in cloud mode for wongyu")
	check(not gs.is_guest(), "Logged-in session is not guest")
	check(gs.cloud_status_text().contains("저장됨"), "Cloud status shows 저장됨 after login (%s)" % gs.cloud_status_text())
	check(gs.character_in_slot(0).get("name", "") == "클라우드" and int(gs.character_in_slot(0).get("gold", 0)) == 7777, "Cloud save slots loaded on login")
	check(cloud.last_account_id() == "wongyu", "Last account id persisted to prefs")

	var main: Control = current_scene
	if main != null and main.name == "Main":
		var mode_badge: Label = main.get_node("%ModeBadgeLabel")
		var main_cloud_status: Label = main.get_node("%CloudStatusLabel")
		check(mode_badge.text.contains("계정") and mode_badge.text.contains("wongyu"), "Main badge shows logged-in account (%s)" % mode_badge.text)
		check(main_cloud_status.text.contains("저장됨"), "Main cloud status indicator shows 저장됨 (%s)" % main_cloud_status.text)

	# =====================================================================
	# 4-b) 자동 로그인 저장 · 타이틀 자동 로그인 시작/취소 · 성공 진입 · wrong_password 해제
	# =====================================================================
	var saved_prefs: Dictionary = cloud.read_prefs()
	check(bool(saved_prefs.get("auto_login", false)), "Successful login saves auto_login: true in prefs")
	check(str(saved_prefs.get("last_account_id", "")) == "wongyu", "Successful login saves last_account_id")
	check(str(saved_prefs.get("last_pass_hash", "")) == gs.hash_password("wongyu", "pass1234"), "Successful login saves SHA-256 last_pass_hash")
	var raw_prefs_text: String = FileAccess.get_file_as_string(TEST_PREF_PATH)
	check(raw_prefs_text.contains("last_pass_hash") and not raw_prefs_text.contains("pass1234"), "Prefs store only the password hash, never the plaintext password")
	check(cloud.should_auto_login(), "should_auto_login() is true after a successful login")
	var auto_info: Dictionary = gs.auto_login_info()
	check(bool(auto_info.get("enabled", false)) and str(auto_info.get("account_id", "")) == "wongyu" and str(auto_info.get("pass_hash", "")) == gs.hash_password("wongyu", "pass1234"), "GameSession.auto_login_info() exposes account and saved hash")

	# 이전 Main 을 치우고 게스트 상태에서 타이틀 자동 로그인을 검증한다.
	if main != null and is_instance_valid(main):
		main.queue_free()
	current_scene = null
	await _wait(2)
	gs.reset_session(gs.MODE_GUEST)

	# --- 자동 로그인 시작 직후: '자동 로그인 중... (계정)' + 취소 버튼 ---
	var calls_before_cancel: int = (mock_state["login_calls"] as Array).size()
	var title_cancel: Control = load(TITLE_SCENE).instantiate()
	root.add_child(title_cancel)
	current_scene = title_cancel
	var auto_overlay_cancel: Control = title_cancel.get_node("%AutoLogin")
	var auto_status_cancel: Label = title_cancel.get_node("%AutoLoginStatusLabel")
	var auto_cancel_button: Button = title_cancel.get_node("%AutoLoginCancelButton")
	check(auto_overlay_cancel != null and auto_overlay_cancel.visible, "Title shows the auto-login overlay on startup when auto_login is enabled")
	check(auto_status_cancel.text.contains("자동 로그인 중...") and auto_status_cancel.text.contains("wongyu"), "Auto-login status reads 자동 로그인 중... (wongyu) (%s)" % auto_status_cancel.text)
	check(auto_cancel_button != null and auto_cancel_button.visible and auto_cancel_button.text.contains("취소"), "Auto-login provides a cancel button to switch accounts or play as guest")
	check((mock_state["login_calls"] as Array).size() == calls_before_cancel + 1, "Title startup automatically sends one login RPC request")
	var auto_call: Dictionary = mock_state["login_calls"][-1] if not (mock_state["login_calls"] as Array).is_empty() else {}
	check(str(auto_call.get("p_account", "")) == "wongyu" and str(auto_call.get("p_pass_hash", "")) == gs.hash_password("wongyu", "pass1234"), "Auto-login sends the saved account id and stored SHA-256 hash")
	auto_cancel_button.pressed.emit()
	check(not auto_overlay_cancel.visible, "Auto-login cancel closes the auto-login overlay")
	check(not (title_cancel.get_node("%CloudLogin") as Control).visible, "Cancelling auto-login returns to the title menu instead of forcing the login form")
	await _wait(6)
	check(current_scene == title_cancel and current_scene.name == "Title", "Cancelled auto-login stays on Title (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))
	check(gs.is_guest(), "Cancelled auto-login leaves the session as guest")
	check(cloud.should_auto_login(), "Cancelling auto-login keeps the saved auto-login preference for next launch")
	title_cancel.queue_free()
	current_scene = null
	await _wait(2)

	# --- 자동 로그인 성공: 별도 입력 없이 Main 진입 ---
	var calls_before_auto: int = (mock_state["login_calls"] as Array).size()
	var title_auto: Control = load(TITLE_SCENE).instantiate()
	root.add_child(title_auto)
	current_scene = title_auto
	var auto_overlay: Control = title_auto.get_node("%AutoLogin")
	var auto_status: Label = title_auto.get_node("%AutoLoginStatusLabel")
	check(auto_overlay.visible and auto_status.text.contains("자동 로그인 중...") and auto_status.text.contains("wongyu"), "Title starts auto-login automatically on startup")
	check((mock_state["login_calls"] as Array).size() == calls_before_auto + 1, "Auto-login sends its own login request without tapping login")
	await _wait(8)
	check(current_scene != null and current_scene.name == "Main", "Auto-login success enters Main automatically (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))
	check(gs.login_mode == gs.MODE_CLOUD and gs.account_id == "wongyu", "Auto-login restores the cloud session for wongyu")
	check(gs.character_in_slot(0).get("name", "") == "클라우드" and int(gs.character_in_slot(0).get("gold", 0)) == 7777, "Auto-login loads the cloud save slots")
	check(cloud.should_auto_login(), "Auto-login success keeps auto_login enabled in prefs")

	# --- wrong_password 응답 → 자동 로그인 해제 ---
	mock_state["next_login_result"] = {"ok": false, "error": "wrong_password"}
	var calls_before_wrong: int = (mock_state["login_calls"] as Array).size()
	var started_wrong: Dictionary = gs.start_cloud_login("wongyu", "wrongpass")
	check(bool(started_wrong.get("ok", false)), "start_cloud_login accepts valid-format credentials for the wrong_password check")
	await _wait(4)
	check((mock_state["login_calls"] as Array).size() == calls_before_wrong + 1, "Wrong-password login reached the login RPC")
	var prefs_after_wrong: Dictionary = cloud.read_prefs()
	check(not bool(prefs_after_wrong.get("auto_login", true)), "wrong_password clears auto_login in prefs")
	check(str(prefs_after_wrong.get("last_pass_hash", "")) == "", "wrong_password erases the saved pass hash")
	check(not cloud.should_auto_login(), "should_auto_login() is false after wrong_password")
	check(str(prefs_after_wrong.get("last_account_id", "")) == "wongyu", "last_account_id stays for login id prefill after wrong_password")

	# =====================================================================
	# 5) 클라우드 모드 자동 저장 — 생성/삭제/장착/사용/구매/거래 · 로컬 백업
	# =====================================================================
	mock_state["save_calls"].clear()
	check(gs.create_character(1, "저장테스트", "female", "ranger", "bob", "black", {"str": 7, "vit": 7, "int": 7, "dex": 10, "mp": 7, "luk": 7}), "cloud mode character created in slot 1")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 1, "create_character auto-triggers cloud save (%d)" % (mock_state["save_calls"] as Array).size())
	var save1: Dictionary = mock_state["save_calls"][0] if not (mock_state["save_calls"] as Array).is_empty() else {}
	check(str(save1.get("p_account", "")) == "wongyu", "Save RPC uses logged-in account id")
	check(str(save1.get("p_pass_hash", "")) == gs.hash_password("wongyu", "pass1234"), "Save RPC uses session pass hash")
	check((save1.get("p_data", {}).get("slots", []) as Array).size() == 3 and str(save1.get("p_data", {}).get("slots", [])[1].get("name", "")) == "저장테스트", "Save payload contains created slot 1 character")
	check(gs.cloud_status_text().contains("저장됨"), "Cloud status returns to 저장됨 after save")
	var cache: Dictionary = cloud.read_local_cache()
	check(str(cache.get("account_id", "")) == "wongyu" and bool(cache.get("pending", true)) == false, "Local backup written and marked synced after save")
	check(gs.has_offline_backup("wongyu", "pass1234"), "Offline backup matches account and password hash")
	check(not gs.has_offline_backup("wongyu", "badpw"), "Offline backup rejects wrong password")

	check(gs.delete_slot(1), "cloud mode slot 1 character deleted")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 2, "delete_slot auto-triggers cloud save")

	mock_state["save_calls"].clear()
	check(gs.enter_game(0), "active cloud character enters game")
	await _wait(3)
	# enter_game도 저장을 요청하지만, 이후 변이별 요청을 세기 위해 비운다.
	mock_state["save_calls"].clear()

	var gear_uid: int = 77
	gs.active_character()["gold"] = 5000
	check(gs.equip_item(gear_uid), "cloud mode item equipped")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 1, "equip_item auto-triggers cloud save")

	check(gs.grant_item("potion_hp", 1), "potion granted for use test")
	var potion_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			potion_uid = int(item.get("uid", -1))
	gs.active_character()["hp"] = 50
	check(potion_uid > 0 and bool(gs.use_item(potion_uid).get("ok", false)), "cloud mode potion used")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 2, "use_item auto-triggers cloud save")

	check(bool(gs.buy_item("potion_mp").get("ok", false)), "cloud mode item bought")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 3, "buy_item auto-triggers cloud save")

	# 1:1 거래는 실제 접속자 프레즌스로 등록된 프로필만 상대로 열린다(가짜 AI 모험가 없음).
	check(gs.partner_state("검성민수").is_empty(), "No simulated AI partner exists without presence (검성민수 is gone)")
	gs.register_online_player({
		"account_id": "friend01", "name": "접속친구", "class": "warrior", "gender": "male",
		"hair_style": "short_cut", "hair_color": "brown", "level": 7, "pk_status": "normal",
		"gold": 800, "items": [{"id": "steel_sword", "count": 1}],
	})
	var partner_inv: Array = gs.partner_state("접속친구").get("inventory", [])
	var partner_steel_uid: int = -1
	for item in partner_inv:
		if str(item.get("id", "")) == "steel_sword":
			partner_steel_uid = int(item.get("uid", -1))
	check(partner_steel_uid > 0 and bool(gs.execute_trade("접속친구", 100, [], 0, [partner_steel_uid]).get("ok", false)), "cloud mode trade executed with a real online player profile")
	await _wait(3)
	check((mock_state["save_calls"] as Array).size() == 4, "execute_trade auto-triggers cloud save")
	check(gs.cloud_status_text().contains("저장됨"), "Cloud status is 저장됨 after all auto saves")
	gs.unregister_online_player("접속친구")

	# =====================================================================
	# 6) Town HUD — 계정 배지 · 클라우드 저장 상태 표시
	# =====================================================================
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await _wait(2)
	var town: Node = load(TOWN_SCENE).instantiate()
	root.add_child(town)
	current_scene = town
	await _wait(4)
	var town_account_label: Label = _find(town, "AccountBadgeLabel") as Label
	var town_status_label: Label = _find(town, "CloudStatusLabel") as Label
	check(town_account_label != null and town_account_label.text.contains("wongyu"), "Town HUD shows logged-in account badge")
	check(town_status_label != null and town_status_label.text.contains("저장됨"), "Town HUD shows cloud sync status")

	# =====================================================================
	# 7) Main 로그아웃 버튼 — 자동 로그인 해제 후 Title 복귀
	# =====================================================================
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await _wait(2)
	cloud.write_auto_login("wongyu", gs.hash_password("wongyu", "pass1234"))
	check(cloud.should_auto_login(), "Auto-login armed before testing logout")
	var main_logout: Control = load(MAIN_SCENE).instantiate()
	root.add_child(main_logout)
	current_scene = main_logout
	await _wait(3)
	var logout_button: Button = main_logout.get_node_or_null("%LogoutButton")
	check(logout_button != null and logout_button.visible and logout_button.text.contains("로그아웃"), "Main shows a small 로그아웃 button next to the account badge")
	_check_tappable(logout_button, "LogoutButton")
	var badge_rect: Rect2 = (main_logout.get_node("%ModeBadge") as Control).get_global_rect()
	var logout_rect: Rect2 = logout_button.get_global_rect()
	check(logout_rect.position.x >= badge_rect.end.x - 1.0 and absf(logout_rect.position.y - badge_rect.position.y) <= 12.0, "Logout button sits right next to the ☁️ account badge (%s vs %s)" % [str(logout_rect), str(badge_rect)])
	await _tap_control(logout_button)
	await _wait(6)
	check(current_scene != null and current_scene.name == "Title", "로그아웃 returns to Title (current=%s)" % (str(current_scene.name) if current_scene != null else "<null>"))
	check(gs.is_guest() and gs.account_id == "", "Logout clears the session back to guest")
	var prefs_after_logout: Dictionary = cloud.read_prefs()
	check(not bool(prefs_after_logout.get("auto_login", true)) and str(prefs_after_logout.get("last_pass_hash", "")) == "", "Logout clears auto-login prefs")
	check(not cloud.should_auto_login(), "should_auto_login() is false after logout")
	await _wait(6)
	check(current_scene != null and current_scene.name == "Title" and not (current_scene.get_node("%AutoLogin") as Control).visible, "Title after logout does not auto-login again")

	# =====================================================================
	# 8) 온라인 접속자(presence) RPC — 업서트 · 스로틀 · 조회 정규화 · 제거
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	var presence_state: Dictionary = {
		"upserts": [],
		"fetches": [],
		"removes": [],
		"rows": [
			{"account_id": "friend01", "map_id": "town", "pos_x": 111.0, "pos_y": 222.0, "pk_status": "red",
			 "char_data": {"name": "접속친구", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 9}},
			{"account_id": "friend02", "map_id": "town", "pos_x": 333.5, "pos_y": 444.0, "pk_status": "normal",
			 "char_data": "{\"name\":\"다른친구\",\"class\":\"mage\",\"gender\":\"female\",\"hair_style\":\"wave\",\"hair_color\":\"white\",\"level\":4}"},
			{"account_id": "", "name": "잘못된행"},
		],
	}
	cloud.rpc_mock = func(rpc_name, body):
		if rpc_name == "kingrpg_upsert_presence":
			presence_state["upserts"].append(body.duplicate(true))
			return {}
		if rpc_name == "kingrpg_get_online_players":
			presence_state["fetches"].append(body.duplicate(true))
			return (presence_state["rows"] as Array).duplicate(true)
		if rpc_name == "kingrpg_remove_presence":
			presence_state["removes"].append(body.duplicate(true))
			return {}
		return {}
	cloud.presence_throttle_seconds = 0.05
	cloud.upsert_online_presence("wongyu", {"name": "원규", "class": "warrior", "gender": "male", "hair_style": "short_cut", "hair_color": "brown", "level": 12}, "town", Vector2(1600.5, 2156.0), "red", true)
	var upserts: Array = presence_state["upserts"]
	check(upserts.size() == 1, "Force presence upsert is sent immediately (got %d)" % upserts.size())
	if upserts.size() > 0:
		var up_body: Dictionary = upserts[0]
		check(str(up_body.get("p_account", "")) == "wongyu" and str(up_body.get("p_map_id", "")) == "town", "Presence upsert sends account + map id (p_account/p_map_id)")
		check(is_equal_approx(float(up_body.get("p_pos_x", -1.0)), 1600.5) and is_equal_approx(float(up_body.get("p_pos_y", -1.0)), 2156.0), "Presence upsert sends world position (%.1f, %.1f)" % [float(up_body.get("p_pos_x", 0.0)), float(up_body.get("p_pos_y", 0.0))])
		check(str(up_body.get("p_pk_status", "")) == "red", "Presence upsert sends pk_status")
		var up_char: Dictionary = up_body.get("p_char_data", {})
		check(str(up_char.get("name", "")) == "원규" and str(up_char.get("class", "")) == "warrior" and int(up_char.get("level", 0)) == 12, "Presence upsert sends char_data (name/class/level)")
	cloud.upsert_online_presence("wongyu", {"name": "원규", "class": "warrior", "level": 12}, "town", Vector2(1610.0, 2156.0), "red")
	check(presence_state["upserts"].size() == 1, "Repeated presence upsert inside the throttle window is queued, not sent")
	await _wait_seconds(0.2)
	var upserts_after: Array = presence_state["upserts"]
	check(upserts_after.size() == 2 and is_equal_approx(float(upserts_after[1].get("p_pos_x", 0.0)), 1610.0), "Queued presence upsert flushes after the throttle window (count %d)" % upserts_after.size())
	var fetched_signals: Array = []
	var on_fetched = func(map_id, players):
		fetched_signals.append({"map_id": map_id, "players": players})
	cloud.online_players_fetched.connect(on_fetched)
	cloud.fetch_online_players("town")
	await _wait(3)
	cloud.online_players_fetched.disconnect(on_fetched)
	check((presence_state["fetches"] as Array).size() == 1, "fetch_online_players calls kingrpg_get_online_players")
	if (presence_state["fetches"] as Array).size() > 0:
		var fetch_body: Dictionary = presence_state["fetches"][0]
		check(str(fetch_body.get("p_map_id", "")) == "town" and str(fetch_body.get("p_account", "")) == "wongyu", "Online players fetch sends map id and self account (to exclude self)")
	check(fetched_signals.size() == 1 and str(fetched_signals[0].get("map_id", "")) == "town", "fetch_online_players emits online_players_fetched(map_id, players)")
	if fetched_signals.size() > 0:
		var players: Array = fetched_signals[0].get("players", [])
		check(players.size() == 2, "Presence rows normalize to 2 valid players (invalid row dropped) (got %d)" % players.size())
		if players.size() >= 2:
			var p0: Dictionary = players[0]
			check(str(p0.get("account_id", "")) == "friend01" and str(p0.get("name", "")) == "접속친구", "Normalized player keeps account id + real nickname")
			check(str(p0.get("class", "")) == "ranger" and str(p0.get("gender", "")) == "female" and str(p0.get("hair_style", "")) == "ponytail" and str(p0.get("hair_color", "")) == "black" and int(p0.get("level", 0)) == 9, "Normalized player keeps class/gender/hair/level from char_data")
			check(str(p0.get("pk_status", "")) == "red" and is_equal_approx(float(p0.get("x", -1.0)), 111.0) and is_equal_approx(float(p0.get("y", -1.0)), 222.0), "Normalized player keeps pk_status and position (%.1f, %.1f)" % [float(p0.get("x", 0.0)), float(p0.get("y", 0.0))])
			var p1: Dictionary = players[1]
			check(str(p1.get("name", "")) == "다른친구" and str(p1.get("class", "")) == "mage" and int(p1.get("level", 0)) == 4 and str(p1.get("pk_status", "")) == "normal", "JSON-string char_data also normalizes (다른친구 mage Lv.4)")
	cloud.remove_online_presence("wongyu")
	var removes: Array = presence_state["removes"]
	check(removes.size() == 1 and str(removes[0].get("p_account", "")) == "wongyu", "remove_online_presence calls kingrpg_remove_presence with the account")
	cloud.presence_throttle_seconds = cloud.PRESENCE_THROTTLE_SECONDS
	check(is_equal_approx(cloud.PRESENCE_THROTTLE_SECONDS, 1.2) and is_equal_approx(cloud.PRESENCE_ONLINE_WINDOW_SECONDS, 15.0), "Presence throttle is ~1.2s and the online window is 15s")

	# 정리
	gs.reset_session(gs.MODE_GUEST)
	cloud.rpc_mock = Callable()
	cloud.prefs_path = cloud.PREF_PATH
	cloud.cache_path = cloud.CACHE_PATH
	_remove_file(TEST_PREF_PATH)
	_remove_file(TEST_CACHE_PATH)
	_finish()


func _finish() -> void:
	print("TEST_RESULT passed=%d failures=%d" % [passed, failures.size()])
	for f in failures:
		print(" - ", f)
	quit(0 if failures.is_empty() else 1)
