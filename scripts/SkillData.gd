class_name SkillData
extends RefCounted

## ---------------------------------------------------------------------------
## KINGrpg v18 — 3직업 × 7스킬 = 21종 스킬 정의 · 단계(1~4단) · 임시 밸런스 표
## ---------------------------------------------------------------------------
## 스킬 습득: 모든 스킬은 스킬북 아이템으로만 배운다(레벨 자동 습득 없음).
## 스킬 레벨: 각 직업 1 · 5 · 10 · 15 · 20 · 25 · 30 (직업당 7개 · 총 21개).
## 스킬 단계: 모든 스킬에 1·2·3단, 1·5레벨 스킬은 4단까지 있다(4단이 가장 셈).
## 스킬북 사용 레벨 조건:
##   1단 = 스킬 레벨 · 2단 = 스킬 레벨+5 · 3단 = 스킬 레벨+10 · 4단 = Lv35 (1·5레벨 스킬만)
## 패시브 스킬은 슬롯을 쓰지 않고 배우는 즉시 자동 적용된다.
##
## target 값(발동 방식):
##   "passive"    — 패시브(슬롯 없음 · 항상 적용)
##   "enemy"      — 사거리 안의 가장 가까운 적 1명
##   "enemy_front"— 전방(바라보는 방향) 사거리 안의 가장 가까운 적 1명
##   "area_self"  — 주위 반경 안에 적이 1명 이상 필요
##   "dash"       — 바라보는 방향으로 달려가 부딪힘
##   "self"       — 대상 없이 자신에게 발동(버프 · 이동 · 보호막)
##   "area_target"— 사거리 안의 적 위치에 범위 공격
const CLASS_IDS := ["warrior", "ranger", "mage"]

const DEFS := {
	# --- 워리어 (Lv1·5·10·15·20·25·30) ---
	"slash": {"name": "슬래시", "class": "warrior", "level": 1, "max_tier": 4, "active": true, "kind": "attack", "target": "enemy_front", "icon": "⚔️", "desc": "앞의 적 하나를 크게 베는 기본기"},
	"mp_eater": {"name": "MP 이터", "class": "warrior", "level": 5, "max_tier": 4, "active": false, "kind": "passive", "target": "passive", "icon": "🩸", "desc": "스킬 사용 시 마나 대신 체력을 소모한다"},
	"dash": {"name": "돌진", "class": "warrior", "level": 10, "max_tier": 3, "active": true, "kind": "attack", "target": "dash", "icon": "💨", "desc": "앞으로 달려가 부딪히며 기절시킨다"},
	"iron_body": {"name": "아이언 바디", "class": "warrior", "level": 15, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "🛡️", "desc": "최대 체력이 증가한다"},
	"multi_slash": {"name": "다중 베기", "class": "warrior", "level": 20, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "⚔️", "desc": "평타가 여러 마리를 동시에 타격한다"},
	"bloodthirst": {"name": "피의 갈증", "class": "warrior", "level": 25, "max_tier": 3, "active": true, "kind": "buff", "target": "self", "icon": "🩸", "desc": "잠시 동안 적을 때리면 체력 회복"},
	"whirlwind": {"name": "회전 베기", "class": "warrior", "level": 30, "max_tier": 3, "active": true, "kind": "attack", "target": "area_self", "icon": "🌀", "desc": "주위를 한 바퀴 휘두르는 광역 공격"},
	# --- 레인저 (궁수) ---
	"double_shot": {"name": "더블 샷", "class": "ranger", "level": 1, "max_tier": 4, "active": true, "kind": "attack", "target": "enemy", "icon": "🏹", "desc": "빠르게 두 발 쏜다"},
	"ankle_shot": {"name": "발목 사격", "class": "ranger", "level": 5, "max_tier": 4, "active": true, "kind": "attack", "target": "enemy", "icon": "🦶", "desc": "적을 느려지게 한다"},
	"stun_shot": {"name": "스턴 샷", "class": "ranger", "level": 10, "max_tier": 3, "active": true, "kind": "attack", "target": "enemy", "icon": "💫", "desc": "완전 스턴 — 못 움직이고, 스킬 못 쓰고, 물약 못 먹는다"},
	"weak_point": {"name": "급소 간파", "class": "ranger", "level": 15, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "🎯", "desc": "크리티컬 증가"},
	"wind_blessing": {"name": "바람의 가호", "class": "ranger", "level": 20, "max_tier": 3, "active": true, "kind": "buff", "target": "self", "icon": "🌬️", "desc": "일정 시간 방어력 증가"},
	"poison_arrow": {"name": "독화살", "class": "ranger", "level": 25, "max_tier": 3, "active": true, "kind": "attack", "target": "enemy", "icon": "☠️", "desc": "맞으면 일정 시간 중독 지속 피해"},
	"follow_up": {"name": "연속 사격", "class": "ranger", "level": 30, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "🏹", "desc": "평타 시 가끔 화살 한 발 더"},
	# --- 메이지 ---
	"fireball": {"name": "파이어볼", "class": "mage", "level": 1, "max_tier": 4, "active": true, "kind": "attack", "target": "enemy", "icon": "🔥", "desc": "가장 가까운 적에게 불덩이를 날린다"},
	"flame_bind": {"name": "화염 속박", "class": "mage", "level": 5, "max_tier": 4, "active": true, "kind": "attack", "target": "enemy", "icon": "⛓️", "desc": "상대방을 못 움직이게 한다"},
	"teleport": {"name": "텔레포트", "class": "mage", "level": 10, "max_tier": 3, "active": true, "kind": "move", "target": "self", "icon": "✨", "desc": "짧은 거리 순간이동"},
	"mana_spring": {"name": "마력의 샘", "class": "mage", "level": 15, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "💧", "desc": "최대 마나 증가"},
	"fire_ring": {"name": "화염의 고리", "class": "mage", "level": 20, "max_tier": 3, "active": false, "kind": "passive", "target": "passive", "icon": "⭕", "desc": "몸 주변을 맴도는 화염구"},
	"barrier": {"name": "배리어", "class": "mage", "level": 25, "max_tier": 3, "active": true, "kind": "buff", "target": "self", "icon": "🛡️", "desc": "일정량의 데미지를 흡수하는 보호막"},
	"meteor": {"name": "메테오", "class": "mage", "level": 30, "max_tier": 3, "active": true, "kind": "attack", "target": "area_target", "icon": "☄️", "desc": "하늘에서 큰 화염 덩어리가 떨어져 넓게 터진다"},
}

## ---------------------------------------------------------------------------
## 임시값 — 사용자 미정 (밸런스 확정 시 이 표만 바꾸면 된다)
## ---------------------------------------------------------------------------
## 사용자 지시(2026-12-24): "쿨타임이랑 마나 드는 양, 지속 시간 같은 거는 네가 일단 임의로
## 짜서 그 스킬의 설명란에 표시해 줘." → 수치는 임시값으로 굴리고 스킬 설명란·스킬북 정보·
## 슬롯 툴팁에 표시한다. GDD에는 "임시값(확정 시 변경)"으로 적는다.
## 단계별 수치: 배열 = [1단, 2단, 3단, 4단] 순서. 배열이 아닌 값은 모든 단계 공통.
const BALANCE := {
	# --- 워리어 ---
	"slash": {"mp_cost": 12, "cooldown": 5.0, "damage_mult": [2.0, 2.6, 3.3, 4.0], "hits": 1},
	"mp_eater": {"hp_cost_pct": [100, 90, 80, 70]},
	"dash": {"mp_cost": 18, "cooldown": 9.0, "damage_mult": [1.6, 2.1, 2.6], "stun_time": [1.2, 1.5, 1.8], "distance": 280},
	"iron_body": {"max_hp_pct": [10, 14, 18]},
	"multi_slash": {"max_targets": [2, 3, 4]},
	"bloodthirst": {"mp_cost": 20, "cooldown": 18.0, "duration": [8.0, 9.5, 11.0], "heal_per_hit": [8, 11, 15]},
	"whirlwind": {"mp_cost": 25, "cooldown": 12.0, "damage_mult": [1.8, 2.3, 2.9], "radius": 170},
	# --- 레인저 ---
	"double_shot": {"mp_cost": 10, "cooldown": 4.0, "damage_mult": [1.0, 1.25, 1.55, 1.9], "hits": 2},
	"ankle_shot": {"mp_cost": 12, "cooldown": 6.0, "damage_mult": [1.2, 1.5, 1.85, 2.3], "slow_pct": [30, 38, 46, 55], "slow_time": [3.0, 3.5, 4.0, 4.8]},
	"stun_shot": {"mp_cost": 20, "cooldown": 10.0, "damage_mult": [1.3, 1.65, 2.05], "stun_time": [2.0, 2.4, 2.8]},
	"weak_point": {"crit_bonus_pct": [8.0, 12.0, 16.0]},
	"wind_blessing": {"mp_cost": 18, "cooldown": 16.0, "duration": [8.0, 9.5, 11.0], "defense_pct": [30, 40, 50]},
	"poison_arrow": {"mp_cost": 16, "cooldown": 7.0, "damage_mult": [1.1, 1.4, 1.75], "poison_time": [5.0, 6.0, 7.0], "poison_dps": [6, 9, 12]},
	"follow_up": {"proc_chance_pct": [25, 32, 40], "damage_pct": [55, 65, 80]},
	# --- 메이지 ---
	"fireball": {"mp_cost": 14, "cooldown": 5.0, "damage_mult": [2.0, 2.6, 3.3, 4.0]},
	"flame_bind": {"mp_cost": 14, "cooldown": 8.0, "damage_mult": [1.0, 1.3, 1.6, 2.0], "root_time": [2.5, 3.0, 3.5, 4.2]},
	"teleport": {"mp_cost": 12, "cooldown": 10.0, "distance": [240, 280, 320]},
	"mana_spring": {"max_mp_pct": [10, 14, 18]},
	"fire_ring": {"tick_interval": [0.7, 0.6, 0.5], "radius": 120, "damage_mult": [0.8, 1.05, 1.3]},
	"barrier": {"mp_cost": 16, "cooldown": 16.0, "duration": [8.0, 9.5, 11.0], "shield_amount": [40, 60, 85]},
	"meteor": {"mp_cost": 30, "cooldown": 20.0, "damage_mult": [3.0, 3.9, 5.0], "radius": 200, "delay": 0.5},
}


static func def(skill_id: String) -> Dictionary:
	return DEFS.get(skill_id, {})


static func balance(skill_id: String) -> Dictionary:
	return BALANCE.get(skill_id, {})


static func is_active(skill_id: String) -> bool:
	return bool(def(skill_id).get("active", false))


static func max_tier(skill_id: String) -> int:
	return int(def(skill_id).get("max_tier", 3))


## 스킬 단계 t 의 숫자 값 — BALANCE 값이 배열이면 [1단,2단,3단,4단] 에서 고르고, 숫자면 그대로 쓴다.
static func value(skill_id: String, tier: int, key: String, default_value: float = 0.0) -> float:
	var b: Dictionary = BALANCE.get(skill_id, {})
	if not b.has(key):
		return default_value
	var raw = b[key]
	if typeof(raw) == TYPE_ARRAY:
		var arr: Array = raw
		if arr.is_empty():
			return default_value
		return float(arr[clampi(tier - 1, 0, arr.size() - 1)])
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return float(raw)
	return default_value


static func value_int(skill_id: String, tier: int, key: String, default_value: int = 0) -> int:
	return int(round(value(skill_id, tier, key, float(default_value))))


## 스킬북 사용 가능 레벨 — 1단=스킬 레벨 · 2단=+5 · 3단=+10 · 4단=Lv35(1·5레벨 스킬만). 범위 밖이면 -1.
static func required_level(skill_id: String, tier: int) -> int:
	var d: Dictionary = DEFS.get(skill_id, {})
	if d.is_empty():
		return -1
	if tier < 1 or tier > int(d.get("max_tier", 3)):
		return -1
	var base_lv: int = int(d.get("level", 1))
	if tier == 4:
		return 35
	# Lv1 스킬은 1→5→10 (다음 5레벨 구간), 그 외 스킬은 스킬 레벨 +5/+10 (예: Lv20 2단=25·3단=30).
	if base_lv == 1:
		return [1, 5, 10, 35][clampi(tier - 1, 0, 3)]
	return base_lv + (tier - 1) * 5


## 해당 직업의 7개 스킬 ID (스킬 레벨 오름차순).
static func skills_for_class(class_id: String) -> Array:
	var wanted: String = "warrior" if class_id == "novice" else class_id
	var rows: Array = []
	for skill_id in DEFS:
		var d: Dictionary = DEFS[skill_id]
		if str(d.get("class", "")) == wanted:
			rows.append({"id": str(skill_id), "level": int(d.get("level", 1))})
	rows.sort_custom(func(a, b): return int(a["level"]) < int(b["level"]))
	var out: Array = []
	for row in rows:
		out.append(str(row["id"]))
	return out


static func class_level_one_skill(class_id: String) -> String:
	var list: Array = skills_for_class(class_id)
	return str(list[0]) if not list.is_empty() else ""


static func book_id(skill_id: String, tier: int) -> String:
	return "skillbook_%s_t%d" % [skill_id, tier]


## 아이템 ID 에서 스킬북 정보를 읽는다 — 스킬북이 아니면 빈 딕셔너리.
static func parse_book(item_id: String) -> Dictionary:
	if not item_id.begins_with("skillbook_"):
		return {}
	var rest: String = item_id.substr("skillbook_".length())
	var t_idx: int = rest.rfind("_t")
	if t_idx <= 0:
		return {}
	var skill_id: String = rest.substr(0, t_idx)
	var tier_text: String = rest.substr(t_idx + 2)
	if not tier_text.is_valid_int() or not DEFS.has(skill_id):
		return {}
	var tier: int = int(tier_text)
	if tier < 1 or tier > max_tier(skill_id):
		return {}
	return {"skill_id": skill_id, "tier": tier}


static func type_label(skill_id: String) -> String:
	var d: Dictionary = def(skill_id)
	if not bool(d.get("active", false)):
		return "패시브"
	if str(d.get("kind", "")) == "buff":
		return "액티브 (버프)"
	if str(d.get("kind", "")) == "move":
		return "액티브 (이동)"
	return "액티브"


static func _f1(v: float) -> String:
	return "%.1f" % v


static func _num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return "%.1f" % v


static func _pct(mult: float) -> String:
	return "%d%%" % int(round(mult * 100.0))


## 스킬 설명란 — 확정된 효과 설명 + 임시 수치(데미지 배율 · MP · 쿨타임 · 지속시간 · 회복량 등).
static func description(skill_id: String, tier: int = 1) -> String:
	var t: int = clampi(tier, 1, maxi(1, max_tier(skill_id)))
	match skill_id:
		"slash":
			return "앞의 적 하나를 크게 벤다. 피해 %s · MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"mp_eater":
			return "스킬 사용 시 마나 대신 체력을 소모한다. HP 소모 = MP 소모량의 %d%%" % value_int(skill_id, t, "hp_cost_pct")
		"dash":
			return "앞으로 %dpx 달려가 부딪힌 적에게 피해 %s · %s초 기절. MP %d · 쿨타임 %s초" % [value_int(skill_id, t, "distance"), _pct(value(skill_id, t, "damage_mult")), _f1(value(skill_id, t, "stun_time")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"iron_body":
			return "최대 체력 +%d%%" % value_int(skill_id, t, "max_hp_pct")
		"multi_slash":
			return "평타가 앞의 적 최대 %d마리를 동시에 벤다" % value_int(skill_id, t, "max_targets")
		"bloodthirst":
			return "%s초 동안 적을 공격할 때마다 체력 +%d 회복. MP %d · 쿨타임 %s초" % [_f1(value(skill_id, t, "duration")), value_int(skill_id, t, "heal_per_hit"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"whirlwind":
			return "주위 %dpx의 모든 적에게 피해 %s. MP %d · 쿨타임 %s초" % [value_int(skill_id, t, "radius"), _pct(value(skill_id, t, "damage_mult")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"double_shot":
			return "가장 가까운 적에게 빠르게 두 발. 발당 피해 %s × 2발 · MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"ankle_shot":
			return "적에게 피해 %s · %s초 동안 이동 속도 %d%% 감소. MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), _f1(value(skill_id, t, "slow_time")), value_int(skill_id, t, "slow_pct"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"stun_shot":
			return "적에게 피해 %s · %s초 완전 기절(이동·공격·스킬·물약 불가). MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), _f1(value(skill_id, t, "stun_time")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"weak_point":
			return "크리티컬 확률 +%s%%p" % _num(value(skill_id, t, "crit_bonus_pct"))
		"wind_blessing":
			return "%s초 동안 방어력 +%d%%. MP %d · 쿨타임 %s초" % [_f1(value(skill_id, t, "duration")), value_int(skill_id, t, "defense_pct"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"poison_arrow":
			return "적에게 화살 피해 %s · %s초 중독(초당 %d 피해). MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), _f1(value(skill_id, t, "poison_time")), value_int(skill_id, t, "poison_dps"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"follow_up":
			return "평타 시 %d%% 확률로 평타 피해의 %d%% 화살 한 발 추가" % [value_int(skill_id, t, "proc_chance_pct"), value_int(skill_id, t, "damage_pct")]
		"fireball":
			return "가장 가까운 적에게 불덩이를 날린다. 피해 %s · MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"flame_bind":
			return "적에게 피해 %s · %s초 속박(이동 불가). MP %d · 쿨타임 %s초" % [_pct(value(skill_id, t, "damage_mult")), _f1(value(skill_id, t, "root_time")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"teleport":
			return "정면으로 %dpx 순간이동한다. MP %d · 쿨타임 %s초" % [value_int(skill_id, t, "distance"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"mana_spring":
			return "최대 마나 +%d%%" % value_int(skill_id, t, "max_mp_pct")
		"fire_ring":
			return "몸 주변을 화염구가 맴돈다. %s초마다 주위 %dpx의 적에게 피해 %s" % [_f1(value(skill_id, t, "tick_interval")), value_int(skill_id, t, "radius"), _pct(value(skill_id, t, "damage_mult"))]
		"barrier":
			return "%s초 동안 %d 피해를 흡수하는 보호막. MP %d · 쿨타임 %s초" % [_f1(value(skill_id, t, "duration")), value_int(skill_id, t, "shield_amount"), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
		"meteor":
			return "%s초 뒤 대상 위치에 반경 %dpx 메테오가 떨어져 피해 %s. MP %d · 쿨타임 %s초" % [_f1(value(skill_id, t, "delay")), value_int(skill_id, t, "radius"), _pct(value(skill_id, t, "damage_mult")), value_int(skill_id, t, "mp_cost"), _f1(value(skill_id, t, "cooldown"))]
	return str(def(skill_id).get("desc", ""))
