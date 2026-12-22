# KINGrpg

모바일 세로형 2D 픽셀 RPG — 〈아이모〉 감성에 〈혈맹 키우기〉식 **싱글 자동사냥/방치 + 시간제 멀티 하이브리드** 구조를 더한 게임입니다.

## 한눈에 보기

- **장르**: 모바일 세로형 2D 픽셀 RPG (Android 우선, Google Play 출시 목표)
- **구조**: 평소엔 싱글 자동사냥·방치로 서버비를 아끼고, 정해진 시간/던전에서만 멀티(필드보스 · 혈맹전 · 진영전 PK)
- **직업**: 워리어(검) · 레인저(활) · 메이지(지팡이/불마법) 3직업
- **성장**: Lv.50 만렙 이전까지는 장비 의존 성장, Lv.50 이후 누적 레벨 성장 시 스탯 직접 분배
- **장비**: 9칸 장비창(무기·보조·모자·상의·하의·장갑·신발·벨트·망토), 일반·에픽·전설 등급, 안전강화 초과 시 실패하면 장비가 파괴(증발)되는 무한 강화
- **펫**: 6등급(일반·레어·고급·에픽·유니크·전설) — 자동 루팅 · 공격속도 · 확률 ×3 일격
- **도감**: 장비·몬스터 도감 등록으로 영구 스탯 획득
- **월드**: 1~6마을 워프, 마을별 3단계 사냥터(일반 몬스터 → 선공 네임드 → 필드보스)

## 기술 스택 · 빌드

- **엔진**: Godot 4.3 (GDScript, Mobile 렌더러, 세로형 720×1280)
- **빌드**: GitHub Actions Android 클라우드 빌드 → `.apk`(테스트 설치용) / `.aab`(Google Play 제출용)
- **CI**: [`.github/workflows/build-android.yml`](.github/workflows/build-android.yml) — `main` 브랜치에 푸시할 때마다 Godot 4.3 + Android SDK(34) + JDK 17 로 디버그 APK 를 빌드하고 아티팩트 `KINGrpg-android-debug-apk` 로 업로드
- **패키지명**: `com.kimwongyu.kingrpg`

## 프로젝트 구조

| 경로 | 설명 |
| --- | --- |
| `project.godot` | Godot 4.3 프로젝트 설정 (세로형 720×1280, `canvas_items`/`expand`, Android 세로 고정, Mobile 렌더러) |
| `scenes/Main.tscn` | 메인 화면 — 타이틀 + 직업 선택(워리어 · 검 / 레인저 · 활 / 메이지 · 지팡이) + 상태 라벨 |
| `scripts/Main.gd` | 직업 선택 처리 및 빌드 동작 확인용 스크립트 |
| `export_presets.cfg` | Android 내보내기 프리셋 (`build/KINGrpg.apk`, `com.kimwongyu.kingrpg`, arm64-v8a + armeabi-v7a) — CI 가 쓰므로 반드시 커밋 |
| `icon.svg` | 임시 앱 아이콘 |
| `docs/GDD.md` | 게임 기획서 |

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
```

## 문서

- [docs/GDD.md](docs/GDD.md) — 초기 게임 기획서 (확정된 시스템 정리)

## 저장소 상태

- Godot 4.3 프로젝트 골격과 Android APK 자동 빌드 파이프라인이 동작하는 상태입니다.
- 현재 메인 화면은 직업 선택으로 빌드 동작을 확인하는 최소 화면이며, 이후 핵심 싱글 루프(사냥 · 성장 · 장비 · 강화 · 펫 · 도감)를 개발합니다.
