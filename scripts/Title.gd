extends Control

## KINGrpg 타이틀(로그인) 화면.
## - 구글로 로그인: 연동 준비 중 안내 모달
## - 게스트로 시작: 저장 안 됨 확인 모달 → 확인 시 캐릭터 슬롯(Main) 화면으로 이동

const MAIN_SCENE := "res://scenes/Main.tscn"

@onready var _google_button: Button = %GoogleLoginButton
@onready var _guest_button: Button = %GuestButton
@onready var _google_notice: Control = %GoogleNotice
@onready var _google_close_button: Button = %GoogleNoticeCloseButton
@onready var _guest_confirm: Control = %GuestConfirm
@onready var _guest_cancel_button: Button = %GuestCancelButton
@onready var _guest_ok_button: Button = %GuestConfirmButton


func _ready() -> void:
	_google_button.pressed.connect(_on_google_pressed)
	_guest_button.pressed.connect(_on_guest_pressed)
	_google_close_button.pressed.connect(_close_dialogs)
	_guest_cancel_button.pressed.connect(_close_dialogs)
	_guest_ok_button.pressed.connect(_on_guest_confirmed)
	_google_notice.visible = false
	_guest_confirm.visible = false


func _on_google_pressed() -> void:
	_guest_confirm.visible = false
	_google_notice.visible = true
	print("KINGrpg: google login requested (not linked yet)")


func _on_guest_pressed() -> void:
	_google_notice.visible = false
	_guest_confirm.visible = true


func _close_dialogs() -> void:
	_google_notice.visible = false
	_guest_confirm.visible = false


func _on_guest_confirmed() -> void:
	GameSession.reset_session(GameSession.MODE_GUEST)
	print("KINGrpg: guest mode selected (no save)")
	get_tree().change_scene_to_file(MAIN_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (_google_notice.visible or _guest_confirm.visible):
		_close_dialogs()
		get_viewport().set_input_as_handled()
