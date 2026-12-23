extends Node

## KINGrpg 클라우드 저장 도우미.
## - Supabase PostgREST RPC(kingrpg_login_or_register / kingrpg_save_data) 호출
## - 온라인 접속자(presence) 동기화 — kingrpg_upsert_presence / kingrpg_get_online_players / kingrpg_remove_presence
##   (SQL 미설치 시 404 를 조용히 무시하고 아무 것도 표시하지 않는다 — 가짜 봇 없음)
## - Supabase Realtime WebSocket(Phoenix Channel v1) — 0.1초 이동 · 채팅 · PK · presence 상태/차이 실시간 동기화
##   (소켓이 끊기면 백오프 재연결 + 기존 HTTP 폴링으로 폴백)
## - 마지막 로그인 아이디(user://kingrpg_prefs.json)와 로컬 백업(user://kingrpg_local_cache.json) 관리
## - 비밀번호 원문은 저장하지 않고 SHA-256 해시만 메모리/로컬 백업에 보관한다.

signal login_finished(result: Dictionary)
signal save_finished(result: Dictionary)
signal status_changed(status: String)
## 같은 map_id 에 접속 중인 다른 실제 플레이어 목록을 받았다.
signal online_players_fetched(map_id: String, players: Array)
## 실시간(Realtime WebSocket) 채팅 브로드캐스트를 받았다.
signal realtime_chat_received(account_id: String, nickname: String, text: String)
## 실시간(Realtime WebSocket) PK 피해 브로드캐스트를 받았다.
signal realtime_pk_hit_received(attacker_id: String, target_id: String, damage: int, killed: bool)
## 실시간 채널 연결 상태가 바뀌었다(true = 채널 joined, false = 끊김/폴백 전환).
signal realtime_connection_changed(connected: bool)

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

## --- Supabase Realtime WebSocket (Phoenix Channel v1 JSON 프로토콜) ---
## 토픽은 맵마다 하나: "realtime:kingrpg:<map_id>" (예: realtime:kingrpg:town · realtime:kingrpg:hunt_1)
const REALTIME_WS_PATH := "/realtime/v1/websocket"
const REALTIME_VSN := "1.0.0"
const REALTIME_TOPIC_PREFIX := "realtime:kingrpg:"
## 25초 하트비트 — Phoenix 채널 연결 유지.
const REALTIME_HEARTBEAT_SECONDS := 25.0
## 이동 브로드캐스트 최소 간격(초) — 0.1초(100ms) 실시간 이동 동기화.
const REALTIME_MOVE_INTERVAL_SECONDS := 0.1
## WebSocket 이 끊겼을 때 백오프 재연결 지연(초) — 그동안 HTTP 폴링으로 폴백한다.
const REALTIME_RECONNECT_DELAYS := [1.0, 2.0, 4.0, 8.0, 15.0]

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

# --- Supabase Realtime WebSocket 상태 ---
## false 로 두면 실제 소켓을 열지 않는다(테스트). rpc_mock 이 있으면 자동으로 목(mock) 전송을 쓴다.
var realtime_enabled: bool = true
## 테스트에서 짧게 바꿔 쓰기 위한 재연결 백오프(초) 목록.
var realtime_reconnect_delays: Array = REALTIME_RECONNECT_DELAYS
## 목 전송(rpc_mock 사용 중)에서 나가는 프레임을 기록한다 — 테스트 검증용.
var realtime_outbox: Array = []
## true 면 들어오고 나가는 실시간 프레임을 로그로 찍는다(디버그용).
var realtime_debug: bool = false
var _rt_socket: WebSocketPeer = null
var _rt_open: bool = false
var _rt_joined: bool = false
var _rt_join_ref: String = ""
var _rt_ref_counter: int = 0
var _rt_map_id: String = ""
var _rt_account_id: String = ""
var _rt_self_state: Dictionary = {}
var _rt_tracked_state: Dictionary = {}
var _rt_tracked_signature: String = ""
var _rt_players: Dictionary = {}
## account_id -> 현재 presence meta 의 phx_ref (같은 계정의 옛 연결이 나갈 때 최신 연결을 지우지 않기 위해).
var _rt_player_refs: Dictionary = {}
var _rt_heartbeat_elapsed: float = 0.0
var _rt_reconnect_timer: float = -1.0
var _rt_reconnect_attempt: int = 0
var _rt_pending_move: Dictionary = {}
var _rt_last_move_sent_ms: int = -9
var _rt_closing: Array = []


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


func _process(delta: float) -> void:
	_realtime_process(delta)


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
			"equip_visual": cd.get("equip_visual", {}) if typeof(cd.get("equip_visual", null)) == TYPE_DICTIONARY else {},
		})
	return out



## ---------------------------------------------------------------------------
## Supabase Realtime WebSocket (Phoenix Channel v1 JSON) — 0.1초 실시간 동기화
## ---------------------------------------------------------------------------
## - wss://<project>.supabase.co/realtime/v1/websocket?apikey=<KEY>&vsn=1.0.0
## - 맵마다 토픽 realtime:kingrpg:<map_id> 에 phx_join → phx_reply(ok) → presence track
## - 이동은 broadcast "move"(0.1초 스로틀 · 정지/맵 입장 즉시), 채팅 "chat", PK "pk_hit", 퇴장 "leave"
## - presence_state / presence_diff(joins·leaves) / broadcast(move·chat·pk_hit·leave) 수신
## - 소켓이 끊기면 백오프 재연결 + 그동안은 기존 HTTP 폴링(폴백)이 이어진다.
##   (rpc_mock 이 있으면 실제 소켓 대신 realtime_outbox 에 프레임을 기록하는 목 전송을 쓴다.)

static func realtime_websocket_url(base_url: String = SUPABASE_URL, api_key: String = SUPABASE_PUBLISHABLE_KEY) -> String:
	var base: String = base_url.strip_edges()
	while base.ends_with("/"):
		base = base.substr(0, base.length() - 1)
	if base.begins_with("https://"):
		base = "wss://" + base.substr(8)
	elif base.begins_with("http://"):
		base = "ws://" + base.substr(7)
	return base + REALTIME_WS_PATH + "?apikey=" + api_key.uri_encode() + "&vsn=" + REALTIME_VSN


static func realtime_topic(map_id: String) -> String:
	return REALTIME_TOPIC_PREFIX + map_id


static func build_realtime_join_frame(map_id: String, account_id: String, ref: String = "1") -> Dictionary:
	return {
		"topic": realtime_topic(map_id),
		"event": "phx_join",
		"payload": {
			"config": {
				"broadcast": {"self": false, "ack": false},
				"presence": {"key": account_id},
			},
		},
		"ref": ref,
	}


static func build_realtime_heartbeat_frame(ref: String) -> Dictionary:
	return {"topic": "phoenix", "event": "heartbeat", "payload": {}, "ref": ref}


static func build_realtime_presence_track_frame(map_id: String, state: Dictionary, ref: String) -> Dictionary:
	return {
		"topic": realtime_topic(map_id),
		"event": "presence",
		"payload": {"type": "presence", "event": "track", "payload": state.duplicate(true)},
		"ref": ref,
	}


static func build_realtime_broadcast_frame(map_id: String, event_name: String, payload: Dictionary, ref: String) -> Dictionary:
	return {
		"topic": realtime_topic(map_id),
		"event": "broadcast",
		"payload": {"type": "broadcast", "event": event_name, "payload": payload.duplicate(true)},
		"ref": ref,
	}


static func build_realtime_leave_frame(map_id: String, ref: String) -> Dictionary:
	return {"topic": realtime_topic(map_id), "event": "phx_leave", "payload": {}, "ref": ref}


static func build_realtime_self_state(account_id: String, char_data: Dictionary, map_id: String, pos: Vector2, pk_status: String) -> Dictionary:
	return {
		"account_id": account_id,
		"map_id": map_id,
		"pos_x": pos.x,
		"pos_y": pos.y,
		"char_data": char_data.duplicate(true),
		"pk_status": pk_status,
	}


## Phoenix presence 상태 맵({key: {metas: [...]}})을 평탄한 행 목록으로 펼친다.
static func presence_map_to_rows(state_map) -> Array:
	var rows: Array = []
	if typeof(state_map) != TYPE_DICTIONARY:
		return rows
	var state_dict: Dictionary = state_map
	for key in state_dict.keys():
		var entry = state_dict[key]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var metas = entry.get("metas", [])
		if typeof(metas) != TYPE_ARRAY:
			metas = []
		if (metas as Array).is_empty():
			# 목/테스트에서 metas 없이 평탄한 상태를 바로 넣는 경우도 허용한다.
			if entry.has("account_id") or entry.has("pos_x") or entry.has("x"):
				metas = [entry]
			else:
				continue
		for meta in metas:
			if typeof(meta) != TYPE_DICTIONARY:
				continue
			var row: Dictionary = (meta as Dictionary).duplicate(true)
			if str(row.get("account_id", "")).strip_edges() == "":
				row["account_id"] = str(key)
			rows.append(row)
	return rows


## 실시간 채널이 joined 상태인가 — true 면 HTTP 폴링 없이 0.1초 브로드캐스트로 동기화한다.
func is_realtime_connected() -> bool:
	return _rt_joined and (_rt_open or _realtime_uses_mock_transport())


func is_realtime_joined() -> bool:
	return _rt_joined


func realtime_map_id() -> String:
	return _rt_map_id


func realtime_join_ref() -> String:
	return _rt_join_ref


func realtime_players() -> Array:
	var players: Array = []
	for aid in _rt_players.keys():
		players.append((_rt_players[aid] as Dictionary).duplicate(true))
	return players


func _realtime_uses_mock_transport() -> bool:
	return rpc_mock.is_valid()


## 채널 입장(또는 같은 소켓에서 맵 전환) — map_id 가 바뀌면 옛 토픽 "leave" 브로드캐스트 + phx_leave 후 새 토픽 phx_join.
func realtime_join(account_id: String, char_data: Dictionary, map_id: String, pos: Vector2, pk_status: String) -> void:
	account_id = account_id.strip_edges()
	map_id = map_id.strip_edges()
	if account_id == "" or map_id == "":
		return
	_rt_account_id = account_id
	var state: Dictionary = build_realtime_self_state(account_id, char_data, map_id, pos, pk_status)
	_rt_self_state = state
	if map_id == _rt_map_id:
		# 같은 채널 — 외형/PK 상태가 바뀌었으면 즉시 다시 track + 이동 브로드캐스트.
		if _rt_joined:
			_rt_tracked_signature = ""
			_track_realtime_self(false)
			_send_realtime_move(state)
		return
	var old_map: String = _rt_map_id
	if old_map != "" and is_realtime_connected():
		_send_realtime_leave_broadcast(old_map)
		_send_realtime_frame(build_realtime_leave_frame(old_map, _next_realtime_ref()))
	_rt_map_id = map_id
	_rt_joined = false
	_rt_join_ref = ""
	_rt_players = {}
	_rt_player_refs = {}
	_rt_pending_move = {}
	_rt_tracked_state = {}
	_rt_tracked_signature = ""
	_rt_last_move_sent_ms = -9
	_rt_reconnect_attempt = 0
	_rt_reconnect_timer = -1.0
	if not realtime_enabled:
		return
	if _realtime_uses_mock_transport():
		_send_realtime_join()
		return
	if _rt_socket == null:
		_open_realtime_socket()
	elif _rt_open:
		_rt_heartbeat_elapsed = 0.0
		_send_realtime_join()
	# 소켓이 아직 CONNECTING 이면 STATE_OPEN 이 되는 시점에 _send_realtime_join 이 나간다.


## 맵 전환 — 옛 토픽 phx_leave 후 새 토픽 phx_join (소켓 유지).
func realtime_switch_map(account_id: String, char_data: Dictionary, new_map_id: String, pos: Vector2, pk_status: String) -> void:
	realtime_join(account_id, char_data, new_map_id, pos, pk_status)


## 맵 전환 시 소켓은 유지한 채 현재 채널만 떠난다(다음 씬이 같은 소켓으로 새 토픽에 바로 join).
## presence_diff leaves 는 서버 동기화로 몇 초 늦게 올 수 있어, 같은 맵의 접속자에게 "leave" 브로드캐스트로 즉시 알린다.
func realtime_leave_channel() -> void:
	if _rt_map_id != "" and is_realtime_connected():
		_send_realtime_leave_broadcast(_rt_map_id)
		_send_realtime_frame(build_realtime_leave_frame(_rt_map_id, _next_realtime_ref()))
	var was_connected: bool = is_realtime_connected()
	_rt_map_id = ""
	_rt_joined = false
	_rt_join_ref = ""
	_rt_players = {}
	_rt_player_refs = {}
	_rt_pending_move = {}
	_rt_tracked_state = {}
	_rt_tracked_signature = ""
	if not _rt_open:
		_rt_reconnect_timer = -1.0
	if was_connected:
		realtime_connection_changed.emit(false)


## 로그아웃 · 앱 종료 · 타이틀 복귀 — "leave" 브로드캐스트 + phx_leave 전송 후 소켓을 닫는다.
func realtime_leave() -> void:
	if _rt_map_id != "" and is_realtime_connected():
		_send_realtime_leave_broadcast(_rt_map_id)
		_send_realtime_frame(build_realtime_leave_frame(_rt_map_id, _next_realtime_ref()))
	var was_connected: bool = is_realtime_connected()
	_rt_map_id = ""
	_rt_joined = false
	_rt_join_ref = ""
	_rt_players = {}
	_rt_player_refs = {}
	_rt_pending_move = {}
	_rt_tracked_state = {}
	_rt_tracked_signature = ""
	_rt_reconnect_timer = -1.0
	_rt_reconnect_attempt = 0
	if _rt_socket != null:
		_rt_socket.close()
		_rt_closing.append({"socket": _rt_socket, "ttl": 1.0})
		_rt_socket = null
	_rt_open = false
	if was_connected:
		realtime_connection_changed.emit(false)


func _send_realtime_leave_broadcast(map_id: String) -> void:
	if _rt_account_id == "" or map_id == "":
		return
	var payload: Dictionary = {"account_id": _rt_account_id, "map_id": map_id}
	_send_realtime_frame(build_realtime_broadcast_frame(map_id, "leave", payload, _next_realtime_ref()))


## 이동 브로드캐스트 — 0.1초 스로틀(가장 최근 위치만 전송), force=true(정지 · 맵 입장)는 즉시.
func realtime_broadcast_move(account_id: String, char_data: Dictionary, map_id: String, pos: Vector2, pk_status: String, force: bool = false) -> bool:
	if not is_realtime_connected():
		return false
	if map_id != _rt_map_id:
		return false
	var state: Dictionary = build_realtime_self_state(account_id, char_data, map_id, pos, pk_status)
	_rt_self_state = state
	_rt_pending_move = state
	if force:
		_rt_pending_move = {}
		_send_realtime_move(state)
	else:
		_flush_realtime_pending_move()
	return true


## 채팅 브로드캐스트 — 같은 맵의 실제 접속자가 말풍선 · 채팅 로그를 즉시 본다.
func realtime_broadcast_chat(account_id: String, nickname: String, text: String) -> bool:
	var message: String = text.strip_edges()
	if not is_realtime_connected() or account_id == "" or message == "":
		return false
	var payload: Dictionary = {"account_id": account_id, "nickname": nickname, "text": message}
	return _send_realtime_frame(build_realtime_broadcast_frame(_rt_map_id, "chat", payload, _next_realtime_ref()))


## PK 피해 브로드캐스트 — 사냥터에서 실제 접속자 라이벌을 때리면 상대에게 피해를 알린다.
func realtime_broadcast_pk_hit(attacker_id: String, target_id: String, damage: int, killed: bool) -> bool:
	if not is_realtime_connected() or attacker_id == "" or target_id == "":
		return false
	var payload: Dictionary = {
		"attacker_id": attacker_id,
		"target_id": target_id,
		"damage": maxi(0, damage),
		"killed": killed,
	}
	return _send_realtime_frame(build_realtime_broadcast_frame(_rt_map_id, "pk_hit", payload, _next_realtime_ref()))


## 들어온 프레임 텍스트 처리(소켓 poll · 테스트 공용). 처리했으면 true.
func handle_realtime_message_text(text: String) -> bool:
	if realtime_debug:
		print("KINGrpg realtime << ", text.left(400))
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_handle_realtime_frame(parsed)
	return true


func _next_realtime_ref() -> String:
	_rt_ref_counter += 1
	return str(_rt_ref_counter)


func _open_realtime_socket() -> void:
	if not realtime_enabled or _rt_map_id == "" or _realtime_uses_mock_transport():
		return
	var socket := WebSocketPeer.new()
	var err: int = socket.connect_to_url(realtime_websocket_url())
	if err != OK:
		_schedule_realtime_reconnect()
		return
	_rt_socket = socket
	_rt_open = false
	_rt_joined = false
	_rt_heartbeat_elapsed = 0.0
	_rt_join_ref = ""


func _send_realtime_join() -> void:
	if _rt_map_id == "" or _rt_account_id == "":
		return
	if not _realtime_uses_mock_transport() and (_rt_socket == null or not _rt_open):
		return
	_rt_join_ref = _next_realtime_ref()
	_send_realtime_frame(build_realtime_join_frame(_rt_map_id, _rt_account_id, _rt_join_ref))


func _send_realtime_frame(frame: Dictionary) -> bool:
	if realtime_debug:
		print("KINGrpg realtime >> ", JSON.stringify(frame).left(400))
	if _realtime_uses_mock_transport():
		realtime_outbox.append(frame.duplicate(true))
		return true
	if _rt_socket == null or _rt_socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	return _rt_socket.send_text(JSON.stringify(frame)) == OK


func _realtime_process(delta: float) -> void:
	_poll_realtime_closing(delta)
	_flush_realtime_pending_move()
	if _rt_socket == null:
		if _rt_reconnect_timer >= 0.0 and realtime_enabled and not _realtime_uses_mock_transport():
			_rt_reconnect_timer -= delta
			if _rt_reconnect_timer <= 0.0:
				_rt_reconnect_timer = -1.0
				if _rt_map_id != "":
					_open_realtime_socket()
		return
	_rt_socket.poll()
	var state: int = _rt_socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		return
	if state == WebSocketPeer.STATE_OPEN:
		if not _rt_open:
			_rt_open = true
			_rt_heartbeat_elapsed = 0.0
			if _rt_map_id != "" and not _rt_joined and _rt_join_ref == "":
				_send_realtime_join()
		_rt_heartbeat_elapsed += delta
		if _rt_heartbeat_elapsed >= REALTIME_HEARTBEAT_SECONDS:
			_rt_heartbeat_elapsed = 0.0
			_send_realtime_frame(build_realtime_heartbeat_frame(_next_realtime_ref()))
		while _rt_socket != null and _rt_socket.get_available_packet_count() > 0:
			var packet: String = _rt_socket.get_packet().get_string_from_utf8()
			handle_realtime_message_text(packet)
		return
	# STATE_CLOSING / STATE_CLOSED — 끊김 → 폴백 전환 + 백오프 재연결
	if state == WebSocketPeer.STATE_CLOSED:
		_rt_socket = null
		_rt_open = false
		var was_joined: bool = _rt_joined
		_rt_joined = false
		_rt_join_ref = ""
		_rt_players = {}
		_rt_player_refs = {}
		_rt_pending_move = {}
		if was_joined:
			realtime_connection_changed.emit(false)
		if _rt_map_id != "" and realtime_enabled:
			_schedule_realtime_reconnect()


func _poll_realtime_closing(delta: float) -> void:
	if _rt_closing.is_empty():
		return
	for i in range(_rt_closing.size() - 1, -1, -1):
		var entry: Dictionary = _rt_closing[i]
		var socket = entry.get("socket", null)
		entry["ttl"] = float(entry.get("ttl", 0.0)) - delta
		var done: bool = bool(entry["ttl"] <= 0.0)
		if socket != null and typeof(socket) == TYPE_OBJECT and is_instance_valid(socket):
			var ws: WebSocketPeer = socket
			ws.poll()
			if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
				done = true
			elif done:
				ws.close()
		else:
			done = true
		if done:
			_rt_closing.remove_at(i)


func _schedule_realtime_reconnect() -> void:
	if _rt_map_id == "" or not realtime_enabled or _realtime_uses_mock_transport():
		return
	var delays: Array = realtime_reconnect_delays if not realtime_reconnect_delays.is_empty() else REALTIME_RECONNECT_DELAYS
	var delay: float = float(delays[clampi(_rt_reconnect_attempt, 0, delays.size() - 1)])
	_rt_reconnect_attempt += 1
	_rt_reconnect_timer = delay


func _close_realtime_socket_for_retry() -> void:
	if _rt_socket != null:
		_rt_socket.close()
		_rt_closing.append({"socket": _rt_socket, "ttl": 1.0})
		_rt_socket = null
	_rt_open = false
	var was_joined: bool = _rt_joined
	_rt_joined = false
	_rt_join_ref = ""
	_rt_players = {}
	_rt_player_refs = {}
	if was_joined:
		realtime_connection_changed.emit(false)
	_schedule_realtime_reconnect()


func _handle_realtime_frame(frame: Dictionary) -> void:
	var topic: String = str(frame.get("topic", ""))
	var event_name: String = str(frame.get("event", ""))
	var payload = frame.get("payload", {})
	var payload_dict: Dictionary = payload if typeof(payload) == TYPE_DICTIONARY else {}
	match event_name:
		"presence_state":
			if _realtime_topic_matches(topic):
				_handle_realtime_presence_state(payload_dict)
		"presence_diff":
			if _realtime_topic_matches(topic):
				_handle_realtime_presence_diff(payload_dict)
		"broadcast":
			if _realtime_topic_matches(topic):
				_handle_realtime_broadcast(payload_dict)
		"phx_reply":
			_handle_realtime_phx_reply(topic, str(frame.get("ref", "")), payload_dict)
		"phx_close", "phx_error":
			if _realtime_topic_matches(topic) and _rt_joined:
				_handle_realtime_disconnect()
		"phx_join", "phx_leave", "presence":
			pass


func _realtime_topic_matches(topic: String) -> bool:
	return _rt_map_id != "" and topic == realtime_topic(_rt_map_id)


func _handle_realtime_phx_reply(topic: String, ref: String, payload: Dictionary) -> void:
	if ref == "" or ref != _rt_join_ref:
		return
	if not _realtime_topic_matches(topic):
		return
	_rt_join_ref = ""
	if str(payload.get("status", "")) != "ok":
		_close_realtime_socket_for_retry()
		return
	_rt_joined = true
	_rt_reconnect_attempt = 0
	_rt_reconnect_timer = -1.0
	_rt_heartbeat_elapsed = 0.0
	_rt_players = {}
	_rt_player_refs = {}
	_rt_tracked_state = {}
	_rt_tracked_signature = ""
	_rt_last_move_sent_ms = -9
	_rt_pending_move = {}
	realtime_connection_changed.emit(true)
	_track_realtime_self(true)
	_send_realtime_move(_rt_self_state)


func _handle_realtime_disconnect() -> void:
	_close_realtime_socket_for_retry()


func _track_realtime_self(force: bool = false) -> void:
	if not _rt_joined or _rt_self_state.is_empty() or _rt_map_id == "":
		return
	var signature: String = _realtime_state_signature(_rt_self_state)
	if not force and signature == _rt_tracked_signature:
		return
	_rt_tracked_signature = signature
	_rt_tracked_state = _rt_self_state.duplicate(true)
	_send_realtime_frame(build_realtime_presence_track_frame(_rt_map_id, _rt_self_state, _next_realtime_ref()))


static func _realtime_state_signature(state: Dictionary) -> String:
	return JSON.stringify({
		"char_data": state.get("char_data", {}),
		"pk_status": str(state.get("pk_status", "")),
	})


func _send_realtime_move(state: Dictionary) -> void:
	if state.is_empty() or _rt_map_id == "":
		return
	_rt_last_move_sent_ms = Time.get_ticks_msec()
	_send_realtime_frame(build_realtime_broadcast_frame(_rt_map_id, "move", state, _next_realtime_ref()))
	# PK 상태 · 외형이 바뀌었으면 presence track 도 갱신한다(새로 들어온 사람에게도 최신 상태).
	if _rt_joined:
		_track_realtime_self(false)


func _flush_realtime_pending_move() -> void:
	if _rt_pending_move.is_empty() or not is_realtime_connected():
		return
	var interval_ms: int = int(round(REALTIME_MOVE_INTERVAL_SECONDS * 1000.0))
	var elapsed_ms: int = Time.get_ticks_msec() - _rt_last_move_sent_ms
	if _rt_last_move_sent_ms < 0 or elapsed_ms >= interval_ms:
		var state: Dictionary = _rt_pending_move
		_rt_pending_move = {}
		_send_realtime_move(state)


func _handle_realtime_presence_state(payload: Dictionary) -> void:
	# Supabase 의 presence_state 는 track 직후에 오면서 다른 접속자 diff 보다 늦거나 일부만 담길 수 있어
	# 기존 목록을 지우지 않고 병합한다 (새 채널 join 때는 _rt_players 를 이미 비운 상태).
	var rows: Array = presence_map_to_rows(payload)
	for row in rows:
		_merge_realtime_player_row(row)
	_emit_realtime_players()


func _handle_realtime_presence_diff(payload: Dictionary) -> void:
	var joins = payload.get("joins", {})
	var rows: Array = presence_map_to_rows(joins)
	for row in rows:
		_merge_realtime_player_row(row)
	var leaves = payload.get("leaves", {})
	if typeof(leaves) == TYPE_DICTIONARY:
		var leaves_dict: Dictionary = leaves
		for key in leaves_dict.keys():
			var aid: String = str(key).strip_edges()
			if aid == "" or aid == _rt_account_id:
				continue
			_remove_realtime_player_if_ref_matches(aid, leaves_dict[key])
	_emit_realtime_players()


## presence_diff leaves — 같은 계정의 옛 연결(다른 phx_ref)만 나갔으면 최신 접속은 유지한다.
func _remove_realtime_player_if_ref_matches(account_id: String, leave_entry) -> void:
	if not _rt_players.has(account_id):
		_rt_player_refs.erase(account_id)
		return
	var known_ref: String = str(_rt_player_refs.get(account_id, ""))
	if known_ref != "" and typeof(leave_entry) == TYPE_DICTIONARY:
		var metas = (leave_entry as Dictionary).get("metas", [])
		if typeof(metas) == TYPE_ARRAY and not (metas as Array).is_empty():
			var left_refs: Array = []
			for meta in metas:
				if typeof(meta) == TYPE_DICTIONARY:
					left_refs.append(str((meta as Dictionary).get("phx_ref", "")))
			if not left_refs.has(known_ref):
				return
	_rt_players.erase(account_id)
	_rt_player_refs.erase(account_id)


func _merge_realtime_player_row(row: Dictionary) -> bool:
	var normalized: Array = _normalize_presence_rows([row])
	if normalized.is_empty():
		return false
	var player: Dictionary = normalized[0]
	var aid: String = str(player.get("account_id", "")).strip_edges()
	if aid == "" or aid == _rt_account_id:
		return false
	var row_map: String = str(row.get("map_id", "")).strip_edges()
	player["map_id"] = row_map if row_map != "" else _rt_map_id
	_rt_players[aid] = player
	var phx_ref: String = str(row.get("phx_ref", "")).strip_edges()
	if phx_ref != "":
		_rt_player_refs[aid] = phx_ref
	return true


func _emit_realtime_players() -> void:
	if _rt_map_id == "":
		return
	online_players_fetched.emit(_rt_map_id, realtime_players())


func _handle_realtime_broadcast(payload: Dictionary) -> void:
	var event_name: String = str(payload.get("event", ""))
	var body = payload.get("payload", {})
	var body_dict: Dictionary = body if typeof(body) == TYPE_DICTIONARY else {}
	match event_name:
		"move":
			_apply_realtime_move(body_dict)
		"leave":
			var leaving_id: String = str(body_dict.get("account_id", "")).strip_edges()
			if leaving_id == "" or leaving_id == _rt_account_id:
				return
			if _rt_players.has(leaving_id) or _rt_player_refs.has(leaving_id):
				_rt_players.erase(leaving_id)
				_rt_player_refs.erase(leaving_id)
				_emit_realtime_players()
		"chat":
			var aid: String = str(body_dict.get("account_id", "")).strip_edges()
			if aid == "" or aid == _rt_account_id:
				return
			var nickname: String = str(body_dict.get("nickname", body_dict.get("name", ""))).strip_edges()
			var message: String = str(body_dict.get("text", "")).strip_edges()
			if message == "":
				return
			realtime_chat_received.emit(aid, nickname, message)
		"pk_hit":
			var attacker_id: String = str(body_dict.get("attacker_id", "")).strip_edges()
			var target_id: String = str(body_dict.get("target_id", "")).strip_edges()
			if attacker_id == "" or target_id == "" or attacker_id == _rt_account_id:
				return
			var damage: int = maxi(0, int(body_dict.get("damage", 0)))
			var killed: bool = bool(body_dict.get("killed", false))
			realtime_pk_hit_received.emit(attacker_id, target_id, damage, killed)


func _apply_realtime_move(payload: Dictionary) -> void:
	var aid: String = str(payload.get("account_id", "")).strip_edges()
	if aid == "" or aid == _rt_account_id:
		return
	var map_id: String = str(payload.get("map_id", _rt_map_id)).strip_edges()
	if map_id != "" and _rt_map_id != "" and map_id != _rt_map_id:
		return
	var existing: Dictionary = _rt_players.get(aid, {})
	var updated: Dictionary = existing.duplicate(true)
	var cd = payload.get("char_data", null)
	if typeof(cd) == TYPE_STRING:
		cd = JSON.parse_string(cd)
	if typeof(cd) == TYPE_DICTIONARY:
		var cd_dict: Dictionary = cd
		if cd_dict.has("name"):
			updated["name"] = str(cd_dict["name"]).strip_edges()
		if cd_dict.has("class"):
			updated["class"] = str(cd_dict["class"])
		if cd_dict.has("gender"):
			updated["gender"] = str(cd_dict["gender"])
		if cd_dict.has("hair_style"):
			updated["hair_style"] = str(cd_dict["hair_style"])
		if cd_dict.has("hair_color"):
			updated["hair_color"] = str(cd_dict["hair_color"])
		if cd_dict.has("level"):
			updated["level"] = maxi(1, int(cd_dict["level"]))
		if typeof(cd_dict.get("equip_visual", null)) == TYPE_DICTIONARY:
			updated["equip_visual"] = (cd_dict["equip_visual"] as Dictionary).duplicate(true)
	if payload.has("pk_status"):
		updated["pk_status"] = str(payload["pk_status"])
	updated["x"] = float(payload.get("pos_x", payload.get("x", updated.get("x", 0.0))))
	updated["y"] = float(payload.get("pos_y", payload.get("y", updated.get("y", 0.0))))
	updated["map_id"] = _rt_map_id
	updated["account_id"] = aid
	if str(updated.get("name", "")).strip_edges() == "":
		return
	_rt_players[aid] = updated
	_emit_realtime_players()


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
