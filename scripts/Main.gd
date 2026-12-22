extends Control

## KINGrpg 메인 화면.
## 직업 버튼을 누르면 선택 결과를 상태 라벨에 표시해
## Godot 4.3 Android 빌드가 정상 동작하는지 확인한다.

const CLASS_INFO := {
	"WarriorButton": {"name": "워리어", "weapon": "검"},
	"RangerButton": {"name": "레인저", "weapon": "활"},
	"MageButton": {"name": "메이지", "weapon": "지팡이"},
}

@onready var _status_label: Label = %StatusLabel
var _buttons: Dictionary = {}
var selected_class: Dictionary = {}


func _ready() -> void:
	for button_name in CLASS_INFO:
		var button: Button = get_node("%" + button_name)
		_buttons[button_name] = button
		button.pressed.connect(_on_class_pressed.bind(button_name))


func _on_class_pressed(button_name: String) -> void:
	selected_class = CLASS_INFO[button_name]
	_status_label.text = "선택 완료: %s · %s\nGodot 4.3 · Android 빌드 정상 동작" % [
		selected_class["name"],
		selected_class["weapon"],
	]
	print("KINGrpg class selected: %s (%s)" % [selected_class["name"], selected_class["weapon"]])
