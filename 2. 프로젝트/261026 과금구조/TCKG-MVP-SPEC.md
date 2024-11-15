# TCKG-MVP-SPEC

# Factagora TCKG — Stripe 자동 충전·구매 API 명세 및 개발 스프린트

> 문서 버전: v1.0 / 작성일: 2026-10-27
> 
> 
> 상태: **개발 협의안 (미확정 항목은 별도 표시)**
> 
> 대상: Product / UI·UX / Frontend / Backend / QA
> 
> 목표: 토픽 상세의 **Unlock** 클릭 이후 크레딧 잔액이 부족하면 Stripe 결제를 거쳐 **자동으로 토픽 구매까지 완료**하고, 전체 분석을 열람하게 한다.
> 

## 0. 정책·범위 요약

### 기존 문서에서 확정된 사항

- 한국 반도체 M등급 토픽: **500 credits / $5**, 구매한 토픽 영구 열람.
- 결제: USD / Stripe.
- 지갑: `api`, `deepverify`, `factagora.ai` 분리; 기존 지갑·거래 기록 기능 최대한 재사용.
- 토픽 가격은 코드 상수가 아닌 DB 또는 설정에서 관리.

### 이번 개선안

| 항목 | 제안 |
| --- | --- |
| 가격 등급 | S=300 credits ($3), M=500 ($5), L=900 ($9) |
| 환산 | 100 credits = $1 |
| 충전 | $3/$5/$10/$30, 필요시 최소 $3으로 상향 충전 |
| 구매 플로우 | Unlock → 부족 금액 결제 → 자동 충전·차감·소유권 부여 → 열람 |
| 미리보기 | 개요 + 인과관계 3개; 나머지는 서버에서 비공개 |
| 구매 권한 | **구매한 버전** 영구 열람; 정정은 무료, 신규 분석판은 별도 판매 가능 |
| 대여 | P0 제외, 수요 확인 후 실험 |
| MVP 결제 방식 | Stripe Hosted Checkout, 카드결제 우선 |
| P0 분석 | 퍼널 이벤트 수집; 대시보드 구축은 P1 |

> **주의:** ‘영구 열람’은 구매 버전에 대한 접근 권한을 뜻하며 **실시간·무제한 업데이트 제공을 뜻하지 않는다.** 다만 서비스 종료/접근 정책 등 법률적 표시 문구는 별도 검토가 필요하다.
> 

## 1. 사용자 플로우 (모바일 중심)

```mermaid
flowchart TD
 A[Topic Detail / Free Preview] --> B[Unlock Topic]
 B --> C{해당 버전 구매 이력?}
 C -->|Yes| D[Open Research]
 C -->|No| E{topic 크레딧 충분?}
 E -->|Yes| F[서버 원자적 토픽 구매]
 E -->|No| G[서버에 pending order + 부족분 충전액 기록]
 G --> H[Stripe Hosted Checkout]
 H -->|Paid webhook| I[크레딧 지급 + 자동 구매 처리]
 H -->|Cancel / Failure| J[결제 미완료, 토픽으로 복귀]
 F --> K[Owned 상태 확인]
 I --> K
 K --> D
```

**노출 원칙**

1. 토픽 카드·상세에는 `$5 · 500 credits`처럼 달러를 먼저 표시.
2. 로그인되지 않았다면 로그인 후 같은 토픽·버전으로 복귀.
3. 잔액이 충분하면 Stripe 없이 서버 구매 API로 즉시 구입.
4. 부족하면 사용자에게 필요한 **실제 결제금액**을 안내하고 Stripe로 이동. 기본 4개 충전액 가운데 부족 금액을 충족하는 최소 금액을 자동 선택 (예: 200 보유/500 필요 → $3 충전).
5. Checkout 완료 후 서버 처리 상태가 `fulfilled`가 되기 전에는 `Unlocking Research…` 표시. 성공 URL에 도달했다고 구매 완료로 취급하지 않음.
6. 처리 장애 시 `결제 확인 중 / 재시도` 상태와 문의용 주문 ID 제공.

## 2. API 공통 규칙

- **베이스 경로 (제안):** `/api/v1` (기존 서비스 라우트 규칙에 따라 변경 가능).
- **인증:** 사용자 세션/JWT 필요. 모든 구매·주문 요청에서 `user_id`는 인증으로 결정; 클라이언트 입력 불가.
- **수량:** `credits`는 양의 정수. 금액은 float 금지, Stripe USD **cents 정수**로 처리.
- **버전:** 클라이언트는 `topic_id`와 `version_id`로 대상 명시; 서버에서 공개/판매 가능 여부 확인.
- **금액:** 모든 가격·크레딧 환산·결제 가능한 충전액은 서버 설정 기준. 클라이언트 제공 `price`, `credits`, `amount_cents`는 신뢰하지 않음.
- **멱등성:** 클라이언트의 구매/충전 생성 요청에 `Idempotency-Key` 권고. 서버 DB에 주문·결제·소유권별 UNIQUE 제약 필요.
- **오류 응답:** `{ "error": { "code": "...", "message": "...", "request_id": "..." } }`.
- **상태 스냅샷:** 결제 전에 가격·구매 버전·충전량을 주문에 고정하고, 결제 후에는 당시 주문을 기준으로 이행.

## 3. API 명세 (제안 계약)

### 3.1 GET `/api/v1/topics/{topic_id}/purchase-options?version_id=...`

토픽 구매 자격·가격·사용자 잔액·필요 충전액 조회. 비로그인 시 공개 가격 정보만 반환하거나 `401` 처리하는 정책 중 선택.

**200 response (로그인 사용자 예시):**

```json
{
  "topic_id": "semiconductor-kr",
  "version_id": "2026-10",
  "title": "Korean Semiconductor Outlook",
  "price_credits": 500,
  "display_price_usd": "5.00",
  "owned": false,
  "wallet": { "product": "topic", "balance_credits": 200 },
  "shortfall_credits": 300,
  "recommended_topup": { "amount_cents": 300, "credit_grant": 300 },
  "access": "preview"
}
```

- `owned=true`이면 즉시 `Open Research`.
- `shortfall_credits=0`이면 Stripe 없이 3.2 API 호출.
- `recommended_topup`: 서버 설정에서 부족분 이상인 **최저 금액**으로 산출. 토픽별 구매에 필요한 금액이 최대 팩보다 크면 오류/다른 결제 옵션 안내.

### 3.2 POST `/api/v1/topic-purchases`

크레딧이 충분할 때 토픽 버전을 즉시 구매. **DB 원자적 트랜잭션**으로 잔액 차감·원장 기록·소유권 부여.

**Headers:** `Authorization`, `Idempotency-Key: <uuid>`

**Request:**

```json
{ "topic_id": "semiconductor-kr", "version_id": "2026-10" }
```

**201 response:**

```json
{
  "status": "fulfilled",
  "purchase_id": "pur_123",
  "topic_id": "semiconductor-kr",
  "version_id": "2026-10",
  "credits_spent": 500,
  "balance_credits": 100,
  "access_url": "/topics/semiconductor-kr?version=2026-10"
}
```

**충돌 처리:** 이미 소유한 경우 중복 차감하지 않고 `200 {"status":"already_owned", ...}` 반환. 잔액 부족 시 `409 INSUFFICIENT_CREDITS`.

### 3.3 POST `/api/v1/topic-orders/checkout`

잔액 부족 시 **잠정 주문**을 만들고 Stripe Checkout Session URL을 반환. 토픽 구매 목적의 충전이며 일반 지갑 충전과 분리해 추적.

**Headers:** `Authorization`, `Idempotency-Key: <uuid>`

**Request:**

```json
{ "topic_id": "semiconductor-kr", "version_id": "2026-10" }
```

**201 response:**

```json
{
  "order_id": "ord_123",
  "status": "checkout_pending",
  "price_credits": 500,
  "balance_snapshot_credits": 200,
  "topup_amount_cents": 300,
  "topup_credits": 300,
  "checkout_session_id": "cs_test_xxx",
  "checkout_url": "https://checkout.stripe.com/..."
}
```

**서버 처리 순서**

1. 인증, 토픽·버전 판매 가능 및 구매 여부, 잔액 검증.
2. `pending_order` DB 기록 (토픽 가격/버전/충전액/고객/만료시각 스냅샷).
3. Stripe Session `mode=payment`, `currency=usd`, 지정된 충전 금액, `client_reference_id=order_id`; `metadata`에 `product=topic_credits`, `order_id` 등 연결. 실제 Stripe Price/line item 구성은 팀의 기존 결제 구조에 맞게 결정.
4. `success_url`은 주문 처리 상태 페이지, `cancel_url`은 기존 토픽 상세.
5. **Stripe API 장애 시** 주문을 재사용/만료할 수 있게 설계.

> 동일 사용자의 중복 탭·동시 결제는 무조건 하나의 Checkout로 수렴시키기 어렵다. 동일 토픽·버전의 미완료 주문 중복 생성 제한, 주문별 금액 지급 멱등성, 이미 소유한 상태에서 두 번째 결제 성공 시 **크레딧 유지 또는 환불** 정책을 명확히 한다.
> 

### 3.4 GET `/api/v1/topic-orders/{order_id}`

Checkout 복귀 이후 또는 앱 재진입 시 **결제/자동 구매 상태** 조회.

**200 response:**

```json
{
  "order_id": "ord_123",
  "payment_status": "paid",
  "fulfillment_status": "fulfilled",
  "topic_id": "semiconductor-kr",
  "version_id": "2026-10",
  "purchase_id": "pur_123",
  "balance_credits": 0,
  "access_url": "/topics/semiconductor-kr?version=2026-10"
}
```

**상태:** `checkout_pending`, `payment_processing`, `paid_pending_fulfillment`, `fulfilled`, `payment_failed`, `expired`, `fulfillment_failed`, `refunded`. 실제 DB에서는 결제 상태와 구매 이행 상태를 **별도 컬럼**으로 보관 권장.

- 프론트는 `fulfilled` 확인 후에만 토픽 전체 열람 이동.
- 폴링은 화면이 열린 동안 제한된 간격으로 실시하며, 타임아웃 시 `결제 상태 확인 중`과 재진입 경로 제공.
- 다른 사용자는 주문 ID를 알아도 접근 불가.

### 3.5 GET `/api/v1/topic-wallet`

**200 response:**

```json
{ "product": "topic", "balance_credits": 700, "currency": "USD", "credit_usd_equivalent": "7.00" }
```

### 3.6 GET `/api/v1/topic-wallet/transactions?cursor=...&limit=20`

충전·구매·취소·환불 등 원장 조회. 사용자 본인만 조회.

```json
{
  "items": [
    { "id": "tx_2", "type": "topic_purchase", "delta_credits": -500, "order_id": "ord_123", "created_at": "2026-10-27T09:00:00Z" },
    { "id": "tx_1", "type": "topup", "delta_credits": 500, "order_id": "ord_123", "created_at": "2026-10-27T08:59:00Z" }
  ],
  "next_cursor": null
}
```

### 3.7 GET `/api/v1/topics/{topic_id}?version_id=...`

토픽 분석 조회. 구매 권한 체크는 **서버에서** 수행.

- 비구매자: 제목·개요·공개 인과관계 최대 3개만 응답; 잠긴 인과관계·강도 점수·유료 증거 자료는 응답 본문 자체에서 제거.
- 구매자: `topic_purchases(user_id, topic_id, version_id)` 또는 대응 소유권으로 확인 후 전체 데이터 제공.
- `version_id`가 없는 경우 최신 공개 버전을 반환할 수 있으나, **구매자의 예전 버전 열람**을 막아서는 안 됨.
- 공유 캐시/CDN이 유료 데이터를 비구매자에게 제공하지 않도록 권한별 캐시 정책 검증.

### 3.8 POST `/api/v1/billing/webhook` (Stripe 서버 전용)

**인증:** Stripe 서명 헤더와 raw body 검증. 사용자 JWT가 아닌 Stripe webhook 서명 인증.

| 이벤트 | 처리 |
| --- | --- |
| `checkout.session.completed` | `payment_status=paid`일 때 지급·구매 이행. 미결제 상태면 보류. |
| `checkout.session.async_payment_succeeded` | 지연 결제 승인 시 동일 이행 로직. |
| `checkout.session.async_payment_failed` | 실패 기록 및 사용자 재시도 안내. |
| `checkout.session.expired` | 주문 만료 처리; 크레딧 지급 금지. |
| `refund.created` / `refund.updated` / `charge.refunded` | 환불 상태 추적 및 관리 정책에 따른 원장 조정; 기존 시스템에 맞춰 이벤트 선택. |

**중요 구현 조건**

- `stripe_events(event_id)` UNIQUE + `payment_id / checkout_session_id` UNIQUE + `order_id` 기준 **비즈니스 멱등성** 동시 보장.
- ‘이벤트 수신 완료’와 ‘주문 이행 완료’를 구분; 이행 실패 후 재처리 가능.
- 같은 DB 트랜잭션 또는 복구 가능한 상태 머신으로 **충전 원장 반영 → 토픽 구매** 처리. 이미 충전된 금액을 재지급해서는 안 됨.
- DB 동시성 방지: 지갑 row lock 또는 조건부 UPDATE; 잔액 음수 방지.
- 기존 `factagora.com`과 `.ai`가 웹훅/`stripe_events` 테이블을 공유하는지 확인. `product=topic_credits` 이벤트는 지정된 핸들러만 처리하고, 다른 핸들러가 먼저 완료 처리하지 않도록 조정.
- 부분 환불·이미 사용된 크레딧·구매한 토픽 권한 회수는 **정책 미확정**. P0에서는 관리자 수동 처리 + 감사 로그 권장.

## 4. 데이터 모델 (제안)

| 테이블 | 핵심 필드 | 제약/역할 |
| --- | --- | --- |
| `user_credits` | `user_id`, `product`, `balance_credits` | UNIQUE(user_id, product) |
| `credit_transactions` | `id`, `user_id`, `product`, `delta_credits`, `type`, `order_id`, `created_at` | 변경 불가 원장·참조 키 |
| `topics` | `id`, `title`, `tier` | 논리 토픽 |
| `topic_versions` | `id`, `topic_id`, `version_label`, `price_credits`, `published_at`, `status` | 버전별 가격·발행·판매 상태 |
| `topic_purchases` | `id`, `user_id`, `topic_id`, `version_id`, `credits_spent`, `purchased_at`, `order_id` | UNIQUE(user_id, topic_id, version_id) |
| `topic_orders` | `id`, `user_id`, `topic_id`, `version_id`, `price_credits_snapshot`, `balance_snapshot`, `topup_amount_cents`, `topup_credits`, `stripe_session_id`, `payment_status`, `fulfillment_status` | 결제와 이행 상태의 출처 |
| `stripe_events` | `event_id`, `type`, `order_id`, `status`, `processed_at` | 중복/복구 처리 |
| `payment_history` | `user_id`, `order_id`, `stripe_payment_intent_id`, `amount_cents`, `currency`, `status` | 결제 감사 기록 |

> 기존 테이블 구조를 실제로 확인한 뒤 최소 변경 방식으로 적용. 마이그레이션 전후 잔액 스냅샷·롤백 절차 필요. RLS: 자기 지갑/주문/구매 내역만 조회 가능.
> 

## 5. 오류 코드 및 사용자 메시지

| HTTP | 오류 코드 | UI 대응 |
| --- | --- | --- |
| 401 | `AUTH_REQUIRED` | 로그인 모달 → 원래 토픽 복귀 |
| 404 | `TOPIC_NOT_FOUND` | 토픽 없음 안내 |
| 409 | `TOPIC_ALREADY_OWNED` | Open Research |
| 409 | `INSUFFICIENT_CREDITS` | 부족 금액 결제 안내 |
| 409 | `ORDER_ALREADY_IN_PROGRESS` | 기존 주문 재사용/상태 확인 |
| 409 | `PRICE_CHANGED` | 최신 가격 다시 표시 (결제 전) |
| 422 | `INVALID_VERSION` | 현재 판매 버전 안내 |
| 422 | `TOPUP_UNAVAILABLE` | 가능한 충전액 다시 표시 |
| 502/503 | `STRIPE_UNAVAILABLE` | 결제 시작 실패; 재시도 |
| 202 (조회) | `FULFILLMENT_PENDING` | 결제 확인 중; 완료 표시 금지 |
| 500 | `FULFILLMENT_FAILED` | 자동 재처리/수동 검토 요청, 주문 ID 보존 |

## 6. 개발 티켓 — P0 (MVP 필수)

| ID | Owner | Objective / Deliverables | Deadline | Definition of Done |
| --- | --- | --- | --- | --- |
| TCKG-01 | Backend | API/DeepVerify/Topic 지갑 분리, 원장/차감 RPC 마이그레이션 |  | 기존 잔액·차감 보존, 회귀 테스트 통과 |
| TCKG-02 | Backend | `topic_versions`·`topic_purchases`·가격 관리 구조 |  | 버전별 권한·중복 구매 차단 |
| TCKG-03 | Backend | Checkout 생성·`topic_orders`·Stripe metadata |  | 금액 서버 검증, 주문↔︎결제 연결 |
| TCKG-04 | Backend | Stripe 웹훅·중복 방지·충전 지급 |  | 이벤트 재전송 시 1회만 지급 |
| TCKG-05 | Backend | 잔액 차감·소유권 원자적 구매 및 자동 이행 |  | 실패·동시 요청에도 권한/잔액 정합성 |
| TCKG-06 | Backend | 토픽 무료/유료 데이터 응답·접근 제어 |  | 잠긴 데이터 서버 응답에서 제거 |
| TCKG-07 | Design | 모바일 Preview·Unlock·결제 복귀·오류 UI |  | 주요 상태 및 360~430px 시안 핸드오프 |
| TCKG-08 | Frontend(안) | Unlock·잔액 분기·Stripe 이동·상태 폴링 |  | 잔액 보유/부족 양쪽 플로우 작동 |
| TCKG-09 | Frontend(안) | Owned 화면·잔액/거래 내역·분석 열람 연결 |  | 구매 직후/재방문 시 일관된 UI |
| TCKG-10 | PM + 전체 | QA 시나리오, 통합 테스트, 배포 승인 |  | P0 차단 이슈 0건 |
| TCKG-11 | Analytics + 개발 | 최소 퍼널 이벤트 수집 |  | 이벤트 데이터 검증됨 |

### PM / Design / Development 공통 필수 조건

- 가격·충전액·업데이트 정책이 **승인된 상태**여야 결제 화면 카피와 백엔드 가격을 동결할 수 있음.
- Stripe 대시보드 권한 및 기존 웹훅 호출 경로 확보.
- TCKG 반도체 샘플 데이터가 최소한 무료/유료 분리 QA 가능한 상태.
- 충전 취소/실패, 이중 클릭, 중복 웹훅, 웹훅 지연, 기존 버전 열람 케이스 포함.

## 7. 개발 티켓 — P1 (출시 후)

| ID | Owner | Deliverables | 선행 조건 / Definition of Done |
| --- | --- | --- | --- |
| TCKG-12 | Backend | 신규 분석판 발행, 업데이트 가격, 구버전 영구 열람 | P0 버전 구조 완료, 기존 구매 권한 유지 |
| TCKG-13 | Backend/Frontend | 기존 구매자 업데이트 할인·재구매 UX | 할인 기준 승인, 소유 버전에 따라 금액 정확히 반영 |
| TCKG-14 |  | My Topics 라이브러리·업데이트 배지 | 소유/구매 가능 버전 분리 표시 |
| TCKG-15 | Frontend/Backend | 크레딧 충전 직접 입력, $30 초과 고액 결제 | 최소/최대 및 사기·환불 정책 확정 |
| TCKG-16 | Analytics | KPI 대시보드·코호트 분석 | Topic View→Unlock→Checkout→Purchase 전환 확인 |
| TCKG-17 | Design | 대여형 vs 소장형 A/B 테스트 | 초기 구매 데이터 확보, 방문자당 매출 비교 |

**Critical Path:** 지갑/버전 DB → Checkout Order → Stripe Webhook → 자동 구매 트랜잭션 → Frontend 결제 복귀 → 통합 QA.

## 8. QA 테스트 매트릭스

- [ ]  잔액 0 / 200 / 500 / 700, 토픽 가격 500에 대해 각각 결제/구매 결과 확인.
- [ ]  400 보유, 부족 100일 때 최소 $3 충전이라면 구매 후 200 잔액인지 확인.
- [ ]  Stripe Checkout 취소/만료/결제 실패 후 소유권 없음, 토픽 복귀 가능.
- [ ]  결제 후 서버 처리 지연 시 `payment_processing` 상태가 보이고 잘못된 완료 표시 없음.
- [ ]  Stripe 중복 웹훅, 순서 역전, 동시 호출 시 지급·차감 단 한 번.
- [ ]  결제 후 자동 구매 실패 시 크레딧 안전 보존·재시도 가능.
- [ ]  같은 토픽 두 번 열기/중복 Unlock/다른 탭 결제에도 이중 소유·차감 없음.
- [ ]  구매 뒤 신규 버전 발행되어도 구버전 계속 열람 가능.
- [ ]  비구매자가 API를 직접 호출해도 잠긴 분석 데이터가 노출되지 않음.
- [ ]  기존 API·DeepVerify 잔액 및 차감 로직 회귀 테스트.
- [ ]  환불·취소 관리자 처리 결과 감사 로그가 남음.
- [ ]  iOS Safari / Android Chrome 모바일 주요 뷰포트 및 카드 Checkout 복귀 확인.

## 10. KPI 이벤트 정의

| 이벤트 | 시점 | 주요 속성 |
| --- | --- | --- |
| `topic_viewed` | 상세 노출 | topic_id, version_id, tier |
| `unlock_clicked` | 구매 CTA 클릭 | topic_id, version_id, price_credits, balance_bucket |
| `topic_checkout_started` | Checkout Session 발급 | order_id, topup_amount_cents |
| `topic_topup_completed` | 결제 확인·지급 | order_id, amount_cents, credit_grant |
| `topic_purchase_completed` | 실제 구매 확정 | order_id/purchase_id, credits_spent, version_id |
| `topic_opened` | 전체 분석 열람 | topic_id, version_id, purchase_status |
| `topic_checkout_failed` | 취소/실패/만료 | order_id, reason |

**핵심 지표:** 토픽 방문자 대비 유료 구매 전환율, Unlock CTR, 결제 완료율, 구매 완료까지 소요 시간, 첫 구매자 수, 구매자당 매출. 결제 퍼널 전환율은 **이벤트 중복 제거** 후 계산.

## 11. 출시 전 대표님/개발팀 확정 사항

- [x]  S/M/L 가격과 충전 옵션 ($3/$5/$10/$30) 승인; 반도체 $5는 기확정.
- [x]  결제 잔액 부족 시 **최소 충전액 $3** 및 남은 크레딧 처리 승인.
- [ ]  구버전 영구 열람 / 오류 정정 무료 / 신규 분석판 과금의 문구와 운영 정책 승인.
- [ ]  결제 후 자동 구매 실패 시 ‘잔액 유지 → 재처리’ 정책 승인.
- [ ]  환불/중복 결제·두 번째 Checkout 성공 시 운영 기준 승인
- [ ]  기존 Stripe 웹훅과 `stripe_events` 테이블 공유 여부 확인.
- [ ]  P0에 자동 구매 포함 여부 최종 Go/No-go.

## 12. 참고 자료 및 출처

- 내부: [Factagora API Credit 단가표](https://app.notion.com/p/Factagora-API-Credit-3a4dc4a9222580e9bda9e866051eb3b6?pvs=21)
- 내부: [Extension Pricing 구조 확립](https://app.notion.com/p/Extension-Pricing-3abdc4a922258033927ee0651d5eab3d?pvs=21)
- [Stripe Checkout Sessions API](https://docs.stripe.com/api/checkout/sessions) — 세션 생성, `mode=payment`, metadata, `client_reference_id`.
- [Stripe: existing customers / fulfillment events](https://docs.stripe.com/payments/existing-customers?platform=web&ui=stripe-hosted) — 결제 성공은 웹훅 기반으로 처리, 지연 결제 이벤트.
- [Stripe Events API](https://docs.stripe.com/api/events/types) — Checkout/환불 이벤트 유형.