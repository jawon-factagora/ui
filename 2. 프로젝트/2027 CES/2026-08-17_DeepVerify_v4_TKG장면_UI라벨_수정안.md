# DeepVerify v4 — TKG 장면 재구성 + UI 라벨 구체안

기준 영상: `deepVerify-ver4.mp4` (90초, 확인 완료)
참고 문서: `DeepVerify_영상수정브리프_v4.docx`, `TKG_reveal_higgsfield_prompt.md`

## 결론부터

- **UI 라벨(P0-3)은 아직 적용 안 됨.** Trust Score 패널, Claim Assessment 패널 둘 다 원래 제품 UI 텍스트만 있고, 보는 사람 눈높이의 콜아웃 라벨은 없음. 아래 표대로 추가하면 됨.
- **TKG 장면(P0-1)은 절반만 고쳐짐.** 카드 1개를 먼저 강조하는 훅은 이미 반영했는데, 그 다음 컷에서 노드 12개짜리 그래프가 통째로 나타나서 "그래프 전체를 한번에 보여주는" 원래 문제로 되돌아감. 게다가 그래프 내용이 "EU carbon compliance"로 바뀌어서 영상 나머지 부분(엔비디아 실적, 퀀텀 주식 클레임)과 소재가 안 맞음 — 심사위원 입장에서 갑자기 다른 얘기로 튀는 느낌.
- 자막 오타 수정("Disorganized" → "Organize")은 이미 잘 반영되어 있음.

---

## 1. TKG 장면 재구성

### 지금 상태 (1:10~1:20 구간, 프레임 확인함)

1. "Connect the full context." 자막과 함께 화면에 카드 1개(PREDICTION 태그)가 빛나며 강조됨 — 여기까지는 브리프 의도대로 잘 됨
2. 컷 전환 → "EU carbon compliance: The 2026 Enforcement Cap" 이라는 완전히 새로운 주제의 그래프가 **12개 노드 통째로** 화면에 뜸. 텍스트가 작아서 영상 재생 중엔 거의 안 읽힘
3. "See the complete picture." 자막과 함께 인물이 화면을 보는 리액션 컷 (이 리액션 컷 자체는 재사용 가능)

### 문제 두 가지

**(1) 소재 불일치.** 영상 전체가 "엔비디아 실적 뉴스 → 퀀텀 컴퓨팅 주식 클레임(IonQ, Rigetti) → 칩 수요"로 이어지는 투자자/시장 팩트체크 스토리인데, TKG 장면만 뜬금없이 "EU 탄소 컴플라이언스 규제" 얘기로 바뀜. 90초짜리 영상에서 마지막 하이라이트 장면이 갑자기 다른 세계관이면 심사위원이 맥락을 놓침.

**(2) "한 번에 다 보여주기" 문제가 재발함.** 브리프가 지적했던 원인 그대로 — 카드/노드가 많을수록 영상 모델이 텍스트를 한 샷에 정확히 렌더링 못 함. `TKG_reveal_higgsfield_prompt.md` 진단에 따르면 **카드 3개(연결선 2개)까지는 안정적으로 성공**했고, 이미 "AI 칩 수요" 시나리오로 실제 8초 클립까지 생성 완료된 상태(job_id `1cf940ba-eebc-40a4-9914-613aca02c928`). 지금 영상에 들어간 12노드 그래프는 이 성공 사례를 안 쓰고 새로 만든 것으로 보임.

### 추천 방향

**이미 성공한 "AI 칩 수요" 3카드 시나리오를 그대로 재사용**하는 걸 추천함. 이유:
- 이미 검증된 생성 파이프라인(이미지 우선 워크플로우)으로 성공한 에셋이라 재생성 리스크가 없음
- 내용이 앞부분 엔비디아/칩 관련 장면과 자연스럽게 이어짐 (EU 탄소 규제보다 훨씬 낫음)
- 마감이 내일(8/18 내부 목표)이라 새 소재로 처음부터 다시 도전할 시간 여유가 별로 없음

대안으로 EU 탄소 컴플라이언스 소재를 유지하고 싶다면, 아래 프롬프트의 카드 3개 문구만 그 소재로 바꿔서 동일한 방식으로 다시 생성하면 됨. 다만 소재 자체를 바꾸는 게 더 근본적인 해결책이라고 생각함.

### 실행 프롬프트 (이미지 우선 워크플로우)

**1단계 — Nano Banana Pro (정지 이미지, `end_image`용)**

```
A widescreen 16:9 product-demo shot of a computer monitor on a dark wood
desk in a warm, dim home-library office — leather chair, tall bookshelves,
a lit brass desk lamp, "Factagora" logo in blue at the top-left of the
screen. The monitor shows a clean light-gray dashboard UI with exactly
THREE connected knowledge-graph cards in a simple left-to-right layout,
each card a white rounded rectangle with one small colored tag at the
top-left and one short line of bold black sans-serif body text, joined by
thin blue arrows with tiny lowercase labels:

- Card 1, blue tag "CLAIM": "Global AI chip demand will double by 2027."
- Card 2, green tag "CAUSE": "Hyperscalers are tripling data-center capex."
- Card 3, purple tag "PREDICTION": "Chip supply will stay constrained
  through 2027."

Arrow 1 (Card 1 → Card 2) labeled "supports". Arrow 2 (Card 2 → Card 3)
labeled "causes". All card text must be large, bold, and fully legible
even at small size — no extra nodes, no clutter, no other UI elements.
Soft ambient studio lighting, shallow depth of field on the desk
foreground, photorealistic. Match the framing, monitor angle and desk
styling of the reference image exactly.
```
참고 이미지로 이미 업로드된 `TKG_reveal_reference_frame` (media_id `b6e2aaa8-fb30-475d-856f-bae0a0f327ea`)를 레퍼런스로 첨부.

**2단계 — Higgsfield 영상 생성 (seedance_2_0, 8초, `end_image` 첨부)**

```
8-second product UI reveal, 16:9, static camera with a very slow subtle
push-in (about 105% over 8 seconds). Start frame: only Card 1 ("CLAIM:
Global AI chip demand will double by 2027.") is visible and softly
glowing on an otherwise blank white dashboard — everything else empty.
Over the 8 seconds, a thin blue line draws out from Card 1, Card 2
("CAUSE") fades and slides into place and locks; then a second thin blue
line draws out, Card 3 ("PREDICTION") fades and slides into place and
locks. The final frame must exactly match the attached end_image — do
not add, remove, or alter any card or text. No cuts, no camera shake,
warm cinematic desk-lamp lighting throughout.
```
`end_image`에 1단계 결과물 첨부, 캐릭터 레퍼런스는 `TKG_character_reference_frame` (media_id `8ca649ae-c7a1-477b-a8f4-16be59aa7f31`) 사용.

**3단계 — 편집 합성**
- 위 8초 클립을 1:05~1:15 구간에 교체
- 기존 "See the complete picture." 리액션 컷(인물이 화면 보는 오버 더 숄더 샷)은 그대로 재사용 가능 — 화면 안 내용만 이번 3카드 최종 프레임으로 교체해서 다시 합성하거나, 시간 되면 같은 end_image로 리액션 컷도 재생성해서 화면 내용을 완전히 일치시키는 게 더 깔끔함

**자막 순서 (브리프 원안 그대로 적용 추천)**
1. "Connect the full context." — 카드 1개 강조 구간
2. "See how claims, evidence, and events connect." — 카드 2·3 연결되는 구간
3. **"Powered by Factagora's Temporal Knowledge Graph."** — "See the complete picture" 리액션 컷 구간

→ 지금 v4엔 3번째 자막이 아예 없음. "TKG"라는 이 회사 핵심 기술명이 영상 어디에도 안 나옴. CES 혁신상은 기술 차별성을 보는 자리라 마지막에 한 번은 기술명을 명시하는 게 나을 것 같음.

---

## 2. 주요 UI 라벨 추가

실제 화면 요소 기준으로 정리함 (브리프 표보다 구체적으로).

### Trust Score 패널 (약 0:28~0:38, "DeepVerify - AI Trust Layer" 카드)

| 화면 요소 | 추천 라벨 |
|---|---|
| 71% 게이지 (Trust Score) | See the overall trust score |
| Verified / False / Uncertain 카운트 칩 | Every claim sorted automatically |
| 개별 클레임 행 (% + 타임스탬프, 예: 72% · 2:16) | Jump straight to the moment |

### Claim Assessment 패널 (약 0:48~0:56, 태블릿 위 카드)

| 화면 요소 | 추천 라벨 |
|---|---|
| 42% 게이지 (Low Reliability) | See the overall trust score |
| Claim 1~6 리스트 + Verified/False 태그 | Verify each claim, one by one |
| View Full Report 버튼 | (라벨 불필요 — 버튼 자체로 자명함) |

### 표기 방식
- 말풍선형 콜아웃(둥근 사각 배지) + 가는 리더 라인으로 해당 요소를 가리키는 형태 추천. 화면 하단 큰 자막(주제 자막)과는 톤을 다르게 해서 "이건 UI 설명이다"라는 게 구분되게.
- 최소 1.5~2초 노출, 패널이 화면에 머무는 동안 유지
- 배경색은 제품 UI 팔레트(연회색/흰색 카드)에 맞춰서 튀지 않게

---

## 참고

- 검토용으로 뽑은 프레임 캡처는 `2. 프로젝트/2027 CES/image:video/_frames_review/` 폴더에 남겨뒀음. 확인 끝나면 지워도 되는 스크래치 파일임.
- Thomas 최종 리뷰 요청 이메일은 이 수정 반영 후에 보내는 게 순서상 맞을 것 같음.
