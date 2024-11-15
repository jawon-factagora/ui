# My Company

참고 소스: [randy-note](https://github.com/factagora/randy-note) (전략 저장소), Master Deck_KR (Google Slides, 2026년 7월), 직접 인터뷰

## 회사·브랜드가 하는 일

- 회사명: Factagora Inc. (미국 델라웨어 C-corp 법인)
- 한 줄 정의: AI를 위한 사실 검증 인프라 API — AI에 시간, 인과관계, 출처를 더하는 신뢰 레이어
- 핵심 기술: TKG(Temporal Knowledge Graph, 시점 지식 그래프) 기반 검증 API. 정적 RAG/벡터 검색과 달리 시점(언제 유효했는지), 인과관계(원인·결과), 출처(원본 증명)까지 다룸
- 제품 라인: Make / Verify / Own 3축
  - Factagora API: Fact Checker, Evidence Finder, Fact/News Search, Deep Research, Timeseries, Causality Graph, Fingerprint Embed/Detect 등 8개 엔드포인트
  - DeepVerify: 영상 속 사실 주장을 실시간 자동 추출·검증하는 제품 (YouTube 팩트체커 등)
  - DeepStamp: (CES 2027 출품 준비 중인 별도 제품 라인)
- 사내에서는 "fact-check solution"이라는 표현 대신 "verifiable grounding infrastructure"로 포지셔닝함 (카테고리 트랩 회피)

## 주요 고객

- 미디어: 연합뉴스 (대한민국 최대 종합 미디어) — PoC 진행 중, 2026.04~12
- 법률: 법무법인 세종 (변호사 299명 규모 국내 대형 로펌) — 사내 생성형 AI 플랫폼 구축
- 금융: OCBC Bank (싱가포르) — 대출 심사용 ESG 거버넌스 AI 검증
- 헬스케어: Brown University School of Public Health — 메디케어 보험 청구 검증 PoC
- 지역: 한국/싱가포르/미국 중심

> ⚠️ 고객사명과 계약 금액은 외부 공유 금지.

## 수익 모델

- 매출과 기여자 인센티브를 분리 (매출은 소비자단, 기여자는 평판으로 보상 — FICO 구조)
- 3층 구조:
  1. 그라운딩 API (usage 기반 과금, credit 단위) — 고객 획득 레이어
  2. 신뢰/예측 프리미엄 (트랙레코드, 시뮬레이션 등) — moat 레이어
  3. 엔터프라이즈 라이선싱 (pull, 나중 단계)
- 초기(Phase 0) 집중: 금융 AI 빌더 대상 그라운딩 API self-serve 판매
- 예측시장(rake) 모델이 아니라 인프라 모델 — 호출량 기반 스케일

> ⚠️ 투자/재무 상세 정보는 대표(randy)와만 공유. 아래는 외부 공개된 투자 유치 현황만 기재:
> Pre-seed $800K 유치 완료, Seed $3M 목표 진행 중.

## 팀 규모

- 5인 이하 소규모 팀

## 이번 주 우선순위 (Top 3)

1. CES 2027 혁신상 제출 준비 — 제출 마감 8/18. 이번 주 안에 DeepVerify, DeepStamp 제품 이미지/데모 영상 제작 완료 후 CES 컨설턴트 Thomas에게 최종 컨설팅 받아야 함
2. 콘텐츠/마케팅 제작
3. 투자/IR 준비

## 진행 중인 프로젝트 & 다음 할 일

- **CES 2027 혁신상 출품** (마감 8/18)
  - DeepVerify 제품 이미지 / 제품 데모 영상 제작
  - DeepStamp 제품 이미지 / 제품 데모 영상 제작
  - 참고자료: `2. 프로젝트/2027 CES` 폴더 (신청서 초안 docx 포함)
  - 다음 할 일: 이미지/영상 완성 → Thomas 최종 컨설팅
- **제품/벤치마크 리서치**: TCL Benchmark v0.1 (9월 말 크리티컬 패스, randy-note 기준)
- **투자/IR 준비**: Seed $3M 유치 관련 자료 준비

## 자주 함께 일하는 핵심 인물

- CES 컨설턴트 Thomas — CES 출품물 컨설팅
- 대표/창업자 randy — 전략 및 의사결정

## 이번 분기(Q3 2026) 목표

- CES 2027 혁신상 수상
- Seed 투자 유치 진입 (IR)

## 코워크가 알아둘 회사 맥락

**업계 용어**
- TCL: Temporal Claim Ledger — 시간 기반 주장 원장, 핵심 인프라
- TKG: Temporal Knowledge Graph — 시점 지식 그래프, TCL의 기반 기술
- FactBlock: 원자 단위로 추출된 검증 가능한 팩트 단위
- MVO: Make / Verify / Own — 제품 3축 프레임
- Moat A/B: A=소유권·트랙레코드 네트워크 해자, B=인과-시간 임베딩 기술 해자

**내부 규칙 (하우스 스타일, randy-note 기준)**
- em dash(—) 사용 금지
- "fact-check solution" 같은 카테고리 트랩 표현 회피 → "verifiable grounding infrastructure" 사용
- 문서 기밀 등급 3단계: internal-only(사내 전용) / cross-project(프로젝트 간 공유, 외부 비공개) / public-safe(외부 공개 가능)
- 시크릿/API 키 등 절대 커밋 금지
- 전략 관련 원본 문서는 randy-note repo가 단일 원본(source of truth) — 다른 곳에서 중복 관리 금지

**민감 정보 취급**
- 고객사명, 계약 금액 등은 외부 공유 금지
- 투자/재무 정보는 대표(randy)와만 공유

---
*작성일: 2026-08-10*
