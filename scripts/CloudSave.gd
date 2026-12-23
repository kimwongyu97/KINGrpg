extends Node

## KINGrpg 클라우드 저장 도우미.
## - Supabase PostgREST RPC(kingrpg_login_or_register / kingrpg_save_data) 호출
## - 온라인 접속자(presence) 동기화 — kingrpg_upsert_presence / kingrpg_get_online_players / kingrpg_remove_presence
##   (SQL 미설치 시 404 를 조용히 무시하고 아무 것도 표시하지 않는다 — 가짜 봇 없음)
## - 마지막 로그인 아이디(user://kingrpg_prefs.json)와 로컬 백업(user://kingrpg_local_cache.json) 관리
## - 비밀번호 원문은 저장하지 않고 SHA-256 해시만 메모리/로컬 백업에 보관한다.

signal login_finished(result: Dictionary)
signal save_finished(result: Dictionary)
signal status_changed(status: String)
## 같은 map_id 에 접속 중인 다른 실제 플레이어 목록을 받았다.
signal online_players_fetched(map_id: String, players: Array)

const SUPABASE_URL := "https://stuhbsmzusivrbbqowzp.supabase.co"
const SUPABASE_PUBLISHABLE_KEY := "sb_publishable_cFkQ1-TEASOnQROXpdeQnw_4zsIhYS8"
const RPC_LOGIN := "kingrpg_login_or_register"
const RPC_SAVE := "kingrpg_save_data"
const RPC_UPSERT_PRESENCE := "kingrpg_upsert_presence"
const RPC_GET_ONLINE_PLAYERS := "kingrpg_get_online_players"
const RPC_REMOVE_PRESENCE := "kingrpg_remove_presence"
const PREF_PATH := "user://kingrpg_prefs.json"
const CACHE_PATH := "user://kingrpg_local_cache.json"
const RETRY_DELAYS := [5.0, 15.0, 30.0]
## presence 업서트 최소 간격(초) — 이동 중엔 이 간격으로, 맵 변경·채팅은 force 로 즉시 보낸다.
const PRESENCE_THROTTLE_SECONDS := 1.2
## 서버가 접속 중으로 간주하는 유효 시간(초) — kingrpg_get_online_players SQL 과 같은 값.
const PRESENCE_ONLINE_WINDOW_SECONDS := 15.0

var rpc_mock: Callable = Callable()
var prefs_path: String = PREF_PATH
var cache_path: String = CACHE_PATH
## 테스트에서 짧게 바꿔 쓰기 위한 presence 스로틀 간격(초).
var presence_throttle_seconds: float = PRESENCE_THROTTLE_SECONDS

var _http: HTTPRequest = null
var _retry_timer: Timer = null
var _active_kind: String = ""
var _active_login_account: String = ""
var _active_save_payload: Dictionary = {}
var _queued_save: Dictionary = {}
var _login_token: int = 0
var _retry_payload: Dictionary = {}
var _retry_count: int = 0
var _last_status: String = "idle"

# --- 온라인 접속자(presence) 상태 ---
var _presence_http: HTTPRequest = null
var _presence_remove_http: HTTPRequest = null
var _presence_fetch_http: HTTPRequest = null
var _presence_throttle_timer: Timer = null
var _presence_account_id: String = ""
var _presence_pending_body: Dictionary = {}
var _presence_pending_force: bool = false
var _presence_last_sent_ms: int = -9
var _presence_in_flight: bool = false
var _presence_fetch_in_flight: bool = false
var _presence_fetch_map_id: String = ""
## Supabase 에 presence RPC 가 설치되어 있는지 — 404(PGRST202)면 false 로 두고 조용히 멈춘다.
var _presence_available: bool = true
var _presence_upsert_calls: int = 0
var _presence_fetch_calls: int = 0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.name = "CloudHttpRequest"
	_http.timeout = 20.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

	_retry_timer = Timer.new()
	_retry_timer.name = "CloudRetryTimer"
	_retry_timer.one_shot = true
	add_child(_retry_timer)
	_retry_timer.timeout.connect(_on_retry_timeout)

	_presence_http = _make_aux_http("PresenceHttpRequest", 10.0, _on_presence_upsert_completed)
	_presence_remove_http = _make_aux_http("PresenceRemoveHttpRequest", 10.0, _on_presence_remove_completed)
	_presence_fetch_http = _make_aux_http("PresenceFetchHttpRequest", 10.0, _on_presence_fetch_completed)

	_presence_throttle_timer = Timer.new()
	_presence_throttle_timer.name = "PresenceThrottleTimer"
	_presence_throttle_timer.one_shot = true
	add_child(_presence_throttle_timer)
	_presence_throttle_timer.timeout.connect(_on_presence_throttle_timeout)


func _make_aux_http(node_name: String, timeout: float, on_completed: Callable) -> HTTPRequest:
	var http := HTTPRequest.new()
	http.name = node_name
	http.timeout = timeout
	add_child(http)
	http.request_completed.connect(on_completed)
	return http


## ---------------------------------------------------------------------------
## 공개 요청 API
## ---------------------------------------------------------------------------
func request_login(account_id: String, pass_hash: String) -> bool:
	# 이전 로그인/저장 요청이 남아 있으면 취소하고 새 로그인 요청 하나만 보낸다.
	if _active_kind != "" and _http != null and not rpc_mock.is_valid():
		_http.cancel_request()
	_active_kind = ""
	_active_login_account = ""
	_active_save_payload = {}
	cancel_login()
	_queued_save = {}
	_clear_retry()
	_login_token += 1
	var token: int = _login_token
	_active_kind = "login"
	_active_login_account = account_id
	var body: Dictionary = {
		"p_account": account_id,
		"p_pass_hash": pass_hash,
	}

	if rpc_mock.is_valid():
		var mock_result = rpc_mock.call(RPC_LOGIN, body.duplicate(true))
		call_deferred("_finish_mock_login", token, mock_result)
		return true

	var err: int = _send_rpc(RPC_LOGIN, body)
	if err != OK:
		_active_kind = ""
		_active_login_account = ""
		call_deferred("_emit_login_result", token, _login_transport_error("HTTPRequest error %d" % err))
	return true


func cancel_login() -> void:
	if _active_kind == "login":
		if _http != null and not rpc_mock.is_valid():
			_http.cancel_request()
		_active_kind = ""
		_active_login_account = ""
	# 대기 중인 mock 응답도 무시하도록 토큰을 올린다.
	_login_token += 1


func request_save(account_id: String, pass_hash: String, data: Dictionary) -> bool:
	var payload: Dictionary = {
		"account_id": account_id,
		"pass_hash": pass_hash,
		"data": data.duplicate(true),
	}
	if rpc_mock.is_valid():
		_set_status("saving")
		call_deferred("_finish_mock_save", payload)
		return true

	if _active_kind != "":
		_queued_save = payload
		_set_status("saving")
		return true

	_clear_retry()
	_start_save(payload)
	return true


## ---------------------------------------------------------------------------
## HTTP / mock 처리
## ---------------------------------------------------------------------------
func _send_rpc(rpc_name: String, body: Dictionary) -> int:
	return _send_rpc_on(_http, rpc_name, body)


func _send_rpc_on(http: HTTPRequest, rpc_name: String, body: Dictionary) -> int:
	if http == null:
		return ERR_UNCONFIGURED
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_PUBLISHABLE_KEY,
		"Authorization: Bearer " + SUPABASE_PUBLISHABLE_KEY,
		"Content-Type: application/json",
	])
	var url: String = SUPABASE_URL + "/rest/v1/rpc/" + rpc_name
	return http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))


func _start_save(payload: Dictionary) -> void:
	_active_kind = "save"
	_active_save_payload = payload
	_set_status("saving")
	var body: Dictionary = {
		"p_account": str(payload.get("account_id", "")),
		"p_pass_hash": str(payload.get("pass_hash", "")),
		"p_data": payload.get("data", {}),
	}
	var err: int = _send_rpc(RPC_SAVE, body)
	if err != OK:
		_active_kind = ""
		_active_save_payload = {}
		_handle_save_result(payload, {
			"ok": false,
			"error_code": "network_error",
			"message": "네트워크 오류 — 다시 시도해 주세요.",
		})


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var kind: String = _active_kind
	var login_account: String = _active_login_account
	var save_payload: Dictionary = _active_save_payload
	_active_kind = ""
	_active_login_account = ""
	_active_save_payload = {}

	var text: String = body.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	var parsed_dict: Dictionary = parsed if typeof(parsed) == TYPE_DICTIONARY else {}

	if kind == "login":
		if result != HTTPRequest.RESULT_SUCCESS:
			_emit_login_result(_login_token, _login_transport_error("HTTPResult %d" % result))
		elif response_code < 200 or response_code >= 300:
			print("KINGrpg cloud login HTTP %d: %s" % [response_code, text.left(300)])
			_emit_login_result(_login_token, _login_transport_error("HTTP %d %s" % [response_code, text.left(160)]))
		elif parsed_dict.is_empty():
			print("KINGrpg cloud login invalid JSON: %s" % text.left(300))
			_emit_login_result(_login_token, _login_transport_error("invalid JSON response"))
		else:
			var normalized: Dictionary = _normalize_login_response(parsed_dict)
			_emit_login_result(_login_token, normalized)
		return

	if kind == "save":
		if result != HTTPRequest.RESULT_SUCCESS:
			_handle_save_result(save_payload, {
				"ok": false,
				"error_code": "network_error",
				"message": "네트워크 오류 — 다시 시도해 주세요.",
			})
		elif response_code < 200 or response_code >= 300:
			print("KINGrpg cloud save HTTP %d: %s" % [response_code, text.left(300)])
			_handle_save_result(save_payload, {
				"ok": false,
				"error_code": "network_error",
				"message": "네트워크 오류 — 다시 시도해 주세요.",
			})
		elif parsed_dict.is_empty():
			_handle_save_result(save_payload, {
				"ok": false,
				"error_code": "network_error",
				"message": "네트워크 오류 — 다시 시도해 주세요.",
			})
		else:
			var ok: bool = bool(parsed_dict.get("ok", false))
			if ok:
				_handle_save_result(save_payload, {"ok": true})
			else:
				var error_code: String = str(parsed_dict.get("error", "unauthorized"))
				_handle_save_result(save_payload, {
					"ok": false,
					"error_code": error_code,
					"message": "로그인이 만료되었습니다. 다시 로그인해 주세요." if error_code == "unauthorized" else "클라우드 저장에 실패했습니다.",
				})
		_flush_queued_save()
		return

	# 이전 요청을 취소한 뒤 늦게 도착한 응답은 무시한다.
	if not login_account.is_empty():
		_flush_queued_save()


func _finish_mock_login(token: int, mock_result) -> void:
	if token != _login_token:
		return
	_active_kind = ""
	_active_login_account = ""
	var raw: Dictionary = mock_result if typeof(mock_result) == TYPE_DICTIONARY else {"ok": false, "error": "server_error"}
	_emit_login_result(token, _normalize_login_response(raw))


func _emit_login_result(token: int, result: Dictionary) -> void:
	if token != _login_token:
		return
	login_finished.emit(result)


func _finish_mock_save(payload: Dictionary) -> void:
	var raw = rpc_mock.call(RPC_SAVE, {
		"p_account": str(payload.get("account_id", "")),
		"p_pass_hash": str(payload.get("pass_hash", "")),
		"p_data": payload.get("data", {}),
	})
	var result: Dictionary = {"ok": true}
	if typeof(raw) == TYPE_DICTIONARY and not bool(raw.get("ok", false)):
		result = {
			"ok": false,
			"error_code": str(raw.get("error", "unauthorized")),
			"message": "클라우드 저장에 실패했습니다.",
		}
	_handle_save_result(payload, result)


func _handle_save_result(payload: Dictionary, result: Dictionary) -> void:
	var final_result: Dictionary = result.duplicate(true)
	final_result["account_id"] = str(payload.get("account_id", ""))
	if bool(final_result.get("ok", false)):
		_clear_retry()
		_set_status("saved")
		save_finished.emit(final_result)
		return
	_set_status("error")
	save_finished.emit(final_result)
	var error_code: String = str(result.get("error_code", ""))
	if not rpc_mock.is_valid() and (error_code == "network_error" or error_code == "server_error") and not payload.is_empty():
		_schedule_retry(payload)


func _flush_queued_save() -> void:
	if _active_kind != "" or _queued_save.is_empty():
		return
	var next: Dictionary = _queued_save
	_queued_save = {}
	_start_save(next)


func _normalize_login_response(parsed: Dictionary) -> Dictionary:
	if bool(parsed.get("ok", false)):
		var data = parsed.get("save_data", {})
		if typeof(data) == TYPE_STRING:
			var parsed_data = JSON.parse_string(data)
			if typeof(parsed_data) == TYPE_DICTIONARY:
				data = parsed_data
		if typeof(data) != TYPE_DICTIONARY:
			data = {}
		return {
			"ok": true,
			"created": bool(parsed.get("created", false)),
			"save_data": data,
		}
	var error_code: String = str(parsed.get("error", "server_error"))
	var message: String = "네트워크 오류 — 다시 시도해 주세요."
	if error_code == "wrong_password":
		message = "비밀번호가 틀렸습니다."
	elif error_code == "unauthorized":
		message = "아이디 또는 비밀번호가 올바르지 않습니다."
	elif error_code == "invalid_account":
		message = "아이디는 한글·영문·숫자 2~20자여야 합니다."
	return {
		"ok": false,
		"error_code": error_code,
		"message": message,
	}


func _login_transport_error(detail: String) -> Dictionary:
	print("KINGrpg cloud login failed: %s" % detail)
	var message: String = "네트워크 오류 — 다시 시도해 주세요."
	if detail != "":
		message = "%s (%s)" % [message, detail]
	return {
		"ok": false,
		"error_code": "network_error",
		"message": message,
	}


func _set_status(status: String) -> void:
	if status == _last_status:
		return
	_last_status = status
	status_changed.emit(status)


## ---------------------------------------------------------------------------
## 온라인 접속자(presence) 동기화 — 실제 접속 중인 플레이어만 표시
## ---------------------------------------------------------------------------
## 내 접속 위치/캐릭터를 서버에 올린다. 비동기(HTTPRequest) · 기본 1.2초 스로틀.
## force=true(맵 변경 · 채팅)면 간격과 상관없이 바로 보낸다.
func upsert_online_presence(account_id: String, char_data: Dictionary, map_id: String, pos: Vector2, pk_status: String, force: bool = false) -> void:
	if account_id.strip_edges() == "":
		return
	_presence_account_id = account_id
	var body: Dictionary = {
		"p_account": account_id,
		"p_char_data": char_data.duplicate(true),
		"p_map_id": map_id,
		"p_pos_x": pos.x,
		"p_pos_y": pos.y,
		"p_pk_status": pk_status,
	}
	_presence_pending_body = body
	if force:
		_presence_pending_force = true
	if not _presence_available:
		_presence_pending_body = {}
		return
	var now_ms: int = Time.get_ticks_msec()
	var elapsed: float = float(now_ms - _presence_last_sent_ms) / 1000.0
	var due: bool = _presence_last_sent_ms < 0 or force or elapsed >= presence_throttle_seconds
	if due and not _presence_in_flight:
		_start_presence_upsert_request()
		return
	if _presence_in_flight:
		# 응답이 오면 그때 최신 대기 본문을 이어서 보낸다.
		return
	var remaining: float = maxf(presence_throttle_seconds - elapsed, 0.01)
	if _presence_throttle_timer != null:
		_presence_throttle_timer.start(remaining)


func _start_presence_upsert_request() -> void:
	if _presence_pending_body.is_empty():
		return
	var body: Dictionary = _presence_pending_body
	_presence_pending_body = {}
	_presence_pending_force = false
	_presence_last_sent_ms = Time.get_ticks_msec()
	_presence_upsert_calls += 1
	if rpc_mock.is_valid():
		rpc_mock.call(RPC_UPSERT_PRESENCE, body.duplicate(true))
		return
	_presence_in_flight = true
	var err: int = _send_rpc_on(_presence_http, RPC_UPSERT_PRESENCE, body)
	if err != OK:
		_presence_in_flight = false


func _on_presence_upsert_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_presence_in_flight = false
	if result == HTTPRequest.RESULT_SUCCESS and _is_missing_presence_rpc(response_code, body):
		# Supabase 에 SQL 이 아직 설치되지 않음 — 오류 팝업/로그 없이 조용히 끈다.
		_presence_available = false
		_presence_pending_body = {}
		return
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		_flush_pending_presence()
		return
	# 네트워크 오류 · 기타 실패는 조용히 무시하고 다음 간격에 다시 시도한다.
	_flush_pending_presence()


func _on_presence_throttle_timeout() -> void:
	_flush_pending_presence()


func _flush_pending_presence() -> void:
	if _presence_pending_body.is_empty() or _presence_in_flight or not _presence_available:
		return
	var elapsed: float = float(Time.get_ticks_msec() - _presence_last_sent_ms) / 1000.0
	if _presence_pending_force or _presence_last_sent_ms < 0 or elapsed >= presence_throttle_seconds:
		_start_presence_upsert_request()
	elif _presence_throttle_timer != null:
		_presence_throttle_timer.start(maxf(presence_throttle_seconds - elapsed, 0.01))


## 같은 map_id 에 접속 중인 다른 실제 플레이어를 가져온다(서버가 15초 이내 + 자기 자신 제외로 거른다).
## 결과는 online_players_fetched(map_id, players) 시그널로 전달된다.
func fetch_online_players(map_id: String) -> void:
	if map_id == "" or not _presence_available or _presence_fetch_in_flight:
		return
	var body: Dictionary = {
		"p_map_id": map_id,
		"p_account": _presence_account_id,
	}
	_presence_fetch_calls += 1
	if rpc_mock.is_valid():
		var raw = rpc_mock.call(RPC_GET_ONLINE_PLAYERS, body.duplicate(true))
		call_deferred("_emit_online_players_fetched", map_id, _normalize_presence_rows(raw))
		return
	_presence_fetch_in_flight = true
	_presence_fetch_map_id = map_id
	var err: int = _send_rpc_on(_presence_fetch_http, RPC_GET_ONLINE_PLAYERS, body)
	if err != OK:
		_presence_fetch_in_flight = false
		_presence_fetch_map_id = ""


func _on_presence_fetch_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_presence_fetch_in_flight = false
	if result != HTTPRequest.RESULT_SUCCESS:
		return
	if _is_missing_presence_rpc(response_code, body):
		_presence_available = false
		return
	if response_code < 200 or response_code >= 300:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	# 요청 시점의 map_id 는 HTTPRequest bind 대신 저장해 둔 값을 쓴다.
	var map_id: String = _presence_fetch_map_id
	_presence_fetch_map_id = ""
	if map_id == "":
		return
	online_players_fetched.emit(map_id, _normalize_presence_rows(parsed))


func _emit_online_players_fetched(map_id: String, players: Array) -> void:
	online_players_fetched.emit(map_id, players)


## 로그아웃 · 앱 종료 시 내 presence 행을 지운다(비동기 fire-and-forget).
func remove_online_presence(account_id: String) -> void:
	if account_id.strip_edges() == "":
		return
	_presence_pending_body = {}
	_presence_pending_force = false
	if _presence_throttle_timer != null:
		_presence_throttle_timer.stop()
	var body: Dictionary = {"p_account": account_id}
	if rpc_mock.is_valid():
		rpc_mock.call(RPC_REMOVE_PRESENCE, body.duplicate(true))
		return
	if not _presence_available:
		return
	_send_rpc_on(_presence_remove_http, RPC_REMOVE_PRESENCE, body)


func _on_presence_remove_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and _is_missing_presence_rpc(response_code, body):
		_presence_available = false


func _is_missing_presence_rpc(response_code: int, body: PackedByteArray) -> bool:
	if response_code == 404:
		return true
	if response_code == 400:
		var text: String = body.get_string_from_utf8()
		return text.contains("PGRST202") or text.contains("Could not find the function")
	return false


## Supabase 가 돌려준 행(또는 mock 결과)을 클라/테스트 공용 평탄한 플레이어 사전 목록으로 정규화한다.
func _normalize_presence_rows(raw) -> Array:
	var rows = raw
	if typeof(rows) == TYPE_STRING:
		rows = JSON.parse_string(rows)
	if typeof(rows) == TYPE_DICTIONARY:
		var dict_rows: Dictionary = rows
		if typeof(dict_rows.get("players", null)) == TYPE_ARRAY:
			rows = dict_rows["players"]
		else:
			return []
	if typeof(rows) != TYPE_ARRAY:
		return []
	var out: Array = []
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = row
		var account_id: String = str(entry.get("account_id", entry.get("p_account", ""))).strip_edges()
		if account_id == "":
			continue
		var char_data = entry.get("char_data", {})
		if typeof(char_data) == TYPE_STRING:
			char_data = JSON.parse_string(char_data)
		if typeof(char_data) != TYPE_DICTIONARY:
			char_data = {}
		var cd: Dictionary = char_data
		var name: String = str(cd.get("name", entry.get("name", ""))).strip_edges()
		if name == "":
			continue
		out.append({
			"account_id": account_id,
			"name": name,
			"class": str(cd.get("class", entry.get("class", ""))),
			"gender": str(cd.get("gender", entry.get("gender", "male"))),
			"hair_style": str(cd.get("hair_style", entry.get("hair_style", ""))),
			"hair_color": str(cd.get("hair_color", entry.get("hair_color", ""))),
			"level": int(cd.get("level", entry.get("level", 1))),
			"pk_status": str(entry.get("pk_status", cd.get("pk_status", "normal"))),
			"x": float(entry.get("pos_x", entry.get("x", 0.0))),
			"y": float(entry.get("pos_y", entry.get("y", 0.0))),
			"map_id": str(entry.get("map_id", "")),
		})
	return out


## ---------------------------------------------------------------------------
## 재시도 (일시적인 네트워크 끊김 대비)
## ---------------------------------------------------------------------------
func _schedule_retry(payload: Dictionary) -> void:
	if _retry_timer == null or _retry_count >= RETRY_DELAYS.size():
		return
	var delay: float = float(RETRY_DELAYS[_retry_count])
	_retry_count += 1
	_retry_payload = payload.duplicate(true)
	_retry_timer.start(delay)


func _on_retry_timeout() -> void:
	if _active_kind != "" or _retry_payload.is_empty():
		return
	var payload: Dictionary = _retry_payload
	_retry_payload = {}
	_start_save(payload)


func _clear_retry() -> void:
	_retry_count = 0
	_retry_payload = {}
	if _retry_timer != null:
		_retry_timer.stop()


## ---------------------------------------------------------------------------
## 로컬 환경설정 · 백업 파일
## ---------------------------------------------------------------------------
func read_prefs() -> Dictionary:
	return _read_json(prefs_path)


func write_last_account(account_id: String) -> void:
	var prefs: Dictionary = read_prefs()
	prefs["last_account_id"] = account_id
	_write_json(prefs_path, prefs)


func last_account_id() -> String:
	return str(read_prefs().get("last_account_id", ""))


## 로그인 성공 시 자동 로그인 정보를 저장한다 — 평문 비밀번호는 절대 저장하지 않고
## SHA-256 해시(last_pass_hash)만 보관한다.
func write_auto_login(account_id: String, pass_hash: String) -> void:
	var prefs: Dictionary = read_prefs()
	prefs["last_account_id"] = account_id
	prefs["last_pass_hash"] = pass_hash
	prefs["auto_login"] = true
	_write_json(prefs_path, prefs)


## 자동 로그인 해제 — 명시적 로그아웃 또는 wrong_password 응답 시 호출한다.
## 마지막 아이디는 입력창 자동완성을 위해 남기고, 저장된 해시는 지운다.
func clear_auto_login() -> void:
	var prefs: Dictionary = read_prefs()
	prefs["auto_login"] = false
	prefs.erase("last_pass_hash")
	_write_json(prefs_path, prefs)


## 자동 로그인 가능 여부와 저장된 계정/해시.
func auto_login_info() -> Dictionary:
	var prefs: Dictionary = read_prefs()
	var account: String = str(prefs.get("last_account_id", ""))
	var hash_str: String = str(prefs.get("last_pass_hash", ""))
	var enabled: bool = bool(prefs.get("auto_login", false)) and not account.is_empty() and not hash_str.is_empty()
	return {"enabled": enabled, "account_id": account, "pass_hash": hash_str}


func should_auto_login() -> bool:
	return bool(auto_login_info().get("enabled", false))


func write_local_cache(account_id: String, pass_hash: String, save_data: Dictionary) -> void:
	_write_json(cache_path, {
		"account_id": account_id,
		"pass_hash": pass_hash,
		"save_data": save_data.duplicate(true),
		"saved_at": Time.get_unix_time_from_system(),
		"pending": true,
	})


func mark_cache_synced(account_id: String) -> void:
	var cache: Dictionary = read_local_cache()
	if str(cache.get("account_id", "")) != account_id:
		return
	cache["pending"] = false
	_write_json(cache_path, cache)


func read_local_cache() -> Dictionary:
	return _read_json(cache_path)


func local_cache_matches(account_id: String, pass_hash: String) -> bool:
	var cache: Dictionary = read_local_cache()
	if cache.is_empty():
		return false
	if str(cache.get("account_id", "")) != account_id:
		return false
	if str(cache.get("pass_hash", "")) != pass_hash:
		return false
	return typeof(cache.get("save_data")) == TYPE_DICTIONARY


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("KINGrpg local save file write failed: %s" % path)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
