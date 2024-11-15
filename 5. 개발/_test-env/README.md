# 토픽 결제 MVP 테스트 환경

반도체 토픽 $5 결제 MVP(`fsn-topic-paywall`, 브랜치 `feat/topic-paywall`)를 **Stripe test 모드 + 테스트 Supabase**에서만 돌리기 위한 폴더. git 저장소 밖이라 커밋되지 않는다.

규칙: Stripe live 키나 프로덕션 DB에 연결된 상태로 쓰기 테스트를 하지 않는다. dev 서버를 띄우기 전에 항상 `./check-env.sh`를 실행한다.

## 파일

| 파일 | 내용 |
|---|---|
| `README.md` | 이 문서 |
| `env.template` | 워크트리 `.env.local`에 넣을 항목 목록(값 없음) |
| `check-env.sh` | 워크트리 `.env.local`에 live 키·프로덕션 DB·`TCKG_WRITE_MODE≠off`·비밀번호 자리표시가 있으면 실패 |
| `run-sql.sh` | check-env 통과 시에만 `TEST_DATABASE_URL`(테스트 DB)에 SQL 파일 실행 |
| `seed.sql` | 테스트 DB 시드: users 트리거가 참조하는 조직 1행 + 소유자, 스크립트용 고정 구매자 |
| `t1-verify.sql` | T1(DB 구조) 검증 11개 경우, 전부 ROLLBACK |
| `t7-status-alter.sql` | 이미 T1을 적용한 테스트 DB를 판매 상태 on_sale·paused·retired 로 맞춤(1회) |
| `t1-concurrency.sh` | 같은 주문 동시 10회 이행 → 권한 1번 검증 |

## T1 적용·검증 순서
```bash
./run-sql.sh ../fsn-topic-paywall/scripts/topic-paywall.sql
./run-sql.sh seed.sql
./run-sql.sh t1-verify.sql
./t1-concurrency.sh
```

## T3 Checkout 통합 테스트 (테스트 DB + Stripe test 모드)
```bash
./check-env.sh && cd ../fsn-topic-paywall && set -a && . ./.env.local && set +a && npx vitest run lib/topic-checkout.int.test.ts
```
test 키·테스트 DB가 아니면 10개 모두 건너뛴다. 고정 구매자(seed.sql)의 주문만 만들고 지우며, 연 Stripe 세션은 끝나면 닫는다.

## 운영 빌드로 RSC payload 확인
개발 모드 응답에는 React 디버그 정보(서버가 기다린 fetch의 URL·응답 본문)가 실려서 유료 데이터가 보인다 — 운영 빌드에는 없다.
보호 확인은 운영 빌드로 한다: 실행 설정 `fsn-topic-paywall-prod-check`(3002, `npm start`). 워크트리의 `@factagora/graph-view`가
로컬 대체본이라 `next build`가 타입 검사에서 멈추면, 확인용으로만 `typescript.ignoreBuildErrors`를 잠시 켜고 끝나면 되돌린다.
브라우저 패널은 localhost 쿠키(관리자 세션)를 보내므로 비로그인 확인은 curl로 한다.

## 로그인한 상태로 화면 확인 (T5)
- 브라우저 패널의 `localhost:3000` 쿠키는 사용자 관리자 세션(프로덕션 유저)이다. 건드리지 말고 **`http://127.0.0.1:3000`** 으로 접속한다(쿠키가 따로).
- 테스트 계정: `test-account.local`(git 밖, 권한 600) — seed.sql 고정 구매자(Test buyer)에 이메일·비밀번호를 설정해 둔 것. 테스트 DB에만 있다.
  로그인은 /login 의 메일 아이콘 → 이메일·비밀번호. 처음 로그인하면 뉴스레터 배너가 하단을 가리니 닫는다.
- 결제까지 확인할 때는 `stripe listen --api-key <sk_test> --forward-to localhost:3000/api/billing/webhook` 을 켜고, 테스트 카드 4242… 로 결제한다.

## 테스트 DB에서 알게 된 것
- users INSERT 트리거 `add_user_to_factagora_usecase`가 조직 `d010c549-…`를 참조 → `seed.sql` 없이는 유저 생성(로그인 포함) 실패.
- users 삭제가 연쇄되면 `live_articles`·`relationships` 트리거가 테스트 DB에 없는 `unified_user_activity_mv`를 새로고침하다 실패 → 테스트 스크립트는 유저를 지우지 않는다.
- Session pooler 접속 한도 15개.

## 세팅 절차

### 1. 도구 설치 (최초 1회)
```bash
brew install stripe/stripe-cli/stripe libpq
```
`libpq`는 `pg_dump`/`psql`용. PATH: `$(brew --prefix libpq)/bin`.

### 2. 테스트 Supabase 프로젝트
1. Supabase에서 새 프로젝트를 만든다(예: `factagora-test`).
2. 프로덕션 스키마를 **구조만** 덤프한다. 프로덕션은 읽기만 하고 데이터는 가져오지 않는다.
   ```bash
   pg_dump "<프로덕션 DB 연결 문자열>" --schema-only --schema=public --no-owner --no-privileges -f schema.sql
   ```
3. **적용 전 점검**: 외부로 HTTP를 보내는 트리거·함수가 있으면 지우거나 끈다.
   ```bash
   grep -nE "pg_net|net\.http_|http_request|supabase_functions" schema.sql
   ```
4. 테스트 프로젝트에 적용한다.
   ```bash
   psql "<테스트 DB 연결 문자열>" -f schema.sql
   ```

### 3. 워크트리 환경변수
1. `env.template`을 `../fsn-topic-paywall/.env.local`로 복사하고 값을 채운다(이미 빈 값으로 복사되어 있음).
2. Supabase 세 값은 **테스트 프로젝트** 값을 넣는다.
3. `STRIPE_SECRET_KEY`는 `sk_test_`로 시작해야 한다.
4. 점검한다.
   ```bash
   ./check-env.sh
   ```

### 4. Stripe webhook 포워딩
```bash
stripe login
stripe listen --forward-to localhost:3000/api/billing/webhook
```
출력되는 `whsec_…`를 `.env.local`의 `STRIPE_WEBHOOK_SECRET`에 넣는다.

### 5. dev 서버
로그인 콜백이 `localhost:3000`이라 3000번으로 띄운다. 로그인하면 유저 행은 테스트 DB에 생긴다.
```bash
./check-env.sh && cd ../fsn-topic-paywall && npm run dev -- -p 3000
```

### 6. 초기화
테스트 DB를 비우려면 테스트 프로젝트에서 public 스키마를 지우고 2-4와 `seed.sql`을 다시 적용한다. 프로덕션에는 아무것도 하지 않는다.

## 주의
- `TCKG_API_KEY`는 가능하면 읽기 전용 키를 쓴다. 쓰기 가능한 키라면 브레인 TKG 저장 화면은 테스트하지 않는다(tckg에 쓰기가 일어날 수 있음).
- Slack·Azure Queue·Notion 값은 비워 둔다. Slack 알림은 값이 없으면 보내지 않는다(`src/lib/slack/notify.ts`).
- Stripe test 결제 카드: `4242 4242 4242 4242`, 아무 미래 날짜·CVC.
