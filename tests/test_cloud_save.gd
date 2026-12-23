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



func _has_account(players: Array, account_id: String) -> bool:
	for p in players:
		if typeof(p) == TYPE_DICTIONARY and str(p.get("account_id", "")) == account_id:
			return true
	return false


func _count_realtime_frames(outbox: Array, kind: String, event_name: String) -> int:
	var n: int = 0
	for f in outbox:
		if typeof(f) != TYPE_DICTIONARY:
			continue
		if kind == "broadcast":
			var payload: Dictionary = f.get("payload", {})
			if str(f.get("event", "")) == "broadcast" and str(payload.get("event", "")) == event_name:
				n += 1
		elif str(f.get("event", "")) == kind:
			n += 1
	return n


func _last_realtime_payload(outbox: Array, kind: String, event_name: String) -> Dictionary:
	var last: Dictionary = {}
	for f in outbox:
		if typeof(f) != TYPE_DICTIONARY:
			continue
		var payload: Dictionary = f.get("payload", {})
		if kind == "broadcast" and str(f.get("event", "")) == "broadcast" and str(payload.get("event", "")) == event_name:
			last = payload.get("payload", {})
	return last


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


	# =====================================================================
	# 9) Supabase Realtime WebSocket (Phoenix Channel v1) — 0.1초 실시간 동기화
	# =====================================================================
	cloud.realtime_outbox.clear()
	cloud.realtime_leave()
	cloud.realtime_outbox.clear()

	# 9-a) WebSocket URL · 토픽 · 프레임 빌더
	check(cloud.realtime_websocket_url() == "wss://stuhbsmzusivrbbqowzp.supabase.co/realtime/v1/websocket?apikey=sb_publishable_cFkQ1-TEASOnQROXpdeQnw_4zsIhYS8&vsn=1.0.0", "Realtime WebSocket URL is wss://<project>/realtime/v1/websocket?apikey=<key>&vsn=1.0.0 (%s)" % cloud.realtime_websocket_url())
	check(cloud.realtime_websocket_url("https://example.supabase.co/", "anon-key") == "wss://example.supabase.co/realtime/v1/websocket?apikey=anon-key&vsn=1.0.0", "Realtime URL converts https:// to wss:// and strips a trailing slash")
	check(cloud.realtime_websocket_url("http://localhost:54321", "k") == "ws://localhost:54321/realtime/v1/websocket?apikey=k&vsn=1.0.0", "Realtime URL converts http:// to ws:// for local dev")
	check(cloud.realtime_topic("town") == "realtime:kingrpg:town" and cloud.realtime_topic("hunt_1") == "realtime:kingrpg:hunt_1", "Realtime topic is realtime:kingrpg:<map_id> (town · hunt_1)")
	check(is_equal_approx(cloud.REALTIME_MOVE_INTERVAL_SECONDS, 0.1) and is_equal_approx(cloud.REALTIME_HEARTBEAT_SECONDS, 25.0), "Realtime constants: 0.1s move throttle · 25s heartbeat")

	var rt_join: Dictionary = cloud.build_realtime_join_frame("town", "wongyu", "7")
	check(str(rt_join.get("topic", "")) == "realtime:kingrpg:town" and str(rt_join.get("event", "")) == "phx_join" and str(rt_join.get("ref", "")) == "7", "phx_join frame targets realtime:kingrpg:town with ref")
	var rt_cfg: Dictionary = rt_join.get("payload", {}).get("config", {})
	check(typeof(rt_cfg.get("broadcast", null)) == TYPE_DICTIONARY and bool(rt_cfg["broadcast"].get("self", true)) == false and bool(rt_cfg["broadcast"].get("ack", true)) == false, "phx_join config sets broadcast.self=false and broadcast.ack=false")
	check(str(rt_cfg.get("presence", {}).get("key", "")) == "wongyu", "phx_join config sets presence.key to the account id")

	var rt_hb: Dictionary = cloud.build_realtime_heartbeat_frame("8")
	check(str(rt_hb.get("topic", "")) == "phoenix" and str(rt_hb.get("event", "")) == "heartbeat" and str(rt_hb.get("ref", "")) == "8" and (rt_hb.get("payload", null) as Dictionary).is_empty(), "heartbeat frame goes to the phoenix topic with an empty payload")

	var rt_char := {"name": "원규", "class": "warrior", "gender": "male", "hair_style": "short_cut", "hair_color": "brown", "level": 12}
	var rt_self_state: Dictionary = cloud.build_realtime_self_state("wongyu", rt_char, "town", Vector2(1600.5, 2156.0), "red")
	var rt_track: Dictionary = cloud.build_realtime_presence_track_frame("town", rt_self_state, "3")
	var rt_track_payload: Dictionary = rt_track.get("payload", {})
	check(str(rt_track.get("event", "")) == "presence" and str(rt_track_payload.get("type", "")) == "presence" and str(rt_track_payload.get("event", "")) == "track", "presence track frame uses event=presence with type=presence event=track")
	var rt_track_state: Dictionary = rt_track_payload.get("payload", {})
	check(str(rt_track_state.get("account_id", "")) == "wongyu" and str(rt_track_state.get("map_id", "")) == "town" and is_equal_approx(float(rt_track_state.get("pos_x", 0.0)), 1600.5) and is_equal_approx(float(rt_track_state.get("pos_y", 0.0)), 2156.0) and str(rt_track_state.get("pk_status", "")) == "red" and str(rt_track_state.get("char_data", {}).get("name", "")) == "원규", "presence track payload carries account_id/map_id/pos/char_data/pk_status")

	var rt_move: Dictionary = cloud.build_realtime_broadcast_frame("town", "move", rt_self_state, "4")
	check(str(rt_move.get("event", "")) == "broadcast" and str(rt_move.get("payload", {}).get("type", "")) == "broadcast" and str(rt_move.get("payload", {}).get("event", "")) == "move", "broadcast move frame uses the Phoenix broadcast envelope")
	check(is_equal_approx(float(rt_move.get("payload", {}).get("payload", {}).get("pos_x", 0.0)), 1600.5), "broadcast move payload carries the position")
	var rt_chat_frame: Dictionary = cloud.build_realtime_broadcast_frame("town", "chat", {"account_id": "wongyu", "nickname": "원규", "text": "안녕"}, "5")
	check(str(rt_chat_frame.get("payload", {}).get("event", "")) == "chat" and str(rt_chat_frame.get("payload", {}).get("payload", {}).get("text", "")) == "안녕", "broadcast chat frame carries {account_id, nickname, text}")
	var rt_pk_frame: Dictionary = cloud.build_realtime_broadcast_frame("hunt_1", "pk_hit", {"attacker_id": "wongyu", "target_id": "friend01", "damage": 17, "killed": true}, "6")
	check(str(rt_pk_frame.get("topic", "")) == "realtime:kingrpg:hunt_1" and str(rt_pk_frame.get("payload", {}).get("event", "")) == "pk_hit" and int(rt_pk_frame.get("payload", {}).get("payload", {}).get("damage", 0)) == 17 and bool(rt_pk_frame.get("payload", {}).get("payload", {}).get("killed", false)) == true, "broadcast pk_hit frame carries {attacker_id, target_id, damage, killed} on the hunt_1 topic")
	var rt_leave_frame: Dictionary = cloud.build_realtime_leave_frame("town", "9")
	check(str(rt_leave_frame.get("topic", "")) == "realtime:kingrpg:town" and str(rt_leave_frame.get("event", "")) == "phx_leave" and str(rt_leave_frame.get("ref", "")) == "9", "phx_leave frame targets the channel topic")

	# 9-b) phx_join → phx_reply(ok) → presence track + 즉시 move
	cloud.realtime_outbox.clear()
	cloud.realtime_join("wongyu", rt_char, "town", Vector2(1600.0, 2156.0), "normal")
	check(cloud.realtime_map_id() == "town" and not cloud.is_realtime_connected(), "realtime_join opens the channel but is not connected until phx_reply ok")
	check(cloud.realtime_outbox.size() == 1 and str(cloud.realtime_outbox[0].get("event", "")) == "phx_join" and str(cloud.realtime_outbox[0].get("topic", "")) == "realtime:kingrpg:town", "first realtime frame is phx_join on realtime:kingrpg:town")
	var rt_join_ref: String = cloud.realtime_join_ref()
	check(rt_join_ref != "" and str(cloud.realtime_outbox[0].get("ref", "")) == rt_join_ref, "phx_join frame carries the pending join ref")
	check(not cloud.realtime_broadcast_move("wongyu", rt_char, "town", Vector2(1.0, 2.0), "normal", true), "move broadcast is rejected before the channel joined (HTTP polling stays in charge)")
	check(not cloud.realtime_broadcast_chat("wongyu", "원규", "hi") and not cloud.realtime_broadcast_pk_hit("wongyu", "friend01", 5, false), "chat/pk broadcasts are rejected before the channel joined")
	check(not cloud.handle_realtime_message_text("[1, 2, 3]"), "non-object realtime frame text is ignored")

	var rt_conn_signals: Array = []
	var on_rt_conn = func(connected: bool): rt_conn_signals.append(connected)
	cloud.realtime_connection_changed.connect(on_rt_conn)
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "phx_reply", "ref": rt_join_ref, "payload": {"status": "ok", "response": {}}}))
	check(cloud.is_realtime_connected() and rt_conn_signals == [true], "phx_reply ok joins the channel and emits realtime_connection_changed(true)")
	var rt_after_join: Array = cloud.realtime_outbox.slice(1)
	var rt_tracks: Array = rt_after_join.filter(func(f): return str(f.get("event", "")) == "presence")
	var rt_join_moves: Array = rt_after_join.filter(func(f): return str(f.get("event", "")) == "broadcast" and str(f.get("payload", {}).get("event", "")) == "move")
	check(rt_tracks.size() == 1 and str(rt_tracks[0].get("payload", {}).get("event", "")) == "track", "after join the client sends presence track")
	var rt_track_joined_payload: Dictionary = rt_tracks[0].get("payload", {}).get("payload", {}) if rt_tracks.size() > 0 else {}
	check(str(rt_track_joined_payload.get("account_id", "")) == "wongyu" and str(rt_track_joined_payload.get("char_data", {}).get("class", "")) == "warrior", "the presence track after join sends the player's account + char_data")
	check(rt_join_moves.size() == 1 and is_equal_approx(float(rt_join_moves[0].get("payload", {}).get("payload", {}).get("pos_y", 0.0)), 2156.0), "after join the client broadcasts its move immediately")

	# 9-c) 수신 — presence_state · presence_diff(joins/leaves) · broadcast(move/chat/pk_hit/leave)
	var online_events: Array = []
	var on_online = func(mid, ps): online_events.append({"map_id": mid, "players": ps})
	cloud.online_players_fetched.connect(on_online)
	cloud.handle_realtime_message_text(JSON.stringify({
		"topic": "realtime:kingrpg:town", "event": "presence_state", "ref": null,
		"payload": {
			"wongyu": {"metas": [{"phx_ref": "ref_self", "account_id": "wongyu", "map_id": "town", "pos_x": 1600.0, "pos_y": 2156.0, "pk_status": "normal", "char_data": {"name": "원규", "class": "warrior", "level": 12}}]},
			"friend01": {"metas": [{"phx_ref": "ref_f1", "account_id": "friend01", "map_id": "town", "pos_x": 111.0, "pos_y": 222.0, "pk_status": "red", "char_data": {"name": "접속친구", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 9}}]},
		},
	}))
	check(online_events.size() == 1 and str(online_events.back().get("map_id", "")) == "town", "presence_state emits online_players_fetched for the current map")
	var st_players: Array = online_events.back().get("players", [])
	check(st_players.size() == 1 and str(st_players[0].get("account_id", "")) == "friend01" and str(st_players[0].get("name", "")) == "접속친구" and is_equal_approx(float(st_players[0].get("x", 0.0)), 111.0) and is_equal_approx(float(st_players[0].get("y", 0.0)), 222.0) and str(st_players[0].get("pk_status", "")) == "red", "presence_state players normalize with position/pk_status and exclude self")
	cloud.handle_realtime_message_text(JSON.stringify({
		"topic": "realtime:kingrpg:town", "event": "presence_diff", "ref": null,
		"payload": {"joins": {"friend02": {"metas": [{"phx_ref": "ref_f2", "account_id": "friend02", "map_id": "town", "pos_x": 333.0, "pos_y": 444.0, "pk_status": "normal", "char_data": {"name": "다른친구", "class": "mage", "gender": "female", "hair_style": "wave", "hair_color": "white", "level": 4}}]}}, "leaves": {}},
	}))
	var diff_players: Array = online_events.back().get("players", [])
	check(diff_players.size() == 2 and _has_account(diff_players, "friend01") and _has_account(diff_players, "friend02"), "presence_diff joins adds the joining player to the list (count %d)" % diff_players.size())
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "presence_diff", "ref": null, "payload": {"joins": {}, "leaves": {"friend01": {"metas": [{"phx_ref": "ref_f1", "account_id": "friend01"}]}}}}))
	var left_players: Array = online_events.back().get("players", [])
	check(left_players.size() == 1 and _has_account(left_players, "friend02") and not _has_account(left_players, "friend01"), "presence_diff leaves removes the leaving player immediately")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "presence_diff", "ref": null, "payload": {"joins": {}, "leaves": {"friend02": {"metas": [{"phx_ref": "ref_old_connection", "account_id": "friend02"}]}}}}))
	check(_has_account(online_events.back().get("players", []), "friend02"), "a leave diff for an older phx_ref keeps the player's newer connection")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "move", "payload": {"account_id": "friend02", "map_id": "town", "pos_x": 777.5, "pos_y": 888.0, "pk_status": "brown", "char_data": {"name": "다른친구", "class": "mage", "gender": "female", "hair_style": "wave", "hair_color": "white", "level": 4}}}}))
	var moved_players: Array = online_events.back().get("players", [])
	var moved_ok: bool = false
	for p in moved_players:
		if str(p.get("account_id", "")) == "friend02" and is_equal_approx(float(p.get("x", 0.0)), 777.5) and is_equal_approx(float(p.get("y", 0.0)), 888.0) and str(p.get("pk_status", "")) == "brown":
			moved_ok = true
	check(moved_ok, "broadcast move updates that player's position and pk_status immediately")
	var events_before_other_topic: int = online_events.size()
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_2", "event": "broadcast", "payload": {"type": "broadcast", "event": "move", "payload": {"account_id": "friend02", "map_id": "hunt_2", "pos_x": 1.0, "pos_y": 2.0}}}))
	check(online_events.size() == events_before_other_topic, "frames for another map topic are ignored")

	var chat_signals: Array = []
	var on_rt_chat = func(aid, nick, text): chat_signals.append([aid, nick, text])
	cloud.realtime_chat_received.connect(on_rt_chat)
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "chat", "payload": {"account_id": "friend02", "nickname": "다른친구", "text": "안녕하세요"}}}))
	check(chat_signals.size() == 1 and chat_signals[0][0] == "friend02" and chat_signals[0][1] == "다른친구" and chat_signals[0][2] == "안녕하세요", "broadcast chat emits realtime_chat_received(account_id, nickname, text)")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "chat", "payload": {"account_id": "wongyu", "nickname": "원규", "text": "self echo"}}}))
	check(chat_signals.size() == 1, "a chat broadcast from my own account is ignored")

	var pk_signals: Array = []
	var on_rt_pk = func(atk, tgt, dmg, killed): pk_signals.append([atk, tgt, dmg, killed])
	cloud.realtime_pk_hit_received.connect(on_rt_pk)
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "pk_hit", "payload": {"attacker_id": "friend02", "target_id": "wongyu", "damage": 17, "killed": false}}}))
	check(pk_signals.size() == 1 and pk_signals[0][0] == "friend02" and pk_signals[0][1] == "wongyu" and int(pk_signals[0][2]) == 17 and pk_signals[0][3] == false, "broadcast pk_hit emits realtime_pk_hit_received(attacker_id, target_id, damage, killed)")

	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "leave", "payload": {"account_id": "friend02", "map_id": "town"}}}))
	check((online_events.back().get("players", []) as Array).is_empty(), "broadcast leave removes the player immediately (map change / logout)")

	# 9-d) 발신 — 0.1초 이동 스로틀 · 채팅 · PK 브로드캐스트
	cloud.realtime_outbox.clear()
	check(cloud.realtime_broadcast_move("wongyu", rt_char, "town", Vector2(10.0, 10.0), "normal", true), "force move broadcast succeeds while connected")
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "move") == 1 and is_equal_approx(float(_last_realtime_payload(cloud.realtime_outbox, "broadcast", "move").get("pos_x", 0.0)), 10.0), "force move broadcast is sent immediately with its position")
	check(cloud.realtime_broadcast_move("wongyu", rt_char, "town", Vector2(20.0, 20.0), "normal", false), "move broadcast inside the throttle window is accepted")
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "move") == 1, "move broadcast inside the 0.1s window is queued, not sent immediately")
	await _wait_seconds(0.25)
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "move") == 2 and is_equal_approx(float(_last_realtime_payload(cloud.realtime_outbox, "broadcast", "move").get("pos_x", 0.0)), 20.0), "queued move flushes after 0.1s with the latest position")
	cloud.realtime_outbox.clear()
	check(cloud.realtime_broadcast_chat("wongyu", "원규", "안녕") and _count_realtime_frames(cloud.realtime_outbox, "broadcast", "chat") == 1, "realtime_broadcast_chat sends a chat broadcast frame")
	var sent_chat: Dictionary = _last_realtime_payload(cloud.realtime_outbox, "broadcast", "chat")
	check(str(sent_chat.get("account_id", "")) == "wongyu" and str(sent_chat.get("nickname", "")) == "원규" and str(sent_chat.get("text", "")) == "안녕", "chat broadcast payload is {account_id, nickname, text}")
	check(not cloud.realtime_broadcast_chat("wongyu", "원규", "   "), "blank chat is not broadcast")
	cloud.realtime_outbox.clear()
	check(cloud.realtime_broadcast_pk_hit("wongyu", "friend01", 23, true) and _count_realtime_frames(cloud.realtime_outbox, "broadcast", "pk_hit") == 1, "realtime_broadcast_pk_hit sends a pk_hit broadcast frame")
	var sent_pk: Dictionary = _last_realtime_payload(cloud.realtime_outbox, "broadcast", "pk_hit")
	check(str(sent_pk.get("attacker_id", "")) == "wongyu" and str(sent_pk.get("target_id", "")) == "friend01" and int(sent_pk.get("damage", 0)) == 23 and bool(sent_pk.get("killed", false)) == true, "pk_hit payload is {attacker_id, target_id, damage, killed}")

	# 9-e) 맵 전환 — 옛 토픽 leave 브로드캐스트 + phx_leave 후 새 토픽 phx_join (같은 소켓)
	cloud.realtime_outbox.clear()
	cloud.realtime_switch_map("wongyu", rt_char, "hunt_1", Vector2(500.0, 600.0), "normal")
	check(str(cloud.realtime_map_id()) == "hunt_1" and not cloud.is_realtime_connected(), "realtime_switch_map switches to hunt_1 and waits for the new phx_reply")
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "leave") == 1, "map switch broadcasts leave on the old topic so peers drop the player instantly")
	var leave_bc_payload: Dictionary = _last_realtime_payload(cloud.realtime_outbox, "broadcast", "leave")
	check(str(leave_bc_payload.get("account_id", "")) == "wongyu" and str(leave_bc_payload.get("map_id", "")) == "town", "leave broadcast names the leaving account and old map")
	check(_count_realtime_frames(cloud.realtime_outbox, "phx_leave", "") == 1 and _count_realtime_frames(cloud.realtime_outbox, "phx_join", "") == 1, "map switch sends phx_leave (old topic) then phx_join (new topic)")
	var sw_order_ok: bool = false
	var sw_join_topic: String = ""
	var saw_leave: bool = false
	for f in cloud.realtime_outbox:
		if str(f.get("event", "")) == "phx_leave" and str(f.get("topic", "")) == "realtime:kingrpg:town":
			saw_leave = true
		if saw_leave and str(f.get("event", "")) == "phx_join" and str(f.get("topic", "")) == "realtime:kingrpg:hunt_1":
			sw_order_ok = true
			sw_join_topic = str(f.get("topic", ""))
	check(sw_order_ok and sw_join_topic == "realtime:kingrpg:hunt_1", "phx_leave of the old topic precedes phx_join of realtime:kingrpg:hunt_1")
	var hunt_join_ref: String = cloud.realtime_join_ref()
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "phx_reply", "ref": hunt_join_ref, "payload": {"status": "ok", "response": {}}}))
	check(cloud.is_realtime_connected() and cloud.realtime_map_id() == "hunt_1" and (cloud.realtime_players() as Array).is_empty(), "new phx_reply ok joins hunt_1 with an empty player list")

	# 9-f) 종료 — leave 브로드캐스트 + phx_leave + 연결 해제
	cloud.realtime_outbox.clear()
	cloud.realtime_leave()
	check(not cloud.is_realtime_connected() and cloud.realtime_map_id() == "" and rt_conn_signals.size() >= 2 and rt_conn_signals[0] == true and rt_conn_signals.back() == false, "realtime_leave disconnects and emits realtime_connection_changed(false)")
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "leave") == 1 and _count_realtime_frames(cloud.realtime_outbox, "phx_leave", "") == 1, "realtime_leave broadcasts leave and sends phx_leave before closing")
	check(not cloud.realtime_broadcast_move("wongyu", rt_char, "hunt_1", Vector2(1.0, 2.0), "normal", true) and not cloud.realtime_broadcast_chat("wongyu", "원규", "hi"), "after leave, broadcasts are rejected (fallback polling takes over)")
	cloud.realtime_connection_changed.disconnect(on_rt_conn)
	cloud.online_players_fetched.disconnect(on_online)
	cloud.realtime_chat_received.disconnect(on_rt_chat)
	cloud.realtime_pk_hit_received.disconnect(on_rt_pk)

	# 9-g) Town 통합 — 실시간 연결 중 HTTP 폴링 중단 · 10초 백업 업서트 · move/chat/leave 즉시 반영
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
		if rpc_name == "kingrpg_save_data":
			return {"ok": true}
		return {}
	gs.reset_session(gs.MODE_CLOUD)
	gs.account_id = "wongyu"
	gs.pass_hash = "hash"
	presence_state["upserts"].clear()
	presence_state["fetches"].clear()
	presence_state["removes"].clear()
	cloud.realtime_outbox.clear()
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", {"str": 12, "vit": 10, "int": 7, "dex": 8, "mp": 7, "luk": 8}), "cloud character created for the realtime Town integration")
	check(gs.enter_game(0), "cloud character enters the game for the realtime Town integration")
	var rt_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(rt_town)
	await _wait(4)
	rt_town.set_process(false)
	check(rt_town.presence_map_id() == "town" and str(cloud.realtime_map_id()) == "town" and not cloud.is_realtime_connected(), "entering Town in cloud mode opens realtime:kingrpg:town (connected only after phx_reply ok)")
	check(cloud.realtime_outbox.size() >= 1 and str(cloud.realtime_outbox[0].get("topic", "")) == "realtime:kingrpg:town" and str(cloud.realtime_outbox[0].get("event", "")) == "phx_join", "Town's entry sends phx_join on the town topic")
	var fallback_fetches_before: int = (presence_state["fetches"] as Array).size()
	rt_town._process_presence(1.6)
	await _wait(2)
	check((presence_state["fetches"] as Array).size() == fallback_fetches_before + 1, "fallback: while the realtime socket is not joined, Town polls kingrpg_get_online_players over HTTP")
	var town_join_ref: String = cloud.realtime_join_ref()
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "phx_reply", "ref": town_join_ref, "payload": {"status": "ok", "response": {}}}))
	check(cloud.is_realtime_connected(), "phx_reply ok makes the Town realtime channel live")
	var rt_fetches_before: int = (presence_state["fetches"] as Array).size()
	for i in range(3):
		rt_town._process_presence(0.2)
	await _wait(2)
	check((presence_state["fetches"] as Array).size() == rt_fetches_before, "while the realtime channel is live, Town stops HTTP presence polling")
	var upserts_before: int = (presence_state["upserts"] as Array).size()
	rt_town._process_presence(10.5)
	check((presence_state["upserts"] as Array).size() == upserts_before + 1, "while the realtime channel is live, HTTP presence upsert runs only as a ~10s backup")
	var move_count_before: int = _count_realtime_frames(cloud.realtime_outbox, "broadcast", "move")
	var rt_start_pos: Vector2 = rt_town.player_actor().position
	rt_town.player_actor().position = rt_start_pos + Vector2(24.0, 0.0)
	rt_town._process_presence(0.05)
	await _wait_seconds(0.25)
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "move") >= move_count_before + 1, "moving in Town broadcasts a realtime move frame")
	var rt_move_payload: Dictionary = _last_realtime_payload(cloud.realtime_outbox, "broadcast", "move")
	check(is_equal_approx(float(rt_move_payload.get("pos_x", 0.0)), float(rt_start_pos.x + 24.0)), "the move broadcast carries the player's current position (%.1f)" % float(rt_move_payload.get("pos_x", 0.0)))
	cloud.handle_realtime_message_text(JSON.stringify({
		"topic": "realtime:kingrpg:town", "event": "presence_state", "ref": null,
		"payload": {"friend01": {"metas": [{"phx_ref": "town_ref_f1", "account_id": "friend01", "map_id": "town", "pos_x": 1400.0, "pos_y": 2000.0, "pk_status": "red", "char_data": {"name": "접속친구", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 9}}]}},
	}))
	await _wait(2)
	check(rt_town.other_players().has("friend01") and rt_town.other_player_actor("friend01") != null, "presence_state adds a real remote player to Town via online_players_fetched")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "chat", "payload": {"account_id": "friend01", "nickname": "접속친구", "text": "광장에서 만나요"}}}))
	await _wait(2)
	var rt_actor = rt_town.other_player_actor("friend01")
	check(rt_actor != null and rt_actor.has_bubble() and rt_actor.bubble_text() == "광장에서 만나요", "realtime chat shows a speech bubble on the remote TownActor")
	check("\n".join(rt_town.chat_history()).contains("[접속친구]: 광장에서 만나요"), "realtime chat appends to the Town chat log")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "move", "payload": {"account_id": "friend01", "map_id": "town", "pos_x": 1700.0, "pos_y": 2100.0, "pk_status": "normal", "char_data": {"name": "접속친구", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 9}}}}))
	await _wait(2)
	var rt_target_pos: Vector2 = rt_town._online_player_data.get("friend01", {}).get("target_pos", Vector2.ZERO)
	check(is_equal_approx(rt_target_pos.x, 1700.0) and is_equal_approx(rt_target_pos.y, 2100.0), "broadcast move updates the remote player's target position in Town")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:town", "event": "broadcast", "payload": {"type": "broadcast", "event": "leave", "payload": {"account_id": "friend01", "map_id": "town"}}}))
	await _wait(2)
	check(not rt_town.other_players().has("friend01"), "broadcast leave removes the remote player from Town immediately")
	cloud.realtime_outbox.clear()
	rt_town.send_chat("실시간 채팅!")
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "chat") == 1, "Town send_chat broadcasts a realtime chat frame")
	var rt_sent_chat: Dictionary = _last_realtime_payload(cloud.realtime_outbox, "broadcast", "chat")
	check(str(rt_sent_chat.get("account_id", "")) == "wongyu" and str(rt_sent_chat.get("nickname", "")) == "원규" and str(rt_sent_chat.get("text", "")) == "실시간 채팅!", "Town chat broadcast carries account_id/nickname/text")
	cloud.realtime_outbox.clear()
	rt_town._leave_presence(true)
	check(_count_realtime_frames(cloud.realtime_outbox, "broadcast", "leave") == 1 and _count_realtime_frames(cloud.realtime_outbox, "phx_leave", "") == 1 and cloud.realtime_map_id() == "" and not cloud.is_realtime_connected(), "Town map-switch leave sends leave broadcast + phx_leave and clears the channel")
	rt_town.queue_free()
	await _wait(2)
	check((presence_state["removes"] as Array).size() >= 1, "leaving Town also removes the HTTP presence row")

	# =====================================================================
	# v13 9칸 장비 시스템 — 9칸 레이아웃 · 직업별 보조 라벨 · 등급 5색 아키텍처
	# · 요구 레벨 5/10/20/30/40/48 · 현재 카탈로그 = 상점(normal Lv.1/5) + 드랍(uncommon Lv.10)
	# · 스탯 반영 · 상점/판매 · 세이브 마이그레이션 · TWOM 강화 스케일링과 증발
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	check(gs.create_character(0, "장비테", "male", "warrior", "short_cut", "black", {"str": 10, "vit": 10, "int": 7, "dex": 8, "mp": 8, "luk": 7}), "v13 test warrior created")
	check(gs.enter_game(0), "v13 test warrior enters game")
	var eq_ch: Dictionary = gs.active_character()
	check(gs.EQUIP_SLOTS == ["weapon", "offhand", "helmet", "armor", "gloves", "boots", "ring", "necklace", "belt"], "EQUIP_SLOTS is the exact 9-slot layout (got %s)" % str(gs.EQUIP_SLOTS))
	for key in gs.EQUIP_SLOTS:
		check(eq_ch.get("equipment", {}).has(key), "Character equipment has the %s slot" % key)
	check(gs.equip_slot_label("offhand", "warrior") == "방패" and gs.equip_slot_label("offhand", "novice") == "방패" and gs.equip_slot_label("offhand", "ranger") == "화살통" and gs.equip_slot_label("offhand", "mage") == "보주", "Offhand slot label is class-specific: 방패 / 화살통 / 보주")
	check(gs.equip_slot_label("helmet", "warrior") == "투구" and gs.equip_slot_label("armor", "warrior") == "갑옷" and gs.equip_slot_label("gloves", "warrior") == "장갑" and gs.equip_slot_label("boots", "warrior") == "신발" and gs.equip_slot_label("ring", "warrior") == "반지" and gs.equip_slot_label("necklace", "warrior") == "목걸이" and gs.equip_slot_label("belt", "warrior") == "벨트", "Slot labels: 투구·갑옷·장갑·신발·반지·목걸이·벨트")
	check(gs.item_slot_label("oak_shield") == "방패" and gs.item_slot_label("leather_quiver") == "화살통" and gs.item_slot_label("apprentice_orb") == "보주", "Offhand item slot label reflects the class (방패/화살통/보주)")

	# --- 등급 5색 아키텍처 (상점 흰색 · 드랍 초록 · 희귀 파랑 · 유니크 보라 · 전설 검붉은색) ---
	check(gs.ITEM_GRADE_COLORS["normal"] == Color(0.95, 0.96, 0.98, 1.0) and gs.ITEM_GRADE_COLORS["uncommon"] == Color(0.35, 0.92, 0.45, 1.0) and gs.ITEM_GRADE_COLORS["rare"] == Color(0.35, 0.68, 1.0, 1.0) and gs.ITEM_GRADE_COLORS["unique"] == Color(0.75, 0.40, 1.0, 1.0) and gs.ITEM_GRADE_COLORS["legendary"] == Color(0.78, 0.12, 0.18, 1.0), "5 grade colors: normal(white) · uncommon(green) · rare(blue) · unique(purple) · legendary(dark crimson)")
	check(gs.ITEM_GRADE_ORDER == ["normal", "uncommon", "rare", "unique", "legendary"] and gs.ITEM_GRADE_LABELS["normal"] == "일반" and gs.ITEM_GRADE_LABELS["uncommon"] == "고급" and gs.ITEM_GRADE_LABELS["rare"] == "희귀" and gs.ITEM_GRADE_LABELS["unique"] == "유니크" and gs.ITEM_GRADE_LABELS["legendary"] == "전설", "5 grade labels remain defined: 일반·고급·희귀·유니크·전설")
	check(gs.ITEM_GRADE_BBCODE.has("rare") and gs.ITEM_GRADE_BBCODE.has("unique") and gs.ITEM_GRADE_BBCODE.has("legendary"), "BBCode grade colors for rare/unique/legendary stay ready for later content")
	check(gs.item_grade("starter_sword") == "normal" and gs.item_grade("steel_sword") == "normal" and gs.item_grade("oak_shield") == "normal" and gs.item_grade("knight_longsword") == "uncommon" and gs.item_grade_label("knight_longsword") == "고급", "Shop gear is normal grade, drop gear is uncommon(고급)")
	check(gs.item_grade_color("knight_longsword", true) == gs.ITEM_GRADE_COLORS["uncommon"] and gs.item_grade_color("knight_longsword", false) != gs.ITEM_GRADE_COLORS["uncommon"] and gs.item_grade_color("steel_sword", true) == gs.ITEM_GRADE_COLORS["normal"], "Drop gear name color is green on dark backgrounds and a readable dark tone on light cards; shop gear is white/ivory")
	# 현재 카탈로그 범위: normal(상점) + uncommon(드랍)만 — rare/unique/legendary 장비는 아직 없음
	var high_grade_in_catalog: Array = []
	for iid in gs.ITEM_INFO.keys():
		if gs.is_equipment_item(str(iid)) and not ["normal", "uncommon"].has(gs.item_grade(str(iid))):
			high_grade_in_catalog.append("%s:%s" % [str(iid), gs.item_grade(str(iid))])
	check(high_grade_in_catalog.is_empty(), "Catalog currently contains only normal & uncommon equipment (rare/unique/legendary held for later) — bad: %s" % str(high_grade_in_catalog))
	check(not gs.ITEM_INFO.has("royal_greatsword") and not gs.ITEM_INFO.has("starlight_staff") and not gs.ITEM_INFO.has("hero_helmet") and not gs.ITEM_INFO.has("abyss_demon_blade") and not gs.ITEM_INFO.has("dragonslayer_holy_sword"), "Rare/unique/legendary equipment entries are not in ITEM_INFO yet")

	# --- 요구 레벨 단계 5·10·20·30·40·48 + 현재 구현 범위(Lv.1·5 상점 normal · Lv.10 드랍 uncommon) ---
	check(gs.EQUIP_REQ_LEVEL_TIERS == [5, 10, 20, 30, 40, 48], "req_level tiers are defined as 5·10·20·30·40·48 (future tiers ready)")
	var missing_tier_slot: String = ""
	for slot_key in gs.EQUIP_SLOTS:
		for want in [[1, "normal"], [5, "normal"], [10, "uncommon"]]:
			var slot_found: bool = false
			for iid in gs.ITEM_INFO.keys():
				if gs.is_equipment_item(str(iid)) and str(gs.ITEM_INFO[iid].get("slot", "")) == slot_key and int(gs.ITEM_INFO[iid].get("req_level", 0)) == int(want[0]) and gs.item_grade(str(iid)) == str(want[1]):
					slot_found = true
					break
			if not slot_found:
				missing_tier_slot += "%d/%s/%s " % [int(want[0]), str(want[1]), slot_key]
	check(missing_tier_slot == "", "All 9 slots have normal Lv.1 · normal Lv.5 · uncommon Lv.10 gear — missing: %s" % missing_tier_slot)
	var v14_tier_missing: String = ""
	for slot_key in ["weapon", "offhand", "helmet", "armor", "gloves", "boots"]:
		for cls in ["warrior", "ranger", "mage"]:
			for want_req in [1, 5, 10, 20, 30, 40, 48]:
				var found_req: bool = false
				for iid in gs.ITEM_INFO.keys():
					var info_i: Dictionary = gs.ITEM_INFO[iid]
					if gs.is_equipment_item(str(iid)) and str(info_i.get("slot", "")) == slot_key and str(info_i.get("class", "")) == cls and int(info_i.get("req_level", 0)) == want_req and gs.item_grade(str(iid)) == "normal":
						found_req = true
						break
				if not found_req:
					v14_tier_missing += "%s/%s/Lv.%d " % [cls, slot_key, want_req]
	check(v14_tier_missing == "", "v14: every class has normal shop gear for all 6 combat slots across tiers 1·5·10·20·30·40·48 — missing: %s" % v14_tier_missing)
	var v14_uncommon_missing: String = ""
	for slot_key in ["weapon", "offhand", "helmet", "armor", "gloves", "boots"]:
		for cls in ["warrior", "ranger", "mage"]:
			for want_req in [5, 10]:
				var found_uncommon: bool = false
				for iid in gs.ITEM_INFO.keys():
					var info_u: Dictionary = gs.ITEM_INFO[iid]
					if gs.is_equipment_item(str(iid)) and str(info_u.get("slot", "")) == slot_key and str(info_u.get("class", "")) == cls and int(info_u.get("req_level", 0)) == want_req and gs.item_grade(str(iid)) == "uncommon":
						found_uncommon = true
						break
				if not found_uncommon:
					v14_uncommon_missing += "%s/%s/Lv.%d " % [cls, slot_key, want_req]
	check(v14_uncommon_missing == "", "v14: every class has uncommon Lv.5 and Lv.10 boss-drop gear for all 6 combat slots — missing: %s" % v14_uncommon_missing)
	var made_req: Dictionary = gs.make_item("knight_longsword", 1)
	check(int(made_req.get("req_level", 0)) == 10 and int(made_req.get("enhance", -1)) == 0, "make_item stores req_level=10 and enhance=0 on the instance")

	# --- 직업 제한 · 요구 레벨 강제 ---
	check(gs.grant_item("leather_quiver", 1), "grant leather_quiver to warrior")
	var w_quiver_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "leather_quiver":
			w_quiver_uid = int(item.get("uid", -1))
	var rejected_quiver: bool = not gs.equip_item(w_quiver_uid)
	check(rejected_quiver and gs.last_equip_error.contains("착용할 수 없습니다"), "Warrior cannot equip the ranger 화살통 — clear class message (%s)" % gs.last_equip_error)
	check(gs.grant_item("knight_longsword", 1), "grant knight_longsword (req Lv.10 uncommon) at Lv.1")
	var w_sword_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "knight_longsword":
			w_sword_uid = int(item.get("uid", -1))
	var rejected_low: bool = not gs.equip_item(w_sword_uid)
	check(rejected_low and gs.last_equip_error == "Lv.10 이상 착용 가능합니다.", "Equipping a Lv.10 item at Lv.1 is blocked with 'Lv.10 이상 착용 가능합니다.' (%s)" % gs.last_equip_error)
	check(gs.equip_block_reason("apprentice_orb", eq_ch) == "이 직업(워리어)은 착용할 수 없습니다." and gs.equip_block_reason("knight_longsword", eq_ch) == "Lv.10 이상 착용 가능합니다." and gs.equip_block_reason("steel_sword", eq_ch) == "Lv.5 이상 착용 가능합니다.", "equip_block_reason reports class first then req_level tiers")
	var starter_weapon_uid: int = int(gs.active_equipment().get("weapon", {}).get("uid", 0))
	eq_ch["level"] = 10
	check(gs.equip_item(w_sword_uid), "At Lv.10 the knight_longsword equips successfully")
	check(str(gs.active_equipment().get("weapon", {}).get("id", "")) == "knight_longsword", "Weapon slot now holds knight_longsword")
	check(gs.find_item_index(gs.active_inventory(), starter_weapon_uid) >= 0, "Swapped-out starter weapon returns to the bag with the same uid (non-stacking)")

	# --- 장착/해제 스탯 반영: 공격력 · 방어력 · max_hp · max_mana ---
	check(is_equal_approx(gs.character_attack_power(eq_ch), 10.0 * 1.6 + 18.0), "Knight longsword attack = STR 10×1.6 + 18 = 34 (%.1f)" % gs.character_attack_power(eq_ch))
	check(is_equal_approx(gs.character_defense(eq_ch), 3.0), "Starter armor 2 + boots 1 = 3 defense (%.1f)" % gs.character_defense(eq_ch))
	check(int(eq_ch.get("max_hp", 0)) == 200 and int(eq_ch.get("max_mana", 0)) == 80, "Base max HP 200 · max MP 80")
	check(gs.character_fire_resistance(eq_ch) == 0 and gs.character_fire_resistance() == 0, "Starter gear has no 화염저항 (fire_res 0)")
	# 장신구 화염저항 보너스 (반지·목걸이·벨트, Lv.1 +3 · Lv.5 +4 · Lv.10 +6/+8)
	check(int(gs.item_bonus("copper_ring").get("fire_res", 0)) == 3 and int(gs.item_bonus("silver_ring").get("fire_res", 0)) == 4 and int(gs.item_bonus("ruby_ring").get("fire_res", 0)) == 6, "Ring fire_res: 구리 반지 +3 · 은 반지 +4 · 루비 반지 +6")
	check(int(gs.item_bonus("wood_necklace").get("fire_res", 0)) == 3 and int(gs.item_bonus("bronze_necklace").get("fire_res", 0)) == 4 and int(gs.item_bonus("silver_pendant").get("fire_res", 0)) == 8, "Necklace fire_res: 나무 목걸이 +3 · 청동 목걸이 +4 · 은빛 팬던트 +8")
	check(int(gs.item_bonus("leather_belt").get("fire_res", 0)) == 3 and int(gs.item_bonus("sturdy_belt").get("fire_res", 0)) == 4 and int(gs.item_bonus("battle_belt").get("fire_res", 0)) == 6, "Belt fire_res: 가죽 벨트 +3 · 튼튼한 벨트 +4 · 전투 벨트 +6")
	check(gs.item_stats_text({"id": "ruby_ring", "enhance": 0}).contains("화염저항 +6") and gs.item_stats_text({"id": "silver_pendant", "enhance": 0}).contains("화염저항 +8"), "Accessory stat text includes 화염저항 +N")
	for acc_slot in ["ring", "necklace", "belt"]:
		for iid in gs.ITEM_INFO.keys():
			if gs.is_equipment_item(str(iid)) and str(gs.ITEM_INFO[iid].get("slot", "")) == acc_slot:
				if int(gs.item_bonus(str(iid)).get("fire_res", 0)) <= 0:
					check(false, "Accessory %s (%s) has fire_res" % [str(iid), acc_slot])
	check(true, "Every ring/necklace/belt equipment piece has a fire_res bonus")
	var equip_plan: Array = [
		["chain_armor", "armor", 34.0, 9.0, 220, 80],
		["silver_pendant", "necklace", 34.0, 11.0, 240, 90],
		["steel_gauntlets", "gloves", 36.0, 16.0, 240, 90],
		["ruby_ring", "ring", 38.0, 16.0, 240, 90],
		["battle_belt", "belt", 38.0, 19.0, 250, 90],
		["light_battle_boots", "boots", 38.0, 22.0, 250, 90],
		["iron_kite_shield", "offhand", 38.0, 32.0, 270, 90],
		["iron_helmet", "helmet", 38.0, 37.0, 280, 90],
	]
	for step in equip_plan:
		var step_id: String = str(step[0])
		check(gs.grant_item(step_id, 1), "grant %s for stat check" % step_id)
		var step_uid: int = -1
		for item in gs.active_inventory():
			if str(item.get("id", "")) == step_id:
				step_uid = int(item.get("uid", -1))
		check(gs.equip_item(step_uid), "equip %s" % step_id)
		check(str(gs.active_equipment().get(str(step[1]), {}).get("id", "")) == step_id, "%s occupies the %s slot" % [step_id, str(step[1])])
		check(is_equal_approx(gs.character_attack_power(eq_ch), float(step[2])), "After %s attack power = %.1f (got %.1f)" % [step_id, float(step[2]), gs.character_attack_power(eq_ch)])
		check(is_equal_approx(gs.character_defense(eq_ch), float(step[3])), "After %s defense = %.1f (got %.1f)" % [step_id, float(step[3]), gs.character_defense(eq_ch)])
		check(int(eq_ch.get("max_hp", 0)) == int(step[4]) and int(eq_ch.get("max_mana", 0)) == int(step[5]), "After %s max HP %d / max MP %d (got %d/%d)" % [step_id, int(step[4]), int(step[5]), int(eq_ch.get("max_hp", 0)), int(eq_ch.get("max_mana", 0))])
	# 해제 시 +HP/+MP 감소 + 현재 HP/MP 클램프
	check(gs.character_fire_resistance(eq_ch) == 20 and gs.character_fire_resistance() == 20, "Equipped accessories sum fire_res = 8(pendant) + 6(ring) + 6(belt) = 20")
	eq_ch["hp"] = 280
	eq_ch["mana"] = 90
	var pendant_uid: int = int(gs.active_equipment().get("necklace", {}).get("uid", 0))
	check(gs.unequip_slot("necklace"), "unequip silver_pendant")
	check(gs.find_item_index(gs.active_inventory(), pendant_uid) >= 0, "Unequipped necklace returns to the bag with the same uid")
	check(int(eq_ch.get("max_hp", 0)) == 260 and int(eq_ch.get("max_mana", 0)) == 80, "Unequipping +HP/+MP necklace lowers max HP 260 / max MP 80")
	check(int(eq_ch.get("hp", 0)) == 260 and int(eq_ch.get("mana", 0)) == 80, "Current HP/MP clamp down to the new maximum (260/80)")
	check(is_equal_approx(gs.character_defense(eq_ch), 35.0), "Defense drops by the necklace's 2 (37 → 35)")
	check(gs.character_fire_resistance(eq_ch) == 12, "Unequipping the pendant drops fire_res from 20 to 12 (ring 6 + belt 6)")
	# 법사 PK — 물리 방어력 무시 · 화염저항으로만 감소 (최대 75%)
	check(gs.calculate_pk_damage(50.0, 0.0, "mage") == 5 and gs.calculate_pk_damage(50.0, 10.0, "mage") == 5 and gs.calculate_pk_damage(50.0, 999.0, "mage") == 5, "Mage PK ignores target defense completely (raw 50 · def 0/10/999 → 5)")
	check(gs.calculate_pk_damage(100.0, 999.0, "mage", 50.0) == 5 and gs.calculate_pk_damage(100.0, 999.0, "mage", 25.0) == 8 and gs.calculate_pk_damage(100.0, 999.0, "mage", 200.0) == 3, "Mage PK is reduced by target fire_res%%: 50 → 5 · 25 → 8 · 200(clamp 75%%) → 3")
	check(gs.calculate_pk_damage(5.0, 0.0, "mage", 90.0) == 1, "Mage PK never drops below 1 even at high fire_res")
	check(gs.calculate_pk_damage(50.0, 10.0, "warrior", 50.0) == 4 and gs.calculate_pk_damage(50.0, 10.0, "ranger", 50.0) == 4, "Warrior/Ranger PK uses target defense and ignores fire_res (raw 50 · def 10 · fire 50 → 4)")
	check(gs.calculate_pk_damage(50.0, 10.0, "warrior") == 4 and gs.calculate_pk_damage(50.0, 999.0, "warrior") == 1, "Warrior PK still reduced by target defense (raw 50 · def 10 → 4 · def 999 → 1)")

	# --- 상점/판매 + 상점 등급 규칙 ---
	var shop_bad: String = ""
	for shop_id in gs.SHOP_ITEM_IDS:
		if gs.is_stackable(str(shop_id)):
			continue
		if gs.item_grade(str(shop_id)) != "normal" or not [1, 5, 10, 20, 30, 40, 48].has(gs.item_req_level(str(shop_id))):
			shop_bad += str(shop_id) + " "
	check(shop_bad == "", "v14: Every shop equipment item is normal grade at req_level tiers 1·5·10·20·30·40·48 — bad: %s" % shop_bad)
	check(not gs.SHOP_ITEM_IDS.has("knight_longsword") and not gs.SHOP_ITEM_IDS.has("iron_helmet") and not gs.SHOP_ITEM_IDS.has("ruby_ring") and not gs.SHOP_ITEM_IDS.has("iron_kite_shield"), "Uncommon drop gear is not sold in the Town Shop")
	check(not gs.SHOP_ITEM_IDS.has("copper_ring") and not gs.SHOP_ITEM_IDS.has("silver_ring") and not gs.SHOP_ITEM_IDS.has("ruby_ring") and not gs.SHOP_ITEM_IDS.has("wood_necklace") and not gs.SHOP_ITEM_IDS.has("bronze_necklace") and not gs.SHOP_ITEM_IDS.has("silver_pendant") and not gs.SHOP_ITEM_IDS.has("leather_belt") and not gs.SHOP_ITEM_IDS.has("sturdy_belt") and not gs.SHOP_ITEM_IDS.has("battle_belt"), "v14: Accessories (ring · necklace · belt) are crafting-only — none in SHOP_ITEM_IDS")
	var shop_gold_before: int = int(eq_ch.get("gold", 0))
	var buy_ok: Dictionary = gs.buy_item("steel_sword")
	check(bool(buy_ok.get("ok", false)) and int(eq_ch.get("gold", 0)) == shop_gold_before - 900, "Buying steel_sword (normal Lv.5) from the shop deducts 900 G")
	var bought_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "steel_sword":
			bought_uid = int(item.get("uid", -1))
	var buy_blocked: Dictionary = gs.buy_item("knight_longsword")
	check(not bool(buy_blocked.get("ok", true)) and str(buy_blocked.get("error", "")) == "판매하지 않는 상품입니다.", "Drop-only knight_longsword cannot be bought from the Town Shop (%s)" % str(buy_blocked.get("error", "")))
	var buy_acc_blocked: Dictionary = gs.buy_item("bronze_necklace")
	check(not bool(buy_acc_blocked.get("ok", true)) and str(buy_acc_blocked.get("error", "")) == "판매하지 않는 상품입니다.", "Craft-only accessory bronze_necklace cannot be bought from the Town Shop (%s)" % str(buy_acc_blocked.get("error", "")))
	var sell_ok: Dictionary = gs.sell_item(bought_uid)
	check(bool(sell_ok.get("ok", false)) and int(sell_ok.get("price", 0)) == 450 and int(eq_ch.get("gold", 0)) == shop_gold_before - 900 + 450, "Selling steel_sword returns its 50%% value (+450 G)")
	check(gs.find_item_index(gs.active_inventory(), bought_uid) < 0, "Sold equipment leaves the bag")
	var potion_uid_sell: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "potion_hp":
			potion_uid_sell = int(item.get("uid", -1))
	var gold_pre_potion_sell: int = int(eq_ch.get("gold", 0))
	var potion_sell: Dictionary = gs.sell_item(potion_uid_sell)
	check(bool(potion_sell.get("ok", false)) and int(potion_sell.get("price", 0)) == 40 and int(eq_ch.get("gold", 0)) == gold_pre_potion_sell + 40, "Selling one potion from a stack adds 40 G")

	# --- 대장장이 강화: 성공률 표 (무기 +1~+6 100% · +7 30% · +8 15% · +9 이상 10% / 방어구 +1~+4 100% · +5 30% · +6 15% · +7 이상 10%) ---
	var w_rates_ok: bool = true
	for lvl in range(0, 6):
		if not is_equal_approx(gs.enhancement_success_rate("steel_sword", lvl), 1.0):
			w_rates_ok = false
	check(w_rates_ok, "Weapon enhancement +1~+6 is 100%% safe")
	check(is_equal_approx(gs.enhancement_success_rate("steel_sword", 6), 0.30) and is_equal_approx(gs.enhancement_success_rate("steel_sword", 7), 0.15) and is_equal_approx(gs.enhancement_success_rate("steel_sword", 8), 0.10) and is_equal_approx(gs.enhancement_success_rate("steel_sword", 9), 0.10) and is_equal_approx(gs.enhancement_success_rate("steel_sword", 20), 0.10), "Weapon enhancement +7 30%% · +8 15%% · +9+ fixed 10%%")
	var a_rates_ok: bool = true
	for lvl in range(0, 4):
		if not is_equal_approx(gs.enhancement_success_rate("cloth_hat", lvl), 1.0):
			a_rates_ok = false
	check(a_rates_ok, "Armor enhancement +1~+4 is 100%% safe")
	check(is_equal_approx(gs.enhancement_success_rate("cloth_hat", 4), 0.30) and is_equal_approx(gs.enhancement_success_rate("cloth_hat", 5), 0.15) and is_equal_approx(gs.enhancement_success_rate("cloth_hat", 6), 0.10) and is_equal_approx(gs.enhancement_success_rate("cloth_hat", 7), 0.10) and is_equal_approx(gs.enhancement_success_rate("cloth_hat", 30), 0.10), "Armor enhancement +5 30%% · +6 15%% · +7+ fixed 10%%")
	check(gs.enhancement_success_rate("oak_shield", 4) == 0.30 and gs.enhancement_success_rate("ruby_ring", 4) == 0.30 and gs.enhancement_success_rate("silver_pendant", 4) == 0.30, "Offhand/ring/necklace follow the armor enhancement table")
	check(not gs.enhancement_destroys_on_failure("steel_sword", 5) and gs.enhancement_destroys_on_failure("steel_sword", 6), "Weapon +6→+7 is the first destruction-risk step")
	check(not gs.enhancement_destroys_on_failure("cloth_hat", 3) and gs.enhancement_destroys_on_failure("cloth_hat", 4), "Armor +4→+5 is the first destruction-risk step")

	# --- TWOM(아이모) 공식 강화 스케일링: 무기 0~6강 +11%/강 · 7강+ +22%/강 / 법사 티어별 14~23% / 방어구 1~4강 +10% · 5강+ +20% ---
	check(is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 1), 11.0) and is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 6), 66.0) and is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 7), 88.0) and is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 8), 110.0) and is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 9), 132.0) and is_equal_approx(gs.enhancement_bonus_percent("steel_sword", 10), 154.0), "TWOM weapon scaling (warrior/ranger): +11%% per level through +6 (66%%) then +22%% from +7 (88/110/132/154%%)")
	check(is_equal_approx(gs.enhancement_bonus_percent("hunter_bow", 6), 66.0) and is_equal_approx(gs.enhancement_bonus_percent("hunter_bow", 8), 110.0), "Ranger bow shares the +11%% / +22%% weapon scaling")
	check(is_equal_approx(gs.enhancement_bonus_percent("starter_staff", 6), 84.0) and is_equal_approx(gs.enhancement_bonus_percent("starter_staff", 7), 112.0) and is_equal_approx(gs.enhancement_bonus_percent("oak_staff", 6), 90.0) and is_equal_approx(gs.enhancement_bonus_percent("oak_staff", 7), 120.0) and is_equal_approx(gs.enhancement_bonus_percent("rune_staff", 6), 96.0) and is_equal_approx(gs.enhancement_bonus_percent("rune_staff", 7), 128.0), "Mage staff scales by tier: Lv.1 14%% · Lv.5 15%% · Lv.10 16%% per level through +6 and doubles from +7")
	check(is_equal_approx(gs.mage_enhance_pct_for_req(1), 14.0) and is_equal_approx(gs.mage_enhance_pct_for_req(5), 15.0) and is_equal_approx(gs.mage_enhance_pct_for_req(10), 16.0) and is_equal_approx(gs.mage_enhance_pct_for_req(20), 18.0) and is_equal_approx(gs.mage_enhance_pct_for_req(30), 20.0) and is_equal_approx(gs.mage_enhance_pct_for_req(40), 22.0) and is_equal_approx(gs.mage_enhance_pct_for_req(48), 23.0), "Mage staff tier table reserved for future req tiers: 14/15/16/18/20/22/23%% per level")
	check(is_equal_approx(gs.enhancement_bonus_percent("cloth_hat", 1), 10.0) and is_equal_approx(gs.enhancement_bonus_percent("cloth_hat", 4), 40.0) and is_equal_approx(gs.enhancement_bonus_percent("cloth_hat", 5), 60.0) and is_equal_approx(gs.enhancement_bonus_percent("cloth_hat", 6), 80.0) and is_equal_approx(gs.enhancement_bonus_percent("cloth_hat", 7), 100.0), "Armor scaling: +10%% per level through +4 (40%%) then +20%% from +5 (60/80/100%%)")
	var sample_sword: Dictionary = {"id": "steel_sword", "enhance": 7}
	check(is_equal_approx(gs.item_effective_value(sample_sword, "atk"), 18.8), "Steel sword +7: 10 × (1 + 88%%) = 18.8 atk (got %.1f)" % gs.item_effective_value(sample_sword, "atk"))
	var sample_staff: Dictionary = {"id": "rune_staff", "enhance": 6}
	check(is_equal_approx(gs.item_effective_value(sample_staff, "atk"), 35.3), "Rune staff +6: 18 × (1 + 96%%) = 35.3 atk (got %.1f)" % gs.item_effective_value(sample_staff, "atk"))
	var sample_armor: Dictionary = {"id": "chain_armor", "enhance": 5}
	check(is_equal_approx(gs.item_effective_value(sample_armor, "def"), 13.0), "Chain armor +5 (base 8): 8 + 4×1.0 + 1×1.6 = 13.6 → floor 13 def (got %.1f)" % gs.item_effective_value(sample_armor, "def"))
	check(is_equal_approx(gs.item_effective_value({"id": "chain_armor", "enhance": 8}, "def"), 18.0), "Chain armor +8 (base 8): 8 + 4×1.0 + 4×1.6 = 18.4 → floor 18 def")
	# TWOM 방어구 DEF 공식 예시(사용자 제공): base 16 → +1 17 · +2 19 · +3 20 · +4 22 · +5 25 · +6 28 · +7 32
	var armor16_expected: Array = [17, 19, 20, 22, 25, 28, 32]
	var armor16_ok: bool = true
	for i in range(1, 8):
		if gs.armor_enhanced_stat(16.0, i) != int(armor16_expected[i - 1]):
			armor16_ok = false
	check(armor16_ok, "TWOM armor DEF formula (base 16): +1 17 · +2 19 · +3 20 · +4 22 · +5 25 · +6 28 · +7 32 (floor)")
	check(gs.armor_enhanced_stat(1.0, 1) == 2 and gs.armor_enhanced_stat(1.0, 4) == 5 and gs.armor_enhanced_stat(1.0, 5) == 6 and gs.armor_enhanced_stat(1.0, 7) == 8, "Low base def (1) uses the min 1.0 per-level gain: +1 2 · +4 5 · +5 6 · +7 8")
	var scaled_ch: Dictionary = {"class": "warrior", "level": 50, "stats": {"str": 10, "vit": 10, "int": 7, "dex": 8, "mp": 8, "luk": 7}, "equipment": {"weapon": {"id": "steel_sword", "enhance": 6}, "offhand": null, "helmet": null, "armor": {"id": "chain_armor", "enhance": 6}, "gloves": null, "boots": null, "ring": null, "necklace": null, "belt": null}}
	check(is_equal_approx(gs.character_attack_power(scaled_ch), 10.0 * 1.6 + 16.6), "Steel sword +6 (16.6 atk) gives 16 + 16.6 = 32.6 attack power (got %.1f)" % gs.character_attack_power(scaled_ch))
	check(is_equal_approx(gs.character_defense(scaled_ch), 15.0), "Chain armor +6 (8 + 4×1.0 + 2×1.6 = 15.2 → floor 15) gives 15 defense (got %.1f)" % gs.character_defense(scaled_ch))
	var mage_ch: Dictionary = {"class": "mage", "level": 50, "stats": {"str": 7, "vit": 7, "int": 12, "dex": 7, "mp": 7, "luk": 7}, "equipment": {"weapon": {"id": "rune_staff", "enhance": 7}, "offhand": null, "helmet": null, "armor": null, "gloves": null, "boots": null, "ring": null, "necklace": null, "belt": null}}
	check(is_equal_approx(gs.character_attack_power(mage_ch), 12.0 * 1.6 + 41.0), "Mage rune staff +7: 18 × 2.28 = 41.0 atk + INT 12×1.6 (got %.1f)" % gs.character_attack_power(mage_ch))

	# 강화 성공 — 안전 구간: 천 모자(가방) +1 → 방어 +10% (1 → 1.1)
	var hat_uid_enh: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "cloth_hat":
			hat_uid_enh = int(item.get("uid", -1))
	gs.set_enhance_roll_override(0.99)
	var enh_ok: Dictionary = gs.enhance_item("bag", hat_uid_enh)
	check(bool(enh_ok.get("ok", false)) and bool(enh_ok.get("success", false)) and int(enh_ok.get("level", 0)) == 1, "Safe armor enhancement +0 → +1 succeeds (rate 100%%)")
	var hat_item: Dictionary = gs.active_inventory()[gs.find_item_index(gs.active_inventory(), hat_uid_enh)]
	check(int(hat_item.get("enhance", 0)) == 1 and is_equal_approx(gs.item_effective_value(hat_item, "def"), 2.0) and gs.item_stats_text(hat_item).contains("방어 +2") and gs.item_short_name(hat_item) == "+1 천 모자", "+1 천 모자 gets min +1 armor def (base 1 → 2) and shows +1 name/stats (%s)" % gs.item_stats_text(hat_item))
	# 실패 증발 — 방어구 +5 → +6 (15%): 굴림 0.5 → 실패 → 증발
	hat_item["enhance"] = 5
	gs.set_enhance_roll_override(0.5)
	var enh_fail_armor: Dictionary = gs.enhance_item("bag", hat_uid_enh)
	check(bool(enh_fail_armor.get("ok", false)) and bool(enh_fail_armor.get("destroyed", false)) and not bool(enh_fail_armor.get("success", true)), "Failed armor enhancement above +4 destroys the item (%s)" % str(enh_fail_armor.get("name", "")))
	check(gs.find_item_index(gs.active_inventory(), hat_uid_enh) < 0, "Evaporated armor is removed from the bag")
	# 경계 성공 — 방어구 +4 → +5 (30%) 굴림 0.29 → 성공
	check(gs.grant_item("leather_cap", 1), "grant leather_cap for armor +4→+5 boundary")
	var cap_uid: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "leather_cap":
			cap_uid = int(item.get("uid", -1))
	var cap_item: Dictionary = gs.active_inventory()[gs.find_item_index(gs.active_inventory(), cap_uid)]
	cap_item["enhance"] = 4
	gs.set_enhance_roll_override(0.29)
	var enh_armor_30: Dictionary = gs.enhance_item("bag", cap_uid)
	check(bool(enh_armor_30.get("success", false)) and int(enh_armor_30.get("level", 0)) == 5 and int(enh_armor_30.get("percent", 0)) == 30, "Armor +4 → +5 succeeds at 30%% rate with roll 0.29")
	gs.set_enhance_roll_override(0.30)
	var enh_armor_30_fail: Dictionary = gs.enhance_item("bag", cap_uid)
	check(bool(enh_armor_30_fail.get("destroyed", false)) and int(enh_armor_30_fail.get("percent", 0)) == 15, "Armor +5 → +6 is 15%% and roll 0.30 destroys it")
	# 무기 강화 성공(+0 → +1): TWOM +11% 스케일링 반영 (18 → 20.0)
	var atk_before_enh: float = gs.character_attack_power(eq_ch)
	gs.set_enhance_roll_override(0.99)
	var enh_weapon_ok: Dictionary = gs.enhance_item("equip", "weapon")
	check(bool(enh_weapon_ok.get("success", false)) and int(enh_weapon_ok.get("level", 0)) == 1, "Safe weapon enhancement +0 → +1 succeeds")
	check(is_equal_approx(gs.item_effective_value(gs.active_equipment()["weapon"], "atk"), 20.0), "Knight longsword +1: 18 × 1.11 = 19.98 → 20.0 atk (got %.1f)" % gs.item_effective_value(gs.active_equipment()["weapon"], "atk"))
	check(is_equal_approx(gs.character_attack_power(eq_ch), atk_before_enh + 2.0), "Weapon +1 applies TWOM +11%% scaling (+2.0 · %.1f → %.1f)" % [atk_before_enh, gs.character_attack_power(eq_ch)])
	check(gs.item_stats_text(gs.active_equipment()["weapon"]).contains("공격 +20") and gs.item_stats_text(gs.active_equipment()["weapon"]).contains("공격 범위 17~23"), "Enhanced weapon info shows +20 atk with min-max range 17~23 (%s)" % gs.item_stats_text(gs.active_equipment()["weapon"]))
	# 무기 +6 → +7 실패 시 증발 (30%)
	check(gs.grant_item("steel_sword", 1), "grant steel_sword for weapon +6→+7 destruction")
	var sword_uid_enh: int = -1
	for item in gs.active_inventory():
		if str(item.get("id", "")) == "steel_sword":
			sword_uid_enh = int(item.get("uid", -1))
	var sword_item: Dictionary = gs.active_inventory()[gs.find_item_index(gs.active_inventory(), sword_uid_enh)]
	sword_item["enhance"] = 6
	gs.set_enhance_roll_override(0.30)
	var enh_weapon_fail: Dictionary = gs.enhance_item("bag", sword_uid_enh)
	check(bool(enh_weapon_fail.get("destroyed", false)) and int(enh_weapon_fail.get("percent", 0)) == 30, "Weapon +6 → +7 at 30%% fails with roll 0.30 and destroys the weapon")
	check(gs.find_item_index(gs.active_inventory(), sword_uid_enh) < 0, "Evaporated weapon is removed from the bag")
	gs.set_enhance_roll_override(-1.0)

	# --- 세이브 왕복(장착 강화 · req_level · max HP) ---
	var v13_before: Dictionary = gs.export_save_data()
	var v13_json = JSON.parse_string(JSON.stringify(v13_before))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(v13_json), "v13 9-slot equipment save imports after JSON round-trip")
	var v13_after: Dictionary = gs.export_save_data()
	check(v13_after == v13_before, "v13 export → JSON → import → export round-trip is lossless")
	check(gs.set_active_slot(0) and str(gs.active_equipment().get("weapon", {}).get("id", "")) == "knight_longsword" and int(gs.active_equipment().get("weapon", {}).get("enhance", 0)) == 1, "Reloaded character keeps knight_longsword +1 in the weapon slot")
	check(int(gs.active_character().get("max_hp", 0)) == 260 and int(gs.active_character().get("max_mana", 0)) == 80, "Reloaded character recomputes max HP/MP with equipment bonuses (260/80)")

	# --- 옛 세이브 마이그레이션: hat/top/glove/shoes/cape/ring1/ring2 → 새 9칸 ---
	var legacy_save: Dictionary = {"version": 1, "slots": [
		{
			"name": "옛모험가", "gender": "male", "hair_style": "short_cut", "hair_color": "black", "class": "warrior",
			"level": 12, "exp": 0, "hp": 100, "max_hp": 200, "mana": 50, "max_mana": 80, "gold": 1000,
			"stats": {"str": 12, "vit": 10, "int": 7, "dex": 8, "mp": 8, "luk": 8},
			"equipment": {
				"weapon": {"uid": 10, "id": "starter_sword", "count": 1},
				"hat": {"uid": 11, "id": "cloth_hat", "count": 1},
				"top": {"uid": 12, "id": "cloth_top", "count": 1},
				"glove": {"uid": 13, "id": "iron_glove", "count": 1},
				"shoes": {"uid": 14, "id": "leather_shoes", "count": 1},
				"cape": {"uid": 15, "id": "traveler_cape", "count": 1},
				"ring1": {"uid": 16, "id": "copper_ring", "count": 1},
				"ring2": {"uid": 17, "id": "copper_ring", "count": 1},
				"belt": {"uid": 18, "id": "leather_belt", "count": 1},
			},
			"inventory": [{"uid": 19, "id": "potion_hp", "count": 2}],
		}, {}, {}
	]}
	gs.reset_session(gs.MODE_GUEST)
	var legacy_json = JSON.parse_string(JSON.stringify(legacy_save))
	check(gs.import_save_data(legacy_json), "Legacy save (hat/top/glove/shoes/cape/ring1/ring2) imports without error")
	var legacy_ch: Dictionary = gs.character_in_slot(0)
	var leq: Dictionary = legacy_ch.get("equipment", {})
	var linv: Array = legacy_ch.get("inventory", [])
	check(str(leq.get("weapon", {}).get("id", "")) == "starter_sword" and str(leq.get("helmet", {}).get("id", "")) == "cloth_hat" and str(leq.get("armor", {}).get("id", "")) == "cloth_top" and str(leq.get("gloves", {}).get("id", "")) == "iron_glove" and str(leq.get("boots", {}).get("id", "")) == "leather_shoes", "Legacy hat/top/glove/shoes migrate to helmet/armor/gloves/boots")
	check(int(leq.get("ring", {}).get("uid", 0)) == 16 and str(leq.get("ring", {}).get("id", "")) == "copper_ring", "Legacy ring1 → ring (uid 16)")
	check(int(leq.get("necklace", {}).get("uid", 0)) == 15 and str(leq.get("necklace", {}).get("id", "")) == "wood_necklace", "Legacy cape/traveler_cape → necklace wood_necklace (uid 15)")
	check(int(leq.get("belt", {}).get("uid", 0)) == 18, "Legacy belt slot stays belt (uid 18)")
	var moved_ring2: bool = false
	var legacy_potion_ok: bool = false
	for item in linv:
		if int(item.get("uid", 0)) == 17 and str(item.get("id", "")) == "copper_ring":
			moved_ring2 = true
		if int(item.get("uid", 0)) == 19 and str(item.get("id", "")) == "potion_hp" and int(item.get("count", 0)) == 2:
			legacy_potion_ok = true
	check(moved_ring2, "Legacy ring2 moves safely into the bag (uid 17)")
	check(legacy_potion_ok, "Legacy inventory items are preserved")
	check(not leq.has("hat") and not leq.has("top") and not leq.has("glove") and not leq.has("shoes") and not leq.has("cape") and not leq.has("ring1") and not leq.has("ring2") and leq.size() == 9, "Legacy slot keys are gone — equipment has exactly the 9 new slots")
	check(int(leq["helmet"].get("req_level", 0)) == 1 and int(leq["helmet"].get("enhance", -1)) == 0 and int(leq["necklace"].get("req_level", 0)) == 1, "Migrated instances receive req_level/enhance metadata")

	# =====================================================================
	# v16 보조무기 제작 전용 · Lv.30/40 사냥터 제작상인 · Lv.48 11~12구역 보스 드랍
	# =====================================================================
	gs.reset_session(gs.MODE_GUEST)
	check(gs.create_character(0, "제작테", "male", "warrior", "short_cut", "black", {"str": 10, "vit": 10, "int": 7, "dex": 8, "mp": 8, "luk": 7}), "v16: crafting test warrior created")
	check(gs.enter_game(0), "v16: crafting test warrior enters game")
	var v16_ch: Dictionary = gs.active_character()
	v16_ch["level"] = 1
	check(v16_ch.get("equipment", {}).get("offhand", "missing") == null, "v16: New character starts with no offhand (STARTER_GEAR has no offhand slot)")
	for cls_starter in ["warrior", "ranger", "mage"]:
		check(not gs.STARTER_GEAR[cls_starter].has("offhand"), "v16: STARTER_GEAR[%s] has no offhand — crafted from Lv.1" % cls_starter)

	# --- 착용 경로(획득처) 규칙 ---
	var v16_slot_problems: Array = []
	var v16_shop_gear: Array = []
	for iid16 in gs.ITEM_INFO.keys():
		var id16: String = str(iid16)
		if not gs.is_equipment_item(id16) or id16 == "sharp_boots":
			continue
		var info16: Dictionary = gs.item_info(id16)
		var slot16: String = str(info16.get("slot", ""))
		var req16: int = gs.item_req_level(id16)
		var acq16: String = gs.item_acquisition(id16)
		if gs.SHOP_ITEM_IDS.has(id16):
			v16_shop_gear.append(id16)
		if slot16 == "offhand":
			if req16 <= 20:
				if acq16 != "craft_town" or gs.item_crafter_tier(id16) != "town":
					v16_slot_problems.append("%s(offhand<=20:%s)" % [id16, acq16])
			elif req16 == 30 or req16 == 40:
				var want_tier: String = "field_30" if req16 == 30 else "field_40"
				if acq16 != "field_craft" or gs.item_crafter_tier(id16) != want_tier or gs.item_region_level(id16) != req16:
					v16_slot_problems.append("%s(offhand %d:%s)" % [id16, req16, acq16])
			elif req16 == 48:
				if acq16 != "boss_drop_region_11_12":
					v16_slot_problems.append("%s(offhand48:%s)" % [id16, acq16])
		elif ["ring", "necklace", "belt"].has(slot16):
			if acq16 != "craft_town":
				v16_slot_problems.append("%s(acc:%s)" % [id16, acq16])
		elif req16 >= 48:
			if acq16 != "boss_drop_region_11_12":
				v16_slot_problems.append("%s(lv48:%s)" % [id16, acq16])
		elif req16 >= 30:
			if acq16 != "field_craft" or gs.item_crafter_tier(id16) != ("field_30" if req16 == 30 else "field_40") or gs.item_region_level(id16) != req16:
				v16_slot_problems.append("%s(field %d:%s/%s)" % [id16, req16, acq16, gs.item_crafter_tier(id16)])
		elif gs.SHOP_ITEM_IDS.has(id16):
			if acq16 != "shop":
				v16_slot_problems.append("%s(shop:%s)" % [id16, acq16])
		elif acq16 != "boss_drop":
			v16_slot_problems.append("%s(boss:%s)" % [id16, acq16])
	check(v16_slot_problems.is_empty(), "v16: Every equipment item's acquisition route matches the rules (offhand<=20 town craft · Lv.30/40 field craft · Lv.48 11-12 boss drop · shop<=Lv.20 5-slot · Lv.5/10 uncommon boss drop) — bad: %s" % str(v16_slot_problems))
	check(v16_shop_gear.size() == 60, "v16: SHOP_ITEM_IDS holds exactly 60 equipment pieces (5 slots × 3 classes × Lv.1/5/10/20) — got %d" % v16_shop_gear.size())
	var v16_shop_bad: Array = []
	for sid16 in gs.SHOP_ITEM_IDS:
		var sid_text: String = str(sid16)
		if gs.is_stackable(sid_text):
			continue
		var s_slot16: String = str(gs.item_info(sid_text).get("slot", ""))
		if s_slot16 == "offhand" or ["ring", "necklace", "belt"].has(s_slot16) or gs.item_req_level(sid_text) > 20 or gs.item_grade(sid_text) != "normal":
			v16_shop_bad.append(sid_text)
	check(v16_shop_bad.is_empty(), "v16: Town Shop sells only normal Lv.1~20 5-slot gear (no offhand · no accessories · no Lv.30/40/48) — bad: %s" % str(v16_shop_bad))
	check(not gs.SHOP_ITEM_IDS.has("warrior_sword_30") and not gs.SHOP_ITEM_IDS.has("warrior_sword_40") and not gs.SHOP_ITEM_IDS.has("warrior_sword_48") and not gs.SHOP_ITEM_IDS.has("warrior_shield_30") and not gs.SHOP_ITEM_IDS.has("warrior_shield_48") and not gs.SHOP_ITEM_IDS.has("oak_shield") and not gs.SHOP_ITEM_IDS.has("leather_quiver") and not gs.SHOP_ITEM_IDS.has("apprentice_orb"), "v16: No offhand and no Lv.30/40/48 item appears in SHOP_ITEM_IDS")
	check(gs.buy_item("warrior_sword_30").get("ok", true) == false and gs.buy_item("warrior_sword_48").get("ok", true) == false and gs.buy_item("oak_shield").get("ok", true) == false, "v16: buy_item rejects Lv.30/Lv.48 gear and offhand (판매하지 않는 상품입니다.)")

	# --- CRAFT_RECIPES 구성 · crafter_tier / region_level 태그 ---
	var v16_town_recipes: Array = gs.craft_recipes_for_tier("town")
	var v16_field30_recipes: Array = gs.craft_recipes_for_tier("field_30")
	var v16_field40_recipes: Array = gs.craft_recipes_for_tier("field_40")
	check(gs.CRAFT_RECIPES.size() == 63 and v16_town_recipes.size() == 27 and v16_field30_recipes.size() == 18 and v16_field40_recipes.size() == 18, "v16: CRAFT_RECIPES = 63 = 27 town + 18 field_30 + 18 field_40 (got %d = %d + %d + %d)" % [gs.CRAFT_RECIPES.size(), v16_town_recipes.size(), v16_field30_recipes.size(), v16_field40_recipes.size()])
	var v16_recipe_bad: Array = []
	for r in gs.CRAFT_RECIPES:
		var rid16: String = str(r.get("id", ""))
		var tier16: String = str(r.get("crafter_tier", ""))
		var res16: String = str(r.get("result", ""))
		var reg16: int = int(r.get("region_level", -1))
		if not ["town", "field_30", "field_40"].has(tier16):
			v16_recipe_bad.append("%s:bad_tier_%s" % [rid16, tier16])
			continue
		if gs.craft_recipe(rid16).get("id", "") != rid16:
			v16_recipe_bad.append("%s:not_found" % rid16)
		var r_req16: int = gs.item_req_level(res16)
		if tier16 == "town":
			if reg16 != 0 or r_req16 > 20:
				v16_recipe_bad.append("%s:town_req_%d_reg_%d" % [rid16, r_req16, reg16])
		elif tier16 == "field_30":
			if reg16 != 30 or r_req16 != 30:
				v16_recipe_bad.append("%s:field30_req_%d_reg_%d" % [rid16, r_req16, reg16])
		else:
			if reg16 != 40 or r_req16 != 40:
				v16_recipe_bad.append("%s:field40_req_%d_reg_%d" % [rid16, r_req16, reg16])
		if r_req16 >= 48:
			v16_recipe_bad.append("%s:lv48_must_not_be_craftable" % rid16)
	check(v16_recipe_bad.is_empty(), "v16: Every recipe carries a valid crafter_tier/region_level tag and no Lv.48 gear is craftable — bad: %s" % str(v16_recipe_bad))

	# 보조(방패·화살통·보주) 전 티어 제작 커버리지 — Lv.1~20 town, Lv.30/40 field, Lv.48 boss drop
	var v16_offhand_cov_bad: Array = []
	var town_off_results: Dictionary = {}
	var f30_off_results: Dictionary = {}
	var f40_off_results: Dictionary = {}
	for r2 in v16_town_recipes:
		if str(r2.get("slot", "")) == "offhand":
			town_off_results[str(r2.get("result", ""))] = str(r2.get("grade", ""))
	for r3 in v16_field30_recipes:
		if str(r3.get("slot", "")) == "offhand":
			f30_off_results[str(r3.get("result", ""))] = true
	for r4 in v16_field40_recipes:
		if str(r4.get("slot", "")) == "offhand":
			f40_off_results[str(r4.get("result", ""))] = true
	var v16_off_total: int = 0
	for iid_off in gs.ITEM_INFO.keys():
		var ioff: String = str(iid_off)
		if not gs.is_equipment_item(ioff) or str(gs.item_info(ioff).get("slot", "")) != "offhand":
			continue
		v16_off_total += 1
		var req_off: int = gs.item_req_level(ioff)
		if req_off <= 20 and not town_off_results.has(ioff):
			v16_offhand_cov_bad.append("%s(Lv.%d no town recipe)" % [ioff, req_off])
		elif req_off == 30 and not f30_off_results.has(ioff):
			v16_offhand_cov_bad.append("%s(Lv.30 no field_30 recipe)" % ioff)
		elif req_off == 40 and not f40_off_results.has(ioff):
			v16_offhand_cov_bad.append("%s(Lv.40 no field_40 recipe)" % ioff)
		elif req_off == 48 and not gs.field_48_drop_ids().has(ioff):
			v16_offhand_cov_bad.append("%s(Lv.48 not in 11-12 boss drops)" % ioff)
	check(v16_off_total == 27 and v16_offhand_cov_bad.is_empty(), "v16: All 27 offhand items (18 normal Lv.1~20 + 6 uncommon Lv.5/10 + 3 Lv.30/40/48... = 27) are covered — Lv.1~20 town · Lv.30/40 field · Lv.48 boss drop — bad: %s" % str(v16_offhand_cov_bad))
	check(town_off_results.get("warrior_offhand_u5", "") == "uncommon" and town_off_results.get("ranger_offhand_u5", "") == "uncommon" and town_off_results.get("mage_offhand_u5", "") == "uncommon" and town_off_results.get("iron_kite_shield", "") == "uncommon" and town_off_results.get("feather_quiver", "") == "uncommon" and town_off_results.get("mana_crystal_orb", "") == "uncommon", "v16: The 6 boss-material uncommon offhands keep grade=uncommon as town crafting recipes")
	var v16_field_cover_bad: Array = []
	var f30_ids: Dictionary = {}
	var f40_ids: Dictionary = {}
	for r5 in v16_field30_recipes:
		f30_ids[str(r5.get("result", ""))] = true
	for r6 in v16_field40_recipes:
		f40_ids[str(r6.get("result", ""))] = true
	for slot_f in ["weapon", "offhand", "helmet", "armor", "gloves", "boots"]:
		for cls_f in ["warrior", "ranger", "mage"]:
			for req_f in [30, 40]:
				var found_f: bool = false
				for iid_f in gs.ITEM_INFO.keys():
					var inf_f: Dictionary = gs.item_info(str(iid_f))
					if gs.is_equipment_item(str(iid_f)) and str(inf_f.get("slot", "")) == slot_f and str(inf_f.get("class", "")) == cls_f and gs.item_req_level(str(iid_f)) == req_f and gs.item_grade(str(iid_f)) == "normal":
						if (req_f == 30 and f30_ids.has(str(iid_f))) or (req_f == 40 and f40_ids.has(str(iid_f))):
							found_f = true
							break
				if not found_f:
					v16_field_cover_bad.append("%s/%s/Lv.%d" % [cls_f, slot_f, req_f])
	check(v16_field_cover_bad.is_empty(), "v16: field_30/field_40 recipes cover all 6 combat slots × 3 classes → 18 + 18 gear pieces — missing: %s" % str(v16_field_cover_bad))

	# --- 마을 제작 vs 사냥터 제작 게이팅 ---
	check(gs.craft_block_reason("craft_30_warrior_sword_30").contains("Lv.30 사냥터 제작상인"), "v16: A field_30 recipe is blocked at the Town Blacksmith with a clear message (%s)" % gs.craft_block_reason("craft_30_warrior_sword_30"))
	check(gs.craft_item("craft_30_warrior_sword_30").get("ok", true) == false and gs.craft_item("craft_40_warrior_boots_40").get("ok", true) == false, "v16: craft_item (default via=town) refuses field recipes")
	check(gs.craft_block_reason("craft_40_warrior_boots_40", "field_30").contains("Lv.40 사냥터 제작상인"), "v16: field_40 recipe is refused by the field_30 crafter (%s)" % gs.craft_block_reason("craft_40_warrior_boots_40", "field_30"))
	check(gs.craft_block_reason("craft_oak_shield", "field_30").contains("마을 대장장이"), "v16: town-only offhand recipe is refused at the field crafter (%s)" % gs.craft_block_reason("craft_oak_shield", "field_30"))
	check(gs.grant_item("slime_gel", 4), "v16: grant slime_gel x4 for the Lv.1 oak_shield recipe")
	var v16_gold_before: int = int(v16_ch.get("gold", 0))
	var v16_craft_off: Dictionary = gs.craft_item("craft_oak_shield", "town")
	check(bool(v16_craft_off.get("ok", false)) and str(v16_craft_off.get("item_id", "")) == "oak_shield", "v16: Lv.1 shield oak_shield crafts at the Town Blacksmith from 4 slime_gel (%s)" % str(v16_craft_off.get("error", "")))
	check(int(v16_ch.get("gold", 0)) == v16_gold_before - 100 and gs.inventory_item_count("slime_gel") == 0, "v16: Crafting oak_shield consumes 4 slime_gel + 100 G (gold %d → %d)" % [v16_gold_before, int(v16_ch.get("gold", 0))])
	var v16_off_uid: int = -1
	for item16 in gs.active_inventory():
		if str(item16.get("id", "")) == "oak_shield":
			v16_off_uid = int(item16.get("uid", -1))
	check(v16_off_uid > 0 and gs.equip_item(v16_off_uid), "v16: The crafted Lv.1 shield equips into the warrior offhand slot")
	check(str(gs.active_equipment().get("offhand", {}).get("id", "")) == "oak_shield", "v16: offhand slot now holds oak_shield (방패)")
	v16_ch["level"] = 40
	v16_ch["gold"] = 200000
	check(gs.grant_item("king_boar_tusk", 10) and gs.grant_item("boar_red_mane", 30) and gs.grant_item("boar_tusk", 30) and gs.grant_item("dark_gel", 20), "v16: grant field crafting materials (king_boar_tusk · boar_red_mane · boar_tusk · dark_gel)")
	var v16_f30_craft: Dictionary = gs.craft_item("craft_30_warrior_shield_30", "field_30")
	check(bool(v16_f30_craft.get("ok", false)) and str(v16_f30_craft.get("item_id", "")) == "warrior_shield_30", "v16: field_30 crafter crafts Lv.30 offhand warrior_shield_30 (%s)" % str(v16_f30_craft.get("error", "")))
	var v16_f40_craft: Dictionary = gs.craft_item("craft_40_warrior_sword_40", "field_40")
	check(bool(v16_f40_craft.get("ok", false)) and str(v16_f40_craft.get("item_id", "")) == "warrior_sword_40", "v16: field_40 crafter crafts Lv.40 weapon warrior_sword_40 (%s)" % str(v16_f40_craft.get("error", "")))
	check(gs.craft_recipe("craft_48_warrior_sword_48").is_empty() and not gs.craft_recipes_for_tier("field_48").size() > 0, "v16: There is no crafting tier for Lv.48 gear")

	# --- Lv.48 장비 = 11~12구역 보스 전용 드랍 ---
	var v16_lv48_ids: Array = []
	for iid48 in gs.ITEM_INFO.keys():
		if gs.is_equipment_item(str(iid48)) and gs.item_req_level(str(iid48)) == 48:
			v16_lv48_ids.append(str(iid48))
	var v16_drop48_ids: Array = gs.field_48_drop_ids()
	v16_lv48_ids.sort()
	v16_drop48_ids.sort()
	check(v16_lv48_ids.size() == 18 and v16_drop48_ids == v16_lv48_ids, "v16: FIELD_48_BOSS_DROPS lists exactly the 18 Lv.48 equipment pieces (%d vs %d)" % [v16_drop48_ids.size(), v16_lv48_ids.size()])
	var r11: Dictionary = gs.field_region("unknown_11")
	var r12: Dictionary = gs.field_region("unknown_12")
	check(r11.get("name", "") == "천공 신전" and r12.get("name", "") == "최종 결전장", "v16: Regions 11 and 12 are 천공 신전 and 최종 결전장")
	var d11: Array = gs.field_region_boss_drops("unknown_11")
	var d12: Array = gs.field_region_boss_drops("unknown_12")
	var d11_ids: Array = []
	var d12_ids: Array = []
	for e11 in d11:
		d11_ids.append(str(e11["id"]))
	for e12 in d12:
		d12_ids.append(str(e12["id"]))
	d11_ids.sort()
	d12_ids.sort()
	check(d11_ids == v16_lv48_ids and d12_ids == v16_lv48_ids, "v16: Regions 11 and 12 boss_drops contain all 18 Lv.48 pieces (11:%d · 12:%d)" % [d11_ids.size(), d12_ids.size()])
	var v16_other_region_drops: Array = []
	for region in gs.FIELD_REGIONS:
		var rid_r: String = str(region.get("id", ""))
		if rid_r != "unknown_11" and rid_r != "unknown_12" and gs.field_region_boss_drops(rid_r).size() > 0:
			v16_other_region_drops.append(rid_r)
	check(v16_other_region_drops.is_empty(), "v16: Lv.48 boss drops exist ONLY in regions 11–12 (bad: %s)" % str(v16_other_region_drops))
	check(str(r11.get("boss_drop_tier", "")) == "field_48" and str(r12.get("boss_drop_tier", "")) == "field_48" and str(r11.get("boss_name", "")) != "" and str(r12.get("boss_name", "")) != "", "v16: Regions 11–12 are tagged boss_drop_tier=field_48 with named bosses (%s · %s)" % [str(r11.get("boss_name", "")), str(r12.get("boss_name", ""))])
	check(gs.item_acquisition("warrior_sword_48") == "boss_drop_region_11_12" and gs.item_acquisition("ranger_quiver_48") == "boss_drop_region_11_12" and gs.item_acquisition_label("warrior_sword_48") == "11~12구역 보스 전용 드랍", "v16: Lv.48 items report acquisition boss_drop_region_11_12 (11~12구역 보스 전용 드랍)")
	check(gs.item_acquisition("steel_sword") == "shop" and gs.item_acquisition("knight_longsword") == "boss_drop" and gs.item_acquisition("oak_shield") == "craft_town" and gs.item_acquisition("copper_ring") == "craft_town" and gs.item_acquisition("warrior_sword_30") == "field_craft" and gs.item_crafter_tier("warrior_sword_30") == "field_30" and gs.item_crafter_tier("warrior_sword_40") == "field_40", "v16: item_acquisition classifies shop · boss_drop · craft_town · field_craft per tier")
	# 사냥터 지역 레벨 · 제작상인 등급 매핑
	check(gs.field_crafter_tier_for_region_level(29) == "" and gs.field_crafter_tier_for_region_level(30) == "field_30" and gs.field_crafter_tier_for_region_level(39) == "field_30" and gs.field_crafter_tier_for_region_level(40) == "field_40" and gs.field_crafter_tier_for_region_level(50) == "field_40", "v16: field_crafter_tier_for_region_level: <30 none · 30~39 field_30 · 40+ field_40")
	check(gs.field_region_crafter_tier("slime") == "" and gs.field_region_crafter_tier("boar") == "" and gs.field_region_crafter_tier("unknown_7") == "field_30" and gs.field_region_crafter_tier("unknown_8") == "field_30" and gs.field_region_crafter_tier("unknown_9") == "field_40" and gs.field_region_crafter_tier("unknown_10") == "field_40" and gs.field_region_crafter_tier("unknown_11") == "field_40" and gs.field_region_crafter_tier("unknown_12") == "field_40", "v16: Regions map crafters: Lv.30~35 설원/황금 성채 → field_30 · Lv.40+ 용의 둥지~최종 결전장 → field_40")
	check(gs.field_region_loot_summary("unknown_7").contains("Lv.30 제작상인") and gs.field_region_loot_summary("unknown_9").contains("Lv.40 제작상인") and gs.field_region_loot_summary("unknown_11").contains("Lv.48 보스 전용 드랍") and gs.field_region_loot_summary("unknown_12").contains("Lv.48 보스 전용 드랍") and gs.field_region_loot_summary("slime") == "", "v16: field_region_loot_summary previews 30제/40제 crafters and 48제 drops before those regions unlock")
	check(gs.field_region_level("unknown_7") == 30 and gs.field_region_level("unknown_9") == 40 and gs.field_region_level("unknown_11") == 48 and gs.field_region_level("unknown_12") == 50, "v16: FIELD_REGIONS carry region_level 30 · 40 · 48 · 50 for the late regions")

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
