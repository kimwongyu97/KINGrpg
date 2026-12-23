# KINGrpg

모바일 세로형 2D 픽셀 RPG — 〈아이모〉 감성에 〈혈맹 키우기〉식 **싱글 자동사냥/방치 + 시간제 멀티 하이브리드** 구조를 더한 게임입니다.

## 한눈에 보기

- **장르**: 모바일 세로형 2D 픽셀 RPG (Android 우선, Google Play 출시 목표)
- **구조**: 평소엔 싱글 자동사냥·방치로 서버비를 아끼고, 정해진 시간/전용 구역 입장으로만 멀티(보스전 · 혈맹전 · 진영전 PK)
- **계정 · 로그인**: 타이틀 화면에서 **☁️ 클라우드 계정 로그인/자동가입(Supabase 저장)** / **게스트 로그인(데이터 저장 없음 · 체험용)** 선택 · 계정당 **캐릭터 슬롯 3칸** · 캐릭터·장비·가방·골드·스탯을 계정에 보관
- **직업**: 워리어(검) · 레인저(활) · 메이지(지팡이/불마법) 3직업
- **성장**: 6대 스탯(힘 STR · 체력 VIT · 지능 INT · 민첩 DEX · 마나 WIS/MP · 행운 LUK)은 **7/7/7/7/7/7** 에서 시작 + 캐릭터 생성 시 초기 자유 포인트 10pt 직접 분배 → **레벨업은 최대 HP·MP만 (스탯 × 직업 배율) ±1(25%/50%/25%) 확률 상승(소수점 누적 · HP/MP 완전 회복) — HP 배율: 전사·노비스 1.3× · 궁수 1.0× · 법사 0.7× / MP 배율: 전사·노비스 0.7× · 궁수 1.0× · 법사 1.3× · 스탯·공격력은 오르지 않음** → Lv.50 전까지 장비 의존 성장 → Lv.50 이후 누적 레벨 성장 시 스탯 직접 분배
- **장비**: 9칸 장비창(무기·보조·모자·상의·하의·장갑·신발·벨트·망토), 일반·에픽·전설 등급, 안전강화 초과 시 실패하면 장비가 파괴(증발)되는 무한 강화
- **펫**: 6등급(일반·레어·고급·에픽·유니크·전설) — 자동 루팅 · 공격속도 · 확률 ×3 일격
- **도감**: 장비·몬스터 도감 등록으로 영구 스탯 획득
- **월드**: **스테이지형** — 평소 단계별 스테이지 자동사냥 진행(챕터 1~6, 일반 몬스터 → 선공 네임드 → 챕터 보스), 보스전 · 혈맹전 · PvP 구역은 별도 입장
- **마을 광장(Town)**: 캐릭터 슬롯에서 `[게임 입장 ▶]` → 3200×3200(1600×1600 맵 PNG 2× NEAREST) 픽셀 아트 광장을 돌아다니는 0.7× SD 도트 캐릭터 · 룬 석조 아치·소용돌이 보텍스·회전 룬 링의 고퀄리티 사냥터 포탈 · NPC 4명(잡화상인 · 대장장이 · 거래소 관리인 · 사냥터 포탈) · **가짜 AI 모험가 없음 — Supabase 프레즌스로 동기화된 실제 접속자만 표시**(닉네임 · 직업 · 성별 · 헤어 · 레벨 · PK 상태 그대로, 위치는 부드럽게 보간) · 가상 조이스틱 · 하단 채팅/말풍선 · 상단 HUD(컴팩트 캐릭터 배지 + `☰ 메뉴`) · 탭형 통합 메뉴 모달(🎒 가방 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정) · **1:1 거래**(골드 입력 · 아이템 올리기 · 잠금 · 거래 확정으로 실제 교환)
- **사냥터(슬라임 서식지)**: 마을 사냥터 포탈 → **사냥터 전체 지도(챕터 1~6 × 2구역 = 12개 구역)** → 오픈 구역 `🌿 슬라임 서식지` 선택 → **슬라임 서식지 1·2·3**(시안 필드 포탈로 1⇄2⇄3 이동, 서식지 1·3은 마을 귀환 포탈) · 2x 도트 슬라임 5종(진화 계보: 초록 → 뿔·독 → 날개 → 네임드 왕슬라임) · 터치/`⚔️ 공격` 자동 타겟팅(빨간 링) · 자동 접근 · **직업별 기본 공격**(워리어/노비스 근접 검 125px · 1.2초에 1회, 레인저 활+화살 투사체 360px · 1.7초에 1회, 메이지 매직미사일 투사체 360px · 2.2초에 1회 — 간격이 긴 직업일수록 한 방이 무겁고 DPS는 동일)와 **공격 모션**(검 휘두름 · 활 겨눔/시위 · 지팡이 시전) · 전투(공격력 = 주 스탯×1.6 + 장비 보너스 — 레벨 영향 없음 · 데미지 숫자 · 크리티컬 · 반격 · EXP/골드/드랍/레벨업/도감) · 일반 몬스터 **4배 스폰**(서식지 1 28 · 2 32 · 3 25마리 = 4× + 네임드 1) · `🤖 자동사냥` 토글 · 멀티터치(조이스틱+둘째 손가락 버튼/포탈) · EXP 바 · 몬스터 도감 탭 · 나머지 9개 구역은 `준비 중`(잠금) · 사냥터 배경은 1600×1600 고해상도(프리-3x) — 마을 광장만 3배 레트로 도트, 캐릭터·몬스터는 2x 도트 유지 · **사냥터 PK는 같은 서식지에 접속 중인 실제 플레이어만 상대로 가능**(가짜 AI 라이벌 없음 · 터치 선택 → 재터치 PK 10% 피해 → 처치 시 빨간 닉네임 1시간·EXP -30% / 빨간 상태로 사망 시 갈색 1시간·EXP -50%)

## 기술 스택 · 빌드

- **엔진**: Godot 4.3 (GDScript, Mobile 렌더러, 세로형 720×1280)
- **빌드**: GitHub Actions Android 클라우드 빌드 → `.apk`(테스트 설치용) / `.aab`(Google Play 제출용)
- **CI**: [`.github/workflows/build-android.yml`](.github/workflows/build-android.yml) — `main` 브랜치에 푸시할 때마다 Godot 4.3 + Android SDK(34) + JDK 17 로 디버그 APK 를 빌드하고 아티팩트 `KINGrpg-android-debug-apk` 로 업로드
- **패키지명**: `com.kimwongyu.kingrpg`

## 프로젝트 구조

| 경로 | 설명 |
| --- | --- |
| `project.godot` | Godot 4.3 프로젝트 설정 (세로형 720×1280, `canvas_items`/`expand`, Android 세로 고정, Mobile 렌더러) |
| `scenes/Title.tscn` | 타이틀(로그인) 화면 — `☁️ 계정 로그인 (클라우드 저장)`(아이디·비밀번호 로그인/자동가입 패널) / `게스트로 시작 (저장 안 됨)`(저장 안 됨 확인 후 진입) |
| `scripts/Title.gd` | 타이틀 클라우드 로그인 패널 · 아이디/비밀번호 검증 · 최근 아이디 자동 입력 · 오류 안내 · 게스트 확인 다이얼로그 · 로그인 성공 시 캐릭터 화면 전환 |
| `scripts/CloudSave.gd` | Supabase RPC(`kingrpg_login_or_register` · `kingrpg_save_data`) 호출 · **온라인 접속자 프레즌스 동기화**(`upsert_online_presence` → `kingrpg_upsert_presence`, 1.2초 스로틀·맵 변경/채팅 즉시 · `fetch_online_players` → `kingrpg_get_online_players` 같은 맵·15초 이내·자기 제외 · `remove_online_presence` → `kingrpg_remove_presence` · SQL 미설치 404 는 조용히 무시) · **Supabase Realtime WebSocket(Phoenix Channel v1) 0.1초 동기화** — `wss://…/realtime/v1/websocket?apikey=…&vsn=1.0.0` · 맵 토픽 `realtime:kingrpg:<map_id>` `phx_join`/`phx_leave`/25초 `heartbeat` · `presence track` · `broadcast` `move`(0.1초 스로틀)·`chat`·`pk_hit`·`leave` · `presence_state`/`presence_diff` 파싱 · 끊김 시 백오프 재연결 + HTTP 폴링 폴백 · 실시간 중 HTTP 업서트는 10초 백업 · SHA-256 비밀번호 해시 · 저장 재시도 · 마지막 아이디/로컬 백업 파일 관리 |
| `scripts/GameSession.gd` | 자동 로드 세션 상태 — 로그인 모드(게스트/클라우드) · 계정 식별자/해시 · 캐릭터 슬롯 3칸(닉네임 · 성별 · 헤어 스타일 · 헤어 색상 · 직업 · 스탯) · 슬롯 삭제 · 세이브 export/import · 자동 클라우드 동기화 · 6대 스탯 기본값 · 활성 캐릭터/마을 데이터(레벨 · HP/MP · 골드 · 가방 · 9칸 장비 · 아이템 정의 · 잡화상인 구매 · 실제 접속자 거래 프로필 `register_online_player` · 1:1 거래 `execute_trade`) · PK 페널티(빨강/갈색) |
| `scenes/Main.tscn` | 캐릭터 화면 — 캐릭터 슬롯 3칸 선택(닉네임 · 직업 · 성별 표시 + `[캐릭터 삭제]` 확인 다이얼로그) + `[캐릭터 생성]` → 닉네임 입력 · 성별(남성/여성) · 성별별 헤어 스타일 4종 · 헤어 색상 3종 · 직업 선택(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이) + 메이플스토리풍 2등신 SD 도트 스프라이트 미리보기 + 초기 스탯 분배(+/- · 초기화) + 게스트 모드 배지 + `[게임 입장 ▶]` · `타이틀로` 버튼 |
| `scripts/Main.gd` | 슬롯 선택 · 닉네임 검증 · 성별/헤어 미리보기 · 직업 프리뷰 · 초기 스탯 분배 · 캐릭터 생성 · 슬롯 삭제(확인 다이얼로그) · `[게임 입장 ▶]` → `GameSession.enter_game` 후 마을 광장(Town)으로 이동 · 타이틀 복귀 처리 |
| `scenes/Town.tscn` | 마을 광장 씬 — 1600×1600 광장 배경(`MapSprite` 2× 스케일 = 3200×3200 월드), `Camera2D`(경계 0~3200), `Actors/PlayerActor`, `HUD` 캔버스 레이어 (HUD·모달 UI는 `Town.gd` 가 구성) |
| `scenes/HuntingGround.tscn` | 사냥터 씬(슬라임 서식지 1·2·3 공용) — `MapSprite`(구역별 `hunting_field_N.png` 로 교체, 2× 스케일 = 3200×3200 월드), `Camera2D`(경계 0~3200), `Actors/PlayerActor`, `HUD` 캔버스 레이어 |
| `scripts/HuntingGround.gd` | 사냥터 로직(`Town.gd` 상속) — 구역 데이터(맵·충돌·필드 포탈·몬스터 홈) · 몬스터 AI(배회 · 피격 어그로 · 추격/반격 · 리스폰) · 타겟팅/공격/자동 접근(조이스틱 취소) · `🤖 자동사냥` · EXP 바 · 슬라임 도감 탭 · 사냥터 안내 탭 · 필드 포탈 페이드 이동 · 기절 시 마을 귀환 · 처치 EXP/골드/드랍/도감/레벨업 · **프레즌스 실제 접속자 라이벌(구역별 `hunt_<zone>`, 보간 이동 · PK 10% 피해 · 빨강/갈색 페널티)** |
| `scripts/HuntingFx.gd` | 사냥터 전투 연출 — 플로팅 데미지 숫자(크리티컬 `N!`), 타격 스파크, 참격 아크, 직업별 원거리 투사체(회전 픽셀 화살 · 꼬리 달린 매직미사일)와 명중 버스트 |
| `assets/maps/hunting_field_1.png` · `_2.png` · `_3.png` (+ `hunting_pig_1~3` · `hunting_boar_1~3`) | 1600×1600 고해상도(프리-3x 크리스프) 사냥터 맵 9종 — ① 이끼 숲 입구·연못 ② 안개 습지대·개울/다리 ③ 지하 동굴 거대 연못 ④ 초원 돼지우리 ⑤ 과수원 진흙 목욕탕 ⑥ 황금 돼지 왕의 마당 ⑦ 흙먼지 벌판 ⑧ 바위 협곡 ⑨ 숲속 멧돼지 소굴 (마을 광장만 3배 레트로 도트 유지) |
| `assets/sprites/monsters/` | 2x 도트 몬스터 스프라이트(64×64 논리 격자 → 128×128 PNG): `monster_slime_green`(기본) · `monster_slime_horn`·`monster_slime_poison`(진화 1) · `monster_slime_wing`(진화 2) · `monster_slime_king`(네임드 왕슬라임) + 추후 구역용 `monster_bat`·`monster_boar` |
| `scripts/Town.gd` | 마을 광장 로직 — 이동/충돌(8방향 · 풀 스피드 무상태 이동, 입력 0이면 그 즉시 정지, 1픽셀 스냅 · 걸을 수 있는 광장 영역 · 분수대/천막/대장간 장애물) · 카메라 즉시 추적(스무딩 없음) · NPC 4명 대화(잡화상인 구매 · 대장장이 강화 미리보기 · 거래소 미리보기 · 사냥터 포탈 안내) · **온라인 접속자 프레즌스 동기화**(`_apply_online_players` → `_other_players` · 실제 접속자 외형/닉네임 색/위치 보간 · 가짜 AI 모험가 없음) · 가상 조이스틱 · 상단 HUD · 하단 채팅(말풍선) · 탭형 통합 메뉴 모달(🎒 가방/장비 9칸 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정) · 다른 모험가 메뉴 · 1:1 거래 모달(골드 입력 · 아이템 올리기 · 잠금 · 거래 확정) |
| `scripts/TownActor.gd` | 마을 캐릭터(플레이어 · NPC · 다른 모험가) + 사냥터 몬스터 렌더링 — 기본 바디 + 헤어 오버레이 틴트 SD 스프라이트 레이어(`TEXTURE_FILTER_NEAREST`) · 좌우 반전 · 걷기 바운스 · 직업별 공격 모션(`play_attack_motion`: 검 휘두름/활 시위/지팡이 시전) · 0.7× 스케일 · 그림자 · 이름표 · 말풍선 · 고퀄리티 픽셀 포탈 그래픽(석조 룬 아치·소용돌이 보텍스·회전 룬 링·상승 입자·알약 라벨) · 몬스터(2x 도트 스프라이트 · 둥둥 숨쉬기 · 피격 플래시 · 사망 연출 · 이름표/HP 바 · 네임드 금테/오라) |
| `scripts/VirtualJoystick.gd` | 왼쪽 아래 사분면 가상 조이스틱 — 터치한 지점이 중심이 되고, 데드존(0.30) 밖 드래그를 8방향 · 풀 스피드 단위 벡터로 스냅해 `direction` 으로 전달(손을 떼면 즉시 0, 영역 밖 해제 · 포커스 아웃 · 모달 열림 시 `reset()`) |
| `scripts/CharacterPortrait.gd` | HUD 캐릭터 배지 · 가방/장비 모달 가운데 초상화용 SD 스프라이트(기본 바디 + 헤어 오버레이 틴트) |
| `assets/maps/town_plaza.png` | 1600×1600 픽셀 아트 마을 광장 배경 (3배 레트로 도트 유지 · 분수대 · 북쪽 성문 · 천막 상점 · 대장간 · 게시판 · 남쪽 계단) |
| `scripts/CharacterPreview.gd` | 캐릭터 미리보기 — 클래식 메이플스토리(오즈)·아이모 레퍼런스풍 2등신 SD 도트 스프라이트(128×128 · 1px=1도트 논리 픽셀 아트 · 1px 순수 검정 외곽선 · 머리 56~60% 비율) 합성(기본 바디 + 헤어 오버레이 틴트 레이어) · `TEXTURE_FILTER_NEAREST` 정수배 확대 · 직업별 후광/대기 모션 |
| `assets/sprites/` | 128×128 PNG 스프라이트(128×128 논리 픽셀 · 1px 검정 외곽선 · 2~3톤 셀 셰이딩) — 기본 바디 8종(노비스 · 워리어 · 레인저 · 메이지 × 남/여, 전부 같은 우측 방향으로 통일) + 헤어 오버레이 8종(남성 4 · 여성 4, 선택 색상으로 틴트 · 같은 성별의 모든 바디가 머리·얼굴 픽셀을 공유해 딱 맞음) |
| `export_presets.cfg` | Android 내보내기 프리셋 (`build/KINGrpg.apk`, `com.kimwongyu.kingrpg`, arm64-v8a + armeabi-v7a) — CI 가 쓰므로 반드시 커밋 |
| `icon.svg` | 임시 앱 아이콘 |
| `docs/GDD.md` | 게임 기획서 |
| `supabase/online_presence.sql` | Supabase SQL Editor 에서 한 번 실행하는 **온라인 접속자(presence) 마이그레이션** — `kingrpg_presence` 테이블 + `kingrpg_upsert_presence` · `kingrpg_get_online_players`(같은 맵 · 15초 이내 · 자기 제외) · `kingrpg_remove_presence` RPC(anon/authenticated 실행 권한). 미실행 시 앱은 404 를 조용히 무시하고 아무 봇도 표시하지 않는다 |
| `tests/test_character_creation_touch.gd` | 헤드리스 터치 회귀 테스트 — 720×1280 화면에서 실제 `InputEventScreenTouch` 탭으로 슬롯 선택 → 캐릭터 생성 화면의 모든 버튼/입력칸이 눌리는지 검증 |
| `tests/test_town_scene.gd` | 헤드리스 마을 광장 통합 테스트 — `[게임 입장 ▶]` → Town 전환 · SD 스프라이트 레이어 · 이동/충돌/좌우 반전/카메라 고정 · 즉시 정지/즉시 방향 전환/8방향 스냅/데드존 조작감 · 가상 조이스틱 · 채팅/말풍선 · NPC 4명 · **가짜 AI 모험가 0명 · `_apply_online_players`로 주입한 실제 접속자 외형/닉네임 색/위치 보간** · **실시간(WebSocket) 마을 동기화(presence_diff join/leave · broadcast move · chat 말풍선 · 안전 지대 pk_hit 무시)** · `☰ 메뉴` 통합 메뉴 모달(🎒 가방 9칸 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정 탭 전환 · 닫기/멀티터치) · 다른 모험가 메뉴 · 1:1 거래 실제 교환 검증 |
| `tests/test_cloud_save.gd` | 헤드리스 클라우드 저장/로그인 테스트 — 3슬롯 export/import 왕복 · SHA-256 해시/입력 검증 · 게스트 저장 차단 · 타이틀 로그인 패널 검증 · 자동 저장 요청 · 계정/저장 상태 HUD · **온라인 접속자 프레즌스 RPC(업서트 · 스로틀 · 조회 정규화 · 제거)** · **Supabase Realtime WebSocket(WS URL · 토픽 · phx_join/heartbeat/presence track/broadcast move·chat·pk_hit·leave 프레임 · phx_reply ok 후 track+move · presence_state/presence_diff joins·leaves · 0.1초 이동 스로틀 · 맵 전환 phx_leave→phx_join · Town 실시간/폴백/10초 백업 통합)** |
| `tests/test_hunting_ground.gd` | 헤드리스 사냥터 통합 테스트 — 마을 포탈 → 사냥터 지도(12구역, 잠금 9) → 슬라임/돼지/멧돼지 서식지 9맵 입장 · 포탈 이동/상태 유지 · 몬스터 13종 스프라이트(2x 도트·실루엣 차이) · 배회/반격/리스폰 · 터치 타겟팅/멀티터치/공격 자동 접근/취소 · 직업별 원거리 공격·공격 간격(1.2/1.7/2.2초)·공격 모션 · 3200×3200 맵·0.7× 스케일 · 9맵 1600×1600 크리스프 배경(3x 도트 아님) · 구역별 4배 스폰(28/32/25) 균등 배치·네임드 1마리 · 레벨업 최대 HP/MP 직업 배율 확률 성장(HP: 전사·노비스 1.3×·궁수 1.0×·법사 0.7× / MP: 전사·노비스 0.7×·궁수 1.0×·법사 1.3× · ±1 25%/50%/25% · 소수점 누적, 스탯·공격력 불변) · 〈아이모〉 2배속 EXP 곡선·처치 수 밴드 · EXP·골드·드랍·도감 · 자동사냥 · HUD/메뉴/도감 · 기절 귀환 · **PK(가짜 AI 라이벌 0명 · `_apply_online_players` 실제 접속자 라이벌의 외형/레벨/닉네임 색/위치 보간 · 터치 공격 · PK 피해 10% · 빨강/갈색 닉네임 페널티 -30%/-50% · 만료 · JSON 왕복)** · **실시간(WebSocket) PK·채팅 연동(pk_hit 브로드캐스트 · 피격/사망 페널티 · 라이벌 말풍선 · move 즉시 갱신)** |

## 빌드 · 실행 방법

### GitHub Actions (권장)

`main` 에 푸시하거나 Actions 탭에서 **Build Android APK** 워크플로를 수동 실행(`workflow_dispatch`)하면 됩니다.
빌드가 끝나면 실행 결과의 **Artifacts** 에서 `KINGrpg-android-debug-apk` (`KINGrpg.apk`)를 내려받아 Android 기기에 설치할 수 있습니다.

### 로컬 (선택)

Godot 4.3 에디터와 Android SDK(플랫폼 34, build-tools 34.0.0), JDK 17 이 필요합니다.

```bash
# 프로젝트 열기 / 실행
godot --path . --editor

# 디버그 APK 내보내기 (에디터 설정에 Android SDK 경로 · 디버그 키스토어 필요)
godot --headless --path . --import
godot --headless --path . --export-debug "Android" build/KINGrpg.apk

# 캐릭터 생성 화면 터치 회귀 테스트 (헤드리스)
godot --headless --path . -s tests/test_character_creation_touch.gd

# 마을 광장(Town) 통합 테스트 (헤드리스)
godot --headless --path . -s tests/test_town_scene.gd

# 사냥터(슬라임 서식지 1·2·3) 통합 테스트 (헤드리스)
godot --headless --path . -s tests/test_hunting_ground.gd

# 클라우드 저장·계정 로그인 테스트 (헤드리스)
godot --headless --path . -s tests/test_cloud_save.gd
```

## 문서

- [docs/GDD.md](docs/GDD.md) — 초기 게임 기획서 (확정된 시스템 정리)

## 저장소 상태

- Godot 4.3 프로젝트 골격과 Android APK 자동 빌드 파이프라인이 동작하는 상태입니다.
- 현재 타이틀(로그인) → 캐릭터 슬롯 3칸 → 캐릭터 생성 → `[게임 입장 ▶]` **마을 광장(Town)** → 사냥터 포탈 → **사냥터 전체 지도(12구역)** → **슬라임 서식지 1·2·3** 사냥(전투 · 자동사냥 · EXP/레벨업 · 골드 · 슬라임 젤리 드랍 · 도감)까지 구현된 상태입니다. 멧돼지·해골·도마뱀 서식지와 나머지 8개 구역은 지도에 `준비 중`(잠금)으로 표시되어 있습니다. 이후 장비 파밍/강화 · 펫 · 도감 보상 · 거래소 · 시간제 멀티를 개발합니다.
- 클라우드 계정 로그인은 Supabase RPC 기반으로 아이디·비밀번호(SHA-256 해시)를 사용해 자동가입/로그인하고, 3개 캐릭터 슬롯의 장비·가방·골드·스탯을 계정에 저장합니다. 게스트 모드는 데이터를 저장하지 않습니다.
- 다른 실제 접속자 표시(presence)는 Supabase SQL Editor 에서 `supabase/online_presence.sql` 을 한 번 실행하면 켜집니다. 실행 전에는 `kingrpg_upsert_presence` 등 RPC 가 없어 404 를 조용히 무시하고 아무도 표시하지 않습니다(가짜 AI 모험가 없음). 게스트는 계정이 없으므로 다른 유저에게 보이지 않습니다.
- 같은 맵 실제 접속자와의 이동 · 채팅 · PK 는 **Supabase Realtime WebSocket(Phoenix Channel v1)** 으로 0.1초 실시간 동기화됩니다 — 맵 토픽 `realtime:kingrpg:<map_id>` 에 `phx_join` → 100ms 스로틀 `broadcast move` · `chat`(말풍선 + 채팅 로그) · `pk_hit`(사냥터 PvP 피해) · `leave`(맵 전환 · 로그아웃 즉시 퇴장) · `presence_state`/`presence_diff`(joins · leaves) · 25초 heartbeat. 맵 전환 시 옛 토픽 `phx_leave` 후 새 토픽 `phx_join`, WebSocket 이 끊기면 자동 재연결하는 동안 기존 HTTP 프레즌스(1.5초 폴링)로 폴백하고, 실시간 연결 중 HTTP 업서트는 10초 백업으로만 보냅니다.
