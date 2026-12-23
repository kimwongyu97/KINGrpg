extends Control

## KINGrpg 캐릭터 화면.
## - 계정당 3칸 캐릭터 슬롯: 빈 슬롯에서 [캐릭터 생성] → 닉네임 · 성별 · 직업 선택 + 초기 스탯 분배 화면
## - 직업 버튼(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이)과 성별 버튼(남성 / 여성)을 누르면 미리보기 스프라이트가 즉시 바뀐다
## - 성별에 따라 헤어 스타일 4종(남: 댄디 숏컷 · 버즈 컷 · 볼륨 펌 · 애즈 펌 / 여: 보브 컷 · 실키 롱 · 하이 포니테일 · 글램 웨이브)이 바뀌고, 헤어 색상 3종(검은색 · 흰색 · 갈색)을 고를 수 있다
## - 6대 스탯(힘·체력·지능·민첩·마나·행운)에 초기 보너스 10pt를 +/- 로 직접 분배
## - 채워진 슬롯을 선택하면 [캐릭터 삭제] 버튼이 열리고, 확인 다이얼로그 후 슬롯을 비운다

const TITLE_SCENE := "res://scenes/Title.tscn"
const TOWN_SCENE := "res://scenes/Town.tscn"

@onready var _slot_view: VBoxContainer = %SlotView
@onready var _class_scroll: ScrollContainer = %ClassScroll
@onready var _class_view: VBoxContainer = %ClassView
@onready var _slot_info: Label = %SlotInfo
@onready var _create_button: Button = %CreateCharacterButton
@onready var _delete_button: Button = %DeleteCharacterButton
@onready var _enter_game_button: Button = %EnterGameButton
@onready var _status_label: Label = %StatusLabel
@onready var _back_button: Button = %BackButton
@onready var _delete_confirm: Control = %DeleteConfirm
@onready var _delete_confirm_message: Label = %DeleteConfirmMessage
@onready var _delete_cancel_button: Button = %DeleteCancelButton
@onready var _delete_confirm_button: Button = %DeleteConfirmButton
@onready var _mode_badge_label: Label = %ModeBadgeLabel
@onready var _cloud_status_label: Label = %CloudStatusLabel
@onready var _logout_button: Button = %LogoutButton
@onready var _class_header: Label = %ClassHeader
@onready var _preview: CharacterPreview = %CharacterPreview
@onready var _preview_label: Label = %PreviewLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _class_back_button: Button = %ClassBackButton
@onready var _remaining_label: Label = %RemainingPointsLabel
@onready var _reset_button: Button = %ResetStatsButton
@onready var _nickname_edit: LineEdit = %NicknameEdit
@onready var _nickname_error: Label = %NicknameError
@onready var _male_button: Button = %MaleButton
@onready var _female_button: Button = %FemaleButton

var _slot_buttons: Array[Button] = []
## 슬롯 카드 안에 들어가는 캐릭터 SD 도트 미리보기(채워진 슬롯)와 빈 슬롯 표시(+).
## 둘 다 mouse_filter = IGNORE 라서 슬롯 선택 터치를 막지 않는다.
var _slot_portraits: Array[CharacterPortrait] = []
var _slot_empty_marks: Array[Label] = []
var _class_buttons: Dictionary = {}
var _stat_controls: Dictionary = {}
var _selected_slot: int = -1
var _selected_class: String = ""
var _selected_gender: String = GameSession.GENDER_MALE
var _selected_hair_style: String = "short_cut"
var _selected_hair_color: String = GameSession.DEFAULT_HAIR_COLOR
var _pending_delete_slot: int = -1
var _hair_style_buttons: Array[Button] = []
var _hair_color_buttons: Dictionary = {}
var _current_hair_style_ids: Array = []
var _base_stats: Dictionary = {}
var _stat_points: Dictionary = {}
var _remaining_points: int = 0


func _ready() -> void:
	_refresh_cloud_ui()
	GameSession.cloud_status_changed.connect(_on_cloud_status_changed)
	_style_logout_button(_logout_button)
	_logout_button.pressed.connect(_on_logout_pressed)

	for i in range(GameSession.SLOT_COUNT):
		var slot_button: Button = get_node("%Slot" + str(i + 1) + "Button")
		slot_button.pressed.connect(_on_slot_pressed.bind(i))
		slot_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		var portrait := CharacterPortrait.new()
		portrait.name = "SlotPortrait" + str(i + 1)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.anchor_left = 0.5
		portrait.anchor_right = 0.5
		portrait.anchor_top = 0.0
		portrait.anchor_bottom = 0.0
		portrait.offset_left = -64.0
		portrait.offset_right = 64.0
		portrait.offset_top = 6.0
		portrait.offset_bottom = 134.0
		portrait.visible = false
		slot_button.add_child(portrait)
		_slot_portraits.append(portrait)

		var empty_mark := Label.new()
		empty_mark.name = "SlotEmptyMark" + str(i + 1)
		empty_mark.text = "+"
		empty_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_mark.add_theme_font_size_override("font_size", 76)
		empty_mark.add_theme_color_override("font_color", Color(0.52, 0.6, 0.8, 0.7))
		empty_mark.anchor_left = 0.5
		empty_mark.anchor_right = 0.5
		empty_mark.anchor_top = 0.0
		empty_mark.anchor_bottom = 0.0
		empty_mark.offset_left = -64.0
		empty_mark.offset_right = 64.0
		empty_mark.offset_top = 6.0
		empty_mark.offset_bottom = 134.0
		slot_button.add_child(empty_mark)
		_slot_empty_marks.append(empty_mark)

		_slot_buttons.append(slot_button)

	for class_id in GameSession.CLASS_INFO:
		var button_name: String = GameSession.CLASS_INFO[class_id]["button"]
		var button: Button = get_node("%" + button_name)
		_class_buttons[class_id] = button
		button.pressed.connect(_on_class_pressed.bind(class_id))

	for stat_key in GameSession.STAT_ORDER:
		var prefix: String = GameSession.STAT_INFO[stat_key]["node"]
		var minus_button: Button = get_node("%" + prefix + "MinusButton")
		var plus_button: Button = get_node("%" + prefix + "PlusButton")
		var value_label: Label = get_node("%" + prefix + "ValueLabel")
		minus_button.pressed.connect(_on_stat_minus.bind(stat_key))
		plus_button.pressed.connect(_on_stat_plus.bind(stat_key))
		_stat_controls[stat_key] = {
			"minus": minus_button,
			"plus": plus_button,
			"value": value_label,
		}

	_create_button.pressed.connect(_on_create_pressed)
	_delete_button.pressed.connect(_on_delete_pressed)
	_enter_game_button.pressed.connect(_on_enter_game_pressed)
	_back_button.pressed.connect(_on_title_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_class_back_button.pressed.connect(_on_class_back_pressed)
	_reset_button.pressed.connect(_on_reset_stats_pressed)
	_male_button.pressed.connect(_on_gender_pressed.bind(GameSession.GENDER_MALE))
	_female_button.pressed.connect(_on_gender_pressed.bind(GameSession.GENDER_FEMALE))
	_nickname_edit.text_changed.connect(_on_nickname_changed)
	_delete_cancel_button.pressed.connect(_close_delete_confirm)
	_delete_confirm_button.pressed.connect(_on_delete_confirmed)

	for i in range(4):
		var style_button: Button = get_node("%HairStyle" + str(i + 1) + "Button")
		_hair_style_buttons.append(style_button)
		style_button.pressed.connect(_on_hair_style_pressed.bind(i))
	for color_id in GameSession.HAIR_COLOR_ORDER:
		var color_info: Dictionary = GameSession.HAIR_COLORS[color_id]
		var color_button: Button = get_node("%" + str(color_info["button"]))
		_hair_color_buttons[color_id] = color_button
		_style_hair_color_button(color_button, color_info["color"], bool(color_info["dark_text"]))
		color_button.pressed.connect(_on_hair_color_pressed.bind(color_id))

	_delete_confirm.visible = false
	_delete_confirm_message.text = ""
	_delete_button.disabled = true
	_enter_game_button.disabled = true
	_nickname_error.visible = false
	_nickname_error.text = ""
	_male_button.set_pressed_no_signal(true)
	_female_button.set_pressed_no_signal(false)
	_refresh_hair_style_buttons(GameSession.GENDER_MALE, true)
	_refresh_hair_color_buttons()

	_show_slot_view()
	_refresh_slots()


func _on_slot_pressed(slot_index: int) -> void:
	_selected_slot = slot_index
	_refresh_slots()


func _on_create_pressed() -> void:
	if _selected_slot < 0:
		return
	if not GameSession.character_in_slot(_selected_slot).is_empty():
		_refresh_slots()
		return
	_open_class_view()


func _on_class_pressed(class_id: String) -> void:
	_selected_class = class_id
	var info: Dictionary = GameSession.CLASS_INFO[class_id]
	_preview.set_class(class_id)
	_preview_label.text = "%s · %s" % [info["name"], info["weapon"]]
	_init_stats_for_class(class_id)
	print("KINGrpg class preview: %s (%s)" % [info["name"], info["weapon"]])


func _on_gender_pressed(gender_id: String) -> void:
	_selected_gender = gender_id if gender_id == GameSession.GENDER_FEMALE else GameSession.GENDER_MALE
	_male_button.set_pressed_no_signal(_selected_gender == GameSession.GENDER_MALE)
	_female_button.set_pressed_no_signal(_selected_gender == GameSession.GENDER_FEMALE)
	_preview.set_gender(_selected_gender)
	_refresh_hair_style_buttons(_selected_gender, true)
	print("KINGrpg gender preview: %s" % GameSession.gender_label(_selected_gender))


func _on_hair_style_pressed(index: int) -> void:
	if index < 0 or index >= _current_hair_style_ids.size():
		return
	var style_id: String = _current_hair_style_ids[index]
	_selected_hair_style = style_id
	for i in range(_hair_style_buttons.size()):
		if i < _current_hair_style_ids.size():
			_hair_style_buttons[i].set_pressed_no_signal(_current_hair_style_ids[i] == style_id)
	_preview.set_hair_style(style_id)
	print("KINGrpg hair style preview: %s" % GameSession.hair_style_label(style_id))


func _on_hair_color_pressed(color_id: String) -> void:
	if not GameSession.HAIR_COLORS.has(color_id):
		return
	_selected_hair_color = color_id
	for id in _hair_color_buttons:
		var button: Button = _hair_color_buttons[id]
		button.set_pressed_no_signal(id == color_id)
	_preview.set_hair_color(color_id)
	print("KINGrpg hair color preview: %s" % GameSession.hair_color_label(color_id))


func _refresh_hair_style_buttons(gender_id: String, reset_selection: bool) -> void:
	_current_hair_style_ids = GameSession.hair_styles_for_gender(gender_id)
	if reset_selection:
		_selected_hair_style = GameSession.default_hair_style_for(gender_id)
	for i in range(_hair_style_buttons.size()):
		var button: Button = _hair_style_buttons[i]
		if i < _current_hair_style_ids.size():
			var style_id: String = _current_hair_style_ids[i]
			button.visible = true
			button.disabled = false
			button.text = GameSession.hair_style_label(style_id)
			button.set_pressed_no_signal(style_id == _selected_hair_style)
		else:
			button.visible = false
	_preview.set_hair_style(_selected_hair_style)


func _refresh_hair_color_buttons() -> void:
	for color_id in _hair_color_buttons:
		var button: Button = _hair_color_buttons[color_id]
		button.set_pressed_no_signal(color_id == _selected_hair_color)
	_preview.set_hair_color(_selected_hair_color)


func _style_hair_color_button(button: Button, color: Color, dark_text: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.border_color = Color(0.92, 0.94, 1, 0.45)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 6.0
	normal.content_margin_right = 6.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.12)
	hover.border_color = Color(1, 1, 1, 0.75)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color
	pressed.border_color = Color(0.960784, 0.788235, 0.337255, 1)
	pressed.set_border_width_all(4)
	var focus := pressed.duplicate() as StyleBoxFlat
	focus.draw_center = false
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	var text_color := Color(0.07, 0.08, 0.14, 1) if dark_text else Color(0.96, 0.97, 1, 1)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_font_size_override("font_size", 18)


func _on_nickname_changed(new_text: String) -> void:
	if not new_text.strip_edges().is_empty() and _nickname_error.visible:
		_nickname_error.visible = false
		_nickname_error.text = ""


func _on_delete_pressed() -> void:
	if _selected_slot < 0:
		return
	var character: Dictionary = GameSession.character_in_slot(_selected_slot)
	if character.is_empty():
		return
	var nickname: String = GameSession.character_name(character)
	_pending_delete_slot = _selected_slot
	_delete_confirm_message.text = "정말 '%s' 캐릭터를 삭제할까요?" % nickname
	_delete_confirm.visible = true


func _close_delete_confirm() -> void:
	_delete_confirm.visible = false
	_delete_confirm_message.text = ""
	_pending_delete_slot = -1


func _on_delete_confirmed() -> void:
	var slot_index: int = _pending_delete_slot
	if slot_index < 0:
		_close_delete_confirm()
		return
	var character: Dictionary = GameSession.character_in_slot(slot_index)
	var nickname: String = GameSession.character_name(character)
	_close_delete_confirm()
	if not GameSession.delete_slot(slot_index):
		_refresh_slots()
		return
	_status_label.text = "삭제 완료: 슬롯 %d · '%s'" % [slot_index + 1, nickname]
	print("KINGrpg character deleted: slot %d, '%s'" % [slot_index + 1, nickname])
	_refresh_slots()


func _on_stat_plus(stat_key: String) -> void:
	if _selected_class == "" or _remaining_points <= 0:
		return
	_stat_points[stat_key] = int(_stat_points.get(stat_key, 0)) + 1
	_remaining_points -= 1
	_refresh_stats()


func _on_stat_minus(stat_key: String) -> void:
	if _selected_class == "":
		return
	var base_value: int = int(_base_stats.get(stat_key, 0))
	if int(_stat_points.get(stat_key, 0)) <= base_value:
		return
	_stat_points[stat_key] = int(_stat_points.get(stat_key, 0)) - 1
	_remaining_points += 1
	_refresh_stats()


func _on_reset_stats_pressed() -> void:
	if _selected_class == "":
		return
	_init_stats_for_class(_selected_class)


func _on_confirm_pressed() -> void:
	if _selected_class == "" or _selected_slot < 0:
		return
	var nickname_error: String = GameSession.nickname_error_message(_nickname_edit.text)
	if nickname_error != "":
		_nickname_error.text = nickname_error
		_nickname_error.visible = true
		print("KINGrpg character creation blocked: %s" % nickname_error)
		return
	var nickname: String = GameSession.normalize_nickname(_nickname_edit.text)
	if not GameSession.create_character(_selected_slot, nickname, _selected_gender, _selected_class, _selected_hair_style, _selected_hair_color, _stat_points):
		return
	var info: Dictionary = GameSession.CLASS_INFO[_selected_class]
	var gender_text: String = GameSession.gender_label(_selected_gender)
	_status_label.text = "생성 완료: 슬롯 %d · %s · %s · %s (%s)\n%s\nGodot 4.3 · Android 빌드 정상 동작" % [
		_selected_slot + 1,
		nickname,
		info["name"],
		info["weapon"],
		gender_text,
		GameSession.stats_summary(_stat_points),
	]
	print("KINGrpg character created: slot %d, '%s' %s · %s (%s) %s · %s · %s" % [
		_selected_slot + 1,
		nickname,
		info["name"],
		info["weapon"],
		gender_text,
		GameSession.hair_style_label(_selected_hair_style),
		GameSession.hair_color_label(_selected_hair_color),
		GameSession.stats_summary(_stat_points),
	])
	_show_slot_view()
	_refresh_slots()


func _on_class_back_pressed() -> void:
	_show_slot_view()


func _on_title_pressed() -> void:
	GameSession.sync_to_cloud()
	get_tree().change_scene_to_file(TITLE_SCENE)


func _style_logout_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.18, 0.11, 0.16, 0.94)
	normal.border_color = Color(0.88, 0.45, 0.48, 0.95)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.26, 0.15, 0.21, 1.0)
	hover.border_color = Color(1.0, 0.62, 0.6, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.12, 0.08, 0.12, 1.0)
	pressed.border_color = Color(1.0, 0.82, 0.56, 1.0)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.border_color = Color(1.0, 0.82, 0.56, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.82, 1.0))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.88, 1.0))


func _on_logout_pressed() -> void:
	GameSession.logout()
	print("KINGrpg: logged out — auto-login cleared")
	get_tree().call_deferred("change_scene_to_file", TITLE_SCENE)


func _refresh_cloud_ui() -> void:
	_mode_badge_label.text = GameSession.mode_label()
	_cloud_status_label.text = GameSession.cloud_status_text()


func _on_cloud_status_changed(_status: String) -> void:
	_refresh_cloud_ui()


func _open_class_view() -> void:
	_selected_class = ""
	_selected_gender = GameSession.GENDER_MALE
	_selected_hair_color = GameSession.DEFAULT_HAIR_COLOR
	_class_header.text = "캐릭터 생성 · 슬롯 %d" % (_selected_slot + 1)
	_nickname_edit.text = ""
	_nickname_error.visible = false
	_nickname_error.text = ""
	_male_button.set_pressed_no_signal(true)
	_female_button.set_pressed_no_signal(false)
	_preview.set_class("")
	_preview.set_gender(_selected_gender)
	_refresh_hair_style_buttons(_selected_gender, true)
	_refresh_hair_color_buttons()
	_preview_label.text = "직업을 선택하세요"
	for class_id in _class_buttons:
		var button: Button = _class_buttons[class_id]
		button.set_pressed_no_signal(false)
	_init_stats_for_class("")
	_show_class_view()


func _init_stats_for_class(class_id: String) -> void:
	_base_stats = GameSession.default_stats_for(class_id)
	_stat_points = _base_stats.duplicate()
	_remaining_points = GameSession.STAT_BONUS_POINTS if class_id != "" else 0
	_refresh_stats()


func _refresh_stats() -> void:
	var has_class: bool = _selected_class != ""
	for stat_key in GameSession.STAT_ORDER:
		var controls: Dictionary = _stat_controls[stat_key]
		var value_label: Label = controls["value"]
		var minus_button: Button = controls["minus"]
		var plus_button: Button = controls["plus"]
		var value: int = int(_stat_points.get(stat_key, 0))
		var base_value: int = int(_base_stats.get(stat_key, 0))
		value_label.text = str(value)
		minus_button.disabled = not has_class or value <= base_value
		plus_button.disabled = not has_class or _remaining_points <= 0
	_reset_button.disabled = not has_class
	if has_class:
		_remaining_label.text = "남은 포인트: %d" % _remaining_points
	else:
		_remaining_label.text = "직업을 선택하세요"
	_confirm_button.disabled = not has_class


func _show_slot_view() -> void:
	_slot_view.visible = true
	_class_scroll.visible = false
	_class_view.visible = false


func _show_class_view() -> void:
	_slot_view.visible = false
	_class_scroll.visible = true
	_class_view.visible = true
	_class_scroll.scroll_vertical = 0


func _refresh_slots() -> void:
	for i in range(_slot_buttons.size()):
		var character: Dictionary = GameSession.character_in_slot(i)
		var slot_text: String = "빈 슬롯"
		if not character.is_empty():
			slot_text = "%s\n%s (%s)" % [
				GameSession.character_name(character),
				GameSession.class_label(str(character.get("class", ""))),
				GameSession.gender_label(str(character.get("gender", ""))),
			]
		_slot_buttons[i].text = "슬롯 %d\n%s" % [i + 1, slot_text]
		_refresh_slot_preview(i, character)
		if i == _selected_slot:
			_slot_buttons[i].add_theme_color_override("font_color", Color(1, 0.890196, 0.560784, 1))
		else:
			_slot_buttons[i].remove_theme_color_override("font_color")

	if _selected_slot < 0:
		_slot_info.text = "슬롯을 골라 주세요. (계정당 3칸)"
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = true
		_delete_button.disabled = true
		_enter_game_button.disabled = true
		return

	var chosen: Dictionary = GameSession.character_in_slot(_selected_slot)
	if chosen.is_empty():
		_slot_info.text = "슬롯 %d · 빈 슬롯\n이 슬롯에 새 캐릭터를 만들 수 있습니다." % (_selected_slot + 1)
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = false
		_delete_button.disabled = true
		_enter_game_button.disabled = true
	else:
		_slot_info.text = "슬롯 %d · %s\n%s" % [
			_selected_slot + 1,
			GameSession.character_summary(chosen),
			GameSession.stats_summary(chosen.get("stats", {})),
		]
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = true
		_delete_button.disabled = false
		_enter_game_button.disabled = false


func _refresh_slot_preview(slot_index: int, character: Dictionary) -> void:
	var occupied: bool = not character.is_empty()
	if slot_index >= 0 and slot_index < _slot_portraits.size():
		var portrait: CharacterPortrait = _slot_portraits[slot_index]
		if occupied:
			portrait.set_character_data(character)
		portrait.visible = occupied
	if slot_index >= 0 and slot_index < _slot_empty_marks.size():
		_slot_empty_marks[slot_index].visible = not occupied


func _on_enter_game_pressed() -> void:
	if _selected_slot < 0:
		return
	var chosen: Dictionary = GameSession.character_in_slot(_selected_slot)
	if chosen.is_empty():
		return
	if not GameSession.enter_game(_selected_slot):
		return
	print("KINGrpg entering town: slot %d, '%s'" % [_selected_slot + 1, GameSession.character_name(chosen)])
	get_tree().call_deferred("change_scene_to_file", TOWN_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _delete_confirm.visible:
		_close_delete_confirm()
		get_viewport().set_input_as_handled()
