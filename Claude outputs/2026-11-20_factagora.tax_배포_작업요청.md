# factagora.tax 공개 작업 요청 (Azure · Route 53 · DB)

> 2026-11-20 · 요청: 김재원
> 코드: `factagora-website` 레포 `feat/factagora-tax-site` 브랜치(아직 main에 머지 전)

## 무엇을 하려는가

factagora.tax(Tax 제품 사이트)를 공개한다. 새 서버는 만들지 않는다. factagora.com을 서빙하는 기존 App Service **`app-factagora-web-prod-eastus`**(리소스 그룹 `rg-factagora-web-prod`)가 factagora.tax 도 같이 서빙한다. 코드는 접속한 도메인을 보고 Tax 사이트를 보여 준다.

그래서 필요한 것은 세 가지다.

1. App Service에 도메인 2개 연결 + 인증서 (Azure 담당자)
2. Route 53에 DNS 레코드 4개 (Azure 담당자)
3. App Service 환경변수 2개 (Azure 담당자)

## 작업 순서 (중요)

**Azure·DNS 작업 → 코드 배포** 순서로 한다.

배포되는 코드에는 factagora.com/en/use-cases/tax 를 factagora.tax 로 보내는 리다이렉트가 들어 있다. 도메인이 연결되기 전에 배포되면 그 페이지 방문자가 열리지 않는 주소로 간다. 도메인을 먼저 붙여 두면 배포 직후 바로 정상 동작한다.

| 순서 | 작업 | 담당 |
|---|---|---|
| 1 | DB에 신청 테이블 만들기 | 김재원 · **완료(11/20)** |
| 2 | App Service 환경변수 추가 | Azure 담당자 |
| 3 | 커스텀 도메인 추가 → (IP·인증 ID 전달) → Route 53 레코드 → 검증 → 인증서 | Azure 담당자 |
| 4 | PR 머지 → 자동 배포(GitHub Actions) | 김재원 |
| 5 | 공개 확인 | 김재원 |

도메인을 붙인 뒤 배포 전까지는 factagora.tax 로 접속하면 factagora.com 화면이 잠깐 보일 수 있다. 문제 없다.

---

## A. Azure 담당자 작업

### A-1. 환경변수 2개 추가

App Service `app-factagora-web-prod-eastus` → **Settings › Environment variables** → App settings에 추가 → **Apply**(앱이 재시작된다).

| 이름 | 값 |
|---|---|
| `NOTION_TAX_BLOG_TOKEN` | 노션 연결 토큰. **김재원이 따로 전달**(이 문서·슬랙 채널에 붙이지 않음) |
| `NOTION_TAX_BLOG_DB_ID` | `41cdc4a922258123847cf216f70b4721` |

기존 값 확인만: `GMAIL_USER`, `GMAIL_APP_PASSWORD`가 이미 있는지 봐 주세요(데모 신청 알림 메일이 쓰는 값이고, Tax 신청 알림도 같은 값을 쓴다). 없으면 알려 주세요.

### A-2. 커스텀 도메인 2개 + 인증서

App Service → **Settings › Custom domains** → **+ Add custom domain**

1. Domain provider: **All other domain services**
2. TLS/SSL certificate: **App Service Managed Certificate**
3. TLS/SSL type: **SNI SSL**
4. Domain: `factagora.tax`
5. 화면에 나오는 **IP address** 와 **Domain verification ID** 로 Route 53 레코드를 넣는다 (아래 B)
6. Route 53 레코드가 들어가면 **Validate** → 통과하면 **Add**

같은 방법으로 `www.factagora.tax` 도 추가한다(이쪽은 CNAME 방식).

인증서 발급까지 수 분~수십 분 걸린다. 두 도메인 모두 상태가 **Secured** 가 되면 끝.

## B. Route 53 작업 (Azure 담당자, factagora.tax 호스팅 영역)

| 레코드 이름 | 유형 | 값 | TTL |
|---|---|---|---|
| `factagora.tax` | A | Azure 화면의 IP address | 300 |
| `asuid.factagora.tax` | TXT | Azure 화면의 Domain verification ID | 300 |
| `www.factagora.tax` | CNAME | `app-factagora-web-prod-eastus.azurewebsites.net` | 300 |
| `asuid.www.factagora.tax` | TXT | 같은 Domain verification ID | 300 |

- TXT 값은 따옴표 없이 ID 문자열만 넣는다(Route 53 콘솔이 따옴표를 자동으로 붙인다).
- 루트 도메인에 CNAME은 쓸 수 없어서 A 레코드를 쓴다.
- 기존 레코드(MX 등)가 있으면 건드리지 않는다.

## C. DB 작업 (김재원) — 완료 11/20

Supabase **factagora-enterprise** 프로젝트의 `enterprise` 스키마에 `tax_waitlist` 테이블을 만든다. SQL은 레포 `sql/enterprise/tax_waitlist.sql`(public 스키마 금지·표/칸 설명 필수 규칙에 맞춤). 새 테이블만 만들고 기존 테이블은 건드리지 않는다. API는 앱이 이미 쓰는 `COM_DATABASE_URL`로 저장하므로 새 환경변수는 없다.

이 테이블이 없으면 배포 후 얼리 액세스 신청 폼이 저장에 실패한다. **배포(4번)는 이 작업 뒤에 한다.**

---

## 완료 확인 (5번, 김재원)

- [ ] https://factagora.tax , https://www.factagora.tax 가 자물쇠(https)로 열린다
- [ ] https://factagora.tax/ko 가 한국어로 나온다
- [ ] /how-it-works, /security, /pricing, /blog 와 블로그 글 3편이 열린다
- [ ] https://factagora.tax/robots.txt, /sitemap.xml 이 Tax 사이트 것이다
- [ ] factagora.com/en/use-cases/tax → factagora.tax 로 이동한다
- [ ] 얼리 액세스 신청 1건 → `enterprise.tax_waitlist`에 저장되고 support@ 로 알림 메일이 온다 (확인 후 테스트 행 삭제)
- [ ] factagora.com 기존 페이지가 그대로다

## 문의

김재원 (Tax 사이트 담당)
