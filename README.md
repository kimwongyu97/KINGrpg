# KINGrpg

모바일 세로형 2D 픽셀 RPG — 〈아이모〉 감성에 〈혈맹 키우기〉식 **싱글 자동사냥/방치 + 시간제 멀티 하이브리드** 구조를 더한 게임입니다.

## 한눈에 보기

- **장르**: 모바일 세로형 2D 픽셀 RPG (Android 우선, Google Play 출시 목표)
- **구조**: 평소엔 싱글 자동사냥·방치로 서버비를 아끼고, 정해진 시간/전용 구역 입장으로만 멀티(보스전 · 혈맹전 · 진영전 PK)
- **계정 · 로그인**: 타이틀 화면에서 **☁️ 클라우드 계정 로그인/자동가입(Supabase 저장)** / **게스트 로그인(데이터 저장 없음 · 체험용)** 선택 · 계정당 **캐릭터 슬롯 3칸** · 캐릭터·장비·가방·골드·스탯을 계정에 보관
- **직업**: 워리어(검) · 레인저(활) · 메이지(지팡이/불마법) 3직업
- **성장**: 6대 스탯(힘 STR · 체력 VIT · 지능 INT · 민첩 DEX · 마나 WIS/MP · 행운 LUK)은 **7/7/7/7/7/7** 에서 시작 + 캐릭터 생성 시 초기 자유 포인트 10pt 직접 분배 → **레벨업은 최대 HP·MP만 (스탯 × 직업 배율) ±1(25%/50%/25%) 확률 상승(소수점 누적 · HP/MP 완전 회복) — HP 배율: 전사·노비스 1.3× · 궁수 1.0× · 법사 0.7× / MP 배율: 전사·노비스 0.7× · 궁수 1.0× · 법사 1.3× · 스탯·공격력은 오르지 않음** → Lv.50 전까지 장비 의존 성장 → Lv.50 이후 누적 레벨 성장 시 스탯 직접 분배
- **장비 (v13 9칸)**: **무기 · 보조(전사 방패 / 궁수 화살통 / 법사 보주) · 투구 · 갑옷 · 장갑 · 신발 · 반지 · 목걸이 · 벨트** 9칸 · 직업 제한 · **요구 레벨 단계 5·10·20·30·40·48**(시작 장비 Lv.1) · **5등급 색 아키텍처** — normal(상점·기본, 흰색) · uncommon(몬스터 드랍, 초록) · rare(파랑) · unique(보라) · legendary(검붉은색). **현재 콘텐츠 범위(v13)**: 상점용 normal(Lv.1·5) + 드랍용 uncommon(Lv.10, 13종)만 카탈로그·드랍에 존재(희귀·유니크·전설은 색·아이콘·헬퍼만 준비) · **상점은 소모품과 Lv.1·5 기본 장비(normal)만 판매**하고 Lv.10 uncommon 드랍 장비는 사냥터 몬스터·네임드 보스 드랍 전용(상점 장비는 같은 부위·렙제 이상 드랍 장비보다 성능이 낮음) · 가방 아이템 구매가 50% 판매 · **대장장이 강화** — 무기 `+1~+6 100% · +7 30% · +8 15% · +9 이상 10%`, 방어구(투구·갑옷·장갑·신발·벨트·보조·반지·목걸이) `+1~+4 100% · +5 30% · +6 15% · +7 이상 10% 고정`, 안전 구간 초과 실패 시 장비 파괴(증발) · **TWOM 강화 스케일링** — 무기(전사/궁수) `0~6강 +11%/강 · 7강+ +22%/강`, 법사 지팡이 티어별 `14~23%/강`(7강+ 2배), 방어구 `1~4강 +max(1, base×0.10)/강 · 5강+ +max(1, base×0.20)/강` 누적 후 `int(floor)` · 몬스터 피해 `int(총 방어력/5)` 감소 · 무기 `공격 범위 min~max` 표시 · **장신구 화염저항(fire_res)** — 반지·목걸이·벨트에 `+3~+8`(스탯 탭·정보 패널 표시) · **법사 PK는 상대 방어력 무시, 대상 화염저항%만큼만 감소(최대 75%)**
- **장비 (v14 업데이트)**: **6개 전투 부위(무기 · 보조 · 투구 · 갑옷 · 장갑 · 신발)를 직업 전용**으로 정리(다른 직업은 `이 직업(…)은 착용할 수 없습니다.`) · **상점 normal 장비를 Lv.1·5·10·20·30·40·48 7티어 전 구간(6부위 × 3직업 = 126종)** 으로 확장(같은 티어의 uncommon 드랍 장비보다 항상 약함 · 상점은 내 직업 장비만 표시) · **보스 전용 uncommon(고급) 드랍** — `왕슬라임` Lv.5, `황금 돼지` Lv.5+Lv.10, `대왕 멧돼지` Lv.10(36종 · 잡몹은 재료/물약만 · 모든 드랍에서 장신구 제거) · **반지 · 목걸이 · 벨트는 제작 전용** — 대장장이 `[💍 제작]` 탭(`CRAFT_RECIPES` · `craft_item()`)에서 사냥터 몬스터 재료(슬라임 젤리 · 뿔슬라임 파편 · 왕슬라임 핵 · 분홍 돼지 가죽 · 황금 돼지 송곳니 · 멧돼지 어금니 · 대왕 멧돼지 철갑 등) + 골드로 normal/uncommon 장신구 9종 제작 · **티어별 캐릭터 장비 외형** — 착용한 무기·보조·투구·갑옷의 req_level로 외형 티어(0: Lv.1~5 허름 → 1: Lv.10 → 2: Lv.20 → 3: Lv.30+ 황금·오라)를 정해 TownActor · CharacterPreview · CharacterPortrait(9칸 장비 초상화)의 128×128 스프라이트 위에 픽셀 오버레이를 직접 그리고, 프레즌스 `char_data.equip_visual`로 실제 접속자에게도 동기화 · **일러스트 월드맵** — `FieldMapModal`을 `assets/maps/world_map.png` 일러스트 지도 + 구역 핀(`FIELD_REGIONS.map_pos`) + 열린 구역 1·2·3 서브존 퀵 칩 UI로 재설계(잠금 구역 `🔒 Lv.X~Y (준비 중)`)
- **장비 (v15 업데이트)**: **맨손 · 속옷 기본 바디** — 플레이어 기본 바디를 `base_male_underwear`(맨가슴 · 흰 사각팬티 · 맨손) / `base_female_underwear`(흰 캐미솔 · 흰 삼각팬티 · 맨손) 2종으로 교체(머리 · 얼굴은 기존과 픽셀 단위 동일해 헤어 8종 × 3색이 그대로 밀착) · **AI 도트 장비 PNG 레이어 96장** — v14 의 `draw_rect` 사각형 장비 오버레이를 전면 삭제하고 `assets/sprites/equip/equip_<slot>_<class>_t<tier>_<gender>.png`(갑옷 · 투구 · 보조 · 무기 × 워리어/레인저/메이지 × 4티어 × 남/여 · 128×128 · 64×64 논리 도트 2×2 블록)를 `Texture2D` 로 합성(기본 바디 → 헤어 → 갑옷 → 투구 → 보조 → 무기) · **무기를 빼면 맨손, 갑옷을 빼면 속옷 기본 바디**가 그대로 보이고, 투구 · 보조 · 무기는 장착한 경우에만 그린다 · `TownActor` · `CharacterPreview` · `CharacterPortrait` · 프레즌스 `equip_visual` 모두 동일 합성 · NPC · 포탈은 기존 직업 옷차림 바디 유지
- **펫**: 6등급(일반·레어·고급·에픽·유니크·전설) — 자동 루팅 · 공격속도 · 확률 ×3 일격
- **장비 (v16 업데이트)**: **보조(방패 · 화살통 · 보주) 제작 전용** — 상점과 기존 보스 드랍(왕슬라임 · 황금 돼지 · 대왕 멧돼지)에서 보조를 전부 제거하고, 대장장이 `[⚒ 강화] / [💍 제작]` 탭에서 Lv.1·5·10·20 보조 12종(normal) + 보스 재료 고급 보조 6종(uncommon: 단단한 강철 방패·탄력 있는 화살통·빛나는 수정 보주·철제 카이트 실드·깃털 화살통·마력 수정 보주)을 제작한다. 새 캐릭터는 보조 없이 시작하며 Lv.1 보조(나무 방패 등)는 슬라임 젤리 4개 + 100 G 로 바로 제작할 수 있다. · **상점은 소모품 + Lv.1·5·10·20 normal 5부위(무기·투구·갑옷·장갑·신발 × 3직업 = 60종)만 판매** — Lv.30·40·48 장비와 보조·장신구는 상점에서 사라졌다. · **Lv.30·40 장비는 사냥터 제작상인(`제작상인`)에게서 제작** — `CRAFT_RECIPES` 에 `crafter_tier`(`"town"` · `"field_30"` · `"field_40"`) / `region_level` 태그를 붙여 Lv.30·40 6부위 × 3직업 = 36레시피(30제 18 + 40제 18)를 추가. `HuntingGround.gd` 는 지역 레벨 30 이상 구역에 `30제 제작상인`, 40 이상 구역에 `40제 제작상인` NPC 를 출현시키고 `[💬 대화하기]`/터치로 `FieldCrafterModal`(그 등급의 레시피만 표시 · 제작 · 재료/골드 소모)을 연다. 마을 대장장이는 `via_tier="town"` 만, 사냥터 제작상인은 해당 등급만 제작할 수 있어 서로의 레시피를 거부한다. · **Lv.48 장비 18종은 11~12구역(천공 신전 · 최종 결전장) 보스 전용 드랍** — 상점 미판매 · 제작 불가, `GameSession.FIELD_48_BOSS_DROPS`(각 12%)를 두 구역 `FIELD_REGIONS[...].boss_drops` 와 `HuntingGround.region_boss_drop_table(11/12)` 에 연결(다른 구역 0). 월드맵 `FieldMapModal` 핀 툴팁과 잠금 안내가 아직 안 열린 구역에서도 `Lv.30 제작상인` · `Lv.40 제작상인` · `Lv.48 보스 전용 드랍` 위치를 미리 보여 준다
- **터치 스크롤 (v16 수정)**: **Android 실제 기기에서 모달 `ScrollContainer` 가 스크롤되지 않던 문제 수정** — 자식 버튼이 `MOUSE_FILTER_STOP` 으로 터치 드래그를 삼키던 것이 원인이었다. `Town.gd` 공용 `_setup_touch_scroll(scroll)` (가로 DISABLED · 세로 AUTO · `follow_focus=false` · ScrollContainer 와 내부 컨테이너/버튼 `MOUSE_FILTER_PASS`) + `_input()` 에서 `InputEventScreenDrag` 를 직접 받아 `scroll_vertical` 을 굴리고(`8px` 임계값), 드래그 중에는 자식 버튼을 잠시 비활성화해 오클릭(오제작 · 오구매 · 오선택)을 막는다. 메뉴(가방 `BagScroll` · 스탯 `StatsScroll` · 도감 `TownCodexScroll`/`CodexScroll` · 안내·설정 `GuideScroll`) · 잡화상인/대장장이/거래소 `NpcDialogScroll` · `TradePickerScroll` · `FieldCrafterScroll` 전부에 적용`
- **도감**: 장비·몬스터 도감 등록으로 영구 스탯 획득
- **월드**: **스테이지형** — 평소 단계별 스테이지 자동사냥 진행(챕터 1~6, 일반 몬스터 → 선공 네임드 → 챕터 보스), 보스전 · 혈맹전 · PvP 구역은 별도 입장
- **마을 광장(Town)**: 캐릭터 슬롯에서 `[게임 입장 ▶]` → 3200×3200(1600×1600 맵 PNG 2× NEAREST) 픽셀 아트 광장을 돌아다니는 0.7× SD 도트 캐릭터 · 룬 석조 아치·소용돌이 보텍스·회전 룬 링의 고퀄리티 사냥터 포탈 · NPC 4명(잡화상인 — 물약·Lv.1/5 기본 장비 판매 + 가방 아이템 50% 판매 · 대장장이 — 실제 강화(성공률·증발 경고·TWOM 스케일링) · 거래소 관리인 · 사냥터 포탈) · **스탯 탭에 6대 스탯 + 화염저항** · **가짜 AI 모험가 없음 — Supabase 프레즌스로 동기화된 실제 접속자만 표시**(닉네임 · 직업 · 성별 · 헤어 · 레벨 · PK 상태 그대로, 위치는 부드럽게 보간) · 가상 조이스틱 · 하단 채팅/말풍선 · 상단 HUD(컴팩트 캐릭터 배지 + `☰ 메뉴`) · 탭형 통합 메뉴 모달(🎒 가방 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정) · **1:1 거래**(골드 입력 · 아이템 올리기 · 잠금 · 거래 확정으로 실제 교환)
- **사냥터**: 마을 사냥터 포탈 → **사냥터 전체 지도(챕터 1~6 × 2구역 = 12개 구역)** — 오픈 3구역: `🌿 슬라임 서식지 (Lv.1~5)` · `🐖 돼지 서식지 (Lv.5~10)` · `🐗 멧돼지 서식지 (Lv.10~15)` (잠금: 해골 Lv.15~20 · 도마뱀 Lv.20~25 · ??? Lv.25~50) → **슬라임 서식지 1·2·3**(시안 필드 포탈로 1⇄2⇄3 이동, 서식지 1·3은 마을 귀환 포탈) · 몬스터 HP/EXP/골드 5레벨 단계 개편(슬라임 Lv.1~5 · 돼지 Lv.5~10 · 멧돼지 Lv.10~15, 네임드 포함) · 2x 도트 슬라임 5종(진화 계보: 초록 → 뿔·독 → 날개 → 네임드 왕슬라임) · 터치/`⚔️ 공격` 자동 타겟팅(빨간 링) · 자동 접근 · **직업별 기본 공격**(워리어/노비스 근접 검 125px · 1.2초에 1회, 레인저 활+화살 투사체 360px · 1.7초에 1회, 메이지 매직미사일 투사체 360px · 2.2초에 1회 — 간격이 긴 직업일수록 한 방이 무겁고 DPS는 동일)와 **공격 모션**(검 휘두름 · 활 겨눔/시위 · 지팡이 시전) · 전투(공격력 = 주 스탯×1.6 + 장비 보너스 — 레벨 영향 없음 · 데미지 숫자 · 크리티컬 · 반격 · EXP/골드/드랍/레벨업/도감) · 일반 몬스터 **4배 스폰**(서식지 1 28 · 2 32 · 3 25마리 = 4× + 네임드 1) · `🤖 자동사냥` 토글 · 멀티터치(조이스틱+둘째 손가락 버튼/포탈) · EXP 바 · 몬스터 도감 탭 · 나머지 9개 구역은 `준비 중`(잠금) · 사냥터 배경은 1600×1600 고해상도(프리-3x) — 마을 광장만 3배 레트로 도트, 캐릭터·몬스터는 2x 도트 유지 · **사냥터 PK는 같은 서식지에 접속 중인 실제 플레이어만 상대로 가능**(가짜 AI 라이벌 없음 · 터치 선택 → 재터치 PK 10% 피해 → 처치 시 빨간 닉네임 1시간·EXP -30% / 빨간 상태로 사망 시 갈색 1시간·EXP -50%)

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
| `scripts/GameSession.gd` | 자동 로드 세션 상태 — 로그인 모드(게스트/클라우드) · 계정 식별자/해시 · 캐릭터 슬롯 3칸(닉네임 · 성별 · 헤어 스타일 · 헤어 색상 · 직업 · 스탯) · 슬롯 삭제 · 세이브 export/import · 자동 클라우드 동기화 · 6대 스탯 기본값 · 활성 캐릭터/마을 데이터(레벨 · HP/MP · 골드 · 가방 · **9칸 장비(무기·보조·투구·갑옷·장갑·신발·반지·목걸이·벨트)** · 장비 카탈로그(현재 normal Lv.1·5 + uncommon Lv.10 13종 · `req_level` · `bonus` · 장신구 `fire_res` · 5등급 색/라벨 아키텍처) · 잡화상인 구매/판매 · 대장장이 강화 확률표(`enhancement_success_rate` · `enhance_item`) · TWOM 스케일링(`enhancement_bonus_percent` · `armor_enhanced_stat`) · `character_fire_resistance` · `calculate_pk_damage`(법사 방어 무시 · 화염저항) · 옛 세이브 마이그레이션 · 실제 접속자 거래 프로필 `register_online_player` · 1:1 거래 `execute_trade`) · PK 페널티(빨강/갈색) |
| `scenes/Main.tscn` | 캐릭터 화면 — 캐릭터 슬롯 3칸 선택(닉네임 · 직업 · 성별 표시 + `[캐릭터 삭제]` 확인 다이얼로그) + `[캐릭터 생성]` → 닉네임 입력 · 성별(남성/여성) · 성별별 헤어 스타일 4종 · 헤어 색상 3종 · 직업 선택(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이) + 메이플스토리풍 2등신 SD 도트 스프라이트 미리보기 + 초기 스탯 분배(+/- · 초기화) + 게스트 모드 배지 + `[게임 입장 ▶]` · `타이틀로` 버튼 |
| `scripts/Main.gd` | 슬롯 선택 · 닉네임 검증 · 성별/헤어 미리보기 · 직업 프리뷰 · 초기 스탯 분배 · 캐릭터 생성 · 슬롯 삭제(확인 다이얼로그) · `[게임 입장 ▶]` → `GameSession.enter_game` 후 마을 광장(Town)으로 이동 · 타이틀 복귀 처리 |
| `scenes/Town.tscn` | 마을 광장 씬 — 1600×1600 광장 배경(`MapSprite` 2× 스케일 = 3200×3200 월드), `Camera2D`(경계 0~3200), `Actors/PlayerActor`, `HUD` 캔버스 레이어 (HUD·모달 UI는 `Town.gd` 가 구성) |
| `scenes/HuntingGround.tscn` | 사냥터 씬(슬라임 서식지 1·2·3 공용) — `MapSprite`(구역별 `hunting_field_N.png` 로 교체, 2× 스케일 = 3200×3200 월드), `Camera2D`(경계 0~3200), `Actors/PlayerActor`, `HUD` 캔버스 레이어 |
| `scripts/HuntingGround.gd` | 사냥터 로직(`Town.gd` 상속) — 구역 데이터(맵·충돌·필드 포탈·몬스터 홈) · 몬스터 AI(배회 · 피격 어그로 · 추격/반격 · 리스폰) · 타겟팅/공격/자동 접근(조이스틱 취소) · `🤖 자동사냥` · EXP 바 · 슬라임 도감 탭 · 사냥터 안내 탭 · 필드 포탈 페이드 이동 · 기절 시 마을 귀환 · 처치 EXP/골드/드랍/도감/레벨업 · **프레즌스 실제 접속자 라이벌(구역별 `hunt_<zone>`, 보간 이동 · PK 10% 피해 · 빨강/갈색 페널티)** |
| `scripts/HuntingFx.gd` | 사냥터 전투 연출 — 플로팅 데미지 숫자(크리티컬 `N!`), 타격 스파크, 참격 아크, 직업별 원거리 투사체(회전 픽셀 화살 · 꼬리 달린 매직미사일)와 명중 버스트 |
| `assets/maps/hunting_field_1.png` · `_2.png` · `_3.png` (+ `hunting_pig_1~3` · `hunting_boar_1~3`) | 1600×1600 고해상도(프리-3x 크리스프) 사냥터 맵 9종 — ① 이끼 숲 입구·연못 ② 안개 습지대·개울/다리 ③ 지하 동굴 거대 연못 ④ 초원 돼지우리 ⑤ 과수원 진흙 목욕탕 ⑥ 황금 돼지 왕의 마당 ⑦ 흙먼지 벌판 ⑧ 바위 협곡 ⑨ 숲속 멧돼지 소굴 (마을 광장만 3배 레트로 도트 유지) |
| `assets/sprites/monsters/` | 2x 도트 몬스터 스프라이트(64×64 논리 격자 → 128×128 PNG): `monster_slime_green`(기본) · `monster_slime_horn`·`monster_slime_poison`(진화 1) · `monster_slime_wing`(진화 2) · `monster_slime_king`(네임드 왕슬라임) + 추후 구역용 `monster_bat`·`monster_boar` |
| `scripts/Town.gd` | 마을 광장 로직 — 이동/충돌(8방향 · 풀 스피드 무상태 이동, 입력 0이면 그 즉시 정지, 1픽셀 스냅 · 걸을 수 있는 광장 영역 · 분수대/천막/대장간 장애물) · 카메라 즉시 추적(스무딩 없음) · NPC 4명 대화(잡화상인 구매 · 가방 아이템 판매 · 대장장이 실제 강화(성공률 %·실패 시 증발 경고) · 거래소 미리보기 · 사냥터 포탈 안내) · 9칸 장비 등급 이름 색 · 요구 레벨 표시/차단 · **온라인 접속자 프레즌스 동기화**(`_apply_online_players` → `_other_players` · 실제 접속자 외형/닉네임 색/위치 보간 · 가짜 AI 모험가 없음) · 가상 조이스틱 · 상단 HUD · 하단 채팅(말풍선) · 탭형 통합 메뉴 모달(🎒 가방/장비 9칸 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정) · 다른 모험가 메뉴 · 1:1 거래 모달(골드 입력 · 아이템 올리기 · 잠금 · 거래 확정) |
| `scripts/EquipmentVisual.gd` | **v15 장비 PNG 레이어 합성** — 착용한 무기·보조·투구·갑옷의 req_level로 외형 티어(0~3)를 계산(`tier_for_req_level` · `tier_for_item` · `summary_for_equipment` · `normalize_visual` · `max_tier`)하고, `draw_overlays(canvas, rect, class_id, visual, gender)` 가 `assets/sprites/equip/equip_<slot>_<class>_t<tier>_<gender>.png`(3직업 × 4부위 × 4티어 × 남/여 = 96장)를 **기본 바디 → 헤어 → 갑옷 → 투구 → 보조 → 무기** 순서로 `draw_texture_rect` 합성한다(코드 `draw_rect` 오버레이 0개). 슬롯이 비면 그 레이어를 그리지 않아(무기 없음 = 맨손 · 갑옷 없음 = 속옷 기본 바디) · 텍스처 캐시 · 성별 공용 폴백 · `base_body_sprite_name(gender)` · `has_armor` · `has_weapon` · `layers_for` · `resolve_class` 헬퍼 |
| `assets/maps/world_map.png` | **v14 일러스트 월드맵**(정사각형 · 레트로 16-bit JRPG 대륙 지도) — 12구역 지형(슬라임 숲 · 돼지 초원 · 멧돼지 협곡 · 해골 납골당 · 도마뱀 늪 · 화산 · 설원 · 황금 성채 · 용의 둥지 · 심연 균열 · 천공 신전 · 최종 결전장). `FieldMapModal` 이 월드맵 보드 위에 `FIELD_REGIONS.map_pos` 위치로 구역 핀을 배치한다 |
| `scripts/TownActor.gd` | 마을 캐릭터(플레이어 · NPC · 다른 모험가) + 사냥터 몬스터 렌더링 — 기본 바디 + 헤어 오버레이 틴트 + 장비 PNG 레이어(플레이어 · 다른 모험가 · 라이벌은 속옷 기본 바디, NPC · 포탈은 직업 옷차림 바디) SD 스프라이트 레이어(`TEXTURE_FILTER_NEAREST`) · 좌우 반전 · 걷기 바운스 · 직업별 공격 모션(`play_attack_motion`: 검 휘두름/활 시위/지팡이 시전) · 0.7× 스케일 · 그림자 · 이름표 · 말풍선 · 고퀄리티 픽셀 포탈 그래픽(석조 룬 아치·소용돌이 보텍스·회전 룬 링·상승 입자·알약 라벨) · 몬스터(2x 도트 스프라이트 · 둥둥 숨쉬기 · 피격 플래시 · 사망 연출 · 이름표/HP 바 · 네임드 금테/오라) |
| `scripts/VirtualJoystick.gd` | 왼쪽 아래 사분면 가상 조이스틱 — 터치한 지점이 중심이 되고, 데드존(0.30) 밖 드래그를 8방향 · 풀 스피드 단위 벡터로 스냅해 `direction` 으로 전달(손을 떼면 즉시 0, 영역 밖 해제 · 포커스 아웃 · 모달 열림 시 `reset()`) |
| `scripts/CharacterPortrait.gd` | HUD 캐릭터 배지 · 가방/장비 모달 가운데 초상화용 SD 스프라이트(속옷 기본 바디 + 헤어 오버레이 틴트 + 장비 PNG 레이어) |
| `assets/maps/town_plaza.png` | 1600×1600 픽셀 아트 마을 광장 배경 (3배 레트로 도트 유지 · 분수대 · 북쪽 성문 · 천막 상점 · 대장간 · 게시판 · 남쪽 계단) |
| `scripts/CharacterPreview.gd` | 캐릭터 미리보기 — 클래식 메이플스토리(오즈)·아이모 레퍼런스풍 2등신 SD 도트 스프라이트(128×128 · 64×64 논리 도트 · 1px 어두운 외곽선 · 머리 56~60% 비율) 합성(**맨손 · 속옷 기본 바디 + 헤어 오버레이 틴트 + 장비 PNG 레이어**) · `TEXTURE_FILTER_NEAREST` 정수배 확대 · 직업별 후광/대기 모션 |
| `assets/sprites/` | 128×128 PNG 스프라이트(64×64 논리 도트 2×2 블록 · 1px 어두운 외곽선 · 플랫 셀 셰이딩) — **맨손 · 속옷 기본 바디 2종**(`base_male_underwear` · `base_female_underwear`) + 직업 옷차림 바디 8종(NPC · 포탈용 노비스 · 워리어 · 레인저 · 메이지 × 남/여) + 헤어 오버레이 8종(남성 4 · 여성 4, 선택 색상으로 틴트 · 같은 성별 머리·얼굴 픽셀 공유로 딱 맞음) |
| `assets/sprites/equip/` | **v15 장비 PNG 레이어 96장** — `equip_<slot>_<class>_t<tier>_<gender>.png` (갑옷 · 투구 · 보조 · 무기 × 워리어 · 레인저 · 메이지 × 티어 0~3 × 남/여 · 투명 배경 128×128 · 64×64 논리 도트 2×2 블록). 기본 바디와 같은 좌표계에 정렬 |
| `export_presets.cfg` | Android 내보내기 프리셋 (`build/KINGrpg.apk`, `com.kimwongyu.kingrpg`, arm64-v8a + armeabi-v7a) — CI 가 쓰므로 반드시 커밋 |
| `icon.svg` | 임시 앱 아이콘 |
| `docs/GDD.md` | 게임 기획서 |
| `supabase/online_presence.sql` | Supabase SQL Editor 에서 한 번 실행하는 **온라인 접속자(presence) 마이그레이션** — `kingrpg_presence` 테이블 + `kingrpg_upsert_presence` · `kingrpg_get_online_players`(같은 맵 · 15초 이내 · 자기 제외) · `kingrpg_remove_presence` RPC(anon/authenticated 실행 권한). 미실행 시 앱은 404 를 조용히 무시하고 아무 봇도 표시하지 않는다 |
| `tests/test_character_creation_touch.gd` | 헤드리스 터치 회귀 테스트 — 720×1280 화면에서 실제 `InputEventScreenTouch` 탭으로 슬롯 선택 → 캐릭터 생성 화면의 모든 버튼/입력칸이 눌리는지 검증 |
| `tests/test_town_scene.gd` | 헤드리스 마을 광장 통합 테스트 — **v16 보조 제작 · 상점 Lv.1~20 5부위 · 제작 탭 보조 레시피 · 안드로이드 터치 스크롤(가방·스탯·도감·안내·상점·대장장이·거래소·거래 고르기) 검증** · **v15 맨손 · 속옷 기본 바디 · 장비 PNG 레이어 96장(3직업×4부위×4티어×남/여) 로드/티어 구분 · 무기 해제 → 맨손 · 갑옷 해제 → 속옷 기본 바디(`base_male_underwear`)** · **v14 직업 전용 6부위 · 상점 7티어 · 장신구 제작 탭 · 장비 외형 오버레이 티어 · 월드맵 핀/서브존 칩** · **v13 9칸 장비 · 등급 5색 이름 · 요구 레벨 빨간 강조/차단 · 상점 등급 규칙(드랍 장비 미판매) · 가방 판매 · 대장장이 강화 UI(성공률 30%/100% · 증발 경고 · 성공/증발)** · `[게임 입장 ▶]` → Town 전환 · SD 스프라이트 레이어 · 이동/충돌/좌우 반전/카메라 고정 · 즉시 정지/즉시 방향 전환/8방향 스냅/데드존 조작감 · 가상 조이스틱 · 채팅/말풍선 · NPC 4명 · **가짜 AI 모험가 0명 · `_apply_online_players`로 주입한 실제 접속자 외형/닉네임 색/위치 보간** · **실시간(WebSocket) 마을 동기화(presence_diff join/leave · broadcast move · chat 말풍선 · 안전 지대 pk_hit 무시)** · `☰ 메뉴` 통합 메뉴 모달(🎒 가방 9칸 · 📊 스탯 · 📖 도감 · ⚙️ 안내·설정 탭 전환 · 닫기/멀티터치) · 다른 모험가 메뉴 · 1:1 거래 실제 교환 검증 |
| `tests/test_cloud_save.gd` | 헤드리스 클라우드 저장/로그인 테스트 — **v16 장비 획득 경로 규칙(보조 제작 전용 · 상점 60종 · field_30/40 제작 · Lv.48 11~12구역 보스 드랍) · CRAFT_RECIPES 63레시피 태그 · 제작 장소 게이팅** · **v14 6부위×3직업×7티어 normal + Lv.5/Lv.10 uncommon 카탈로그 · 상점 등급 규칙** · **v13 9칸 장비 단위 테스트(직업별 보조 라벨 · 5등급 색 아키텍처 · 현재 normal/uncommon 카탈로그 범위 · 요구 레벨 강제 · 공격/방어/max HP·MP 반영 · 상점/판매 · old save ring1/ring2 마이그레이션 · 강화 확률표와 실패 증발 · TWOM 무기 +11%/+22%·법사 티어·방어구 가산 floor 공식 · 장신구 fire_res 합계 · 법사 PK 방어 무시·화염저항 감소)** · 3슬롯 export/import 왕복 · SHA-256 해시/입력 검증 · 게스트 저장 차단 · 타이틀 로그인 패널 검증 · 자동 저장 요청 · 계정/저장 상태 HUD · **온라인 접속자 프레즌스 RPC(업서트 · 스로틀 · 조회 정규화 · 제거)** · **Supabase Realtime WebSocket(WS URL · 토픽 · phx_join/heartbeat/presence track/broadcast move·chat·pk_hit·leave 프레임 · phx_reply ok 후 track+move · presence_state/presence_diff joins·leaves · 0.1초 이동 스로틀 · 맵 전환 phx_leave→phx_join · Town 실시간/폴백/10초 백업 통합)** |
| `tests/test_hunting_ground.gd` | 헤드리스 사냥터 통합 테스트 — **v16 30제·40제 제작상인 NPC(`FieldTalkButton` · `FieldCrafterModal` · 제작/게이팅/스크롤) · Lv.48 11~12구역 보스 드랍 테이블 · 월드맵 툴팁 미리보기** · **v14 보스 전용 드랍(왕슬라임 Lv.5 · 황금 돼지 Lv.5+Lv.10 · 대왕 멧돼지 Lv.10 · 잡몹 장비 0 · 장신구 0) · 같은 티어 상점 normal < 드랍 uncommon · 월드맵 서브존 칩 입장** · **v13 몬스터/네임드 드랍 장비(uncommon 고급 초록) · 상점 장비보다 드랍 장비 성능 우위 · 드랍 로그 등급 색 아키텍처 · 5레벨 단계 구역/몬스터 HP·EXP·골드 밸런스 · 몬스터 피해 `int(def/5)` · 법사 PK 방어 무시·화염저항 감소** · 마을 포탈 → 사냥터 지도(12구역, 잠금 9) → 슬라임/돼지/멧돼지 서식지 9맵 입장 · 포탈 이동/상태 유지 · 몬스터 13종 스프라이트(2x 도트·실루엣 차이) · 배회/반격/리스폰 · 터치 타겟팅/멀티터치/공격 자동 접근/취소 · 직업별 원거리 공격·공격 간격(1.2/1.7/2.2초)·공격 모션 · 3200×3200 맵·0.7× 스케일 · 9맵 1600×1600 크리스프 배경(3x 도트 아님) · 구역별 4배 스폰(28/32/25) 균등 배치·네임드 1마리 · 레벨업 최대 HP/MP 직업 배율 확률 성장(HP: 전사·노비스 1.3×·궁수 1.0×·법사 0.7× / MP: 전사·노비스 0.7×·궁수 1.0×·법사 1.3× · ±1 25%/50%/25% · 소수점 누적, 스탯·공격력 불변) · 〈아이모〉 2배속 EXP 곡선·처치 수 밴드 · EXP·골드·드랍·도감 · 자동사냥 · HUD/메뉴/도감 · 기절 귀환 · **PK(가짜 AI 라이벌 0명 · `_apply_online_players` 실제 접속자 라이벌의 외형/레벨/닉네임 색/위치 보간 · 터치 공격 · PK 피해 10% · 빨강/갈색 닉네임 페널티 -30%/-50% · 만료 · JSON 왕복)** · **실시간(WebSocket) PK·채팅 연동(pk_hit 브로드캐스트 · 피격/사망 페널티 · 라이벌 말풍선 · move 즉시 갱신)** |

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
- 현재 타이틀(로그인) → 캐릭터 슬롯 3칸 → 캐릭터 생성 → `[게임 입장 ▶]` **마을 광장(Town)** → 사냥터 포탈 → **사냥터 전체 지도(12구역)** → **슬라임 서식지 1·2·3** 사냥(전투 · 자동사냥 · EXP/레벨업 · 골드 · 슬라임 젤리 드랍 · 도감)까지 구현된 상태입니다. 멧돼지·해골·도마뱀 서식지와 나머지 8개 구역은 지도에 `준비 중`(잠금)으로 표시되어 있습니다. **v13에서 9칸 장비 시스템(방패·화살통·보주 + 반지·목걸이·벨트) · 장비 요구 레벨 단계(5·10·20·30·40·48) · 5등급 색 아키텍처(현재는 상점 normal Lv.1·5 + 드랍 uncommon Lv.10 장비만 구현, 희귀·유니크·전설은 추후) · 상점/드랍 밸런스 · 상점 판매 · 대장장이 강화(확률표 · 실패 시 증발 · TWOM 스케일링 공식) · 장신구 화염저항 · 법사 PK 방어력 무시/화염저항 감소 · 구역 5레벨 단계(슬라임 1~5 · 돼지 5~10 · 멧돼지 10~15) 몬스터 HP/EXP/골드 재밸런스까지 구현**했습니다. 이후 펫 · 도감 보상 · 거래소 · 시간제 멀티, 상위 등급(희귀 이상) 장비를 개발합니다.
- **v14**에서는 6전투부위 직업 전용 장비 · 상점 normal 7티어(126종) · 보스 전용 uncommon 드랍(왕슬라임 Lv.5 · 황금 돼지 Lv.5+Lv.10 · 대왕 멧돼지 Lv.10 · 장신구 제외) · 대장장이 `[제작]` 탭 장신구 크래프팅(9레시피) · 티어별 캐릭터 장비 외형 오버레이(TownActor/CharacterPreview/CharacterPortrait · 프레즌스 `equip_visual`) · 일러스트 월드맵+구역 핀+1·2·3 서브존 칩(`FieldMapModal`)까지 구현했습니다. 테스트 4종 2,780건 0 failures · 미리보기 `/workspace/downloads/KINGrpg_v14_preview.png`.
- **v15**에서는 v14 의 `draw_rect` 장비 오버레이를 전면 삭제하고 **맨손 · 속옷 기본 바디**(`base_male_underwear` / `base_female_underwear`) + **AI 도트 장비 PNG 레이어 96장**(`assets/sprites/equip/` — 갑옷 · 투구 · 보조 · 무기 × 3직업 × 4티어 × 남/여) 합성으로 교체했습니다. 무기를 빼면 맨손, 갑옷을 빼면 속옷 기본 바디가 드러나며 어떤 조합으로 입혀도 머리 · 손 · 발 좌표가 딱 맞습니다. 테스트 4종 2,800건 0 failures · 미리보기 `/workspace/downloads/KINGrpg_v15_preview.png`.
- **v16**에서는 보조(방패·화살통·보주)를 제작 전용으로 옮기고, 상점을 Lv.1~20 normal 5부위 60종으로 축소, Lv.30·40 장비를 사냥터 제작상인(`FieldCrafterModal` · `field_30`/`field_40`) 제작으로, Lv.48 장비 18종을 11~12구역 보스 전용 드랍으로 분리했습니다. Android 터치 스크롤(모든 모달 ScrollContainer + `_setup_touch_scroll` · `_input` 드래그 처리)도 함께 수정했습니다. 테스트 4종 2,941건 0 failures (character_creation 263 · cloud 476 · town 1,100 · hunting 1,102).
- 클라우드 계정 로그인은 Supabase RPC 기반으로 아이디·비밀번호(SHA-256 해시)를 사용해 자동가입/로그인하고, 3개 캐릭터 슬롯의 장비·가방·골드·스탯을 계정에 저장합니다. 게스트 모드는 데이터를 저장하지 않습니다.
- 다른 실제 접속자 표시(presence)는 Supabase SQL Editor 에서 `supabase/online_presence.sql` 을 한 번 실행하면 켜집니다. 실행 전에는 `kingrpg_upsert_presence` 등 RPC 가 없어 404 를 조용히 무시하고 아무도 표시하지 않습니다(가짜 AI 모험가 없음). 게스트는 계정이 없으므로 다른 유저에게 보이지 않습니다.
- 같은 맵 실제 접속자와의 이동 · 채팅 · PK 는 **Supabase Realtime WebSocket(Phoenix Channel v1)** 으로 0.1초 실시간 동기화됩니다 — 맵 토픽 `realtime:kingrpg:<map_id>` 에 `phx_join` → 100ms 스로틀 `broadcast move` · `chat`(말풍선 + 채팅 로그) · `pk_hit`(사냥터 PvP 피해) · `leave`(맵 전환 · 로그아웃 즉시 퇴장) · `presence_state`/`presence_diff`(joins · leaves) · 25초 heartbeat. 맵 전환 시 옛 토픽 `phx_leave` 후 새 토픽 `phx_join`, WebSocket 이 끊기면 자동 재연결하는 동안 기존 HTTP 프레즌스(1.5초 폴링)로 폴백하고, 실시간 연결 중 HTTP 업서트는 10초 백업으로만 보냅니다.
