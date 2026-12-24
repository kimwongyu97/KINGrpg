extends SceneTree

## KINGrpg 사냥터(슬라임 1~3 · 돼지 4~6 · 멧돼지 7~9) 통합 테스트.
##
## 실행:
##   godot --headless --path . -s tests/test_hunting_ground.gd
##
## 검증 항목:
##  - 마을 사냥터 포탈 → 사냥터 전체 지도(FieldMapModal, 챕터 1~6 × 2구역 = 12개 구역) → 슬라임 서식지 입장
##  - 잠금(준비 중) 구역 11개는 선택 불가 표시 · 탭하면 "준비 중" 안내만
##  - 슬라임 서식지 1·2·3 맵 로드 · 1600×1600 크리스프(프리-3x) 맵 에셋 ×2(3200×3200 월드) · 구역별 충돌/워크 영역
##  - 2x 도트 몬스터 스프라이트(64×64 논리 격자, 128×128 PNG) — 5종 슬라임 서식지/형태 차이
##  - 구역별 몬스터 구성 · 난이도 차등(초록 → 뿔·독 → 날개 + 네임드 왕슬라임)
##  - 몬스터 배회 · 피격 어그로 · 반격 · 리스폰
##  - 터치 타겟팅(빨간 링) · 재터치 공격 · 멀티터치(조이스틱 + 둘째 손가락) · [공격] 자동 타겟팅/자동 접근/취소
##  - 공격 피해 · 크리티컬 · 플로팅 데미지 · 처치 EXP/골드/드랍/도감 · 레벨업(직업 배율 HP/MP 확률 성장: HP 전사·노비스 1.3×·궁수 1.0×·법사 0.7× / MP 전사·노비스 0.7×·궁수 1.0×·법사 1.3× · ±1 25%/50%/25% · 소수점 누적 · 스탯/공격력 불변 + 완전 회복) · 9개 구역 4배 스폰(28/32/25) 균등 배치
##  - 자동사냥 토글 · 조이스틱 수동 개입 시 일시정지/재개 · HP 25% 이하 자동 중지
##  - HUD(EXP 바 · 구역명 · ☰ 메뉴 통합 모달 · 몬스터 도감 탭 · 사냥터 안내 탭)
##  - 시안 필드 포탈로 서식지 1→2→3→2→1 이동 · 도착 포탈 앞 스폰 · 상태 유지 · 마을 귀환(포탈/기절)

const VIEWPORT_SIZE := Vector2i(720, 1280)
const HUNT_SCALE := 3200.0 / 533.0
const ENEMY_RING := Color(1.0, 0.3, 0.3, 1.0)
const PORTAL_RING := Color(0.32, 0.9, 1.0, 1.0)
const SLIME_SPRITES := {
	"slime_green": "monster_slime_green",
	"slime_horn": "monster_slime_horn",
	"slime_poison": "monster_slime_poison",
	"slime_wing": "monster_slime_wing",
	"slime_king": "monster_slime_king",
}
const PIG_SPRITES := {
	"pig_pink": "monster_pig_pink",
	"pig_spotted": "monster_pig_spotted",
	"pig_armor": "monster_pig_armor",
	"pig_king": "monster_pig_king",
}
const BOAR_SPRITES := {
	"boar_basic": "monster_boar",
	"boar_tusk": "monster_boar_tusk",
	"boar_armor": "monster_boar_armor",
	"boar_king": "monster_boar_king",
}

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


func _hit_label(control: Control) -> String:
	var hit: Control = _hit_test(control.get_tree().root, control.get_global_rect().get_center())
	if hit == null:
		return "<none>"
	return str(hit.get_path())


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
func _drag_scroll_up(scroll: ScrollContainer, fingers: int = 10, step: float = 22.0) -> void:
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


func _check_tappable(control: Control, name: String) -> void:
	if control == null:
		check(false, "%s exists" % name)
		return
	var rect: Rect2 = control.get_global_rect()
	check(control.is_visible_in_tree(), "%s is visible" % name)
	check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s has non-zero rect %s" % [name, str(rect)])
	check(_hit_test(root, rect.get_center()) == control, "%s receives the touch at its center (hit=%s)" % [name, _hit_label(control)])
	check(rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= VIEWPORT_SIZE.x + 0.5 and rect.end.y <= VIEWPORT_SIZE.y + 0.5, "%s fits inside the 720x1280 viewport (%s)" % [name, str(rect)])



func _realtime_broadcast_frames(outbox: Array, event_name: String) -> Array:
	var frames: Array = []
	for f in outbox:
		if typeof(f) != TYPE_DICTIONARY:
			continue
		if str(f.get("event", "")) != "broadcast":
			continue
		var payload: Dictionary = f.get("payload", {})
		if str(payload.get("event", "")) == event_name and str(payload.get("type", "")) == "broadcast":
			frames.append(f)
	return frames


func _actor_screen_pos(actor: Node) -> Vector2:
	var hit_offset: Vector2 = actor.hit_center() - actor.global_position
	return actor.get_global_transform_with_canvas() * hit_offset


func _L(x: float, y: float) -> Vector2:
	return (Vector2(x, y) * HUNT_SCALE).round()


func _place_player(hunting: Node, pos: Vector2) -> void:
	hunting.player_actor().position = pos.round()
	hunting.player_actor().set_walking(false)
	hunting._update_camera()


func _place_player_near(hunting: Node, actor: Node) -> void:
	var player = hunting.player_actor()
	var offsets := [Vector2(0.0, 96.0), Vector2(0.0, -96.0), Vector2(-96.0, 0.0), Vector2(96.0, 0.0), Vector2(0.0, 0.0)]
	var chosen: Vector2 = actor.position
	for offset in offsets:
		var spot: Vector2 = (actor.position + offset).round()
		if hunting.is_walkable(spot):
			chosen = spot
			break
	player.position = chosen
	hunting._update_camera()


## 지정한 몬스터(keep)를 제외한 몬스터를 남쪽에서 먼 워커블 자리로 옮겨 자동 타겟팅을 결정적으로 만든다.
func _freeze_monsters(hunting: Node, keep: Array = []) -> void:
	var spots_logical: Array = [Vector2(400, 160), Vector2(140, 250), Vector2(400, 260), Vector2(330, 395), Vector2(200, 100), Vector2(340, 104), Vector2(400, 300)]
	var idx: int = 0
	for m in hunting.monster_actors():
		var mob = m
		if keep.has(mob):
			continue
		mob.monster_move_dir = Vector2.ZERO
		mob.monster_move_timer = 999.0
		mob.monster_aggro = 0.0
		mob.monster_knock = Vector2.ZERO
		if mob.monster_state == "alive":
			mob.position = ((spots_logical[idx % spots_logical.size()] as Vector2) * HUNT_SCALE).round()
			mob.position = hunting._find_nearest_walkable(mob.position)
			mob.monster_move_dir = Vector2.ZERO
			mob.monster_move_timer = 999.0
		idx += 1


func _step(hunting: Node, delta: float, times: int = 1) -> void:
	for i in range(times):
		hunting._process(delta)
		var fx = hunting.fx_layer()
		if fx != null:
			fx._process(delta)


func _inventory_count(gs: Node, item_id: String) -> int:
	var total: int = 0
	for item in gs.active_inventory():
		if str(item.get("id", "")) == item_id:
			total += int(item.get("count", 0))
	return total


func _state_snapshot(gs: Node) -> Dictionary:
	var ch: Dictionary = gs.active_character()
	var inv_total: int = 0
	for item in ch.get("inventory", []):
		inv_total += int(item.get("count", 0))
	return {
		"level": int(ch.get("level", 1)),
		"exp": int(ch.get("exp", 0)),
		"gold": int(ch.get("gold", 0)),
		"hp": int(ch.get("hp", 0)),
		"max_hp": int(ch.get("max_hp", 0)),
		"inventory_total": inv_total,
		"inventory_size": (ch.get("inventory", []) as Array).size(),
		"codex_total": _codex_total(gs),
	}


func _codex_total(gs: Node) -> int:
	var total: int = 0
	for key in gs.codex_data():
		total += int(gs.codex_data()[key])
	return total


func _total_exp(gs: Node, ch: Dictionary) -> int:
	var total: int = int(ch.get("exp", 0))
	var level: int = int(ch.get("level", 1))
	for lv in range(1, level):
		total += int(gs.exp_to_next_level(lv))
	return total


func _kills_to_level(need: int, mob_exp: int) -> int:
	return int(ceil(float(need) / float(mob_exp)))


## 기본 스탯(주 스탯 7) + 견습생 무기 + 직업별 공격력 계수로 몬스터 1마리를 잡는 공격 횟수.
## 레벨은 공격력에 영향을 주지 않으므로(레벨업은 최대 HP/MP만 상승) 레벨 항이 없다.
func _hits_to_kill(hunting: Node, species_id: String, class_id: String) -> int:
	var species: Dictionary = hunting.SPECIES[species_id]
	var weapon_bonus: int = 3 if class_id == "ranger" else 4
	var base_power: float = 7.0 * 1.6 + float(weapon_bonus)
	var power: float = base_power * hunting.class_damage_scale(class_id)
	var dmg: int = maxi(1, int(round(power - float(species.get("def", 0)))))
	return int(ceil(float(int(species["max_hp"])) / float(dmg)))


## PK 공격 1회가 낼 기대 피해 — _attack_rival 과 같은 순서(크리티컬 roll → ±15% raw)로 _rival_rng 를 재현한다.
func _expected_pk_damage(gs: Node, hunting: Node, rival: Node, seed_value: int) -> Dictionary:
	var character: Dictionary = gs.active_character()
	var class_id: String = str(character.get("class", "warrior"))
	var power: float = gs.character_attack_power(character) * hunting.class_damage_scale(class_id)
	var stats: Dictionary = character.get("stats", {})
	var luk: int = int(stats.get("luk", 7))
	var crit_chance: float = clampf(0.05 + float(luk) * 0.004, 0.0, 0.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var is_crit: bool = rng.randf() < crit_chance
	var raw: float = power * rng.randf_range(0.85, 1.15)
	if is_crit:
		raw *= 2.0
	return {"damage": gs.calculate_pk_damage(raw, rival.rival_defense, class_id), "raw": raw, "crit": is_crit}


## 실제 접속자(프레즌스) 라이벌 페이로드 — 테스트 주입용.
func _remote_rival_payload(account_id: String, nickname: String, class_id: String, gender: String, hair_style: String, hair_color: String, level: int, pk_status: String, pos: Vector2) -> Dictionary:
	return {
		"account_id": account_id, "name": nickname, "class": class_id, "gender": gender,
		"hair_style": hair_style, "hair_color": hair_color, "level": level, "pk_status": pk_status,
		"x": pos.x, "y": pos.y,
	}


## 원격 라이벌을 지정 위치로 순간이동(테스트 결정성) — 프레즌스 목표 좌표도 함께 바꾼다.
func _place_remote_rival(hunting: Node, account_id: String, pos: Vector2) -> Node:
	var actual: Vector2 = hunting._find_nearest_walkable(pos.round())
	var data: Dictionary = hunting._online_player_data.get(account_id, {})
	if not data.is_empty():
		data["x"] = actual.x
		data["y"] = actual.y
		data["target_pos"] = actual
		hunting._online_player_data[account_id] = data
	var rival: Node = hunting._find_rival_by_account(account_id)
	if rival != null:
		rival.position = actual
		rival.rival_home = actual
		rival.rival_knock = Vector2.ZERO
		rival.rival_move_dir = Vector2.ZERO
		rival.rival_move_timer = 999.0
		rival.set_walking(false)
	return rival


func _alpha_mask_64(sprite_path: String) -> Dictionary:
	var tex = load(sprite_path)
	if tex == null:
		return {}
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var mask: Array = []
	for y in range(0, 128, 2):
		for x in range(0, 128, 2):
			mask.append(img.get_pixel(x, y).a > 0.0)
	return {"mask": mask, "image": img}


func _tap_actor_once(hunting: Node, actor: Node) -> void:
	_place_player_near(hunting, actor)
	await _wait(3)
	await _tap(_actor_screen_pos(actor))


## 2x 도트 128×128 몬스터 세트 검증 — 2×2 블록 균일 · 이진 알파 · 실루엣 차이 ≥0.2.
func _check_sprite_set(sprites: Dictionary, label: String) -> Dictionary:
	var masks: Dictionary = {}
	for type_id in sprites:
		var sprite_name: String = str(sprites[type_id])
		var path: String = "res://assets/sprites/monsters/%s.png" % sprite_name
		check(ResourceLoader.exists(path), "%s sprite exists: %s" % [label, sprite_name])
		var tex = load(path)
		check(tex is Texture2D and tex.get_size() == Vector2(128.0, 128.0), "%s is a 128x128 2x-dot texture" % sprite_name)
		var data: Dictionary = _alpha_mask_64(path)
		var img: Image = data["image"]
		var uniform_2x2: bool = true
		var binary_alpha: bool = true
		var opaque_count: int = 0
		for y in range(0, 128, 2):
			for x in range(0, 128, 2):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0:
					opaque_count += 1
				if c.a != 0.0 and c.a != 1.0:
					binary_alpha = false
				if c != img.get_pixel(x + 1, y) or c != img.get_pixel(x, y + 1) or c != img.get_pixel(x + 1, y + 1):
					uniform_2x2 = false
		check(uniform_2x2, "%s uses exact 2x2 dot blocks (64x64 logical grid)" % sprite_name)
		check(binary_alpha, "%s has binary alpha only" % sprite_name)
		check(opaque_count > 600 and opaque_count < 3800, "%s silhouette has a sensible pixel count (%d)" % [sprite_name, opaque_count])
		masks[type_id] = data["mask"]
	var ids: Array = []
	for type_id in sprites:
		ids.append(type_id)
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			var a: Array = masks[ids[i]]
			var b: Array = masks[ids[j]]
			var diff: int = 0
			var union: int = 0
			for k in range(a.size()):
				if a[k] or b[k]:
					union += 1
				if a[k] != b[k]:
					diff += 1
			var ratio: float = float(diff) / float(maxi(union, 1))
			check(ratio >= 0.2, "%s: %s vs %s silhouettes differ clearly (xor/union=%.2f)" % [label, ids[i], ids[j], ratio])
	return masks


## 3x 레트로 도트(533 → 3배 NEAREST)가 아닌 고해상도(프리-3x) 배경인지 —
## 가로 스캔라인에서 길이 ≤2px 인 색상 런의 비율. 3배 도트 맵은 모든 런이 ≥3px 라 0.0,
## 네이티브 1600 렌더는 0.5 내외가 나온다.
func _crisp_detail_ratio(tex: Texture2D) -> float:
	if tex == null:
		return 0.0
	var img: Image = tex.get_image()
	if img == null:
		return 0.0
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var short_runs: int = 0
	var total_runs: int = 0
	for y in range(0, 1596, 32):
		var run: int = 1
		var prev: Color = img.get_pixel(0, y)
		for x in range(1, 1600):
			var c: Color = img.get_pixel(x, y)
			if c == prev:
				run += 1
			else:
				total_runs += 1
				if run <= 2:
					short_runs += 1
				run = 1
				prev = c
		total_runs += 1
		if run <= 2:
			short_runs += 1
	return float(short_runs) / float(maxi(total_runs, 1))


## 필드 포탈을 터치해 이동하고 새 HuntingGround 를 돌려준다.
func _take_portal(hunting: Node, portal_id: String) -> Node:
	var portal: Node = hunting.monster_portal(portal_id)
	check(portal != null, "Portal %s exists for travel" % portal_id)
	if portal == null:
		return null
	hunting.clear_target()
	# 아래쪽 포탈은 남쪽에 서야 화면상 탭 지점이 조이스틱 영역(왼쪽 아래)과 겹치지 않는다.
	var south_spot: Vector2 = (portal.position + Vector2(0.0, 70.0)).round()
	if hunting.is_walkable(south_spot):
		hunting.player_actor().position = south_spot
		hunting.player_actor().set_walking(false)
		hunting._update_camera()
	else:
		_place_player_near(hunting, portal)
	await _wait(3)
	var tp: Vector2 = _actor_screen_pos(portal)
	if tp.x < 360.0 and tp.y >= 640.0 and tp.y <= 1100.0:
		# 왼쪽 아래 포탈은 조이스틱 영역 아래에 있다 — 조이스틱을 잡은 채 둘째 손가락으로 탭한다.
		var hold: Vector2 = Vector2(150.0, 920.0)
		_touch_down(0, hold)
		await _wait(2)
		_touch_down(1, tp)
		await _wait(2)
		_touch_up(1, tp)
		await _wait(2)
		_touch_up(0, hold)
		await _wait(2)
	else:
		await _tap(tp)
	await _wait_seconds(0.5)
	await _wait(4)
	var scene: Node = current_scene
	if scene != null and scene.name == "HuntingGround":
		scene.set_process(false)
	return scene


## 마을 사냥터 포탈을 열어 지정한 필드 구역 카드를 선택한다.
func _enter_region_from_town(town_node: Node, region_id: String) -> Node:
	var portal: Node = null
	for npc in town_node.npc_actors():
		if npc.npc_kind == "portal":
			portal = npc
	if portal == null:
		return null
	_place_player_near(town_node, portal)
	await _wait(3)
	await _tap(_actor_screen_pos(portal))
	await _wait(2)
	if not (_find(town_node, "FieldMapModal") as Control).visible:
		await _tap(_actor_screen_pos(portal))
		await _wait(2)
	var card: Button = _find(town_node, "FieldRegionButton_" + region_id) as Button
	if card == null:
		return null
	await _tap_control(card)
	await _wait_seconds(0.5)
	await _wait(4)
	var scene: Node = current_scene
	if scene != null and scene.name == "HuntingGround":
		scene.set_process(false)
	return scene


## 지정 구역의 새 HuntingGround 씬을 바로 연다(멀티터치 · 직업별 공격 테스트용).
func _open_hunting_fresh(gs: Node, zone: int) -> Node:
	gs.hunting_zone = zone
	gs.hunting_prev_zone = 0
	change_scene_to_file("res://scenes/HuntingGround.tscn")
	await _wait(5)
	var scene: Node = current_scene
	if scene != null:
		scene.set_process(false)
	return scene


## v17 스킬 테스트용 — 새 게임 세션에서 지정 직업 캐릭터로 사냥터까지 연다.
func _v17_start(gs: Node, class_id: String, zone: int = 1) -> Node:
	gs.reset_session(gs.MODE_GUEST)
	var stats := {"str": 12, "vit": 12, "int": 12, "dex": 7, "mp": 12, "luk": 7}
	gs.create_character(0, "원규", "male", class_id, "short_cut", "brown", stats)
	gs.enter_game(0)
	return await _open_hunting_fresh(gs, zone)


func _v17_item_uid(gs: Node, item_id: String) -> int:
	for item in gs.active_inventory():
		if str(item.get("id", "")) == item_id:
			return int(item.get("uid", -1))
	return -1


## v18 스킬 테스트 헬퍼 — 레벨을 조건에 맞춘 뒤 스킬북을 지급·사용해 스킬을 배운다.
func _v18_learn(gs: Node, skill_id: String, tier: int = 1) -> Dictionary:
	var ch: Dictionary = gs.active_character()
	var req: int = gs.skill_required_level(skill_id, tier)
	if req > int(ch.get("level", 1)):
		ch["level"] = req
	var book: String = "skillbook_%s_t%d" % [skill_id, tier]
	if gs.inventory_item_count(book) <= 0:
		gs.grant_item(book, 1)
	var uid: int = _v17_item_uid(gs, book)
	return gs.use_item(uid)


func _v18_slot_of(gs: Node, skill_id: String) -> int:
	for i in range(gs.SKILL_SLOT_COUNT):
		if str(gs.character_slot_skill(i).get("id", "")) == skill_id:
			return i
	return -1


## 몬스터들을 지정 위치에 고정(HP 2000 · 배회/어그로/상태이상 초기화).
func _v18_place(mobs: Array, positions: Array) -> void:
	for i in range(mobs.size()):
		var mob = mobs[i]
		mob.position = positions[i]
		mob.monster_max_hp = 2000
		mob.monster_hp = 2000
		mob.monster_aggro = 0.0
		mob.monster_knock = Vector2.ZERO
		mob.monster_move_dir = Vector2.ZERO
		mob.monster_move_timer = 999.0
		mob.monster_attack_cd = 0.0
		mob.monster_stun_time = 0.0
		mob.monster_root_time = 0.0
		mob.monster_slow_time = 0.0
		mob.monster_slow_pct = 0.0
		mob.monster_poison_time = 0.0
		mob.monster_poison_dps = 0.0
		mob.monster_poison_tick = 0.0


## 연속 사격 확률 판정을 결정적으로 만들 시드 — 첫 randf() 가 chance 미만인/이상인 시드를 찾는다.
func _v18_seed_for(chance: float, want_below: bool) -> int:
	for sd in range(1, 500):
		var r := RandomNumberGenerator.new()
		r.seed = sd
		if (r.randf() < chance) == want_below:
			return sd
	return 1



func _run() -> void:
	await _wait(2)
	root.size = VIEWPORT_SIZE
	await _wait(2)
	check(root.get_visible_rect().size == Vector2(VIEWPORT_SIZE), "Viewport is 720x1280 (got %s)" % str(root.get_visible_rect().size))

	var gs: Node = root.get_node("GameSession")
	gs.reset_session(gs.MODE_GUEST)
	var starter_stats := {"str": 12, "vit": 12, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	check(gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", starter_stats), "GameSession character created in slot 0")
	check(gs.enter_game(0), "GameSession.enter_game(0)")
	var ch: Dictionary = gs.active_character()
	check(int(ch.get("exp", -1)) == 0 and typeof(ch.get("codex", null)) == TYPE_DICTIONARY, "Character starts with exp 0 and codex {}")
	check(gs.exp_to_next_level(1) == 120 and gs.exp_to_next_level(2) == 200 and gs.exp_to_next_level(27) == 75000, "TWOM 2× EXP curve anchors: Lv.1→120, Lv.2→200, Lv.27→75,000")
	var exp_curve_monotonic: bool = true
	var exp_curve_prev: int = 0
	for lv in range(1, gs.MAX_LEVEL):
		var exp_need: int = gs.exp_to_next_level(lv)
		if exp_need <= exp_curve_prev:
			exp_curve_monotonic = false
		exp_curve_prev = exp_need
	check(exp_curve_monotonic, "TWOM 2× EXP curve is strictly increasing across Lv.1→49 (Lv.49 %d)" % gs.exp_to_next_level(49))
	check(gs.exp_to_next_level(28) == 82500 and gs.exp_to_next_level(30) == int(round(75000.0 * 1.1 * 1.1 * 1.1)), "Beyond Lv.27 the EXP curve keeps rising ×1.1 per level (Lv.28→82,500, Lv.30 %d)" % gs.exp_to_next_level(30))
	check(is_equal_approx(gs.character_attack_power(gs.active_character()), 12.0 * 1.6 + 4.0), "Warrior attack power = STR*1.6 + weapon 4 — no level term (%.1f)" % gs.character_attack_power(gs.active_character()))
	var atk_probe: Dictionary = gs.active_character()
	var atk_lv1: float = gs.character_attack_power(atk_probe)
	atk_probe["level"] = 30
	var atk_lv30: float = gs.character_attack_power(atk_probe)
	atk_probe["level"] = 1
	check(is_equal_approx(atk_lv1, atk_lv30), "Attack power does not grow with level: Lv.1 and Lv.30 both %.1f" % atk_lv30)
	check(is_equal_approx(gs.character_defense(gs.active_character()), 3.0), "Starter defense = top 2 + shoes 1 = 3 (%.1f)" % gs.character_defense(gs.active_character()))
	check(gs.is_field_region_open("slime") and gs.is_field_region_open("pig") and gs.is_field_region_open("boar") and not gs.is_field_region_open("skeleton"), "Field region table: slime · pig · boar open, skeleton locked")

	# =====================================================================
	# 1) 사냥터 지도 데이터 — 챕터 1~6 × 2구역 = 12개 구역
	# =====================================================================
	check(gs.FIELD_REGIONS.size() == 12, "Field map has 12 regions (got %d)" % gs.FIELD_REGIONS.size())
	check(gs.FIELD_CHAPTER_COUNT == 6, "Field map has 6 chapters")
	for chapter_number in range(1, 7):
		var chapter_regions: Array = gs.field_regions_in_chapter(chapter_number)
		check(chapter_regions.size() == 2, "Chapter %d has 2 regions (got %d)" % [chapter_number, chapter_regions.size()])
	var region_names: Array = []
	var open_count: int = 0
	for region in gs.FIELD_REGIONS:
		region_names.append(str(region["name"]))
		if str(region["status"]) == "open":
			open_count += 1
	check(region_names.has("슬라임 서식지") and region_names.has("돼지 서식지") and region_names.has("멧돼지 서식지") and region_names.has("해골 서식지") and region_names.has("도마뱀 서식지"), "Regions include 슬라임 · 돼지 · 멧돼지 · 해골 · 도마뱀 서식지")
	check(open_count == 3, "Slime · pig · boar are open; the other 9 are locked (open=%d)" % open_count)
	var region_order: Array = []
	for region in gs.FIELD_REGIONS:
		region_order.append(str(region["id"]))
	check(region_order == ["slime", "pig", "boar", "skeleton", "lizard", "unknown_6", "unknown_7", "unknown_8", "unknown_9", "unknown_10", "unknown_11", "unknown_12"], "Field region order is slime → pig → boar → skeleton → lizard → unknown (%s)" % str(region_order))
	check(gs.field_region("slime")["chapter"] == 1 and gs.field_region("pig")["chapter"] == 1 and gs.field_region("boar")["chapter"] == 2 and gs.field_region("skeleton")["chapter"] == 2 and gs.field_region("lizard")["chapter"] == 3, "Chapter grouping: ch1 slime/pig, ch2 boar/skeleton, ch3 lizard/???")
	check(gs.field_region("slime")["level_range"] == "Lv.1~5" and gs.field_region("pig")["level_range"] == "Lv.5~10" and gs.field_region("boar")["level_range"] == "Lv.10~15" and gs.field_region("skeleton")["level_range"] == "Lv.15~20" and gs.field_region("lizard")["level_range"] == "Lv.20~25", "Level ranges shift in 5-level steps across open/next regions")
	check(gs.field_region("pig")["zone"] == 4 and gs.field_region("boar")["zone"] == 7, "Pig starts at zone 4 · boar at zone 7")
	check((gs.field_region("slime")["maps"] as Array).size() == 3 and (gs.field_region("pig")["maps"] as Array).size() == 3 and (gs.field_region("boar")["maps"] as Array).size() == 3, "Slime · pig · boar each list 3 sub-maps (1·2·3)")
	check((gs.field_region("pig")["maps"] as Array) == ["돼지 서식지 1", "돼지 서식지 2", "돼지 서식지 3"] and (gs.field_region("boar")["maps"] as Array) == ["멧돼지 서식지 1", "멧돼지 서식지 2", "멧돼지 서식지 3"], "Sub-map names are 돼지/멧돼지 서식지 1·2·3")

	# =====================================================================
	# 2) 몬스터 스프라이트 — 2x 도트 128×128 (64×64 논리 격자) · 5종 실루엣 차이
	# =====================================================================
	var masks: Dictionary = {}
	for type_id in SLIME_SPRITES:
		var sprite_name: String = str(SLIME_SPRITES[type_id])
		var path: String = "res://assets/sprites/monsters/%s.png" % sprite_name
		check(ResourceLoader.exists(path), "Monster sprite exists: %s" % sprite_name)
		var tex = load(path)
		check(tex is Texture2D and tex.get_size() == Vector2(128.0, 128.0), "%s is a 128x128 texture" % sprite_name)
		var data: Dictionary = _alpha_mask_64(path)
		var img: Image = data["image"]
		var uniform_2x2: bool = true
		var binary_alpha: bool = true
		var opaque_count: int = 0
		for y in range(0, 128, 2):
			for x in range(0, 128, 2):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0:
					opaque_count += 1
				if c.a != 0.0 and c.a != 1.0:
					binary_alpha = false
				if c != img.get_pixel(x + 1, y) or c != img.get_pixel(x, y + 1) or c != img.get_pixel(x + 1, y + 1):
					uniform_2x2 = false
		check(uniform_2x2, "%s uses exact 2x2 dot blocks (64x64 logical grid)" % sprite_name)
		check(binary_alpha, "%s has binary alpha only" % sprite_name)
		check(opaque_count > 600 and opaque_count < 3800, "%s silhouette has a sensible pixel count (%d)" % [sprite_name, opaque_count])
		masks[type_id] = data["mask"]
	# 형태가 서로 확실히 달라야 한다 — 단순 리컬러 불가: 실루엣(알파 마스크) 차이 비율 검사
	var pairs: Array = [["slime_green", "slime_horn"], ["slime_green", "slime_poison"], ["slime_green", "slime_wing"], ["slime_green", "slime_king"],
		["slime_horn", "slime_poison"], ["slime_horn", "slime_wing"], ["slime_horn", "slime_king"], ["slime_wing", "slime_king"]]
	for pair in pairs:
		var a: Array = masks[pair[0]]
		var b: Array = masks[pair[1]]
		var diff: int = 0
		var union: int = 0
		for i in range(a.size()):
			if a[i] or b[i]:
				union += 1
			if a[i] != b[i]:
				diff += 1
		var ratio: float = float(diff) / float(maxi(union, 1))
		check(ratio >= 0.2, "%s vs %s silhouettes differ clearly (xor/union=%.2f)" % [pair[0], pair[1], ratio])
	# 미래 구역용 박쥐 에셋도 남아 있다 (멧돼지는 새 진화 계보로 업그레이드)
	check(ResourceLoader.exists("res://assets/sprites/monsters/monster_bat.png") and ResourceLoader.exists("res://assets/sprites/monsters/monster_boar.png"), "Bat and upgraded base boar assets exist")
	# 돼지 · 멧돼지 진화 계보 — 4종씩 2x 도트, 실루엣 차이 ≥0.2
	_check_sprite_set(PIG_SPRITES, "pig")
	_check_sprite_set(BOAR_SPRITES, "boar")
	# 새 재료 아이콘 8종
	for item_id in ["pig_fur", "pig_spotted_hide", "pig_mud_plate", "golden_piggy", "boar_bristle", "boar_tusk", "boar_red_mane", "king_boar_tusk"]:
		check(gs.ITEM_INFO.has(item_id), "New drop item registered: %s" % item_id)
		check(ItemIcon.has_icon(item_id) and ItemIcon.texture_for(item_id, 32) != null, "%s has a 16x16 pixel icon" % item_id)

	# 맵 에셋 9종 — 슬라임 3 + 돼지 3 + 멧돼지 3, 모두 1600×1600 고해상도(프리-3x) 배경
	var all_map_names: Array = ["hunting_field_1", "hunting_field_2", "hunting_field_3", "hunting_pig_1", "hunting_pig_2", "hunting_pig_3", "hunting_boar_1", "hunting_boar_2", "hunting_boar_3"]
	for map_name in all_map_names:
		var map_path: String = "res://assets/maps/%s.png" % str(map_name)
		check(ResourceLoader.exists(map_path), "%s.png exists" % str(map_name))
		var map_tex = load(map_path)
		check(map_tex is Texture2D and map_tex.get_size() == Vector2(1600.0, 1600.0), "%s.png is a 1600x1600 hunting background" % str(map_name))
		var crisp_ratio: float = _crisp_detail_ratio(map_tex)
		check(crisp_ratio >= 0.25, "%s.png is crisp pre-3x detail — not chunky 3x NEAREST blocks (short-run ratio %.2f)" % [str(map_name), crisp_ratio])

	# =====================================================================
	# 3) 마을 사냥터 포탈 → 사냥터 전체 지도(FieldMapModal) → 슬라임 서식지 입장
	# =====================================================================
	var town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await _wait(4)
	var npc_portal: Node = null
	for npc in town.npc_actors():
		if npc.npc_kind == "portal":
			npc_portal = npc
	check(npc_portal != null, "Town 사냥터 포탈 NPC found")
	_place_player_near(town, npc_portal)
	await _wait(3)
	await _tap(_actor_screen_pos(npc_portal))
	check(town.active_overlay() == null, "First tap on the town portal selects it without opening anything yet")
	await _tap(_actor_screen_pos(npc_portal))
	await _wait(2)
	var field_map: Control = _find(town, "FieldMapModal")
	check(field_map != null and field_map.visible, "Interacting with the town portal opens the 사냥터 지도 (FieldMapModal)")
	check(not (_find(town, "NpcDialog") as Control).visible, "Old portal notice dialog is not shown")
	var region_cards: int = 0
	for child in field_map.find_children("FieldRegionButton_*", "Button", true, false):
		region_cards += 1
	check(region_cards == 12, "Field map shows 12 region cards (got %d)" % region_cards)
	for chapter_number in range(1, 7):
		check(_find(town, "FieldChapterLabel_%d" % chapter_number) != null, "Field map shows 챕터 %d banner" % chapter_number)
	var slime_card: Button = _find(town, "FieldRegionButton_slime") as Button
	var pig_card: Button = _find(town, "FieldRegionButton_pig") as Button
	var boar_card: Button = _find(town, "FieldRegionButton_boar") as Button
	check(slime_card != null and not bool(slime_card.get_meta("locked", true)), "슬라임 서식지 card is selectable")
	check(pig_card != null and not bool(pig_card.get_meta("locked", true)), "돼지 서식지 card is selectable")
	check(boar_card != null and not bool(boar_card.get_meta("locked", true)), "멧돼지 서식지 card is selectable")
	check((_find(town, "RegionName_slime") as Label).text.contains("슬라임 서식지") and (_find(town, "RegionStatus_slime") as Label).text.contains("입장 가능"), "슬라임 서식지 card shows name + 입장 가능")
	check((_find(town, "RegionName_pig") as Label).text.contains("돼지 서식지") and (_find(town, "RegionStatus_pig") as Label).text.contains("입장 가능"), "돼지 서식지 card shows name + 입장 가능")
	check((_find(town, "RegionName_boar") as Label).text.contains("멧돼지 서식지") and (_find(town, "RegionStatus_boar") as Label).text.contains("입장 가능"), "멧돼지 서식지 card shows name + 입장 가능")
	check((_find(town, "RegionName_skeleton") as Label).text.contains("해골 서식지") and (_find(town, "RegionName_lizard") as Label).text.contains("도마뱀 서식지"), "해골 · 도마뱀 서식지 cards present")
	# 지도 카드 순서 — 슬라임 → 돼지 → 멧돼지 → 해골 → 도마뱀 → 잠금
	var card_order: Array = []
	for child in field_map.find_children("FieldRegionButton_*", "Button", true, false):
		card_order.append(str(child.name).replace("FieldRegionButton_", ""))
	check(card_order.slice(0, 5) == ["slime", "pig", "boar", "skeleton", "lizard"], "Field map card order starts slime → pig → boar → skeleton → lizard (%s)" % str(card_order))
	var locked_ids: Array = ["skeleton", "lizard", "unknown_6", "unknown_7", "unknown_8", "unknown_9", "unknown_10", "unknown_11", "unknown_12"]
	var locked_ok: bool = true
	for region_id in locked_ids:
		var card: Button = _find(town, "FieldRegionButton_" + str(region_id)) as Button
		if card == null or not bool(card.get_meta("locked", false)) or not (_find(town, "RegionStatus_" + str(region_id)) as Label).text.contains("준비 중"):
			locked_ok = false
	check(locked_ok, "All 9 locked regions are marked 준비 중 and locked")
	# 잠금 구역 탭 → "준비 중" 안내만, 전환 없음
	await _tap_control(_find(town, "FieldRegionButton_skeleton") as Control)
	await _wait(2)
	check(field_map.visible and current_scene == town, "Tapping a locked region keeps the map open (no transition)")
	check(town.field_map_status_text().contains("준비 중") and town.field_map_status_text().contains("해골 서식지"), "Locked region tap shows 준비 중 notice (%s)" % town.field_map_status_text())
	check(town.chat_history()[town.chat_history().size() - 1].contains("준비 중"), "Locked region tap is logged in chat")
	# 지도 닫기
	await _tap_control(_find(town, "FieldMapCloseButton") as Control)
	await _wait(2)
	check(not field_map.visible, "FieldMapCloseButton closes the 사냥터 지도")
	# 다시 열어 슬라임 서식지 선택 → 서식지 1 입장
	await _tap(_actor_screen_pos(npc_portal))
	await _wait(2)
	if not (_find(town, "FieldMapModal") as Control).visible:
		await _tap(_actor_screen_pos(npc_portal))
		await _wait(2)
	check((_find(town, "FieldMapModal") as Control).visible, "Field map reopens from the town portal")
	await _tap_control(_find(town, "FieldRegionButton_slime") as Control)
	await _wait_seconds(0.5)
	await _wait(4)

	var hunting: Node = current_scene
	check(hunting != null and hunting.name == "HuntingGround", "Selecting 슬라임 서식지 transitions to HuntingGround.tscn (current=%s)" % (str(hunting.name) if hunting != null else "<null>"))
	if hunting == null or hunting.name != "HuntingGround":
		_finish()
		return
	check(gs.hunting_zone == 1 and gs.hunting_prev_zone == 0, "Entering 슬라임 서식지 from the field map starts at 서식지 1 (zone=%d prev=%d)" % [gs.hunting_zone, gs.hunting_prev_zone])
	hunting.set_process(false)  # 테스트에서는 _process 를 직접 호출해 결정적으로 진행

	# =====================================================================
	# 4) 슬라임 서식지 1 — 맵 · 충돌 · 플레이어 · 포탈 · HUD
	# =====================================================================
	check(hunting.zone_id() == 1 and hunting.zone_name() == "슬라임 서식지 1", "Zone 1 is 슬라임 서식지 1")
	var map_sprite: Sprite2D = hunting.get_node_or_null("MapSprite") as Sprite2D
	check(map_sprite != null and map_sprite.texture != null and map_sprite.texture.get_size() == Vector2(1600.0, 1600.0), "Zone 1 map PNG is 1600x1600")
	check(map_sprite != null and map_sprite.scale == Vector2(2.0, 2.0) and map_sprite.texture.get_size() * map_sprite.scale == Vector2(3200.0, 3200.0), "Zone 1 map is scaled 2x NEAREST to a 3200x3200 world (scale %s)" % (str(map_sprite.scale) if map_sprite != null else "<null>"))
	check(map_sprite.texture.resource_path.ends_with("hunting_field_1.png"), "Zone 1 uses hunting_field_1.png (%s)" % map_sprite.texture.resource_path)
	check(map_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "MapSprite uses NEAREST")
	var camera: Camera2D = hunting.get_node_or_null("Camera2D") as Camera2D
	check(camera != null and camera.limit_right == 3200 and camera.limit_bottom == 3200 and camera.enabled, "Camera2D clamped to 3200x3200")
	check(hunting.is_walkable(_L(266, 420)), "South clearing (portal spawn) is walkable")
	check(not hunting.is_walkable(_L(266, 250)), "Pond center is blocked")
	check(not hunting.is_walkable(_L(20, 20)), "Outer forest border is blocked")
	check(not hunting.is_walkable(_L(152, 408)), "Interior tree obstacle is blocked")
	check(not hunting.is_walkable(_L(399, 420)), "Interior rock obstacle is blocked")
	check(hunting.blocked_rects().size() == 4, "Zone 1 has 4 block rects (pond + 3 obstacles)")

	var player = hunting.player_actor()
	check(player != null and player.is_player and player.nameplate_text() == "원규" and player.roleplate_text() == "[워리어]", "Player actor uses the active GameSession character")
	check(player.base_sprite_name() == "base_male_underwear" and player.hair_sprite_name() == "hair_m_shortcut", "Player layers base_male_underwear + hair_m_shortcut")
	check(player.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Player actor uses NEAREST")
	check(hunting.is_walkable(player.position), "Player spawns on a walkable tile (%s)" % str(player.position))
	var portals: Array = hunting.portal_actors()
	check(portals.size() == 2, "Zone 1 has 2 portals (귀환 + 필드)")
	var portal_town = hunting.monster_portal("to_town")
	var portal_2 = hunting.monster_portal("to_zone_2")
	check(portal_town != null and portal_town.is_portal and portal_town.actor_name == "귀환 포탈 → 마을" and portal_town.roleplate_text() == "[귀환 포탈]", "Zone 1 return portal labelled 귀환 포탈 → 마을")
	check(portal_2 != null and portal_2.is_portal and portal_2.actor_name == "포탈 → 슬라임 서식지 2" and portal_2.roleplate_text() == "[필드 포탈]", "Zone 1 field portal labelled 포탈 → 슬라임 서식지 2")
	check(portal_town.default_target_ring_color() == PORTAL_RING and portal_2.default_target_ring_color() == PORTAL_RING, "Hunting portals use the cyan ring color")
	check(player.position.distance_to(portal_town.position) <= 180.0, "Player spawns beside the town-return portal (dist %.0f)" % player.position.distance_to(portal_town.position))

	# HUD
	var player_name_label: Label = _find(hunting, "PlayerNameLabel") as Label
	var class_name_label: Label = _find(hunting, "ClassNameLabel") as Label
	var level_label: Label = _find(hunting, "LevelLabel") as Label
	var hp_bar: ProgressBar = _find(hunting, "HPBar") as ProgressBar
	var hp_label: Label = _find(hunting, "HPLabel") as Label
	var mp_bar: ProgressBar = _find(hunting, "MPBar") as ProgressBar
	var mp_label: Label = _find(hunting, "MPLabel") as Label
	var gold_label: Label = _find(hunting, "GoldLabel") as Label
	var exp_bar: ProgressBar = _find(hunting, "EXPBar") as ProgressBar
	var exp_label: Label = _find(hunting, "EXPLabel") as Label
	var menu_button: Button = _find(hunting, "MenuButton") as Button
	var joystick = _find(hunting, "Joystick")
	var attack_button: Button = _find(hunting, "AttackButton") as Button
	var target_button: Button = _find(hunting, "TargetButton") as Button
	var auto_button: Button = _find(hunting, "AutoHuntButton") as Button
	var stage_label: Label = _find(hunting, "StageLabel") as Label
	var chat_log: RichTextLabel = _find(hunting, "ChatLog") as RichTextLabel
	check(player_name_label.text == "원규" and class_name_label.text == "[워리어]" and level_label.text == "Lv.1", "HUD badge: 원규 [워리어] Lv.1")
	check(int(hp_bar.max_value) == 220 and int(hp_bar.value) == 220 and hp_label.text == "220/220", "HUD HP bar 220/220")
	check(int(mp_bar.max_value) == 75 and int(mp_bar.value) == 75 and mp_label.text == "75/75", "HUD MP bar 75/75")
	check(gold_label.text.contains("5,000"), "HUD gold 5,000 G (%s)" % gold_label.text)
	check(exp_bar != null and int(exp_bar.max_value) == 120 and int(exp_bar.value) == 0 and exp_label.text == "0/120", "HUD EXP bar 0/120")
	check(hunting.exp_bar() == exp_bar and hunting.exp_label() == exp_label, "HuntingGround exposes EXP bar accessors")
	check(stage_label != null and stage_label.text.contains("슬라임 서식지 1") and stage_label.text.contains("이끼 숲 입구"), "Stage label shows 슬라임 서식지 1 — 이끼 숲 입구 (%s)" % (stage_label.text if stage_label != null else "<null>"))
	check(hunting.stage_label() == stage_label, "stage_label() accessor")
	check(chat_log != null and chat_log.text.contains("슬라임 서식지 1"), "Chat log announces 슬라임 서식지 1")
	_check_tappable(menu_button, "MenuButton")
	_check_tappable(attack_button, "AttackButton")
	_check_tappable(target_button, "TargetButton")
	_check_tappable(auto_button, "AutoHuntButton")
	check(attack_button.text.contains("공격") and target_button.text.contains("타겟") and auto_button.text.contains("자동사냥"), "Action pad buttons show 공격 · 타겟 · 자동사냥")
	check(hunting.attack_button() == attack_button and hunting.auto_hunt_button() == auto_button, "HuntingGround exposes action pad accessors")
	check(joystick != null and joystick.mouse_filter == Control.MOUSE_FILTER_STOP, "Virtual joystick exists on the left-bottom")
	check(_find(hunting, "ChatPanel") != null and (_find(hunting, "ChatEdit") as LineEdit).placeholder_text.contains("전투 기록"), "Chat bar becomes a combat log in the hunting ground")

	# =====================================================================
	# 5) 구역 1 몬스터 — 초록 슬라임 28마리 (기존 7마리 × 4배)
	# =====================================================================
	var monsters: Array = hunting.monster_actors()
	check(monsters.size() == 28, "Zone 1 spawns 28 monsters = 4× the old 7 (got %d)" % monsters.size())
	# 모든 9개 구역 스폰 배치 — 일반 몹 4배 · 네임드 1마리 유지 · 균등 분포 검증
	var zone_expected_counts: Dictionary = {1: 28, 2: 32, 3: 25, 4: 28, 5: 32, 6: 25, 7: 28, 8: 32, 9: 25}
	var named_types: Array = ["slime_king", "pig_king", "boar_king"]
	for zid in range(1, 10):
		var zcfg: Dictionary = hunting.zone_config(zid)
		var zspawns: Array = zcfg["spawns"]
		check(zspawns.size() == int(zone_expected_counts[zid]), "Zone %d spawns %d monsters = 4× normal population (got %d)" % [zid, int(zone_expected_counts[zid]), zspawns.size()])
		var named_count: int = 0
		var homes: Array = []
		var homes_walkable: bool = true
		for slot in zspawns:
			var slot_type: String = str(slot["type"])
			var home: Vector2 = slot["home"]
			if named_types.has(slot_type):
				named_count += 1
			homes.append(home)
			var inside_walk: bool = false
			for wv in zcfg["walk"]:
				if home.x >= float(wv[0]) and home.x <= float(wv[0]) + float(wv[2]) and home.y >= float(wv[1]) and home.y <= float(wv[1]) + float(wv[3]):
					inside_walk = true
					break
			if not inside_walk:
				homes_walkable = false
			for bv in zcfg["block"]:
				if home.x >= float(bv[0]) and home.x <= float(bv[0]) + float(bv[2]) and home.y >= float(bv[1]) and home.y <= float(bv[1]) + float(bv[3]):
					homes_walkable = false
		check(homes_walkable, "Zone %d — all %d spawn homes sit on walkable ground (outside blocks)" % [zid, zspawns.size()])
		var expected_named: int = 1 if [3, 6, 9].has(zid) else 0
		check(named_count == expected_named, "Zone %d — named boss count stays %d per habitat" % [zid, expected_named])
		var min_pair: float = 9999.0
		for i in range(homes.size()):
			for j in range(i):
				min_pair = minf(min_pair, (homes[i] as Vector2).distance_to(homes[j] as Vector2))
		check(min_pair >= 15.0, "Zone %d — spawn homes are spread apart, nearest pair %.1f logical ≥ 15 (no stacking)" % [zid, min_pair])
		var quads: Array = [0, 0, 0, 0]
		for home in homes:
			var hv: Vector2 = home
			quads[(0 if hv.x < 266.0 else 1) + (0 if hv.y < 266.0 else 2)] += 1
		check(int(quads[0]) > 0 and int(quads[1]) > 0 and int(quads[2]) > 0 and int(quads[3]) > 0, "Zone %d — spawns spread across all 4 quadrants of the map (%s)" % [zid, str(quads)])
	var all_green: bool = true
	for m in monsters:
		if m.monster_type_id != "slime_green" or m.actor_name != "초록 슬라임" or not m.is_monster or not m.is_enemy or not m.is_targetable():
			all_green = false
		check(m.monster_state == "alive" and m.monster_hp == 96 and m.monster_max_hp == 96, "%s has 96/96 HP" % m.actor_name)
		check(hunting.is_walkable(m.position), "%s spawns on a walkable tile" % m.actor_name)
		check(m.default_target_ring_color() == ENEMY_RING, "Monster target ring is reserved red (1.0, 0.3, 0.3)")
		check(not m.monster_named and is_equal_approx(m.monster_scale, 0.7), "Zone 1 slimes are basic un-named monsters drawn at 0.7x (got %.2f)" % m.monster_scale)
	check(all_green, "Zone 1 spawns only 기본 초록 슬라임")
	check(hunting.SPECIES["slime_green"]["level"] == 1 and hunting.SPECIES["slime_green"]["exp"] == 22 and hunting.SPECIES["slime_green"]["gold"] == 10, "초록 슬라임: Lv.1 · EXP 22 · 10 G")
	check(hunting.SPECIES["slime_horn"]["level"] > hunting.SPECIES["slime_green"]["level"] and hunting.SPECIES["slime_horn"]["max_hp"] > hunting.SPECIES["slime_green"]["max_hp"], "뿔 슬라임 is stronger than 초록 슬라임")
	check(hunting.SPECIES["slime_poison"]["exp"] > hunting.SPECIES["slime_horn"]["exp"], "독 슬라임 gives more EXP than 뿔 슬라임")
	check(hunting.SPECIES["slime_wing"]["level"] > hunting.SPECIES["slime_poison"]["level"] and hunting.SPECIES["slime_wing"]["exp"] > hunting.SPECIES["slime_poison"]["exp"], "날개 슬라임 (진화 2) is stronger than 진화 1")
	check(hunting.SPECIES["slime_king"]["named"] == true and hunting.SPECIES["slime_king"]["exp"] == 270 and hunting.SPECIES["slime_king"]["gold"] == 110 and hunting.SPECIES["slime_king"]["max_hp"] == 440, "네임드 왕슬라임 has the biggest HP/EXP/gold rewards")

	# =====================================================================
	# 5-b) 〈아이모〉 2배속 EXP 페이싱 — 레벨업 처치 수 밴드 · 몬스터 EXP 곡선 · 처치 호흡
	# =====================================================================
	var kills_1_2: int = _kills_to_level(gs.exp_to_next_level(1), 22)
	check(kills_1_2 >= 5 and kills_1_2 <= 6, "Lv.1→2: 5~6 초록 슬라임 (got %d)" % kills_1_2)
	var k_lv2: int = _kills_to_level(gs.exp_to_next_level(2), 22)
	check(k_lv2 >= 8 and k_lv2 <= 15, "Lv.2→3: 8~15 초록 슬라임 (got %d)" % k_lv2)
	var k_lv3: int = _kills_to_level(gs.exp_to_next_level(3), 28)
	check(k_lv3 >= 8 and k_lv3 <= 15, "Lv.3→4: 8~15 뿔 슬라임 (got %d)" % k_lv3)
	var k_lv4: int = _kills_to_level(gs.exp_to_next_level(4), 38)
	check(k_lv4 >= 8 and k_lv4 <= 15, "Lv.4→5: 8~15 독 슬라임 (got %d)" % k_lv4)
	var k_lv5: int = _kills_to_level(gs.exp_to_next_level(5), 60)
	check(k_lv5 >= 15 and k_lv5 <= 25, "Lv.5→6: 15~25 날개 슬라임 (got %d)" % k_lv5)
	var k_lv6: int = _kills_to_level(gs.exp_to_next_level(6), 65)
	check(k_lv6 >= 18 and k_lv6 <= 30, "Lv.6→7: 18~30 분홍 돼지 (got %d)" % k_lv6)
	var k_lv7: int = _kills_to_level(gs.exp_to_next_level(7), 80)
	check(k_lv7 >= 18 and k_lv7 <= 30, "Lv.7→8: 18~30 점박이 돼지 (got %d)" % k_lv7)
	for lv in [8, 9]:
		var k_pig_armor: int = _kills_to_level(gs.exp_to_next_level(lv), 95)
		check(k_pig_armor >= 18 and k_pig_armor <= 32, "Lv.%d→%d: 18~32 흙갑옷 돼지 (got %d)" % [lv, lv + 1, k_pig_armor])
	for lv in [10, 11]:
		var k_boar: int = _kills_to_level(gs.exp_to_next_level(lv), 110)
		check(k_boar >= 24 and k_boar <= 38, "Lv.%d→%d: 24~38 멧돼지 (got %d)" % [lv, lv + 1, k_boar])
	var k_tusk: int = _kills_to_level(gs.exp_to_next_level(12), 135)
	check(k_tusk >= 33 and k_tusk <= 50, "Lv.12→13: 33~50 엄니 멧돼지 (got %d)" % k_tusk)
	for lv in [13, 14]:
		var k_boar_armor: int = _kills_to_level(gs.exp_to_next_level(lv), 170)
		check(k_boar_armor >= 38 and k_boar_armor <= 60, "Lv.%d→%d: 38~60 철갑 멧돼지 (got %d)" % [lv, lv + 1, k_boar_armor])
	for boss_pair in [["slime_king", "slime_wing"], ["pig_king", "pig_armor"], ["boar_king", "boar_armor"]]:
		var boss_exp: int = int(hunting.SPECIES[boss_pair[0]]["exp"])
		var normal_exp: int = int(hunting.SPECIES[boss_pair[1]]["exp"])
		var boss_ratio: float = float(boss_exp) / float(normal_exp)
		check(boss_ratio >= 4.0 and boss_ratio <= 5.0, "Named %s gives %.2f× the zone's normal mob EXP (4~5× juicy bonus)" % [boss_pair[0], boss_ratio])
	var exp_ladder: Array = ["slime_green", "slime_horn", "slime_poison", "slime_wing", "pig_pink", "pig_spotted", "pig_armor", "boar_basic", "boar_tusk", "boar_armor"]
	var ladder_ok: bool = true
	for i in range(1, exp_ladder.size()):
		if int(hunting.SPECIES[exp_ladder[i]]["exp"]) <= int(hunting.SPECIES[exp_ladder[i - 1]]["exp"]):
			ladder_ok = false
	check(ladder_ok, "Normal monster EXP rises strictly across Slime → Pig → Boar (22 → 28 → 38 → 60 → 65 → 80 → 95 → 110 → 135 → 170)")
	# 레벨업으로 공격력이 오르지 않으므로(스탯 + 장비만) 견습생 장비 기준 타수를 검증한다.
	for sid in ["slime_green", "slime_horn", "slime_poison", "slime_wing", "pig_pink", "pig_spotted", "pig_armor", "boar_basic", "boar_tusk", "boar_armor"]:
		for cls in ["warrior", "ranger", "mage"]:
			var nh: int = _hits_to_kill(hunting, str(sid), str(cls))
			check(nh >= 2, "%s %s never one-shots with starter gear — %d hits" % [str(sid), str(cls), nh])
	for sid in ["slime_green", "slime_horn", "slime_poison"]:
		for cls in ["warrior", "ranger", "mage"]:
			var eh: int = _hits_to_kill(hunting, str(sid), str(cls))
			check(eh >= 2 and eh <= 8, "초반 %s %s kills in %d hits (2~8 — crisp with starter gear)" % [str(sid), str(cls), eh])
	for sid in ["slime_king", "pig_king", "boar_king"]:
		for cls in ["warrior", "ranger", "mage"]:
			var bh: int = _hits_to_kill(hunting, str(sid), str(cls))
			check(bh >= 6, "Named %s %s takes %d hits (≥6 — chunky boss)" % [str(sid), str(cls), bh])
	check(is_equal_approx(hunting.class_damage_scale("warrior"), 1.0) and is_equal_approx(hunting.class_damage_scale("ranger"), 1.7 / 1.2) and is_equal_approx(hunting.class_damage_scale("mage"), 2.2 / 1.2), "Class damage scale: warrior 1.0 · ranger %.3f · mage %.3f" % [hunting.class_damage_scale("ranger"), hunting.class_damage_scale("mage")])
	for cls in ["warrior", "ranger", "mage"]:
		var cls_dps: float = 15.2 * hunting.class_damage_scale(cls) / hunting.class_attack_interval(cls)
		check(is_equal_approx(cls_dps, 15.2 / 1.2), "%s DPS equals warrior DPS (%.2f/s)" % [cls, cls_dps])

	# =====================================================================
	# 6) ☰ 메뉴 통합 모달 — 가방 · 스탯 · 몬스터 도감 · 사냥터 안내·설정
	# =====================================================================
	await _tap_control(menu_button)
	await _wait(2)
	var menu_modal: Control = _find(hunting, "MenuModal")
	check(menu_modal != null and menu_modal.visible, "☰ 메뉴 opens the MenuModal in the hunting ground")
	check(hunting.menu_active_tab() == "bag" and (_find(hunting, "BagTab") as Control).is_visible_in_tree(), "Menu opens on the 가방 tab")
	await _tap_control(_find(hunting, "MenuTab_codex") as Control)
	await _wait(2)
	check((_find(hunting, "CodexTab") as Control).is_visible_in_tree() and hunting.menu_active_tab() == "codex", "도감 tab opens")
	check((_find(hunting, "CodexTitle") as Label).text.contains("몬스터 도감"), "Codex tab is the 몬스터 도감")
	check(_find(hunting, "CodexGroup_slime") != null and _find(hunting, "CodexGroup_pig") != null and _find(hunting, "CodexGroup_boar") != null, "Codex groups 슬라임 · 돼지 · 멧돼지 서식지")
	var all_codex_species: Array = []
	for sprites_map in [SLIME_SPRITES, PIG_SPRITES, BOAR_SPRITES]:
		for type_id in sprites_map:
			all_codex_species.append(type_id)
			var card: Control = _find(hunting, "CodexCard_" + str(type_id)) as Control
			var kill_label: Label = _find(hunting, "CodexKills_" + str(type_id)) as Label
			check(card != null and kill_label != null and kill_label.text.contains("미발견"), "Codex lists %s as 미발견 before any kills" % str(type_id))
	check(all_codex_species.size() == 13, "Codex contains all 13 monsters across the three habitats")
	check((_find(hunting, "CodexIcon_slime_king") as TextureRect).texture != null and (_find(hunting, "CodexIcon_pig_king") as TextureRect).texture != null and (_find(hunting, "CodexIcon_boar_king") as TextureRect).texture != null, "Codex cards show named monster sprites for all regions")
	await _tap_control(_find(hunting, "MenuTab_stats") as Control)
	await _wait(2)
	check((_find(hunting, "StatsTab") as Control).is_visible_in_tree(), "스탯 tab opens")
	check((_find(hunting, "StatValue_str") as Label).text == "12", "Stats tab shows STR 12")
	await _tap_control(_find(hunting, "MenuTab_settings") as Control)
	await _wait(2)
	check((_find(hunting, "SettingsTab") as Control).is_visible_in_tree(), "안내·설정 tab opens")
	var guide_body: Label = _find(hunting, "GuideBody") as Label
	check(guide_body != null and guide_body.text.contains("사냥터 지도") and guide_body.text.contains("슬라임 서식지 1") and guide_body.text.contains("돼지 서식지 1") and guide_body.text.contains("멧돼지 서식지 1") and guide_body.text.contains("자동사냥"), "Hunting guide explains field map, all three regions and auto-hunt")
	check(guide_body != null and guide_body.text.contains("체력(VIT) × HP 배율") and guide_body.text.contains("마나(MP) × MP 배율") and guide_body.text.contains("25%/50%/25%") and guide_body.text.contains("전사·노비스 1.3×") and guide_body.text.contains("법사 1.3×") and guide_body.text.contains("8.1/9.1/10.1"), "Hunting guide explains class-multiplied ±1 (25%%/50%%/25%%) level-up HP/MP growth (HP 1.3/1.0/0.7 · MP 0.7/1.0/1.3) (%s)" % (guide_body.text if guide_body != null else "<null>"))
	var field_map_open_button: Button = _find(hunting, "FieldMapOpenButton") as Button
	_check_tappable(field_map_open_button, "FieldMapOpenButton")
	await _tap_control(field_map_open_button)
	await _wait(2)
	var hunt_field_map: Control = _find(hunting, "FieldMapModal") as Control
	check(hunt_field_map != null and hunt_field_map.visible, "사냥터 지도 보기 opens the FieldMapModal from inside the hunting ground")
	check(not menu_modal.visible, "Opening the field map closes the menu modal")
	await _tap_control(_find(hunting, "FieldMapCloseButton") as Control)
	await _wait(2)
	check(not hunt_field_map.visible, "FieldMapCloseButton closes the field map in the hunting ground")
	await _tap_control(menu_button)
	await _wait(2)
	check(menu_modal.visible, "Menu modal reopens after closing the field map")
	await _tap_control(_find(hunting, "MenuCloseButton") as Control)
	await _wait(2)
	check(not menu_modal.visible, "MenuCloseButton closes the menu modal")

	# =====================================================================
	# 7) 타겟팅 · 공격 · 멀티터치 — 결정적 전투 시나리오
	# =====================================================================
	var mob = monsters[0]
	_freeze_monsters(hunting, [mob])
	# 전투 테스트용으로 HP 를 넉넉히 (한 방에 죽지 않게)
	mob.monster_max_hp = 500
	mob.monster_hp = 500
	_place_player(hunting, _L(150, 420))
	mob.position = (_L(150, 420) + Vector2(100.0, 0.0)).round()
	check(hunting.is_walkable(mob.position), "Combat test monster placed on walkable spot")
	hunting.clear_target()
	hunting._player_attack_cd = 0.0
	await _wait(2)

	# (a) 몬스터 첫 터치 → 선택 + 빨간 타겟 링
	var screen_mob: Vector2 = _actor_screen_pos(mob)
	await _tap(screen_mob)
	check(hunting.target_actor() == mob, "Tapping a slime selects it as the target")
	check(mob.is_targeted and mob.target_ring_color == ENEMY_RING, "Selected slime shows the red target ring (1.0, 0.3, 0.3)")
	check(mob.monster_hp == 500, "First tap only selects — no damage yet")
	check(hunting.action_hint_text().contains("초록 슬라임"), "Hint names the selected slime (%s)" % hunting.action_hint_text())

	# (b) 이미 대상인 몬스터를 사거리 안에서 다시 터치 → 공격
	await _tap(screen_mob)
	var hp_after_hit1: int = mob.monster_hp
	check(hp_after_hit1 < 500, "Second tap in range attacks the targeted slime (hp %d)" % hp_after_hit1)
	var dmg1: int = 500 - hp_after_hit1
	check(dmg1 >= 18 and dmg1 <= 54, "Damage derived from stats/weapon with variance (dmg=%d, normal ~22 / crit ~44)" % dmg1)
	check(hunting.fx_layer().float_count() > 0 and hunting.fx_layer().last_damage_text().contains(str(dmg1)), "Floating damage number spawned (%s)" % hunting.fx_layer().last_damage_text())
	check(mob.monster_aggro > 0.0, "Hit slime becomes aggroed")
	check(is_equal_approx(hunting._player_attack_cd, 1.2), "Tap-to-attack sets the warrior's 1.2s attack cooldown (%.3f)" % hunting._player_attack_cd)
	check(hunting._player_attack_cd > 0.0, "Attack cooldown starts (~1.2s for warrior)")
	check(not hunting._attack_monster(mob), "Attack is rejected while on cooldown")
	hunting._player_attack_cd = 0.0
	hunting.fx_layer().clear_all()

	# (c) 멀티터치 — 조이스틱(손가락 0)을 잡은 채 둘째 손가락(index 1)으로 몬스터 터치 → 선택/공격
	hunting.clear_target()
	var stick_origin := Vector2(150.0, 920.0)
	var stick_held := Vector2(150.0, 920.0) + Vector2(60.0, 0.0)
	_touch_down(0, stick_origin)
	await _wait(2)
	_touch_drag(0, stick_held, Vector2(60.0, 0.0))
	await _wait(2)
	check(joystick.active and joystick._touch_index == 0 and joystick.direction == Vector2(1, 0), "Finger 0 holds the joystick (direction right)")
	_touch_down(1, screen_mob)
	await _wait(2)
	_touch_up(1, screen_mob)
	await _wait(2)
	check(hunting.target_actor() == mob and mob.is_targeted, "Second finger (index 1) tap on a slime selects it while the joystick is held")
	check(joystick.active and joystick._touch_index == 0 and joystick.direction == Vector2(1, 0), "Joystick keeps finger 0 and its direction during the second-finger tap")
	_touch_down(1, screen_mob)
	await _wait(2)
	_touch_up(1, screen_mob)
	await _wait(2)
	check(mob.monster_hp < hp_after_hit1, "Second-finger re-tap in range attacks the slime (hp %d → %d)" % [hp_after_hit1, mob.monster_hp])
	_touch_up(0, stick_held)
	await _wait(2)
	check(not joystick.active and joystick.direction == Vector2.ZERO, "Releasing finger 0 ends the joystick")
	hunting._player_attack_cd = 0.0

	# (d) [공격] 버튼 — 대상 없음 → 가장 가까운 몬스터 자동 타겟팅 + 사거리 밖이면 자동 접근 후 공격
	hunting.clear_target()
	_freeze_monsters(hunting, [mob])
	_place_player(hunting, _L(150, 420))
	mob.position = (_L(150, 420) + Vector2(300.0, 0.0)).round()
	mob.monster_hp = 500
	mob.monster_aggro = 0.0
	check(hunting.is_walkable(mob.position), "Nearest target 300px away is walkable")
	await _wait(2)
	hunting._player_attack_cd = 0.0
	var hp_before_button: int = mob.monster_hp
	await _tap_control(attack_button)
	await _wait(2)
	check(hunting.target_actor() == mob and mob.is_targeted and mob.target_ring_color == ENEMY_RING, "[공격] with no target auto-targets the nearest slime (red ring)")
	check(hunting.is_auto_approaching(), "[공격] on an out-of-range target starts auto-approach")
	check(hunting.action_hint_text().contains("자동 접근"), "Hint says 자동 접근 (%s)" % hunting.action_hint_text())
	check(mob.monster_hp == hp_before_button, "No damage before reaching attack range")
	var start_dist: float = player.position.distance_to(mob.position)
	_step(hunting, 0.05, 30)
	var end_dist: float = player.position.distance_to(mob.position)
	check(end_dist < start_dist and end_dist <= 125.0 + 1.0, "Auto-approach walks into melee attack range 125px (%.0f → %.0f)" % [start_dist, end_dist])
	check(mob.monster_hp < hp_before_button, "[공격] auto-approach attacks once in range (hp %d)" % mob.monster_hp)
	check(hunting._player_attack_cd > 0.0 and hunting._player_attack_cd <= 1.2, "[공격] puts the warrior on the 1.2s attack cooldown (%.3f left when in range)" % hunting._player_attack_cd)
	check(not hunting.is_auto_approaching(), "Auto-approach ends after the attack")
	hunting._player_attack_cd = 0.0
	hunting.fx_layer().clear_all()

	# (e) 자동 접근은 조이스틱 입력으로 즉시 취소된다
	_place_player(hunting, _L(150, 420))
	mob.position = (_L(150, 420) + Vector2(300.0, 0.0)).round()
	hunting.clear_target()
	await _tap_control(attack_button)
	await _wait(2)
	check(hunting.is_auto_approaching(), "Auto-approach active before joystick input")
	var pos_before_manual: Vector2 = player.position
	joystick.set_direction(Vector2(-1, 0))
	_step(hunting, 0.05, 1)
	check(not hunting.is_auto_approaching(), "Joystick input cancels auto-approach immediately")
	check(player.position.x < pos_before_manual.x, "Player moves in the joystick direction instead")
	joystick.set_direction(Vector2.ZERO)
	_step(hunting, 0.05, 1)
	hunting._player_attack_cd = 0.0

	# (f) 몬스터 반격 — 근접 사거리에서 어그로된 몬스터가 플레이어를 공격 (HP 감소 · 플래시 · 넉백 · 데미지 숫자)
	_place_player(hunting, _L(150, 420))
	ch["hp"] = 220
	hunting._refresh_hud()
	mob.position = (player.position + Vector2(70.0, 0.0)).round()
	mob.monster_aggro = 3.0
	mob.monster_attack_cd = 0.0
	mob.monster_knock = Vector2.ZERO
	var hp_before_counter: int = int(ch.get("hp", 0))
	hunting._update_monsters(0.05)
	var hp_after_counter: int = int(ch.get("hp", 0))
	var counter_dmg: int = hp_before_counter - hp_after_counter
	check(counter_dmg >= 5 and counter_dmg <= 9, "Aggroed slime hits back in melee range (dmg=%d, atk 7 ±15%% - int(def 3/5)=0)" % counter_dmg)
	check(hp_label.text == "%d/%d" % [hp_after_counter, 220], "HUD HP label updates live after taking damage (%s)" % hp_label.text)
	check(player._hit_flash > 0.0, "Player hit flash is triggered")
	check(hunting._player_knock.length() > 0.0, "Player knockback is set on damage")
	check(hunting.fx_layer().float_count() > 0 and hunting.fx_layer().last_damage_text().contains(str(counter_dmg)), "Player damage number floats in red")
	ch["hp"] = 220
	hunting._refresh_hud()

	# (g) 몬스터 처치 — EXP · 골드 · 드랍 · 도감 · 리스폰 타이머
	var exp_before: int = int(ch.get("exp", 0))
	var gold_before: int = int(ch.get("gold", 0))
	var kills_before: int = gs.codex_kill_count("slime_green")
	var gel_before: int = _inventory_count(gs, "slime_gel")
	mob.position = (player.position + Vector2(80.0, 0.0)).round()
	mob.monster_hp = 1
	mob.monster_aggro = 0.0
	hunting._player_attack_cd = 0.0
	hunting.fx_layer().clear_all()
	var killed: bool = hunting._attack_monster(mob)
	check(killed and mob.monster_state == "dying", "Lethal attack starts the slime death animation")
	check(hunting.target_actor() == null and not mob.is_targeted, "Target ring clears when the targeted slime dies")
	check(int(ch.get("exp", 0)) == exp_before + 22, "Slime kill grants +22 EXP (exp %d)" % int(ch.get("exp", 0)))
	var gold_gain: int = int(ch.get("gold", 0)) - gold_before
	check(gold_gain >= 9 and gold_gain <= 12, "Slime kill grants ~10 gold with variance (got %d)" % gold_gain)
	check(gs.codex_kill_count("slime_green") == kills_before + 1, "Codex records the slime kill (%d)" % gs.codex_kill_count("slime_green"))
	check(hunting.kill_count_session() == 1, "Session kill counter incremented")
	check(mob.monster_respawn_timer >= 5.0 and mob.monster_respawn_timer <= 8.0, "Slime respawn timer set in 5~8s (%.1f)" % mob.monster_respawn_timer)
	check(hunting.chat_history()[hunting.chat_history().size() - 1].contains("초록 슬라임 처치"), "Kill is logged in the combat log")
	check(gold_label.text.contains(str(gs.active_gold())) or gold_label.text.replace(",", "").contains(str(gs.active_gold())), "HUD gold updates after the kill (%s)" % gold_label.text)
	check(_inventory_count(gs, "slime_gel") >= gel_before, "Slime gel drop is added to the bag when it rolls (bag %d)" % _inventory_count(gs, "slime_gel"))
	# 드랍 확률표 검증 (결정적 시드)
	var drop_rng := RandomNumberGenerator.new()
	drop_rng.seed = 20261223
	var gel_drops: int = 0
	var slime_gear_drops: int = 0
	var bad_drop: bool = false
	var slime_allowed: Array = ["slime_gel", "potion_hp"]
	for i in range(120):
		var drops: Array = hunting.roll_loot("slime_green", drop_rng)
		for d in drops:
			var did: String = str(d["id"])
			if did == "slime_gel":
				gel_drops += 1
			elif gs.is_equipment_item(did):
				slime_gear_drops += 1
			elif not slime_allowed.has(did):
				bad_drop = true
	check(gel_drops > 20 and not bad_drop, "roll_loot(slime_green) yields slime_gel at ~50%% and only slime_gel/potion_hp drops (%d/120)" % gel_drops)
	check(slime_gear_drops == 0, "v14: regular monster slime_green drops no equipment (boss-only gear drops · got %d)" % slime_gear_drops)
	var king_drops: Array = hunting.roll_loot("slime_king", drop_rng)
	var king_drop_ids: Array = []
	for d in king_drops:
		king_drop_ids.append(str(d["id"]))
	check(king_drop_ids.has("slime_crown") and king_drop_ids.has("dark_gel"), "Named king guarantees slime_crown + dark_gel drops")
	# 사망 연출 → dead → 리스폰
	mob._process(0.5)
	check(mob.monster_state == "dead" and not mob.is_targetable(), "Slime becomes dead after the death animation")
	mob.monster_respawn_timer = 0.05
	hunting._update_monsters(0.1)
	check(mob.monster_state == "alive" and mob.monster_hp == 96 and mob.monster_max_hp == 96, "Dead slime respawns with full HP after its timer")
	check(hunting.is_walkable(mob.position), "Respawned slime is on a walkable tile")
	check(hunting._alive_monster_count() == 28, "Alive monster count is back to the cap (28)")

	# (h) 도감 탭 갱신 확인
	await _tap_control(menu_button)
	await _wait(2)
	await _tap_control(_find(hunting, "MenuTab_codex") as Control)
	await _wait(2)
	var green_kills_label: Label = _find(hunting, "CodexKills_slime_green") as Label
	check(green_kills_label.text.contains("처치 1마리") and green_kills_label.text.contains("등록"), "Codex tab shows 처치 1마리 for 초록 슬라임 (%s)" % green_kills_label.text)
	await _tap_control(_find(hunting, "MenuCloseButton") as Control)
	await _wait(2)

	# (i) 배회 — 몬스터가 장애물을 피해 홈 주변을 어슬렁거린다
	var roam_start: Dictionary = {}
	for m in monsters:
		if m.monster_state == "alive":
			m.monster_home = m.position
			m.monster_move_dir = Vector2.ZERO
			m.monster_move_timer = 0.1
			m.monster_aggro = 0.0
			m.monster_knock = Vector2.ZERO
		roam_start[m] = m.position
	hunting.clear_target()
	_place_player(hunting, _L(150, 470))
	for i in range(60):
		hunting._update_monsters(0.1)
	var moved_count: int = 0
	var all_walkable: bool = true
	var within_home: bool = true
	for m in monsters:
		if m.monster_state != "alive":
			continue
		if m.position.distance_to(roam_start[m]) > 1.0:
			moved_count += 1
		if not hunting.is_walkable(m.position):
			all_walkable = false
		if m.position.distance_to(m.monster_home) > 152.0:
			within_home = false
	check(moved_count >= 1, "Monsters roam around their home while idle (moved=%d)" % moved_count)
	check(all_walkable, "Roaming monsters never walk through obstacles")
	check(within_home, "Roaming monsters stay near their home area")

	# (j) 레벨업 — 직업 배율 확률 성장(전사 HP = VIT × 1.3 ± 1 · MP = MP × 0.7 ± 1, 25%/50%/25%) · HP/MP 완전 회복 · HUD 갱신 (스탯·공격력은 그대로)
	var atk_before_levelup: float = gs.character_attack_power(ch)
	var stats_before_levelup: Dictionary = (ch.get("stats", {}) as Dictionary).duplicate()
	ch["exp"] = gs.exp_to_next_level(1) - 5
	ch["hp"] = 30
	ch["max_hp"] = 220
	ch["max_hp_exact"] = 220.0
	ch["max_mana"] = 75
	ch["max_mana_exact"] = 75.0
	ch["mana"] = 10
	ch["hp_bonus_from_levels"] = 0.0
	ch["mp_bonus_from_levels"] = 0.0
	hunting._refresh_hud()
	check(exp_label.text == "115/120", "EXP bar shows 115/120 before the level-up kill (%s)" % exp_label.text)
	var mob_lvl = monsters[1]
	_freeze_monsters(hunting, [mob_lvl])
	_place_player(hunting, _L(150, 420))
	mob_lvl.position = (player.position + Vector2(80.0, 0.0)).round()
	mob_lvl.monster_hp = 1
	mob_lvl.monster_max_hp = 42
	hunting._player_attack_cd = 0.0
	hunting._attack_monster(mob_lvl)
	check(int(ch.get("level", 1)) == 2, "Killing a slime at 115 EXP levels up to Lv.2 (lv=%d)" % int(ch.get("level", 1)))
	check(int(ch.get("exp", 0)) == 115 + 22 - 120, "Carry-over EXP 17 after level-up (%d)" % int(ch.get("exp", 0)))
	var hp_gained: float = float(ch.get("hp_bonus_from_levels", 0.0))
	var mp_gained: float = float(ch.get("mp_bonus_from_levels", 0.0))
	# 전사(slot 0) · 체력 12 → 12 × 1.3 = 15.6 ± 1 (14.6 / 15.6 / 16.6) · 마나 7 → 7 × 0.7 = 4.9 ± 1 (3.9 / 4.9 / 5.9)
	var hp_gain_ok: bool = is_equal_approx(hp_gained, 14.6) or is_equal_approx(hp_gained, 15.6) or is_equal_approx(hp_gained, 16.6)
	var mp_gain_ok: bool = is_equal_approx(mp_gained, 3.9) or is_equal_approx(mp_gained, 4.9) or is_equal_approx(mp_gained, 5.9)
	check(hp_gain_ok, "Level-up: warrior max HP rose by VIT 12 × 1.3 ± 1 (HP +%.1f)" % hp_gained)
	check(mp_gain_ok, "Level-up: warrior max MP rose by MP 7 × 0.7 ± 1 (MP +%.1f)" % mp_gained)
	var max_hp_after_lvl: int = int(ch.get("max_hp", 0))
	var max_mp_after_lvl: int = int(ch.get("max_mana", 0))
	check(max_hp_after_lvl == int(round(220.0 + hp_gained)) and is_equal_approx(float(ch.get("max_hp_exact", 0.0)), 220.0 + hp_gained), "Integer max HP mirrors exact 220 + %.1f = %.1f → %d" % [hp_gained, 220.0 + hp_gained, max_hp_after_lvl])
	check(max_mp_after_lvl == int(round(75.0 + mp_gained)) and is_equal_approx(float(ch.get("max_mana_exact", 0.0)), 75.0 + mp_gained), "Integer max MP mirrors exact 75 + %.1f = %.1f → %d" % [mp_gained, 75.0 + mp_gained, max_mp_after_lvl])
	check(int(ch.get("hp", 0)) == max_hp_after_lvl and int(ch.get("mana", 0)) == max_mp_after_lvl, "Level-up fully restores HP (%d/%d) and MP (%d/%d)" % [int(ch.get("hp", 0)), max_hp_after_lvl, int(ch.get("mana", 0)), max_mp_after_lvl])
	check(is_equal_approx(gs.character_attack_power(ch), atk_before_levelup) and (ch.get("stats", {}) as Dictionary) == stats_before_levelup, "Level-up changes neither stats nor attack power (%.1f stays %.1f) — only max HP/MP rise" % [atk_before_levelup, gs.character_attack_power(ch)])
	check(level_label.text == "Lv.2" and hp_label.text == "%d/%d" % [max_hp_after_lvl, max_hp_after_lvl] and exp_label.text == "17/200", "HUD updates after level-up: Lv.2 · %d/%d · EXP 17/200" % [max_hp_after_lvl, max_hp_after_lvl])
	check(int(exp_bar.max_value) == 200 and int(exp_bar.value) == 17, "EXP bar max/value updated to 17/200")
	var levelup_chat: String = ""
	for i in range(hunting.chat_history().size() - 1, -1, -1):
		if str(hunting.chat_history()[i]).contains("레벨업"):
			levelup_chat = str(hunting.chat_history()[i])
			break
	check(levelup_chat.contains("최대 HP +%s" % gs.format_growth_amount(hp_gained)) and levelup_chat.contains("최대 MP +%s" % gs.format_growth_amount(mp_gained)) and levelup_chat.contains("완전 회복"), "Level-up log shows the exact rolled gains (%s)" % levelup_chat)
	check(player.has_bubble() and player.bubble_text().contains("레벨 업"), "Player says 레벨 업 speech bubble")

	# =====================================================================
	# 8) 자동사냥 토글 · 조이스틱 일시정지/재개 · HP 25% 자동 중지
	# =====================================================================
	# HP 낮으면 시작 자체가 안 된다
	ch["hp"] = 20  # max_hp 의 8% 수준 (자동사냥 최소 HP 미만)
	hunting._refresh_hud()
	await _tap_control(auto_button)
	await _wait(2)
	check(not hunting.is_auto_hunting(), "Auto-hunt refuses to start at low HP (8%)")
	check(hunting.action_hint_text().contains("HP가 낮아"), "Low-HP hint shown (%s)" % hunting.action_hint_text())
	ch["hp"] = int(ch.get("max_hp", 240))
	hunting._refresh_hud()
	# 정상 시작 — 멀리 있는 몬스터에게 다가가 공격한다
	var mob_auto = monsters[2]
	_freeze_monsters(hunting, [mob_auto])
	_place_player(hunting, _L(150, 420))
	mob_auto.position = (_L(150, 420) + Vector2(320.0, 0.0)).round()
	mob_auto.monster_max_hp = 500
	mob_auto.monster_hp = 500
	mob_auto.monster_aggro = 0.0
	hunting.clear_target()
	hunting._player_attack_cd = 0.0
	var dist_before_auto: float = player.position.distance_to(mob_auto.position)
	await _tap_control(auto_button)
	await _wait(2)
	check(hunting.is_auto_hunting() and auto_button.text.contains("ON"), "🤖 자동사냥 toggles ON (%s)" % auto_button.text)
	check(hunting.chat_history()[hunting.chat_history().size() - 1].contains("자동사냥"), "Auto-hunt start is logged")
	var auto_dmg_seen: bool = false
	for i in range(60):
		_step(hunting, 0.05, 1)
		if mob_auto.monster_hp < 500:
			auto_dmg_seen = true
			break
	check(player.position.distance_to(mob_auto.position) < dist_before_auto and auto_dmg_seen, "Auto-hunt walks to the nearest slime and attacks it (hp %d)" % mob_auto.monster_hp)
	check(hunting.target_actor() == mob_auto and mob_auto.is_targeted, "Auto-hunt targets the slime with the red ring")
	check(is_equal_approx(hunting._player_attack_cd, 1.2), "Auto-hunt attack starts the warrior's 1.2s cooldown (%.3f)" % hunting._player_attack_cd)
	var hp_after_auto_hit: int = mob_auto.monster_hp
	_step(hunting, 0.05, 10)
	check(mob_auto.monster_hp == hp_after_auto_hit, "Auto-hunt does not swing again before the 1.2s interval passes (hp %d)" % mob_auto.monster_hp)
	_step(hunting, 0.05, 20)
	check(mob_auto.monster_hp < hp_after_auto_hit, "Auto-hunt swings again once the 1.2s interval has passed (hp %d)" % mob_auto.monster_hp)
	check(hunting.is_auto_hunting(), "Auto-hunt stays ON after attacking")
	# 수동 조이스틱 → 그 순간은 수동 이동, 토글은 유지, 놓으면 다시 이어서 사냥
	var pos_auto_pause: Vector2 = player.position
	joystick.set_direction(Vector2(0, -1))
	_step(hunting, 0.05, 2)
	check(player.position.y < pos_auto_pause.y, "Joystick manual input moves the player during auto-hunt")
	check(hunting.is_auto_hunting(), "Auto-hunt toggle stays ON while the joystick is held")
	joystick.set_direction(Vector2.ZERO)
	mob_auto.monster_hp = 500
	hunting._player_attack_cd = 0.0
	var resumed_dmg: bool = false
	for i in range(50):
		_step(hunting, 0.05, 1)
		if mob_auto.monster_hp < 500:
			resumed_dmg = true
			break
	check(resumed_dmg, "Releasing the joystick resumes auto-hunt and attacks again (hp %d)" % mob_auto.monster_hp)
	# HP 25% 이하가 되면 자동 중지
	var dmg_to_low: int = int(ch.get("hp", 0)) - int(float(ch.get("max_hp", 100)) * 0.2)
	hunting._apply_damage_to_player(dmg_to_low, mob_auto.position)
	check(not hunting.is_auto_hunting() and not auto_button.text.contains("ON"), "Auto-hunt stops automatically when HP drops to 25% or below")
	check(hunting.chat_history()[hunting.chat_history().size() - 1].contains("자동사냥"), "Low-HP auto-stop is logged")
	ch["hp"] = int(ch.get("max_hp", 100))
	hunting._refresh_hud()
	# 몬스터가 없으면 리스폰을 기다린다 (이동하지 않고 대기)
	for m in monsters:
		if m.monster_state == "alive":
			m.monster_state = "dead"
			m.monster_respawn_timer = 999.0
	hunting._player_knock = Vector2.ZERO
	await _tap_control(auto_button)
	await _wait(2)
	check(hunting.is_auto_hunting(), "Auto-hunt can be turned ON when no slimes are alive")
	var pos_wait: Vector2 = player.position
	_step(hunting, 0.05, 6)
	check(player.position.distance_to(pos_wait) < 2.0 and hunting.action_hint_text().contains("몬스터가 없습니다"), "Auto-hunt waits patiently when no slimes are alive (%s)" % hunting.action_hint_text())
	await _tap_control(auto_button)
	await _wait(2)
	check(not hunting.is_auto_hunting(), "Tapping 🤖 자동사냥 again turns it OFF")
	# 몬스터 복귀
	for m in monsters:
		m.monster_state = "alive"
		m.monster_hp = m.monster_max_hp
		m.monster_respawn_timer = 0.0
		m.monster_aggro = 0.0
		m.is_targeted = false
	mob_auto.monster_max_hp = 42
	mob_auto.monster_hp = 42

	# =====================================================================
	# 9) 필드 포탈 — 서식지 1 → 2 → 3 → 2 → 1 → 마을 (도착 포탈 앞 스폰 · 상태 유지)
	# =====================================================================
	# 보상/상태 스냅샷 (이후 이동 내내 유지되어야 한다)
	var snap_before_travel: Dictionary = _state_snapshot(gs)
	var inv_before_travel: Array = gs.active_inventory().duplicate(true)
	var codex_before_travel: Dictionary = gs.codex_data().duplicate(true)

	# 서식지 1 → 2 : 사거리 밖 포탈을 터치 → 자동 접근 후 이동
	hunting.clear_target()
	_place_player(hunting, portal_2.position + Vector2(300.0, 0.0))
	await _wait(3)
	check(hunting.is_walkable(player.position), "Portal approach start is walkable")
	await _tap(_actor_screen_pos(portal_2))
	check(hunting.target_actor() == portal_2 and portal_2.is_targeted and portal_2.target_ring_color == PORTAL_RING, "Tapping an out-of-range field portal targets it with the cyan ring")
	check(hunting.is_auto_approaching() and hunting.action_hint_text().contains("포탈로 이동"), "Out-of-range portal tap starts auto-approach (%s)" % hunting.action_hint_text())
	_step(hunting, 0.05, 30)
	check(hunting._transitioning, "Reaching the field portal starts the fade transition")
	await _wait_seconds(0.5)
	await _wait(4)
	hunting = current_scene
	check(hunting != null and hunting.name == "HuntingGround", "Portal 1→2 transitions to a HuntingGround scene")
	hunting.set_process(false)
	check(gs.hunting_zone == 2 and gs.hunting_prev_zone == 1, "Now in 슬라임 서식지 2 (zone=%d prev=%d)" % [gs.hunting_zone, gs.hunting_prev_zone])
	check(hunting.zone_id() == 2 and hunting.zone_name() == "슬라임 서식지 2", "Zone 2 name is 슬라임 서식지 2")
	var map2: Sprite2D = hunting.get_node_or_null("MapSprite") as Sprite2D
	check(map2.texture.resource_path.ends_with("hunting_field_2.png"), "Zone 2 uses hunting_field_2.png")
	check((_find(hunting, "StageLabel") as Label).text.contains("슬라임 서식지 2"), "Stage label shows 슬라임 서식지 2")
	var p2_from = hunting.monster_portal("to_zone_1")
	var p2_to = hunting.monster_portal("to_zone_3")
	check(p2_from != null and p2_from.actor_name == "포탈 → 슬라임 서식지 1", "Zone 2 has portal back to 슬라임 서식지 1")
	check(p2_to != null and p2_to.actor_name == "포탈 → 슬라임 서식지 3", "Zone 2 has portal to 슬라임 서식지 3")
	check(hunting.player_actor().position.distance_to(p2_from.position) <= 180.0, "Arriving from zone 1 spawns beside the portal back to zone 1 (dist %.0f)" % hunting.player_actor().position.distance_to(p2_from.position))
	check(hunting.is_walkable(hunting.player_actor().position), "Zone 2 arrival spawn is walkable")
	# 충돌: 다리 워커블 · 독 웅덩이 블록 · 물 비워커블
	check(hunting.is_walkable(_L(235, 335)), "Zone 2 wooden bridge A–B is walkable")
	check(hunting.is_walkable(_L(352, 195)), "Zone 2 wooden bridge B–C is walkable")
	check(hunting.is_walkable(_L(370, 315)), "Zone 2 wooden bridge B–D is walkable")
	check(not hunting.is_walkable(_L(418, 404)), "Zone 2 toxic pool is blocked")
	check(not hunting.is_walkable(_L(300, 100)), "Zone 2 swamp water is not walkable")
	# 몬스터 구성: 초록 2 + 뿔 4 + 독 2 = 8
	var zone2_types: Dictionary = {}
	for m in hunting.monster_actors():
		zone2_types[m.monster_type_id] = int(zone2_types.get(m.monster_type_id, 0)) + 1
	check(hunting.monster_actors().size() == 32, "Zone 2 spawns 32 monsters = 4× the old 8 (got %d)" % hunting.monster_actors().size())
	check(int(zone2_types.get("slime_green", 0)) == 8 and int(zone2_types.get("slime_horn", 0)) == 16 and int(zone2_types.get("slime_poison", 0)) == 8, "Zone 2 mix ×4: 초록 8 · 뿔 16 · 독 8 (%s)" % str(zone2_types))
	var zone2_hp_ok: bool = true
	var zone2_higher_tier: int = 0
	for m in hunting.monster_actors():
		var species: Dictionary = hunting.SPECIES[m.monster_type_id]
		if m.monster_max_hp != int(species["max_hp"]) or m.monster_hp != m.monster_max_hp:
			zone2_hp_ok = false
		if int(species["exp"]) > 22:
			zone2_higher_tier += 1
	check(zone2_hp_ok, "Zone 2 monsters spawn with their species max HP")
	check(zone2_higher_tier == 24, "Zone 2 mixes 8 leftover 초록 슬라임 with 24 higher-tier 뿔/독 슬라임 (higher=%d)" % zone2_higher_tier)
	check(_state_snapshot(gs) == snap_before_travel, "HP/EXP/gold/inventory/codex are preserved across the 1→2 portal")

	# 서식지 2 → 3
	hunting.clear_target()
	_place_player(hunting, p2_to.position + Vector2(0.0, 86.0))
	await _wait(3)
	await _tap(_actor_screen_pos(p2_to))
	await _wait_seconds(0.5)
	await _wait(4)
	hunting = current_scene
	check(hunting != null and hunting.name == "HuntingGround", "Portal 2→3 transitions to a HuntingGround scene")
	hunting.set_process(false)
	check(gs.hunting_zone == 3 and gs.hunting_prev_zone == 2, "Now in 슬라임 서식지 3 (zone=%d prev=%d)" % [gs.hunting_zone, gs.hunting_prev_zone])
	check(hunting.zone_id() == 3 and hunting.zone_name() == "슬라임 서식지 3", "Zone 3 name is 슬라임 서식지 3")
	var map3: Sprite2D = hunting.get_node_or_null("MapSprite") as Sprite2D
	check(map3.texture.resource_path.ends_with("hunting_field_3.png"), "Zone 3 uses hunting_field_3.png")
	check((_find(hunting, "StageLabel") as Label).text.contains("슬라임 서식지 3"), "Stage label shows 슬라임 서식지 3")
	var p3_from = hunting.monster_portal("to_zone_2")
	var p3_town = hunting.monster_portal("to_town")
	check(p3_from != null and p3_from.actor_name == "포탈 → 슬라임 서식지 2", "Zone 3 has portal back to 슬라임 서식지 2")
	check(p3_town != null and p3_town.actor_name == "귀환 포탈 → 마을" and p3_town.roleplate_text() == "[귀환 포탈]", "Zone 3 has a return portal to 마을")
	check(hunting.player_actor().position.distance_to(p3_from.position) <= 180.0, "Arriving from zone 2 spawns beside the portal back to zone 2")
	check(hunting.is_walkable(hunting.player_actor().position), "Zone 3 arrival spawn is walkable")
	check(not hunting.is_walkable(_L(267, 252)), "Zone 3 giant lake center is blocked")
	check(hunting.is_walkable(_L(400, 400)) and hunting.is_walkable(_L(115, 230)) and hunting.is_walkable(_L(267, 110)), "Zone 3 ring floor is walkable")
	check(not hunting.is_walkable(_L(85, 398)), "Zone 3 crystal cluster block is blocked")
	# 몬스터: 날개 슬라임 6 + 네임드 왕슬라임 1
	var z3_wing: int = 0
	var z3_kings: Array = []
	for m in hunting.monster_actors():
		if m.monster_type_id == "slime_wing":
			z3_wing += 1
		elif m.monster_type_id == "slime_king":
			z3_kings.append(m)
	check(hunting.monster_actors().size() == 25, "Zone 3 spawns 25 monsters = 24 wings + 1 named (got %d)" % hunting.monster_actors().size())
	check(z3_wing == 24, "Zone 3 has 24 날개 슬라임 (got %d)" % z3_wing)
	check(z3_kings.size() == 1, "Zone 3 has exactly 1 named king slime")
	var king = z3_kings[0]
	check(king.actor_name == "왕슬라임" and king.monster_named and king.is_monster and king.monster_type_id == "slime_king", "Named monster is 왕슬라임")
	check(king.monster_max_hp == 440 and king.monster_hp == 440 and is_equal_approx(king.monster_scale, 1.55 * 0.7), "왕슬라임: 440 HP · bigger scale 1.55×0.7=1.085 (got %.3f)" % king.monster_scale)
	check(king.default_target_ring_color() == ENEMY_RING and king.is_targetable(), "왕슬라임 still uses the red enemy target ring")
	check(king.position.distance_to(_L(266, 122)) <= 8.0, "왕슬라임 guards the inner north shore of the underground lake")
	check(hunting.is_walkable(king.position), "왕슬라임 spawn is walkable")
	var wing_hp_ok: bool = true
	for m in hunting.monster_actors():
		if m.monster_type_id == "slime_wing" and (m.monster_max_hp != 168 or m.monster_scale <= 0.7):
			wing_hp_ok = false
	check(wing_hp_ok, "날개 슬라임 are 진화 2 monsters (156 HP, larger than 0.7x basic)")
	check(_state_snapshot(gs) == snap_before_travel, "HP/EXP/gold/inventory/codex are preserved across the 2→3 portal")

	# 네임드 왕슬라임 처치 — 큰 보상 + 확정 특별 드랍 + 20초 리스폰
	hunting.set_process(false)
	_place_player(hunting, king.position + Vector2(-100.0, 0.0))
	check(hunting.is_walkable(hunting.player_actor().position), "Player can stand beside the king slime")
	hunting.clear_target()
	hunting._player_attack_cd = 0.0
	var level_before_king: int = int(ch.get("level", 1))
	var exp_before_king: int = int(ch.get("exp", 0))
	var gold_before_king: int = int(ch.get("gold", 0))
	var crown_before: int = _inventory_count(gs, "slime_crown")
	var dark_before: int = _inventory_count(gs, "dark_gel")
	king.monster_hp = 1
	hunting._attack_monster(king)
	check(king.monster_state == "dying", "King slime enters the death animation")
	check(int(ch.get("level", 1)) > level_before_king, "King slime's 270 EXP levels the character up (Lv.%d → Lv.%d)" % [level_before_king, int(ch.get("level", 1))])
	var gold_king_gain: int = int(ch.get("gold", 0)) - gold_before_king
	check(gold_king_gain >= 99 and gold_king_gain <= 121, "King slime grants ~110 gold (got %d)" % gold_king_gain)
	check(gs.codex_kill_count("slime_king") == 1, "Codex records the 왕슬라임 kill")
	check(_inventory_count(gs, "slime_crown") == crown_before + 1, "King slime drops the special 슬라임 왕관 조각")
	check(_inventory_count(gs, "dark_gel") == dark_before + 2, "King slime drops 2 심연 젤리")
	check(is_equal_approx(king.monster_respawn_timer, hunting.NAMED_RESPAWN_TIME) and hunting.NAMED_RESPAWN_TIME == 20.0, "Named slime respawns after 20s (got %.1f)" % king.monster_respawn_timer)
	check(hunting.chat_history()[hunting.chat_history().size() - 1].contains("왕슬라임 처치") or hunting.chat_history()[hunting.chat_history().size() - 2].contains("왕슬라임 처치"), "King slime kill is logged")

	# =====================================================================
	# 10) 서식지 3 → 2 → 1 → 마을 귀환 (필드 포탈 · 상태 유지)
	# =====================================================================
	var snap_after_king: Dictionary = _state_snapshot(gs)
	# 3 → 2
	hunting.clear_target()
	_place_player(hunting, p3_from.position + Vector2(0.0, 84.0))
	await _wait(3)
	await _tap(_actor_screen_pos(p3_from))
	await _wait_seconds(0.5)
	await _wait(4)
	hunting = current_scene
	check(hunting != null and hunting.name == "HuntingGround" and hunting.zone_id() == 2, "Portal 3→2 returns to 슬라임 서식지 2")
	hunting.set_process(false)
	check(gs.hunting_prev_zone == 3 and gs.hunting_zone == 2, "Zone state after 3→2 (zone=2 prev=3)")
	var p2_from_again = hunting.monster_portal("to_zone_1")
	check(hunting.player_actor().position.distance_to(hunting.monster_portal("to_zone_3").position) <= 190.0, "Arriving from zone 3 spawns beside the zone-3 portal in zone 2")
	check(_state_snapshot(gs) == snap_after_king, "HP/EXP/gold/inventory/codex are preserved across the 3→2 portal")
	# 2 → 1
	hunting.clear_target()
	_place_player(hunting, p2_from_again.position + Vector2(0.0, 80.0))
	await _wait(3)
	await _tap(_actor_screen_pos(p2_from_again))
	await _wait_seconds(0.5)
	await _wait(4)
	hunting = current_scene
	check(hunting != null and hunting.name == "HuntingGround" and hunting.zone_id() == 1, "Portal 2→1 returns to 슬라임 서식지 1")
	hunting.set_process(false)
	check(gs.hunting_prev_zone == 2 and gs.hunting_zone == 1, "Zone state after 2→1 (zone=1 prev=2)")
	check(hunting.player_actor().position.distance_to(hunting.monster_portal("to_zone_2").position) <= 180.0, "Arriving from zone 2 spawns beside the zone-2 portal in zone 1")
	check(_state_snapshot(gs) == snap_after_king, "HP/EXP/gold/inventory/codex are preserved across the 2→1 portal")
	# 서식지 1 → 마을 귀환 포탈
	var p1_town = hunting.monster_portal("to_town")
	hunting.clear_target()
	_place_player(hunting, p1_town.position + Vector2(0.0, 70.0))
	await _wait(3)
	await _tap(_actor_screen_pos(p1_town))
	await _wait_seconds(0.5)
	await _wait(4)
	var town2: Node = current_scene
	check(town2 != null and town2.name == "Town", "귀환 포탈 → 마을 returns to Town.tscn (current=%s)" % (str(town2.name) if town2 != null else "<null>"))
	check(gs.hunting_zone == 1 and gs.hunting_prev_zone == 0, "After returning to town the zone resets to 1 / prev 0")
	check(_state_snapshot(gs) == snap_after_king, "HP/EXP/gold/inventory/codex survive returning to town")
	check((_find(town2, "LevelLabel") as Label).text == "Lv.%d" % int(ch.get("level", 1)), "Town HUD shows the leveled character (Lv.%d)" % int(ch.get("level", 1)))
	check((_find(town2, "GoldLabel") as Label).text.replace(",", "").contains(str(gs.active_gold())), "Town HUD shows the hunting gold (%s)" % (_find(town2, "GoldLabel") as Label).text)
	# 마을에서 다시 지도 → 슬라임 서식지 입장 → 1번(이끼 숲)부터 시작하고 상태 유지
	var town2_portal: Node = null
	for npc in town2.npc_actors():
		if npc.npc_kind == "portal":
			town2_portal = npc
	_place_player_near(town2, town2_portal)
	await _wait(3)
	await _tap(_actor_screen_pos(town2_portal))
	if not (_find(town2, "FieldMapModal") as Control).visible:
		await _tap(_actor_screen_pos(town2_portal))
	await _wait(2)
	check((_find(town2, "FieldMapModal") as Control).visible, "Town portal reopens the field map after returning")
	await _tap_control(_find(town2, "FieldRegionButton_slime") as Control)
	await _wait_seconds(0.5)
	await _wait(4)
	hunting = current_scene
	check(hunting != null and hunting.name == "HuntingGround" and hunting.zone_id() == 1 and gs.hunting_prev_zone == 0, "Re-entering 슬라임 서식지 from the field map always starts at 서식지 1")
	hunting.set_process(false)
	check(hunting.player_actor().position.distance_to(hunting.monster_portal("to_town").position) <= 180.0, "Re-entry spawns beside the town-return portal")
	check(_state_snapshot(gs) == snap_after_king, "State is preserved after leaving and re-entering the habitat")

	# =====================================================================
	# 11) 기절(HP 0) → 마을 안전 귀환 (HP 50% 회복 · 상태 유지)
	# =====================================================================
	var max_hp_now: int = int(ch.get("max_hp", 100))
	ch["hp"] = 5
	hunting._refresh_hud()
	hunting._apply_damage_to_player(999, hunting.player_actor().position + Vector2(50.0, 0.0))
	check(hunting.is_player_dead(), "HP reaching 0 flags the player as downed")
	check(int(ch.get("hp", 0)) == int(round(float(max_hp_now) * hunting.DEATH_REVIVE_HP_RATIO)), "Downed player is revived at 50%% HP (%d/%d)" % [int(ch.get("hp", 0)), max_hp_now])
	check(hunting.chat_history()[hunting.chat_history().size() - 1].contains("쓰러졌습니다"), "Death message is logged")
	check(not hunting.is_auto_hunting(), "Auto-hunt is off after being downed")
	hunting._death_timer = 0.05
	_step(hunting, 0.05, 1)
	await _wait_seconds(0.5)
	await _wait(4)
	var town3: Node = current_scene
	check(town3 != null and town3.name == "Town", "Downed player is safely returned to Town.tscn (current=%s)" % (str(town3.name) if town3 != null else "<null>"))
	var snap_death: Dictionary = _state_snapshot(gs)
	check(snap_death["level"] == snap_after_king["level"] and snap_death["gold"] == snap_after_king["gold"] and snap_death["codex_total"] == snap_after_king["codex_total"] and snap_death["inventory_size"] == snap_after_king["inventory_size"], "Level/gold/inventory/codex survive the death return")
	check(int(ch.get("hp", 0)) == int(round(float(max_hp_now) * 0.5)), "Town shows the revived 50%% HP (%d)" % int(ch.get("hp", 0)))

	# =====================================================================
	# 12) 돼지 서식지 (Lv.5~10) — 필드맵 입장 · 1↔2↔3 · 진화·네임드·전투/드랍/도감
	# =====================================================================
	ch["hp"] = int(ch.get("max_hp", 100))
	var pig1: Node = await _enter_region_from_town(town3, "pig")
	check(pig1 != null and pig1.name == "HuntingGround", "Selecting 돼지 서식지 from the field map enters HuntingGround")
	if pig1 == null:
		_finish()
		return
	check(gs.hunting_zone == 4 and gs.hunting_prev_zone == 0, "Entering 돼지 서식지 from the field map starts at 서식지 1 / zone 4 (zone=%d prev=%d)" % [gs.hunting_zone, gs.hunting_prev_zone])
	check(pig1.zone_id() == 4 and pig1.zone_name() == "돼지 서식지 1", "Zone 4 is 돼지 서식지 1")
	var pig_map1: Sprite2D = pig1.get_node_or_null("MapSprite") as Sprite2D
	check(pig_map1 != null and pig_map1.texture != null and pig_map1.texture.resource_path.ends_with("hunting_pig_1.png"), "돼지 서식지 1 uses hunting_pig_1.png")
	var pig_stage1: Label = _find(pig1, "StageLabel") as Label
	check(pig_stage1 != null and pig_stage1.text.contains("돼지 서식지 1") and pig_stage1.text.contains("초원 돼지우리"), "Stage label shows 돼지 서식지 1 — 초원 돼지우리 (%s)" % (pig_stage1.text if pig_stage1 != null else "<null>"))
	var pig_chat1: RichTextLabel = _find(pig1, "ChatLog") as RichTextLabel
	check(pig_chat1 != null and pig_chat1.text.contains("돼지 서식지 1"), "Chat log announces 돼지 서식지 1")
	check(pig1.blocked_rects().size() == 3, "돼지 서식지 1 has 3 block rects (barn · hay pen · trough)")
	check(pig1.is_walkable(_L(266, 420)) and not pig1.is_walkable(_L(210, 220)) and not pig1.is_walkable(_L(420, 390)) and not pig1.is_walkable(_L(110, 410)) and not pig1.is_walkable(_L(20, 20)), "돼지 서식지 1 collisions match barn · hay pen · trough · outer border")
	var pig1_town = pig1.monster_portal("to_town")
	var pig1_next = pig1.monster_portal("to_zone_5")
	check(pig1_town != null and pig1_town.actor_name == "귀환 포탈 → 마을" and pig1_town.roleplate_text() == "[귀환 포탈]", "돼지 서식지 1 has 귀환 포탈 → 마을")
	check(pig1_next != null and pig1_next.actor_name == "포탈 → 돼지 서식지 2" and pig1_next.roleplate_text() == "[필드 포탈]", "돼지 서식지 1 has 포탈 → 돼지 서식지 2")
	check(pig1.player_actor().position.distance_to(pig1_town.position) <= 180.0, "Entering 돼지 서식지 1 spawns beside the town-return portal")
	var pig1_mobs: Array = pig1.monster_actors()
	check(pig1_mobs.size() == 28, "돼지 서식지 1 spawns 28 monsters = 4× the old 7 (got %d)" % pig1_mobs.size())
	var pig1_all_basic: bool = true
	for m in pig1_mobs:
		if m.monster_type_id != "pig_pink" or m.actor_name != "분홍 돼지" or m.monster_max_hp != 250 or m.monster_named or not is_equal_approx(m.monster_scale, 0.7) or not pig1.is_walkable(m.position):
			pig1_all_basic = false
	check(pig1_all_basic, "돼지 서식지 1 spawns only basic 분홍 돼지 (Lv.12 · 150 HP · scale 0.7)")
	check(pig1.SPECIES["pig_pink"]["level"] == 5 and pig1.SPECIES["pig_spotted"]["level"] == 7 and pig1.SPECIES["pig_armor"]["level"] == 8 and pig1.SPECIES["pig_king"]["level"] == 10, "Pig line levels: 5 → 7 → 8 → named 10")
	check(pig1.SPECIES["pig_king"]["named"] == true and pig1.SPECIES["pig_king"]["max_hp"] == 620 and pig1.SPECIES["pig_king"]["exp"] == 430 and pig1.SPECIES["pig_king"]["gold"] == 255 and pig1.SPECIES["pig_king"]["scale"] == 1.55, "Named 황금 돼지: 620 HP · 430 EXP · 255 G · scale 1.55")
	# 돼지 기본 몹 처치 — EXP/골드/도감/로그
	var pig_mob = pig1_mobs[0]
	_place_player(pig1, _L(266, 420))
	pig_mob.position = (pig1.player_actor().position + Vector2(80.0, 0.0)).round()
	pig_mob.monster_hp = 1
	pig1._player_attack_cd = 0.0
	var pig_exp_before: int = _total_exp(gs, ch)
	var pig_gold_before: int = int(ch.get("gold", 0))
	var pig_pink_kills_before: int = gs.codex_kill_count("pig_pink")
	pig1._attack_monster(pig_mob)
	check(pig_mob.monster_state == "dying" and _total_exp(gs, ch) - pig_exp_before == 65, "분홍 돼지 kill grants +65 EXP")
	var pig_gold_gain: int = int(ch.get("gold", 0)) - pig_gold_before
	check(pig_gold_gain >= 34 and pig_gold_gain <= 42, "분홍 돼지 kill grants ~38 gold (got %d)" % pig_gold_gain)
	check(gs.codex_kill_count("pig_pink") == pig_pink_kills_before + 1 and pig1.kill_count_session() >= 1, "Codex records 분홍 돼지 kill")
	check(pig1.chat_history()[pig1.chat_history().size() - 1].contains("분홍 돼지 처치") or pig1.chat_history()[pig1.chat_history().size() - 2].contains("분홍 돼지 처치"), "분홍 돼지 kill is logged")
	var pig_rng := RandomNumberGenerator.new()
	pig_rng.seed = 20261224
	var pig_fur_drops: int = 0
	var pig_gear_drops: int = 0
	var pig_bad_drop: bool = false
	var pig_allowed: Array = ["pig_fur", "potion_hp"]
	for i in range(120):
		for d in pig1.roll_loot("pig_pink", pig_rng):
			var pid: String = str(d["id"])
			if pid == "pig_fur":
				pig_fur_drops += 1
			elif gs.is_equipment_item(pid):
				pig_gear_drops += 1
			elif not pig_allowed.has(pid):
				pig_bad_drop = true
	check(pig_fur_drops > 20 and not pig_bad_drop, "roll_loot(pig_pink) yields 분홍 돼지 가죽 at ~55%% and only pig_fur/potion_hp drops (%d/120)" % pig_fur_drops)
	check(pig_gear_drops == 0, "v14: regular monster pig_pink drops no equipment (boss-only gear drops · got %d)" % pig_gear_drops)

	# 4 → 5 : 포탈 이동 + 상태 유지 + 혼합 구성
	var snap_pig_travel: Dictionary = _state_snapshot(gs)
	var pig2: Node = await _take_portal(pig1, "to_zone_5")
	check(pig2 != null and pig2.name == "HuntingGround" and pig2.zone_id() == 5, "Portal 돼지 1→2 enters 돼지 서식지 2")
	if pig2 == null:
		_finish()
		return
	check(gs.hunting_zone == 5 and gs.hunting_prev_zone == 4, "Now in 돼지 서식지 2 (zone=%d prev=%d)" % [gs.hunting_zone, gs.hunting_prev_zone])
	check(pig2.zone_name() == "돼지 서식지 2" and (_find(pig2, "StageLabel") as Label).text.contains("돼지 서식지 2"), "Zone 5 is 돼지 서식지 2")
	var pig_map2: Sprite2D = pig2.get_node_or_null("MapSprite") as Sprite2D
	check(pig_map2 != null and pig_map2.texture.resource_path.ends_with("hunting_pig_2.png"), "돼지 서식지 2 uses hunting_pig_2.png")
	var pig2_from = pig2.monster_portal("to_zone_4")
	var pig2_to = pig2.monster_portal("to_zone_6")
	check(pig2_from != null and pig2_from.actor_name == "포탈 → 돼지 서식지 1" and pig2_to != null and pig2_to.actor_name == "포탈 → 돼지 서식지 3", "돼지 서식지 2 portals lead to 1 and 3")
	check(pig2.player_actor().position.distance_to(pig2_from.position) <= 180.0 and pig2.is_walkable(pig2.player_actor().position), "Arriving from 돼지 1 spawns beside the portal back to 돼지 1")
	check(pig2.blocked_rects().size() == 3, "돼지 서식지 2 has 3 block rects (mud bath · field · shed)")
	check(not pig2.is_walkable(_L(267, 235)) and not pig2.is_walkable(_L(130, 388)) and not pig2.is_walkable(_L(414, 218)) and pig2.is_walkable(_L(267, 430)), "돼지 서식지 2 collisions match mud bath · fenced field · shed")
	var pig2_types: Dictionary = {}
	var pig2_hp_ok: bool = true
	for m in pig2.monster_actors():
		pig2_types[m.monster_type_id] = int(pig2_types.get(m.monster_type_id, 0)) + 1
		var sp: Dictionary = pig2.SPECIES[m.monster_type_id]
		if m.monster_hp != int(sp["max_hp"]) or m.monster_max_hp != int(sp["max_hp"]) or not pig2.is_walkable(m.position):
			pig2_hp_ok = false
	check(pig2.monster_actors().size() == 32 and int(pig2_types.get("pig_pink", 0)) == 8 and int(pig2_types.get("pig_spotted", 0)) == 24, "돼지 서식지 2 mix ×4: 분홍 8 · 점박이 24 (%s)" % str(pig2_types))
	check(pig2_hp_ok, "돼지 서식지 2 monsters spawn with species max HP on walkable tiles")
	check(_state_snapshot(gs) == snap_pig_travel, "HP/EXP/gold/inventory/codex persist across 돼지 1→2")
	# 점박이 돼지 처치
	var spotted_mob = null
	for m in pig2.monster_actors():
		if m.monster_type_id == "pig_spotted":
			spotted_mob = m
			break
	check(spotted_mob != null, "돼지 서식지 2 contains 점박이 돼지")
	_place_player(pig2, _L(267, 430))
	spotted_mob.position = (pig2.player_actor().position + Vector2(80.0, 0.0)).round()
	spotted_mob.monster_hp = 1
	pig2._player_attack_cd = 0.0
	var spotted_exp_before: int = _total_exp(gs, ch)
	pig2._attack_monster(spotted_mob)
	check(_total_exp(gs, ch) - spotted_exp_before == 80 and gs.codex_kill_count("pig_spotted") == 1, "점박이 돼지 kill grants +80 EXP and registers in codex")

	# 5 → 6 : 최상위 서식지 + 네임드 황금 돼지
	var snap_pig_zone2: Dictionary = _state_snapshot(gs)
	var pig3: Node = await _take_portal(pig2, "to_zone_6")
	check(pig3 != null and pig3.name == "HuntingGround" and pig3.zone_id() == 6, "Portal 돼지 2→3 enters 돼지 서식지 3")
	if pig3 == null:
		_finish()
		return
	check(gs.hunting_zone == 6 and gs.hunting_prev_zone == 5 and pig3.zone_name() == "돼지 서식지 3", "Now in 돼지 서식지 3 (zone 6 prev 5)")
	var pig_map3: Sprite2D = pig3.get_node_or_null("MapSprite") as Sprite2D
	check(pig_map3 != null and pig_map3.texture.resource_path.ends_with("hunting_pig_3.png"), "돼지 서식지 3 uses hunting_pig_3.png")
	var pig3_from = pig3.monster_portal("to_zone_5")
	var pig3_town = pig3.monster_portal("to_town")
	check(pig3_from != null and pig3_from.actor_name == "포탈 → 돼지 서식지 2" and pig3_town != null and pig3_town.actor_name == "귀환 포탈 → 마을", "돼지 서식지 3 has portals to 2 and 마을")
	check(pig3.player_actor().position.distance_to(pig3_from.position) <= 180.0, "Arriving from 돼지 2 spawns beside the portal back to 돼지 2")
	check(pig3.blocked_rects().size() == 3 and not pig3.is_walkable(_L(266, 250)) and not pig3.is_walkable(_L(102, 379)) and not pig3.is_walkable(_L(421, 103)), "돼지 서식지 3 collisions match royal pavilion · trough · hay tower")
	check(pig3.is_walkable(_L(115, 240)) and pig3.is_walkable(_L(420, 240)) and pig3.is_walkable(_L(266, 400)), "돼지 서식지 3 ring around the pavilion is walkable")
	var pig3_armor: int = 0
	var pig3_kings: Array = []
	for m in pig3.monster_actors():
		if m.monster_type_id == "pig_armor":
			pig3_armor += 1
		elif m.monster_type_id == "pig_king":
			pig3_kings.append(m)
	check(pig3.monster_actors().size() == 25 and pig3_armor == 24 and pig3_kings.size() == 1, "돼지 서식지 3 spawns 24 흙갑옷 돼지 (4×6) + 1 named 황금 돼지")
	var pig_king = pig3_kings[0]
	check(pig_king.actor_name == "황금 돼지" and pig_king.monster_named and pig_king.monster_type_id == "pig_king" and is_equal_approx(pig_king.monster_scale, 1.55 * 0.7), "Named pig is 황금 돼지 with scale 1.55×0.7")
	check(pig_king.monster_max_hp == 620 and pig_king.monster_hp == 620 and pig_king.position.distance_to(_L(266, 122)) <= 8.0 and pig3.is_walkable(pig_king.position), "황금 돼지 guards the north royal yard with 620 HP")
	check(_state_snapshot(gs) == snap_pig_zone2, "HP/EXP/gold/inventory/codex persist across 돼지 2→3")
	# 네임드 황금 돼지 처치
	_place_player(pig3, pig_king.position + Vector2(-100.0, 0.0))
	check(pig3.is_walkable(pig3.player_actor().position), "Player can stand beside 황금 돼지")
	pig_king.monster_hp = 1
	pig3._player_attack_cd = 0.0
	var pig_king_exp_before: int = _total_exp(gs, ch)
	var pig_king_gold_before: int = int(ch.get("gold", 0))
	var golden_before: int = _inventory_count(gs, "golden_piggy")
	var mud_before: int = _inventory_count(gs, "pig_mud_plate")
	pig3._attack_monster(pig_king)
	check(pig_king.monster_state == "dying" and _total_exp(gs, ch) - pig_king_exp_before == 430, "황금 돼지 kill grants +430 EXP")
	var pig_king_gold_gain: int = int(ch.get("gold", 0)) - pig_king_gold_before
	check(pig_king_gold_gain >= 230 and pig_king_gold_gain <= 281, "황금 돼지 grants ~255 gold (got %d)" % pig_king_gold_gain)
	check(gs.codex_kill_count("pig_king") == 1 and _inventory_count(gs, "golden_piggy") == golden_before + 1 and _inventory_count(gs, "pig_mud_plate") == mud_before + 2, "황금 돼지 guarantees 황금 저금통 조각 + 2 흙갑옷 조각 and codex entry")
	check(is_equal_approx(pig_king.monster_respawn_timer, pig3.NAMED_RESPAWN_TIME), "Named pig respawns after 20s (got %.1f)" % pig_king.monster_respawn_timer)
	check(pig3.chat_history()[pig3.chat_history().size() - 1].contains("황금 돼지 처치") or pig3.chat_history()[pig3.chat_history().size() - 2].contains("황금 돼지 처치"), "황금 돼지 kill is logged")
	var snap_pig_after: Dictionary = _state_snapshot(gs)

	# 돼지 서식지 3 → 마을 귀환 + 재입장 (항상 1번부터)
	var town_pig: Node = await _take_portal(pig3, "to_town")
	check(town_pig != null and town_pig.name == "Town" and gs.hunting_zone == 1 and gs.hunting_prev_zone == 0, "돼지 서식지 3 귀환 포탈 returns to Town and resets hunting zone")
	check(_state_snapshot(gs) == snap_pig_after, "State persists across 돼지 3→마을")
	var pig_reentry: Node = await _enter_region_from_town(town_pig, "pig")
	check(pig_reentry != null and pig_reentry.zone_id() == 4 and gs.hunting_prev_zone == 0 and pig_reentry.player_actor().position.distance_to(pig_reentry.monster_portal("to_town").position) <= 180.0, "Re-entering 돼지 서식지 from the field map always starts at 서식지 1")
	# 4→5→6→5→4 왕복과 상태 유지
	var pig_p2: Node = await _take_portal(pig_reentry, "to_zone_5")
	check(pig_p2 != null and pig_p2.zone_id() == 5 and gs.hunting_prev_zone == 4 and _state_snapshot(gs) == snap_pig_after, "돼지 4→5 roundtrip keeps state")
	var pig_p3: Node = await _take_portal(pig_p2, "to_zone_6")
	check(pig_p3 != null and pig_p3.zone_id() == 6 and gs.hunting_prev_zone == 5 and _state_snapshot(gs) == snap_pig_after, "돼지 5→6 roundtrip keeps state")
	var pig_back5: Node = await _take_portal(pig_p3, "to_zone_5")
	check(pig_back5 != null and pig_back5.zone_id() == 5 and gs.hunting_prev_zone == 6 and pig_back5.player_actor().position.distance_to(pig_back5.monster_portal("to_zone_6").position) <= 190.0 and _state_snapshot(gs) == snap_pig_after, "돼지 6→5 returns and spawns beside the zone-6 portal")
	var pig_back4: Node = await _take_portal(pig_back5, "to_zone_4")
	check(pig_back4 != null and pig_back4.zone_id() == 4 and gs.hunting_prev_zone == 5 and pig_back4.player_actor().position.distance_to(pig_back4.monster_portal("to_zone_5").position) <= 180.0 and _state_snapshot(gs) == snap_pig_after, "돼지 5→4 returns and spawns beside the zone-5 portal")
	var town_pig2: Node = await _take_portal(pig_back4, "to_town")
	check(town_pig2 != null and town_pig2.name == "Town" and gs.hunting_zone == 1 and gs.hunting_prev_zone == 0 and _state_snapshot(gs) == snap_pig_after, "돼지 서식지 1 귀환 포탈 returns to Town and preserves state")

	# =====================================================================
	# 13) 멧돼지 서식지 (Lv.10~15) — 필드맵 입장 · 1↔2↔3 · 진화·네임드·전투/드랍/도감
	# =====================================================================
	var boar1: Node = await _enter_region_from_town(town_pig2, "boar")
	check(boar1 != null and boar1.name == "HuntingGround", "Selecting 멧돼지 서식지 from the field map enters HuntingGround")
	if boar1 == null:
		_finish()
		return
	check(gs.hunting_zone == 7 and gs.hunting_prev_zone == 0 and boar1.zone_id() == 7 and boar1.zone_name() == "멧돼지 서식지 1", "Entering 멧돼지 서식지 starts at 멧돼지 서식지 1 / zone 7")
	var boar_map1: Sprite2D = boar1.get_node_or_null("MapSprite") as Sprite2D
	check(boar_map1 != null and boar_map1.texture.resource_path.ends_with("hunting_boar_1.png"), "멧돼지 서식지 1 uses hunting_boar_1.png")
	check((_find(boar1, "StageLabel") as Label).text.contains("멧돼지 서식지 1") and (_find(boar1, "ChatLog") as RichTextLabel).text.contains("멧돼지 서식지 1"), "멧돼지 서식지 1 HUD stage label and chat log update")
	var boar1_town = boar1.monster_portal("to_town")
	var boar1_next = boar1.monster_portal("to_zone_8")
	check(boar1_town != null and boar1_town.actor_name == "귀환 포탈 → 마을" and boar1_next != null and boar1_next.actor_name == "포탈 → 멧돼지 서식지 2", "멧돼지 서식지 1 portals lead to 마을 and 멧돼지 서식지 2")
	check(boar1.player_actor().position.distance_to(boar1_town.position) <= 180.0, "Entering 멧돼지 서식지 1 spawns beside the town-return portal")
	check(boar1.blocked_rects().size() == 3 and not boar1.is_walkable(_L(250, 240)) and not boar1.is_walkable(_L(420, 384)) and not boar1.is_walkable(_L(108, 408)) and not boar1.is_walkable(_L(20, 20)), "멧돼지 서식지 1 collisions match dry mound · rockpile · puddle · border")
	var boar1_mobs: Array = boar1.monster_actors()
	var boar1_all_basic: bool = true
	for m in boar1_mobs:
		if m.monster_type_id != "boar_basic" or m.actor_name != "멧돼지" or m.monster_max_hp != 420 or m.monster_named or not boar1.is_walkable(m.position):
			boar1_all_basic = false
	check(boar1_mobs.size() == 28 and boar1_all_basic, "멧돼지 서식지 1 spawns 28 basic 멧돼지 = 4× the old 7 (Lv.20 · 240 HP)")
	check(boar1.SPECIES["boar_basic"]["level"] == 10 and boar1.SPECIES["boar_tusk"]["level"] == 12 and boar1.SPECIES["boar_armor"]["level"] == 13 and boar1.SPECIES["boar_king"]["level"] == 15, "Boar line levels: 10 → 12 → 13 → named 15")
	check(boar1.SPECIES["boar_king"]["named"] == true and boar1.SPECIES["boar_king"]["max_hp"] == 980 and boar1.SPECIES["boar_king"]["exp"] == 765 and boar1.SPECIES["boar_king"]["gold"] == 370 and boar1.SPECIES["boar_king"]["scale"] == 1.55, "Named 대왕 멧돼지: 980 HP · 765 EXP · 370 G · scale 1.55")
	# 기본 멧돼지 처치
	var boar_mob = boar1_mobs[0]
	_place_player(boar1, _L(266, 430))
	boar_mob.position = (boar1.player_actor().position + Vector2(80.0, 0.0)).round()
	boar_mob.monster_hp = 1
	boar1._player_attack_cd = 0.0
	var boar_exp_before: int = _total_exp(gs, ch)
	var boar_gold_before: int = int(ch.get("gold", 0))
	boar1._attack_monster(boar_mob)
	check(boar_mob.monster_state == "dying" and _total_exp(gs, ch) - boar_exp_before == 110, "멧돼지 kill grants +110 EXP")
	var boar_gold_gain: int = int(ch.get("gold", 0)) - boar_gold_before
	check(boar_gold_gain >= 77 and boar_gold_gain <= 94, "멧돼지 kill grants ~85 gold (got %d)" % boar_gold_gain)
	check(gs.codex_kill_count("boar_basic") == 1 and (boar1.chat_history()[boar1.chat_history().size() - 1].contains("멧돼지 처치") or boar1.chat_history()[boar1.chat_history().size() - 2].contains("멧돼지 처치")), "멧돼지 kill registers in codex and combat log")
	var boar_rng := RandomNumberGenerator.new()
	boar_rng.seed = 20261225
	var bristle_drops: int = 0
	var boar_gear_drops: int = 0
	var boar_bad_drop: bool = false
	var boar_allowed: Array = ["boar_bristle", "potion_hp"]
	for i in range(120):
		for d in boar1.roll_loot("boar_basic", boar_rng):
			var bid: String = str(d["id"])
			if bid == "boar_bristle":
				bristle_drops += 1
			elif gs.is_equipment_item(bid):
				boar_gear_drops += 1
			elif not boar_allowed.has(bid):
				boar_bad_drop = true
	check(bristle_drops > 20 and not boar_bad_drop, "roll_loot(boar_basic) yields 단단한 멧돼지 털 at ~55%% and only boar_bristle/potion_hp drops (%d/120)" % bristle_drops)
	check(boar_gear_drops == 0, "v14: regular monster boar_basic drops no equipment (boss-only gear drops · got %d)" % boar_gear_drops)

	# 7 → 8
	var snap_boar_travel: Dictionary = _state_snapshot(gs)
	var boar2: Node = await _take_portal(boar1, "to_zone_8")
	check(boar2 != null and boar2.name == "HuntingGround" and boar2.zone_id() == 8 and gs.hunting_prev_zone == 7, "Portal 멧돼지 1→2 enters 멧돼지 서식지 2")
	if boar2 == null:
		_finish()
		return
	check(gs.hunting_zone == 8 and boar2.zone_name() == "멧돼지 서식지 2" and (_find(boar2, "StageLabel") as Label).text.contains("멧돼지 서식지 2"), "Zone 8 is 멧돼지 서식지 2")
	var boar_map2: Sprite2D = boar2.get_node_or_null("MapSprite") as Sprite2D
	check(boar_map2 != null and boar_map2.texture.resource_path.ends_with("hunting_boar_2.png"), "멧돼지 서식지 2 uses hunting_boar_2.png")
	var boar2_from = boar2.monster_portal("to_zone_7")
	var boar2_to = boar2.monster_portal("to_zone_9")
	check(boar2_from != null and boar2_from.actor_name == "포탈 → 멧돼지 서식지 1" and boar2_to != null and boar2_to.actor_name == "포탈 → 멧돼지 서식지 3", "멧돼지 서식지 2 portals lead to 1 and 3")
	check(boar2.player_actor().position.distance_to(boar2_from.position) <= 180.0 and boar2.is_walkable(boar2.player_actor().position), "Arriving from 멧돼지 1 spawns beside the portal back to 멧돼지 1")
	check(boar2.blocked_rects().size() == 3 and not boar2.is_walkable(_L(267, 235)) and not boar2.is_walkable(_L(130, 378)) and not boar2.is_walkable(_L(427, 98)) and boar2.is_walkable(_L(267, 430)), "멧돼지 서식지 2 collisions match canyon ridge · thorns · NE boulder")
	var boar2_types: Dictionary = {}
	for m in boar2.monster_actors():
		boar2_types[m.monster_type_id] = int(boar2_types.get(m.monster_type_id, 0)) + 1
	check(boar2.monster_actors().size() == 32 and int(boar2_types.get("boar_basic", 0)) == 8 and int(boar2_types.get("boar_tusk", 0)) == 24, "멧돼지 서식지 2 mix ×4: 멧돼지 8 · 엄니 멧돼지 24 (%s)" % str(boar2_types))
	check(_state_snapshot(gs) == snap_boar_travel, "HP/EXP/gold/inventory/codex persist across 멧돼지 1→2")
	# 엄니 멧돼지 처치
	var tusk_mob = null
	for m in boar2.monster_actors():
		if m.monster_type_id == "boar_tusk":
			tusk_mob = m
			break
	check(tusk_mob != null, "멧돼지 서식지 2 contains 엄니 멧돼지")
	_place_player(boar2, _L(266, 440))
	tusk_mob.position = (boar2.player_actor().position + Vector2(80.0, 0.0)).round()
	tusk_mob.monster_hp = 1
	boar2._player_attack_cd = 0.0
	var tusk_exp_before: int = _total_exp(gs, ch)
	boar2._attack_monster(tusk_mob)
	check(_total_exp(gs, ch) - tusk_exp_before == 135 and gs.codex_kill_count("boar_tusk") == 1, "엄니 멧돼지 kill grants +135 EXP and registers in codex")

	# 8 → 9
	var snap_boar_zone2: Dictionary = _state_snapshot(gs)
	var boar3: Node = await _take_portal(boar2, "to_zone_9")
	check(boar3 != null and boar3.name == "HuntingGround" and boar3.zone_id() == 9 and gs.hunting_prev_zone == 8, "Portal 멧돼지 2→3 enters 멧돼지 서식지 3")
	if boar3 == null:
		_finish()
		return
	check(gs.hunting_zone == 9 and boar3.zone_name() == "멧돼지 서식지 3" and (_find(boar3, "StageLabel") as Label).text.contains("멧돼지 서식지 3"), "Zone 9 is 멧돼지 서식지 3")
	var boar_map3: Sprite2D = boar3.get_node_or_null("MapSprite") as Sprite2D
	check(boar_map3 != null and boar_map3.texture.resource_path.ends_with("hunting_boar_3.png"), "멧돼지 서식지 3 uses hunting_boar_3.png")
	var boar3_from = boar3.monster_portal("to_zone_8")
	var boar3_town = boar3.monster_portal("to_town")
	check(boar3_from != null and boar3_from.actor_name == "포탈 → 멧돼지 서식지 2" and boar3_town != null and boar3_town.actor_name == "귀환 포탈 → 마을", "멧돼지 서식지 3 has portals to 2 and 마을")
	check(boar3.player_actor().position.distance_to(boar3_from.position) <= 180.0, "Arriving from 멧돼지 2 spawns beside the portal back to 멧돼지 2")
	check(boar3.blocked_rects().size() == 3 and not boar3.is_walkable(_L(266, 250)) and not boar3.is_walkable(_L(96, 396)) and not boar3.is_walkable(_L(422, 104)) and boar3.is_walkable(_L(115, 240)), "멧돼지 서식지 3 collisions match swamp den · SW rock · NE roots")
	var boar3_armor: int = 0
	var boar3_kings: Array = []
	for m in boar3.monster_actors():
		if m.monster_type_id == "boar_armor":
			boar3_armor += 1
		elif m.monster_type_id == "boar_king":
			boar3_kings.append(m)
	check(boar3.monster_actors().size() == 25 and boar3_armor == 24 and boar3_kings.size() == 1, "멧돼지 서식지 3 spawns 24 철갑 멧돼지 (4×6) + 1 named 대왕 멧돼지")
	var boar_king = boar3_kings[0]
	check(boar_king.actor_name == "대왕 멧돼지" and boar_king.monster_named and boar_king.monster_type_id == "boar_king" and is_equal_approx(boar_king.monster_scale, 1.55 * 0.7), "Named boar is 대왕 멧돼지 with scale 1.55×0.7")
	check(boar_king.monster_max_hp == 980 and boar_king.monster_hp == 980 and boar_king.position.distance_to(_L(266, 122)) <= 8.0 and boar3.is_walkable(boar_king.position), "대왕 멧돼지 guards the northern den with 980 HP")
	check(_state_snapshot(gs) == snap_boar_zone2, "HP/EXP/gold/inventory/codex persist across 멧돼지 2→3")
	# 네임드 대왕 멧돼지 처치
	_place_player(boar3, boar_king.position + Vector2(-100.0, 0.0))
	check(boar3.is_walkable(boar3.player_actor().position), "Player can stand beside 대왕 멧돼지")
	boar_king.monster_hp = 1
	boar3._player_attack_cd = 0.0
	var boar_king_exp_before: int = _total_exp(gs, ch)
	var boar_king_gold_before: int = int(ch.get("gold", 0))
	var king_tusk_before: int = _inventory_count(gs, "king_boar_tusk")
	var red_mane_before: int = _inventory_count(gs, "boar_red_mane")
	boar3._attack_monster(boar_king)
	check(boar_king.monster_state == "dying" and _total_exp(gs, ch) - boar_king_exp_before == 765, "대왕 멧돼지 kill grants +765 EXP")
	var boar_king_gold_gain: int = int(ch.get("gold", 0)) - boar_king_gold_before
	check(boar_king_gold_gain >= 333 and boar_king_gold_gain <= 407, "대왕 멧돼지 grants ~370 gold (got %d)" % boar_king_gold_gain)
	check(gs.codex_kill_count("boar_king") == 1 and _inventory_count(gs, "king_boar_tusk") == king_tusk_before + 1 and _inventory_count(gs, "boar_red_mane") == red_mane_before + 2, "대왕 멧돼지 guarantees 대왕의 엄니 + 2 붉은 갈기 and codex entry")
	check(is_equal_approx(boar_king.monster_respawn_timer, boar3.NAMED_RESPAWN_TIME), "Named boar respawns after 20s (got %.1f)" % boar_king.monster_respawn_timer)
	check(boar3.chat_history()[boar3.chat_history().size() - 1].contains("대왕 멧돼지 처치") or boar3.chat_history()[boar3.chat_history().size() - 2].contains("대왕 멧돼지 처치"), "대왕 멧돼지 kill is logged")
	var snap_boar_after: Dictionary = _state_snapshot(gs)

	# 멧돼지 서식지 3 → 마을 귀환 + 재입장 · 왕복
	var town_boar: Node = await _take_portal(boar3, "to_town")
	check(town_boar != null and town_boar.name == "Town" and gs.hunting_zone == 1 and gs.hunting_prev_zone == 0 and _state_snapshot(gs) == snap_boar_after, "멧돼지 서식지 3 귀환 포탈 returns to Town and preserves state")
	var boar_reentry: Node = await _enter_region_from_town(town_boar, "boar")
	check(boar_reentry != null and boar_reentry.zone_id() == 7 and gs.hunting_prev_zone == 0 and boar_reentry.player_actor().position.distance_to(boar_reentry.monster_portal("to_town").position) <= 180.0, "Re-entering 멧돼지 서식지 from the field map always starts at 서식지 1")
	var boar_r2: Node = await _take_portal(boar_reentry, "to_zone_8")
	check(boar_r2 != null and boar_r2.zone_id() == 8 and gs.hunting_prev_zone == 7 and _state_snapshot(gs) == snap_boar_after, "멧돼지 7→8 roundtrip keeps state")
	var boar_r3: Node = await _take_portal(boar_r2, "to_zone_9")
	check(boar_r3 != null and boar_r3.zone_id() == 9 and gs.hunting_prev_zone == 8 and _state_snapshot(gs) == snap_boar_after, "멧돼지 8→9 roundtrip keeps state")
	var boar_r8: Node = await _take_portal(boar_r3, "to_zone_8")
	check(boar_r8 != null and boar_r8.zone_id() == 8 and gs.hunting_prev_zone == 9 and boar_r8.player_actor().position.distance_to(boar_r8.monster_portal("to_zone_9").position) <= 190.0 and _state_snapshot(gs) == snap_boar_after, "멧돼지 9→8 returns and spawns beside the zone-9 portal")
	var boar_r7: Node = await _take_portal(boar_r8, "to_zone_7")
	check(boar_r7 != null and boar_r7.zone_id() == 7 and gs.hunting_prev_zone == 8 and boar_r7.player_actor().position.distance_to(boar_r7.monster_portal("to_zone_8").position) <= 180.0 and _state_snapshot(gs) == snap_boar_after, "멧돼지 8→7 returns and spawns beside the zone-8 portal")
	var town_boar2: Node = await _take_portal(boar_r7, "to_town")
	check(town_boar2 != null and town_boar2.name == "Town" and _state_snapshot(gs) == snap_boar_after, "멧돼지 서식지 1 귀환 포탈 returns to Town and preserves state")

	# =====================================================================
	# 14) 통합 도감 — 세 서식지 몬스터 처치 수가 한 화면에 기록된다
	# =====================================================================
	var final_hunt: Node = await _enter_region_from_town(town_boar2, "slime")
	if final_hunt != null and final_hunt.name == "HuntingGround":
		final_hunt.set_process(false)
		await _tap_control(_find(final_hunt, "MenuButton") as Control)
		await _wait(2)
		await _tap_control(_find(final_hunt, "MenuTab_codex") as Control)
		await _wait(2)
		var codex_expect: Dictionary = {"slime_green": 2, "slime_king": 1, "pig_pink": 1, "pig_spotted": 1, "pig_king": 1, "boar_basic": 1, "boar_tusk": 1, "boar_king": 1}
		var codex_counts_ok: bool = true
		for sid in codex_expect:
			var lbl: Label = _find(final_hunt, "CodexKills_" + str(sid)) as Label
			if lbl == null or not lbl.text.contains("처치 %d마리" % int(codex_expect[sid])) or not lbl.text.contains("등록"):
				codex_counts_ok = false
		check(codex_counts_ok, "Unified codex shows kill counts for slime, pig and boar regions together")
	else:
		check(false, "Could re-enter slime habitat to open the unified codex")

	# =====================================================================
	# 15) 멀티터치(사냥터) · 직업별 원거리 공격/공격속도/공격모션 · 0.7× 스케일
	# =====================================================================
	# --- 15-a) 조이스틱을 잡은 채 둘째 손가락으로 공격/타겟/자동사냥/메뉴/포탈 ---
	gs.enter_game(0)
	var mt: Node = await _open_hunting_fresh(gs, 1)
	check(mt != null and mt.name == "HuntingGround", "Fresh HuntingGround opened for multi-touch checks")
	mt.set_process(false)
	var mt_joystick = _find(mt, "Joystick")
	var mt_attack: Button = _find(mt, "AttackButton") as Button
	var mt_target: Button = _find(mt, "TargetButton") as Button
	var mt_auto: Button = _find(mt, "AutoHuntButton") as Button
	var mt_menu: Button = _find(mt, "MenuButton") as Button
	var mt_player = mt.player_actor()
	_freeze_monsters(mt, [])
	var mt_stick_origin := Vector2(150.0, 920.0)
	var mt_stick_drag := Vector2(210.0, 920.0)
	_touch_down(0, mt_stick_origin)
	await _wait(2)
	_touch_drag(0, mt_stick_drag, Vector2(60.0, 0.0))
	await _wait(2)
	check(mt_joystick.active and mt_joystick._touch_index == 0 and mt_joystick.direction == Vector2(1, 0), "Hunting joystick is held by finger 0 (direction right)")
	var mt_pos0: Vector2 = mt_player.position
	mt.set_process(true)
	await _wait(3)
	mt.set_process(false)
	check(mt_player.position.x > mt_pos0.x, "Holding the joystick walks the player in the hunting ground")
	# 🎯 타겟 — 둘째 손가락
	var tgt_center: Vector2 = mt_target.get_global_rect().get_center()
	_touch_down(1, tgt_center)
	await _wait(2)
	_touch_up(1, tgt_center)
	await _wait(2)
	check(mt.target_actor() != null and mt.target_actor().is_targeted, "Second-finger tap on 🎯 타겟 selects a monster while the joystick is held")
	check(mt_joystick.active and mt_joystick._touch_index == 0 and mt_joystick.direction == Vector2(1, 0), "Joystick stays held after the second-finger 타겟 tap")
	# 🤖 자동사냥 — 둘째 손가락 토글
	var auto_center: Vector2 = mt_auto.get_global_rect().get_center()
	_touch_down(1, auto_center)
	await _wait(2)
	_touch_up(1, auto_center)
	await _wait(2)
	check(mt.is_auto_hunting(), "Second-finger tap on 🤖 자동사냥 toggles it ON while the joystick is held")
	_touch_down(1, auto_center)
	await _wait(2)
	_touch_up(1, auto_center)
	await _wait(2)
	check(not mt.is_auto_hunting(), "Second-finger tap on 🤖 자동사냥 toggles it OFF again")
	# ⚔️ 공격 — 근접 사거리에 둔 몬스터를 둘째 손가락으로 공격
	var mt_mob = mt.monster_actors()[0]
	_freeze_monsters(mt, [mt_mob])
	mt_mob.monster_max_hp = 500
	mt_mob.monster_hp = 500
	mt_mob.monster_aggro = 0.0
	mt_player.position = _L(150, 420)
	mt_mob.position = (mt_player.position + Vector2(80.0, 0.0)).round()
	mt.clear_target()
	mt._player_attack_cd = 0.0
	mt._update_camera()
	await _wait(2)
	var atk_center: Vector2 = mt_attack.get_global_rect().get_center()
	_touch_down(1, atk_center)
	await _wait(2)
	_touch_up(1, atk_center)
	await _wait(2)
	check(mt.target_actor() == mt_mob and mt_mob.monster_hp < 500, "Second-finger tap on ⚔️ 공격 attacks the nearest monster while the joystick is held")
	check(mt_player.is_attack_motion_active() and mt_player.attack_motion_style() == "melee", "Warrior attack starts the melee sword-swing motion")
	check(is_equal_approx(mt._player_attack_cd, 1.2) and is_equal_approx(mt.player_attack_interval(), 1.2) and mt.player_attack_range() == 125.0, "Warrior attack interval 1.2s -> cooldown 1.2s, melee range 125px")
	check(is_equal_approx(mt._player_attack_cd, 1.2) and mt._player_attack_cd > 1.15 and mt._player_attack_cd < 1.25, "Warrior attack cooldown is 1.2s (%.3f)" % mt._player_attack_cd)
	# ☰ 메뉴 — 둘째 손가락으로 열면 잡고 있던 조이스틱이 해제된다
	var menu_center: Vector2 = mt_menu.get_global_rect().get_center()
	_touch_down(1, menu_center)
	await _wait(2)
	_touch_up(1, menu_center)
	await _wait(2)
	check((_find(mt, "MenuModal") as Control).visible, "Second-finger tap on ☰ 메뉴 opens the menu while the joystick is held")
	check(not mt_joystick.active, "Opening the menu resets the held joystick")
	_touch_up(0, mt_stick_drag)
	await _wait(2)
	await _tap_control(_find(mt, "MenuCloseButton") as Control)
	# 포탈 — 조이스틱으로 이동 중 둘째 손가락으로 사거리 안 포탈을 탭하면 바로 다음 맵으로 이동
	var mt_portal = mt.monster_portal("to_zone_2")
	check(mt_portal != null, "Zone 1 field portal exists for the multi-touch portal tap")
	mt.clear_target()
	mt_player.position = (mt_portal.position + Vector2(0.0, 140.0)).round()
	mt_player.set_walking(false)
	mt._update_camera()
	await _wait(3)
	_touch_down(0, mt_stick_origin)
	await _wait(2)
	_touch_drag(0, mt_stick_drag, Vector2(60.0, 0.0))
	await _wait(2)
	check(mt_joystick.active and mt_joystick.direction == Vector2(1, 0), "Finger 0 is moving the player right before the portal tap")
	_step(mt, 0.04, 1)
	mt._update_camera()
	await _wait(2)
	var mt_portal_screen: Vector2 = _actor_screen_pos(mt_portal)
	check(mt_player.position.distance_to(mt_portal.position) <= mt.INTERACT_RANGE, "Player is in portal interact range while moving (%.0f <= %.0f)" % [mt_player.position.distance_to(mt_portal.position), mt.INTERACT_RANGE])
	_touch_down(1, mt_portal_screen)
	await _wait(2)
	_touch_up(1, mt_portal_screen)
	await _wait(2)
	check(mt._transitioning, "Second-finger portal tap while moving with the joystick starts the zone transition")
	check(not mt_joystick.active, "Portal transition resets the held joystick")
	_touch_up(0, mt_stick_drag)
	await _wait_seconds(0.5)
	await _wait(4)
	mt = current_scene
	check(mt != null and mt.name == "HuntingGround" and gs.hunting_zone == 2 and gs.hunting_prev_zone == 1, "Portal tap while moving lands in 슬라임 서식지 2 (zone=%d)" % gs.hunting_zone)
	if mt != null:
		mt.set_process(false)

	# --- 15-b) 레인저(궁수) — 활 화살 원거리 공격 (~360px) · 1.7초/공격 · 활 모션 ---
	var ranger_stats := {"str": 7, "vit": 7, "int": 7, "dex": 12, "mp": 7, "luk": 7}
	check(gs.create_character(1, "하린", "female", "ranger", "ponytail", "black", ranger_stats), "GameSession ranger character created in slot 1")
	gs.enter_game(1)
	var hr: Node = await _open_hunting_fresh(gs, 1)
	hr.set_process(false)
	check(hr.player_attack_style() == "bow" and hr.player_attack_range() == 360.0, "Ranger uses bow style with 360px ranged range")
	check(is_equal_approx(hr.player_attack_interval(), 1.7) and is_equal_approx(hr.player_attack_cooldown(), 1.7), "Ranger attack interval 1.7s -> cooldown 1.7s (%.4f)" % hr.player_attack_cooldown())
	var hr_mob = hr.monster_actors()[0]
	_freeze_monsters(hr, [hr_mob])
	hr_mob.monster_max_hp = 500
	hr_mob.monster_hp = 500
	hr_mob.monster_aggro = 0.0
	_place_player(hr, _L(150, 420))
	hr_mob.position = (hr.player_actor().position + Vector2(300.0, 0.0)).round()
	check(hr.is_walkable(hr_mob.position), "Ranger test target 300px away is walkable")
	hr.clear_target()
	hr._player_attack_cd = 0.0
	var hr_start_pos: Vector2 = hr.player_actor().position
	hr.fx_layer().clear_all()
	var hr_fired: bool = hr._attack_monster(hr_mob)
	check(hr_fired, "Ranger fires from 300px without walking into melee")
	check(hr.player_actor().position == hr_start_pos, "Ranger stays at ranged distance (no melee approach)")
	check(hr_mob.monster_hp == 500, "Arrow damage is applied on impact, not at launch")
	check(hr.fx_layer().projectile_count() == 1 and hr.fx_layer().projectile_kinds().has("arrow"), "Ranger launched a visible arrow projectile")
	check(hr.player_actor().is_attack_motion_active() and hr.player_actor().attack_motion_style() == "bow", "Ranger attack starts the bow-draw/fire motion")
	check(is_equal_approx(hr._player_attack_cd, 1.7), "Ranger cooldown set to 1.7s")
	check(not hr._attack_monster(hr_mob), "Ranger attack rejected while on cooldown")
	hr._player_attack_cd = 0.0
	for i in range(12):
		hr.fx_layer()._process(0.05)
		if hr_mob.monster_hp < 500:
			break
	check(hr_mob.monster_hp < 500, "Arrow reaches the slime and deals damage on impact (hp %d)" % hr_mob.monster_hp)
	check(hr.fx_layer().projectile_count() == 0 and hr.fx_layer().burst_count() > 0, "Arrow impact consumes the projectile and spawns an impact burst")
	hr_mob.monster_hp = 500
	hr._player_attack_cd = 0.0
	hr_mob.position = (hr.player_actor().position + Vector2(500.0, 0.0)).round()
	check(not hr._attack_monster(hr_mob), "Ranger cannot attack beyond 360px range")
	hr.fx_layer().clear_all()
	hr_mob.monster_hp = 500
	hr_mob.monster_aggro = 0.0
	_place_player(hr, _L(150, 420))
	hr_mob.position = (hr.player_actor().position + Vector2(340.0, 0.0)).round()
	hr.clear_target()
	hr._player_attack_cd = 0.0
	hr._set_auto_hunt(true)
	var hr_auto_shot: bool = false
	for i in range(40):
		_step(hr, 0.05, 1)
		hr.fx_layer()._process(0.05)
		if hr_mob.monster_hp < 500:
			hr_auto_shot = true
			break
	check(hr_auto_shot, "Ranger auto-hunt shoots arrows and damages the slime (hp %d)" % hr_mob.monster_hp)
	check(hr.player_actor().position.distance_to(hr_mob.position) >= 200.0, "Ranger auto-hunt stops at range instead of walking into melee (dist %.0f)" % hr.player_actor().position.distance_to(hr_mob.position))
	hr._set_auto_hunt(false)

	# --- 15-c) 메이지(법사) — 매직미사일 원거리 공격 · 2.2초/공격 · 지팡이 시전 모션 ---
	var mage_stats := {"str": 7, "vit": 7, "int": 12, "dex": 7, "mp": 7, "luk": 7}
	check(gs.create_character(2, "도니", "female", "mage", "wave", "white", mage_stats), "GameSession mage character created in slot 2")
	gs.enter_game(2)
	var hm: Node = await _open_hunting_fresh(gs, 1)
	hm.set_process(false)
	check(hm.player_attack_style() == "magic" and hm.player_attack_range() == 360.0, "Mage uses magic style with 360px ranged range")
	check(is_equal_approx(hm.player_attack_interval(), 2.2) and is_equal_approx(hm.player_attack_cooldown(), 2.2), "Mage attack interval 2.2s -> cooldown 2.2s (%.4f)" % hm.player_attack_cooldown())
	var hm_mob = hm.monster_actors()[0]
	_freeze_monsters(hm, [hm_mob])
	hm_mob.monster_max_hp = 500
	hm_mob.monster_hp = 500
	hm_mob.monster_aggro = 0.0
	_place_player(hm, _L(150, 420))
	hm_mob.position = (hm.player_actor().position + Vector2(300.0, 0.0)).round()
	hm.clear_target()
	hm._player_attack_cd = 0.0
	hm.fx_layer().clear_all()
	var hm_fired: bool = hm._attack_monster(hm_mob)
	check(hm_fired, "Mage fires a magic missile from 300px")
	check(hm.fx_layer().projectile_count() == 1 and hm.fx_layer().projectile_kinds().has("magic_missile"), "Mage launched a visible magic missile projectile")
	check(hm.player_actor().is_attack_motion_active() and hm.player_actor().attack_motion_style() == "magic", "Mage attack starts the staff-cast motion")
	check(is_equal_approx(hm._player_attack_cd, 2.2), "Mage cooldown set to 2.2s")
	check(hm_mob.monster_hp == 500, "Magic missile damage is applied on impact, not at launch")
	hm._player_attack_cd = 0.0
	for i in range(12):
		hm.fx_layer()._process(0.05)
		if hm_mob.monster_hp < 500:
			break
	check(hm_mob.monster_hp < 500, "Magic missile hits and deals damage (hp %d)" % hm_mob.monster_hp)
	check(hm.fx_layer().projectile_count() == 0 and hm.fx_layer().burst_count() > 0, "Magic missile impact spawns a magic burst")
	hm._player_attack_cd = 0.0
	hm_mob.monster_hp = 500
	hm._attack_monster(hm_mob)
	check(not hm._attack_monster(hm_mob), "Mage attack rejected during 2.2s cooldown")
	hm._player_attack_cd = maxf(0.0, hm._player_attack_cd - 2.2)
	check(hm._attack_monster(hm_mob), "Mage can attack again after 2.2s at 2.2s per attack")

	# =====================================================================
	# 16) 레벨업 직업 배율 확률 성장 — HP/MP 교차 배율(전사·노비스 HP 1.3×·MP 0.7× · 궁수 1.0×/1.0× · 법사 HP 0.7×·MP 1.3×)
	#     roll_stat_growth 경계값(스탯 7 → 8.1/9.1/10.1 등) · 25/50/25 분포 · gain_exp 적용 · 소수점 누적 · 세이브/로드 유지
	# =====================================================================
	# 16-a) stat 7 · 전 직업 HP/MP 배율 표 — 낮음(25%) / 그대로(50%) / 높음(25%)
	# [class, is_mp, stat, roll, expected]
	var growth_cases := [
		["warrior", false, 7, 0.0, 8.1], ["warrior", false, 7, 0.2499, 8.1], ["warrior", false, 7, 0.25, 9.1], ["warrior", false, 7, 0.5, 9.1], ["warrior", false, 7, 0.7499, 9.1], ["warrior", false, 7, 0.75, 10.1], ["warrior", false, 7, 0.9999, 10.1],
		["novice", false, 7, 0.0, 8.1], ["novice", false, 7, 0.25, 9.1], ["novice", false, 7, 0.75, 10.1],
		["ranger", false, 7, 0.0, 6.0], ["ranger", false, 7, 0.25, 7.0], ["ranger", false, 7, 0.75, 8.0],
		["mage", false, 7, 0.0, 3.9], ["mage", false, 7, 0.25, 4.9], ["mage", false, 7, 0.75, 5.9],
		["warrior", true, 7, 0.0, 3.9], ["warrior", true, 7, 0.25, 4.9], ["warrior", true, 7, 0.75, 5.9],
		["novice", true, 7, 0.0, 3.9], ["novice", true, 7, 0.25, 4.9], ["novice", true, 7, 0.75, 5.9],
		["ranger", true, 7, 0.0, 6.0], ["ranger", true, 7, 0.25, 7.0], ["ranger", true, 7, 0.75, 8.0],
		["mage", true, 7, 0.0, 8.1], ["mage", true, 7, 0.25, 9.1], ["mage", true, 7, 0.75, 10.1],
		["warrior", false, 10, 0.0, 12.0], ["warrior", false, 10, 0.5, 13.0], ["warrior", false, 10, 0.9, 14.0],
		["mage", true, 10, 0.0, 12.0], ["mage", true, 10, 0.5, 13.0], ["mage", true, 10, 0.9, 14.0],
		["mage", false, 10, 0.5, 7.0], ["warrior", true, 10, 0.5, 7.0],
		["mage", false, 1, 0.0, 0.5], ["mage", false, 1, 0.5, 0.7], ["mage", false, 1, 0.9, 1.7],
	]
	var growth_cases_ok: bool = true
	for c in growth_cases:
		var got_growth: float = gs.roll_stat_growth(int(c[2]), str(c[0]), float(c[3]), bool(c[1]))
		if not is_equal_approx(got_growth, float(c[4])):
			growth_cases_ok = false
			check(false, "roll_stat_growth(stat %d, %s, roll %.4f, mp=%s) = %.1f (expected %.1f)" % [int(c[2]), str(c[0]), float(c[3]), str(c[1]), got_growth, float(c[4])])
	check(growth_cases_ok, "roll_stat_growth stat 7: HP warrior·novice 8.1/9.1/10.1 · ranger 6/7/8 · mage 3.9/4.9/5.9 | MP warrior·novice 3.9/4.9/5.9 · ranger 6/7/8 · mage 8.1/9.1/10.1 | floor 0.5")
	check(gs.format_growth_amount(9.1) == "9.1" and gs.format_growth_amount(7.0) == "7" and gs.format_growth_amount(8.1) == "8.1" and gs.format_growth_amount(10.0) == "10", "format_growth_amount prints whole numbers as int and fractional ones as %.1f")
	var random_probe_ok: bool = true
	for probe_i in range(30):
		var probe_hp: float = gs.roll_stat_growth(7, "warrior", -1.0, false)
		var probe_mp: float = gs.roll_stat_growth(7, "mage", -1.0, true)
		if not (is_equal_approx(probe_hp, 8.1) or is_equal_approx(probe_hp, 9.1) or is_equal_approx(probe_hp, 10.1)):
			random_probe_ok = false
		if not (is_equal_approx(probe_mp, 8.1) or is_equal_approx(probe_mp, 9.1) or is_equal_approx(probe_mp, 10.1)):
			random_probe_ok = false
	check(random_probe_ok, "roll_stat_growth without explicit roll stays in warrior HP / mage MP 8.1 · 9.1 · 10.1")

	# 25/50/25 분포 — 궁수 HP(6/7/8) · 마법사 MP(8.1/9.1/10.1)
	seed(20261223)
	var low_r7: int = 0
	var mid_r7: int = 0
	var high_r7: int = 0
	for i in range(4000):
		var rolled_r7: float = gs.roll_stat_growth(7, "ranger", -1.0, false)
		if is_equal_approx(rolled_r7, 6.0):
			low_r7 += 1
		elif is_equal_approx(rolled_r7, 7.0):
			mid_r7 += 1
		elif is_equal_approx(rolled_r7, 8.0):
			high_r7 += 1
	check(low_r7 + mid_r7 + high_r7 == 4000 and low_r7 >= 850 and low_r7 <= 1150 and mid_r7 >= 1800 and mid_r7 <= 2200 and high_r7 >= 850 and high_r7 <= 1150, "Ranger HP stat 7 over 4000 rolls is 25/50/25 (6:%d 7:%d 8:%d)" % [low_r7, mid_r7, high_r7])
	var low_m7: int = 0
	var mid_m7: int = 0
	var high_m7: int = 0
	for i in range(4000):
		var rolled_m7: float = gs.roll_stat_growth(7, "mage", -1.0, true)
		if is_equal_approx(rolled_m7, 8.1):
			low_m7 += 1
		elif is_equal_approx(rolled_m7, 9.1):
			mid_m7 += 1
		elif is_equal_approx(rolled_m7, 10.1):
			high_m7 += 1
	check(low_m7 + mid_m7 + high_m7 == 4000 and low_m7 >= 850 and low_m7 <= 1150 and mid_m7 >= 1800 and mid_m7 <= 2200 and high_m7 >= 850 and high_m7 <= 1150, "Mage MP stat 7 over 4000 rolls is 25/50/25 (8.1:%d 9.1:%d 10.1:%d)" % [low_m7, mid_m7, high_m7])

	# 16-b) gain_exp — 활성 슬롯 2 법사: VIT 10 → HP 10 × 0.7 = 7.0 ± 1 (6 / 7 / 8) · MP 10 → MP 10 × 1.3 = 13.0 ± 1 (12 / 13 / 14)
	var growth_slot: int = gs.active_slot
	var growth_ch: Dictionary = gs.active_character()
	check(str(growth_ch.get("class", "")) == "mage" and growth_slot == 2, "Active character for the gain_exp checks is the mage in slot 2 (slot %d, class %s)" % [growth_slot, str(growth_ch.get("class", ""))])
	growth_ch["level"] = 1
	growth_ch["exp"] = 0
	growth_ch["stats"] = {"str": 7, "vit": 10, "int": 12, "dex": 7, "mp": 10, "luk": 7}
	growth_ch["max_hp"] = 170
	growth_ch["hp"] = 170
	growth_ch["max_hp_exact"] = 170.0
	growth_ch["max_mana"] = 70
	growth_ch["mana"] = 70
	growth_ch["max_mana_exact"] = 70.0
	growth_ch["hp_bonus_from_levels"] = 0.0
	growth_ch["mp_bonus_from_levels"] = 0.0
	var growth_stats_before: Dictionary = (growth_ch["stats"] as Dictionary).duplicate()
	var growth_atk_before: float = gs.character_attack_power(growth_ch)
	var growth_seed: int = 424242
	seed(growth_seed)
	var growth_roll_hp: float = randf()
	var growth_roll_mp: float = randf()
	var expect_hp_gain: float = 6.0 if growth_roll_hp < 0.25 else (7.0 if growth_roll_hp < 0.75 else 8.0)
	var expect_mp_gain: float = 12.0 if growth_roll_mp < 0.25 else (13.0 if growth_roll_mp < 0.75 else 14.0)
	seed(growth_seed)
	var growth_result: Dictionary = gs.gain_exp(gs.exp_to_next_level(1))
	check(bool(growth_result.get("leveled_up", false)) and int(growth_result.get("levels_gained", 0)) == 1 and int(growth_result.get("new_level", 0)) == 2, "gain_exp levels the mage from Lv.1 to Lv.2")
	check(is_equal_approx(float(growth_result.get("hp_gained", -1.0)), expect_hp_gain) and is_equal_approx(float(growth_result.get("mp_gained", -1.0)), expect_mp_gain), "Mage gain_exp returns the rolled gains for VIT/MP 10 (HP +%.1f · MP +%.1f, expected +%.1f/+%.1f)" % [float(growth_result.get("hp_gained", -1.0)), float(growth_result.get("mp_gained", -1.0)), expect_hp_gain, expect_mp_gain])
	check(int(growth_ch["max_hp"]) == 170 + int(round(expect_hp_gain)) and is_equal_approx(float(growth_ch["max_hp_exact"]), 170.0 + expect_hp_gain) and int(growth_ch["hp"]) == int(growth_ch["max_hp"]), "Mage gain_exp applies rolled max HP (+%.1f → exact %.1f · int %d) and fully restores HP" % [expect_hp_gain, float(growth_ch["max_hp_exact"]), int(growth_ch["max_hp"])])
	check(int(growth_ch["max_mana"]) == 70 + int(round(expect_mp_gain)) and is_equal_approx(float(growth_ch["max_mana_exact"]), 70.0 + expect_mp_gain) and int(growth_ch["mana"]) == int(growth_ch["max_mana"]), "Mage gain_exp applies rolled max MP (+%.1f → exact %.1f · int %d) and fully restores MP" % [expect_mp_gain, float(growth_ch["max_mana_exact"]), int(growth_ch["max_mana"])])
	check(is_equal_approx(float(growth_ch.get("hp_bonus_from_levels", -1.0)), expect_hp_gain) and is_equal_approx(float(growth_ch.get("mp_bonus_from_levels", -1.0)), expect_mp_gain), "gain_exp accumulates float hp_bonus_from_levels / mp_bonus_from_levels (HP +%.1f · MP +%.1f)" % [float(growth_ch.get("hp_bonus_from_levels", 0.0)), float(growth_ch.get("mp_bonus_from_levels", 0.0))])
	check((growth_ch["stats"] as Dictionary) == growth_stats_before and is_equal_approx(gs.character_attack_power(growth_ch), growth_atk_before), "gain_exp leaves stats and attack power unchanged (%.1f → %.1f)" % [growth_atk_before, gs.character_attack_power(growth_ch)])

	# 한 번에 2레벨 — 오른 레벨 수만큼 굴려 합산한다 (법사 HP 6~8 × 2 · MP 12~14 × 2).
	var multi_hp_before_exact: float = float(growth_ch["max_hp_exact"])
	var multi_mp_before_exact: float = float(growth_ch["max_mana_exact"])
	var multi_bonus_hp_before: float = float(growth_ch["hp_bonus_from_levels"])
	var multi_bonus_mp_before: float = float(growth_ch["mp_bonus_from_levels"])
	var multi_exp: int = gs.exp_to_next_level(2) + gs.exp_to_next_level(3)
	var multi_result: Dictionary = gs.gain_exp(multi_exp)
	var multi_hp_gain: float = float(multi_result.get("hp_gained", 0.0))
	var multi_mp_gain: float = float(multi_result.get("mp_gained", 0.0))
	check(int(multi_result.get("levels_gained", 0)) == 2, "gain_exp can grant two levels at once (%d)" % int(multi_result.get("levels_gained", 0)))
	check(multi_hp_gain >= 12.0 and multi_hp_gain <= 16.0 and multi_mp_gain >= 24.0 and multi_mp_gain <= 28.0, "Two mage level-ups roll HP 7.0 ± 1 twice (HP +%.1f) and MP 13.0 ± 1 twice (MP +%.1f)" % [multi_hp_gain, multi_mp_gain])
	check(is_equal_approx(float(growth_ch["max_hp_exact"]), multi_hp_before_exact + multi_hp_gain) and int(growth_ch["max_hp"]) == int(round(float(growth_ch["max_hp_exact"]))) and is_equal_approx(float(growth_ch["max_mana_exact"]), multi_mp_before_exact + multi_mp_gain) and int(growth_ch["max_mana"]) == int(round(float(growth_ch["max_mana_exact"]))), "Two level-ups add both rolls to exact max HP/MP and keep ints rounded (HP %.1f · MP %.1f)" % [float(growth_ch["max_hp_exact"]), float(growth_ch["max_mana_exact"])])
	check(is_equal_approx(float(growth_ch["hp_bonus_from_levels"]), multi_bonus_hp_before + multi_hp_gain) and is_equal_approx(float(growth_ch["mp_bonus_from_levels"]), multi_bonus_mp_before + multi_mp_gain), "Cumulative level-up bonuses sum every rolled level (HP +%.1f · MP +%.1f)" % [float(growth_ch["hp_bonus_from_levels"]), float(growth_ch["mp_bonus_from_levels"])])

	# 16-c) 소수점 누적 — 전사(슬롯 0) VIT 7 · MP 7로 7레벨: HP 7 × 1.3 = 9.1 ± 1 (8.1/9.1/10.1) · MP 7 × 0.7 = 4.9 ± 1 (3.9/4.9/5.9) × 7회
	var warrior_ch: Dictionary = gs.character_in_slot(0)
	gs.set_active_slot(0)
	warrior_ch["class"] = "warrior"
	warrior_ch["level"] = 1
	warrior_ch["exp"] = 0
	warrior_ch["stats"] = {"str": 7, "vit": 7, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	warrior_ch["max_hp"] = 170
	warrior_ch["hp"] = 170
	warrior_ch["max_hp_exact"] = 170.0
	warrior_ch["max_mana"] = 75
	warrior_ch["mana"] = 75
	warrior_ch["max_mana_exact"] = 75.0
	warrior_ch["hp_bonus_from_levels"] = 0.0
	warrior_ch["mp_bonus_from_levels"] = 0.0
	var seven_level_exp: int = 0
	for lv in range(1, 8):
		seven_level_exp += gs.exp_to_next_level(lv)
	var tenth_seed: int = 20261223
	seed(tenth_seed)
	var tenths_hp_total: int = 0
	var tenths_mp_total: int = 0
	for i in range(7):
		var r_hp: float = randf()
		var r_mp: float = randf()
		tenths_hp_total += 81 if r_hp < 0.25 else (91 if r_hp < 0.75 else 101)
		tenths_mp_total += 39 if r_mp < 0.25 else (49 if r_mp < 0.75 else 59)
	var expected_hp_total: float = float(tenths_hp_total) / 10.0
	var expected_mp_total: float = float(tenths_mp_total) / 10.0
	seed(tenth_seed)
	var seven_result: Dictionary = gs.gain_exp(seven_level_exp)
	check(int(seven_result.get("levels_gained", 0)) == 7 and int(warrior_ch["level"]) == 8, "Warrior gains 7 levels at once (Lv.%d)" % int(warrior_ch["level"]))
	check(is_equal_approx(float(seven_result.get("hp_gained", 0.0)), expected_hp_total) and is_equal_approx(float(seven_result.get("mp_gained", 0.0)), expected_mp_total), "Warrior 7 level-ups sum fractional HP %.1f and MP %.1f exactly" % [expected_hp_total, expected_mp_total])
	check(is_equal_approx(float(warrior_ch["max_hp_exact"]), 170.0 + expected_hp_total) and is_equal_approx(float(warrior_ch["hp_bonus_from_levels"]), expected_hp_total), "max_hp_exact accumulates without rounding loss (170 + %.1f = %.1f)" % [expected_hp_total, float(warrior_ch["max_hp_exact"])])
	check(int(warrior_ch["max_hp"]) == int(round(170.0 + expected_hp_total)) and int(warrior_ch["hp"]) == int(warrior_ch["max_hp"]), "Integer max_hp mirrors int(round(exact)) = %d" % int(warrior_ch["max_hp"]))
	check(is_equal_approx(float(warrior_ch["max_mana_exact"]), 75.0 + expected_mp_total) and is_equal_approx(float(warrior_ch["mp_bonus_from_levels"]), expected_mp_total) and int(warrior_ch["max_mana"]) == int(round(75.0 + expected_mp_total)), "Warrior max MP exact accumulates (75 + %.1f = %.1f → int %d)" % [expected_mp_total, float(warrior_ch["max_mana_exact"]), int(warrior_ch["max_mana"])])
	check(absf(expected_hp_total - round(expected_hp_total)) > 0.001, "Fractional HP growth actually occurred in the 7-level sum (%.1f)" % expected_hp_total)
	# 10레벨 × 9.1 = +91.0 (90이 아님) — 소수 누적이 정확하다는 기준 사례
	check(int(round(10.0 * 9.1)) == 91 and int(round(10.0 * 3.9)) == 39, "10 × 9.1 = 91 and 10 × 3.9 = 39 — no truncation to 90/30")

	# 16-d) 클라우드 세이브와 같은 JSON 왕복(숫자 float 변환)을 거쳐도 소수 누적 최대 HP/MP와 보너스가 그대로 유지된다.
	var saved_level: int = int(warrior_ch["level"])
	var saved_max_hp: int = int(warrior_ch["max_hp"])
	var saved_max_mana: int = int(warrior_ch["max_mana"])
	var saved_exact_hp: float = float(warrior_ch["max_hp_exact"])
	var saved_exact_mp: float = float(warrior_ch["max_mana_exact"])
	var saved_hp_bonus: float = float(warrior_ch["hp_bonus_from_levels"])
	var saved_mp_bonus: float = float(warrior_ch["mp_bonus_from_levels"])
	var growth_save_json = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	check(typeof(growth_save_json) == TYPE_DICTIONARY and gs.import_save_data(growth_save_json), "Save data with fractional level-up HP/MP survives export → JSON → import")
	gs.set_active_slot(0)
	var reloaded_ch: Dictionary = gs.character_in_slot(0)
	check(int(reloaded_ch.get("level", 0)) == saved_level and int(reloaded_ch.get("max_hp", 0)) == saved_max_hp and int(reloaded_ch.get("hp", 0)) == saved_max_hp, "Reloaded character keeps max HP %d and full HP (Lv.%d)" % [int(reloaded_ch.get("max_hp", 0)), int(reloaded_ch.get("level", 0))])
	check(is_equal_approx(float(reloaded_ch.get("max_hp_exact", -1.0)), saved_exact_hp) and is_equal_approx(float(reloaded_ch.get("hp_bonus_from_levels", -1.0)), saved_hp_bonus), "Reloaded character keeps fractional HP exact %.1f / bonus %.1f" % [float(reloaded_ch.get("max_hp_exact", 0.0)), float(reloaded_ch.get("hp_bonus_from_levels", 0.0))])
	check(int(reloaded_ch.get("max_mana", 0)) == saved_max_mana and int(reloaded_ch.get("mana", 0)) == saved_max_mana, "Reloaded character keeps max MP %d and full MP" % int(reloaded_ch.get("max_mana", 0)))
	check(is_equal_approx(float(reloaded_ch.get("max_mana_exact", -1.0)), saved_exact_mp) and is_equal_approx(float(reloaded_ch.get("mp_bonus_from_levels", -1.0)), saved_mp_bonus), "Reloaded character keeps fractional MP exact %.1f / bonus %.1f" % [float(reloaded_ch.get("max_mana_exact", 0.0)), float(reloaded_ch.get("mp_bonus_from_levels", 0.0))])

	# =====================================================================
	# 17) 사냥터 PK — 라이벌 모험가 · PK 피해 10% · 빨강/갈색 닉네임 페널티
	#     · 마을 안전 지대 · 자동사냥은 몬스터만 · 반격 · 만료 · 세이브
	# =====================================================================
	gs.set_pk_now_override(-1.0)
	gs.set_active_slot(0)
	var pk_ch: Dictionary = gs.active_character()
	pk_ch["level"] = 1
	pk_ch["exp"] = 0
	pk_ch["stats"] = {"str": 12, "vit": 12, "int": 7, "dex": 7, "mp": 7, "luk": 7}
	pk_ch["max_hp"] = 500
	pk_ch["hp"] = 500
	pk_ch["max_hp_exact"] = 500.0
	pk_ch["pk_status"] = "normal"
	pk_ch["pk_penalty_until"] = 0

	# 17-a) PK 피해 공식 — 원시 공격력의 10% (몬스터 방어력 제외 · 최소 1)
	check(gs.PK_DAMAGE_RATIO == 0.10, "PK damage ratio constant is 10%% (%.2f)" % gs.PK_DAMAGE_RATIO)
	check(gs.calculate_pk_damage(10.0) == 1, "PK damage: raw 10 → 1")
	check(gs.calculate_pk_damage(20.0) == 2, "PK damage: raw 20 → 2")
	check(gs.calculate_pk_damage(50.0) == 5, "PK damage: raw 50 → 5")
	check(gs.calculate_pk_damage(100.0) == 10, "PK damage: raw 100 → 10")
	check(gs.calculate_pk_damage(5.0) == 1 and gs.calculate_pk_damage(0.0) == 1 and gs.calculate_pk_damage(-8.0) == 1, "PK damage is never below 1 (raw 5 / 0 / -8 → 1)")
	check(gs.calculate_pk_damage(14.0) == 1 and gs.calculate_pk_damage(15.0) == 2, "PK damage rounds to nearest (14 → 1, 15 → 2)")
	check(gs.calculate_pk_damage(50.0, 10.0) == 4 and gs.calculate_pk_damage(50.0, 999.0) == 1, "PK defense is reduced on the same 10%% scale and never zeroes the hit (raw 50 · def 10 → 4)")
	check(gs.calculate_pk_damage(50.0, 0.0, "mage") == 5 and gs.calculate_pk_damage(50.0, 10.0, "mage") == 5 and gs.calculate_pk_damage(50.0, 999.0, "mage") == 5, "Mage PK ignores target defense completely (raw 50 · def 0/10/999 → 5)")
	check(gs.calculate_pk_damage(50.0, 10.0, "warrior") == 4 and gs.calculate_pk_damage(50.0, 10.0, "ranger") == 4 and gs.calculate_pk_damage(50.0, 999.0, "warrior") == 1 and gs.calculate_pk_damage(50.0, 999.0, "ranger") == 1, "Warrior/Ranger PK damage is still reduced by target defense (raw 50 · def 10 → 4 · def 999 → 1)")
	check(gs.calculate_pk_damage(100.0, 999.0, "mage", 30.0) == 7 and gs.calculate_pk_damage(100.0, 0.0, "mage", 30.0) == 7, "Mage PK ignores physical DEF but is reduced by target fire_res (raw 100 · def 999/0 · fire_res 30 → 7)")
	check(gs.calculate_pk_damage(100.0, 999.0, "mage", 75.0) == 3 and gs.calculate_pk_damage(100.0, 999.0, "mage", 150.0) == 3, "Mage PK fire_res reduction caps at 75%% (raw 100 → min 3)")
	check(gs.calculate_pk_damage(50.0, 10.0, "warrior", 50.0) == 4 and gs.calculate_pk_damage(50.0, 10.0, "ranger", 50.0) == 4, "Warrior/Ranger PK ignores fire_res and still uses target defense (raw 50 · def 10 · fire_res 50 → 4)")
	check(gs.active_pk_status() == "normal" and is_equal_approx(gs.hunting_exp_multiplier(), 1.0) and gs.pk_penalty_percent() == 0 and gs.pk_status_text() == "", "PK starts normal: ×1.0 monster EXP · no penalty HUD text")

	# 17-b) 가짜 AI 라이벌 0명 · 마을 안전 지대 · 프레즌스(_apply_online_players)로 들어온 실제 접속자만 라이벌로 표시
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await _wait(2)
	var safe_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(safe_town)
	current_scene = safe_town
	await _wait(4)
	safe_town.set_process(false)
	var safe_town_enemies: int = 0
	for town_actor in safe_town.all_town_actors():
		if town_actor.is_rival or town_actor.is_enemy or town_actor.is_monster:
			safe_town_enemies += 1
	check(safe_town_enemies == 0, "Town is a safe zone — no rival/monster PK actors spawn in the plaza (%d)" % safe_town_enemies)
	check(safe_town.other_players().size() == 0, "Town (no presence) shows 0 fake AI adventurers too (%d)" % safe_town.other_players().size())
	check(not safe_town.get_script().get_script_constant_map().has("PARTNER_DEFS") and not gs.get_script().get_script_constant_map().has("SIM_PLAYERS"), "Fake AI adventurer tables (PARTNER_DEFS/SIM_PLAYERS) are removed")
	check(safe_town.talk_button() != null and not safe_town.has_method("_attack_rival"), "Town has no PK attack action — only talk/trade")
	safe_town.queue_free()
	current_scene = null
	await _wait(2)

	var pk: Node = await _open_hunting_fresh(gs, 1)
	pk.set_process(false)
	check(pk.rival_actors().size() == 0, "0 fake AI rival adventurers spawn in HuntingGround by default (got %d)" % pk.rival_actors().size())
	var hg_consts: Dictionary = pk.get_script().get_script_constant_map()
	check(not hg_consts.has("RIVAL_ROSTER") and not hg_consts.has("RIVAL_LEVELS") and not hg_consts.has("RIVAL_COUNT"), "Fake AI rival roster constants (RIVAL_ROSTER/RIVAL_LEVELS/RIVAL_COUNT) are removed")
	check(pk.presence_map_id() == "hunt_1", "HuntingGround presence map id is hunt_<zone> (%s)" % pk.presence_map_id())
	var zone_rivals_ok: bool = true
	for z in [2, 4, 7]:
		var hz: Node = await _open_hunting_fresh(gs, z)
		hz.set_process(false)
		if hz.rival_actors().size() != 0 or hz.presence_map_id() != "hunt_%d" % z:
			zone_rivals_ok = false
	check(zone_rivals_ok, "Zones 2 · 4 · 7 also have 0 fake AI rivals by default and their own hunt_<zone> map id")
	pk = await _open_hunting_fresh(gs, 1)
	pk.set_process(false)

	# 실제 접속자 3명 주입 — 실제 닉네임 · 직업 · 성별 · 헤어 · 레벨 · PK 상태(빨강/갈색)
	var spawn_a: Vector2 = pk._find_nearest_walkable(_L(175, 430))
	var spawn_b: Vector2 = pk._find_nearest_walkable(_L(150, 420))
	var spawn_c: Vector2 = pk._find_nearest_walkable(_L(210, 410))
	var remote_harin: Dictionary = _remote_rival_payload("acc_harin", "접속하린", "ranger", "female", "ponytail", "black", 12, "normal", spawn_b)
	var remote_minsu: Dictionary = _remote_rival_payload("acc_minsu", "접속민수", "warrior", "male", "short_cut", "brown", 8, "red", spawn_a)
	var remote_doni: Dictionary = _remote_rival_payload("acc_doni", "접속도니", "mage", "female", "wave", "white", 15, "brown", spawn_c)
	# 다른 사냥터 구역(hunt_2)으로 온 프레즌스는 이 구역(hunt_1)에서 무시된다.
	pk._on_online_players_fetched("hunt_2", [_remote_rival_payload("acc_other_zone", "다른구역", "warrior", "male", "buzz", "black", 5, "normal", spawn_b)])
	check(pk.rival_actors().size() == 0, "Presence fetched for another hunting zone is ignored")
	pk._apply_online_players([remote_harin, remote_minsu, remote_doni])
	var rivals: Array = pk.rival_actors()
	check(rivals.size() == 3, "3 real online players injected via _apply_online_players appear as hunting rivals (got %d)" % rivals.size())
	var rivals_ok: bool = true
	var rival_names: Array = []
	var rival_by_account: Dictionary = {}
	for r in rivals:
		var rival = r
		rival_by_account[str(rival.get_meta("account_id", ""))] = rival
		rival_names.append(rival.actor_name)
		if not (rival.is_rival and rival.is_enemy and not rival.is_monster and not rival.is_player and rival.rival_is_alive()):
			rivals_ok = false
		if not (rival.base_sprite_name().begins_with("base_") and rival.hair_texture() != null and rival.nameplate_text() == rival.actor_name and rival.roleplate_text().contains("Lv.%d" % rival.online_level)):
			rivals_ok = false
		if not pk.is_walkable(rival.position):
			rivals_ok = false
		if rival.rival_max_hp != pk.rival_max_hp_for(rival.online_level) or rival.rival_hp != rival.rival_max_hp or rival.rival_raw_atk != pk.rival_raw_atk_for(rival.online_level) or not is_equal_approx(rival.rival_defense, pk.rival_defense_for(rival.online_level)):
			rivals_ok = false
	check(rivals_ok, "Real online rivals render with TownActor sprites · real Lv nameplate · HP/ATK/DEF from level · walkable spawn")
	check(rival_names == ["접속하린", "접속민수", "접속도니"], "Rival names are the real online nicknames (%s)" % str(rival_names))
	var rh = rival_by_account.get("acc_harin", null)
	var rm = rival_by_account.get("acc_minsu", null)
	var rd = rival_by_account.get("acc_doni", null)
	check(rh != null and rm != null and rd != null, "Rivals are keyed by real account ids (acc_harin · acc_minsu · acc_doni)")
	if rh != null and rm != null and rd != null:
		check(rh.base_sprite_name() == "base_female_underwear" and rh.hair_sprite_name() == "hair_f_ponytail" and rh.hair_color == "black", "접속하린 = female underwear base + hair_f_ponytail black")
		check(rm.base_sprite_name() == "base_male_underwear" and rm.hair_sprite_name() == "hair_m_shortcut" and rm.hair_color == "brown", "접속민수 = male underwear base + hair_m_shortcut brown")
		check(rd.base_sprite_name() == "base_female_underwear" and rd.hair_sprite_name() == "hair_f_wave" and rd.hair_color == "white", "접속도니 = female underwear base + hair_f_wave white")
		check(rh.rival_level == 12 and rm.rival_level == 8 and rd.rival_level == 15, "Rival levels come from each real player's level (12 · 8 · 15)")
		check(rh.roleplate_text() == "[Lv.12 레인저]" and rm.roleplate_text() == "[Lv.8 워리어]" and rd.roleplate_text() == "[Lv.15 메이지]", "Roleplates show [Lv.N 직업] from real players (%s / %s / %s)" % [rh.roleplate_text(), rm.roleplate_text(), rd.roleplate_text()])
		check(rh.nameplate_title_color() == Color(1.0, 1.0, 1.0, 1.0), "Normal real rival nameplate is white")
		check(rm.pk_status == "red" and rm.nameplate_title_color() == Color(1.0, 0.24, 0.24, 1.0), "Red real rival nameplate is bright red")
		check(rd.pk_status == "brown" and rd.nameplate_title_color() == Color(0.65, 0.42, 0.22, 1.0), "Brown real rival nameplate is brown")
		check(rh.default_target_ring_color() == Color(1.0, 0.45, 0.16, 1.0) and rh.target_ring_accent_color() == Color(1.0, 0.8, 0.42, 1.0), "Rival target ring uses the orange-red PK color")
		check(rh.position.distance_to(spawn_b) <= 1.0 and rm.position.distance_to(spawn_a) <= 1.0 and rd.position.distance_to(spawn_c) <= 1.0, "Rivals spawn at the synced positions of each real player")
	check(pk.rival_max_hp_for(5) == 70 and pk.rival_raw_atk_for(5) == 60 and is_equal_approx(pk.rival_defense_for(5), 2.5), "Rival stats still scale by level: Lv.5 HP 70 · raw ATK 60 · DEF 2.5")

	# 프레즌스 위치 갱신 → 부드러운 보간 이동(순간이동 아님) · 같은 접속자는 액터를 재사용한다.
	var rh_instance: int = rh.get_instance_id() if rh != null else 0
	var harin_new_pos: Vector2 = pk._find_nearest_walkable(_L(200, 420))
	remote_harin["x"] = float(harin_new_pos.x)
	remote_harin["y"] = float(harin_new_pos.y)
	pk._apply_online_players([remote_harin, remote_minsu, remote_doni])
	check(pk.rival_actors().size() == 3 and pk.rival_actors().has(rh), "Presence refresh updates rivals in place without duplicating them (count %d)" % pk.rival_actors().size())
	var rh_start: Vector2 = rh.position if rh != null else Vector2.ZERO
	pk._update_rivals(0.05)
	check(rh != null and rh.position != rh_start and rh.position.distance_to(harin_new_pos) > 1.0, "Remote rival interpolates toward the new synced position (moved %.1f px, %.1f px left)" % [rh_start.distance_to(rh.position), rh.position.distance_to(harin_new_pos)])
	check(rh != null and rh.is_walking, "Remote rival plays the walking motion while interpolating")
	for i in range(60):
		pk._update_rivals(0.1)
	pk._update_rivals(0.1)
	check(rh != null and rh.position.distance_to(harin_new_pos) <= 1.0 and not rh.is_walking, "Remote rival settles on the synced position after interpolation (%s vs %s)" % [str(rh.position), str(harin_new_pos)])
	check(rh_instance != 0 and rh.get_instance_id() == rh_instance and rh.rival_hp == rh.rival_max_hp, "Existing rival actor instance is reused across presence refreshes and keeps its HP")
	pk._apply_online_players([remote_harin, remote_minsu])
	check(pk.rival_actors().size() == 2 and pk._find_rival_by_account("acc_doni") == null, "Player missing from presence is removed from rivals (got %d)" % pk.rival_actors().size())
	pk._apply_online_players([])
	check(pk.rival_actors().size() == 0, "Empty presence list removes all rivals from HuntingGround")
	# 이후 PK 전투 테스트는 이 실제 접속자 라이벌(3명)로 진행한다.
	pk._apply_online_players([remote_harin, remote_minsu, remote_doni])
	rivals = pk.rival_actors()

	# 17-c) 라이벌 터치 선택(주황빛 PK 링) → 재터치 수동 공격 — PK 피해 10% · 직업 공격 모션/쿨다운
	var r0 = pk._find_rival_by_account("acc_harin")
	_freeze_monsters(pk, [])
	for r in rivals:
		r.rival_move_dir = Vector2.ZERO
		r.rival_move_timer = 999.0
		r.rival_aggro = 0.0
	_place_player(pk, _L(150, 420))
	r0 = _place_remote_rival(pk, "acc_harin", pk.player_actor().position + Vector2(96.0, 0.0))
	r0.rival_hp = r0.rival_max_hp
	r0.rival_aggro = 0.0
	pk.clear_target()
	pk._player_attack_cd = 0.0
	await _wait(3)
	await _tap(_actor_screen_pos(r0))
	check(pk.target_actor() == r0 and r0.is_targeted, "Tapping a rival adventurer selects it as the PK target")
	check(r0.target_ring_color == Color(1.0, 0.45, 0.16, 1.0), "Selected rival shows the orange-red PK target ring (%s)" % str(r0.target_ring_color))
	check(r0.rival_hp == r0.rival_max_hp, "First tap only selects the rival — no damage yet")
	pk._player_attack_cd = 0.0
	pk._rival_rng.seed = 77001
	var exp_hit: Dictionary = _expected_pk_damage(gs, pk, r0, 77001)
	await _tap(_actor_screen_pos(r0))
	check(r0.rival_hp == r0.rival_max_hp - int(exp_hit["damage"]), "Second tap attacks the rival with PK damage = 10%% of raw (raw %.1f → %d, crit=%s)" % [float(exp_hit["raw"]), int(exp_hit["damage"]), str(exp_hit["crit"])])
	check(pk.player_actor().is_attack_motion_active() and pk.player_actor().attack_motion_style() == "melee", "PK attack plays the melee sword-swing motion")
	check(is_equal_approx(pk._player_attack_cd, 1.2), "PK attack uses the warrior 1.2s cooldown (%.2f)" % pk._player_attack_cd)
	check(r0.rival_aggro > 0.0, "Attacked rival gains aggro so it can retaliate")
	check(pk.chat_history()[pk.chat_history().size() - 1].contains("[PK]") and pk.chat_history()[pk.chat_history().size() - 1].contains("피해"), "PK hit is logged in the combat log (%s)" % pk.chat_history()[pk.chat_history().size() - 1])
	pk._player_attack_cd = 0.0
	r0.rival_hp = r0.rival_max_hp
	pk._set_target(r0)
	pk._on_attack_pressed()
	check(r0.rival_hp < r0.rival_max_hp and pk.player_actor().is_attack_motion_active(), "Manual ⚔️ 공격 button attacks the targeted rival")

	# 17-d) 🤖 자동사냥은 몬스터만 — 라이벌이 더 가까워도 절대 PK 하지 않는다
	pk._player_attack_cd = 0.0
	r0.rival_hp = r0.rival_max_hp
	r0.rival_aggro = 0.0
	var auto_mob = pk.monster_actors()[0]
	_freeze_monsters(pk, [auto_mob])
	auto_mob.monster_state = "alive"
	auto_mob.monster_max_hp = 500
	auto_mob.monster_hp = 500
	auto_mob.monster_aggro = 0.0
	_place_player(pk, _L(150, 420))
	auto_mob.position = pk._find_nearest_walkable((pk.player_actor().position + Vector2(300.0, 0.0)).round())
	r0 = _place_remote_rival(pk, "acc_harin", pk.player_actor().position + Vector2(70.0, 0.0))
	check(pk.is_walkable(auto_mob.position) and pk.is_walkable(r0.position), "Auto-hunt test spots are walkable (monster %.0fpx · rival %.0fpx)" % [pk.player_actor().position.distance_to(auto_mob.position), pk.player_actor().position.distance_to(r0.position)])
	pk._set_target(r0)
	pk._set_auto_hunt(true)
	check(pk.is_auto_hunting() and pk.target_actor() != r0, "Turning on auto-hunt clears a manually targeted rival")
	var r0_hp_auto: int = r0.rival_hp
	for i in range(40):
		_step(pk, 0.05, 1)
	check(pk.target_actor() != null and pk.target_actor().is_monster, "Auto-hunt targets a monster only (target=%s)" % (pk.target_actor().actor_name if pk.target_actor() != null else "<null>"))
	check(r0.rival_hp == r0_hp_auto, "Auto-hunt never damages the rival standing right next to the player (%d → %d)" % [r0_hp_auto, r0.rival_hp])
	check(auto_mob.monster_hp < 500, "Auto-hunt approaches and damages the further monster instead (hp %d)" % auto_mob.monster_hp)
	pk._set_auto_hunt(false)
	pk.clear_target()

	# 17-e) 라이벌 반격 — 피격 당하면 추격해 PK 피해(10%)로 때린다 · 어그로 해제 · 리스폰
	pk._player_attack_cd = 0.0
	pk_ch["hp"] = 500
	r0.rival_hp = r0.rival_max_hp
	r0.rival_aggro = 0.0
	r0.rival_attack_cd = 0.0
	r0.rival_move_timer = 999.0
	r0.rival_move_dir = Vector2.ZERO
	_place_player(pk, _L(150, 420))
	r0 = _place_remote_rival(pk, "acc_harin", pk.player_actor().position + Vector2(64.0, 0.0))
	pk.clear_target()
	pk._rival_rng.seed = 9001
	check(pk._attack_rival(r0) and r0.rival_aggro > 0.0, "Attacking a rival aggros it")
	pk._rival_rng.seed = 9002
	var retal_rng := RandomNumberGenerator.new()
	retal_rng.seed = 9002
	var retal_raw: float = float(r0.rival_raw_atk) * retal_rng.randf_range(0.85, 1.15)
	var retal_dmg_expected: int = gs.calculate_pk_damage(retal_raw, gs.character_defense(gs.active_character()), str(r0.class_id), float(gs.character_fire_resistance(gs.active_character())))
	var pk_hp_before_retal: int = int(pk_ch["hp"])
	_step(pk, 0.05, 1)
	check(int(pk_ch["hp"]) == pk_hp_before_retal - retal_dmg_expected, "An aggroed rival retaliates with PK damage (10%% of raw %d → %d)" % [r0.rival_raw_atk, retal_dmg_expected])
	check(r0.is_attack_motion_active(), "Rival plays a character attack motion when retaliating")
	check(pk.chat_history()[pk.chat_history().size() - 1].contains("반격"), "Rival retaliation is logged (%s)" % pk.chat_history()[pk.chat_history().size() - 1])
	r0.rival_aggro = 0.0
	var pk_hp_after_retal: int = int(pk_ch["hp"])
	for i in range(40):
		_step(pk, 0.05, 1)
	check(int(pk_ch["hp"]) == pk_hp_after_retal, "A rival with no aggro does not attack the player")
	r0.rival_state = "dead"
	r0.rival_hp = 0
	r0.rival_respawn_timer = 0.05
	r0.rival_aggro = 0.0
	_step(pk, 0.1, 1)
	check(r0.rival_is_alive() and r0.rival_hp == r0.rival_max_hp and r0.position.distance_to(r0.rival_home) < 1.0, "Dead rival respawns at its home after the timer (%d s)" % int(pk.RIVAL_RESPAWN_TIME))

	# 17-f) PK 킬 → 빨간 닉네임 1시간 · 몬스터 사냥 EXP -30% · HUD 🔴 카오
	pk.clear_target()
	r0.rival_hp = 1
	r0.rival_aggro = 0.0
	r0.rival_move_timer = 999.0
	r0.rival_move_dir = Vector2.ZERO
	pk._player_attack_cd = 0.0
	_place_player(pk, _L(150, 420))
	r0 = _place_remote_rival(pk, "acc_harin", pk.player_actor().position + Vector2(96.0, 0.0))
	pk._rival_rng.seed = 4242
	var pk_kill_now: int = 1770000000
	gs.set_pk_now_override(float(pk_kill_now))
	check(pk._attack_rival(r0), "Warrior lands the killing blow on the rival")
	check(r0.rival_state == "dead" and not r0.rival_is_alive() and not r0.is_targetable(), "Rival dies at 0 HP and leaves the target pool")
	check(r0.rival_respawn_timer > 0.0 and is_equal_approx(r0.rival_respawn_timer, pk.RIVAL_RESPAWN_TIME), "Dead rival waits %d s to respawn" % int(pk.RIVAL_RESPAWN_TIME))
	check(gs.active_pk_status() == "red", "PK kill sets the nickname status to red")
	check(gs.active_pk_penalty_until() == pk_kill_now + 3600, "Red penalty lasts 1 hour (3600 s) from the kill (until %d)" % gs.active_pk_penalty_until())
	check(is_equal_approx(gs.hunting_exp_multiplier(), 0.70) and gs.pk_penalty_percent() == 30, "Red nickname reduces monster EXP by 30%% (×0.70)")
	check(pk.player_actor().pk_status == "red" and pk.player_actor().nameplate_title_color() == Color(1.0, 0.24, 0.24, 1.0), "Player nameplate turns bright red (1.0, 0.24, 0.24)")
	check(pk.chat_history()[pk.chat_history().size() - 1].contains("[PK]") and pk.chat_history()[pk.chat_history().size() - 1].contains("빨간색"), "PK kill is logged with the red-nickname notice (%s)" % pk.chat_history()[pk.chat_history().size() - 1])
	var pk_badge: PanelContainer = _find(pk, "PkStatusBadge") as PanelContainer
	var pk_label: Label = _find(pk, "PkStatusLabel") as Label
	check(pk_badge != null and pk_label != null and pk_badge.visible, "Hunting HUD shows the PK penalty badge")
	check(pk_label.text == "🔴 카오 -30% EXP (60:00)", "HUD badge reads 🔴 카오 -30%% EXP (60:00) (%s)" % pk_label.text)
	var pk_badge_rect: Rect2 = pk_badge.get_global_rect()
	var pk_char_badge_rect: Rect2 = (_find(pk, "CharacterBadge") as Control).get_global_rect()
	check(pk_badge_rect.position.y >= pk_char_badge_rect.end.y - 1.0 and pk_badge_rect.end.x <= 720.5 and pk_badge_rect.end.y <= 250.0, "PK badge sits right under the hunting character badge in the viewport (%s vs %s)" % [str(pk_badge_rect), str(pk_char_badge_rect)])
	gs.set_pk_now_override(float(pk_kill_now) + 18.0)
	pk._refresh_pk_status_ui()
	check(pk_label.text == "🔴 카오 -30% EXP (59:42)", "HUD countdown ticks down with remaining time (%s)" % pk_label.text)
	gs.set_pk_now_override(float(pk_kill_now))

	# 17-g) 빨간 닉네임 몬스터 처치 EXP — 22 → 15 (×0.70, 반올림) · 로그에 PK 페널티 -30%
	pk._player_attack_cd = 0.0
	auto_mob.monster_state = "alive"
	auto_mob.monster_hp = 1
	auto_mob.monster_aggro = 0.0
	auto_mob.position = pk._find_nearest_walkable((pk.player_actor().position + Vector2(80.0, 0.0)).round())
	pk._rng.seed = 31337
	var red_exp_before: int = _total_exp(gs, pk_ch)
	pk._attack_monster(auto_mob)
	check(auto_mob.monster_state == "dying", "Red-status warrior kills the slime")
	check(_total_exp(gs, pk_ch) - red_exp_before == 15, "Red nickname slime kill grants 15 EXP instead of 22 (22 × 0.70 = 15.4 → 15, got %d)" % (_total_exp(gs, pk_ch) - red_exp_before))
	var red_kill_chat: String = str(pk.chat_history()[pk.chat_history().size() - 1])
	check(red_kill_chat.contains("+15 EXP (PK 페널티 -30%)"), "Combat log shows +15 EXP (PK 페널티 -30%%) (%s)" % red_kill_chat)

	# 17-h) 빨간 닉네임 상태로 몬스터에게 사망 → 갈색 닉네임 · 사망 시점부터 1시간 · EXP -50%
	var red_death_time: int = pk_kill_now + 1800
	gs.set_pk_now_override(float(red_death_time))
	check(gs.pk_penalty_remaining() == 1800, "30 minutes into the red penalty 1800 s remain (%d)" % gs.pk_penalty_remaining())
	pk_ch["hp"] = 10
	pk._player_dead = false
	pk._death_timer = 0.0
	pk._apply_damage_to_player(50, pk.player_actor().position + Vector2(40.0, 0.0))
	check(pk.is_player_dead(), "Player goes down at 0 HP")
	check(gs.active_pk_status() == "brown", "Dying while red (monster death) turns the nickname brown")
	check(gs.active_pk_penalty_until() == red_death_time + 3600, "Brown penalty runs 1 hour from the moment of death (%d), not from the PK kill" % gs.active_pk_penalty_until())
	check(is_equal_approx(gs.hunting_exp_multiplier(), 0.50) and gs.pk_penalty_percent() == 50, "Brown nickname reduces monster EXP by 50%% (×0.50)")
	check(pk.player_actor().pk_status == "brown" and pk.player_actor().nameplate_title_color() == Color(0.65, 0.42, 0.22, 1.0), "Player nameplate turns brown (0.65, 0.42, 0.22)")
	pk._refresh_hud()
	check(pk_badge.visible and pk_label.text == "🟤 사망 -50% EXP (60:00)", "HUD badge switches to 🟤 사망 -50%% EXP (60:00) (%s)" % pk_label.text)
	check(pk.chat_history()[pk.chat_history().size() - 1].contains("갈색 닉네임") or pk.chat_history()[pk.chat_history().size() - 2].contains("갈색 닉네임"), "Combat log announces the brown-nickname penalty")

	# 17-i) 갈색 닉네임 몬스터 처치 EXP — 22 → 11 (×0.50, 반올림) · 로그 PK 페널티 -50%
	var pk2: Node = await _open_hunting_fresh(gs, 1)
	pk2.set_process(false)
	check(gs.active_pk_status() == "brown" and is_equal_approx(gs.hunting_exp_multiplier(), 0.50), "Brown penalty persists into a fresh hunting scene")
	var pk2_ch: Dictionary = gs.active_character()
	pk2_ch["hp"] = 500
	pk2_ch["max_hp"] = 500
	var brown_mob = pk2.monster_actors()[0]
	_freeze_monsters(pk2, [brown_mob])
	brown_mob.monster_max_hp = 500
	brown_mob.monster_hp = 1
	brown_mob.monster_aggro = 0.0
	for r in pk2.rival_actors():
		r.rival_move_dir = Vector2.ZERO
		r.rival_move_timer = 999.0
		r.rival_aggro = 0.0
	_place_player(pk2, _L(150, 420))
	brown_mob.position = pk2._find_nearest_walkable((pk2.player_actor().position + Vector2(80.0, 0.0)).round())
	pk2._player_attack_cd = 0.0
	pk2._rng.seed = 20261224
	var brown_exp_before: int = _total_exp(gs, pk2_ch)
	pk2._attack_monster(brown_mob)
	check(brown_mob.monster_state == "dying" and _total_exp(gs, pk2_ch) - brown_exp_before == 11, "Brown nickname slime kill grants 11 EXP instead of 22 (22 × 0.50 = 11, got %d)" % (_total_exp(gs, pk2_ch) - brown_exp_before))
	var brown_kill_chat: String = str(pk2.chat_history()[pk2.chat_history().size() - 1])
	check(brown_kill_chat.contains("+11 EXP (PK 페널티 -50%)"), "Combat log shows +11 EXP (PK 페널티 -50%%) (%s)" % brown_kill_chat)
	var pk2_badge: PanelContainer = _find(pk2, "PkStatusBadge") as PanelContainer
	var pk2_label: Label = _find(pk2, "PkStatusLabel") as Label
	pk2._refresh_pk_status_ui()
	check(pk2_badge.visible and pk2_label.text.begins_with("🟤 사망 -50% EXP ("), "Fresh hunting HUD restores the brown penalty badge (%s)" % pk2_label.text)
	check(pk2.player_actor().nameplate_title_color() == Color(0.65, 0.42, 0.22, 1.0), "Player nameplate is brown in the fresh hunting scene")

	# 17-j) 빨간 닉네임 상태로 다른 모험가(PK)에게 사망 → 갈색 닉네임 · 사망 시점부터 1시간
	pk2_ch["pk_status"] = "red"
	pk2_ch["pk_penalty_until"] = red_death_time + 3600 + 100
	pk2_ch["hp"] = 1
	# 실제 접속자 라이벌 1명을 플레이어 옆에 배치 — 피격 어그로 상태에서 반격(PK 피해)으로 1 HP 플레이어가 죽는다.
	pk2._apply_online_players([_remote_rival_payload("acc_harin", "접속하린", "ranger", "female", "ponytail", "black", 12, "normal", pk2.player_actor().position + Vector2(70.0, 0.0))])
	var pk2_rival = _place_remote_rival(pk2, "acc_harin", pk2.player_actor().position + Vector2(70.0, 0.0))
	check(pk2_rival != null and pk2.rival_actors().size() == 1, "Real online rival is present in the fresh hunting scene for the PK death check")
	pk2_rival.rival_move_dir = Vector2.ZERO
	pk2_rival.rival_move_timer = 999.0
	pk2_rival.rival_aggro = pk2.RIVAL_AGGRO_DURATION
	pk2_rival.rival_attack_cd = 0.0
	pk2_rival.rival_state = "alive"
	pk2_rival.rival_hp = pk2_rival.rival_max_hp
	gs.set_pk_now_override(float(red_death_time + 500))
	check(gs.active_pk_status() == "red", "Manually re-armed red status is still active before the rival strike")
	pk2._player_dead = false
	pk2._death_timer = 0.0
	_step(pk2, 0.05, 1)
	check(pk2.is_player_dead(), "Rival's retaliation kills the 1 HP player")
	check(gs.active_pk_status() == "brown", "Dying to a rival (PK death) while red turns the nickname brown")
	check(gs.active_pk_penalty_until() == red_death_time + 500 + 3600, "Brown penalty runs 1 hour from the PK death moment (%d)" % gs.active_pk_penalty_until())
	check(pk2.player_actor().nameplate_title_color() == Color(0.65, 0.42, 0.22, 1.0), "Nameplate is brown after dying to a rival")

	# 17-k) 페널티 만료 — 3600초가 지나면 자동으로 normal 복귀 (×1.0 EXP · 닉네임 아이보리 · 배지 숨김)
	var brown_until: int = gs.active_pk_penalty_until()
	gs.set_pk_now_override(float(brown_until) - 1.0)
	pk2._player_dead = false
	pk2._death_timer = 0.0
	check(gs.active_pk_status() == "brown" and is_equal_approx(gs.hunting_exp_multiplier(), 0.50) and gs.pk_penalty_remaining() == 1, "1 second before expiry the brown penalty is still active (remaining %d)" % gs.pk_penalty_remaining())
	pk2._refresh_hud()
	check(pk2_label.text == "🟤 사망 -50% EXP (00:01)", "Countdown shows (00:01) in the last second (%s)" % pk2_label.text)
	gs.set_pk_now_override(float(brown_until))
	check(gs.active_pk_status() == "normal", "At pk_penalty_until the status reverts to normal automatically")
	check(is_equal_approx(gs.hunting_exp_multiplier(), 1.0) and gs.pk_penalty_percent() == 0 and gs.pk_penalty_remaining() == 0 and gs.pk_status_text() == "", "Expired penalty restores ×1.0 EXP and clears the HUD text")
	check(str(pk2_ch.get("pk_status", "")) == "normal" and int(pk2_ch.get("pk_penalty_until", -1)) == 0, "Expiry resets pk_status / pk_penalty_until in the character save")
	pk2._refresh_hud()
	check(not pk2_badge.visible and pk2_label.text == "" and pk2.player_actor().nameplate_title_color() == Color(0.98, 1.0, 0.86, 1.0), "HUD badge disappears and the nameplate returns to ivory")
	var full_mob = pk2.monster_actors()[1]
	full_mob.monster_state = "alive"
	full_mob.monster_hp = 1
	full_mob.monster_aggro = 0.0
	full_mob.position = pk2._find_nearest_walkable((pk2.player_actor().position + Vector2(80.0, 0.0)).round())
	pk2._player_dead = false
	pk2._player_attack_cd = 0.0
	pk2._rng.seed = 555
	var full_exp_before: int = _total_exp(gs, pk2_ch)
	pk2._attack_monster(full_mob)
	check(full_mob.monster_state == "dying" and _total_exp(gs, pk2_ch) - full_exp_before == 22, "After expiry a slime kill grants the full 22 EXP (%d)" % (_total_exp(gs, pk2_ch) - full_exp_before))
	var full_chat: String = str(pk2.chat_history()[pk2.chat_history().size() - 1])
	check(full_chat.contains("+22 EXP") and not full_chat.contains("PK 페널티"), "No PK penalty text after expiry (%s)" % full_chat)

	# 17-l) normal 상태 사망 → 페널티 없음 · 갈색 재사망 → 남은 타이머 유지 · GameSession._process 자동 만료
	pk2_ch["hp"] = 10
	pk2._player_dead = false
	pk2._apply_damage_to_player(50, pk2.player_actor().position + Vector2(30.0, 0.0))
	check(pk2.is_player_dead() and gs.active_pk_status() == "normal" and is_equal_approx(gs.hunting_exp_multiplier(), 1.0), "Dying while normal grants no PK penalty")
	pk2._player_dead = false
	pk2._death_timer = 0.0
	gs.set_pk_now_override(1770000000.0)
	gs.on_pk_kill()
	gs.set_pk_now_override(1770000100.0)
	gs.on_player_death()
	var brown_keep_until: int = gs.active_pk_penalty_until()
	check(gs.active_pk_status() == "brown" and brown_keep_until == 1770000100 + 3600, "Red → brown sets the timer from the death moment")
	gs.set_pk_now_override(1770000500.0)
	var brown_again: Dictionary = gs.on_player_death()
	check(str(brown_again.get("status", "")) == "brown" and not bool(brown_again.get("changed", true)) and gs.active_pk_penalty_until() == brown_keep_until, "Dying again while brown keeps the remaining timer unchanged (%d)" % gs.active_pk_penalty_until())
	gs.set_pk_now_override(float(brown_keep_until) + 0.5)
	gs._process(0.016)
	check(gs.active_pk_status() == "normal" and str(pk2_ch.get("pk_status", "")) == "normal", "GameSession._process expires the penalty automatically once the hour has passed")

	# 17-m) 클라우드 저장 JSON 왕복 — pk_status · pk_penalty_until 보존
	pk2_ch["pk_status"] = "brown"
	pk2_ch["pk_penalty_until"] = 1770003600
	var pk_save_json = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	check(typeof(pk_save_json) == TYPE_DICTIONARY and gs.import_save_data(pk_save_json), "Save data with PK penalty survives export → JSON → import")
	gs.set_active_slot(0)
	var pk_reloaded: Dictionary = gs.active_character()
	check(str(pk_reloaded.get("pk_status", "")) == "brown", "Reloaded character keeps pk_status=brown")
	check(int(pk_reloaded.get("pk_penalty_until", 0)) == 1770003600 and typeof(pk_reloaded.get("pk_penalty_until")) == TYPE_INT, "Reloaded pk_penalty_until is an int 1770003600 (JSON float normalized)")
	gs.set_pk_now_override(1770000000.0)
	check(gs.active_pk_status() == "brown" and gs.pk_penalty_remaining() == 3600 and is_equal_approx(gs.hunting_exp_multiplier(), 0.50), "Reloaded brown penalty still applies ×0.50 EXP with 3600 s remaining")
	var pk_corrupt = pk_save_json.duplicate(true)
	pk_corrupt["slots"][0]["pk_status"] = "purple"
	pk_corrupt["slots"][0]["pk_penalty_until"] = -99
	check(gs.import_save_data(pk_corrupt), "Corrupt pk_status save imports safely")
	gs.set_active_slot(0)
	check(gs.active_pk_status() == "normal" and int(gs.active_character().get("pk_penalty_until", -1)) == 0, "Unknown pk_status falls back to normal and negative timers clamp to 0")
	gs.set_pk_now_override(-1.0)

	# 17-n) 직업별 PK — 궁수 활(1.7s) · 법사 매직미사일(2.2s): 360px 원거리 · 명중 시 피해 · 사거리 밖 자동 접근
	gs.set_pk_now_override(-1.0)
	check(gs.set_active_slot(1) and str(gs.active_character().get("class", "")) == "ranger", "Slot 1 ranger is active for the ranged PK checks")
	gs.active_character()["hp"] = 300
	gs.active_character()["max_hp"] = 300
	var rk: Node = await _open_hunting_fresh(gs, 1)
	rk.set_process(false)
	check(rk.rival_actors().size() == 0, "Fresh ranger hunting scene has 0 fake rivals before presence injection")
	_freeze_monsters(rk, [])
	_place_player(rk, _L(150, 420))
	rk._apply_online_players([_remote_rival_payload("acc_harin", "접속하린", "ranger", "female", "ponytail", "black", 12, "normal", rk.player_actor().position + Vector2(300.0, 0.0))])
	var rv = _place_remote_rival(rk, "acc_harin", rk.player_actor().position + Vector2(300.0, 0.0))
	rv.rival_aggro = 0.0
	check(rv != null and rk.is_walkable(rv.position) and rk.player_actor().position.distance_to(rv.position) <= 360.0, "Rival PK target is walkable inside 360px (%.0fpx)" % rk.player_actor().position.distance_to(rv.position))
	rk.clear_target()
	rk._player_attack_cd = 0.0
	rk.fx_layer().clear_all()
	rk._rival_rng.seed = 555
	var ranger_hit: Dictionary = _expected_pk_damage(gs, rk, rv, 555)
	check(rk._attack_rival(rv), "Ranger can PK a rival from 300px without walking into melee")
	check(rk.fx_layer().projectile_count() == 1 and rk.fx_layer().projectile_kinds().has("arrow"), "Ranger PK launches a visible arrow projectile")
	check(rk.player_actor().is_attack_motion_active() and rk.player_actor().attack_motion_style() == "bow", "Ranger PK plays the bow-draw/fire motion")
	check(is_equal_approx(rk._player_attack_cd, 1.7), "Ranger PK uses the 1.7s attack interval (%.2f)" % rk._player_attack_cd)
	check(rv.rival_hp == rv.rival_max_hp, "Arrow PK damage is applied on impact, not at launch")
	check(not rk._attack_rival(rv), "Ranger PK attack is rejected while on cooldown")
	for i in range(12):
		rk.fx_layer()._process(0.05)
		if rv.rival_hp < rv.rival_max_hp:
			break
	check(rv.rival_hp == rv.rival_max_hp - int(ranger_hit["damage"]), "Arrow PK hits the rival for 10%% PK damage (raw %.1f → %d, hp %d/%d)" % [float(ranger_hit["raw"]), int(ranger_hit["damage"]), rv.rival_hp, rv.rival_max_hp])
	check(rk.fx_layer().projectile_count() == 0 and rk.fx_layer().burst_count() > 0, "Arrow PK impact consumes the projectile and spawns a burst")
	rv = _place_remote_rival(rk, "acc_harin", rk.player_actor().position + Vector2(480.0, 0.0))
	check(rk.player_actor().position.distance_to(rv.position) > 368.0, "Rival moved beyond 360px ranged range (%.0fpx)" % rk.player_actor().position.distance_to(rv.position))
	rk.clear_target()
	rk._player_attack_cd = 0.0
	check(not rk._attack_rival(rv), "Ranger cannot PK beyond 360px range")
	rv.rival_hp = rv.rival_max_hp
	rv.rival_aggro = 0.0
	rk._press_attack_on_rival(rv)
	check(rk.is_auto_approaching() and rk.target_actor() == rv, "Attacking an out-of-range rival starts auto-approach")
	for i in range(60):
		_step(rk, 0.05, 1)
		if rv.rival_hp < rv.rival_max_hp:
			break
	check(rv.rival_hp < rv.rival_max_hp, "After auto-approaching into 360px the ranger PKs the rival from range (hp %d/%d)" % [rv.rival_hp, rv.rival_max_hp])

	check(gs.set_active_slot(2) and str(gs.active_character().get("class", "")) == "mage", "Slot 2 mage is active for the magic PK checks")
	gs.active_character()["hp"] = 300
	gs.active_character()["max_hp"] = 300
	var mk: Node = await _open_hunting_fresh(gs, 1)
	mk.set_process(false)
	_freeze_monsters(mk, [])
	_place_player(mk, _L(150, 420))
	mk._apply_online_players([_remote_rival_payload("acc_harin", "접속하린", "ranger", "female", "ponytail", "black", 12, "normal", mk.player_actor().position + Vector2(300.0, 0.0))])
	var mv = _place_remote_rival(mk, "acc_harin", mk.player_actor().position + Vector2(300.0, 0.0))
	mv.rival_aggro = 0.0
	mk.clear_target()
	mk._player_attack_cd = 0.0
	mk.fx_layer().clear_all()
	mk._rival_rng.seed = 777
	var saved_mv_defense: float = mv.rival_defense
	mv.rival_defense = 999.0
	var mage_hit: Dictionary = _expected_pk_damage(gs, mk, mv, 777)
	check(mk._attack_rival(mv), "Mage can PK a rival from 300px with a magic missile")
	check(mk.fx_layer().projectile_count() == 1 and mk.fx_layer().projectile_kinds().has("magic_missile"), "Mage PK launches a visible magic missile")
	check(mk.player_actor().is_attack_motion_active() and mk.player_actor().attack_motion_style() == "magic", "Mage PK plays the staff-cast motion")
	check(is_equal_approx(mk._player_attack_cd, 2.2), "Mage PK uses the 2.2s attack interval (%.2f)" % mk._player_attack_cd)
	check(mv.rival_hp == mv.rival_max_hp, "Magic missile PK damage is applied on impact, not at launch")
	for i in range(12):
		mk.fx_layer()._process(0.05)
		if mv.rival_hp < mv.rival_max_hp:
			break
	check(mv.rival_hp == mv.rival_max_hp - int(mage_hit["damage"]), "Magic missile PK hits the rival for 10%% PK damage (raw %.1f → %d)" % [float(mage_hit["raw"]), int(mage_hit["damage"])])
	check(int(mage_hit["damage"]) == maxi(1, int(round(float(mage_hit["raw"]) * 0.10))), "Mage PK ignores the rival's 999 DEF — same 10%% damage as against 0 DEF (raw %.1f → %d)" % [float(mage_hit["raw"]), int(mage_hit["damage"])])
	mv.rival_defense = saved_mv_defense
	check(mk.fx_layer().projectile_count() == 0 and mk.fx_layer().burst_count() > 0, "Magic missile PK impact spawns a magic burst")
	check(not mk._attack_rival(mv), "Mage PK attack is rejected during the 2.2s cooldown")
	gs.set_pk_now_override(-1.0)


	# =====================================================================
	# 18) 실시간(WebSocket) PK · 채팅 연동 — pk_hit 브로드캐스트 · 피격/사망 · 말풍선
	# =====================================================================
	var cloud: Node = gs.cloud
	var saved_account: String = gs.account_id
	gs.account_id = "acc_me"
	cloud.rpc_mock = func(rpc_name, body):
		return {}
	cloud.realtime_outbox.clear()
	cloud.realtime_leave()
	cloud.realtime_outbox.clear()
	check(not cloud.is_realtime_connected() and cloud.realtime_map_id() == "", "realtime channel starts disconnected for the hunting ground checks")
	var rt_self_char := {"name": gs.character_name(gs.active_character()), "class": "mage", "gender": "male", "hair_style": "short_cut", "hair_color": "brown", "level": maxi(1, int(gs.active_character().get("level", 1)))}
	cloud.realtime_join("acc_me", rt_self_char, "hunt_1", mk.player_actor().position, "normal")
	var rt_join_ref: String = cloud.realtime_join_ref()
	check(str(cloud.realtime_map_id()) == "hunt_1" and not cloud.is_realtime_connected(), "realtime_join targets hunt_1 and waits for phx_reply ok")
	check(str(cloud.realtime_outbox[0].get("topic", "")) == "realtime:kingrpg:hunt_1", "hunting ground channel topic is realtime:kingrpg:hunt_1")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "phx_reply", "ref": rt_join_ref, "payload": {"status": "ok", "response": {}}}))
	check(cloud.is_realtime_connected() and cloud.realtime_map_id() == "hunt_1", "mock realtime channel joins realtime:kingrpg:hunt_1")

	# 라이벌 배치 — 실시간 채팅/이동/피격 대상
	var rt_rival_pos: Vector2 = mk._find_nearest_walkable(mk.player_actor().position + Vector2(90.0, 0.0))
	var rt_other_pos: Vector2 = mk._find_nearest_walkable(mk.player_actor().position + Vector2(0.0, 90.0))
	mk._apply_online_players([
		_remote_rival_payload("acc_harin", "접속하린", "ranger", "female", "ponytail", "black", 12, "normal", rt_rival_pos),
		_remote_rival_payload("acc_minsu", "접속민수", "warrior", "male", "short_cut", "brown", 8, "normal", rt_other_pos),
	])
	var rt_rival = mk._find_rival_by_account("acc_harin")
	check(rt_rival != null and mk._find_remote_actor("acc_harin") == rt_rival, "HuntingGround resolves a remote actor by account id from its rivals")

	# PK 피해 → pk_hit 브로드캐스트 (공격자 · 대상 · 피해 · killed)
	cloud.realtime_outbox.clear()
	rt_rival.rival_hp = rt_rival.rival_max_hp
	mk._apply_rival_damage(rt_rival, 25, false, "melee")
	var pk_frames: Array = _realtime_broadcast_frames(cloud.realtime_outbox, "pk_hit")
	check(pk_frames.size() == 1, "applying PK damage broadcasts one pk_hit frame (got %d)" % pk_frames.size())
	if pk_frames.size() == 1:
		var pk_body: Dictionary = pk_frames[0].get("payload", {}).get("payload", {})
		check(str(pk_frames[0].get("topic", "")) == "realtime:kingrpg:hunt_1", "pk_hit broadcast goes to realtime:kingrpg:hunt_1")
		check(str(pk_body.get("attacker_id", "")) == "acc_me" and str(pk_body.get("target_id", "")) == "acc_harin" and int(pk_body.get("damage", 0)) == 25 and bool(pk_body.get("killed", false)) == false, "pk_hit payload carries attacker acc_me · target acc_harin · damage 25 · killed false")
	cloud.realtime_outbox.clear()
	rt_rival.rival_hp = 5
	mk._apply_rival_damage(rt_rival, 12, false, "melee")
	pk_frames = _realtime_broadcast_frames(cloud.realtime_outbox, "pk_hit")
	check(pk_frames.size() == 1 and bool(pk_frames[0].get("payload", {}).get("payload", {}).get("killed", false)) == true and int(pk_frames[0].get("payload", {}).get("payload", {}).get("damage", 0)) == 12, "the killing blow broadcasts pk_hit with killed=true")

	# 이동 브로드캐스트 → 라이벌 목표 좌표 · pk_status 즉시 갱신 (시그널 경유)
	var rt_move_target: Vector2 = mk._find_nearest_walkable(rt_rival.position + Vector2(40.0, 0.0))
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "broadcast", "payload": {"type": "broadcast", "event": "move", "payload": {"account_id": "acc_harin", "map_id": "hunt_1", "pos_x": rt_move_target.x, "pos_y": rt_move_target.y, "pk_status": "red", "char_data": {"name": "접속하린", "class": "ranger", "gender": "female", "hair_style": "ponytail", "hair_color": "black", "level": 12}}}}))
	await _wait(1)
	var rt_target_pos: Vector2 = mk._online_player_data.get("acc_harin", {}).get("target_pos", Vector2.ZERO)
	check(rt_target_pos.distance_to(rt_move_target) <= 1.0 and rt_rival.pk_status == "red", "realtime move updates the rival's target position and pk_status in HuntingGround")
	check(rt_rival.get_instance_id() == mk._find_rival_by_account("acc_harin").get_instance_id(), "realtime updates reuse the existing rival actor")

	# 피격 — target_id == 내 계정이면 피해를 입고 HP가 준다 (시그널 경유)
	gs.active_character()["pk_status"] = "normal"
	gs.active_character()["pk_penalty_until"] = 0
	gs.active_character()["max_hp"] = 300
	gs.active_character()["hp"] = 200
	mk._player_dead = false
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "broadcast", "payload": {"type": "broadcast", "event": "pk_hit", "payload": {"attacker_id": "acc_harin", "target_id": "acc_me", "damage": 20, "killed": false}}}))
	check(int(gs.active_character().get("hp", 0)) == 180, "incoming pk_hit targeting me applies the damage (HP 200 → %d)" % int(gs.active_character().get("hp", 0)))
	check("\n".join(mk.chat_history()).contains("[PK] 접속하린에게 20 피해!"), "incoming pk_hit logs [PK] 접속하린에게 20 피해! in the chat")
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "broadcast", "payload": {"type": "broadcast", "event": "pk_hit", "payload": {"attacker_id": "acc_harin", "target_id": "acc_minsu", "damage": 50, "killed": true}}}))
	check(int(gs.active_character().get("hp", 0)) == 180, "incoming pk_hit for another target is ignored")

	# killed=true — 빨간 닉네임 상태로 사망하면 갈색 닉네임(1시간 · EXP -50%)까지 적용
	gs.set_pk_now_override(-1.0)
	gs.on_pk_kill()
	check(gs.active_pk_status() == "red", "attacker status is red before the lethal pk_hit arrives")
	gs.active_character()["hp"] = 15
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "broadcast", "payload": {"type": "broadcast", "event": "pk_hit", "payload": {"attacker_id": "acc_harin", "target_id": "acc_me", "damage": 12, "killed": true}}}))
	check(mk.is_player_dead(), "lethal pk_hit kills the player")
	check(gs.active_pk_status() == "brown", "dying from a lethal pk_hit while red applies the brown nickname penalty")
	check("\n".join(mk.chat_history()).contains("빨간 닉네임 상태로 쓰러졌습니다"), "the PK death chat explains the brown nickname penalty")
	check(int(gs.active_character().get("hp", 0)) == int(round(float(gs.active_character().get("max_hp", 100)) * mk.DEATH_REVIVE_HP_RATIO)), "PK death revives with the same 50%% HP rule as other deaths")

	# 실시간 채팅 수신 — 라이벌 말풍선 + 채팅 로그 (시그널 경유)
	cloud.handle_realtime_message_text(JSON.stringify({"topic": "realtime:kingrpg:hunt_1", "event": "broadcast", "payload": {"type": "broadcast", "event": "chat", "payload": {"account_id": "acc_harin", "nickname": "접속하린", "text": "사냥 같이해요"}}}))
	check(rt_rival.has_bubble() and rt_rival.bubble_text() == "사냥 같이해요", "realtime chat shows the speech bubble on the hunting rival")
	check("\n".join(mk.chat_history()).contains("[접속하린]: 사냥 같이해요"), "realtime chat appends to the hunting chat log")

	# =====================================================================
	# v13 사냥터 드랍 장비 — 몬스터 드랍은 고급(uncommon · 초록)만, 네임드 보스도 고급 확률 드랍, 상점 장비보다 성능 우위
	# =====================================================================
	# v14: 보스 전용 드랍 — 왕슬라임 Lv.5 · 황금 돼지 Lv.5+Lv.10 · 대왕 멧돼지 Lv.10 uncommon
	#      · 모든 몬스터/보스 드랍에서 장신구(반지·목걸이·벨트) 제외 · 잡몹은 장비 드랍 없음
	var drop_unknown_grade: Array = []
	var drop_in_shop: Array = []
	var drop_ids_seen: Dictionary = {}
	var drop_ids_by_slot: Dictionary = {}
	var regular_gear_drops: Array = []
	var accessory_drops: Array = []
	var drops_by_boss: Dictionary = {}
	for sid in mk.SPECIES.keys():
		var sid_drop_ids: Dictionary = {}
		for entry in mk.SPECIES[sid].get("drops", []):
			var did: String = str(entry["id"])
			sid_drop_ids[did] = true
			if not gs.is_equipment_item(did):
				continue
			var dinfo: Dictionary = gs.item_info(did)
			var dslot: String = str(dinfo.get("slot", ""))
			if ["ring", "necklace", "belt"].has(dslot):
				accessory_drops.append("%s:%s" % [str(sid), did])
			if not bool(mk.SPECIES[sid].get("named", false)):
				regular_gear_drops.append("%s:%s" % [str(sid), did])
			drop_ids_seen[did] = true
			if not drop_ids_by_slot.has(dslot):
				drop_ids_by_slot[dslot] = {}
			drop_ids_by_slot[dslot][did] = true
			if gs.item_grade(did) != "uncommon":
				drop_unknown_grade.append("%s:%s:%s" % [str(sid), did, gs.item_grade(did)])
			if gs.SHOP_ITEM_IDS.has(did):
				drop_in_shop.append(did)
		drops_by_boss[sid] = sid_drop_ids
	check(drop_unknown_grade.is_empty(), "v14: Every hunting-ground drop equipment is uncommon(green) — bad: %s" % str(drop_unknown_grade))
	check(drop_in_shop.is_empty(), "v14: No hunting-ground drop equipment is sold in the Town Shop — bad: %s" % str(drop_in_shop))
	check(regular_gear_drops.is_empty(), "v14: Regular monsters drop NO equipment — boss-specific drops only (bad: %s)" % str(regular_gear_drops))
	check(accessory_drops.is_empty(), "v14: Accessories (ring · necklace · belt) are removed from ALL boss/monster drop tables (bad: %s)" % str(accessory_drops))
	var u5_drops: Dictionary = {}
	var u10_drops: Dictionary = {}
	for did_seen in drop_ids_seen.keys():
		var dreq: int = gs.item_req_level(str(did_seen))
		if dreq == 5:
			u5_drops[did_seen] = true
		elif dreq == 10:
			u10_drops[did_seen] = true
	check(drop_ids_seen.size() == 30 and u5_drops.size() == 15 and u10_drops.size() == 15, "v16: Boss drop tables cover 30 uncommon combat pieces = 15 Lv.5 + 15 Lv.10 (offhand removed — got %d = %d + %d)" % [drop_ids_seen.size(), u5_drops.size(), u10_drops.size()])
	var v14_slot_cover: Dictionary = {}
	for did_cover in drop_ids_seen.keys():
		var cinfo: Dictionary = gs.item_info(str(did_cover))
		v14_slot_cover["%s|%s|%d" % [str(cinfo.get("slot", "")), str(cinfo.get("class", "")), int(cinfo.get("req_level", 0))]] = true
	var cover_missing: Array = []
	for slot_c in ["weapon", "helmet", "armor", "gloves", "boots"]:
		for cls_c in ["warrior", "ranger", "mage"]:
			for req_c in [5, 10]:
				if not v14_slot_cover.has("%s|%s|%d" % [slot_c, cls_c, req_c]):
					cover_missing.append("%s/%s/Lv.%d" % [cls_c, slot_c, req_c])
	check(cover_missing.is_empty(), "v16: Boss drop gear covers 5 combat slots (no offhand) × 3 classes × Lv.5/Lv.10 uncommon — missing: %s" % str(cover_missing))
	var offhand_drops_seen: Array = []
	for did_off in drop_ids_seen.keys():
		if str(gs.item_info(str(did_off)).get("slot", "")) == "offhand":
			offhand_drops_seen.append(str(did_off))
	check(offhand_drops_seen.is_empty(), "v16: No offhand (방패·화살통·보주) appears in any boss drop table — bad: %s" % str(offhand_drops_seen))
	var slime_king_u5: int = 0
	var slime_king_u10: int = 0
	for did_k in drops_by_boss["slime_king"].keys():
		if gs.is_equipment_item(str(did_k)):
			if gs.item_req_level(str(did_k)) == 5:
				slime_king_u5 += 1
			elif gs.item_req_level(str(did_k)) == 10:
				slime_king_u10 += 1
	check(slime_king_u5 == 15 and slime_king_u10 == 0, "v16: 왕슬라임 drops Lv.5 uncommon 5-slot gear only (15 pieces · got u5=%d u10=%d)" % [slime_king_u5, slime_king_u10])
	var pig_king_u5: int = 0
	var pig_king_u10: int = 0
	for did_p in drops_by_boss["pig_king"].keys():
		if gs.is_equipment_item(str(did_p)):
			if gs.item_req_level(str(did_p)) == 5:
				pig_king_u5 += 1
			elif gs.item_req_level(str(did_p)) == 10:
				pig_king_u10 += 1
	check(pig_king_u5 == 15 and pig_king_u10 == 15, "v16: 황금 돼지 drops BOTH Lv.5 and Lv.10 uncommon gear (u5=%d · u10=%d)" % [pig_king_u5, pig_king_u10])
	var boar_king_u5: int = 0
	var boar_king_u10: int = 0
	for did_b in drops_by_boss["boar_king"].keys():
		if gs.is_equipment_item(str(did_b)):
			if gs.item_req_level(str(did_b)) == 5:
				boar_king_u5 += 1
			elif gs.item_req_level(str(did_b)) == 10:
				boar_king_u10 += 1
	check(boar_king_u5 == 0 and boar_king_u10 == 15, "v16: 대왕 멧돼지 drops Lv.10 uncommon gear only (15 pieces · got u5=%d u10=%d)" % [boar_king_u5, boar_king_u10])
	# 실제 굴림 — 보스 roll_loot 이 Lv.5/Lv.10 장비를 확률대로 뽑는다
	var boss_rng := RandomNumberGenerator.new()
	boss_rng.seed = 20261226
	var king_roll_gear: Dictionary = {}
	var pig_roll_gear: Dictionary = {}
	var boar_roll_gear: Dictionary = {}
	for i in range(260):
		for d in mk.roll_loot("slime_king", boss_rng):
			if gs.is_equipment_item(str(d["id"])):
				king_roll_gear[d["id"]] = true
		for d in mk.roll_loot("pig_king", boss_rng):
			if gs.is_equipment_item(str(d["id"])):
				pig_roll_gear[d["id"]] = true
		for d in mk.roll_loot("boar_king", boss_rng):
			if gs.is_equipment_item(str(d["id"])):
				boar_roll_gear[d["id"]] = true
	var king_lv5_only: bool = true
	for kid in king_roll_gear.keys():
		if gs.item_req_level(str(kid)) != 5:
			king_lv5_only = false
	check(king_roll_gear.size() >= 10 and king_lv5_only, "v16: roll_loot(slime_king) yields a broad spread of Lv.5 uncommon gear (%d/15 pieces)" % king_roll_gear.size())
	var pig_u5_seen: int = 0
	var pig_u10_seen: int = 0
	for pid_r in pig_roll_gear.keys():
		if gs.item_req_level(str(pid_r)) == 5:
			pig_u5_seen += 1
		elif gs.item_req_level(str(pid_r)) == 10:
			pig_u10_seen += 1
	check(pig_u5_seen > 0 and pig_u10_seen > 0 and pig_roll_gear.size() >= 20, "v16: roll_loot(pig_king) yields both Lv.5 and Lv.10 gear (u5=%d · u10=%d)" % [pig_u5_seen, pig_u10_seen])
	var boar_lv10_only: bool = true
	for bid_r in boar_roll_gear.keys():
		if gs.item_req_level(str(bid_r)) != 10:
			boar_lv10_only = false
	check(boar_roll_gear.size() >= 10 and boar_lv10_only, "v16: roll_loot(boar_king) yields Lv.10 uncommon gear (%d/15 pieces)" % boar_roll_gear.size())

	# 상점 장비 성능 < 드랍 장비 성능 (같은 부위 · 같은 등급 요구 레벨 이상)
	var score_of := func(item_id: String) -> int:
		var b: Dictionary = gs.item_bonus(item_id)
		return int(b.get("atk", 0)) * 10 + int(b.get("def", 0)) * 10 + int(b.get("hp", 0)) + int(b.get("mp", 0)) + (int(b.get("str", 0)) + int(b.get("vit", 0)) + int(b.get("int", 0)) + int(b.get("dex", 0)) + int(b.get("mp_stat", 0)) + int(b.get("luk", 0))) * 10
	var balance_bad: Array = []
	for shop_gid in gs.SHOP_ITEM_IDS:
		if gs.is_stackable(str(shop_gid)):
			continue
		var shop_slot: String = str(gs.item_info(str(shop_gid)).get("slot", ""))
		var shop_req: int = gs.item_req_level(str(shop_gid))
		var shop_score: int = int(score_of.call(str(shop_gid)))
		var slot_drops: Dictionary = drop_ids_by_slot.get(shop_slot, {})
		for drop_did in slot_drops.keys():
			if gs.item_req_level(str(drop_did)) < shop_req:
				continue
			if int(score_of.call(str(drop_did))) <= shop_score:
				balance_bad.append("%s(%d) vs %s(%d)" % [str(shop_gid), shop_score, str(drop_did), int(score_of.call(str(drop_did)))])
	check(balance_bad.is_empty(), "Every Town Shop equipment is strictly weaker than hunting-ground drop gear of the same slot at same/higher req_level — bad: %s" % str(balance_bad))
	# v14: 같은 부위 · 같은 직업 · 같은 티어에서 상점 normal < 보스 드랍 uncommon (모든 6부위 · 3직업 × Lv.5/Lv.10)
	var same_tier_bad: Array = []
	for shop_gid in gs.SHOP_ITEM_IDS:
		if gs.is_stackable(str(shop_gid)):
			continue
		var sinfo: Dictionary = gs.item_info(str(shop_gid))
		var s_req: int = int(sinfo.get("req_level", 0))
		if s_req != 5 and s_req != 10:
			continue
		var shop_score_st: int = int(score_of.call(str(shop_gid)))
		for drop_did in drop_ids_seen.keys():
			var dinfo2: Dictionary = gs.item_info(str(drop_did))
			if str(dinfo2.get("slot", "")) != str(sinfo.get("slot", "")) or str(dinfo2.get("class", "")) != str(sinfo.get("class", "")) or int(dinfo2.get("req_level", 0)) != s_req:
				continue
			if shop_score_st >= int(score_of.call(str(drop_did))):
				same_tier_bad.append("%s vs %s" % [str(shop_gid), str(drop_did)])
	check(same_tier_bad.is_empty(), "v14: At the same tier/slot/class, every Town Shop normal item is strictly weaker than the boss-drop uncommon item — bad: %s" % str(same_tier_bad))

	# v14: 월드맵 서브존 칩 — 돼지 서식지 핀의 [2] 버튼으로 돼지 서식지 2(zone 5)로 바로 입장
	var v14_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(v14_town)
	current_scene = v14_town
	await _wait(4)
	var v14_portal: Node = null
	for npc in v14_town.npc_actors():
		if npc.npc_kind == "portal":
			v14_portal = npc
	_place_player_near(v14_town, v14_portal)
	await _wait(3)
	await _tap(_actor_screen_pos(v14_portal))
	await _wait(2)
	if not (_find(v14_town, "FieldMapModal") as Control).visible:
		await _tap(_actor_screen_pos(v14_portal))
		await _wait(2)
	var v14_map: Control = _find(v14_town, "FieldMapModal") as Control
	check(v14_map != null and v14_map.visible, "v14: Town portal reopens the illustrated world map for the sub-zone chip test")
	var v14_world_tex: TextureRect = _find(v14_town, "WorldMapTexture") as TextureRect
	check(v14_world_tex != null and v14_world_tex.texture != null and v14_world_tex.texture.resource_path.ends_with("world_map.png"), "v14: FieldMapModal has the world_map.png texture")
	var pig_chip_2: Button = _find(v14_town, "FieldZoneButton_pig_2") as Button
	check(pig_chip_2 != null and int(pig_chip_2.get_meta("zone", 0)) == 5 and str(pig_chip_2.get_meta("region_id", "")) == "pig", "v14: pig pin sub-zone chip [2] maps to zone 5 (돼지 서식지 2)")
	await _tap_control(pig_chip_2)
	await _wait_seconds(0.5)
	await _wait(4)
	var v14_hunt: Node = current_scene
	var v14_hunt_ok: bool = v14_hunt != null and v14_hunt.get_script() != null and str(v14_hunt.get_script().resource_path).ends_with("HuntingGround.gd")
	check(v14_hunt_ok and gs.hunting_zone == 5 and gs.hunting_prev_zone == 0, "v14: Tapping map pin sub-zone [2] enters 돼지 서식지 2 directly (zone=%d · script=%s)" % [gs.hunting_zone, str(v14_hunt.get_script().resource_path) if v14_hunt != null and v14_hunt.get_script() != null else "null"])
	if v14_hunt_ok:
		v14_hunt.set_process(false)
		check(v14_hunt.zone_name() == "돼지 서식지 2", "v14: World-map sub-zone entry lands on 돼지 서식지 2 (%s)" % v14_hunt.zone_name())

	# 드랍 로그 색상 아키텍처 — 채팅 RichText 변환(고급 초록 · 희귀 파랑 · 유니크 보라 · 전설 검붉은색; 희귀 이상은 추후 콘텐츠용)
	var grade_markup: String = mk._chat_markup_line("획득: {{UNCOMMON}}기사단의 장검{{/UNCOMMON}} · {{RARE}}왕실 대검{{/RARE}} · {{UNIQUE}}심연의 마검{{/UNIQUE}} · {{LEGENDARY}}용살자의 성검{{/LEGENDARY}}")
	check(grade_markup.contains("[color=#59eb73]기사단의 장검[/color]") and grade_markup.contains("[color=#59adff]왕실 대검[/color]") and grade_markup.contains("[color=#bf66ff]심연의 마검[/color]") and grade_markup.contains("[color=#c71f2e]용살자의 성검[/color]"), "Drop log grade colors ready: uncommon green · rare blue · unique purple · legendary dark crimson (%s)" % grade_markup)

	# =====================================================================
	# v16 보조무기 제작 전용 · Lv.30/40 사냥터 제작상인 · Lv.48 11~12구역 보스 드랍
	# =====================================================================
	# 1) 일반 구역(1~9, Lv.1~15)에는 제작상인이 없다 — 현재 돼지 서식지 2(zone 5) 확인
	check(mk.field_crafter_tier() == "" and mk.field_crafter_actor() == null, "v16: Current Lv.5~10 zone has no field crafter (tier empty, actor null)")
	var v16_talk_gone: Button = _find(mk, "FieldTalkButton") as Button
	check(v16_talk_gone != null and not v16_talk_gone.visible, "v16: FieldTalkButton (대화) is hidden where no crafter exists")
	check(mk.crafter_tier_for_level(20) == "" and mk.crafter_tier_for_level(29) == "" and mk.crafter_tier_for_level(30) == "field_30" and mk.crafter_tier_for_level(35) == "field_30" and mk.crafter_tier_for_level(39) == "field_30" and mk.crafter_tier_for_level(40) == "field_40" and mk.crafter_tier_for_level(48) == "field_40" and mk.crafter_tier_for_level(50) == "field_40", "v16: HuntingGround.crafter_tier_for_level maps <30 none · 30~39 field_30 · 40+ field_40")
	check(mk.zone_region_level(1) == 1 and mk.zone_region_level(4) == 5 and mk.zone_region_level(7) == 10, "v16: ZONE_REGION_LEVEL maps zone 1~3 → 1 · 4~6 → 5 · 7~9 → 10")

	# 테스트 캐릭터 준비 (슬롯 0 전사 원규 · Lv.40 · 자금 · 재료)
	check(gs.set_active_slot(0) and str(gs.active_character().get("class", "")) == "warrior", "v16: Slot 0 warrior (원규) is active for the field crafter tests")
	gs.active_character()["level"] = 40
	gs.active_character()["gold"] = 300000
	check(gs.grant_item("king_boar_tusk", 6) and gs.grant_item("boar_red_mane", 20) and gs.grant_item("boar_tusk", 20) and gs.grant_item("dark_gel", 10), "v16: grant field crafting materials to the test character")

	# 2) Lv.30 구역(오버라이드 30) — 30제 제작상인 출현 · 대화 · FieldCrafterModal · 제작
	gs.hunting_zone_level_override = 30
	var fc30: Node = await _open_hunting_fresh(gs, 1)
	var v16_fc30_is_hunt: bool = fc30 != null and fc30.get_script() != null and str(fc30.get_script().resource_path).ends_with("HuntingGround.gd")
	check(v16_fc30_is_hunt and fc30.field_crafter_tier() == "field_30", "v16: A hunting ground at Lv.30 gets the field_30 crafter (tier %s)" % (fc30.field_crafter_tier() if fc30 != null else "<null>"))
	var crafter30 = fc30.field_crafter_actor()
	check(crafter30 != null and crafter30.is_npc and crafter30.npc_kind == "field_crafter" and crafter30.roleplate_text() == "[제작상인]" and crafter30.actor_name.contains("제작상인") and crafter30.actor_name.contains("30제"), "v16: Field crafter NPC spawns as 30제 제작상인 with [제작상인] tag (%s / %s)" % [str(crafter30.actor_name) if crafter30 != null else "<null>", str(crafter30.roleplate_text()) if crafter30 != null else "<null>"])
	check(crafter30 != null and fc30.all_town_actors().has(crafter30) and crafter30.is_targetable(), "v16: Field crafter is registered in the actor list and is targetable")
	var v16_talk_btn30: Button = _find(fc30, "FieldTalkButton") as Button
	check(v16_talk_btn30 != null and v16_talk_btn30.visible and v16_talk_btn30.text.contains("대화"), "v16: FieldTalkButton [💬 대화] is visible next to the crafter")
	_place_player_near(fc30, crafter30)
	await _wait(3)
	await _tap_control(v16_talk_btn30)
	await _wait(3)
	var fc_modal30: Control = fc30.field_crafter_modal()
	check(fc_modal30 != null and fc_modal30.visible and fc30.active_overlay() == fc_modal30, "v16: Tapping 대화 opens the FieldCrafterModal")
	check(fc30.field_crafter_body_text().contains("Lv.30") and fc30.field_crafter_body_text().contains("30제 제작상인") and fc30.field_crafter_body_text().contains("Lv.48") and fc30.field_crafter_body_text().contains("11~12구역"), "v16: FieldCrafterModal(30) explains Lv.30 crafting and where Lv.48 comes from (%s)" % fc30.field_crafter_body_text())
	var v16_f30_expected: Array = ["craft_30_warrior_sword_30", "craft_30_warrior_shield_30", "craft_30_warrior_helm_30", "craft_30_warrior_armor_30", "craft_30_warrior_gloves_30", "craft_30_warrior_boots_30"]
	var v16_f30_missing: Array = []
	for rid30 in v16_f30_expected:
		if fc30.field_crafter_recipe_button(str(rid30)) == null:
			v16_f30_missing.append(str(rid30))
	check(v16_f30_missing.is_empty(), "v16: FieldCrafterModal(30) lists all 6 Lv.30 warrior recipes — sword·shield·helm·armor·gloves·boots (missing %s)" % str(v16_f30_missing))
	check(fc30.field_crafter_recipe_button("craft_40_warrior_sword_40") == null and fc30.field_crafter_recipe_button("craft_oak_shield") == null and fc30.field_crafter_recipe_button("craft_30_ranger_bow_30") == null, "v16: FieldCrafterModal(30) shows only Lv.30 own-class recipes (no Lv.40 · no town offhand · no other class)")
	var f30_btn0: Button = fc30.field_crafter_recipe_button("craft_30_warrior_shield_30")
	check(f30_btn0 != null and f30_btn0.text.contains("왕국 기사의 방패") and f30_btn0.text.contains("9,000 G") and bool(f30_btn0.get_meta("craftable", false)), "v16: Lv.30 recipe button shows the item name + gold cost and is craftable with materials in hand (%s)" % (f30_btn0.text if f30_btn0 != null else "<null>"))
	# 골드를 잠시 0으로 만들어 잠금 표시 + 실패 안내 확인 → 원복
	var v16_saved_gold: int = int(gs.active_character().get("gold", 0))
	gs.active_character()["gold"] = 0
	fc30.open_field_crafter_modal("field_30")
	await _wait(2)
	var f30_btn_locked: Button = fc30.field_crafter_recipe_button("craft_30_warrior_shield_30")
	check(f30_btn_locked != null and not bool(f30_btn_locked.get_meta("craftable", true)) and f30_btn_locked.text.contains("✗"), "v16: Without enough gold the Lv.30 recipe button is marked not craftable (✗) (%s)" % (f30_btn_locked.text if f30_btn_locked != null else "<null>"))
	fc30._on_field_craft_recipe_pressed("craft_30_warrior_shield_30")
	check(fc30.field_crafter_status_text().contains("골드가 부족"), "v16: Field crafter refuses crafting when gold is short (%s)" % fc30.field_crafter_status_text())
	gs.active_character()["gold"] = v16_saved_gold
	fc30.open_field_crafter_modal("field_30")
	await _wait(2)
	var f30_btn_ready: Button = fc30.field_crafter_recipe_button("craft_30_warrior_shield_30")
	check(f30_btn_ready != null and bool(f30_btn_ready.get_meta("craftable", false)), "v16: With materials + gold the Lv.30 shield recipe becomes craftable")
	var v16_f30_gold_before: int = int(gs.active_character().get("gold", 0))
	var v16_f30_tusk_before: int = gs.inventory_item_count("king_boar_tusk")
	await _tap_control(f30_btn_ready)
	await _wait(3)
	var v16_has_shield30: bool = false
	for item_f30 in gs.active_inventory():
		if str(item_f30.get("id", "")) == "warrior_shield_30":
			v16_has_shield30 = true
	check(v16_has_shield30, "v16: Tapping the Lv.30 recipe crafts warrior_shield_30 into the bag")
	check(gs.inventory_item_count("king_boar_tusk") == v16_f30_tusk_before - 1 and int(gs.active_character().get("gold", 0)) == v16_f30_gold_before - 9000, "v16: Lv.30 shield craft consumes 1 king_boar_tusk + materials and 9,000 G (gold %d → %d)" % [v16_f30_gold_before, int(gs.active_character().get("gold", 0))])
	check(fc30.field_crafter_status_text().contains("제작 완성") and fc30.field_crafter_status_text().contains("왕국 기사의 방패"), "v16: Field crafter status confirms 제작 완성 · 왕국 기사의 방패 (%s)" % fc30.field_crafter_status_text())

	# FieldCrafterModal 스크롤 — Android 터치 드래그 · 자식 컨테이너 PASS · 드래그 중 오제작 없음
	var fc_scroll: ScrollContainer = _find(fc30, "FieldCrafterScroll") as ScrollContainer
	check(fc_scroll != null and bool(fc_scroll.get_meta("touch_scroll_ready", false)) and fc_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and fc_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and not fc_scroll.follow_focus, "v16 scroll: FieldCrafterScroll is set up for touch scroll (horizontal DISABLED · vertical AUTO · follow_focus off)")
	check(fc_scroll != null and fc_scroll.mouse_filter == Control.MOUSE_FILTER_PASS and _scroll_containers_pass(fc_scroll) and (fc30._field_crafter_list as Control).mouse_filter == Control.MOUSE_FILTER_PASS, "v16 scroll: FieldCrafterScroll and FieldCrafterList are MOUSE_FILTER_PASS")
	var fc_scroll_before: int = fc_scroll.scroll_vertical
	var v16_f30_gold_before_drag: int = int(gs.active_character().get("gold", 0))
	var v16_f30_tusk_before_drag: int = gs.inventory_item_count("king_boar_tusk")
	await _drag_scroll_up(fc_scroll, 10, 22.0)
	check(fc_scroll.scroll_vertical > fc_scroll_before, "v16 scroll: Dragging up on FieldCrafterScroll scrolls it (scroll_vertical %d → %d)" % [fc_scroll_before, fc_scroll.scroll_vertical])
	check(int(gs.active_character().get("gold", 0)) == v16_f30_gold_before_drag and gs.inventory_item_count("king_boar_tusk") == v16_f30_tusk_before_drag, "v16 scroll: Drag-scrolling on FieldCrafterModal does NOT craft accidentally")
	# 모달 내부 제작 차단 — 마을 전용 레시피는 사냥터 제작상인에게서 거부
	var f30_wrong_res: Dictionary = gs.craft_item("craft_oak_shield", "field_30")
	check(not bool(v16_has_wrong(f30_wrong_res)) and str(f30_wrong_res.get("error", "")).contains("마을 대장장이"), "v16: Town offhand recipe is refused by the field crafter (%s)" % str(f30_wrong_res.get("error", "")))
	await _tap_control(_find(fc30, "FieldCrafterCloseButton"))
	await _wait(2)
	check(not fc_modal30.visible, "v16: FieldCrafterCloseButton closes the FieldCrafterModal")

	# 사냥터 메뉴 도감 · 안내 스크롤도 터치로 굴러간다
	var v16_menu_btn30: Button = _find(fc30, "MenuButton") as Button
	await _tap_control(v16_menu_btn30)
	await _wait(2)
	await _tap_control(_find(fc30, "MenuTab_codex"))
	await _wait(2)
	var hunt_codex_scroll: ScrollContainer = _find(fc30, "CodexScroll") as ScrollContainer
	check(hunt_codex_scroll != null and bool(hunt_codex_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(hunt_codex_scroll), "v16 scroll: HuntingGround 도감 CodexScroll is touch-scroll ready with PASS child containers")
	var hunt_codex_before: int = hunt_codex_scroll.scroll_vertical
	await _drag_scroll_up(hunt_codex_scroll, 16, 22.0)
	check(hunt_codex_scroll.scroll_vertical > hunt_codex_before, "v16 scroll: Dragging up on the HuntingGround 도감 scrolls it (scroll_vertical %d → %d)" % [hunt_codex_before, hunt_codex_scroll.scroll_vertical])
	await _tap_control(_find(fc30, "MenuTab_settings"))
	await _wait(2)
	var hunt_guide_scroll: ScrollContainer = _find(fc30, "GuideScroll") as ScrollContainer
	check(hunt_guide_scroll != null and bool(hunt_guide_scroll.get_meta("touch_scroll_ready", false)) and _scroll_containers_pass(hunt_guide_scroll), "v16 scroll: HuntingGround 안내·설정 GuideScroll is touch-scroll ready with PASS child containers")
	var hunt_guide_before: int = hunt_guide_scroll.scroll_vertical
	await _drag_scroll_up(hunt_guide_scroll, 16, 22.0)
	check(hunt_guide_scroll.scroll_vertical > hunt_guide_before, "v16 scroll: Dragging up on the HuntingGround 안내·설정 guide scrolls it (scroll_vertical %d → %d)" % [hunt_guide_before, hunt_guide_scroll.scroll_vertical])
	await _tap_control(_find(fc30, "MenuCloseButton"))
	await _wait(1)

	# 3) Lv.40 구역(오버라이드 40) — 40제 제작상인 · FieldCrafterModal(40) · 제작
	gs.hunting_zone_level_override = 40
	var fc40: Node = await _open_hunting_fresh(gs, 1)
	check(fc40 != null and fc40.field_crafter_tier() == "field_40", "v16: A hunting ground at Lv.40 gets the field_40 crafter (tier %s)" % (fc40.field_crafter_tier() if fc40 != null else "<null>"))
	var crafter40 = fc40.field_crafter_actor()
	check(crafter40 != null and crafter40.npc_kind == "field_crafter" and crafter40.actor_name.contains("40제") and crafter40.get_meta("crafter_tier", "") == "field_40", "v16: Field crafter NPC is 40제 제작상인 with metadata crafter_tier=field_40 (%s)" % (str(crafter40.actor_name) if crafter40 != null else "<null>"))
	_place_player_near(fc40, crafter40)
	await _wait(3)
	fc40._on_talk_pressed()
	await _wait(3)
	var fc_modal40: Control = fc40.field_crafter_modal()
	check(fc_modal40 != null and fc_modal40.visible and fc40.field_crafter_body_text().contains("Lv.40") and fc40.field_crafter_body_text().contains("40제 제작상인"), "v16: FieldCrafterModal(40) explains Lv.40 crafting (%s)" % fc40.field_crafter_body_text())
	var v16_f40_expected: Array = ["craft_40_warrior_sword_40", "craft_40_warrior_shield_40", "craft_40_warrior_helm_40", "craft_40_warrior_armor_40", "craft_40_warrior_gloves_40", "craft_40_warrior_boots_40"]
	var v16_f40_missing: Array = []
	for rid40 in v16_f40_expected:
		if fc40.field_crafter_recipe_button(str(rid40)) == null:
			v16_f40_missing.append(str(rid40))
	check(v16_f40_missing.is_empty(), "v16: FieldCrafterModal(40) lists all 6 Lv.40 warrior recipes — sword·shield·helm·armor·gloves·boots (missing %s)" % str(v16_f40_missing))
	check(fc40.field_crafter_recipe_button("craft_30_warrior_sword_30") == null and fc40.field_crafter_recipe_button("craft_48_warrior_sword_48") == null, "v16: FieldCrafterModal(40) shows only Lv.40 recipes (no Lv.30 · no Lv.48)")
	var f40_btn_ready: Button = fc40.field_crafter_recipe_button("craft_40_warrior_sword_40")
	check(f40_btn_ready != null and bool(f40_btn_ready.get_meta("craftable", false)), "v16: With materials + gold the Lv.40 sword recipe is craftable")
	var v16_f40_gold_before: int = int(gs.active_character().get("gold", 0))
	await _tap_control(f40_btn_ready)
	await _wait(3)
	var v16_has_sword40: bool = false
	for item_f40 in gs.active_inventory():
		if str(item_f40.get("id", "")) == "warrior_sword_40":
			v16_has_sword40 = true
	check(v16_has_sword40 and int(gs.active_character().get("gold", 0)) == v16_f40_gold_before - 20000, "v16: Tapping the Lv.40 recipe crafts warrior_sword_40 and deducts 20,000 G")
	var f40_wrong30: Dictionary = gs.craft_item("craft_30_warrior_sword_30", "field_40")
	check(not bool(v16_has_wrong(f40_wrong30)) and str(f40_wrong30.get("error", "")).contains("Lv.30 사냥터 제작상인"), "v16: field_40 crafter refuses Lv.30 recipes (%s)" % str(f40_wrong30.get("error", "")))
	# Lv.30·40 제작 버튼은 마을 대장장이 [제작]에서는 잠겨 있다 (이미 Town 테스트에서 확인 · 여기서는 GameSession 게이팅 재확인)
	check(gs.craft_block_reason("craft_30_warrior_sword_30", "town").contains("Lv.30 사냥터 제작상인") and gs.craft_block_reason("craft_40_warrior_sword_40", "town").contains("Lv.40 사냥터 제작상인"), "v16: Town Blacksmith (via=town) refuses Lv.30/40 field recipes")

	# 4) Lv.48 장비 = 11~12구역 보스 전용 드랍
	var v16_lv48: Array = []
	for iid48h in gs.ITEM_INFO.keys():
		if gs.is_equipment_item(str(iid48h)) and gs.item_req_level(str(iid48h)) == 48:
			v16_lv48.append(str(iid48h))
	v16_lv48.sort()
	var v16_t11: Array = fc40.region_boss_drop_table(11)
	var v16_t12: Array = fc40.region_boss_drop_table(12)
	var v16_t11_ids: Array = []
	var v16_t12_ids: Array = []
	for e_t11 in v16_t11:
		v16_t11_ids.append(str(e_t11["id"]))
	for e_t12 in v16_t12:
		v16_t12_ids.append(str(e_t12["id"]))
	v16_t11_ids.sort()
	v16_t12_ids.sort()
	check(v16_lv48.size() == 18 and v16_t11_ids == v16_lv48 and v16_t12_ids == v16_lv48, "v16: Region 11 and 12 boss drop tables hold exactly the 18 Lv.48 equipment pieces (got 11:%d · 12:%d · lv48:%d)" % [v16_t11_ids.size(), v16_t12_ids.size(), v16_lv48.size()])
	var v16_other_tables: Array = []
	for rn in range(1, 13):
		if rn != 11 and rn != 12 and fc40.region_boss_drop_table(rn).size() > 0:
			v16_other_tables.append(rn)
	check(v16_other_tables.is_empty(), "v16: Regions other than 11–12 have no Lv.48 boss drop table (bad: %s)" % str(v16_other_tables))
	var v16_t11_bad: Array = []
	for entry11 in v16_t11:
		var id11: String = str(entry11["id"])
		if gs.item_req_level(id11) != 48 or gs.SHOP_ITEM_IDS.has(id11) or not gs.craft_recipe("craft_48_" + id11).is_empty():
			v16_t11_bad.append(id11 + ":bad_route")
		var found_craft48: bool = false
		for rc48 in gs.CRAFT_RECIPES:
			if str(rc48.get("result", "")) == id11:
				found_craft48 = true
		if found_craft48:
			v16_t11_bad.append(id11 + ":craftable")
	check(v16_t11_bad.is_empty(), "v16: Lv.48 boss drops are tagged req_level 48 and are neither sold in the shop nor craftable — bad: %s" % str(v16_t11_bad))
	var v16_rng := RandomNumberGenerator.new()
	v16_rng.seed = 20261224
	var v16_roll11_seen: Dictionary = {}
	var v16_roll12_seen: Dictionary = {}
	for i in range(220):
		for d11r in fc40.roll_region_boss_loot(11, v16_rng):
			v16_roll11_seen[str(d11r["id"])] = true
		for d12r in fc40.roll_region_boss_loot(12, v16_rng):
			v16_roll12_seen[str(d12r["id"])] = true
	check(v16_roll11_seen.size() >= 12 and v16_roll12_seen.size() >= 12, "v16: roll_region_boss_loot(11/12) yields a broad spread of Lv.48 gear (11:%d · 12:%d of 18)" % [v16_roll11_seen.size(), v16_roll12_seen.size()])
	var v16_roll_bad: Array = []
	for kid11 in v16_roll11_seen.keys():
		if not v16_lv48.has(str(kid11)):
			v16_roll_bad.append("11:" + str(kid11))
	for kid12 in v16_roll12_seen.keys():
		if not v16_lv48.has(str(kid12)):
			v16_roll_bad.append("12:" + str(kid12))
	check(v16_roll_bad.is_empty() and fc40.roll_region_boss_loot(10, v16_rng).is_empty() and fc40.roll_region_boss_loot(1, v16_rng).is_empty(), "v16: Boss drop rolls in regions 11–12 yield ONLY Lv.48 gear; other regions yield none (%s)" % str(v16_roll_bad))
	var v16_spec_high: Array = []
	for sid_h in mk.SPECIES.keys():
		for entry_h in mk.SPECIES[sid_h].get("drops", []):
			var did_h: String = str(entry_h["id"])
			if gs.is_equipment_item(did_h) and gs.item_req_level(did_h) >= 30:
				v16_spec_high.append("%s:%s" % [str(sid_h), did_h])
	check(v16_spec_high.is_empty(), "v16: Existing zone monsters/bosses (Lv.5~10) never drop Lv.30+ gear — Lv.48 lives only in regions 11–12 tables (%s)" % str(v16_spec_high))
	check(gs.field_region_boss_drops("unknown_11").size() == 18 and gs.field_region_boss_drops("unknown_12").size() == 18 and gs.field_region_boss_drops("unknown_10").is_empty(), "v16: FIELD_REGIONS regions 11–12 (천공 신전 · 최종 결전장) carry the 18 Lv.48 boss drops; region 10 does not")

	# 5) FieldMapModal 미리보기 — 잠금 구역에서도 30제/40제 제작상인 · 48제 보스 드랍 위치를 확인
	var v16_town: Node = load("res://scenes/Town.tscn").instantiate()
	root.add_child(v16_town)
	current_scene = v16_town
	await _wait(4)
	v16_town.open_field_map()
	await _wait(2)
	var v16_map_status0: String = v16_town.field_map_status_text()
	check(v16_map_status0.contains("제작상인") and v16_map_status0.contains("Lv.48"), "v16: FieldMapModal status line previews Lv.30·40 crafters and Lv.48 boss drops (%s)" % v16_map_status0)
	var v16_pin7: Button = v16_town.field_region_button("unknown_7") as Button
	var v16_pin8: Button = v16_town.field_region_button("unknown_8") as Button
	var v16_pin9: Button = v16_town.field_region_button("unknown_9") as Button
	var v16_pin11: Button = v16_town.field_region_button("unknown_11") as Button
	var v16_pin12: Button = v16_town.field_region_button("unknown_12") as Button
	check(v16_pin7 != null and v16_pin7.tooltip_text.contains("Lv.30 제작상인") and v16_pin8.tooltip_text.contains("Lv.30 제작상인"), "v16: Field map pins 7–8 (설원 서식지 · 황금 성채) tooltip shows Lv.30 제작상인 (%s)" % (v16_pin7.tooltip_text if v16_pin7 != null else "<null>"))
	check(v16_pin9 != null and v16_pin9.tooltip_text.contains("Lv.40 제작상인") and v16_pin11 != null and v16_pin11.tooltip_text.contains("Lv.48 보스 전용 드랍") and v16_pin12 != null and v16_pin12.tooltip_text.contains("Lv.48 보스 전용 드랍"), "v16: Field map pins 9/11/12 tooltips show Lv.40 제작상인 and Lv.48 보스 전용 드랍")
	v16_town._on_field_region_pressed("unknown_11")
	await _wait(1)
	check(v16_town.field_map_status_text().contains("천공 신전") and v16_town.field_map_status_text().contains("Lv.48 보스 전용 드랍") and v16_town.field_map_status_text().contains("준비 중"), "v16: Tapping locked 천공 신전 shows the Lv.48 boss drop preview in the status label (%s)" % v16_town.field_map_status_text())
	v16_town._on_field_region_pressed("unknown_7")
	await _wait(1)
	check(v16_town.field_map_status_text().contains("설원 서식지") and v16_town.field_map_status_text().contains("Lv.30 제작상인"), "v16: Tapping locked 설원 서식지 shows the Lv.30 crafter preview (%s)" % v16_town.field_map_status_text())
	v16_town._on_field_region_pressed("unknown_9")
	await _wait(1)
	check(v16_town.field_map_status_text().contains("Lv.40 제작상인"), "v16: Tapping locked 용의 둥지 shows the Lv.40 crafter preview (%s)" % v16_town.field_map_status_text())
	check(not v16_town.is_inside_tree() or current_scene == v16_town, "v16: Locked-region taps never transition scenes (still Town)")
	v16_town.queue_free()
	await _wait(2)
	current_scene = fc40
	gs.hunting_zone_level_override = -1

	# =====================================================================
	# v17 1레벨 직업 스킬 3종 — 스킬북으로 습득 · 4칸 슬롯 · MP/쿨타임 · 터치
	# =====================================================================
	# --- 1) 스킬 정의 · 1단 스킬북 3종 · 추가 획득처 미정 확인 ---
	check(gs.SKILL_PAGE_SIZE == 4 and gs.SKILL_PAGE_COUNT == 2 and gs.SKILL_SLOT_COUNT == 8, "v18: Skill slots are 4 per page × 2 pages = 8 slots (4칸 단위 페이지)")
	check(gs.skill_name_for_class("warrior") == "슬래시" and gs.skill_name_for_class("ranger") == "더블 샷" and gs.skill_name_for_class("mage") == "파이어볼", "v17: Level-1 skill names per class — 워리어 슬래시 · 레인저 더블 샷 · 메이지 파이어볼")
	check(gs.skill_for_class("warrior") == "slash" and gs.skill_for_class("ranger") == "double_shot" and gs.skill_for_class("mage") == "fireball", "v17: Class → level-1 skill id mapping is slash · double_shot · fireball")
	var v17_skill_ok: bool = true
	for sid17 in ["slash", "double_shot", "fireball"]:
		var sdef17: Dictionary = gs.skill_def(sid17)
		if int(sdef17.get("level", 0)) != 1 or int(sdef17.get("max_tier", 0)) != 4 or not bool(sdef17.get("active", false)):
			v17_skill_ok = false
	check(v17_skill_ok, "v17: Level-1 skill data carries level 1 · max_tier 4 · active for the three level-1 skills")
	var v18_skill_rows: Array = []
	for cls18 in ["warrior", "ranger", "mage"]:
		var ids18: Array = gs.skills_for_class(cls18)
		if ids18.size() != 7:
			v18_skill_rows.append("%s:count=%d" % [cls18, ids18.size()])
		var lv_rows: Array = []
		for sid18 in ids18:
			lv_rows.append(int(gs.skill_def(sid18).get("level", 0)))
		if lv_rows != [1, 5, 10, 15, 20, 25, 30]:
			v18_skill_rows.append("%s:levels=%s" % [cls18, str(lv_rows)])
	check(v18_skill_rows.is_empty(), "v18: Each of the 3 classes has 7 skills at levels 1·5·10·15·20·25·30 (21 total) — bad: %s" % str(v18_skill_rows))
	check(str(gs.skill_def("slash").get("desc", "")).contains("앞의 적 하나를 크게 베는 기본기"), "v17: 슬래시 description matches the user's confirmed wording")
	var v17_books: Array = []
	for iid17 in gs.ITEM_INFO.keys():
		if str(iid17).begins_with("skillbook_"):
			v17_books.append(str(iid17))
	v17_books.sort()
	var v18_expect_books: Array = []
	for cls_b in ["warrior", "ranger", "mage"]:
		for sid_b in gs.skills_for_class(cls_b):
			for tier_b in range(1, gs.SkillDataScript.max_tier(sid_b) + 1):
				v18_expect_books.append(gs.SkillDataScript.book_id(sid_b, tier_b))
	v18_expect_books.sort()
	check(v17_books == v18_expect_books and v17_books.size() == 69, "v18: Skillbooks exist for all 21 skills × tiers 1~4 (1·5레벨 스킬만 4단) = 69 books — got %d" % v17_books.size())
	var v17_book_bad: Array = []
	for cls17 in ["warrior", "ranger", "mage"]:
		var expect_skill17: String = gs.skill_for_class(cls17)
		var expect_book17: String = str(gs.STARTER_SKILLBOOK.get(cls17, ""))
		var binfo17: Dictionary = gs.item_info(expect_book17)
		if expect_book17 == "" or str(binfo17.get("slot", "")) != "skillbook" or str(binfo17.get("skill_id", "")) != expect_skill17 or int(binfo17.get("skill_tier", 0)) != 1 or str(binfo17.get("class", "")) != cls17 or not gs.is_stackable(expect_book17):
			v17_book_bad.append(cls17 + ":" + expect_book17)
		if not gs.item_name(expect_book17).contains("스킬북") or not gs.item_name(expect_book17).contains(gs.skill_name(expect_skill17)):
			v17_book_bad.append(cls17 + ":name")
	check(v17_book_bad.is_empty(), "v17: Each class has a matching tier-1 skillbook item (stackable · slot skillbook · class/skill/tier fields) — bad: %s" % str(v17_book_bad))
	check(gs.item_slot_label("skillbook_slash_t1") == "스킬북" and gs.item_slot_label_with_class("skillbook_slash_t1").contains("워리어 전용"), "v17: Skillbook item label shows 스킬북 · 워리어 전용")
	var v17_book_sources_bad: Array = []
	for bid17 in v17_books:
		if gs.SHOP_ITEM_IDS.has(bid17):
			v17_book_sources_bad.append("shop:" + str(bid17))
		for recipe17 in gs.CRAFT_RECIPES:
			if str(recipe17.get("result", "")) == str(bid17):
				v17_book_sources_bad.append("craft:" + str(bid17))
		for sid_m in mk.SPECIES.keys():
			for drop17 in mk.SPECIES[sid_m].get("drops", []):
				if str(drop17.get("id", "")) == str(bid17):
					v17_book_sources_bad.append("drop:" + str(sid_m))
	check(v17_book_sources_bad.is_empty(), "v17: Skillbooks are NOT placed in shop, craft recipes or drop tables (extra source 미정) — bad: %s" % str(v17_book_sources_bad))
	var v17_book_tex = ItemIcon.texture_for("skillbook_slash_t1", 32)
	check(v17_book_tex != null and v17_book_tex.get_size() == Vector2(32.0, 32.0), "v17: Skillbook has its own 16x16 book icon art")

	# --- 2) 게임 시작 시 직업에 맞는 1레벨 스킬북 1개 기본 지급 ---
	var v17_starter_bad: Array = []
	for cls17s in ["warrior", "ranger", "mage"]:
		gs.reset_session(gs.MODE_GUEST)
		gs.create_character(0, "원규", "male", cls17s, "short_cut", "brown", {"str": 12, "vit": 12, "int": 12, "dex": 7, "mp": 12, "luk": 7})
		gs.enter_game(0)
		var ch17s: Dictionary = gs.active_character()
		var expect_book17s: String = str(gs.STARTER_SKILLBOOK[cls17s])
		if (ch17s.get("inventory", []) as Array).size() != 5 or gs.inventory_item_count(expect_book17s) != 1:
			v17_starter_bad.append(cls17s + ":starter_book")
		if (ch17s.get("skills", []) as Array) != [null, null, null, null, null, null, null, null] or not gs.active_skill().is_empty():
			v17_starter_bad.append(cls17s + ":should_start_unlearned")
	check(v17_starter_bad.is_empty(), "v17: Starting a new character grants exactly 1 class-matched tier-1 skillbook in the bag; all 4 skill slots start empty (unlearned) — bad: %s" % str(v17_starter_bad))

	# --- 3) 스킬북 사용 규칙 — 직업 불일치 거부 · 습득 · 중복 거부 · 단계 상승 구조 · 저장 왕복 ---
	gs.reset_session(gs.MODE_GUEST)
	gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", {"str": 12, "vit": 12, "int": 12, "dex": 7, "mp": 12, "luk": 7})
	gs.enter_game(0)
	var v17_war_book_uid: int = _v17_item_uid(gs, "skillbook_slash_t1")
	check(v17_war_book_uid > 0, "v17: Warrior starter bag holds 슬래시 스킬북 (1단)")
	check(gs.grant_item("skillbook_fireball_t1", 1), "v17: grant a wrong-class skillbook for the class check")
	var v17_wrong_uid: int = _v17_item_uid(gs, "skillbook_fireball_t1")
	var v17_wrong_result: Dictionary = gs.use_item(v17_wrong_uid)
	check(not bool(v17_wrong_result.get("ok", true)) and str(v17_wrong_result.get("error", "")).contains("다른 직업") and gs.inventory_item_count("skillbook_fireball_t1") == 1 and not gs.character_has_skill("fireball"), "v17: Wrong-class skillbook cannot be used and is not consumed (%s)" % str(v17_wrong_result))
	var v17_learn_result: Dictionary = gs.use_item(v17_war_book_uid)
	check(bool(v17_learn_result.get("ok", false)) and bool(v17_learn_result.get("learned", false)) and str(v17_learn_result.get("skill_id", "")) == "slash" and int(v17_learn_result.get("tier", 0)) == 1 and int(v17_learn_result.get("slot", -1)) == 0, "v17: Using the warrior skillbook learns 슬래시 1단 in slot 1 (%s)" % str(v17_learn_result))
	check(gs.inventory_item_count("skillbook_slash_t1") == 0 and gs.character_slot_skill(0) == {"id": "slash", "tier": 1} and (gs.character_skill_slots() as Array)[1] == null and (gs.character_skill_slots() as Array)[2] == null and (gs.character_skill_slots() as Array)[3] == null, "v17: Consumed skillbook fills only slot 1 with {id: slash, tier: 1}; slots 2–4 stay empty")
	check(gs.active_skill().get("id", "") == "slash" and gs.active_skill().get("tier", 0) == 1, "v17: active_skill() exposes the learned skill")
	check(gs.grant_item("skillbook_slash_t1", 1), "v17: grant a duplicate tier-1 슬래시 skillbook")
	var v17_dup_uid: int = _v17_item_uid(gs, "skillbook_slash_t1")
	var v17_dup_result: Dictionary = gs.use_item(v17_dup_uid)
	check(not bool(v17_dup_result.get("ok", true)) and str(v17_dup_result.get("error", "")).contains("이미") and gs.inventory_item_count("skillbook_slash_t1") == 1, "v17: Duplicate same-tier skillbook is rejected and not consumed (%s)" % str(v17_dup_result))
	gs.active_character()["level"] = 5
	var v17_up_result: Dictionary = gs.learn_skill("slash", 2)
	check(bool(v17_up_result.get("ok", false)) and bool(v17_up_result.get("upgraded", false)) and int(v17_up_result.get("tier", 0)) == 2 and gs.character_slot_skill(0) == {"id": "slash", "tier": 2}, "v17: Higher-tier skillbook upgrades the same skill in place (slash 1단 → 2단 · same slot) (%s)" % str(v17_up_result))
	var v17_down_result: Dictionary = gs.learn_skill("slash", 1)
	check(not bool(v17_down_result.get("ok", true)) and gs.character_slot_skill(0).get("tier", 0) == 2, "v17: A lower tier than already learned is rejected — 2단 stays")
	var v17_learned_save = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(v17_learned_save), "v17: Save with skills round-trips through JSON import")
	check(gs.set_active_slot(0) and gs.character_slot_skill(0) == {"id": "slash", "tier": 2} and gs.inventory_item_count("skillbook_slash_t1") == 1, "v17: Learned skill tier persists in save and import does not re-grant the starter skillbook")

	# --- 4) 워리어 · 슬래시: UI 4칸 · 스킬북 사용으로 습득 · 발동/MP/쿨타임 · MP 부족 · 전방 대상 · 자동사냥 자동 발동 · 터치 ---
	var v17_war: Node = await _v17_start(gs, "warrior", 1)
	check(v17_war != null and v17_war.zone_id() == 1 and v17_war.has_method("skill_slot_button"), "v17: Fresh warrior hunting ground opened (%s)" % (str(v17_war.name) if v17_war != null else "<null>"))
	v17_war.set_process(false)
	var v17_slot1: Button = v17_war.skill_slot_button(0) as Button
	var v17_slot2: Button = v17_war.skill_slot_button(1) as Button
	var v17_slot3: Button = v17_war.skill_slot_button(2) as Button
	var v17_slot4: Button = v17_war.skill_slot_button(3) as Button
	check(v17_war.skill_bar() != null and v17_war.skill_slots().size() == 8 and v17_slot1 != null and v17_slot2 != null and v17_slot3 != null and v17_slot4 != null, "v18: Hunting HUD has an 8-slot skill bar — 4 slots per page × 2 pages (SkillSlot1–8)")
	check(v17_slot1.visible and v17_slot2.visible and v17_slot3.visible and v17_slot4.visible and not v17_war.skill_slot_button(4).visible and not v17_war.skill_slot_button(7).visible, "v18: Page 1 shows SkillSlot1–4 and hides SkillSlot5–8")
	_check_tappable(v17_slot1, "SkillSlot1")
	_check_tappable(v17_slot2, "SkillSlot2")
	_check_tappable(v17_slot3, "SkillSlot3")
	_check_tappable(v17_slot4, "SkillSlot4")
	var v17_bar_rect: Rect2 = v17_war.skill_bar().get_global_rect()
	check(v17_bar_rect.position.x >= 360.0 and v17_bar_rect.end.y <= 890.0, "v17: Skill bar sits above the right-bottom action pad, not over joystick/chat (%s)" % str(v17_bar_rect))
	check(v17_slot1.text.contains("🔒") and v17_slot2.text.contains("🔒") and v17_slot3.text.contains("🔒") and v17_slot4.text.contains("🔒"), "v17: All 4 slots show a lock before learning — all empty at start")
	check(v17_slot1.tooltip_text.contains("스킬북") and v17_slot2.tooltip_text.contains("잠긴"), "v18: Slot 1 tooltip says use a skillbook; empty slots say 잠긴 스킬 슬롯")
	var v17_w_ch: Dictionary = gs.active_character()
	var v17_w_mp_full: int = int(v17_w_ch.get("mana", 0))
	await _tap_control(v17_slot1)
	check(int(gs.active_character().get("mana", 0)) == v17_w_mp_full and v17_war.skill_cooldown() <= 0.0 and v17_war.action_hint_text().contains("스킬북"), "v17: Tapping slot 1 before learning casts nothing, spends no MP and hints 스킬북 (%s)" % v17_war.action_hint_text())
	check("\n".join(v17_war.chat_history()).contains("아직 배운 스킬이 없습니다"), "v17: Tapping an unlearned slot logs that no skill is learned yet")
	await _tap_control(v17_slot2)
	check(v17_war.action_hint_text().contains("잠긴"), "v17: Tapping slot 2 shows a locked-slot hint (%s)" % v17_war.action_hint_text())

	# 가방 UI에서 스킬북 사용 → 슬롯 1번에 슬래시
	var v17_bag_book_uid: int = _v17_item_uid(gs, "skillbook_slash_t1")
	var v17_menu_btn: Button = _find(v17_war, "MenuButton") as Button
	await _tap_control(v17_menu_btn)
	await _wait(2)
	await _tap_control(_find(v17_war, "MenuTab_bag") as Control)
	await _wait(2)
	var v17_bag_btn: Button = _find(v17_war, "BagItemButton_%d" % v17_bag_book_uid) as Button
	var v17_bag_name_lbl: Label = _find(v17_war, "BagItemName_%d" % v17_bag_book_uid) as Label
	check(v17_bag_btn != null and v17_bag_name_lbl != null and v17_bag_name_lbl.text.contains("슬래시 스킬북"), "v17: Bag lists 슬래시 스킬북 (1단) (%s)" % (v17_bag_name_lbl.text if v17_bag_name_lbl != null else "<null>"))
	await _tap_control(v17_bag_btn)
	await _wait(2)
	var v17_bag_info_name: Label = _find(v17_war, "BagInfoNameLabel") as Label
	var v17_bag_action: Button = _find(v17_war, "BagInfoActionButton") as Button
	check(v17_bag_action != null and v17_bag_action.text == "사용하기" and v17_bag_info_name != null and v17_bag_info_name.text.contains("슬래시 스킬북"), "v17: Skillbook bag info panel offers 사용하기 (%s / %s)" % [(v17_bag_action.text if v17_bag_action != null else "<null>"), (v17_bag_info_name.text if v17_bag_info_name != null else "<null>")])
	await _tap_control(v17_bag_action)
	await _wait(3)
	check(gs.character_slot_skill(0).get("id", "") == "slash" and gs.inventory_item_count("skillbook_slash_t1") == 0, "v17: Pressing 사용하기 on the skillbook in the bag learns 슬래시 and consumes the book")
	check("\n".join(v17_war.chat_history()).contains("슬래시 스킬을 배웠습니다"), "v17: Learning logs that 슬래시 was learned")
	check(v17_slot1.text.contains("슬래시") and bool(v17_slot1.get_meta("learned", false)) and v17_slot2.text.contains("🔒"), "v17: Slot 1 now shows 슬래시; slots 2–4 stay locked (%s)" % v17_slot1.text)
	await _tap_control(v17_menu_btn)
	await _wait(2)

	# 전방의 가장 가까운 적 1명에게 큰 피해 — 슬래시
	var v17_w_mobs: Array = v17_war.monster_actors()
	var v17_w_mob = v17_w_mobs[0]
	var v17_w_behind = v17_w_mobs[1]
	_freeze_monsters(v17_war, [v17_w_mob, v17_w_behind])
	var v17_w_player = v17_war.player_actor()
	v17_w_player.position = _L(150, 420)
	v17_w_player.set_walking(false)
	v17_w_player.set_facing_x(1.0)
	v17_w_mob.position = (v17_w_player.position + Vector2(90.0, 0.0)).round()
	v17_w_behind.position = (v17_w_player.position + Vector2(-70.0, 0.0)).round()
	v17_w_mob.monster_max_hp = 900
	v17_w_mob.monster_hp = 900
	v17_w_mob.monster_aggro = 0.0
	v17_w_mob.monster_knock = Vector2.ZERO
	v17_w_behind.monster_max_hp = 900
	v17_w_behind.monster_hp = 900
	v17_w_behind.monster_aggro = 0.0
	v17_w_behind.monster_knock = Vector2.ZERO
	v17_war.clear_target()
	v17_war._update_camera()
	v17_war._player_attack_cd = 0.0
	v17_war.reset_skill_cooldowns()
	v17_war.fx_layer().clear_all()
	v17_w_ch = gs.active_character()
	v17_w_ch["mana"] = v17_w_mp_full
	var v17_w_cost: int = int(v17_war.SKILL_BALANCE["slash"]["mp_cost"])
	var v17_w_cd: float = float(v17_war.SKILL_BALANCE["slash"]["cooldown"])
	var v17_w_mult: float = float(v17_war.SKILL_BALANCE["slash"]["damage_mult"][0])
	check(v17_w_cost > 0 and v17_w_cd > 0.0 and v17_w_mult > 1.0, "v17: Slash temporary tuning exists in one SKILL_BALANCE constant (MP %d · CD %.1fs · x%.1f)" % [v17_w_cost, v17_w_cd, v17_w_mult])
	var v17_w_power: float = gs.character_attack_power(v17_w_ch) * v17_war.class_damage_scale("warrior")
	var v17_w_def: float = float(v17_war.SPECIES[v17_w_mob.monster_type_id].get("def", 0))
	var v17_w_min_dmg: int = maxi(1, int(round(v17_w_power * v17_w_mult * 0.85 - v17_w_def)))
	var v17_w_basic_max: int = int(round(v17_w_power * 1.15 - v17_w_def))
	await _wait(2)
	await _tap_control(v17_slot1)
	await _wait(2)
	var v17_w_dmg: int = 900 - int(v17_w_mob.monster_hp)
	check(int(gs.active_character().get("mana", 0)) == v17_w_mp_full - v17_w_cost, "v17: Tapping 슬래시 deducts MP (%d → %d, cost %d)" % [v17_w_mp_full, int(gs.active_character().get("mana", 0)), v17_w_cost])
	check(is_equal_approx(v17_war.skill_cooldown(), v17_w_cd) and v17_slot1.text.contains("⏳"), "v17: Casting 슬래시 starts its individual cooldown (%.2fs) and shows ⏳ on slot 1 (%s)" % [v17_war.skill_cooldown(), v17_slot1.text])
	check(v17_w_dmg >= v17_w_min_dmg and v17_w_dmg > v17_w_basic_max, "v17: 슬래시 deals heavy damage to the front enemy (%d ≥ min %d, above basic non-crit max %d)" % [v17_w_dmg, v17_w_min_dmg, v17_w_basic_max])
	check(int(v17_w_behind.monster_hp) == 900, "v17: 슬래시 hits only the nearest enemy in front — the closer enemy behind is untouched")
	check(v17_war.fx_layer().slash_count() >= 1 and v17_war.fx_layer().last_slash_scale() > 1.0, "v17: 슬래시 plays the larger slash arc effect (scale %.2f)" % v17_war.fx_layer().last_slash_scale())
	check(v17_war.fx_layer().last_damage_text().contains(str(v17_w_dmg)), "v17: 슬래시 shows a floating damage number (%s)" % v17_war.fx_layer().last_damage_text())
	check("\n".join(v17_war.chat_history()).contains("[스킬] 슬래시 1단!"), "v17: Skill cast is written to the combat log")
	# 쿨타임 중 재발동 거부
	var v17_w_hp_after_first: int = int(v17_w_mob.monster_hp)
	var v17_w_mp_after_first: int = int(gs.active_character().get("mana", 0))
	await _tap_control(v17_slot1)
	check(int(v17_w_mob.monster_hp) == v17_w_hp_after_first and int(gs.active_character().get("mana", 0)) == v17_w_mp_after_first and v17_war.action_hint_text().contains("쿨타임"), "v17: Tapping during cooldown casts nothing, spends no MP and hints 쿨타임 (%s)" % v17_war.action_hint_text())
	# 쿨타임 감소 — _process 가 delta 만큼 줄인다
	v17_war._process(1.0)
	check(v17_war.skill_cooldown() < v17_w_cd and v17_war.skill_cooldown() > 0.0, "v17: Cooldown ticks down over time (%.2fs after 1.0s)" % v17_war.skill_cooldown())
	v17_war.reset_skill_cooldowns()
	v17_war._refresh_skill_bar()
	await _wait(1)
	# MP 부족 거부
	gs.active_character()["mana"] = v17_w_cost - 1
	var v17_w_hp_before_mp: int = int(v17_w_mob.monster_hp)
	await _tap_control(v17_slot1)
	check(int(gs.active_character().get("mana", 0)) == v17_w_cost - 1 and int(v17_w_mob.monster_hp) == v17_w_hp_before_mp and v17_war.skill_cooldown() <= 0.0, "v17: Not enough MP — 슬래시 does not cast and spends no MP")
	check(v17_war.action_hint_text().contains("MP가 부족") and "\n".join(v17_war.chat_history()).contains("[스킬] MP가 부족합니다"), "v17: Low-MP cast shows a hint and log message (%s)" % v17_war.action_hint_text())

	# 터치 — 조이스틱을 잡은 채 둘째 손가락으로 스킬 슬롯 발동(Android 터치 회귀)
	gs.active_character()["mana"] = v17_w_mp_full
	v17_war.reset_skill_cooldowns()
	v17_war._refresh_skill_bar()
	v17_w_mob.monster_hp = 900
	v17_war.clear_target()
	v17_w_player.position = _L(150, 420)
	v17_w_player.set_facing_x(1.0)
	v17_w_mob.position = (v17_w_player.position + Vector2(90.0, 0.0)).round()
	v17_war._update_camera()
	await _wait(2)
	var v17_joy = _find(v17_war, "Joystick")
	var v17_stick_pos := Vector2(150.0, 920.0)
	_touch_down(0, v17_stick_pos)
	await _wait(2)
	_touch_drag(0, v17_stick_pos + Vector2(60.0, 0.0), Vector2(60.0, 0.0))
	await _wait(2)
	var v17_slot1_center: Vector2 = v17_slot1.get_global_rect().get_center()
	_touch_down(1, v17_slot1_center)
	await _wait(2)
	_touch_up(1, v17_slot1_center)
	await _wait(2)
	check(v17_joy.active and v17_joy._touch_index == 0, "v17 touch: Joystick stays held by finger 0 after a second-finger skill tap")
	check(v17_war.skill_cooldown() > 0.0 and int(gs.active_character().get("mana", 0)) == v17_w_mp_full - v17_w_cost, "v17 touch: Second-finger ScreenTouch on SkillSlot1 casts 슬래시 while the joystick is held (cd %.1fs · MP %d)" % [v17_war.skill_cooldown(), int(gs.active_character().get("mana", 0))])
	_touch_up(0, v17_stick_pos + Vector2(60.0, 0.0))
	await _wait(2)

	# 자동사냥 루프 — 쿨타임마다 스킬 자동 발동(사용자 별도 지시 없이 정한 기본 동작)
	gs.active_character()["mana"] = v17_w_mp_full
	v17_war.reset_skill_cooldowns()
	v17_war._refresh_skill_bar()
	v17_w_mob.monster_hp = 900
	v17_war.clear_target()
	v17_war._auto_hunt_retarget_cd = 0.0
	v17_war._auto_hunt_exclude = null
	v17_w_player.position = _L(150, 420)
	v17_w_player.set_walking(false)
	v17_w_mob.position = (v17_w_player.position + Vector2(70.0, 0.0)).round()
	v17_war._update_camera()
	v17_war._set_auto_hunt(true)
	check(v17_war.is_auto_hunting(), "v17: Auto-hunt toggled ON for skill auto-cast check")
	await _wait(2)
	_step(v17_war, 0.016, 2)
	check(v17_war.skill_cooldown() > 0.0 and int(gs.active_character().get("mana", 0)) == v17_w_mp_full - v17_w_cost, "v17: Auto-hunt casts the learned skill on cooldown (cd %.1fs · MP -%d)" % [v17_war.skill_cooldown(), v17_w_cost])
	v17_war._set_auto_hunt(false)
	await _wait(1)

	# --- 5) 레인저 · 더블 샷: 가장 가까운 적에게 2연속 화살 피해 ---
	var v17_rng: Node = await _v17_start(gs, "ranger", 1)
	v17_rng.set_process(false)
	var v17_rng_book: int = _v17_item_uid(gs, "skillbook_double_shot_t1")
	check(v17_rng_book > 0 and bool(gs.use_item(v17_rng_book).get("ok", false)), "v17: Ranger learns 더블 샷 from the starter skillbook")
	v17_rng._refresh_hud()
	var v17_r_slot1: Button = v17_rng.skill_slot_button(0) as Button
	check(v17_r_slot1.text.contains("더블 샷") and gs.character_slot_skill(0).get("id", "") == "double_shot", "v17: Ranger slot 1 shows 더블 샷 (%s)" % v17_r_slot1.text)
	var v17_r_mob = v17_rng.monster_actors()[0]
	_freeze_monsters(v17_rng, [v17_r_mob])
	var v17_r_player = v17_rng.player_actor()
	v17_r_player.position = _L(150, 420)
	v17_r_player.set_walking(false)
	v17_r_player.set_facing_x(1.0)
	v17_r_mob.position = (v17_r_player.position + Vector2(180.0, 0.0)).round()
	v17_r_mob.monster_max_hp = 900
	v17_r_mob.monster_hp = 900
	v17_r_mob.monster_aggro = 0.0
	v17_rng.clear_target()
	v17_rng._update_camera()
	v17_rng.reset_skill_cooldowns()
	v17_rng.fx_layer().clear_all()
	var v17_r_cost: int = int(v17_rng.SKILL_BALANCE["double_shot"]["mp_cost"])
	var v17_r_mp: int = int(gs.active_character().get("mana", 0))
	await _wait(2)
	await _tap_control(v17_r_slot1)
	check(int(gs.active_character().get("mana", 0)) == v17_r_mp - v17_r_cost, "v17: 더블 샷 deducts its own MP cost (%d → %d)" % [v17_r_mp, int(gs.active_character().get("mana", 0))])
	check(v17_rng.skill_cooldown() > 0.0 and v17_rng.fx_layer().projectile_count() == 2 and v17_rng.fx_layer().projectile_kinds() == ["arrow", "arrow"], "v17: 더블 샷 fires two arrow projectiles in one cast (%s)" % str(v17_rng.fx_layer().projectile_kinds()))
	check("\n".join(v17_rng.chat_history()).contains("[스킬] 더블 샷 1단!") and v17_r_player.is_attack_motion_active() and v17_r_player.attack_motion_style() == "bow", "v17: 더블 샷 plays the bow motion and logs the cast")
	_step(v17_rng, 0.016, 30)
	var v17_r_dmg: int = 900 - int(v17_r_mob.monster_hp)
	check(v17_rng.fx_layer().projectile_count() == 0 and v17_r_dmg > 0, "v17: Both 더블 샷 arrows land and deal damage (%d total)" % v17_r_dmg)
	check(v17_rng.fx_layer().float_count() >= 2, "v17: 더블 샷 shows two separate floating damage numbers (%d)" % v17_rng.fx_layer().float_count())

	# --- 6) 메이지 · 파이어볼: 가장 가까운 적에게 마법 투사체 피해 ---
	var v17_mag: Node = await _v17_start(gs, "mage", 1)
	v17_mag.set_process(false)
	var v17_mag_book: int = _v17_item_uid(gs, "skillbook_fireball_t1")
	check(v17_mag_book > 0 and bool(gs.use_item(v17_mag_book).get("ok", false)), "v17: Mage learns 파이어볼 from the starter skillbook")
	v17_mag._refresh_hud()
	var v17_m_slot1: Button = v17_mag.skill_slot_button(0) as Button
	check(v17_m_slot1.text.contains("파이어볼") and gs.character_slot_skill(0).get("id", "") == "fireball", "v17: Mage slot 1 shows 파이어볼 (%s)" % v17_m_slot1.text)
	var v17_m_mob = v17_mag.monster_actors()[0]
	_freeze_monsters(v17_mag, [v17_m_mob])
	var v17_m_player = v17_mag.player_actor()
	v17_m_player.position = _L(150, 420)
	v17_m_player.set_walking(false)
	v17_m_player.set_facing_x(1.0)
	v17_m_mob.position = (v17_m_player.position + Vector2(250.0, 0.0)).round()
	v17_m_mob.monster_max_hp = 900
	v17_m_mob.monster_hp = 900
	v17_m_mob.monster_aggro = 0.0
	v17_mag.clear_target()
	v17_mag._update_camera()
	v17_mag.reset_skill_cooldowns()
	v17_mag.fx_layer().clear_all()
	var v17_m_cost: int = int(v17_mag.SKILL_BALANCE["fireball"]["mp_cost"])
	var v17_m_mp: int = int(gs.active_character().get("mana", 0))
	await _wait(2)
	await _tap_control(v17_m_slot1)
	check(int(gs.active_character().get("mana", 0)) == v17_m_mp - v17_m_cost, "v17: 파이어볼 deducts its own MP cost (%d → %d)" % [v17_m_mp, int(gs.active_character().get("mana", 0))])
	check(v17_mag.skill_cooldown() > 0.0 and v17_mag.fx_layer().projectile_count() == 1 and v17_mag.fx_layer().projectile_kinds().has("fireball"), "v17: 파이어볼 launches a fireball projectile (%s)" % str(v17_mag.fx_layer().projectile_kinds()))
	check("\n".join(v17_mag.chat_history()).contains("[스킬] 파이어볼 1단!") and v17_m_player.is_attack_motion_active() and v17_m_player.attack_motion_style() == "magic", "v17: 파이어볼 plays the staff cast motion and logs the cast")
	_step(v17_mag, 0.016, 30)
	var v17_m_dmg: int = 900 - int(v17_m_mob.monster_hp)
	check(v17_mag.fx_layer().projectile_count() == 0 and v17_m_dmg > 0 and v17_mag.fx_layer().burst_count() > 0, "v17: 파이어볼 impacts with a burst and deals magic damage (%d)" % v17_m_dmg)

	# =====================================================================
	# v18 3직업 전체 스킬 21종 — 패시브 · 1~4단 · 슬롯 2페이지 · 슬롯 소모품
	# =====================================================================
	# --- 1) 21종 스킬 정의 · 단계(1~4단) · 스킬북 69종 · 레벨 조건 · 획득처 미정 ---
	var v18_def_bad: Array = []
	var v18_desc_bad: Array = []
	var v18_book_bad: Array = []
	var v18_total_skills: int = 0
	for cls_v18 in ["warrior", "ranger", "mage"]:
		var class_ids: Array = gs.skills_for_class(cls_v18)
		v18_total_skills += class_ids.size()
		for sid_v18 in class_ids:
			var d_v18: Dictionary = gs.skill_def(sid_v18)
			if str(d_v18.get("class", "")) != cls_v18 or str(d_v18.get("name", "")) == "":
				v18_def_bad.append("def:" + str(sid_v18))
			var lv_v18: int = int(d_v18.get("level", 0))
			var mt_v18: int = int(d_v18.get("max_tier", 0))
			var expect_mt: int = 4 if lv_v18 == 1 or lv_v18 == 5 else 3
			if mt_v18 != expect_mt:
				v18_def_bad.append("max_tier:%s=%d" % [sid_v18, mt_v18])
			var expect_req: Array = [lv_v18, 5, 10, 35] if lv_v18 == 1 else ([lv_v18, 10, 15, 35] if lv_v18 == 5 else [lv_v18, lv_v18 + 5, lv_v18 + 10])
			if lv_v18 == 5:
				expect_req = [5, 10, 15, 35]
			for tier_v18 in range(1, mt_v18 + 1):
				var req_v18: int = gs.skill_required_level(sid_v18, tier_v18)
				if req_v18 != int(expect_req[tier_v18 - 1]):
					v18_def_bad.append("req:%s_t%d=%d!=%d" % [sid_v18, tier_v18, req_v18, int(expect_req[tier_v18 - 1])])
				var book_v18: String = "skillbook_%s_t%d" % [sid_v18, tier_v18]
				var binfo_v18: Dictionary = gs.item_info(book_v18)
				if str(binfo_v18.get("slot", "")) != "skillbook" or str(binfo_v18.get("skill_id", "")) != sid_v18 or int(binfo_v18.get("skill_tier", 0)) != tier_v18 or str(binfo_v18.get("class", "")) != cls_v18 or int(binfo_v18.get("req_level", 0)) != req_v18 or not gs.is_stackable(book_v18):
					v18_book_bad.append(book_v18)
				if not gs.item_name(book_v18).contains("스킬북") or not gs.item_name(book_v18).contains(gs.skill_name(sid_v18)):
					v18_book_bad.append(book_v18 + ":name")
			if gs.skill_required_level(sid_v18, mt_v18 + 1) != -1:
				v18_def_bad.append("over_tier:" + str(sid_v18))
			var desc1: String = gs.skill_description(sid_v18, 1)
			var desc_last: String = gs.skill_description(sid_v18, mt_v18)
			if desc1 == "" or desc1 == desc_last or desc1.contains("미정") or desc_last.contains("미정"):
				v18_desc_bad.append(sid_v18 + ":desc")
			if not (desc1.contains("%") or desc1.contains("MP") or desc1.contains("px") or desc1.contains("마리")):
				v18_desc_bad.append(sid_v18 + ":numbers")
			var bal_v18: Dictionary = mk.SKILL_BALANCE.get(sid_v18, {})
			if bal_v18.is_empty():
				v18_desc_bad.append(sid_v18 + ":balance")
	check(v18_total_skills == 21, "v18: Total 21 skills across 3 classes (7 each) — got %d" % v18_total_skills)
	check(v18_def_bad.is_empty(), "v18: Skill defs — levels 1·5·10·15·20·25·30, max_tier 4 only for Lv1/5 skills, tier levels (1단=스킬Lv · 2단=+5 · 3단=+10 · 4단=Lv35) — bad: %s" % str(v18_def_bad))
	check(v18_book_bad.is_empty(), "v18: All 69 skillbooks exist with class/skill/tier/req_level fields (stackable · slot skillbook · no sources) — bad: %s" % str(v18_book_bad))
	check(v18_desc_bad.is_empty(), "v18: Every skill has a description with provisional numbers that changes by tier — bad: %s" % str(v18_desc_bad))

	# 스킬북 획득처 미정 — 상점 · 제작 · 드롭 어디에도 없음(69종 전수)
	var v18_all_books: Array = []
	for iid_b in gs.ITEM_INFO.keys():
		if str(iid_b).begins_with("skillbook_"):
			v18_all_books.append(str(iid_b))
	var v18_source_bad: Array = []
	for bid_s in v18_all_books:
		if gs.SHOP_ITEM_IDS.has(bid_s):
			v18_source_bad.append("shop:" + bid_s)
		for recipe_s in gs.CRAFT_RECIPES:
			if str(recipe_s.get("result", "")) == bid_s:
				v18_source_bad.append("craft:" + bid_s)
		for sid_m2 in mk.SPECIES.keys():
			for drop_s in mk.SPECIES[sid_m2].get("drops", []):
				if str(drop_s.get("id", "")) == bid_s:
					v18_source_bad.append("drop:" + sid_m2)
	check(v18_all_books.size() == 69 and v18_source_bad.is_empty(), "v18: None of the 69 skillbooks is in shop/craft/drops (acquisition 미정) — bad: %s" % str(v18_source_bad))

	# 단계별 수치 상승 — 모든 스킬의 단계 배열이 max_tier 개수이고 1단과 최고 단이 다르다
	var v18_tier_scale_bad: Array = []
	var v18_tier_scale_checked: int = 0
	for sid_s in gs.SKILL_DEFS.keys():
		var b_s: Dictionary = mk.SKILL_BALANCE.get(sid_s, {})
		var mt_s: int = int(gs.skill_def(sid_s).get("max_tier", 3))
		for key_s in b_s.keys():
			var raw_s = b_s[key_s]
			if typeof(raw_s) == TYPE_ARRAY:
				var arr_s: Array = raw_s
				v18_tier_scale_checked += 1
				if arr_s.size() != mt_s:
					v18_tier_scale_bad.append("%s.%s=%d" % [sid_s, key_s, arr_s.size()])
				if mt_s > 1 and is_equal_approx(float(arr_s[0]), float(arr_s[arr_s.size() - 1])):
					v18_tier_scale_bad.append("%s.%s:flat" % [sid_s, key_s])
	check(v18_tier_scale_bad.is_empty() and v18_tier_scale_checked > 0, "v18: Tier arrays scale across all tiers (1~max_tier) for every skill — checked %d arrays · bad: %s" % [v18_tier_scale_checked, str(v18_tier_scale_bad)])

	# 레벨 미달 스킬북 거부(미소모) — 대표 케이스
	gs.reset_session(gs.MODE_GUEST)
	gs.create_character(0, "원규", "male", "warrior", "short_cut", "brown", {"str": 12, "vit": 12, "int": 12, "dex": 7, "mp": 12, "luk": 7})
	gs.enter_game(0)
	check(gs.grant_item("skillbook_slash_t3", 1), "v18: Grant 슬래시 3단 skillbook at Lv.1")
	var v18_t3_uid: int = _v17_item_uid(gs, "skillbook_slash_t3")
	var v18_low_res: Dictionary = gs.use_item(v18_t3_uid)
	check(not bool(v18_low_res.get("ok", true)) and bool(v18_low_res.get("level_too_low", false)) and int(v18_low_res.get("required_level", 0)) == 10 and gs.inventory_item_count("skillbook_slash_t3") == 1 and not gs.character_has_skill("slash"), "v18: Lv.1 cannot use 슬래시 3단 book (needs Lv.10) — rejected and not consumed (%s)" % str(v18_low_res))
	gs.active_character()["level"] = 10
	var v18_t3_ok: Dictionary = gs.use_item(v18_t3_uid)
	check(bool(v18_t3_ok.get("ok", false)) and int(v18_t3_ok.get("tier", 0)) == 3 and gs.character_slot_skill(0) == {"id": "slash", "tier": 3} and gs.inventory_item_count("skillbook_slash_t3") == 0, "v18: Lv.10 uses 슬래시 3단 book → 슬래시 3단 in slot 1 (%s)" % str(v18_t3_ok))
	var v18_down_before: int = gs.inventory_item_count("skillbook_slash_t1")
	var v18_down_uid: int = _v17_item_uid(gs, "skillbook_slash_t1")
	var v18_down_res: Dictionary = gs.use_item(v18_down_uid)
	check(v18_down_uid > 0 and not bool(v18_down_res.get("ok", true)) and gs.inventory_item_count("skillbook_slash_t1") == v18_down_before and gs.character_slot_skill(0).get("tier", 0) == 3, "v18: A lower-tier skillbook is rejected and not consumed — 슬래시 3단 stays (%s)" % str(v18_down_res))

	# --- 2) 워리어 7스킬 — 슬래시(2단 피해 상승) · MP 이터 · 돌진 · 아이언 바디 · 다중 베기 · 피의 갈증 · 회전 베기 ---
	var v18_war: Node = await _v17_start(gs, "warrior", 1)
	v18_war.set_process(false)
	check(v18_war != null and v18_war.zone_id() == 1, "v18: Fresh warrior hunting ground opened")
	var v18_w_player = v18_war.player_actor()
	var v18_w_mobs: Array = v18_war.monster_actors()
	var v18_w_mob0 = v18_w_mobs[0]
	# 슬래시 1단 습득 → 2단은 Lv.5 필요
	var v18_w_book1: int = _v17_item_uid(gs, "skillbook_slash_t1")
	check(v18_w_book1 > 0 and bool(gs.use_item(v18_w_book1).get("ok", false)) and gs.character_slot_skill(0).get("tier", 0) == 1, "v18: Warrior learns 슬래시 1단 from starter book")
	check(gs.grant_item("skillbook_slash_t2", 1), "v18: Grant 슬래시 2단 book")
	var v18_w_b2: int = _v17_item_uid(gs, "skillbook_slash_t2")
	var v18_w_b2_low: Dictionary = gs.use_item(v18_w_b2)
	check(not bool(v18_w_b2_low.get("ok", true)) and bool(v18_w_b2_low.get("level_too_low", false)) and gs.inventory_item_count("skillbook_slash_t2") == 1 and gs.character_slot_skill(0).get("tier", 0) == 1, "v18: Lv.1 rejects 슬래시 2단 book (Lv.5 required) and keeps the book")
	gs.active_character()["level"] = 5
	var v18_w_b2_ok: Dictionary = gs.use_item(v18_w_b2)
	check(bool(v18_w_b2_ok.get("ok", false)) and bool(v18_w_b2_ok.get("upgraded", false)) and int(v18_w_b2_ok.get("tier", 0)) == 2 and gs.character_slot_skill(0) == {"id": "slash", "tier": 2} and gs.inventory_item_count("skillbook_slash_t2") == 0, "v18: Lv.5 upgrades 슬래시 1단 → 2단 in the same slot (%s)" % str(v18_w_b2_ok))
	# 슬래시 2단 발동 — 1단보다 큰 배율
	_freeze_monsters(v18_war, [v18_w_mob0])
	v18_w_player.position = _L(150, 420)
	v18_w_player.set_walking(false)
	v18_w_player.set_facing_x(1.0)
	_v18_place([v18_w_mob0], [v18_w_player.position + Vector2(90.0, 0.0)])
	v18_war.clear_target()
	v18_war._update_camera()
	v18_war.reset_skill_cooldowns()
	v18_war.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(0))
	await _wait(2)
	var v18_w_t2_dmg: int = 2000 - int(v18_w_mob0.monster_hp)
	var v18_w_t2_mult: float = float(v18_war.SKILL_BALANCE["slash"]["damage_mult"][1])
	var v18_w_power: float = gs.character_attack_power(gs.active_character()) * v18_war.class_damage_scale("warrior")
	var v18_w_def: float = float(v18_war.SPECIES[v18_w_mob0.monster_type_id].get("def", 0))
	var v18_w_t2_min: int = maxi(1, int(round(v18_w_power * v18_w_t2_mult * 0.85 - v18_w_def)))
	check("\n".join(v18_war.chat_history()).contains("[스킬] 슬래시 2단!"), "v18: 슬래시 2단 casts with the 2단 log (dmg %d · mult %.2f)" % [v18_w_t2_dmg, v18_w_t2_mult])
	check(v18_w_t2_dmg >= v18_w_t2_min, "v18: 슬래시 2단 damage uses the higher tier multiplier (%d ≥ %d)" % [v18_w_t2_dmg, v18_w_t2_min])

	# MP 이터 (Lv5 패시브) — 스킬 비용을 HP로 지불
	var v18_mp_book: Dictionary = _v18_learn(gs, "mp_eater", 1)
	check(bool(v18_mp_book.get("ok", false)) and bool(v18_mp_book.get("passive", false)) and gs.passive_skill_tier("mp_eater") == 1 and _v18_slot_of(gs, "mp_eater") == -1 and (gs.character_skill_slots() as Array)[7] == null, "v18: 워리어 learns passive MP 이터 — no slot used, stored in passive_skills (%s)" % str(v18_mp_book))
	var v18_w_ch: Dictionary = gs.active_character()
	v18_w_ch["hp"] = int(v18_w_ch.get("max_hp", 220))
	v18_w_ch["mana"] = int(v18_w_ch.get("max_mana", 75))
	v18_w_ch["level"] = 10
	_v18_place([v18_w_mob0], [v18_w_player.position + Vector2(90.0, 0.0)])
	v18_war.reset_skill_cooldowns()
	v18_war.clear_target()
	var v18_hp_before_mp: int = int(v18_w_ch["hp"])
	var v18_mp_before_mp: int = int(v18_w_ch["mana"])
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(0))
	check(int(v18_w_ch["mana"]) == v18_mp_before_mp and int(v18_w_ch["hp"]) == v18_hp_before_mp - 12 and "\n".join(v18_war.chat_history()).contains("(HP -12)"), "v18: With MP 이터, 슬래시 costs HP 12 instead of MP (HP %d→%d · MP %d)" % [v18_hp_before_mp, int(v18_w_ch["hp"]), int(v18_w_ch["mana"])])
	v18_w_ch["hp"] = 8
	v18_war.reset_skill_cooldowns()
	var v18_mob_hp_before: int = int(v18_w_mob0.monster_hp)
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(0))
	check(int(v18_w_ch["hp"]) == 8 and int(v18_w_mob0.monster_hp) == v18_mob_hp_before and v18_war.skill_cooldown_for("slash") <= 0.0 and v18_war.action_hint_text().contains("HP가 부족"), "v18: MP 이터 — not enough HP blocks the cast and spends nothing (%s)" % v18_war.action_hint_text())
	var v18_eater2: Dictionary = _v18_learn(gs, "mp_eater", 2)
	check(bool(v18_eater2.get("ok", false)) and gs.passive_skill_tier("mp_eater") == 2 and is_equal_approx(float(v18_war.SKILL_BALANCE["mp_eater"]["hp_cost_pct"][1]), 90.0), "v18: MP 이터 2단 (Lv.10) reduces HP cost to 90%% of MP cost")
	v18_w_ch["hp"] = 50
	v18_w_ch["mana"] = int(v18_w_ch.get("max_mana", 75))
	_v18_place([v18_w_mob0], [v18_w_player.position + Vector2(90.0, 0.0)])
	v18_war.reset_skill_cooldowns()
	v18_war.clear_target()
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(0))
	check(int(v18_w_ch["hp"]) == 50 - 11 and "\n".join(v18_war.chat_history()).contains("(HP -11)"), "v18: MP 이터 2단 pays ceil(12×0.9)=11 HP instead of MP (HP 50→%d)" % int(v18_w_ch["hp"]))

	# 돌진 (Lv10) — 앞으로 달려가 부딪힌 적에게 피해 + 기절
	var v18_dash_learn: Dictionary = _v18_learn(gs, "dash", 1)
	var v18_dash_slot: int = _v18_slot_of(gs, "dash")
	check(bool(v18_dash_learn.get("ok", false)) and v18_dash_slot == 1, "v18: Warrior learns 돌진 into active slot 2 (slot %d)" % v18_dash_slot)
	_freeze_monsters(v18_war, [v18_w_mob0])
	_v18_place([v18_w_mob0], [v18_w_player.position + Vector2(140.0, 0.0)])
	v18_w_player.position = _L(150, 420)
	v18_w_player.set_facing_x(1.0)
	v18_w_player.set_walking(false)
	v18_war.clear_target()
	v18_war._update_camera()
	v18_war.reset_skill_cooldowns()
	v18_w_ch["hp"] = int(v18_w_ch.get("max_hp", 220))
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	var v18_dash_start_x: float = v18_w_player.position.x
	var v18_dash_mp_before: int = int(gs.active_character().get("mana", 0))
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(v18_dash_slot))
	check(v18_w_player.position.x > v18_dash_start_x + 30.0, "v18: 돌진 carries the warrior forward toward the enemy (x %.0f→%.0f)" % [v18_dash_start_x, v18_w_player.position.x])
	check(int(v18_w_mob0.monster_hp) < 2000 and v18_w_mob0.monster_stun_time > 0.0 and v18_w_mob0.monster_status_summary().contains("기절"), "v18: 돌진 hits the collided enemy and stuns it (%s · hp %d)" % [v18_w_mob0.monster_status_summary(), int(v18_w_mob0.monster_hp)])
	check(v18_war.skill_cooldown_for("dash") > 0.0 and int(gs.active_character().get("mana", 0)) == v18_dash_mp_before and int(gs.active_character().get("hp", 0)) == int(gs.active_character().get("max_hp", 220)) - 17, "v18: 돌진 starts its own cooldown and pays 17 HP (MP 이터 2단 · MP 18의 90%%) instead of MP")

	# 아이언 바디 (Lv15 패시브) — 최대 체력 %
	var v18_hp_base: int = int(v18_w_ch.get("max_hp", 0))
	var v18_iron_learn: Dictionary = _v18_learn(gs, "iron_body", 1)
	check(bool(v18_iron_learn.get("ok", false)) and gs.passive_skill_tier("iron_body") == 1 and _v18_slot_of(gs, "iron_body") == -1, "v18: Warrior learns passive 아이언 바디 (no slot)")
	check(int(v18_w_ch.get("max_hp", 0)) == int(round(float(v18_hp_base) * 1.10)), "v18: 아이언 바디 1단 increases max HP by 10%% (%d→%d)" % [v18_hp_base, int(v18_w_ch.get("max_hp", 0))])
	var v18_iron2: Dictionary = _v18_learn(gs, "iron_body", 2)
	check(bool(v18_iron2.get("ok", false)) and gs.passive_skill_tier("iron_body") == 2 and int(v18_w_ch.get("max_hp", 0)) == int(round(float(v18_hp_base) * 1.14)), "v18: 아이언 바디 2단 (Lv.20) raises max HP bonus to 14%% (%d→%d)" % [v18_hp_base, int(v18_w_ch.get("max_hp", 0))])

	# 다중 베기 (Lv20 패시브) — 평타가 여러 마리 동시 타격
	var v18_multi_learn: Dictionary = _v18_learn(gs, "multi_slash", 1)
	check(bool(v18_multi_learn.get("ok", false)) and gs.passive_skill_tier("multi_slash") == 1 and _v18_slot_of(gs, "multi_slash") == -1, "v18: Warrior learns passive 다중 베기 (no slot)")
	var v18_w_mob1 = v18_w_mobs[1]
	var v18_w_mob2 = v18_w_mobs[2]
	_freeze_monsters(v18_war, [v18_w_mob0, v18_w_mob1, v18_w_mob2])
	v18_w_player.position = _L(150, 420)
	v18_w_player.set_facing_x(1.0)
	v18_w_player.set_walking(false)
	v18_war.clear_target()
	v18_war._update_camera()
	_v18_place([v18_w_mob0, v18_w_mob1, v18_w_mob2], [v18_w_player.position + Vector2(70.0, 0.0), v18_w_player.position + Vector2(90.0, 0.0), v18_w_player.position + Vector2(110.0, 0.0)])
	v18_w_player.set_facing_x(1.0)
	v18_war._player_attack_cd = 0.0
	v18_war._attack_monster(v18_w_mob0)
	var v18_multi_hit1: int = (1 if int(v18_w_mob0.monster_hp) < 2000 else 0) + (1 if int(v18_w_mob1.monster_hp) < 2000 else 0) + (1 if int(v18_w_mob2.monster_hp) < 2000 else 0)
	check(v18_multi_hit1 == 2, "v18: 다중 베기 1단 makes one basic attack hit 2 enemies at once (hit=%d)" % v18_multi_hit1)
	var v18_multi2: Dictionary = _v18_learn(gs, "multi_slash", 2)
	_v18_place([v18_w_mob0, v18_w_mob1, v18_w_mob2], [v18_w_player.position + Vector2(70.0, 0.0), v18_w_player.position + Vector2(90.0, 0.0), v18_w_player.position + Vector2(110.0, 0.0)])
	v18_w_player.set_facing_x(1.0)
	v18_war._player_attack_cd = 0.0
	v18_war.clear_target()
	v18_war._attack_monster(v18_w_mob0)
	var v18_multi_hit2: int = (1 if int(v18_w_mob0.monster_hp) < 2000 else 0) + (1 if int(v18_w_mob1.monster_hp) < 2000 else 0) + (1 if int(v18_w_mob2.monster_hp) < 2000 else 0)
	check(bool(v18_multi2.get("ok", false)) and v18_multi_hit2 == 3, "v18: 다중 베기 2단 (Lv.25) hits 3 enemies at once (hit=%d)" % v18_multi_hit2)

	# 피의 갈증 (Lv25 버프) — 지속 중 적 타격 시 체력 회복
	var v18_bt_learn: Dictionary = _v18_learn(gs, "bloodthirst", 1)
	var v18_bt_slot: int = _v18_slot_of(gs, "bloodthirst")
	check(bool(v18_bt_learn.get("ok", false)) and v18_bt_slot == 2, "v18: Warrior learns active 버프 피의 갈증 (slot %d)" % v18_bt_slot)
	_freeze_monsters(v18_war, [v18_w_mob0])
	_v18_place([v18_w_mob0], [v18_w_player.position + Vector2(80.0, 0.0)])
	v18_w_player.set_facing_x(1.0)
	v18_war.clear_target()
	v18_war._update_camera()
	v18_war.reset_skill_cooldowns()
	v18_w_ch["hp"] = int(v18_w_ch.get("max_hp", 220))
	v18_w_ch["mana"] = int(v18_w_ch.get("max_mana", 75))
	var v18_bt_mp_before: int = int(v18_w_ch["mana"])
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(v18_bt_slot))
	check(v18_war.bloodthirst_time() > 0.0 and int(v18_w_ch["mana"]) == v18_bt_mp_before and int(v18_w_ch["hp"]) == int(v18_w_ch.get("max_hp", 220)) - 18 and "\n".join(v18_war.chat_history()).contains("[스킬] 피의 갈증 1단!"), "v18: 피의 갈증 buff starts (%.1fs · HP -18 with MP 이터)" % v18_war.bloodthirst_time())
	v18_w_ch["hp"] = int(v18_w_ch.get("max_hp", 1)) - 50
	v18_war._player_attack_cd = 0.0
	var v18_bt_hp_before: int = int(v18_w_ch["hp"])
	v18_war._attack_monster(v18_w_mob0)
	check(int(v18_w_ch["hp"]) == v18_bt_hp_before + 8, "v18: 피의 갈증 heals +8 HP per hit while active (%d→%d)" % [v18_bt_hp_before, int(v18_w_ch["hp"])])
	v18_war._process(9.0)
	check(v18_war.bloodthirst_time() <= 0.0, "v18: 피의 갈증 buff expires after its duration")

	# 회전 베기 (Lv30 광역) — 주위를 한 바퀴
	v18_war.set_process(false)
	var v18_ww_learn: Dictionary = _v18_learn(gs, "whirlwind", 1)
	var v18_ww_slot: int = _v18_slot_of(gs, "whirlwind")
	check(bool(v18_ww_learn.get("ok", false)) and v18_ww_slot == 3, "v18: Warrior learns 회전 베기 into active slot 4 (slot %d)" % v18_ww_slot)
	v18_w_player.position = _L(150, 420)
	v18_w_player.set_walking(false)
	v18_w_player.set_facing_x(1.0)
	_freeze_monsters(v18_war, [v18_w_mob0, v18_w_mob1, v18_w_mob2])
	_v18_place([v18_w_mob0, v18_w_mob1, v18_w_mob2], [v18_w_player.position + Vector2(110.0, 0.0), v18_w_player.position + Vector2(-130.0, 0.0), v18_w_player.position + Vector2(300.0, 0.0)])
	v18_war.clear_target()
	v18_war._update_camera()
	v18_war.fx_layer().clear_all()
	v18_war.reset_skill_cooldowns()
	v18_w_ch["hp"] = int(v18_w_ch.get("max_hp", 220))
	v18_w_ch["mana"] = int(v18_w_ch.get("max_mana", 75))
	var v18_ww_mp_before: int = int(v18_w_ch["mana"])
	var v18_ww_hp_before: int = int(v18_w_ch["hp"])
	await _wait(2)
	await _tap_control(v18_war.skill_slot_button(v18_ww_slot))
	check(int(v18_w_mob0.monster_hp) < 2000 and int(v18_w_mob1.monster_hp) < 2000 and int(v18_w_mob2.monster_hp) == 2000, "v18: 회전 베기 hits every enemy around the warrior (within 170px) and spares the far one (hp %d · %d · %d)" % [int(v18_w_mob0.monster_hp), int(v18_w_mob1.monster_hp), int(v18_w_mob2.monster_hp)])
	check(v18_war.fx_layer().slash_count() >= 4 and v18_war.skill_cooldown_for("whirlwind") > 0.0 and int(v18_w_ch["mana"]) == v18_ww_mp_before and int(v18_w_ch["hp"]) == v18_ww_hp_before - 23, "v18: 회전 베기 draws a full spin (slashes %d) and pays 23 HP with MP 이터 (MP 25의 90%%)" % v18_war.fx_layer().slash_count())

	# 저장 왕복 — 8칸 슬롯 · 스킬 단계 · 패시브 표가 JSON 저장에서 보존
	var v18_w_save = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(v18_w_save) and gs.set_active_slot(0), "v18: Warrior save with 8 slots & passives round-trips through JSON")
	check((gs.character_skill_slots() as Array).size() == 8 and gs.character_slot_skill(0) == {"id": "slash", "tier": 2} and gs.character_skill_tier("dash") == 1 and gs.character_skill_tier("whirlwind") == 1 and gs.passive_skill_tier("mp_eater") == 2 and gs.passive_skill_tier("iron_body") == 2 and gs.passive_skill_tier("multi_slash") == 2, "v18: Save preserves 8 slots, skill tiers and passive_skills after reload")
	# 옛 v17 4칸 세이브 정규화 — 8칸으로 확장
	var v18_old_char: Dictionary = {"skills": [{"id": "slash", "tier": 1}, null, null, null]}
	gs.ensure_character_skills(v18_old_char)
	check((v18_old_char["skills"] as Array).size() == 8 and v18_old_char["skills"][0] == {"id": "slash", "tier": 1} and v18_old_char["skills"][4] == null and typeof(v18_old_char.get("passive_skills", null)) == TYPE_DICTIONARY, "v18: Old 4-slot save is padded to 8 slots and gains passive_skills {}")

	# --- 3) 레인저 7스킬 — 더블 샷(2단) · 발목 사격 · 스턴 샷 · 급소 간파 · 바람의 가호 · 독화살 · 연속 사격 ---
	var v18_rng: Node = await _v17_start(gs, "ranger", 1)
	v18_rng.set_process(false)
	var v18_r_player = v18_rng.player_actor()
	var v18_r_mobs: Array = v18_rng.monster_actors()
	var v18_r_mob0 = v18_r_mobs[0]
	var v18_r_mob1 = v18_r_mobs[1]
	var v18_r_mob2 = v18_r_mobs[2]
	check(v18_rng != null and v18_rng.zone_id() == 1, "v18: Fresh ranger hunting ground opened")
	check(bool(_v18_learn(gs, "double_shot", 1).get("ok", false)) and gs.character_slot_skill(0).get("id", "") == "double_shot", "v18: Ranger learns 더블 샷 1단 from starter book")
	var v18_ds2: Dictionary = _v18_learn(gs, "double_shot", 2)
	check(bool(v18_ds2.get("ok", false)) and int(v18_ds2.get("tier", 0)) == 2 and is_equal_approx(float(v18_rng.SKILL_BALANCE["double_shot"]["damage_mult"][1]), 1.25), "v18: 더블 샷 2단 (Lv.5) upgrades and raises per-arrow damage to 125%%")
	_freeze_monsters(v18_rng, [v18_r_mob0])
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_walking(false)
	v18_r_player.set_facing_x(1.0)
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	v18_rng.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(0))
	check(v18_rng.fx_layer().projectile_count() == 2 and "\n".join(v18_rng.chat_history()).contains("[스킬] 더블 샷 2단!"), "v18: 더블 샷 2단 fires 2 arrows and logs 2단")
	_step(v18_rng, 0.016, 30)
	check(int(v18_r_mob0.monster_hp) < 2000, "v18: 더블 샷 2단 arrows deal damage (%d)" % (2000 - int(v18_r_mob0.monster_hp)))

	# 발목 사격 (Lv5) — 둔화
	var v18_ankle: Dictionary = _v18_learn(gs, "ankle_shot", 1)
	var v18_ankle_slot: int = _v18_slot_of(gs, "ankle_shot")
	check(bool(v18_ankle.get("ok", false)) and v18_ankle_slot == 1, "v18: Ranger learns 발목 사격 (slot %d)" % v18_ankle_slot)
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	v18_rng.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(v18_ankle_slot))
	_step(v18_rng, 0.016, 30)
	check(int(v18_r_mob0.monster_hp) < 2000 and v18_r_mob0.monster_slow_pct == 30.0 and v18_r_mob0.monster_slow_time > 0.0 and is_equal_approx(v18_rng._monster_speed_mult(v18_r_mob0), 0.7), "v18: 발목 사격 damages and slows the enemy by 30%% (%s · speed x%.2f)" % [v18_r_mob0.monster_status_summary(), v18_rng._monster_speed_mult(v18_r_mob0)])

	# 스턴 샷 (Lv10) — 완전 기절(이동 · 공격 불가)
	var v18_stun: Dictionary = _v18_learn(gs, "stun_shot", 1)
	var v18_stun_slot: int = _v18_slot_of(gs, "stun_shot")
	check(bool(v18_stun.get("ok", false)) and v18_stun_slot == 2, "v18: Ranger learns 스턴 샷 (slot %d)" % v18_stun_slot)
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	v18_rng.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(v18_stun_slot))
	_step(v18_rng, 0.016, 30)
	check(int(v18_r_mob0.monster_hp) < 2000 and v18_r_mob0.monster_stun_time > 0.0 and v18_r_mob0.monster_status_summary().contains("기절"), "v18: 스턴 샷 applies full stun (%s)" % v18_r_mob0.monster_status_summary())
	# 완전 스턴 상태 — 사거리 안으로 붙여도 움직이지도, 공격하지도 못한다
	var v18_r_ch: Dictionary = gs.active_character()
	v18_r_ch["hp"] = int(v18_r_ch.get("max_hp", 1))
	v18_r_ch["level"] = 10
	v18_r_mob0.position = (v18_r_player.position + Vector2(60.0, 0.0)).round()
	v18_r_mob0.monster_knock = Vector2.ZERO
	v18_r_mob0.monster_aggro = 4.0
	v18_r_mob0.monster_attack_cd = 0.0
	var v18_stun_pos: Vector2 = v18_r_mob0.position
	var v18_stun_hp: int = int(v18_r_ch["hp"])
	_step(v18_rng, 0.016, 12)
	check(v18_r_mob0.monster_stun_time > 0.0 and v18_r_mob0.position == v18_stun_pos and int(v18_r_ch["hp"]) == v18_stun_hp, "v18: Stunned enemy cannot move or attack (%s · HP %d)" % [v18_r_mob0.monster_status_summary(), int(v18_r_ch["hp"])])

	# 급소 간파 (Lv15 패시브) — 크리티컬 증가
	var v18_r_ch2: Dictionary = gs.active_character()
	var v18_crit_before: float = v18_rng._player_crit_chance(v18_r_ch2)
	var v18_weak: Dictionary = _v18_learn(gs, "weak_point", 1)
	var v18_crit_after: float = v18_rng._player_crit_chance(v18_r_ch2)
	check(bool(v18_weak.get("ok", false)) and gs.passive_skill_tier("weak_point") == 1 and _v18_slot_of(gs, "weak_point") == -1, "v18: Ranger learns passive 급소 간파 (no slot)")
	check(is_equal_approx(v18_crit_after, clampf(v18_crit_before + 0.08, 0.0, 0.75)), "v18: 급소 간파 1단 adds +8%%p crit chance (%.3f→%.3f)" % [v18_crit_before, v18_crit_after])

	# 바람의 가호 (Lv20 버프) — 방어력 증가
	var v18_wind_learn: Dictionary = _v18_learn(gs, "wind_blessing", 1)
	var v18_wind_slot: int = _v18_slot_of(gs, "wind_blessing")
	check(bool(v18_wind_learn.get("ok", false)) and v18_wind_slot == 3, "v18: Ranger learns 바람의 가호 (slot %d)" % v18_wind_slot)
	var v18_def_base: float = v18_rng.player_defense_value(gs.active_character())
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	v18_rng.reset_skill_cooldowns()
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(v18_wind_slot))
	check(v18_rng.wind_blessing_time() > 0.0 and is_equal_approx(v18_rng.player_defense_value(gs.active_character()), snappedf(v18_def_base * 1.30, 0.1)), "v18: 바람의 가호 raises defense by 30%% for its duration (%.1f→%.1f)" % [v18_def_base, v18_rng.player_defense_value(gs.active_character())])

	# 독화살 (Lv25) — 중독 지속 피해
	var v18_poison_learn: Dictionary = _v18_learn(gs, "poison_arrow", 1)
	var v18_poison_slot: int = _v18_slot_of(gs, "poison_arrow")
	check(bool(v18_poison_learn.get("ok", false)) and v18_poison_slot == 4, "v18: Ranger learns 독화살 into active slot 5 (slot %d)" % v18_poison_slot)
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_walking(false)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	v18_rng.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	v18_rng.set_skill_page(1)
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(v18_poison_slot))
	v18_rng.set_skill_page(0)
	_step(v18_rng, 0.016, 30)
	check(v18_r_mob0.monster_poison_dps == 6.0 and v18_r_mob0.monster_poison_time > 0.0 and v18_r_mob0.monster_status_summary().contains("중독"), "v18: 독화살 poisons the target for damage over time (%s)" % v18_r_mob0.monster_status_summary())
	var v18_poison_hp1: int = int(v18_r_mob0.monster_hp)
	_step(v18_rng, 0.016, 70)
	var v18_poison_hp2: int = int(v18_r_mob0.monster_hp)
	check(v18_poison_hp2 <= v18_poison_hp1 - 6 and "\n".join(v18_rng.chat_history()).contains("[중독]"), "v18: Poison ticks damage over time (%d→%d after 1.1s)" % [v18_poison_hp1, v18_poison_hp2])
	v18_rng._process(6.0)
	check(v18_r_mob0.monster_poison_time <= 0.0 and v18_r_mob0.monster_poison_dps == 0.0, "v18: Poison expires after its duration")
	v18_rng.set_process(false)

	# 연속 사격 (Lv30 패시브) — 평타 시 확률로 화살 한 발 더
	var v18_follow_learn: Dictionary = _v18_learn(gs, "follow_up", 1)
	check(bool(v18_follow_learn.get("ok", false)) and gs.passive_skill_tier("follow_up") == 1 and _v18_slot_of(gs, "follow_up") == -1, "v18: Ranger learns passive 연속 사격 (no slot)")
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	gs.active_character()["level"] = 30
	v18_rng.reset_skill_cooldowns()
	v18_rng.fx_layer().clear_all()
	v18_rng.set_skill_rng_seed(_v18_seed_for(0.25, true))
	v18_rng._player_attack_cd = 0.0
	v18_rng._attack_monster(v18_r_mob0)
	var v18_follow_proc: bool = false
	for pj in v18_rng.fx_layer()._projectiles:
		if str((pj as Dictionary).get("payload", {}).get("skill_id", "")) == "follow_up":
			v18_follow_proc = true
	check(v18_rng.fx_layer().projectile_count() == 2 and v18_follow_proc and "\n".join(v18_rng.chat_history()).contains("연속 사격"), "v18: 연속 사격 fires an extra arrow on a successful roll (projectiles %d)" % v18_rng.fx_layer().projectile_count())
	v18_rng.fx_layer().clear_all()
	v18_rng.set_skill_rng_seed(_v18_seed_for(0.25, false))
	v18_rng._player_attack_cd = 0.0
	v18_rng._attack_monster(v18_r_mob0)
	check(v18_rng.fx_layer().projectile_count() == 1, "v18: 연속 사격 fires only the basic arrow on a failed roll (projectiles %d)" % v18_rng.fx_layer().projectile_count())
	v18_rng.fx_layer().clear_all()

	# --- 슬롯 2페이지 · 드래그 · 소모품 슬롯 ---
	check(v18_rng.skill_page() == 0 and v18_rng.skill_slot_button(0).visible and v18_rng.skill_slot_button(3).visible and not v18_rng.skill_slot_button(4).visible and not v18_rng.skill_slot_button(7).visible, "v18: Slot page 1 shows slots 1–4 and hides slots 5–8")
	check(v18_rng.skill_slot_button(4).text.contains("독화살") and v18_rng.skill_slot_button(7).text.contains("🔒"), "v18: Page 2 slot 5 holds 독화살; slot 8 stays locked")
	# 페이지 드래그(왼쪽) — 드래그로 페이지가 넘어가고 버튼 오클릭(발동)이 없어야 한다
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	v18_rng.reset_skill_cooldowns()
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	await _wait(2)
	var v18_drag_start: Vector2 = v18_rng.skill_slot_button(0).get_global_rect().get_center()
	_touch_down(0, v18_drag_start)
	await _wait(2)
	_touch_drag(0, v18_drag_start + Vector2(-30.0, 0.0), Vector2(-30.0, 0.0))
	await _wait(1)
	_touch_drag(0, v18_drag_start + Vector2(-70.0, 0.0), Vector2(-40.0, 0.0))
	await _wait(1)
	_touch_up(0, v18_drag_start + Vector2(-70.0, 0.0))
	await _wait(3)
	check(v18_rng.skill_page() == 1 and v18_rng.skill_slot_button(4).visible and not v18_rng.skill_slot_button(0).visible, "v18 touch: Dragging the skill bar left turns to page 2 (slots 5–8)")
	check(v18_rng.skill_cooldown_for("double_shot") <= 0.0 and int(gs.active_character().get("mana", 0)) == int(gs.active_character().get("max_mana", 75)), "v18 touch: Page drag does not misfire the slot button under the finger")
	# 페이지 2에서 드래그(오른쪽)로 되돌아오기 — 마찬가지로 발동 없음
	var v18_drag2_start: Vector2 = v18_rng.skill_slot_button(4).get_global_rect().get_center()
	_touch_down(0, v18_drag2_start)
	await _wait(2)
	_touch_drag(0, v18_drag2_start + Vector2(30.0, 0.0), Vector2(30.0, 0.0))
	await _wait(1)
	_touch_drag(0, v18_drag2_start + Vector2(70.0, 0.0), Vector2(40.0, 0.0))
	await _wait(1)
	_touch_up(0, v18_drag2_start + Vector2(70.0, 0.0))
	await _wait(3)
	check(v18_rng.skill_page() == 0 and v18_rng.skill_cooldown_for("poison_arrow") <= 0.0, "v18 touch: Dragging right returns to page 1 without casting 독화살")
	# 페이지 2의 잠긴 슬롯 터치
	v18_rng.set_skill_page(1)
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(7))
	check(v18_rng.action_hint_text().contains("잠긴"), "v18: Tapping locked slot 8 shows a locked-slot hint (%s)" % v18_rng.action_hint_text())
	v18_rng.set_skill_page(0)
	await _wait(2)

	# 가방 UI에서 물약 [슬롯 장착] → 슬롯 1번(더블 샷)에 장착 → 터치 시 물약 우선 사용
	var v18_menu_btn: Button = _find(v18_rng, "MenuButton") as Button
	await _tap_control(v18_menu_btn)
	await _wait(2)
	await _tap_control(_find(v18_rng, "MenuTab_bag") as Control)
	await _wait(2)
	var v18_potion_uid: int = _v17_item_uid(gs, "potion_hp")
	var v18_potion_btn: Button = _find(v18_rng, "BagItemButton_%d" % v18_potion_uid) as Button
	check(v18_potion_btn != null, "v18: Bag lists 체력 물약 for slot assignment")
	await _tap_control(v18_potion_btn)
	await _wait(2)
	var v18_slot_btn: Button = _find(v18_rng, "BagInfoSlotButton") as Button
	check(v18_slot_btn != null and v18_slot_btn.visible and v18_slot_btn.text.contains("슬롯 장착"), "v18: Consumable info panel shows [슬롯 장착]")
	await _tap_control(v18_slot_btn)
	await _wait(2)
	var v18_picker: GridContainer = _find(v18_rng, "BagSlotPicker") as GridContainer
	check(v18_picker != null and v18_picker.visible and v18_picker.get_child_count() == 8, "v18: [슬롯 장착] opens an 8-slot picker")
	var v18_pick0: Button = _find(v18_rng, "BagSlotPick_0") as Button
	check(v18_pick0 != null and v18_pick0.text.contains("더블 샷"), "v18: Slot picker shows 슬롯 1 holds 더블 샷 (%s)" % (v18_pick0.text if v18_pick0 != null else "<null>"))
	await _tap_control(v18_pick0)
	await _wait(2)
	check(gs.character_slot_item(0) == "potion_hp" and str(gs.character_slot_skill(0).get("id", "")) == "double_shot" and "\n".join(v18_rng.chat_history()).contains("1번 스킬 슬롯에 장착"), "v18: Potion is attached to slot 1 (skill stays underneath · consumable has priority)")
	await _tap_control(_find(v18_rng, "MenuCloseButton") as Control)
	await _wait(2)
	check(v18_rng.skill_slot_button(0).text.contains("체력") and v18_rng.skill_slot_button(0).get_meta("item_id", "") == "potion_hp", "v18: Slot 1 shows the attached potion on the skill bar (%s)" % v18_rng.skill_slot_button(0).text)
	# HP를 깎고 포션 수량을 1개로 만든 뒤 슬롯 1번 터치 → 물약 사용(스킬 발동 아님)
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(180.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	for item_p in gs.active_inventory():
		if str(item_p.get("id", "")) == "potion_hp":
			item_p["count"] = 1
	var v18_r_ch3: Dictionary = gs.active_character()
	v18_r_ch3["hp"] = int(v18_r_ch3.get("max_hp", 1)) - 60
	v18_r_ch3["mana"] = int(v18_r_ch3.get("max_mana", 75))
	var v18_use_hp_before: int = int(v18_r_ch3["hp"])
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(0))
	check(int(v18_r_ch3["hp"]) == v18_use_hp_before + 50 and gs.inventory_item_count("potion_hp") == 0 and "\n".join(v18_rng.chat_history()).contains("체력 물약 사용"), "v18: Tapping slot 1 uses the attached 체력 물약 first (HP %d→%d)" % [v18_use_hp_before, int(v18_r_ch3["hp"])])
	check(v18_rng.skill_cooldown_for("double_shot") <= 0.0 and int(v18_r_ch3["mana"]) == int(v18_r_ch3.get("max_mana", 75)) and gs.character_slot_item(0) == "" and str(gs.character_slot_skill(0).get("id", "")) == "double_shot", "v18: Consumable takes priority over the skill; when the last potion is used the slot clears and the skill stays")
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(0))
	check(v18_rng.skill_cooldown_for("double_shot") > 0.0 and int(v18_r_ch3["mana"]) == int(v18_r_ch3.get("max_mana", 75)) - 10, "v18: With no potion left, tapping slot 1 casts 더블 샷 (MP -10)")
	# 빈 슬롯(7번 = index 6)에 마력 물약을 직접 장착 → 페이지 2에서 터치 사용
	var v18_assign6: Dictionary = gs.assign_consumable_to_slot(6, "potion_mp")
	check(bool(v18_assign6.get("ok", false)) and gs.character_slot_item(6) == "potion_mp" and typeof(gs.character_skill_slots()[6]) == TYPE_DICTIONARY and not (gs.character_skill_slots()[6] as Dictionary).has("id"), "v18: Consumable can be attached to an empty slot (slot 7)")
	v18_rng.set_skill_page(1)
	v18_rng._refresh_skill_bar()
	v18_r_ch3["mana"] = 5
	var v18_mp_potion_before: int = gs.inventory_item_count("potion_mp")
	await _wait(2)
	await _tap_control(v18_rng.skill_slot_button(6))
	check(int(v18_r_ch3["mana"]) == 35 and gs.inventory_item_count("potion_mp") == v18_mp_potion_before - 1 and gs.character_slot_item(6) == "potion_mp", "v18: Tapping a consumable-only slot on page 2 uses 마력 물약 (MP 5→%d)" % int(v18_r_ch3["mana"]))
	v18_rng.set_skill_page(0)

	# 자동사냥 — 쿨타임 중인 스킬은 건너뛰고 다른 배운 액티브를 쿨타임마다 자동 발동
	v18_rng.set_skill_page(0)
	v18_r_player.position = _L(150, 420)
	v18_r_player.set_walking(false)
	v18_r_player.set_facing_x(1.0)
	_freeze_monsters(v18_rng, [v18_r_mob0])
	_v18_place([v18_r_mob0], [v18_r_player.position + Vector2(160.0, 0.0)])
	v18_rng.clear_target()
	v18_rng._update_camera()
	v18_rng.reset_skill_cooldowns()
	v18_rng._skill_cooldowns["double_shot"] = 5.0
	v18_rng._auto_hunt_retarget_cd = 0.0
	v18_rng._auto_hunt_exclude = null
	v18_r_ch3["mana"] = int(v18_r_ch3.get("max_mana", 75))
	v18_r_ch3["hp"] = int(v18_r_ch3.get("max_hp", 1))
	v18_rng._set_auto_hunt(true)
	await _wait(2)
	_step(v18_rng, 0.016, 2)
	check(v18_rng.is_auto_hunting() and v18_rng.skill_cooldown_for("double_shot") > 0.0 and v18_rng.skill_cooldown_for("ankle_shot") > 0.0, "v18: Auto-hunt skips a cooling skill and casts the next ready active (double_shot on cd · ankle_shot cast)")
	v18_rng._set_auto_hunt(false)
	await _wait(1)

	# 저장 왕복 — 슬롯 소모품 · 패시브 · 5개 액티브 슬롯 보존
	var v18_r_save = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(v18_r_save) and gs.set_active_slot(0), "v18: Ranger save with skill-slot potion & passives round-trips through JSON")
	check(gs.character_slot_item(6) == "potion_mp" and gs.character_slot_skill(4).get("id", "") == "poison_arrow" and gs.character_skill_tier("double_shot") == 2 and gs.passive_skill_tier("weak_point") == 1 and gs.passive_skill_tier("follow_up") == 1 and (gs.character_skill_slots() as Array).size() == 8, "v18: Save preserves slot consumable, 5 active slots, skill tiers and passives")

	# --- 4) 메이지 7스킬 — 파이어볼(2단) · 화염 속박 · 텔레포트 · 마력의 샘 · 화염의 고리 · 배리어 · 메테오 ---
	var v18_mag: Node = await _v17_start(gs, "mage", 1)
	v18_mag.set_process(false)
	var v18_m_player = v18_mag.player_actor()
	var v18_m_mobs: Array = v18_mag.monster_actors()
	var v18_m_mob0 = v18_m_mobs[0]
	var v18_m_mob1 = v18_m_mobs[1]
	check(v18_mag != null and v18_mag.zone_id() == 1, "v18: Fresh mage hunting ground opened")
	check(bool(_v18_learn(gs, "fireball", 1).get("ok", false)) and gs.character_slot_skill(0).get("id", "") == "fireball", "v18: Mage learns 파이어볼 1단 from starter book")
	var v18_fb2: Dictionary = _v18_learn(gs, "fireball", 2)
	check(bool(v18_fb2.get("ok", false)) and int(v18_fb2.get("tier", 0)) == 2, "v18: 파이어볼 2단 (Lv.5) upgrades in place")
	_freeze_monsters(v18_mag, [v18_m_mob0])
	v18_m_player.position = _L(150, 420)
	v18_m_player.set_walking(false)
	v18_m_player.set_facing_x(1.0)
	_v18_place([v18_m_mob0], [v18_m_player.position + Vector2(250.0, 0.0)])
	v18_mag.clear_target()
	v18_mag._update_camera()
	v18_mag.reset_skill_cooldowns()
	v18_mag.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_mag.skill_slot_button(0))
	check(v18_mag.fx_layer().projectile_kinds().has("fireball") and "\n".join(v18_mag.chat_history()).contains("[스킬] 파이어볼 2단!"), "v18: 파이어볼 2단 launches a fireball with the 2단 log")
	_step(v18_mag, 0.016, 30)
	check(int(v18_m_mob0.monster_hp) < 2000, "v18: 파이어볼 2단 deals magic damage (%d)" % (2000 - int(v18_m_mob0.monster_hp)))

	# 화염 속박 (Lv5) — 속박(이동 불가)
	var v18_bind: Dictionary = _v18_learn(gs, "flame_bind", 1)
	var v18_bind_slot: int = _v18_slot_of(gs, "flame_bind")
	check(bool(v18_bind.get("ok", false)) and v18_bind_slot == 1, "v18: Mage learns 화염 속박 (slot %d)" % v18_bind_slot)
	v18_m_player.position = _L(150, 420)
	v18_m_player.set_facing_x(1.0)
	_freeze_monsters(v18_mag, [v18_m_mob0])
	_v18_place([v18_m_mob0], [v18_m_player.position + Vector2(180.0, 0.0)])
	v18_mag.clear_target()
	v18_mag._update_camera()
	v18_mag.reset_skill_cooldowns()
	v18_mag.fx_layer().clear_all()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	await _wait(2)
	await _tap_control(v18_mag.skill_slot_button(v18_bind_slot))
	_step(v18_mag, 0.016, 30)
	check(int(v18_m_mob0.monster_hp) < 2000 and v18_m_mob0.monster_root_time > 0.0 and v18_m_mob0.monster_status_summary().contains("속박"), "v18: 화염 속박 roots the target (%s)" % v18_m_mob0.monster_status_summary())
	v18_m_mob0.monster_aggro = 4.0
	var v18_root_pos: Vector2 = v18_m_mob0.position
	_step(v18_mag, 0.016, 20)
	check(v18_m_mob0.monster_root_time > 0.0 and v18_m_mob0.position == v18_root_pos, "v18: Rooted enemy stays put while aggroed (moved %.1fpx)" % v18_m_mob0.position.distance_to(v18_root_pos))

	# 텔레포트 (Lv10) — 짧은 거리 순간이동
	var v18_tp: Dictionary = _v18_learn(gs, "teleport", 1)
	var v18_tp_slot: int = _v18_slot_of(gs, "teleport")
	check(bool(v18_tp.get("ok", false)) and v18_tp_slot == 2, "v18: Mage learns 텔레포트 (slot %d)" % v18_tp_slot)
	v18_m_player.position = _L(150, 420)
	v18_m_player.set_facing_x(1.0)
	v18_m_player.set_walking(false)
	v18_mag._update_camera()
	v18_mag.reset_skill_cooldowns()
	gs.active_character()["mana"] = int(gs.active_character().get("max_mana", 75))
	var v18_tp_start: Vector2 = v18_m_player.position
	await _wait(2)
	await _tap_control(v18_mag.skill_slot_button(v18_tp_slot))
	var v18_tp_dist: float = v18_m_player.position.distance_to(v18_tp_start)
	check(v18_tp_dist >= 150.0 and v18_mag.is_walkable(v18_m_player.position) and "\n".join(v18_mag.chat_history()).contains("순간이동"), "v18: 텔레포트 blinks the mage forward to a walkable spot (%.0fpx)" % v18_tp_dist)
	check(v18_mag.skill_cooldown_for("teleport") > 0.0, "v18: 텔레포트 starts its own cooldown")
	v18_m_player.position = _L(150, 420)
	v18_mag._update_camera()

	# 마력의 샘 (Lv15 패시브) — 최대 마나 %
	var v18_m_ch: Dictionary = gs.active_character()
	var v18_mp_base: int = int(v18_m_ch.get("max_mana", 0))
	var v18_spring: Dictionary = _v18_learn(gs, "mana_spring", 1)
	check(bool(v18_spring.get("ok", false)) and gs.passive_skill_tier("mana_spring") == 1 and _v18_slot_of(gs, "mana_spring") == -1, "v18: Mage learns passive 마력의 샘 (no slot)")
	check(int(v18_m_ch.get("max_mana", 0)) == int(round(float(v18_mp_base) * 1.10)), "v18: 마력의 샘 1단 increases max MP by 10%% (%d→%d)" % [v18_mp_base, int(v18_m_ch.get("max_mana", 0))])
	var v18_spring2: Dictionary = _v18_learn(gs, "mana_spring", 2)
	check(bool(v18_spring2.get("ok", false)) and gs.passive_skill_tier("mana_spring") == 2 and int(v18_m_ch.get("max_mana", 0)) == int(round(float(v18_mp_base) * 1.14)), "v18: 마력의 샘 2단 (Lv.20) raises the max MP bonus to 14%% (%d→%d)" % [v18_mp_base, int(v18_m_ch.get("max_mana", 0))])

	# 화염의 고리 (Lv20 패시브) — 몸 주변을 맴도는 화염구가 주기적으로 피해
	var v18_ring: Dictionary = _v18_learn(gs, "fire_ring", 1)
	check(bool(v18_ring.get("ok", false)) and gs.passive_skill_tier("fire_ring") == 1 and _v18_slot_of(gs, "fire_ring") == -1, "v18: Mage learns passive 화염의 고리 (no slot)")
	v18_m_player.position = _L(150, 420)
	_freeze_monsters(v18_mag, [v18_m_mob0])
	_v18_place([v18_m_mob0], [v18_m_player.position + Vector2(80.0, 0.0)])
	v18_mag.clear_target()
	v18_mag._update_camera()
	v18_mag.set_process(false)
	v18_mag._fire_ring_tick = 0.0
	v18_mag._process(0.016)
	var v18_ring_hp1: int = int(v18_m_mob0.monster_hp)
	check(v18_ring_hp1 < 2000, "v18: 화염의 고리 damages an enemy within its radius (hp %d)" % v18_ring_hp1)
	# 틱 간격(0.7초) — 간격 전에는 타지 않고, 간격이 차면 다시 탄다
	v18_m_player.position = _L(150, 420)
	v18_m_mob0.position = (v18_m_player.position + Vector2(70.0, 0.0)).round()
	v18_m_mob0.monster_knock = Vector2.ZERO
	v18_m_mob0.monster_aggro = 0.0
	v18_m_mob0.monster_move_timer = 999.0
	v18_mag._fire_ring_tick = 0.7
	v18_mag._update_skill_passives(0.3)
	var v18_ring_hp_mid: int = int(v18_m_mob0.monster_hp)
	v18_mag._update_skill_passives(0.45)
	var v18_ring_hp2: int = int(v18_m_mob0.monster_hp)
	check(v18_ring_hp_mid == v18_ring_hp1 and v18_ring_hp2 < v18_ring_hp1, "v18: 화염의 고리 burns on its 0.7s tick interval (before %d · after %d)" % [v18_ring_hp_mid, v18_ring_hp2])

	# 배리어 (Lv25 액티브) — 피해 흡수 보호막
	var v18_bar: Dictionary = _v18_learn(gs, "barrier", 1)
	var v18_bar_slot: int = _v18_slot_of(gs, "barrier")
	check(bool(v18_bar.get("ok", false)) and v18_bar_slot == 3, "v18: Mage learns 배리어 (slot %d)" % v18_bar_slot)
	v18_mag.reset_skill_cooldowns()
	v18_m_ch["mana"] = int(v18_m_ch.get("max_mana", 75))
	v18_m_ch["hp"] = 100
	var v18_bar_mp_before: int = int(v18_m_ch["mana"])
	await _wait(2)
	await _tap_control(v18_mag.skill_slot_button(v18_bar_slot))
	check(v18_mag.barrier_hp() == 40 and v18_mag.barrier_time() > 0.0 and int(v18_m_ch["mana"]) == v18_bar_mp_before - 16, "v18: 배리어 1단 grants a 40-damage shield (%.1fs · MP -16)" % v18_mag.barrier_time())
	v18_mag._apply_damage_to_player(25)
	check(int(v18_m_ch["hp"]) == 100 and v18_mag.barrier_hp() == 15, "v18: Shield absorbs 25 damage (HP 100 · shield 15)")
	v18_mag._apply_damage_to_player(25)
	check(int(v18_m_ch["hp"]) == 90 and v18_mag.barrier_hp() == 0 and v18_mag.barrier_time() <= 0.0, "v18: Shield absorbs the rest and only the excess hits HP (HP 100→%d)" % int(v18_m_ch["hp"]))
	v18_mag.set_process(false)

	# 메테오 (Lv30) — 지연 후 넓은 범위 폭발
	var v18_meteor: Dictionary = _v18_learn(gs, "meteor", 1)
	var v18_meteor_slot: int = _v18_slot_of(gs, "meteor")
	check(bool(v18_meteor.get("ok", false)) and v18_meteor_slot == 4, "v18: Mage learns 메테오 into active slot 5 (slot %d)" % v18_meteor_slot)
	v18_m_player.position = _L(150, 420)
	v18_m_player.set_walking(false)
	v18_m_player.set_facing_x(1.0)
	var v18_m_mob2 = v18_m_mobs[2]
	_freeze_monsters(v18_mag, [v18_m_mob0, v18_m_mob1, v18_m_mob2])
	_v18_place([v18_m_mob0, v18_m_mob1, v18_m_mob2], [v18_m_player.position + Vector2(180.0, 0.0), v18_m_player.position + Vector2(300.0, 0.0), v18_m_player.position + Vector2(650.0, 0.0)])
	v18_mag.clear_target()
	v18_mag._update_camera()
	v18_mag.reset_skill_cooldowns()
	v18_mag.fx_layer().clear_all()
	v18_m_ch["mana"] = int(v18_m_ch.get("max_mana", 75))
	v18_m_ch["hp"] = int(v18_m_ch.get("max_hp", 1))
	v18_mag.set_skill_page(1)
	await _wait(2)
	await _tap_control(v18_mag.skill_slot_button(v18_meteor_slot))
	v18_mag.set_skill_page(0)
	check(v18_mag.pending_meteor_count() == 1 and "\n".join(v18_mag.chat_history()).contains("메테오 낙하 예고"), "v18: 메테오 schedules a delayed impact at the target")
	check(int(v18_m_mob0.monster_hp) == 2000, "v18: 메테오 does not damage immediately (falls after the delay)")
	_step(v18_mag, 0.016, 34)
	check(v18_mag.pending_meteor_count() == 0 and int(v18_m_mob0.monster_hp) < 2000 and int(v18_m_mob1.monster_hp) < 2000 and int(v18_m_mob2.monster_hp) == 2000, "v18: 메테오 explodes in a wide area (target %d · neighbor %d · far %d)" % [int(v18_m_mob0.monster_hp), int(v18_m_mob1.monster_hp), int(v18_m_mob2.monster_hp)])
	check("\n".join(v18_mag.chat_history()).contains("메테오 폭발"), "v18: 메테오 explosion is logged")

	# --- 5) 스킬 정보 UI — 스킬 탭 설명란(임시 수치 표시) · 가방 스킬북 설명란 ---
	var v18_ui: Node = await _v17_start(gs, "warrior", 1)
	v18_ui.set_process(false)
	check(bool(_v18_learn(gs, "slash", 1).get("ok", false)), "v18 UI: Warrior learns 슬래시 1단 for the skill info checks")
	check(gs.grant_item("skillbook_slash_t2", 1), "v18 UI: Grant 슬래시 2단 book for bag info")
	v18_ui._refresh_hud()
	await _wait(2)
	await _tap_control(_find(v18_ui, "MenuButton") as Control)
	await _wait(2)
	check(_find(v18_ui, "MenuTab_skills") != null, "v18 UI: ☰ menu has the ⚔️ 스킬 tab")
	await _tap_control(_find(v18_ui, "MenuTab_skills") as Control)
	await _wait(2)
	check(v18_ui.skills_tab() != null and v18_ui.skills_tab().visible, "v18 UI: 스킬 tab page opens")
	var v18_ui_cards_ok: bool = true
	for sid_ui in ["slash", "mp_eater", "dash", "iron_body", "multi_slash", "bloodthirst", "whirlwind"]:
		if v18_ui.skill_info_text(sid_ui) == "":
			v18_ui_cards_ok = false
	check(v18_ui_cards_ok, "v18 UI: 스킬 tab lists all 7 warrior skills with description cards")
	check(v18_ui.skill_info_text("slash").contains("피해 200%") and v18_ui.skill_info_text("slash").contains("MP 12") and v18_ui.skill_info_text("slash").contains("쿨타임 5.0초"), "v18 UI: 슬래시 description shows provisional numbers — %s" % v18_ui.skill_info_text("slash"))
	check(v18_ui.skill_info_head_label("slash").text.contains("Lv.1") and v18_ui.skill_info_head_label("slash").text.contains("액티브") and v18_ui.skill_info_head_label("slash").text.contains("습득"), "v18 UI: 슬래시 card header shows Lv.1 · 액티브 · 습득 (%s)" % v18_ui.skill_info_head_label("slash").text)
	check(v18_ui.skill_info_text("mp_eater").contains("100%") and v18_ui.skill_info_head_label("mp_eater").text.contains("패시브") and v18_ui.skill_info_head_label("mp_eater").text.contains("미습득"), "v18 UI: MP 이터 card shows 패시브 and HP cost 100%% (%s)" % v18_ui.skill_info_text("mp_eater"))
	# 가방 스킬북 정보 — 2단 설명란(수치)과 사용 가능 레벨 표시
	await _tap_control(_find(v18_ui, "MenuTab_bag") as Control)
	await _wait(2)
	var v18_ui_book_uid: int = _v17_item_uid(gs, "skillbook_slash_t2")
	var v18_ui_book_btn: Button = _find(v18_ui, "BagItemButton_%d" % v18_ui_book_uid) as Button
	await _tap_control(v18_ui_book_btn)
	await _wait(2)
	var v18_ui_stats: Label = _find(v18_ui, "BagInfoStatsLabel") as Label
	var v18_ui_req: Label = _find(v18_ui, "BagInfoReqLabel") as Label
	var v18_ui_status: Label = _find(v18_ui, "BagInfoStatusLabel") as Label
	check(v18_ui_stats != null and v18_ui_stats.text.contains("피해 260%") and v18_ui_stats.text.contains("쿨타임 5.0초"), "v18 UI: 2단 skillbook info shows the tier's description with numbers (%s)" % (v18_ui_stats.text if v18_ui_stats != null else "<null>"))
	check(v18_ui_req != null and v18_ui_req.visible and v18_ui_req.text.contains("Lv.5"), "v18 UI: Skillbook info shows its required level (Lv.5)")
	check(v18_ui_status != null and v18_ui_status.text.contains("레벨이 부족"), "v18 UI: Skillbook info warns when the character level is too low (%s)" % (v18_ui_status.text if v18_ui_status != null else "<null>"))
	var v18_ui_action: Button = _find(v18_ui, "BagInfoActionButton") as Button
	await _tap_control(v18_ui_action)
	await _wait(2)
	check(gs.inventory_item_count("skillbook_slash_t2") == 1 and gs.character_skill_tier("slash") == 1 and v18_ui_status.text.contains("레벨이 부족"), "v18 UI: Using the 2단 book below Lv.5 is rejected and the book stays in the bag")
	gs.active_character()["level"] = 5
	await _tap_control(v18_ui_action)
	await _wait(2)
	check(gs.character_skill_tier("slash") == 2 and gs.inventory_item_count("skillbook_slash_t2") == 0 and "\n".join(v18_ui.chat_history()).contains("슬래시 2단을 습득했습니다"), "v18 UI: At Lv.5 the 2단 book upgrades 슬래시 through the bag UI")
	check(v18_ui.skill_slot_button(0).text.contains("슬래시 2단") and v18_ui.skill_slot_button(0).text.contains("⚔️"), "v18 UI: Slot 1 now shows 슬래시 2단 with the code icon (%s)" % v18_ui.skill_slot_button(0).text)
	await _tap_control(_find(v18_ui, "MenuTab_skills") as Control)
	await _wait(2)
	check(v18_ui.skill_info_head_label("slash").text.contains("습득 · 2단") and v18_ui.skill_info_text("slash").contains("피해 260%"), "v18 UI: 스킬 tab updates to 슬래시 2단 description after upgrade")
	await _tap_control(_find(v18_ui, "MenuCloseButton") as Control)
	await _wait(2)

	# 정리 — 세션/클라우드 상태 원복
	gs.active_character()["pk_status"] = "normal"
	gs.active_character()["pk_penalty_until"] = 0
	gs.set_pk_now_override(-1.0)
	mk._player_dead = false
	mk._death_timer = 0.0
	cloud.realtime_leave()
	cloud.realtime_outbox.clear()
	cloud.rpc_mock = Callable()
	gs.account_id = saved_account


	# =====================================================================
	# v19 — 사냥터도 같은 메뉴 모달(상속) · 스킬창 2분할 · 상세 팝업 [장착] · active_skills 분리
	# =====================================================================
	var v19_h: Node = await _v17_start(gs, "warrior", 1)
	v19_h.set_process(false)
	check(bool(_v18_learn(gs, "slash", 1).get("ok", false)) and bool(_v18_learn(gs, "dash", 1).get("ok", false)), "v19: hunting warrior learns 슬래시 1단 · 돌진 1단 for the shared UI checks")
	check(str(gs.character_slot_skill(0).get("id", "")) == "slash" and str(gs.character_slot_skill(1).get("id", "")) == "dash", "v19: 슬래시 · 돌진 auto-placed into slots 1 · 2")
	v19_h._refresh_hud()
	await _wait(2)
	await _tap_control(_find(v19_h, "MenuButton") as Control)
	await _wait(2)
	check(_find(v19_h, "MenuModal") != null and (_find(v19_h, "MenuModal") as Control).visible and _find(v19_h, "MenuTabRail") != null, "v19: HuntingGround inherits the redesigned MenuModal with the vertical MenuTabRail")
	await _tap_control(_find(v19_h, "MenuTab_skills") as Control)
	await _wait(2)
	check(_find(v19_h, "SkillsSplit") != null and _find(v19_h, "SkillsQuickPanel") != null and _find(v19_h, "SkillsListPanel") != null, "v19: hunting menu 스킬 tab has the same left/right 2-split skill window")
	check((_find(v19_h, "MenuHeaderTitle") as Label).text == "스킬" and _find(v19_h, "MenuHeaderBar") != null, "v19: hunting modal header shows 스킬")
	check(v19_h.skill_pip_count("slash") == 4 and v19_h.skill_pip_filled("slash", 0) and v19_h.skill_pip_count("dash") == 3, "v19: hunting skill list shows tier pip squares (slash 4 · dash 3)")
	# 페이지 2의 5번 슬롯을 선택하고 돌진을 [장착]
	await _tap_control(_find(v19_h, "SkillPageButton_1") as Control)
	await _wait(2)
	await _tap_control(v19_h.skill_quick_slot_button(4))
	await _wait(2)
	await _tap_control(v19_h.skill_icon_button("dash"))
	await _wait(2)
	check(v19_h.skill_detail_visible() and v19_h.skill_detail_title_label().text == "돌진 1/3", "v19: hunting skill icon opens the detail popup (돌진 1/3)")
	await _tap_control(v19_h.skill_detail_equip_button())
	await _wait(3)
	check(str(gs.character_slot_skill(4).get("id", "")) == "dash" and gs.character_slot_skill(1).is_empty(), "v19: hunting [장착] moves 돌진 into the chosen 5번 슬롯 and empties slot 2")
	v19_h.set_skill_page(1)
	await _wait(2)
	check(v19_h.skill_slot_button(4).text.contains("돌진"), "v19: hunting HUD skill bar slot 5 now shows 돌진 (%s)" % v19_h.skill_slot_button(4).text)
	# 점유된 슬롯(1번 — 슬래시)에 돌진을 장착하면 두 스킬이 자리를 맞바꾼다
	v19_h.set_skill_page(0)
	await _tap_control(_find(v19_h, "SkillPageButton_0") as Control)
	await _wait(2)
	await _tap_control(v19_h.skill_quick_slot_button(0))
	await _wait(2)
	await _tap_control(v19_h.skill_icon_button("dash"))
	await _wait(2)
	await _tap_control(v19_h.skill_detail_equip_button())
	await _wait(3)
	check(str(gs.character_slot_skill(0).get("id", "")) == "dash" and str(gs.character_slot_skill(4).get("id", "")) == "slash" and int(gs.character_slot_skill(4).get("tier", 0)) == 1, "v19: equipping onto an occupied slot swaps the two skills (dash ↔ slash)")
	check(gs.character_skill_tier("slash") == 1 and gs.character_skill_tier("dash") == 1, "v19: swapping keeps both skills learned")
	# 슬롯 해제 — 배운 단계는 active_skills 로 남는다
	check(bool(gs.clear_quick_slot(4).get("ok", false)), "v19: clear_quick_slot(5) empties the slot")
	check(gs.character_slot_skill(4).is_empty() and gs.character_skill_tier("slash") == 1 and gs.character_has_skill("slash"), "v19: cleared active skill stays learned in active_skills")
	# 슬롯에 있지 않은(미장착) 슬래시를 다시 6번 슬롯에 장착
	var v19_equip_again: Dictionary = gs.assign_skill_to_slot(5, "slash")
	check(bool(v19_equip_again.get("ok", false)) and str(gs.character_slot_skill(5).get("id", "")) == "slash" and gs.character_skill_tier("slash") == 1, "v19: assign_skill_to_slot re-equips an unequipped learned skill (%s)" % str(v19_equip_again))
	check(bool(gs.assign_consumable_to_slot(5, "potion_hp").get("ok", false)) and gs.character_slot_item(5) == "potion_hp" and str(gs.character_slot_skill(5).get("id", "")) == "slash", "v19: consumable still attaches to a skill slot (potion priority preserved)")
	# 저장 왕복 — 학습 표(active_skills) · 미장착 스킬 · 슬롯 소모품
	gs.clear_quick_slot(4)
	var v19_unequip_check: Dictionary = gs.clear_quick_slot(4)
	check(not bool(v19_unequip_check.get("ok", true)), "v19: clearing an already-empty slot reports an error")
	var v19_save = JSON.parse_string(JSON.stringify(gs.export_save_data()))
	gs.reset_session(gs.MODE_GUEST)
	check(gs.import_save_data(v19_save) and gs.set_active_slot(0), "v19: save with active_skills round-trips through JSON")
	check(gs.character_skill_tier("slash") == 1 and gs.character_skill_tier("dash") == 1 and str(gs.character_slot_skill(0).get("id", "")) == "dash", "v19: learned active_skills survive reload")
	check(gs.character_slot_item(5) == "potion_hp" and str(gs.character_slot_skill(5).get("id", "")) == "slash", "v19: slot 6 keeps both slash and its attached potion after reload")
	check(gs.character_slot_skill(4).is_empty() and int(gs.active_character().get("active_skills", {}).get("slash", 0)) == 1, "v19: unequipped slash stays in active_skills after reload")
	# 옛 세이브(active_skills 없음) — 슬롯의 스킬을 active_skills 로 마이그레이션하고 슬롯 내용은 유지
	var v19_old_char: Dictionary = {"skills": [{"id": "slash", "tier": 2}, null, null, null, null, null, null, null]}
	gs.ensure_character_skills(v19_old_char)
	check(typeof(v19_old_char.get("active_skills", null)) == TYPE_DICTIONARY and int((v19_old_char["active_skills"] as Dictionary).get("slash", 0)) == 2 and v19_old_char["skills"][0] == {"id": "slash", "tier": 2} and v19_old_char["skills"][4] == null, "v19: old save without active_skills migrates slot skills into active_skills without altering slots")
	# 미장착 상태에서도 스킬북으로 단계를 올릴 수 있다 — 슬롯 없이 active_skills만 2단으로
	check(bool(gs.clear_quick_slot(5).get("ok", false)) and gs.character_slot_skill(5).is_empty() and gs.character_skill_tier("slash") == 1, "v19: clearing slot 6 unequips slash and its potion while keeping slash learned")
	gs.active_character()["level"] = 40
	var v19_up: Dictionary = gs.learn_skill("slash", 2)
	check(bool(v19_up.get("ok", false)) and bool(v19_up.get("upgraded", false)) and int(v19_up.get("tier", 0)) == 2 and int(v19_up.get("slot", 0)) == -1, "v19: upgrading an unequipped learned skill succeeds with slot -1 — %s" % str(v19_up))
	check(gs.character_skill_tier("slash") == 2 and gs.character_slot_skill(5).is_empty() and int(gs.active_character().get("active_skills", {}).get("slash", 0)) == 2, "v19: unequipped slash upgrades to 2단 in active_skills without occupying a slot")
	var v19_place_up: Dictionary = gs.assign_skill_to_slot(1, "slash")
	check(bool(v19_place_up.get("ok", false)) and str(gs.character_slot_skill(1).get("id", "")) == "slash" and int(gs.character_slot_skill(1).get("tier", 0)) == 2, "v19: [장착] places the upgraded unequipped slash 2단 into a slot (%s)" % str(v19_place_up))

	_finish()


func v16_has_wrong(result: Dictionary) -> bool:
	return bool(result.get("ok", false))


func _finish() -> void:
	print("TEST_RESULT passed=%d failures=%d" % [passed, failures.size()])
	for f in failures:
		print(" - ", f)
	quit(0 if failures.is_empty() else 1)
