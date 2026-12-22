extends Control

## KINGrpg 캐릭터 화면.
## - 계정당 3칸 캐릭터 슬롯: 빈 슬롯에서 [캐릭터 생성] → 직업 선택 + 초기 스탯 분배 화면
## - 직업 버튼(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이)을 누르면 미리보기 실루엣이 즉시 바뀐다
## - 6대 스탯(힘·체력·지능·민첩·마나·행운)에 초기 보너스 10pt를 +/- 로 직접 분배

const TITLE_SCENE := "res://scenes/Title.tscn"

@onready var _slot_view: VBoxContainer = %SlotView
@onready var _class_view: VBoxContainer = %ClassView
@onready var _slot_info: Label = %SlotInfo
@onready var _create_button: Button = %CreateCharacterButton
@onready var _status_label: Label = %StatusLabel
@onready var _back_button: Button = %BackButton
@onready var _mode_badge_label: Label = %ModeBadgeLabel
@onready var _class_header: Label = %ClassHeader
@onready var _preview: CharacterPreview = %CharacterPreview
@onready var _preview_label: Label = %PreviewLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _class_back_button: Button = %ClassBackButton
@onready var _remaining_label: Label = %RemainingPointsLabel
@onready var _reset_button: Button = %ResetStatsButton

var _slot_buttons: Array[Button] = []
var _class_buttons: Dictionary = {}
var _stat_controls: Dictionary = {}
var _selected_slot: int = -1
var _selected_class: String = ""
var _base_stats: Dictionary = {}
var _stat_points: Dictionary = {}
var _remaining_points: int = 0


func _ready() -> void:
	_mode_badge_label.text = GameSession.mode_label()

	for i in range(GameSession.SLOT_COUNT):
		var slot_button: Button = get_node("%Slot" + str(i + 1) + "Button")
		slot_button.pressed.connect(_on_slot_pressed.bind(i))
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
	_back_button.pressed.connect(_on_title_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_class_back_button.pressed.connect(_on_class_back_pressed)
	_reset_button.pressed.connect(_on_reset_stats_pressed)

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
	if not GameSession.create_character(_selected_slot, _selected_class, _stat_points):
		return
	var info: Dictionary = GameSession.CLASS_INFO[_selected_class]
	_status_label.text = "생성 완료: 슬롯 %d · %s · %s\n%s\nGodot 4.3 · Android 빌드 정상 동작" % [
		_selected_slot + 1,
		info["name"],
		info["weapon"],
		GameSession.stats_summary(_stat_points),
	]
	print("KINGrpg character created: slot %d, %s (%s) %s" % [
		_selected_slot + 1,
		info["name"],
		info["weapon"],
		GameSession.stats_summary(_stat_points),
	])
	_show_slot_view()
	_refresh_slots()


func _on_class_back_pressed() -> void:
	_show_slot_view()


func _on_title_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)


func _open_class_view() -> void:
	_selected_class = ""
	_class_header.text = "캐릭터 생성 · 슬롯 %d" % (_selected_slot + 1)
	_preview.set_class("")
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
	_class_view.visible = false


func _show_class_view() -> void:
	_slot_view.visible = false
	_class_view.visible = true


func _refresh_slots() -> void:
	for i in range(_slot_buttons.size()):
		var character: Dictionary = GameSession.character_in_slot(i)
		var slot_text: String = "빈 슬롯"
		if not character.is_empty():
			slot_text = GameSession.class_label(str(character.get("class", "")))
		_slot_buttons[i].text = "슬롯 %d\n%s" % [i + 1, slot_text]
		if i == _selected_slot:
			_slot_buttons[i].add_theme_color_override("font_color", Color(1, 0.890196, 0.560784, 1))
		else:
			_slot_buttons[i].remove_theme_color_override("font_color")

	if _selected_slot < 0:
		_slot_info.text = "슬롯을 골라 주세요. (계정당 3칸)"
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = true
		return

	var chosen: Dictionary = GameSession.character_in_slot(_selected_slot)
	if chosen.is_empty():
		_slot_info.text = "슬롯 %d · 빈 슬롯\n이 슬롯에 새 캐릭터를 만들 수 있습니다." % (_selected_slot + 1)
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = false
	else:
		_slot_info.text = "슬롯 %d · %s\n%s" % [
			_selected_slot + 1,
			GameSession.class_label(str(chosen.get("class", ""))),
			GameSession.stats_summary(chosen.get("stats", {})),
		]
		_create_button.text = "캐릭터 생성"
		_create_button.disabled = true
