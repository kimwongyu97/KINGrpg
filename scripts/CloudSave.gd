extends Node

## KINGrpg 클라우드 저장 도우미.
## - Supabase PostgREST RPC(kingrpg_login_or_register / kingrpg_save_data) 호출
## - 마지막 로그인 아이디(user://kingrpg_prefs.json)와 로컬 백업(user://kingrpg_local_cache.json) 관리
## - 비밀번호 원문은 저장하지 않고 SHA-256 해시만 메모리/로컬 백업에 보관한다.

signal login_finished(result: Dictionary)
signal save_finished(result: Dictionary)
signal status_changed(status: String)

const SUPABASE_URL := "https://stuhbsmzusivrbbqowzp.supabase.co"
const SUPABASE_PUBLISHABLE_KEY := "sb_publishable_cFkQ1-TEASOnQROXpdeQnw_4zsIhYS8"
const RPC_LOGIN := "kingrpg_login_or_register"
const RPC_SAVE := "kingrpg_save_data"
const PREF_PATH := "user://kingrpg_prefs.json"
const CACHE_PATH := "user://kingrpg_local_cache.json"
const RETRY_DELAYS := [5.0, 15.0, 30.0]

var rpc_mock: Callable = Callable()
var prefs_path: String = PREF_PATH
var cache_path: String = CACHE_PATH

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
	if _http == null:
		return ERR_UNCONFIGURED
	var headers := PackedStringArray([
		"apikey: " + SUPABASE_PUBLISHABLE_KEY,
		"Authorization: Bearer " + SUPABASE_PUBLISHABLE_KEY,
		"Content-Type: application/json",
	])
	var url: String = SUPABASE_URL + "/rest/v1/rpc/" + rpc_name
	return _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))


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
