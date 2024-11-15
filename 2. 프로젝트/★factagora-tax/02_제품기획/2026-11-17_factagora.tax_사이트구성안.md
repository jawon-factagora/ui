# factagora.tax 사이트 구성안

> 2026-11-17 작성 · **2026-11-18 개정** · 참고: 경쟁사조사(11/12), 경쟁비교표(11/12), 1차제품 기능스펙(노션, 11/17판), CPA.com 가이드 시사점(11/13), 타깃페르소나(11/17), 채팅첫화면 예시질문(11/17), [factagora.com/en/use-cases/tax](https://factagora.com/en/use-cases/tax), Blue J·Bizora·TaxGPT·CoCounsel Tax 공식 사이트(11/17 확인)
> **11/17 수정:** 기준 연도를 2025 → **2026 과세연도**로 바꿨다. 다가오는 신고 시즌(2027년 1~4월)의 신고서가 2026 과세연도이기 때문이다.
> **11/18 개정:** 11/16~17 Slack·노션 논의를 반영하고, 결정 9개를 확정했다(9장). 바뀐 곳은 본문에 **[11/18]** 로 표시했고, 무엇을 왜 바꿨는지는 맨 아래 「11/18 반영 내역」에 모았다.
> 범위: 공개 사이트(랜딩 + 블로그 + 가입 흐름). 앱 안 화면은 기능스펙과 민지 기획안을 따른다.

---

## 0. 요약

- **factagora.tax는 "써보게 만드는" 사이트**다. factagora.com/use-cases/tax는 데모 요청을 받는 기업용 소개 페이지로 두고, .tax는 가입 → 바로 채팅으로 이어지는 제품 사이트로 나눈다.
- **첫 화면 메시지는 "2026 과세연도, 바뀐 세법으로 답한다"**. 사는 이유는 "펌 지식이 쌓인다"로 둘째 섹션에 바로 붙인다.
- **[11/18] 사이트 완료는 11/20**(기능스펙 일정). 11/30 MVP 때는 데모 영상·비교 자료만 추가한다.
- **[11/18] MVP 사이트는 6페이지**: Home / How it works / Security / Pricing / **Blog** / Sign in. 블로그는 GEO용으로 3개월간 하루 1~2건 올리기로 해서(kim, 11/17) 12월이 아니라 처음부터 연다.
- **[11/18 확정] 주 CTA는 "Get early access"**(가입 폼 → waitlist, 초대 50명), 보조 CTA는 "Book a demo". Founding Partner는 /pricing에서 조건으로 설명한다. "design partner"는 쓰지 않는다.
- **MVP에 없는 기능은 사이트에 쓰지 않는다.** 주 세법은 계속 쓰지 않는다. **[11/18 확정]** 예외로 "법이 바뀌면 이전 답·메모 표시"는 Randy 확인에 따라 **지금부터 기능으로 쓴다**(앱 화면은 P1-2, 12/11).
- **[11/18 확정] factagora.com Tax 페이지도 .tax 메시지로 통일한다.** 같은 코드베이스에서 만든다.

---

## 1. 두 사이트의 역할 나누기

| | factagora.com/use-cases/tax | **factagora.tax** |
|---|---|---|
| 목적 | 기업·중대형 펌에서 데모 요청 받기 | 솔로·중소 펌 실무자가 **직접 가입해서 써보기** + 블로그로 검색 유입 |
| 대상 | 펌 오너(페르소나 ③ Carol), IT·보안 담당 | EA·CPA 1040 실무자(① Linda, ② Daniel) |
| 메시지 축 | **[11/18 확정] .tax와 통일**: 2026 과세연도 1040 + 펌 지식 축적 + 소급 개정 시 이전 답 표시 | 2026 과세연도 1040 + 펌 지식 축적 + 소급 개정 시 이전 답 표시 |
| 주 CTA | Request a demo (기업·중대형 펌). "Become a design partner"는 내린다 | **Get early access** + 보조 Book a demo |
| 톤 | 기술 설명, AI 검색과 구조 비교 | 실무 질문 예시, 화면 위주 |

두 사이트는 서로 링크한다. .tax 푸터와 Security 페이지에 "For firms with 10+ seats → factagora.com" 링크, factagora.com 유스케이스 페이지 상단에 "Try it → factagora.tax" 배너.

**재사용할 것**: factagora.com 페이지의 OBBBA 보너스 감가상각 예시(40% → 100%, 근거 IRC §168(k)·P.L. 119-21), "AI 검색 vs Factagora" 비교 표, FAQ 중 데이터·검증 질문. **[11/18]** 용어도 .com 개편 때 바꾼 실무 용어를 그대로 쓴다: rule·fact → provision·Code section·guidance, in force → in effect·effective date, past answers → filed returns·client memos. 분류명은 경쟁사와 같은 "AI tax research".

---

## 2. 레퍼런스에서 가져올 것

| 사이트 | 구성에서 눈에 띄는 것 | factagora.tax에 적용 |
|---|---|---|
| **Blue J** | 첫 화면에 숫자(6,000+ 펌, 주 3시간 절약) + "Start 7-day free trial". 펌 규모별 페이지, 고객 사례 모음. **블로그를 막 시작함** | 숫자는 쓰지 않는다. 숫자 자리는 비워 두되, **[11/18] Kim & Co PoC가 보류돼 12월 측정값은 나오지 않는다.** 첫 고객 사례가 생기면 채운다. 블로그 글 형식("at a glance" 표, 실무 습관, FAQ 3개, 짧은 제품 문단 + CTA)은 kim 초안 12편이 이미 따르고 있다 |
| **CoCounsel Tax** | 기능을 "결과물 / 리서치 / 협업 / 연동 / 보안" 순서로 나누고 각 블록에 고객 인용 | 기능 섹션을 **"질문 → 답 → 고객에게 보내기"** 순서로. 결과물(이메일 초안)을 앞에 둔다 |
| **Bizora** | 가격을 랜딩에서 바로 노출(월 $29.99~), 기능별 하위 페이지, Knowledge base | 가격 미정이라 MVP에는 **Early access 안내**만. Knowledge base 형식은 /2026-changes 허브로 참고 |
| **TaxGPT** | 탭 UI로 기능 3~4개 전환, SOC 2 Type II를 보안 섹션 맨 앞에 | 탭 UI는 How it works에 적용. SOC 2는 **없으므로 인증처럼 쓰지 않고** 진행 상황만 적는다 (6장) |
| **factagora.com/tax** | 첫 화면에 실제 답변 카드(질문, 답, 인용 F1·F2, 기준일). 비교 장면. 펌 판단 4구분(Primary authority / Firm position / AI analysis / Final outcome) | **첫 화면 답변 카드 방식을 그대로** 쓴다. 4구분 이름은 앱의 3구분(원문 그대로 / 펌 지식 / AI 설명)과 맞춰 정한다 |

공통 패턴: **첫 화면에 제품 화면**, **체험 또는 데모 CTA**, **보안을 별도 페이지로**. 이 세 가지는 따른다.

---

## 3. 메시지 위계

| 순서 | 메시지 | 근거 | 화면 위치 |
|---|---|---|---|
| 1 | **2026 과세연도 1040 질문에, 바뀐 세법으로 답한다** (근거·서식 작성요령·적용 연도 포함) | 기능스펙 대외 한 줄. 신고 시즌 1월 말 시작 | Hero |
| 2 | **펌의 답이 쌓이고, 다음 질문에 먼저 쓰인다** ("New hires get senior answers on day one") | 경쟁 3사에 없는 기능. 블로그 12편의 두 강점 중 하나와 같다 | Home 2번째 섹션 |
| 3 | **[11/18] 범용 AI 답은 결론 뒤의 조건·연도·절차에서 틀린다. 그 부분까지 근거를 붙인다** | 민하 조사(11/16~17): 좋은 모델은 기본 결론을 대체로 맞혔고, 오류는 덧붙인 설명(다른 연도 한도, 예외 조건, 제출 절차)에서 나왔다. ChatGPT·Claude 중 어느 쪽이 더 정확한지는 질문 범위마다 달랐다 | 비교 섹션 |
| 4 | 고객에게 바로 보낼 수 있다 (이메일 초안) | Blue J 사용자 79%가 고객용 결과물에 씀 | How it works |
| 5 | 고객 데이터는 펌 안에만 | 실사 가이드 Top 5 중 ①⑤. .com 보안 섹션 제목 "Client data stays inside your firm." | Security 섹션·페이지 |

**[11/18] 3번을 바꾼 이유**: 원래 "범용 AI는 옛 세법으로 답한다"였다. 조사에서 오류 원인이 옛 세법인지 확인되지 않은 건이 많았다(조사 문서도 "옛 세법 오류"라고 부르지 않기로 함). 사이트에서는 "옛 세법" 단정 대신 "적용 연도·조건까지 근거로 확인한다"로 쓴다. "옛 세법" 사례는 실제로 확인된 것만 비교 장면에 쓴다.

**쓰지 않는 표현**: "50 states", "real-time", "all tax law", "100% accurate", "replaces your CPA", 정확도 수치(78/78 등), 경쟁사 이름(Stealth 가이드, kim 11/16), **2025 세액 숫자**(블로그 가이드와 맞춤. 2025 지원 안내는 괜찮음). 주 세법은 1차에 없으니 "Federal" 명시. **[11/18]** 우리 제품과 범용 AI를 같은 질문으로 비교한 결과가 아직 없으므로(P0-13, 11/30) 정확도 우위·시간 절감을 주장하지 않는다.

**용어**: 화면·사이트 모두 `Firm knowledge`로 통일. "TY2026" 대신 "Tax year 2026".

> **[11/18] 대외 문구 충돌 주의**: 11/17 Fiona의 LinkedIn 후속 메일 초안에 "it covers state rules like California's"가 있다. 주 세법은 P2라 사이트·블로그와 어긋난다. 사이트를 열기 전에 아웃리치 문구도 같은 범위로 맞춰야 한다 (kim·Fiona).

---

## 4. 사이트맵

### MVP (11/20 공개, 11/30 데모 자료 추가)

```
factagora.tax
├── /                  Home
├── /how-it-works      답변 화면 상세 (근거 패널, 연도 배지, Firm knowledge)
├── /security          보안·데이터 처리 (Trust 패키지 요약)
├── /pricing           Early access 안내, 가격 확정 전
├── /blog              [11/18] GEO용 블로그. 글 목록 + 글 상세
│   └── /blog/{slug}
├── /signin  →  앱 로그인 (Google 또는 이메일 6자리 코드)
└── 푸터: Privacy · Terms · factagora.com 링크 · Contact
```

- **[11/18] /waitlist 별도 페이지는 만들지 않는다.** 가입 폼은 Home 하단과 /pricing에 넣는다 (페이지 수 줄이기).
- **[11/18 확정] Privacy·Terms는 11/20에 factagora.com 기존 문서로 임시 연결**하고, P0-11c(11/23–27)가 끝나면 Tax용으로 바꾼다.

### 12월 이후

| 페이지 | 시점 | 왜 |
|---|---|---|
| **/2026-changes** (What changed for tax year 2026) | 12월 둘째 주 | OBBBA 항목별 페이지(Schedule 1-A 팁·초과근무·차량 이자·시니어, SALT 한도, 표준공제, 자녀세액공제) + **2025와 달라진 점**(2026 W-2 Code TP·TT, 초과근무 산정 유예 종료, 차량 이자 최종 규정 TD 10054, 물가 조정 금액). 블로그 글이 이 허브로 연결된다 |
| **/sources** 또는 앱 P0-15 링크 | 12월 | **[11/18]** 앱의 연방 공용 컬렉션 소개 페이지(P0-15)와 같은 내용. 어떤 자료를 언제 기준으로 갖고 있는지. 하늘이 Fiona에게 약속한 영어 데이터 표(소스·형식·갱신 주기·상태)를 공개용으로 쓴다 |
| **/compare** (vs ChatGPT) | P0-13 비교 자료 후 | 경쟁사 이름 비교 글은 "PoC 결과 후"로 정했다(kim). 범용 AI 비교만 먼저, 캡처 날짜 표기 |
| **/customers** | 첫 고객 사례 확보 후 | **[11/18]** Kim & Co PoC 보류로 시점 미정. Randy가 Plug and Play 소개(12~1월) 전에 사례·데모 영상이 필요하다고 했으니 그때 기준으로 잡는다 |
| 펌 규모별 페이지 | 하지 않음 | 타깃이 솔로·중소 펌 하나 |

---

## 5. Home 섹션 구성

| # | 섹션 | 내용 | 레퍼런스 |
|---|---|---|---|
| 1 | **Hero** | 헤드라인 + 서브 + CTA 2개 + **실제 답변 카드**(질문 → 요약 → 근거 칩 → `Tax year 2026 · Federal · Sources as of Nov 28, 2026`) | factagora.com 답변 카드. **[11/18]** 기준일은 스펙 P0-3 값(Nov 28)에 맞춤 |
| 2 | **Firm knowledge** | 답변 아래 근거 줄(`57% answered from your firm's knowledge`) + `Save to firm knowledge` 버튼 + 메인 패널(`+5 this week`, `Reused 38×`) 화면. 카피: 사람이 떠나도 판단이 남는다 | 기능스펙 P0-14 a·b·d |
| 3 | **Same question, two answers** | **[11/18]** 왼쪽 범용 AI(결론은 맞지만 다른 연도 한도나 조건을 틀린 설명), 오른쪽 Factagora(연도·조건별 근거). 예시 1개 고정 + 탭 2~3개. 후보: SALT 2026 한도를 2029년까지 같다고 한 답, 부부 팁 공제의 소득 기준, CP2000 대응 절차 | 민하 조사 11월 2·3주차, factagora.com 비교 장면 |
| 4 | **How it works (3단계 탭)** | ① Ask: 예시 질문 칩 ② Check: 근거 패널에서 IRC·서식 작성요령 원문 확인, 권위 등급(Statute / Regulation / IRS Guidance / Form Instructions·Pub, 초안은 `Draft`) ③ Send: 고객 이메일 초안 | TaxGPT 탭 UI. **[11/18]** 권위 등급은 답변 엔진에 들어감(민철 11/17) |
| 5 | **What's covered** | IRC Title 26, 26 CFR, IRB(최근 3년 + OBBBA Notice), 1040 서식·작성요령·Publication 26개, 매일 변경 확인, 이전 버전 보관. **"Federal only for now. State tax isn't covered yet."** 2026 서식은 초안이면 Draft로 표시 | 원페이저 원칙. **[11/18]** 문구는 하늘이 Fiona에게 보낸 영어 소스 목록과 같게 쓴다 |
| 6 | **Security** | 4칸: 미국 리전 전용 환경 / 펌 단위 분리 / 고객 데이터 학습 사용 안 함(no-training, zero-retention) / 근거가 약하면 확답하지 않음 → Security 페이지 링크 | factagora.com 보안 섹션 |
| 7 | **FAQ** | 6~7개 (아래) | factagora.com FAQ |
| 8 | **Latest from the blog** | **[11/18]** 최근 글 3개 카드. 블로그 유입과 Home을 잇는다 | Blue J |
| 9 | **Final CTA** | 가입 폼 (이메일, 펌 이름, 역할 EA/CPA/기타, 펌 규모) | — |

### Hero 카피 초안

> **Tax year 2026 answers, with the law that changed.**
> Ask any 2026 individual tax question. Get the answer with the Code section, the IRS form instruction, and the tax year it applies to. Every answer your firm saves makes the next one faster.
>
> [Get early access] [See how it works]

> **[11/18]** CTA는 "Get early access"로 확정. 메시지 순서(바뀐 세법 → 펌 지식)는 블로그 12편이 두 강점을 같은 순서로 쓰고 있어 그대로 둔다.

### 예시 질문 칩

첫 화면 칩 6개는 「2026-11-17_채팅첫화면_예시질문.md」 추천 6개(23·2·3·22·5·21번)를 쓴다. 11/17에 Fiona에게 같은 6개를 보내 실무자 의견을 요청했다.

- **[11/18] Fiona 의견(11/17)**: 간단한 질문부터 복잡한 상황까지 섞여야 한다. 초기 수집 데이터로 답할 수 있는 복잡한 예시를 보내주기로 했다 → 받으면 6개 중 1~2개를 바꾼다.
- 칩 질문과 답은 **2026 기준 평가셋을 통과한 것만** 쓴다. 숫자는 공개 전 원문 대조.

### FAQ 초안

1. How is this different from ChatGPT? → 2026 과세연도 세법 원문에서 근거를 찾아 붙이고, 금액·조건마다 적용 연도를 표시한다. 근거가 약하면 확답하지 않는다.
2. How is this different from other AI tax research tools? → 펌이 저장한 답이 다음 질문의 근거로 쓰이고, 어떤 답이 펌 지식에서 왔는지 보인다. (경쟁사 이름은 쓰지 않는다)
3. What does it cover? → 연방 개인소득세(1040) 중심, 2026과 2025 과세연도. 주 세법은 아직 없다.
4. Does it fill out tax forms? → **[11/18]** 아니다. 서식·작성요령·Publication은 답의 근거로 쓴다. (Fiona가 11/17 실제로 물은 질문)
5. Where does our client data go? → Security 요약 + 링크.
6. How do I check an answer? → 모든 답에 IRC 조항·규정·IRS 작성요령 링크와 기준일, 권위 등급.
7. When can I start? → Early access 신청 순서대로 초대한다(1차 50명). 초대 메일의 링크로 Google 또는 이메일 코드로 로그인.
8. What happens when the law changes after we've answered? → **[11/18]** 소급 개정이 있으면 영향을 받는 이전 답과 메모를 표시한다.

---

## 6. 서브 페이지

### /how-it-works
Home 4번 섹션의 긴 버전. 실제 화면 캡처 4장(채팅 첫 화면 + Firm knowledge 패널 / 요약 상자 + 기준 줄 / 근거 사이드 패널 / 이메일 초안). 각 캡처 아래 두 줄 설명. 데모 영상은 11/30에 맨 위에 추가.

> **[11/18]** 11/20 공개 시점에는 요약 상자·이어서 묻기·예시 칩·기준 줄이 들어간 1차 배포(11/18) 화면만 찍을 수 있다. 이메일 초안(P0-9)과 Firm knowledge(P0-14)는 11/27 동결 뒤에 찍어 교체한다. 그 전에는 와이어 수준 그림 + "Shown with sample data"로 둔다.

### /security (Trust 페이지)
CPA.com 실사 가이드 "먼저 확인할 5가지" 순서로 답한다.

| 블록 | 내용 | 준비 상태 |
|---|---|---|
| 데이터가 어디로 가나 | 데이터 흐름도 1장, 미국 리전, 펌 단위 분리 | 흐름도 없음 → 지원 |
| AI를 어디에 쓰나 | "원문·연도·시행일은 데이터 그대로, 요약·설명만 AI" 기능별 표 | 민철 작성 예정 |
| 로그인 | **[11/18]** Google 또는 이메일 6자리 코드. 비밀번호를 저장하지 않는다. 가입 여부가 드러나지 않고, 코드 발송·입력 횟수를 제한한다 | 완료 (11/17 운영 배포) |
| 인증 | **[11/18 확정]** "SOC 2 Type II in progress" + 현재 통제 항목만 적는다. 착수·완료 시점은 쓰지 않는다 (내부: Vanta·Drata·Mycroft 견적 비교 중, 6~12개월) | 통제 항목 목록 → 지원 |
| 고객 데이터 학습 | no-training, zero-retention 경로만 사용, 하위 처리자 목록 | 목록 없음 → 지원 |
| 요청 가능 자료 | DPA, 약관, 개인정보 처리방침 → "Request our security package" 폼 | 일부 미확인 |

> 흐름도·하위 처리자 목록이 없으면 해당 블록은 "Available on request"로 둔다. 비어 있는 블록은 보이지 않게 한다.

### /pricing
가격 확정 전이므로:
- "Early access: free during the early access period" + 이후 7일 체험(스펙 P1-9 결제, 12/11)
- **[11/18 확정]** Founding Partner 조건을 여기서 설명한다(kim GTM 계획: 30석, founding price, 제품에 직접 의견). 버튼은 Get early access와 같은 폼, 리드 구분값만 "Founding Partner"
- "Team / firm plans → talk to us"
- **[11/18]** 가격 방향은 "소형 타깃에 싸게 많이 판다"(11/17 Randy 미팅). 가격을 정하면 Blue J(연 약 $1,500)와 Bizora(월 $29.99~), TaxFigure(연 약 $96 + 크레딧)를 기준선으로 본다. 사이트에 경쟁사 이름은 쓰지 않는다

### /blog **[11/18 신규]**
- 목적: GEO(생성형 검색 노출). kim 요청으로 3개월간 하루 1~2건 발행. Blue J도 블로그를 막 시작해서 지금 쌓으면 이 분야 온라인 존재감을 먼저 잡을 수 있다
- 첫 글: kim 초안 12편(11/16, Slack 캔버스 「Factagora.tax Blog — 12 Pain-Point Posts」). Randy가 제품 문구 3개 확인 완료(11/17), Fiona 톤·SEO 피드백 반영 후 발행
- 구조: 글 목록(최신순, 태그 2~3개: OBBBA / Firm knowledge / Practice) + 글 상세. 글 하단 CTA는 Get early access. **kim 초안 12편의 CTA("Request a demo / Become a design partner")는 발행 전에 바꾼다**
- **[11/18 확정] 운영: 노션 DB 연동.** 노션 「Factagora.tax Blog」 DB에 글을 쓰고 상태를 `Published`로 바꾸면 사이트에 반영된다. 필요한 칸: 제목, slug, 요약, 태그, 발행일, 수정일, 상태. 반영 주기는 빌드 시 재생성 + 1시간 캐시 정도로 충분하다
- 각 글에 `Article` 구조화 데이터, 작성일·수정일 표기. 세액 예시는 2026 기준, 가상 사례 표시
- 블로그 글의 "법이 바뀌면 이전 답 표시" 문구는 그대로 쓴다 (결정 2)

### /signin
**[11/18]** 로그인은 Google과 이메일 6자리 코드(11/17 운영 배포, 비밀번호 없음). 처음 온 이메일은 코드 확인 → 이름·약관 동의 → 바로 채팅. **[11/18 확정]** 앱은 당분간 `app.factagora.com`. .tax의 Sign in은 그 주소로 링크만 건다. 초대받지 않은 이메일은 waitlist 안내로 보낸다(초대 50명).

---

## 7. 전환 흐름

```
방문 (Apollo 아웃바운드 메일 / LinkedIn / 블로그·검색 / 숏폼)
 → Home Hero 답변 카드  또는  블로그 글 → 글 하단 CTA
 → 가입 폼 (이메일·펌·역할·규모)
 → 확인 메일 (예시 질문 3개 포함)
 → waitlist 등록 → 초대 메일 (1차 50명)
 → 첫 로그인: 빈 상태 "Save your first answer to start building firm knowledge"
```

- **[11/18] 측정**: .tax도 GA4로 방문자를 추적한다(kim 질문, 11/17 확인). 채널별 UTM: Apollo / LinkedIn / 블로그 / 숏폼. 첫 지표는 랜딩 → 가입 전환율, 블로그 → 가입 전환율.
- 가입 폼 리드는 #app-factagora-leads 알림에 "Use case: Tax · factagora.tax"로 구분해 싣는다(.com "Design partner" 구분값과 같은 방식).
- Apollo 메일 링크는 Home이 아니라 `/how-it-works`로 보내는 것도 테스트.
- **[11/18] 데모 연결**: Nimrod(Y-Tax) 등 데모 요청 리드가 이미 있다. Fiona가 "데모와 MVP가 준비된 뒤 예약"을 요청했으니, 11/20 사이트 공개를 데모 예약 시작 기준으로 쓴다.

---

## 8. 대외 표현 가드레일 (MVP 기준)

| 기능 | 사이트에 쓰나 | 이유 |
|---|---|---|
| 근거 달린 답, 적용 연도 배지, 원문/AI 설명 구분, 권위 등급 | O | P0-2·3·4 |
| Firm knowledge 저장·재사용 표시 | O | P0-14 (11/27 동결 전까지 화면은 샘플) |
| 고객 이메일 초안 | O | P0-9 |
| 근거 약하면 확답 안 함, 주 세법 안내 | O | P0-5 |
| Google·이메일 코드 로그인, 비밀번호 없음 | O (Security) | P0-1a 완료 |
| 웹 검색 토글, PDF 업로드, DOCX 내보내기, 승인 단계 | "Coming in December" 작게 | P1 |
| 법이 소급해 바뀌면 이전 답·메모 표시 | **O (11/18 확정)** | Randy 11/17 확인. 단, 앱 화면은 P1-2(12/11)라 11/30 데모에서는 .com 도식(40%→100%, Needs review)으로 설명한다. 데모 전에 P1-2 일정을 민철·하늘과 다시 확인 |
| 주 세법, 계산, 세무 SW 연동, 1040 자료 접수(Module 2), 서식 자동 작성 | X | 1차 제외 |
| SOC 2 | "in progress"만 (Security 페이지, 시점 없이) | 인증 없음 |
| 고객 수·절감 시간·정확도 숫자, 경쟁사 이름 | X | 비교·사례 없음, Stealth 가이드 |

---

## 9. 결정 (11/18 확정)

| # | 항목 | 결정 | 후속 할 일 |
|---|---|---|---|
| 1 | CTA·공개 범위 | 주 CTA **Get early access**, 보조 **Book a demo**. waitlist + 초대 50명. Founding Partner는 /pricing 조건으로 | kim·Fiona에게 공유: 블로그 초안 12편과 아웃리치 CTA를 같은 이름으로 바꾸기 |
| 2 | 소급 개정 시 이전 답 표시 | **지금부터 기능으로 쓴다** (Randy 확인) | 앱 화면은 P1-2(12/11). 11/30 데모에서 물어보면 .com 도식으로 설명. P1-2 일정 민철·하늘과 재확인 |
| 3 | 앱 주소 | 당분간 **app.factagora.com**. .tax Sign in은 링크만 | 도메인 이전은 사용자가 늘면 다시 본다 |
| 4 | SOC 2 표기 | **"SOC 2 Type II in progress"만**, 시점은 쓰지 않음 | 지원: 현재 통제 항목 목록 |
| 5 | 블로그 운영 | **노션 DB 연동** (Published면 사이트 반영) | 노션 블로그 DB 만들기, 연동 구현(민철 확인) |
| 6 | 약관·개인정보 처리방침 | 11/20엔 **factagora.com 문서 임시 연결** | P0-11c(11/23–27) 끝나면 Tax용으로 교체 |
| 7 | 제작 방식 | **factagora.com과 같은 코드베이스** | Tax 페이지 템플릿·디자인 시스템 재사용 |
| 8 | Hero 메시지 순서 | 바뀐 세법 → 펌 지식 (블로그와 같은 순서) | A/B는 트래픽이 쌓인 뒤 |
| 9 | .com Tax 페이지와의 관계 | **.tax 메시지로 통일**한다 | .com Tax 페이지 문구 수정(Hero에 펌 지식 추가, "Become a design partner" 제거). Fiona 메시징 문서 기반이라 Fiona·kim 동의 필요 |

---

## 10. 일정·담당 (제안)

**[11/18]** 기능스펙 일정이 "Tax 사이트 11/20 완료"라 전체를 당겼다.

| 할 일 | 담당 | 기한 |
|---|---|---|
| 사이트맵·섹션 확정, 결정 9개 공유 (CTA·.com 통일은 kim·Fiona 동의) | 자원·kim·Fiona | 11/18 |
| 와이어프레임 (Home, How it works, Blog) | 민지 | 11/19 |
| 카피 확정 (Hero, FAQ, 칩 답 원문 대조), 아웃리치 문구 범위 맞추기 | 자원·민하 / kim·Fiona | 11/19 |
| 개발·배포: Home, How it works, Security, Pricing, Blog, 가입 폼, GA4·UTM, 약관 링크 | 자원 (스펙 담당) + 민철 | 11/20 |
| 노션 블로그 DB + 사이트 연동 | 자원·민철 | 11/20 |
| 블로그 첫 글 발행 (kim 초안 12편, CTA 교체 후) | kim | 11/20~ |
| factagora.com Tax 페이지 메시지 통일 | 민철 | 11/24 |
| Security 페이지 자료 (흐름도, 하위 처리자 목록, SOC 2 문구) | 지원 | 11/27 |
| 화면 캡처 교체·데모 영상 (샘플 펌 지식 20개 채운 워크스페이스) | 민지·민하 | 11/27 (기능 동결 후) |
| 데모 영상·비교 자료(P0-13) 사이트 반영 | 자원·지유·민하 | 11/30 |
| /2026-changes 허브 1차 (5개 항목) | 자원·지유 | 12/11 |

> 11/23–27은 앱 P0 기능 개발이 몰린 주다. 11/20까지 다 못 하면 Home + 가입 폼 + Blog를 먼저 열고 나머지는 11/27에 연다. 블로그를 먼저 여는 이유는 하루 1~2건 발행이 이미 시작되기 때문이다.

---

## 확인한 것 / 고칠 것

- Blue J 홈페이지는 11/17 기준 **누적 투자 $176M(Series E)**, "6,000+ firms"로 표기한다. 경쟁사조사 문서의 "$122M Series D"는 갱신이 필요하다.
- Blue J·TaxGPT·Bizora 숫자(시간 절감 등)는 모두 업체 자체 발표다. 사이트 비교 문구에 쓰지 않는다.
- **[11/18]** 하늘이 Fiona에게 보낸 소스 목록(11/17)은 "2025 Form 1040 Forms… (26 documents)"로 적혀 있다. 스펙은 2026 초안 + 2025 최종본이다. 사이트 What's covered는 스펙 기준으로 쓰고, 하늘에게 공개용 표도 2026 초안을 포함해 달라고 한다.

---

## 11/18 반영 내역

| # | 바꾼 것 | 출처 |
|---|---|---|
| 1 | 사이트 완료를 11/30 → **11/20**, 일정표 전체 당김 | 노션 기능스펙 5장 일정 ("Tax 사이트 11/20 완료"), 주간 미션 「제품 출시 전에 Tax 제품 소개 사이트를 만든다」(11/16–20, P0) |
| 2 | **블로그를 MVP로** (12월 이후 → 처음부터), Home에 블로그 섹션 | Slack #websiteanalytics 11/17 kim "factagora.tax에 블로그 칼럼, 3개월간 하루 1~2건", #sales_pipeline 11/16 kim 블로그 초안 12편 + 11/17 Randy 확인 |
| 3 | CTA 용어 미정 상태를 결정 1로 | Slack #marketing 11/16–17: kim "무료 체험 없음, Request a demo + Become a design partner", Fiona "design partner doesn't make sense", kim "Founding Partner / CPA Advisory Board 중 하나로" |
| 4 | "이전 답 표시" 가드레일을 X → 결정 2 | Slack #sales_pipeline 11/17 Randy "Confirmed. 제품 문구 3개 그대로" (flagging past answers when law changes 포함), 스펙 P1-2·P2 |
| 5 | 메시지 3번을 "옛 세법" → "결론 뒤 조건·연도·절차" | 노션 「Tax 사용 사례 조사 — 11월 3주차」(11/17), [weekly] 미팅 11/16 "좋은 모델은 대체로 정답, 시행일·변경 이력 고정 포맷을 차별점으로" |
| 6 | 비교·정확도 주장 금지 강화, 경쟁사 이름·2025 세액 금지 | 같은 조사 문서 4장, Slack 11/16 kim Stealth 가이드 |
| 7 | /customers·PoC 측정값 시점을 "PoC 결과 보고(12/11)" → 첫 사례 확보 후 | 노션 기능스펙 7장 "Kim & Co 보류", Slack 11/13 kim "Jayson's team direction has changed", 11/17 Randy Plug and Play 12~1월 |
| 8 | 로그인: Google만 → Google + 이메일 6자리 코드, 비밀번호 없음. Security에 로그인 블록 추가 | 노션 주간 미션 「비밀번호 로그인을 숨기고 Google 로그인만 보이게 만든다」(11/17 완료, website #215·#217) |
| 9 | 기준일 Nov 30 → **Nov 28**, 권위 등급 추가 | 노션 기능스펙 P0-2·P0-3 |
| 10 | SOC 2 문구를 "준비 중, 6~12개월"로 구체화 | Slack #00_daily_scrum 11/17 지원(Vanta·Mycroft·Drata 견적), [weekly] 미팅 11/16 |
| 11 | 데이터 범위 문구를 하늘 소스 목록과 맞춤, FAQ "서식 자동 작성 안 함" 추가, /sources(P0-15) 추가 | Slack #sales_pipeline 11/17 하늘·Fiona 스레드, 기능스펙 P0-15 |
| 12 | GA4·리드 알림 구분값 | Slack #websiteanalytics 11/17 kim·자원 |
| 13 | 예시 칩: Fiona 피드백(쉬운 것~복잡한 것 섞기) 대기 | Slack #sales_pipeline 11/17 Fiona |
| 14 | 가격 방향 "소형 타깃 박리다매", TaxFigure 기준선 추가 | 노션 「신규 합류 예정자 논의 및 데모·QA 계획」(11/17), [weekly] 미팅 11/16 |
| 15 | 아웃리치 메일의 "California 주 세법" 문구 충돌 표시 | Slack #app-factagora-leads 11/17 Fiona 메일 초안 |
| 16 | 약관·개인정보 처리방침을 11/20에 필요로 (결정 6) | 주간 미션 「Tax 사이트」 메모 |
| 17 | /waitlist 페이지 제거(폼은 Home·Pricing에) | 페이지 수 축소 (제안) |

**확인했지만 사이트에 반영할 게 없던 것**: TCKG 0.3.18·0.3.19 배포(조건·공간 간 근거 연결, 내부 기술), 조직 챗 개편 보류(민철 DM), 신규 입사·워크숍 일정, 외부 CPA 계약은 1월쯤 내부 테스트 뒤(사이트 Advisory 문구에 영향 가능 → 결정 1에서 같이 보면 됨).

## 출처
- [factagora.com/en/use-cases/tax](https://factagora.com/en/use-cases/tax) (11/16 메시징 개편판)
- [Blue J](https://www.bluej.com) · [Blue J 가격](https://www.bluej.com/pricing)
- [Bizora](https://www.bizora.ai) · [Bizora 가격](https://www.bizora.ai/pricing)
- [TaxGPT](https://www.taxgpt.com)
- [CoCounsel Tax](https://tax.thomsonreuters.com/en/products/cocounsel-tax)
- 노션: [[Tax 판매] 1차 제품 기능스펙](https://app.notion.com/p/417dc4a9222580d88be1d12b157ba8a5), [Tax 랜딩 페이지 문구를 새 메시징 문서대로 바꾼다](https://app.notion.com/p/41adc4a92225817089d0fb9d47efd461), [비밀번호 로그인을 숨기고 Google 로그인만 보이게 만든다](https://app.notion.com/p/41adc4a922258191a613e58ebe5e8e9a), [Tax 사용 사례 조사 — 11월 3주차](https://app.notion.com/p/41adc4a92225815691c2d231d0859350), [[weekly] 콘텐츠 제작 및 TKG 빌드 현황 11/16](https://app.notion.com/p/41adc4a9222581fa9abada415d794824), [신규 합류 예정자 논의 및 데모·QA 계획 11/17](https://app.notion.com/p/41bdc4a9222580a4bb1bfbb73b75767a)
- Slack: #marketing(11/14 Tax 랜딩 메시징 스레드), #sales_pipeline(11/14 데이터 소스 스레드, 11/16 블로그 초안, 11/17 예시 칩), #websiteanalytics(11/16 factagora.tax 스레드), #00_daily_scrum(11/17), #app-factagora-leads(11/17)
- 내부 파일: 2026-11-11 원페이저, 2026-11-12 경쟁사조사·경쟁비교표, 2026-11-13 1차제품 기능스펙·CPA.com 가이드 시사점, 2026-11-17 타깃페르소나·채팅첫화면 예시질문
