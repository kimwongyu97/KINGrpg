extends Control

## KINGrpg 타이틀(로그인) 화면.
## - ☁️ 계정 로그인: 아이디 + 비밀번호로 Supabase 로그인/자동가입 후 클라우드 세이브를 불러온다
## - 게스트로 시작: 저장 안 됨 확인 모달 → 확인 시 캐릭터 슬롯(Main) 화면으로 이동
## - 마지막으로 로그인한 아이디는 user://kingrpg_prefs.json 에 기억해 자동 입력한다

const MAIN_SCENE := "res://scenes/Main.tscn"
const COLOR_STATUS_NORMAL := Color(0.72, 0.8, 0.96, 1.0)
const COLOR_STATUS_ERROR := Color(1.0, 0.56, 0.56, 1.0)
const COLOR_STATUS_OK := Color(0.58, 0.92, 0.7, 1.0)

@onready var _cloud_button: Button = %CloudLoginButton
@onready var _guest_button: Button = %GuestButton
@onready var _cloud_login: Control = %CloudLogin
@onready var _account_edit: LineEdit = %AccountIdEdit
@onready var _password_edit: LineEdit = %PasswordEdit
@onready var _login_status_label: Label = %LoginStatusLabel
@onready var _cloud_cancel_button: Button = %CloudCancelButton
@onready var _cloud_submit_button: Button = %CloudSubmitButton
@onready var _offline_backup_button: Button = %OfflineBackupButton
@onready var _guest_confirm: Control = %GuestConfirm
@onready var _guest_cancel_button: Button = %GuestCancelButton
@onready var _guest_ok_button: Button = %GuestConfirmButton
@onready var _auto_login: Control = %AutoLogin
@onready var _auto_login_status_label: Label = %AutoLoginStatusLabel
@onready var _auto_login_cancel_button: Button = %AutoLoginCancelButton

var _login_busy: bool = false
var _auto_login_account: String = ""


func _ready() -> void:
	_cloud_button.pressed.connect(_on_cloud_pressed)
	_guest_button.pressed.connect(_on_guest_pressed)
	_cloud_cancel_button.pressed.connect(_close_dialogs)
	_cloud_submit_button.pressed.connect(_on_cloud_submit_pressed)
	_offline_backup_button.pressed.connect(_on_offline_backup_pressed)
	_account_edit.text_submitted.connect(_on_cloud_text_submitted)
	_password_edit.text_submitted.connect(_on_cloud_text_submitted)
	_guest_cancel_button.pressed.connect(_close_dialogs)
	_guest_ok_button.pressed.connect(_on_guest_confirmed)
	_cloud_login.visible = false
	_guest_confirm.visible = false
	_auto_login.visible = false
	_offline_backup_button.visible = false
	_login_status_label.text = ""
	_cloud_submit_button.disabled = false
	_auto_login_cancel_button.pressed.connect(_on_auto_login_cancel_pressed)

	var remembered: String = GameSession.last_account_id()
	if not remembered.is_empty():
		_account_edit.text = remembered

	GameSession.cloud_login_finished.connect(_on_cloud_login_finished)

	# 저장된 자동 로그인 정보가 있으면 타이틀에서 바로 클라우드 로그인을 시작한다.
	var auto_info: Dictionary = GameSession.auto_login_info()
	if bool(auto_info.get("enabled", false)):
		_begin_auto_login(str(auto_info.get("account_id", "")))


func _begin_auto_login(account_id: String) -> void:
	_auto_login_account = account_id
	_guest_confirm.visible = false
	_cloud_login.visible = false
	_auto_login.visible = true
	_login_busy = true
	_login_status_label.text = ""
	if not account_id.is_empty():
		_account_edit.text = account_id
	_set_auto_login_status("자동 로그인 중... (%s)" % account_id, COLOR_STATUS_NORMAL)
	var started: Dictionary = GameSession.start_auto_login()
	if not bool(started.get("ok", false)):
		_login_busy = false
		_auto_login.visible = false
		_set_login_status(str(started.get("error", "자동 로그인 정보가 없습니다.")), COLOR_STATUS_NORMAL)
		print("KINGrpg: auto login skipped (%s)" % str(started.get("error", "")))
		return
	print("KINGrpg: auto login requested (%s)" % account_id)


func _set_auto_login_status(text: String, color: Color) -> void:
	_auto_login_status_label.text = text
	_auto_login_status_label.add_theme_color_override("font_color", color)


func _on_auto_login_cancel_pressed() -> void:
	if _login_busy:
		GameSession.cancel_cloud_login()
	_login_busy = false
	_auto_login.visible = false
	_cloud_login.visible = false
	_guest_confirm.visible = false
	_auto_login_account = ""
	_set_login_status("자동 로그인을 취소했습니다. 계정 로그인 또는 게스트를 선택하세요.", COLOR_STATUS_NORMAL)
	print("KINGrpg: auto login cancelled")


func _on_cloud_pressed() -> void:
	_guest_confirm.visible = false
	_auto_login.visible = false
	_cloud_login.visible = true
	_offline_backup_button.visible = false
	_login_busy = false
	_cloud_submit_button.disabled = false
	_password_edit.text = ""
	if _account_edit.text.strip_edges().is_empty():
		_set_login_status("아이디와 비밀번호를 입력해 주세요.", COLOR_STATUS_NORMAL)
		_account_edit.grab_focus.call_deferred()
	else:
		_set_login_status("최근 아이디가 자동 입력되었습니다. 비밀번호를 입력해 주세요.", COLOR_STATUS_NORMAL)
		_password_edit.grab_focus.call_deferred()
	print("KINGrpg: cloud login panel opened")


func _on_guest_pressed() -> void:
	if _cloud_login.visible and _login_busy:
		GameSession.cancel_cloud_login()
	_cloud_login.visible = false
	_auto_login.visible = false
	_guest_confirm.visible = true


func _close_dialogs() -> void:
	if (_cloud_login.visible or _auto_login.visible) and _login_busy:
		GameSession.cancel_cloud_login()
	_cloud_login.visible = false
	_auto_login.visible = false
	_login_busy = false
	_cloud_submit_button.disabled = false
	_guest_confirm.visible = false


func _on_cloud_text_submitted(_text: String) -> void:
	if _cloud_login.visible:
		_on_cloud_submit_pressed()


func _set_login_status(text: String, color: Color) -> void:
	_login_status_label.text = text
	_login_status_label.add_theme_color_override("font_color", color)


func _show_login_error(message: String) -> void:
	_login_busy = false
	_cloud_submit_button.disabled = false
	_offline_backup_button.visible = false
	_set_login_status(message, COLOR_STATUS_ERROR)


func _on_cloud_submit_pressed() -> void:
	if _login_busy:
		return
	var account_text: String = _account_edit.text
	var account_error: String = GameSession.account_error_message(account_text)
	if account_error != "":
		_show_login_error(account_error)
		_account_edit.grab_focus.call_deferred()
		return
	var password_text: String = _password_edit.text
	var password_error: String = GameSession.password_error_message(password_text)
	if password_error != "":
		_show_login_error(password_error)
		_password_edit.grab_focus.call_deferred()
		return

	_login_busy = true
	_cloud_submit_button.disabled = true
	_offline_backup_button.visible = false
	_set_login_status("연결 중...", COLOR_STATUS_NORMAL)
	var started: Dictionary = GameSession.start_cloud_login(account_text, password_text)
	if not bool(started.get("ok", false)):
		_show_login_error(str(started.get("error", "로그인에 실패했습니다.")))
		return
	print("KINGrpg: cloud login requested (%s)" % GameSession.normalize_account_id(account_text))


func _on_cloud_login_finished(result: Dictionary) -> void:
	if not _cloud_login.visible and not _auto_login.visible:
		return
	var was_auto: bool = _auto_login.visible and not _cloud_login.visible
	_login_busy = false
	_cloud_submit_button.disabled = false
	if bool(result.get("ok", false)):
		if was_auto:
			_set_auto_login_status("로그인 완료! 캐릭터 화면으로 이동합니다.", COLOR_STATUS_OK)
		else:
			_set_login_status("로그인 완료! 캐릭터 화면으로 이동합니다.", COLOR_STATUS_OK)
		_offline_backup_button.visible = false
		print("KINGrpg: cloud login success (%s, created=%s)" % [str(result.get("account_id", "")), str(result.get("created", false))])
		get_tree().call_deferred("change_scene_to_file", MAIN_SCENE)
		return
	var error_code: String = str(result.get("error_code", ""))
	var message: String = str(result.get("message", "로그인에 실패했습니다."))
	if was_auto:
		# 자동 로그인 실패 — 자동 로그인 창을 닫고 수동 로그인 패널로 넘겨 다시 시도하게 한다.
		_auto_login.visible = false
		_cloud_login.visible = true
		_offline_backup_button.visible = false
		_account_edit.text = _auto_login_account
		_password_edit.text = ""
		_auto_login_account = ""
		_set_login_status(message, COLOR_STATUS_ERROR)
		_password_edit.grab_focus.call_deferred()
	else:
		_show_login_error(message)
		if error_code == "network_error" and GameSession.has_offline_backup(_account_edit.text, _password_edit.text):
			_offline_backup_button.visible = true
	print("KINGrpg: cloud login failed (%s)" % error_code)


func _on_offline_backup_pressed() -> void:
	var started: Dictionary = GameSession.start_offline_login(_account_edit.text, _password_edit.text)
	if not bool(started.get("ok", false)):
		_show_login_error(str(started.get("error", "로컬 백업을 불러올 수 없습니다.")))
		return
	_set_login_status("로컬 백업으로 시작합니다.", COLOR_STATUS_OK)
	print("KINGrpg: offline backup session started (%s)" % str(started.get("account_id", "")))
	get_tree().call_deferred("change_scene_to_file", MAIN_SCENE)


func _on_guest_confirmed() -> void:
	GameSession.reset_session(GameSession.MODE_GUEST)
	print("KINGrpg: guest mode selected (no save)")
	get_tree().change_scene_to_file(MAIN_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (_cloud_login.visible or _guest_confirm.visible or _auto_login.visible):
		_close_dialogs()
		get_viewport().set_input_as_handled()
