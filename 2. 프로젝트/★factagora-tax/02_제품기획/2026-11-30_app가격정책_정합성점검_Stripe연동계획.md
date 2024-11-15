# app.factagora.com 가격정책 정합성 점검 + Stripe 연동 계획

2026-11-30 · 기준: `factagora-website` origin/main `0e5d432`
- Tax 가격: `src/app/[locale]/(taxsite)/tax-site/pricing/page.tsx` + `messages/en.json` `TaxSite.pricing_page` (PR #303, kim 1차안)
- 앱 요금: `src/dashboard/lib/pricing.ts`, `organization-options.ts`, `limits.ts`, `ledger.ts`, 청구 화면 `(app)/app/organization/[id]/(narrow)/billing/page.tsx`

## 1. 결론

**앱은 factagora.tax 가격정책을 따르지 않는다.** 앱에는 범용 Enterprise 요금제(Free / Pro $49 / Team $199 / Enterprise)가 들어 있고, 단위도 크레딧이 아니라 사용량 금액(마이크로달러)이다. Stripe도 앱에는 아직 없다(청구 화면 주석: "결제 수단·카드는 결제 연동이 붙기 전까지 자리만 잡아둔다").

## 2. 항목별 비교

| 항목 | factagora.tax (정책) | app.factagora.com (현재 코드) | 일치 |
|---|---|---|---|
| 요금제 축 | 활성 고객 수 구간: 50/100/150/300/600 → $99/$149/$199/$349/$599 월, 600 초과 $0.90/고객 | 플랜 4종: free $0, pro $49, team $199, enterprise 계약 | ❌ |
| 좌석 | 모든 플랜 무제한 | free 3 / pro 10 / team 30명 (`requireMemberSlot`가 막음) | ❌ |
| 과금 단위 | 크레딧: 질문 1, 문서 작업 5 | 마이크로달러: 쪽당 색인 $0.05, 챗 토큰당, API 검색 $0.01 | ❌ |
| 포함량 | 고객 1명당 월 6크레딧 | pro $30 / team $100 상당 사용량 | ❌ |
| 연간 | 30% 할인 일시불 | 없음(월 정액만) | ❌ |
| 무료 체험 | 7일, 50크레딧, 회사당 1회, 카드 없음 | free: $10 가입 시 1회, 기간 없음 | ❌ |
| 80% 도달 | 메일 + 앱 알림 | DB 칸(`balance_notice_level` 1=80%, 2=100%)만 있고 쓰는 코드 없음 | ❌ |
| 100% 도달 | 질문은 느리게 계속, 문서 작업은 충전·다음 달까지 대기 | Spend Cap 켜짐이면 잔액 0에서 모든 작업 차단 | ❌ |
| 충전 | 100크레딧 $25 / 500크레딧 $100, 3개월 이월, 자동 충전(월 상한) | 청구 화면에 Top up 버튼 자리만 | ❌ |
| 구간 초과 | 10%까지 무료, 넘으면 다음 달부터 다음 구간 | 없음 | ❌ |
| 활성 고객 정의 | 최근 12개월 활동이 있는 고객 | 고객(클라이언트) 데이터는 있음(#346), 활성 판정·집계 없음 | ❌ |
| 결제 | (사이트는 Contact sales CTA) | Stripe 없음 | — |

참고: 레포의 기존 Stripe 코드(`src/lib/stripe/*`, `/api/stripe/*`, `/api/billing/webhook`)는 factagora.com Playground API 크레딧용이다. 같은 Stripe 계정 webhook을 factagora.ai도 받는다(이전 TCKG 결제 작업에서 확인).

## 3. Stripe 연동 구현안 (결정 후 진행)

1. **요금 상수**: Tax 구간·크레딧 규칙을 한 곳(`src/dashboard/lib/tax-pricing.ts`)에 두고 tax-site 가격 페이지도 이 값을 읽게 해 두 곳이 어긋나지 않게 한다.
2. **Stripe 상품**: 구간 5개 × 월/연 Price + 충전 2종 Price (test 모드에서 먼저 생성).
3. **구독 결제**: 청구 화면 → Checkout(mode=subscription) → webhook으로 조직 플랜·주기 반영, Customer Portal로 해지·카드 변경.
4. **크레딧 원장**: 질문 1 / 문서 작업 5 차감, 매월 고객 수×6 지급, 충전분은 3개월 만료로 따로 적립.
5. **한도 동작**: 80% 알림, 100% 시 문서 작업 차단·질문 감속, 좌석 제한 해제.
6. **체험**: 조직 생성 시 7일·50크레딧, 회사당 1회.
7. 2차로 미룰 것: 자동 충전, 구간 자동 상향(10% 허용), 600 초과 고객당 과금.

## 4. 결정이 필요한 것

- **Q1 적용 범위 → 결정(11/30)**: 모든 조직에 Tax 가격 적용, **Factagora, Inc.만 제외**. 구현: 기존 `enterprise`(계약) 플랜은 이미 한도·차단을 건너뛰므로 Factagora, Inc.는 이 플랜으로 둔다. free/pro/team은 Tax 구간 플랜으로 바꾼다. 프로덕션에서 Factagora, Inc. 조직의 현재 plan 값은 미확인.
- **계약 조직 → 결정(11/30)**: `enterprise` 플랜(계약) 조직은 계약대로 두고 Tax 가격·Stripe를 적용하지 않는다.
- **Q2 → 결정**: 크레딧 원장을 새로 둔다. 기존 마이크로달러 원장은 원가 기록용으로 그대로 쓴다.
- **Q3 → 결정**: 1차 = 구간별 월·연 구독 + 충전 100/500 + 7일 체험 50크레딧 + 80%·100% 알림. 자동 충전, 10% 초과 시 자동 상향, 600명 초과 고객당 과금은 2차.
- **Q4 → 결정**: 사이트 1차안 값으로 Stripe **test 모드**에만 상품을 만든다. live 상품은 가격 확정 뒤.

## 5. 코드 조사로 나온 사실 (origin/main aca085f)

- 질문은 모두 `orgChatTurn`(`src/dashboard/lib/org-chat-turn.ts`) → `prepareCollectionChat`(`chat-engine/chat.ts:1757`)를 지난다. 지금 막는 곳은 `canSpend`(chat.ts:1769) 하나다. 대시보드 채팅, 공개 API, 호스팅 워크플로우(`runner/step.ts`), 데모가 모두 여기를 지난다.
- "문서 작업"으로 볼 수 있는 것은 워크플로우 3종(notice 통지서 대응, results 1040 결과 메일, memo 고객 질문 메모)과 채팅의 초안 버튼(메일·메모, `DRAFT_MARK`)이다. 일반 "문서 검토" 워크플로우는 없다(갤러리에 Coming soon). 워크플로우는 단계마다 채팅 한 턴이고 `workflow` 태그(templateId, step)가 붙는다.
- 고객(클라이언트)은 `enterprise.parties` + `party_roles(role='client')`. **활동 시각 칸이 없다.** 활성 고객 수를 셀 근거가 지금은 없다.
- 기존 Stripe 코드는 Playground 사용자 구독 전용(`public.users`·`user_credits`)이다. 앱·admin은 Stripe를 전혀 쓰지 않는다. 조직 테이블에 Stripe 칸이 없다.
- 플랜 값은 admin 화면의 플랜 변경(`admin/organizations/[id]/actions.ts`)과 `purge_expired_logs`(로그 보관일) SQL도 읽는다.
- "느리게 계속"은 기존 장치가 없다. 인메모리 `rateLimit`(`src/lib/rateLimit.ts`)을 조직 단위로 쓰고 모델을 flash로 고정하는 방법을 쓸 수 있다(인스턴스 1개 전제).
- 로컬 `.env.local`은 Stripe **live** 키 + 프로덕션 DB다. Stripe test 키는 `5. 개발/fsn-topic-paywall/.env.local`에 있다(같은 Stripe 계정). .com DB용 테스트 DB가 로컬에 없다. CI는 로컬 Supabase(Docker)로 통합 테스트를 돌리는데, 이 Mac에는 Docker와 Supabase CLI가 없다.

## 6. 제안하는 정책 해석 (확인 필요)

- **문서 작업 5크레딧** = 워크플로우 실행 1회(첫 단계에서 한 번 차감, 나머지 단계 무료) + 초안 버튼 1회. 그 밖의 채팅 턴은 질문 1크레딧.
- **월 크레딧** = 구독한 구간의 고객 수 × 6(실제 활성 고객 수가 아님). 활성 고객 수는 `parties.last_activity_at`를 새로 두고 화면에 보여 주기만 하고, 구간 자동 상향은 2차 범위와 함께 한다.
- **업로드·색인**은 크레딧을 깎지 않는다(정책에 없음). 원가는 기존 원장에 계속 적는다. 컬렉션 크기 요금·멤버 수 제한은 없앤다(좌석 무제한).
- **기존 조직**: free 조직은 체험으로 바꾼다(가입일 상관없이 오늘부터 7일). pro·team 조직은 같은 가격대 구간으로 옮기고 admin에서 확인한다. 프로덕션의 조직별 플랜 분포는 아직 확인하지 않았다.
- **체험 1회 제한**: 같은 소유자(사용자)가 만든 조직 중 한 곳만 체험을 받는다.

## 7. 티켓

| # | 내용 |
|---|---|
| T0 | 테스트 환경: Docker + Supabase CLI로 로컬 .com DB(CI와 같은 방식), Stripe test 키, 워크트리 `fsn`이 아닌 website 워크트리 `website-tax-billing`(feat/tax-billing). live 키·프로덕션 DB면 서버가 뜨지 않게 하는 점검 |
| T1 | DB: 플랜 값(trial / tax 구간 / enterprise) + 구간·결제 주기·Stripe 고객·구독 칸, 크레딧 원장 2표(지급·차감, 만료 빠른 순 차감 함수), `parties.last_activity_at`, 기존 조직 옮기기 SQL |
| T2 | 가격 상수 `src/dashboard/lib/tax-pricing.ts` 한 곳에 두고 factagora.tax 가격 페이지도 이 값을 읽게 |
| T3 | 차감·제한: `orgChatTurn`에서 질문 1 / 문서 작업 5 차감, 100%면 문서 작업 막고 질문은 느리게(조직당 분당 횟수 제한 + flash), 멤버·컬렉션 크기 제한 해제 |
| T4 | 체험 7일·50크레딧, 80%·100% 앱 알림 + 메일(기존 `balance_notice_*` 칸 사용) |
| T5 | Stripe: test 상품 생성 스크립트(구간 5 × 월·연, 충전 2), 구독 Checkout, 충전 Checkout(3개월 만료 지급), 앱 전용 webhook(`metadata.product='factagora-app'`, 기존 webhook은 이 값을 건너뛰게), 매월 `invoice.paid`에 월 크레딧 지급, Customer Portal |
| T6 | 청구 화면: 구간·주기 선택, 충전, 크레딧 잔액·사용 내역, Portal 링크. admin 플랜 변경 화면을 새 플랜 값에 맞춤 |
| T7 | QA(test 결제 전 흐름, 예외) + 문서(`DOMAINS.md`·README) |

티켓마다 로컬 커밋하고 보고한다. PR·프로덕션 SQL·Stripe live 상품은 요청이 있을 때만.

## 8. 구현 결과 (11/30, 로컬 커밋만)

- 브랜치 `feat/tax-billing`(워크트리 `5. 개발/website-tax-billing`, origin/main aca085f 기준). push·PR 안 함.
- 마이그레이션 `db/supabase/migrations/20261201090000_tax_credit_billing.sql`, pgTAP `tax_credit_billing.test.sql`.
- 핵심 코드: `src/dashboard/lib/tax-pricing.ts`(가격 상수), `credits.ts`(판정·차감·알림), `app-billing.ts`(Stripe), `src/app/api/app-billing/webhook/route.ts`, 청구 화면 `(narrow)/billing/`.
- Stripe **test** 모드에 상품 2개·가격 12개 생성(lookup_key `factagora_tax_{구간}_{month|year}`, `factagora_tax_topup_{100|500}`).

### 확인한 것 (로컬 Supabase + Stripe test)
- pgTAP 전체 통과, DB lint 통과, 생성 타입 갱신. 앱 테스트 1,609개 중 실패 1개는 병렬 실행 때만 나는 기존 테스트(목업 요약, 단독 실행은 통과).
- 화면: 온보딩으로 만든 조직 → 7일 체험·50크레딧 → 고객 100명·연 결제 test 결제($1,251.60) → webhook 반영(600크레딧) → 100크레딧 충전($25, 3개월 만료) → 구독 관리(Portal, 영수증 2건) → Stripe에서 해지 → inactive.
- API: 0크레딧에서 문서 작업 402, 질문 2회 받고 세 번째 429, inactive 402.
- 통합 테스트가 잡은 버그 1건 수정: 이달 지급과 잔액 조회를 SQL 한 문장에서 하면 매달 첫 요청이 0크레딧으로 판정됨.

### 운영 반영 전에 할 일
1. 운영 DB 플랜 분포 확인(읽기): Factagora, Inc. 조직 이름이 정확히 `Factagora, Inc.`인지, **데모 컬렉션(DEMO_COLLECTION_ID)의 조직**과 계약 고객 조직을 `enterprise`로 둘지. 마이그레이션은 이름이 같은 조직만 enterprise로 바꾸고, free는 체험 7일, pro→50·team→150 구간으로 옮긴다.
2. 가격 확정 뒤 Stripe **live**에 같은 lookup_key로 상품 생성(`node scripts/stripe/create-tax-prices.mjs --live`).
3. Stripe 대시보드에 webhook 엔드포인트 `https://factagora.com/api/app-billing/webhook` 등록(이벤트 4개: checkout.session.completed, customer.subscription.created/updated/deleted) → 서명 비밀을 Azure `STRIPE_APP_WEBHOOK_SECRET`에.
4. (선택) Customer Portal에서 구간 변경을 허용하려면 Portal 설정에 Tax 가격을 넣고 `STRIPE_PORTAL_CONFIG_APP` 지정. 지금 기본 설정은 카드·영수증·해지만 확인함.
5. 머지 후 마이그레이션을 수동 적용(CLAUDE.md 절차).

### 남은 결정·알려진 점
- 체험 중에 구독하면 남은 체험 크레딧(최대 50)이 체험 종료일까지 같이 남는다.
- 구간 자동 상향(10% 초과)·자동 충전·600명 초과 과금은 2차. 활성 고객 수는 화면 표시만.
- 채팅 화면의 402·429 안내 문구는 코드로만 확인(로컬에 채팅 엔진 키가 없어 화면 확인 못 함).
