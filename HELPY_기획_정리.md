# HELPY 앱 기획 정리 문서
> Claude Code 작업 참조용 | 1인 개발 기준

---

## 1. 프로젝트 개요

**앱 이름:** HELPY (헬피)
**한 줄 요약:** 스마트폰 카메라 하나로 헬스 자세 교정 + 체력 측정을 자동으로 해주는 AI 솔루션
**핵심 기술:** 마커리스(Marker-less) Pose Estimation
**플랫폼:** 모바일 앱 (iOS / Android) — Flutter
**개발 체계:** 1인 개발
**타겟:** 홈트 유저

---

## 2. 핵심 기능 정의 (MVP)

### 2-1. 공통 기능
| 기능 | 내용 |
|------|------|
| 회원가입 / 로그인 | 소셜 로그인 (카카오 · 구글) |
| 온보딩 | 신체 정보 입력 (키, 몸무게, 운동 경력) — 최초 1회 |
| 메인 홈 | 오늘의 운동 / 체력 측정 진입 + HELPY SCORE 표시 |
| 운동 기록 히스토리 | 날짜별 기록 조회 |

### 2-2. 카메라 세팅 기능
| 기능 | 내용 |
|------|------|
| 인체 감지 가이드 | 전신이 프레임 안에 들어오도록 실루엣 가이드라인 표시 |
| 거리 / 각도 안내 | 너무 가깝거나 멀면 텍스트 안내 ("뒤로 물러서세요") |
| 자동 시작 | 전신 감지 완료 시 카운트다운 → 자동 분석 시작 |
| 조명 감지 | 너무 어두우면 경고 안내 (P1으로 이동 가능) |

### 2-3. 헬스 자세 교정 기능
| 기능 | 내용 |
|------|------|
| 종목 선택 | 스쿼트 / 벤치프레스 / 데드리프트 |
| 운동 설정 | 세트 수 + 목표 횟수 + 휴식 시간 — 시작 전 미리 설정 |
| 실시간 관절 분석 | MediaPipe BlazePose로 관절 인식 → 각도 계산 → 자세 판별 |
| 음성 피드백 | 한국어 TTS — 실시간 자세 안내 ("무릎이 안쪽으로 모이고 있어요") |
| 횟수 자동 카운트 | 기준 각도 ±15% 이내 동작만 유효 횟수로 인정 |
| 세트 자동 진행 | 목표 횟수 달성 → 세트 완료 저장 → 휴식 타이머 → 자동 다음 세트 |
| 운동 완료 리포트 | 세트별 횟수 · 자세 점수 · HELPY SCORE 저장 |

### 2-4. 체력 측정 기능 (홈트 버전)
| 기능 | 내용 |
|------|------|
| 종목 선택 | 팔굽혀펴기 / 스쿼트 / 버피테스트 |
| 측정 모드 | 시간 내 최대 횟수 OR 목표 횟수 달성 |
| 음성 피드백 | 불완전 동작 감지 시 실시간 한국어 안내 |
| 정확한 횟수 카운트 | 불완전 동작 제외, 음성으로 횟수 카운트 |
| 체력 등급 안내 | 측정 결과 → S/A/B/C/D 등급 표시 (P1) |
| 측정 기록 누적 | 날짜별 체력 변화 추이 시각화 (P1) |

---

## 3. 화면 흐름 (User Flow)

```
앱 진입
  └─ 회원가입/로그인 (카카오·구글)
       ├─ [신규] 온보딩 (신체정보 입력)
       └─ [기존] 메인 홈
              ├─ 헬스 자세 교정
              │    └─ 운동 설정 (종목·세트·횟수·휴식)
              │         └─ 카메라 세팅 (전신감지·거리·조명)
              │              └─ 준비 카운트다운 (3·2·1)
              │                   └─ [세트 루프]
              │                        └─ 실시간 분석
              │                             ├─ 목표횟수 미달성 → 계속
              │                             └─ 목표횟수 달성 → 세트 결과 저장
              │                                  ├─ 마지막 세트 아님 → 휴식타이머 → 다음 세트
              │                                  └─ 마지막 세트 → 운동 완료 리포트
              └─ 체력 측정
                   └─ (동일 구조: 카메라 세팅 → 분석 → 측정 완료 리포트)
                        └─ 결과 리포트 → 홈으로 복귀
```

---

## 4. 기능 우선순위

### P0 — 출시 필수 (런칭 전 반드시 완료)
- 회원가입 / 로그인 (소셜)
- 카메라 세팅 (전신 감지 · 거리 · 조명)
- 실시간 관절 분석 (마커리스 AI 핵심)
- 음성 피드백 (한국어 TTS)
- 정확한 횟수 카운트
- 세트 자동 진행 (휴식 타이머 포함)
- 운동 완료 리포트
- 체력 측정 홈트 종목 (팔굽 · 스쿼트 · 버피)
- 온보딩

### P1 — 런칭 직후 (출시 후 1~2개월 내)
- 운동 기록 히스토리 (날짜별 조회)
- 체력 변화 시각화 (그래프 · 추이)
- 체력 등급 안내 (국민체력100 연동)
- HELPY SCORE 표시
- 조명 감지 경고
- 푸시 알림 (운동 리마인더)

### P2 — 고도화 (3개월 이후)
- AI 루틴 추천
- 소셜 / 랭킹
- 웨어러블 연동
- 영양 / 식단 관리
- 다국어 지원 (영어)
- 운동 영상 저장 및 리뷰

---

## 5. 마커리스 기술 스펙

### 5-1. AI 모델
| 항목 | 내용 |
|------|------|
| MVP 모델 | MediaPipe BlazePose (구글 오픈소스) |
| 관절 포인트 | 33개 (코~발바닥) |
| 출력 | 각 관절의 (x, y, z) 좌표 |
| Flutter 패키지 | `google_mlkit_pose_detection` |
| 백업 모델 | OpenPose (정밀도 높지만 무거움 — 필요 시 도입) |

### 5-2. 처리 파이프라인
```
카메라 입력 → 관절 추출 (BlazePose) → 각도 계산 (코사인 법칙) → 동작 판별 (기준각 ±15%) → 음성 피드백
```
> 실시간 분석은 서버 거치지 않고 기기 내에서 처리 (딜레이 방지)

### 5-3. 동작 성공 판정 기준
| 요소 | 기준 |
|------|------|
| 관절 각도 정확도 | (1 - │기준각도 - 측정각도│ / 기준각도) × 100 |
| 성공 판정 기준 | 기준 각도 ±10~15% 이내 |
| 예시 | 스쿼트 무릎 굴곡 90° → 76.5°~103.5° 범위 내 |

### 5-4. HELPY SCORE 공식
```
HELPY SCORE = (관절 각도 정확도 × 50%) + (올바른 반복 비율 × 30%) + (단위시간 수행량 × 20%)
```

| 등급 | 점수 | 퍼센타일 |
|------|------|---------|
| S | 95점 이상 | 상위 30% |
| A | 85~94점 | 상위 50% |
| B | 75~84점 | 상위 70% |
| C | 65~74점 | 상위 80% |
| D | 65점 미만 | 하위 20% |

### 5-5. 단일 카메라 한계 및 대응
| 한계 | 대응 전략 |
|------|---------|
| 깊이(z) 정보 부족 | 헬스는 고정 공간 동작 → z값 영향 최소화 |
| 원위 관절(발목·손목) 정확도 저하 | 근위 관절(무릎·고관절·어깨) 위주 분석 |

### 5-6. 전체 기술 스택
| 영역 | 기술 |
|------|------|
| AI/영상 | MediaPipe BlazePose, PyTorch (CNN + Transformer) |
| 백엔드 | Python (FastAPI), REST API, PostgreSQL |
| 데이터 처리 | NumPy, Pandas |
| 파일 저장 | AWS S3 or Firebase Storage |
| 프론트엔드 | Flutter (Dart) |
| 상태관리 | Riverpod |
| 음성 피드백 | flutter_tts (한국어) |
| 외부 데이터 | 국민체력100 공공데이터 API |

---

## 6. 백엔드 구조

### 6-1. 역할 분리
- **기기 내 처리 (On-device):** 실시간 관절 인식, 각도 계산, 횟수 카운트, 음성 피드백
- **서버 처리:** 운동 기록 저장, HELPY SCORE 계산·저장, 국민체력100 기준값 조회, 히스토리 집계

### 6-2. 주요 API 엔드포인트
| 기능 | 메서드 | 경로 |
|------|--------|------|
| 로그인 | POST | `/auth/login` |
| 운동 기록 저장 | POST | `/workout/log` |
| HELPY SCORE 조회 | GET | `/score/{user_id}` |
| 히스토리 조회 | GET | `/history/{user_id}` |
| 국민체력100 기준값 | GET | `/benchmark/{age}/{gender}` |

### 6-3. DB 주요 테이블
| 테이블 | 주요 필드 |
|--------|---------|
| users | user_id, age, gender, height, weight, created_at |
| workout_logs | user_id, date, exercise, helpy_score, grade, sets, reps |
| keypoint_series | user_id, exercise, round, keypoints[], video_url |
| badges | user_id, badge_type, earned_at |
| rankings | user_id, category, percentile, updated_at |

---

## 7. Flutter 코드 구조

### 7-1. 폴더 구조 (Feature-first)
```
helpy/lib/
├── main.dart
├── app/
│   ├── app.dart                    # MaterialApp, 테마 설정
│   └── routes.dart                 # go_router 라우팅
├── core/
│   ├── constants/
│   │   ├── app_colors.dart
│   │   ├── app_text_styles.dart
│   │   └── app_spacing.dart
│   ├── widgets/
│   │   ├── app_button.dart
│   │   └── helpy_score_ring.dart
│   └── utils/
│       ├── angle_calculator.dart   # 관절 각도 계산 (코사인 법칙)
│       └── score_calculator.dart   # HELPY SCORE 산출
├── features/
│   ├── auth/
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   ├── home/
│   ├── workout/                    # 자세 교정 핵심 피처
│   │   ├── data/
│   │   │   ├── pose_repository.dart
│   │   │   └── workout_model.dart
│   │   ├── domain/
│   │   │   ├── pose_analyzer.dart  # 자세 판별 로직 (핵심)
│   │   │   └── rep_counter.dart    # 횟수 카운트 로직 (핵심)
│   │   └── presentation/
│   │       ├── workout_setup_screen.dart
│   │       ├── camera_setup_screen.dart
│   │       ├── live_analysis_screen.dart
│   │       └── workout_report_screen.dart
│   ├── fitness_test/               # 체력 측정
│   └── history/                    # 운동 기록 (P1)
└── services/
    ├── api_service.dart            # REST API (Dio)
    ├── tts_service.dart            # 음성 피드백
    ├── pose_service.dart           # MediaPipe 연동
    └── storage_service.dart        # 로컬 저장소
```

### 7-2. 상태관리 (Riverpod)
| Provider | 역할 |
|----------|------|
| `workout_provider.dart` | 세트 수 · 현재 세트 · 횟수 · 자세 점수 · 타이머 |
| `pose_provider.dart` | 실시간 관절 좌표 · 각도값 · 판정 결과 스트림 |
| `auth_provider.dart` | 로그인 상태 · 유저 정보 · 토큰 |
| `score_provider.dart` | HELPY SCORE · 등급 · 퍼센타일 |

### 7-3. 핵심 패키지
```yaml
dependencies:
  google_mlkit_pose_detection: ^0.9.0  # MediaPipe 관절 인식
  camera: ^0.10.0                       # 카메라 스트림
  flutter_tts: ^3.8.0                   # 한국어 TTS
  flutter_riverpod: ^2.4.0             # 상태관리
  go_router: ^12.0.0                   # 라우팅
  dio: ^5.3.0                          # REST API
  fl_chart: ^0.65.0                    # 체력 변화 그래프
  flutter_secure_storage: ^9.0.0       # 토큰 암호화 저장
  flutter_local_notifications: ^16.0.0 # 푸시 알림
  intl: ^0.18.0                        # 날짜·다국어
```

---

## 8. 개발 로드맵 (1인 개발 기준 — 약 12개월)

### 1단계 — MVP 핵심 개발 (1~3개월)
- [ ] BlazePose + Flutter 카메라 연동 (`google_mlkit_pose_detection`)
- [ ] 관절 각도 계산 모듈 (`angle_calculator.dart`)
- [ ] 횟수 카운트 알고리즘 (`rep_counter.dart`)
- [ ] 음성 피드백 모듈 — 한국어 TTS
- [ ] 회원가입 / 소셜 로그인
- [ ] FastAPI 서버 + PostgreSQL 세팅

> **마일스톤 1:** 내부 테스트 가능한 프로토타입 완성

### 2단계 — 기능 완성 + 안정화 (4~6개월)
- [ ] 세트 자동 진행 + 휴식 타이머
- [ ] 카메라 세팅 UX (전신 감지 · 조명 · 거리)
- [ ] HELPY SCORE 산출 로직
- [ ] 운동 완료 리포트 UI
- [ ] 체력 측정 종목 개발 (팔굽 · 스쿼트 · 버피)
- [ ] QA · 버그 수정 · 퍼포먼스 최적화

> **마일스톤 2:** 앱스토어 소프트 런칭

### 3단계 — 리텐션 기능 강화 (7~9개월)
- [ ] 운동 히스토리 캘린더 UI
- [ ] 체력 변화 추이 그래프
- [ ] 체력 등급 + 퍼센타일 (국민체력100 연동)
- [ ] 푸시 알림 리마인더

> **마일스톤 3:** 정식 버전 업데이트 · 유저 피드백 반영

### 4단계 — 고도화 (10개월~)
- [ ] AI 루틴 추천
- [ ] 소셜 / 랭킹 시스템
- [ ] 배지 시스템
- [ ] 종합 대시보드

---

## 9. 개발 시작 권장 순서

1. `flutter create helpy` — 프로젝트 생성
2. 폴더 구조 세팅 (feature-first)
3. `google_mlkit_pose_detection` + `camera` 패키지로 관절 좌표 출력 테스트
4. `angle_calculator.dart` — 코사인 법칙으로 관절 각도 계산 구현
5. `rep_counter.dart` — 스쿼트 기준 횟수 카운트 로직 구현
6. `tts_service.dart` — 한국어 음성 피드백 연결
7. `live_analysis_screen.dart` — 실시간 분석 화면 UI 완성
8. `workout_setup_screen.dart` → `camera_setup_screen.dart` → `workout_report_screen.dart` 순서로 화면 완성
9. FastAPI 서버 구성 + 운동 기록 저장 API 연결
10. 소셜 로그인 + 온보딩 마무리

---

*HELPY Team | 기획 정리 v1.0*
