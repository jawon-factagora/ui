# DeepVerify · DeepStamp 제품 이미지/영상 브리프 (팀 리뷰용)

작성일: 2026-08-18 (최종본 확인 후 수정)
목적: CES 2027 혁신상 제출용 이미지·영상 자산 현황 정리 + 팀 결정 필요 사항 공유
마감: 내부 목표 **오늘(8/18)** / 공식 마감 **8/19**

> `image:video/최종` 폴더에 올라온 최종본(`DeepVerify.mp4`, `deepstamp.mp4`, `DeepVerify_extension-1~4.png`, `DeepStamp_extension-1~4.png`) 실제 프레임/이미지 다 확인하고 아래 내용 갱신함. 이전 버전 대비 좋아진 점부터 말하면 — **TKG 장면이랑 Trust Score 라벨은 이미 반영돼 있음.** 나머지는 아래 참고.

## 한눈에 보기

| | DeepVerify | DeepStamp |
|---|---|---|
| 영상 | `DeepVerify.mp4`, 93초 — **TKG 장면 재구성 완료** | `deepstamp.mp4`, 79초 — 자막이 기존 대본과 다르게 새로 바뀜(확인 필요) |
| 이미지 | 4장 전부 확정 상태로 보임 | 4장 확정, 4번째 카피 옵션 A로 결정됨 |
| CES 신청서 | v9 확정 | v4 확정, 대표 확정 항목 3개 남음 |
| 가장 급한 이슈 | Claim Assessment 패널 라벨만 남음(경미) | 배너에 오디오 디텍션 실제 화면이 들어감 — 개발 범위 설명과 맞는지 확인 필요 |

---

## 1. DeepVerify

### 영상 — `DeepVerify.mp4` (93초, 이전 90초에서 소폭 증가)

**요약 및 제작 의도**
유튜브 등에서 퍼지는 정보의 사실 여부를 실시간으로 확인해주는 브라우저 확장 프로그램을 소개하는 데모 영상. 고령층(문자 사기), 금융 투자자(엔비디아·퀀텀 주식 클레임), 학생(물리 강의 클레임), 전문직(탄소 규제 리서치) — 서로 다른 4개 페르소나가 각자 상황에서 거짓 정보에 노출되는 장면을 빠르게 보여준 뒤, DeepVerify가 실시간으로 신뢰도 점수를 매기고 근거·시점·인과관계를 그래프로 연결하는 흐름으로 마무리됨. "이 제품이 왜 필요한가"를 여러 시청자군이 각자 공감하게 만든 다음, 마지막엔 회사의 핵심 차별화 기술인 TKG(시점 지식 그래프)로 수렴시켜 "단순 팩트체크가 아니라 맥락까지 연결한다"는 걸 증명하려는 의도로 보임. "심사위원은 비전문가"라는 컨설턴트 피드백을 반영해서 기술 용어(TKG)는 맨 마지막에만 등장시키고, 그 전까지는 가치(발견·연결·신뢰)를 먼저 전달하는 구조로 짜여있음.

**TKG 장면(1:05~1:15 부근) — 재구성 완료로 확인됨.** 지난번에 정리한 수정안(`2026-08-17_DeepVerify_v4_TKG장면_UI라벨_수정안.md`)에서 제안한 방향 그대로 반영됨:
- "Connect the full context." 자막과 함께 카드 1개("Global AI chip demand will double by 2027.")가 먼저 뜨고
- 이어서 "Hyperscalers are tripling data-center capex." 카드가 연결되고
- 마지막으로 "Chip supply will stay constrained through 2027." 카드까지 순서대로 붙으며 3카드 그래프 완성
- "See the complete picture." 리액션 컷도 이 3카드 그래프로 다시 합성됨

12노드 그래프 통째로 보여주던 문제, "EU carbon compliance"로 소재 튀던 문제 둘 다 해결됨. 앞부분 엔비디아/칩 관련 장면과도 자연스럽게 이어짐. **이 부분은 재검토 불필요.**

- 다만 제안했던 3번째 자막 **"Powered by Factagora's Temporal Knowledge Graph."**는 아직 안 들어감 — 굳이 안 넣기로 한 거면 괜찮은데, 빠뜨린 거라면 마지막 리액션 컷에 한 줄 추가하는 걸 추천함. 이 자막 없이는 영상 어디에도 "TKG/Temporal Knowledge Graph"라는 핵심 기술명이 등장하지 않음.

**UI 라벨 — Trust Score 패널은 반영됨, Claim Assessment 패널은 아직 안 됨.**
- Trust Score 패널(0:28~0:38): 지난번 추천한 라벨 3개가 정확히 그대로 들어감 — "See the overall trust score", "Every claim sorted automatically", "Jump straight to the moment". **완료.**
- Claim Assessment 패널(0:48~0:58, 물리 강의 장면): 라벨 없이 그대로임. "Verify each claim, one by one" / "See the overall trust score" 두 개 아직 미반영. **여기만 남음.**

### 이미지 (`DeepVerify_extension-1~4.png`) — 4장 실물 확인함, 전부 확정 상태로 보임

- 1. "Can you trust what you read? / Now You Can." — 헤드라인 수정 반영 확인. Trust Score 패널(71%) 비주얼.
- 2. "Don't Just Watch. Verify." — 가짜뉴스 유튜브 썸네일 + 클레임 카드 예시.
- 3. "See the Evidence Instantly" — False 판정 클레임 + 출처(CNBC, Forbes) 연결.
- 4. "Confidence Starts With Context." — 타임스탬프 점프 기능 시연.

내용·완성도 문제없음. 다만 사소한 점 하나: 1번 이미지 서브카피는 "Verify Before You Trust."인데 영상 엔딩 자막은 "Verify Before You Believe."로 서로 다름. 브랜드 태그라인을 하나로 통일할지, 의도된 변주인지만 확인하면 될 것 같음.

**요약 및 기획 의도**
4장이 각각 제품의 다른 강점을 하나씩 맡도록 역할 분담돼 있음.
- 1번은 Trust Score 패널을 전면에 내세운 커버용 이미지 — 제품을 한 장으로 요약하는 대표 이미지 성격이라 신청서 커버로도 쓰임.
- 2번은 "탭 전환도, 검색도 필요 없다"는 실시간성·편의성 강조.
- 3번은 "판정만 하고 끝나는 게 아니라 근거까지 보여준다"는 신뢰성 강조.
- 4번은 "맥락 없이는 확신도 없다"는 TKG 철학을 기능(타임스탬프 점프)으로 풀어낸 것.

영상이 "왜 필요한가"를 감정적으로 보여준다면, 이미지 4장은 "무엇을 할 수 있는가"를 신뢰도·실시간성·근거·맥락 순으로 하나씩 기능적으로 증명하는 역할로 짜여있음.

### CES 신청서 (v9) — 변동 없음, 확정 상태

---

## 2. DeepStamp

### 영상 — `deepstamp.mp4` (79초)

**요약 및 제작 의도**
창작자(뮤지션 나디아)가 만든 원본 콘텐츠가 AI에 의해 무단으로 변형·재사용되는 걸 DeepStamp가 보이지 않는 지문으로 추적하고 증거화해주는 데모 영상. "In the age of AI, protecting your intellectual property is harder than ever."로 문제를 제시하고, 지문 등록 → 파생물 탐지 → 계보 추적 → 증거 확보 → 라이선싱까지 이어지는 제품 흐름을 보여준 뒤, 화가·사진작가 등 다른 창작자들의 몽타주로 "음악뿐 아니라 모든 창작 분야에 적용된다"는 메시지로 마무리됨. DB 테이블이나 딱딱한 UI 대신 "빛의 실", "성장하는 유기적 구조" 같은 추상적 비주얼로 지문·계보 개념을 표현해서, 기술을 설명하기보다 "내 창작물이 보호받는다"는 감정적 안도감을 전달하려는 의도로 보임. 나레이션 없이 자막(Hero Text + Lower Subtitle)과 음악만으로 전달하는 방식도 이런 감정 중심 톤에 맞춘 선택. (다만 아래에 짚었듯, 실제 최종본 자막 문구는 이 의도가 반영된 기존 대본과는 다르게 바뀌어 있어 확인이 필요함.)

**중요: 이 최종본 자막이 기존 문서(`2026-08-11_DeepStamp_영상브리프.md`, `2026-08-13_DeepStamp_자막정리.md`)와 다름.** 예전 대본은 "Every creation gets an origin." / "A familiar melody, somewhere it shouldn't be." 같은 나디아 1인칭 서사 구조였는데, 최종본은 "In the age of AI, protecting your intellectual property is harder than ever." / "Introducing DeepStamp." / "The tool that empowers creators to protect their IP." / "Stamp every creation with a unique fingerprint." / "Trace every variation and manage licensing." 같은, 좀 더 직설적인 제품 설명형 카피로 통째로 바뀜.

나디아 캐릭터, 창작자 몽타주 엔딩(화가/사진작가), "DeepStamp protects what's yours." 클로징, "Protect. Trace. Prove." 태그라인은 그대로 유지됨.

이게 의도된 최종 방향 전환이면 상관없는데, 팀 내에 공유 안 된 변경이면 **왜 바뀌었는지, 누가 승인한 건지 확인이 필요함.** 기존 문서 두 개는 이제 참고용으로만 두고 최신 상태 아님을 표시해두는 게 좋을 것 같음.

- 러닝타임은 79초로 이전 확인했던 78초와 거의 동일 — 기획 단계 128초 대비 짧은 건 최종 편집 방향으로 확정된 걸로 보임(더 이상 "왜 짧아졌나" 확인할 필요는 없어 보이고, 팀에서 이 길이로 가는 게 맞는지만 최종 컨펌하면 될 것 같음)
- 영상 안에서는 오디오 디텍션 같은 실제 제품 UI 스크린샷은 안 보이고, 지문/프로버넌스 그래프 전부 추상적 비주얼로 처리됨 — 이 부분은 스코프 이슈에서 상대적으로 안전해 보임 (아래 이미지 쪽이 더 문제)

### 이미지 — `DeepStamp_extension-1~4.png` 4장, 최종 매핑 확인

파일명과 기획 순서가 안 맞다고 지난번에 지적했는데, 최종본 기준으로 다시 확인한 매핑:

| 파일명 | 실제 컨셉 | 내용 |
|---|---|---|
| `extension-1.png` | 4. Real Usage Scene (신규) | "They Reworded It. / We Still Proved It." — **카피 옵션 A로 확정됨** |
| `extension-2.png` | 1. An Invisible DeepStamp | 나디아, "Embed a fingerprint into: Text/Image/Audio/Video/Code" |
| `extension-3.png` | 2. Beyond Copy Detection | 탐지 플로우 다이어그램 + **오디오 디텍션 실제 화면(91% High Similarity)** |
| `extension-4.png` | 3. Evidence That Holds Up | 포렌식 리포트 UI |

- 4번째 이미지 카피 옵션 미확정 건 — **해결됨**, A안으로 결정됨
- 파일명(1~4)과 실제 기획 컨셉 순서(4→1→2→3)가 여전히 안 맞음. 제출 직전 파일명을 컨셉 순서에 맞게 정리하는 게 헷갈림 방지에 좋을 것 같음

**요약 및 기획 의도**
1~3번이 "무엇을 하는 제품인가"를 개념 → 기술 차별점 → 신뢰성 순으로 쌓아가고, 4번이 "실제로 이렇게 쓰인다"는 사용 시나리오로 마무리하는 구조.
- 1번(An Invisible DeepStamp): 문서를 바꾸지 않고 보이지 않는 지문을 심는다는 핵심 개념 소개. Text/Image/Audio/Video/Code 전 영역에 적용 가능함을 아이콘으로 보여줌 — 다만 실제 개발은 텍스트 위주라, 이게 "이미 되는 것"인지 "앞으로의 방향성"인지 이미지만 봐서는 구분이 안 됨.
- 2번(Beyond Copy Detection): 단순 복제뿐 아니라 패러프레이즈·AI 재작성·번역까지 탐지한다는 기술 차별점. 실제 오디오 디텍션 화면을 증거로 붙여서 신뢰도를 높이려 한 것으로 보이는데, 이게 위에서 짚은 스코프 이슈와 직결됨.
- 3번(Evidence That Holds Up): 블록체인 타임스탬프까지 포함한 포렌식 리포트로 법적 검토에도 쓸 수 있다는 신뢰성 강조.
- 4번(Real Usage Scene, 신규): 원본과 AI 재작성본을 나란히 대조하는 실사용 시나리오. 저널리스트/작가가 실제로 겪을 법한 상황을 보여줘서, 앞 3장(개념 설명)과 다르게 "이렇게 쓰인다"는 현실감을 더하는 역할. 컨설턴트가 "이미지 3장뿐이라 실사용 장면이 없다"고 지적해서 추가된 배경.

### 핵심 이슈 — 오디오 디텍션 스코프, 이번엔 배너에 직접 들어감

`extension-3.png`("Beyond Copy Detection")의 오른쪽 UI 패널이 이전 초안(Text 탭, 18% Low Similarity)에서 **Audio 탭, 91% High Similarity 실제 검출 화면으로 교체됨.** 오디오 파형 매칭까지 상세하게 보여주는 스크린샷임.

근데 Thomas에게 보내려던 이메일 초안(8/13)에는 여전히 "현재 실제로 개발된 건 텍스트 영역 지문 인식뿐, 이미지·오디오는 미개발"이라고 적혀 있음. 지난 브리프에서 "8/17에 오디오 디텍션 스크린샷이 새로 생겨서 개발이 진전됐을 수도 있다"고 추측했는데, 이번에 그 스크린샷이 **CES 제출용 공식 배너 4종 중 하나에 그대로 들어갔다는 걸 확인함.** 즉 지금은 "혹시 모를 가능성"이 아니라 **실제 제출 자료에 오디오 기능이 작동하는 것처럼 보이는 화면이 들어간 상태**라, 확인 안 하고 넘어가면 안 될 것 같음.

- 오디오 핑거프린팅이 실제로 작동하는 상태라면 → 문제없음, 그냥 진행
- 아직 프로토타입/컨셉 수준이라면 → 심사위원에게 실제 개발 범위와 다르게 전달될 수 있어서, 이 배너를 다른 걸로 바꾸거나 "컨셉 이미지" 표시를 하는 게 안전할 것 같음
- Thomas 이메일 발송 여부와 별개로, 이 배너 하나는 팀에서 오늘 안에 확인해줘야 하는 항목으로 올려둠

### CES 신청서 (v4) — 변동 없음

**대표(randy) 확정 필요 항목 3개, 여전히 남아있음:**
1. 카테고리 개수 (3개 $3,597 vs 4개 $4,796)
2. 출시일 (2026.11.01 가정)
3. 가격 (API $499~/월 가정)

---

## 팀 결정 필요 사항 (업데이트)

1. ~~DeepStamp 4번째 배너 카피 확정~~ → **완료 (A안)**
2. ~~DeepVerify TKG 장면 재구성~~ → **완료**
3. ~~DeepVerify Trust Score 패널 UI 라벨~~ → **완료**
4. **DeepStamp `extension-3.png`의 오디오 디텍션 화면 — 실제 개발 상태와 맞는지 확인** (신규, 오늘 확인 필요)
5. **DeepStamp 영상 자막이 기존 대본과 다르게 바뀐 이유 확인** — 의도된 변경인지 팀 컨펌 필요
6. DeepVerify Claim Assessment 패널 UI 라벨 추가 (남은 작업)
7. DeepVerify TKG 리액션 컷에 "Powered by Factagora's Temporal Knowledge Graph." 자막 추가 여부 결정
8. DeepStamp 신청서 확정 항목 3개 — randy 컨펌 (카테고리 수/출시일/가격)
9. DeepStamp 배너 파일명 정리 (컨셉 순서에 맞게)
10. Thomas 회신 상태 확인 — DeepStamp 피드백 요청 메일 발송/회신 여부

## 참고 파일

- `2026-08-17_DeepVerify_v4_TKG장면_UI라벨_수정안.md`
- `2026-08-11_DeepStamp_영상브리프.md`, `2026-08-13_DeepStamp_자막정리.md` — **최종본 자막과 다름, 참고용으로만 볼 것**
- `2026-08-11_DeepStamp배너4종_기획안.md`
- `2026-08-13_Thomas_피드백요청_이메일초안.md` (미발송 초안으로 보임 — 발송 전 스코프 설명 최신화 필요)
