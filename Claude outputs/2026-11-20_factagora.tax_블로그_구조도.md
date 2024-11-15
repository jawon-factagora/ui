# factagora.tax 블로그 구조도

> 2026-11-20 · 노션 DB: [factagora.tax Blog](https://app.notion.com/p/41cdc4a922258123847cf216f70b4721)
> 기준: 김용님 초안 12편(Blue J 블로그 형식 벤치마크)과 사이트 렌더링 코드(`src/lib/taxsite/notion.ts`, `NotionBlocks.tsx`)

## 1. 전체 흐름

```
노션 DB (factagora.tax Blog)
 └─ 글 1편 = 페이지 1개
     ├─ 칼럼(속성) ── 목록 카드 · 주소 · 정렬 · 게시 여부
     └─ 본문 블록 ─── 글 상세 화면
            │
            ▼  Status = Published 인 글만, 최대 1시간 뒤 반영
factagora.tax
 ├─ /blog            글 목록 (Published 날짜 최신순 카드)
 ├─ /blog/{Slug}     글 상세 (본문 + 하단 얼리 액세스 신청 폼 자동)
 └─ 홈 하단          최신 3편 카드 ("Latest from the blog")
```

## 2. 노션 DB 칼럼 구조

| 칼럼 | 종류 | 필수 | 사이트에서 쓰이는 곳 | 작성 규칙 |
|---|---|---|---|---|
| **Title** | 제목 | ✅ | 목록 카드 제목, 글 H1, 브라우저 탭·검색 결과 제목 | 실제 질문을 닮은 문장형, 첫 글자만 대문자(sentence case) |
| **Slug** | 텍스트 | 권장 | 주소 `factagora.tax/blog/{Slug}` | 영어 소문자·숫자·하이픈만. 비우면 제목으로 자동 생성. **게시 후 변경 금지** |
| **Summary** | 텍스트 | ✅ | 목록 카드 요약, 검색 결과 설명(meta description) | 1~2문장, 약 150~160자. 대상(소규모 CPA·EA 펌) + 다룰 내용 |
| **Tags** | 다중 선택 | 선택 | 지금은 화면에 안 보임(분류·나중 필터용) | OBBBA / Individual / Firm practice (필요 시 추가) |
| **Published** | 날짜 | ✅ | 목록 정렬(최신순), 글 상단 날짜 | 실제 발행일 |
| **Status** | 상태 | ✅ | 게시 여부 | Draft → In review → **Published**(이 값만 노출). 내릴 때는 삭제 말고 Draft |

> 칼럼 **이름을 바꾸면 사이트가 읽지 못한다.** 새 칼럼을 더하는 것은 괜찮다(사이트는 무시).

## 3. 글 본문 구조 (12편 공통 템플릿)

약 700~900단어, 읽는 시간 4분. 본문의 80% 이상은 실무 고민과 습관이고, 제품은 마지막 문단에만 나온다.

```
① 도입 질문 (1문장)          독자가 겪는 장면을 질문으로
② 문제 설명 (2~3문단)        왜 흔한지, 무엇을 잃는지
③ ## … at a glance  [표]     핵심을 3~4열 표 하나로
④ ## 왜 생기나               원인 3~4개 (글머리 목록)
⑤ ## 비용 / 위험             놓치면 생기는 일 (번호 목록, 굵은 첫 구절)
⑥ ## 실무 습관 N가지          바로 따라 할 단계 (번호 목록)
⑦ ## Frequently asked questions   Q&A 3개 (굵은 질문 + 답)
⑧ ## How Factagora.tax helps  제품 문단 1개 (지지형 표현만)
⑨ CTA 1줄                    Get early access 링크
   └─ (자동) 신청 폼          사이트가 글 아래에 붙인다
```

| 순서 | 블록 | 노션에서 쓰는 것 | 규칙 |
|---|---|---|---|
| ① | 도입 질문 | 문단 | 독자 상황을 묻는 질문 1문장 |
| ② | 문제 설명 | 문단 2~3개 | 짧은 문장, 전문용어 최소 |
| ③ | At a glance 표 | 표(첫 행 머리줄 켜기) | 모든 행의 칸 수를 같게. 3~5행 |
| ④~⑥ | 본론 섹션 | 제목 2(H2) + 목록 | 섹션 제목도 sentence case. 목록 첫 구절은 **굵게** |
| ⑦ | FAQ | H2 + 문단 3개 | `**질문?** 답.` 형식. 검색·AI 답변 노출용 |
| ⑧ | 제품 문단 | H2 "How Factagora.tax helps" + 문단 | 첫 문장 "Factagora.tax is AI tax research for any tax year." 고정. "can flag / can keep" 같은 지지형 표현 |
| ⑨ | CTA | 문단 | `Want to see it on your own client questions? Get early access(https://factagora.tax/#early-access). Early access is free.` |

### 근거·예시 규칙
- 법령·규칙은 1차 출처로 링크: IRC(law.cornell.edu), IRS 서식·Publication(irs.gov), Circular 230
- 세법 예시는 가상으로, 앞에 *Example (hypothetical).* 표기
- 쓰지 않는 것: 경쟁사 이름, 정확도·고객 수 같은 성과 수치, "guarantee / always accurate", 2025 세액 숫자, 주 세법 지원 주장

## 4. 사이트에 보이는 블록 / 안 보이는 블록

| 보임 ✅ | 안 보임 ❌ |
|---|---|
| 제목 1·2·3, 문단, 굵게·기울임·인라인 코드, 링크 | 토글, 다단(컬럼) |
| 글머리 목록, 번호 목록 | 임베드(유튜브 등), 북마크 |
| 인용, 콜아웃(글자만) | 노션에 직접 업로드한 이미지·파일 (주소가 1시간 뒤 만료) |
| 표, 구분선, 코드 블록 | 하위 목록(들여쓴 목록의 안쪽 항목), 할 일 목록 |
| 외부 URL 이미지 | 하위 페이지, 데이터베이스 |

## 5. 게시 체크리스트

- [ ] Title·Summary·Published·Status 채움, Slug는 영어 소문자·하이픈
- [ ] 첫 문장이 독자 질문, At a glance 표 1개
- [ ] 법령 링크는 1차 출처, 예시는 *Example (hypothetical)*
- [ ] 마지막은 "How Factagora.tax helps" + Get early access CTA
- [ ] 금지 표현 없음 (경쟁사명·성과 수치·2025 세액·주 세법)
- [ ] Status → Published, 1시간 뒤 factagora.tax/blog 에서 확인
