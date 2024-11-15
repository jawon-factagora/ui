# askfeather.ai 참고점과 factagora.tax 랜딩 개선안 (2026-12-02)

관련 이슈: factagora-website #366(연방 리서치 + IRS 통지 워크플로 앞세우기), #367(askfeather 참고 메시지 정리), #368(글 줄이고 그래픽·영상으로)

## 1. askfeather.ai에서 본 것

| 장치 | Feather가 하는 방식 | 우리에게 |
|---|---|---|
| Hero | 동사 3개 "Research · Analyze · Apply" + 한 줄 약속 "Every line carries a citation you can open." | 제목을 짧은 약속 한 줄로. 우리 세 축은 리서치 / 통지 대응 / 펌 지식 |
| 섹션 구조 | 업무 장면별 섹션, 각 섹션 = 짧은 H2 + 1~2줄 + 실제 화면 목업 | 설명 문단을 줄이고 데모 영상·화면이 설명하게 한다(#368) |
| 화면 목업 | 구체적 가짜 데이터: "21 checks passed · 2 items to resolve", 이상치 노란 박스("Meals coded at 100%…") | 영상 장면 캡션을 섹션 문구로 재사용 ("The answer first: $4,800") |
| 좌측 고정 탭 | Research / Analyze / Apply 세로 탭이 스크롤 위치를 표시 | 긴 페이지 길잡이. 이번엔 영상 탭(리서치 / IRS 통지)으로 대신 |
| IRS 통지 | "Upload the notice… drafts the response… client email as a Gmail draft" | B 영상이 정확히 이 장면. 우리는 "펌이 전에 처리한 방식을 재사용"이 차별점 |
| 신뢰 | "IRC 7216 compliant — 고객 세무자료를 허가 없는 도구에 넘기면 연방 범죄" 로 불안을 먼저 짚음 | 보안 섹션 제목을 고객의 걱정에서 시작. 단, 7216·SOC 2 문구는 사실 확인 전엔 쓰지 않음 |
| 리텐션 | "Tax Brief · Every Monday" 주간 변경 요약 | 우리 "법이 바뀌면 지난 답변 표시"와 같은 축. 주간 메일은 아직 없으니 안 씀 |
| CTA | "Try 3 questions instantly, then start your 7-day free trial. No credit card." 마지막 줄 "Start with a question. Finish with a position." | 마지막 섹션 한 줄 문구 강화. CTA 버튼 교체는 #365 결정 따름 |
| 따라 하지 않을 것 | 50개 주·준주, 세무 SW 연동, 1040 리뷰, SOC 2 Type I | 우리 범위 밖이거나 미확인 |

## 2. 데모 영상 (Claude outputs/demo-video, 11/30 제작)

- A Research (32초): 67세 senior deduction → 세법 연도 선택 → 답 먼저 $4,800 → 단계별 계산 → 줄마다 IRS 양식 출처 → 원문 열기
- B Notice (43초): CP2000 $6,000 → 통지문 붙여넣기 → 4단계 자동 실행 → 고객 파일 없으면 그렇다고 말함 → 펌의 이전 처리 재사용 → IRS 통화 스크립트 → 고객 이메일 → 펌 지식 저장 → 사람이 검토·서명
- 각각 16:9 / 4:5, 숏폼 9:16·티저 있음. 무음 + 자막, 끝 카드 "Book a demo → factagora.tax"

## 3. 개선안

> **12/02 구현 결과:** 히어로 문구는 바꾸지 않기로 함(사용자 결정). 영상 탭 대신 히어로 아래엔 A(리서치)만, B(통지)는 통지 섹션에 한 번만 넣어 같은 영상이 두 번 나오지 않게 함. 브랜치 `feat/tax-site-demo-video`.

### 홈 순서 (바뀌는 곳 굵게)
1. Hero — **문구 교체**, 아래에 **영상 탭 플레이어(Research / IRS notice, 16:9, 자동재생·무음·반복)**
2. 예시 질문 칩 (그대로)
3. **Research** — TaxFeatures 4카드 설명을 한 줄씩으로 압축
4. **IRS notice 워크플로 섹션 신설** — B 영상 4:5 + 4단계(붙여넣기 → 고객 파일 확인 → 답변·통화 스크립트 → 고객 이메일 초안) + "You review and sign. Nothing goes out without you."
5. Firm knowledge (문구 압축) — TaxLedger와 내용이 겹쳐 **TaxLedger는 뺌**
6. 소급 도식 TaxProof (그대로)
7. **TaxUseCases(4장면)는 뺌** — 통지 섹션과 겹침
8. 작동 방식·범위·보안·FAQ·블로그 (문단 축약)
9. 마지막 CTA 한 줄 교체

### 핵심 문구 초안 (en, ko도 같이)
- Hero eyebrow: `Research · Respond · Remember`
- H1: `Tax answers for the year on the return.`
- Sub: `Cited to the Code, regs and IRS guidance, with the math shown. Built for EAs and CPAs.`
- 영상 탭: `Research a 2026 question` / `Answer an IRS notice`
- 통지 섹션 H2: `A CP2000 lands. Your draft response is ready before the call.`
- 통지 섹션 끝줄: `You review and sign. Nothing goes out without you.`
- 펌 지식 H2: `Answer it once. Your firm reuses it.`
- 보안 H2: `Client files stay inside your firm.`
- 마지막 CTA: `Start with a question. Finish with a cited answer.`

### 영상 처리
- `public/videos/tax/`에 넣는다(deepverify가 같은 방식). 웹용으로 다시 인코딩(H.264, 오디오 제거, 목표 3~5MB) + 첫 장면 포스터 jpg
- `<video autoPlay muted loop playsInline preload="metadata" poster>` — 플러그인 없음. 사용자가 동작 줄이기를 켜면 자동재생 안 함

### 범위 밖
- CTA 버튼 교체(#365, Fiona가 데이터 적재 뒤 하자고 함), 블로그 개편(#368 뒷부분), 가격 페이지 주 커버리지 문구(#366, 데이터 팀 확정 뒤)
- 문구 최종안은 Fiona 확인(#367)
