# KINGrpg

모바일 세로형 2D 픽셀 RPG — 〈아이모〉 감성에 〈혈맹 키우기〉식 **싱글 자동사냥/방치 + 시간제 멀티 하이브리드** 구조를 더한 게임입니다.

## 한눈에 보기

- **장르**: 모바일 세로형 2D 픽셀 RPG (Android 우선, Google Play 출시 목표)
- **구조**: 평소엔 싱글 자동사냥·방치로 서버비를 아끼고, 정해진 시간/전용 구역 입장으로만 멀티(보스전 · 혈맹전 · 진영전 PK)
- **계정 · 로그인**: 타이틀 화면에서 **게스트 로그인(데이터 저장 없음 · 체험용)** / **구글 로그인(클라우드 저장 · Firebase · Play Games 연동 예정)** 선택 · 계정당 **캐릭터 슬롯 3칸**
- **직업**: 워리어(검) · 레인저(활) · 메이지(지팡이/불마법) 3직업
- **성장**: 6대 스탯(힘 STR · 체력 VIT · 지능 INT · 민첩 DEX · 마나 WIS/MP · 행운 LUK)은 **7/7/7/7/7/7** 에서 시작 + 캐릭터 생성 시 초기 자유 포인트 10pt 직접 분배 → Lv.50 전까지 장비 의존 성장 → Lv.50 이후 누적 레벨 성장 시 스탯 직접 분배
- **장비**: 9칸 장비창(무기·보조·모자·상의·하의·장갑·신발·벨트·망토), 일반·에픽·전설 등급, 안전강화 초과 시 실패하면 장비가 파괴(증발)되는 무한 강화
- **펫**: 6등급(일반·레어·고급·에픽·유니크·전설) — 자동 루팅 · 공격속도 · 확률 ×3 일격
- **도감**: 장비·몬스터 도감 등록으로 영구 스탯 획득
- **월드**: **스테이지형** — 평소 단계별 스테이지 자동사냥 진행(챕터 1~6, 일반 몬스터 → 선공 네임드 → 챕터 보스), 보스전 · 혈맹전 · PvP 구역은 별도 입장

## 기술 스택 · 빌드

- **엔진**: Godot 4.3 (GDScript, Mobile 렌더러, 세로형 720×1280)
- **빌드**: GitHub Actions Android 클라우드 빌드 → `.apk`(테스트 설치용) / `.aab`(Google Play 제출용)
- **CI**: [`.github/workflows/build-android.yml`](.github/workflows/build-android.yml) — `main` 브랜치에 푸시할 때마다 Godot 4.3 + Android SDK(34) + JDK 17 로 디버그 APK 를 빌드하고 아티팩트 `KINGrpg-android-debug-apk` 로 업로드
- **패키지명**: `com.kimwongyu.kingrpg`

## 프로젝트 구조

| 경로 | 설명 |
| --- | --- |
| `project.godot` | Godot 4.3 프로젝트 설정 (세로형 720×1280, `canvas_items`/`expand`, Android 세로 고정, Mobile 렌더러) |
| `scenes/Title.tscn` | 타이틀(로그인) 화면 — `구글로 로그인 (Google)`(연동 준비 안내) / `게스트로 시작 (저장 안 됨)`(저장 안 됨 확인 후 진입) |
| `scripts/Title.gd` | 타이틀 로그인 버튼 · 안내/확인 다이얼로그 · 게스트 진입 처리 |
| `scripts/GameSession.gd` | 자동 로드 세션 상태 — 로그인 모드(게스트/구글) · 캐릭터 슬롯 3칸(닉네임 · 성별 · 헤어 스타일 · 헤어 색상 · 직업 · 스탯) · 슬롯 삭제 · 6대 스탯 기본값 |
| `scenes/Main.tscn` | 캐릭터 화면 — 캐릭터 슬롯 3칸 선택(닉네임 · 직업 · 성별 표시 + `[캐릭터 삭제]` 확인 다이얼로그) + `[캐릭터 생성]` → 닉네임 입력 · 성별(남성/여성) · 성별별 헤어 스타일 4종 · 헤어 색상 3종 · 직업 선택(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이) + 메이플스토리풍 2등신 SD 도트 스프라이트 미리보기 + 초기 스탯 분배(+/- · 초기화) + 게스트 모드 배지 + `타이틀로` 버튼 |
| `scripts/Main.gd` | 슬롯 선택 · 닉네임 검증 · 성별/헤어 미리보기 · 직업 프리뷰 · 초기 스탯 분배 · 캐릭터 생성 · 슬롯 삭제(확인 다이얼로그) · 타이틀 복귀 처리 |
| `scripts/CharacterPreview.gd` | 캐릭터 미리보기 — 클래식 메이플스토리(오즈)·아이모 레퍼런스풍 2등신 SD 도트 스프라이트(128×128 · 1px=1도트 논리 픽셀 아트 · 1px 순수 검정 외곽선 · 머리 56~60% 비율) 합성(기본 바디 + 헤어 오버레이 틴트 레이어) · `TEXTURE_FILTER_NEAREST` 정수배 확대 · 직업별 후광/대기 모션 |
| `assets/sprites/` | 128×128 PNG 스프라이트(128×128 논리 픽셀 · 1px 검정 외곽선 · 2~3톤 셀 셰이딩) — 기본 바디 8종(노비스 · 워리어 · 레인저 · 메이지 × 남/여, 전부 같은 우측 방향으로 통일) + 헤어 오버레이 8종(남성 4 · 여성 4, 선택 색상으로 틴트 · 같은 성별의 모든 바디가 머리·얼굴 픽셀을 공유해 딱 맞음) |
| `export_presets.cfg` | Android 내보내기 프리셋 (`build/KINGrpg.apk`, `com.kimwongyu.kingrpg`, arm64-v8a + armeabi-v7a) — CI 가 쓰므로 반드시 커밋 |
| `icon.svg` | 임시 앱 아이콘 |
| `docs/GDD.md` | 게임 기획서 |
| `tests/test_character_creation_touch.gd` | 헤드리스 터치 회귀 테스트 — 720×1280 화면에서 실제 `InputEventScreenTouch` 탭으로 슬롯 선택 → 캐릭터 생성 화면의 모든 버튼/입력칸이 눌리는지 검증 |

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
```

## 문서

- [docs/GDD.md](docs/GDD.md) — 초기 게임 기획서 (확정된 시스템 정리)

## 저장소 상태

- Godot 4.3 프로젝트 골격과 Android APK 자동 빌드 파이프라인이 동작하는 상태입니다.
- 현재 타이틀(로그인) → 캐릭터 슬롯 3칸(삭제 포함) → 닉네임 · 성별 · 헤어 스타일/색상 · 직업 선택(메이플스토리풍 2등신 SD 도트 스프라이트 미리보기) · 초기 스탯 분배 → 캐릭터 생성 화면까지 구현된 상태이며, 이후 핵심 싱글 루프(스테이지 자동사냥 · 성장 · 장비 · 강화 · 펫 · 도감)를 개발합니다.
- 구글 로그인은 연동 준비 중 안내만 표시하며, Firebase / Play Games 연동 후 클라우드 저장을 지원합니다. 게스트 모드는 데이터를 저장하지 않습니다.
