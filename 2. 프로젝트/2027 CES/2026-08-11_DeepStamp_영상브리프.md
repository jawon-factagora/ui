# DeepStamp CES 2027 Demo Video — Master Integrated Production Script & Technical Specification

**Version:** 0.1 (Draft — Notion "DeepStamp 데모 시나리오"를 샷 단위로 확장)
**Event:** CES 2027 Innovation Awards & Global Product Showcase
**Target Runtime:** 약 128초 (확정)
**Production Format:** No-Voiceover 기본 + Kinetic Typography + Dual Subtitles (EN/KR), Photorealistic First-Frame + Seedance 2.0 Motion + AE Composite (UI/텍스트는 전부 후반 합성)
**참고:** DeepVerify Master Integrated Production Script(Notion)의 샷 단위 구성 방식을 따르되, DeepStamp는 멀티 페르소나가 아니라 나디아 한 명의 이야기가 처음부터 끝까지 이어지는 단일 내러티브 구조라 페르소나 매트릭스 대신 캐릭터 시트로 대체했습니다. (2026-08-13 수정: 5장 테오 캐릭터 삭제, 나디아 단일 주인공으로 통일)
**제작 워크플로우:** 이미지는 GPT / Google Flow로 별도 제작 후 전달, 영상은 Higgsfield Seedance 2.0 (Unlimited 모델 — Seedance 2.0 Mini 또는 Enhanced Seedance 2.0 Fast, 720p, 클립당 4–15초)로 크레딧 소모 없이 생성.

> ⚠️ **클립당 15초 제한 주의:** 아래 샷 중 **Shot 1.1(22초)**만 Higgsfield 1클립 한도(최대 15초)를 초과합니다. 두 클립으로 나눠 생성 후 이어붙이는 걸 권장합니다 — 예: 1.1a(버튼 누르는 동작, ~10초) + 1.1b(웨이브폼에 구조가 자라나는 클로즈업, ~12초). 나머지 샷은 전부 15초 이내라 그대로 1클립씩 생성하면 됩니다.

---

## 확정 사항 (2026-08-11)

- **런타임**: 약 128초로 잡았으나, 실제 Seedance 생성 클립 길이가 계획보다 짧게 나오는 걸로 확인 → 아래 "내용 보완" 참고.
- **멀티미디어 프레이밍**: 시나리오는 제품의 방향성/비전을 보여주는 것이므로, "음악 → 미술 → 사진 → 영상 → 글"이 모두 연결되는 모습을 그대로 유지. (Shot 4.3의 다양한 창작자 몽타주 + Shot 5.2 클로징에서 표현, 5장 캐릭터 확장 없이도 유지됨)
- **캐릭터 (2026-08-13 수정)**: 테오(Theo Marsh) 삭제. 5장에서 갑자기 새 인물이 등장하는 게 뜬금없다는 피드백 반영 — 나디아(Nadia Cole) 한 명이 오프닝부터 클로징까지 이어지는 단일 주인공 구조로 변경.

---

## 1. Project Principles & Seedance 2.0 Motion Rules

- **No Voiceover (확정, 2026-08-13)**: 내레이션 없이 자막(Hero Text + Lower Subtitle)과 시네마틱 앰비언트 음악 + UI 사운드 이펙트로만 메시지 전달. SaaS 데모 영상 톤과 일치하고, 제작 리스크(보이스 캐스팅·녹음·싱크)도 줄어 이대로 확정.
- **Seedance 2.0 Motion Control**: 샷마다 카메라 모션(slow push-in / slow dolly-out / static)과 인물·오브젝트의 미세 행동을 명확히 지정
- **Hero Text**: 화면 중앙, 2~4단어 영/한 키네틱 타이포그래피 (Inter / SF Pro Bold, Sentence Case)
- **Dual Lower Subtitle**: 하단 1/3, 40% 반투명 블러 바 배경, 영문 상단 · 한글 하단
- **DeepStamp 고유 원칙 — "유기적 시각화" 우선**: 시나리오 원안에 명시된 대로, DB 테이블이나 딱딱한 UI 스크린보다 "작품에 고유한 DNA가 생기는 듯한" 유기적·추상적 비주얼(빛의 실, 파동, 성장하는 구조)을 우선한다. Provenance Graph도 노드-엣지 다이어그램이 아니라 살아있는 듯한 빛의 네트워크로 표현.
- **No Fake Text/UI in AI Video**: Seedance/Veo 생성 단계에서는 텍스트·UI 절대 생성 금지 → After Effects에서 그래픽 레이어로 합성
- **UI 스타일 — 글래스모피즘 (Glassmorphism)**: AE로 합성하는 모든 UI 요소(Report 카드, 배지, 라벨, 아이콘 패널)는 최신 SaaS 데모 영상 톤(Linear / Arc / Vercel / Notion AI 계열)의 글래스모피즘으로 통일합니다.
  - **배경**: 반투명 블러 유리 패널 (backdrop blur 20–40px), 화이트 또는 브랜드 블루 톤 8–15% 불투명도 — 뒤 배경의 색과 빛이 은은하게 비침
  - **테두리**: 1px 헤어라인, 반투명 화이트/라이트블루 글로우 스트로크
  - **그림자**: 부드럽고 낮은 불투명도의 확산형 드롭섀도 (elevation감)
  - **모서리**: 16–24px 라운드 코너
  - **컬러 악센트**: 아이콘·강조 요소는 브랜드 블루(#4C6FFF 계열), 나머지는 뉴트럴 글라스 톤
  - 기존 DeepStamp 배너 이미지의 카드 스타일(흰 배경 + 그림자)보다 한 단계 더 트렌디하게 — 배경이 비치는 반투명감이 핵심
- **워터마크/인코딩 방식 비공개**: 신청서 가드레일과 동일하게, "보이지 않는 지문을 생성한다"는 결과만 보여주고 기술적 인코딩 방식은 추상적 비주얼로만 암시 (실제 알고리즘 설명 금지)

---

## 2. 캐릭터 시트

| | Persona | 설명 | 공간 / 룩 |
|---|---------|------|-----------|
| Ch. Opening–5 (전편) | **Nadia Cole** (29, 여성, 인디 싱어송라이터) | 방금 완성한 원곡과 앨범 아트를 소중히 여기는 창작자. 공개(오프닝) → 등록(1장) → 파생물 감지(2~4장) → 무단 상업 사용 발견과 라이선스 해결(5장)까지 그녀 한 명의 여정으로 이어짐. 담담하다가 우려 → 안도의 감정선 | 아늑한 홈 레코딩 스튜디오, 따뜻한 텅스텐 조명, 오디오 인터페이스, 캐주얼 니트 |

> ~~Theo Marsh (디지털 아티스트)~~ — 2026-08-13 삭제. 5장에서 새 인물이 뜬금없이 등장한다는 피드백으로 나디아 단일 주인공 구조로 전환.

*(Seedance 특성상 "Keep exact same person, clothing, room, lighting" 지시를 각 샷에 반복해 인물 일관성을 유지합니다.)*

---

## 3. Chapter-by-Chapter Shot Specifications

### OPENING — THE VANISHING ORIGIN (0–16초, 3샷)

#### Shot O.1 — The Original
**Duration:** 4초 (2026-08-18 수정: 6초→4초, 첫 프레임 임팩트 강화) | **Shot Type:** Whip-pan hook insert → Close-up (50mm f/1.8)

- **연출:** (2026-08-18 수정) 정적인 "인물이 화면을 바라보는" 구도 대신, 모니터 위 웨이브폼이 펄스치는 타이트한 클로즈업으로 프레임 1부터 바로 시작 — 첫 0.5초 안에 화면에 움직임이 있어야 시선이 붙잡힘. 곧바로 빠른 위플래시 팬으로 나디아(Nadia)의 얼굴로 전환, 방금 완성한 곡을 흐뭇하게 바라보는 데서 샷이 마무리된다. (턴테이블 디테일 삭제 유지)
- **오디오:** 프레임 1부터 웨이브폼 펄스에 맞춘 또렷한 SFX 스팅어로 시작 → 곧바로 따뜻한 어쿠스틱 멜로디(원곡) + 아늑한 룸 앰비언스로 전환
- **Hero Text (EN/KR):** *(없음 — 감정 도입 샷)*
- **First-Frame Prompt (EN):**
  `A tight cinematic close-up of a glowing audio waveform pulsing rhythmically on a studio monitor screen, sharp focus, softly blurred track editor UI in the background, a faint reflection of a woman's face barely visible in the screen's glass. Deep warm tungsten lighting, shallow depth of field, energetic and alive rather than static. 8k photo realism. No readable text, no logos, no fake UI labels. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  스튜디오 모니터 화면 위에서 리드미컬하게 펄스치는 오디오 웨이브폼의 타이트한 시네마틱 클로즈업, 선명한 포커스. 배경엔 살짝 흐릿한 트랙 에디터 UI, 화면 유리에 인물 얼굴의 희미한 반사가 비침. 따뜻한 텅스텐 조명, 얕은 심도, 정적이지 않고 살아있는 느낌. 텍스트·로고·가짜 UI 라벨 없음.
- **Seedance 2.0 Prompt (EN):**
  `Fast whip-pan camera move: starts on a tight close-up of the waveform pulsing on the monitor screen, then whips rapidly to reveal Nadia's face in close-up as she watches her finished track with a warm, satisfied smile. Quick, energetic camera motion in the first half-second, settling into a soft, content close-up on her by the end of the shot. Warm tungsten lighting, shallow depth of field, 8k motion realism. Keep exact same woman, studio, and lighting as reference image, exclude turntable from frame. No text, no UI labels.`
- **Seedance 2.0 Prompt (KR 번역):**
  빠른 위플래시 팬 카메라 무브: 모니터 화면 위 웨이브폼이 펄스치는 타이트한 클로즈업에서 시작해, 빠르게 위플래시하며 방금 완성한 트랙을 흐뭇하고 만족스러운 미소로 바라보는 나디아의 얼굴 클로즈업으로 전환된다. 첫 0.5초는 빠르고 에너지 있는 카메라 무브, 샷 끝에는 부드럽고 만족스러운 그녀의 클로즈업으로 안착. 따뜻한 텅스텐 조명, 얕은 심도, 8K 모션 실사. 레퍼런스 이미지와 동일한 인물·스튜디오·조명 유지, 턴테이블은 프레임에서 제외. 텍스트·UI 라벨 없음.

#### Shot O.2 — Infinite Variations
**Duration:** 6초 | **Shot Type:** Wide dissolve montage

- **연출:** 원곡이 순식간에 여러 형태로 흩어진다 — Remix / AI Cover / Style Transfer / Generated Variation 카드가 화면 곳곳에 빠르게 떠오르며 뒤섞인다. 원본은 그 사이에 점점 묻힌다. (AE 합성으로 카드 라벨 추가 — Seedance 단계에서는 추상 라이트/파티클 모션만)
- **오디오:** 원곡 멜로디가 왜곡·리믹스되며 겹쳐지는 사운드 디자인
- **Hero Text (EN/KR):** *(없음, 자막만)*
- **Lower Subtitle (EN/KR):** Anyone can copy it. AI can transform it into thousands more. / 누구나 그대로 베낄 수 있고, AI는 그것을 수천 개로 변형할 수 있습니다.
- **First-Frame Prompt (EN, 2026-08-17 수정 — 실제 ver1.mp4에서 쓰인 "터널로 날아오는 웨이브폼 패널" 스타일에 맞춰 재작성, O.3과 시각적으로 이어지도록):**
  `A cinematic wide tunnel shot in deep navy digital space: translucent glass panels displaying audio waveform patterns fly rapidly toward camera from a distant vanishing point, connected by streaking blue light trails radiating from a glowing rounded-square icon holding a music-note symbol at the center. Elegant blue-violet glow, premium tech motion-graphic aesthetic, cinematic depth. No readable text, no logos other than the icon itself. 8k render.`
- **First-Frame Prompt (KR 번역):**
  짙은 네이비 디지털 공간 속 시네마틱 와이드 터널 샷. 오디오 웨이브폼이 그려진 반투명 유리 패널들이 저 멀리 소실점에서부터 카메라 쪽으로 빠르게 날아오고, 중앙의 빛나는 둥근 사각 아이콘(음표 심볼)에서 뻗어나온 블루 빛 궤적들이 이를 연결한다. 우아한 블루-바이올렛 글로우, 프리미엄 테크 모션그래픽 톤, 시네마틱한 깊이감. 아이콘 외 텍스트·로고 없음.
- **Seedance 2.0 Prompt (EN, 2026-08-17 수정 — 기존 버전이 11초 동안 같은 루프를 반복해 늘어지는 문제 있었음, 끊김 없이 계속 진행되는 모션으로 재작성):**
  `Continuous forward-tunnel motion: translucent waveform panels stream rapidly toward camera from the distance in an ever-increasing flow, light trails streaking past, panels multiplying and intensifying steadily without looping or repeating, building toward a denser, more layered swarm by the end. Deep navy background, elegant blue-violet glow, smooth continuous acceleration, no visible loop point. 8k motion realism. No text, no logos.`
- **Seedance 2.0 Prompt (KR 번역):**
  끊김 없이 이어지는 전진 터널 모션: 웨이브폼 패널들이 저 멀리서 카메라 쪽으로 점점 더 많이 흘러들어오고, 빛 궤적이 스쳐 지나가며, 패널이 루프나 반복 없이 꾸준히 늘어나고 강해지며 끝으로 갈수록 더 촘촘하고 겹겹이 쌓인 무리를 이룬다. 짙은 네이비 배경, 우아한 블루-바이올렛 글로우, 부드럽고 연속적인 가속, 눈에 띄는 루프 지점 없음. 8K 모션 실사. 텍스트·로고 없음.

#### Shot O.3 — Convergence & Reveal
**Duration:** 6초 | **Shot Type:** Center-frame hero shot

- **연출:** 흩어졌던 패널들이 정리되며 중앙의 원본 하나로 수렴한다. 그 위에 DeepStamp 심볼(지문/도장 모티프)이 빛으로 떠오르고, 작품 내부에 보이지 않는 유기적 구조(DNA처럼 뻗어나가는 빛의 선)가 생성된다.
- **오디오:** 수렴하는 사운드 스웰 + DeepStamp 브랜드 진입 사운드
- **Hero Text (EN/KR):** But where did it begin? / 하지만, 어디서부터 시작됐을까요?
  → 이어서 **DeepStamp. Protect the origin.** / **DeepStamp. 시작을 지키다.**
- **First-Frame Prompt (EN, 2026-08-17 수정 — O.2 터널 비주얼에서 매끄럽게 이어지도록, 실사 점프컷 없이 재작성):**
  `A cinematic center-frame hero shot in a deep navy, near-black digital space. Scattered translucent glass panels showing audio waveform patterns, connected by streaking blue light trails, have mostly converged toward the center of frame. At the convergence point, a glowing rounded-square icon holds a bright cyan-blue fingerprint symbol (not a music note), radiating a soft pulse of light. A few last light trails still streak inward toward it. Premium tech motion-graphic aesthetic, elegant blue glow, matches a modern SaaS product-reveal style. No readable text, no logos other than the fingerprint icon itself. 8k render.`
- **First-Frame Prompt (KR 번역):**
  짙은 네이비, 거의 검정에 가까운 디지털 공간 속 시네마틱 센터프레임 히어로 샷. 웨이브폼 패턴이 그려진 반투명 유리 패널들이 블루 빛 궤적으로 연결된 채 화면 중앙으로 대부분 수렴했다. 수렴점에는 빛나는 둥근 사각 아이콘이 있고, 그 안에 밝은 시안-블루 지문 심볼(음표 아님)이 부드러운 빛의 펄스를 내며 자리한다. 마지막 남은 몇 개의 빛 궤적이 여전히 안쪽으로 스쳐 들어온다. 프리미엄 테크 모션그래픽 톤, 우아한 블루 글로우, 최신 SaaS 제품 리빌 스타일. 지문 아이콘 외 텍스트·로고 없음.
- **Seedance 2.0 Prompt (EN):**
  `Center-frame hero shot continuing a convergence: the last streaking waveform panels and light trails pull inward and dissolve into a central glowing rounded-square icon. The icon completes its transformation as a bright cyan-blue fingerprint symbol, pulsing gently with light. Deep navy background, elegant blue glow, slow graceful motion, premium tech aesthetic. 8k motion realism. No text, no logos.`
- **Seedance 2.0 Prompt (KR 번역):**
  수렴이 이어지는 센터프레임 히어로 샷: 마지막 남은 웨이브폼 패널과 빛 궤적들이 안쪽으로 당겨지며 중앙의 빛나는 둥근 사각 아이콘 속으로 녹아든다. 아이콘은 밝은 시안-블루 지문 심볼로 변형을 완료하며 부드럽게 빛의 펄스를 낸다. 짙은 네이비 배경, 우아한 블루 글로우, 느리고 우아한 모션, 프리미엄 테크 톤. 8K 모션 실사. 텍스트·로고 없음.

---

### CHAPTER 1 — STAMP THE ORIGIN (18–40초, 1샷 · Higgsfield 클립 2개로 분할 생성)

#### Shot 1.1 — Registering the Work (1.1a + 1.1b, 총 22초 → 각 11초/11초로 분할 생성 후 편집 시 이어붙임)
**Duration:** 22초 | **Shot Type:** Medium → Insert (35mm f/1.8)

- **연출:** 작품을 공개하는 순간 창작자는 이후 어디서 어떻게 쓰이는지 알 수 없다는 문제 제시. 나디아가 완성한 원곡을 화면 속 DeepStamp 아이콘을 눌러 등록한다. 아이콘을 누르는 그 순간을 명확한 포커스 액션으로 강조. 곡을 중심으로 Creator / Creation Time / Original Work / Semantic·Creative Structure / Ownership / Provenance 요소가 추상적인 빛의 구조로 하나씩 생성된다. (데이터베이스 테이블이 아니라 유기적 성장 애니메이션으로)
- **오디오:** 차분한 신스 패드 + 구조 생성 사운드 이펙트
- **Hero Text (EN/KR):** Every creation gets an origin. / 모든 창작물에는 시작이 새겨집니다.
- **Lower Subtitle (EN/KR):** DeepStamp creates a unique fingerprint for the original work, preserving where it came from and when it was created. / DeepStamp는 원본 작품에 고유한 지문을 새겨, 언제 어디서 시작됐는지를 보존합니다.
- **First-Frame Prompt (EN):**
  `A premium cinematic medium shot of Nadia in her home studio, her fingertip pressing a glowing DeepStamp fingerprint icon on her monitor to register her finished track. The moment of the press is the clear focal action. The song's waveform begins to grow fine glowing organic structures around it, like a DNA helix forming. Warm studio lighting mixed with cool blue accent glow, shallow depth of field, 8k photo realism. Keep exact same woman, studio, and lighting as reference image. No readable UI text (icon glow only, no letters). --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  홈 스튜디오에서 완성한 트랙을 등록하기 위해 모니터 위 빛나는 DeepStamp 지문 아이콘을 손끝으로 누르는 나디아의 프리미엄 시네마틱 미디엄 샷. 아이콘을 누르는 순간이 명확한 포커스 액션. 곡의 웨이브폼 주위로 DNA 나선처럼 정교한 빛의 유기적 구조가 자라나기 시작한다. 따뜻한 스튜디오 조명과 차가운 블루 악센트 글로우가 섞임. 읽을 수 있는 텍스트 없음(아이콘 글로우만, 글자 없음).
- **Seedance 2.0 Prompt (EN):**
  `Medium shot of Nadia in her home studio. Slow push-in camera motion. Her fingertip presses a glowing DeepStamp fingerprint icon on the monitor screen, a clear deliberate tap, then she watches as the waveform grows fine glowing organic thread structures around it, like a DNA helix. Warm studio light with cool blue accent glow, 8k motion realism. Keep exact same person and studio. No text, no UI (icon glow only).`
- **Seedance 2.0 Prompt (KR 번역):**
  홈 스튜디오에 있는 나디아의 미디엄 샷. 천천히 카메라 푸시인. 손끝으로 모니터 화면 속 빛나는 DeepStamp 지문 아이콘을 또렷하게 누르고, 이어서 웨이브폼 주위로 DNA 나선처럼 정교한 빛의 유기적 구조가 자라나는 것을 지켜본다. 따뜻한 스튜디오 조명과 차가운 블루 글로우. 8K 모션 실사. 텍스트·UI 없음(아이콘 글로우만).

---

### CHAPTER 2 — DETECT WHAT CHANGED (4샷 · 2026-08-13 발견 트리거 샷 + 나디아 인서트샷 추가)

#### Shot 2.1 — The Discovery (신규)
**Duration:** 6초 | **Shot Type:** Medium insert, screen-lit (35mm f/1.8)

- **연출:** (신규) Chapter 2를 여는 계기 샷. 나디아가 노트북으로 영상 포털을 스크롤하다가 한 영상에서 멈춘다. 화면을 보며 미간을 살짝 찌푸리고 몸을 앞으로 기울인다 — "어? 이거 낯익은데?"라는 의심이 스치는 순간. 이 장면이 그녀가 DeepStamp로 확인해보게 되는 계기가 되고, 이어지는 Shot 2.2(파생 체인)로 넘어간다. (포털 UI는 AE 합성, Seedance 단계에서는 화면 불빛만 — 텍스트·UI 생성 금지 원칙 동일 적용)
- **오디오:** 조용한 룸 톤 + 스크롤 사운드, 이어서 긴장감 있는 서스펜디드 노트
- **Hero Text (EN/KR):** *(없음)*
- **Lower Subtitle (EN/KR):** A familiar melody, somewhere it shouldn't be. / 낯익은 멜로디가, 있어서는 안 될 곳에.
- **First-Frame Prompt (EN):**
  `A cinematic medium insert shot of Nadia in her home studio, sitting with her laptop, scrolling through a video feed. She pauses, leaning in slightly, eyebrows drawing together with a flicker of suspicion as she watches something on the screen. Cool blue-white glow from the laptop screen lights her face, warm studio lighting behind her. Shallow depth of field, 8k photo realism. Keep exact same woman and studio as reference image. No readable text, no logos, no fake UI (screen glow only). --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  홈 스튜디오에서 노트북으로 영상 피드를 스크롤하던 나디아의 시네마틱 미디엄 인서트 샷. 화면 속 무언가를 보다가 멈추고, 살짝 몸을 기울이며 미간을 찌푸리고 옅은 의심의 표정을 짓는다. 노트북 화면의 차갑고 하얀 빛이 얼굴을 비추고, 뒤로는 따뜻한 스튜디오 조명. 얕은 심도, 8K 포토리얼리즘. 레퍼런스 이미지와 동일한 인물·스튜디오 유지. 읽을 수 있는 텍스트·로고·가짜 UI 없음(화면 불빛만).
- **Seedance 2.0 Prompt (EN):**
  `Medium insert shot of Nadia in her home studio with her laptop. Slow subtle push-in. She scrolls, then pauses and leans in slightly, her expression shifting from casual scrolling to a flicker of suspicion as she watches the screen closely. Cool blue-white laptop glow on her face, warm studio lighting behind her. 8k motion realism. Keep exact same person and studio. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  홈 스튜디오에서 노트북을 보고 있는 나디아의 미디엄 인서트 샷. 천천히 살짝 푸시인. 스크롤하다가 멈추고 살짝 몸을 기울이며, 무심하게 보던 표정이 화면을 유심히 보는 옅은 의심의 표정으로 바뀐다. 노트북의 차갑고 하얀 빛이 얼굴에, 뒤로는 따뜻한 스튜디오 조명. 8K 모션 실사. 텍스트·UI 없음.

#### Shot 2.2 — The Derivation Chain
**Duration:** 12초 | **Shot Type:** Wide flow visualization

- **연출:** 원곡 → AI Cover → Remix → Short-form edit → Generated variation으로 이어지는 파생 체인이 순차적으로 화면에 나타난다. 각 단계마다 원곡에서 뻗어나온 빛의 가지가 형태를 바꾸며 이어진다.
- **오디오:** 각 파생 단계마다 미묘하게 음색이 변하는 원곡 모티프
- **Hero Text (EN/KR):** *(없음, 흐름 샷)*
- **First-Frame Prompt (EN):**
  `A cinematic abstract wide shot showing a glowing light chain branching from a central original artwork icon through four evolving nodes representing AI cover, remix, short-form edit, and generated variation. Deep navy background, elegant blue-to-violet gradient glow, clean geometric flow. No readable text, no UI. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  중앙의 원본 작품 아이콘에서 AI 커버, 리믹스, 숏폼 편집, 생성 변형이라는 네 개의 진화하는 노드로 뻗어나가는 빛의 체인을 보여주는 추상 와이드 샷. 짙은 네이비 배경, 우아한 블루-바이올렛 그라데이션 글로우. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Wide abstract shot of a glowing light chain smoothly branching outward from a central artwork icon, forming four sequential evolving nodes one after another. Deep navy background, elegant blue-to-violet gradient glow, graceful flowing motion. 8k motion realism. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  중앙의 작품 아이콘에서 빛의 체인이 부드럽게 뻗어나가며 네 개의 진화하는 노드가 순차적으로 형성되는 추상 와이드 샷. 짙은 네이비 배경, 우아한 블루-바이올렛 그라데이션 글로우, 우아한 흐름 모션. 8K 모션 실사. 텍스트·UI 없음.

#### Shot 2.3 — Watching It Unfold (신규 인서트)
**Duration:** 5초 | **Shot Type:** Close-up insert (50mm f/1.8)

- **연출:** (신규) 추상 시퀀스 사이에 나디아를 다시 붙여 스토리 연속성 확보. Shot 2.1에서 의심을 품고 DeepStamp로 확인해본 나디아가, 자신의 모니터 화면 속에서 파생 체인이 하나씩 형성되는 걸 지켜본다. 담담하지만 살짝 긴장된 표정으로 화면에 시선을 고정.
- **오디오:** 2.1의 파생 체인 사운드가 이어지는 소프트한 룸 톤
- **Hero Text (EN/KR):** *(없음, 인서트샷)*
- **First-Frame Prompt (EN):**
  `A cinematic close-up insert shot of Nadia in her home studio, her face lit by the cool blue glow of her monitor, watching intently with a calm but slightly guarded expression as something unfolds on screen. Warm studio background softly blurred behind her, cool blue accent light on her face. Shallow depth of field, 8k photo realism. Keep exact same woman and studio as reference image. No text, no UI. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  홈 스튜디오에서 모니터의 차가운 블루 글로우가 얼굴에 비치는 나디아의 클로즈업 인서트 샷. 화면 속에서 무언가 펼쳐지는 것을 담담하지만 살짝 경계하는 표정으로 지켜본다. 뒤로 흐릿하게 보이는 따뜻한 스튜디오 배경, 얼굴에 비치는 차가운 블루 악센트 라이트. 얕은 심도, 8K 포토리얼리즘. 레퍼런스 이미지와 동일한 인물·스튜디오 유지. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Close-up insert shot of Nadia in her home studio. Static camera, subtle handheld breathing motion. Her face is lit by the cool blue glow of her monitor as she watches intently, expression shifting slightly from calm to quiet concern. Warm studio background softly blurred, cool blue accent light on her face. 8k motion realism. Keep exact same person and studio. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  홈 스튜디오에 있는 나디아의 클로즈업 인서트 샷. 고정 카메라, 미세한 핸드헬드 호흡감. 모니터의 차가운 블루 글로우가 얼굴에 비치는 채로 화면을 골똘히 지켜보며, 표정이 담담함에서 조용한 우려로 살짝 변화한다. 뒤로 흐릿한 따뜻한 스튜디오 배경, 얼굴의 블루 악센트 라이트. 8K 모션 실사. 텍스트·UI 없음.

#### Shot 2.4 — Scan & Classify
**Duration:** 12초 | **Shot Type:** Close hero shot

- **연출:** DeepStamp가 각 파생 콘텐츠를 스캔하며 관계 라벨(Original / Derived / Remixed / AI Generated / Independent)이 각 노드 위에 순서대로 나타난다. (라벨은 AE 합성)
- **오디오:** 스캔 사운드 이펙트 + 분류 완료 차임
- **Hero Text (EN/KR):** Trace every variation back to its origin. / 모든 변형을 원본까지 되짚습니다.
- **Lower Subtitle (EN/KR):** The work can change. The origin doesn't. Even when the work is rewritten, remixed, or regenerated, DeepStamp helps identify its relationship to the original. / 작품은 변할 수 있지만, 시작은 변하지 않습니다. 다시 쓰이거나 리믹스되거나 재생성되어도 DeepStamp는 원본과의 관계를 밝혀냅니다.
- **First-Frame Prompt (EN):**
  `A cinematic close hero shot of a glowing scanning beam sweeping across a network of derivative light nodes, each node softly illuminating in a distinct color as it is classified. Deep navy background, elegant blue scanning light, premium tech aesthetic. No readable text, no UI. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  파생 노드 네트워크를 가로지르는 빛나는 스캔 빔이 각 노드를 순서대로 은은하게 다른 색으로 밝히며 분류하는 시네마틱 클로즈 히어로 샷. 짙은 네이비 배경, 우아한 블루 스캔광. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Close hero shot of a glowing scanning beam smoothly sweeping across a network of light nodes, each node softly illuminating in sequence as it is classified. Deep navy background, elegant blue scanning light, graceful motion. 8k motion realism. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  빛 노드 네트워크를 부드럽게 가로지르는 스캔 빔이 각 노드를 순서대로 은은하게 밝히며 분류하는 클로즈 히어로 샷. 짙은 네이비 배경, 우아한 블루 스캔광, 우아한 모션. 8K 모션 실사. 텍스트·UI 없음.

---

### CHAPTER 3 — TRACE THE LINEAGE (3샷 · 2026-08-13 나디아 인서트샷 추가)

#### Shot 3.1 — The Provenance Graph Forms
**Duration:** 13초 | **Shot Type:** Wide reveal

- **연출:** 원본 하나에서 시작해 DeepStamp가 분석하며 파생 콘텐츠로 연결선이 뻗어나가, 하나의 거대한 Creative Provenance Graph가 완성된다. 유기적으로 살아있는 듯한 빛의 네트워크 (딱딱한 노드-엣지 다이어그램 지양).
- **오디오:** 확장되는 네트워크 사운드, 점점 풍성해지는 음악적 레이어
- **Hero Text (EN/KR):** *(없음, 흐름 샷)*
- **First-Frame Prompt (EN):**
  `A cinematic wide shot of an organic, living network of glowing light connections expanding outward from a single origin point into a vast web, resembling neural pathways rather than a rigid diagram. Deep navy background, elegant blue-violet glow, majestic scale. No readable text, no UI. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  하나의 시작점에서 광대한 그물망으로 뻗어나가는, 딱딱한 다이어그램이 아니라 신경망처럼 살아있는 유기적 빛의 연결 네트워크를 보여주는 시네마틱 와이드 샷. 짙은 네이비 배경, 우아한 블루-바이올렛 글로우, 웅장한 스케일. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Wide shot of an organic living network of glowing light connections growing outward from a single origin point into a vast web, pulsing gently like neural pathways. Deep navy background, elegant blue-violet glow, slow majestic expansion. 8k motion realism. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  하나의 시작점에서 광대한 그물망으로 자라나며, 신경망처럼 은은하게 맥동하는 유기적 빛의 연결 네트워크를 보여주는 와이드 샷. 짙은 네이비 배경, 우아한 블루-바이올렛 글로우, 느리고 웅장한 확장. 8K 모션 실사. 텍스트·UI 없음.

#### Shot 3.2 — Following Along (신규 인서트)
**Duration:** 5초 | **Shot Type:** Close-up insert (50mm f/1.8)

- **연출:** (신규) 그래프가 완성되는 걸 보던 나디아가, 화면 속 무언가를 발견한 듯 몸을 살짝 앞으로 기울인다. 표정에 옅은 호기심과 긴장이 스친다. 다음 샷(포커스풀로 한 갈래만 밝아지는)이 그녀의 시선을 따라가는 것처럼 느껴지게 하는 연결 인서트.
- **오디오:** 조용한 발견의 순간을 강조하는 은은한 사운드
- **Hero Text (EN/KR):** *(없음, 인서트샷)*
- **First-Frame Prompt (EN):**
  `A cinematic close-up insert shot of Nadia in her home studio, leaning slightly forward toward her monitor, a flicker of curiosity and quiet tension crossing her face as she notices something on screen. Cool blue monitor glow on her face, warm studio background softly blurred behind her. Shallow depth of field, 8k photo realism. Keep exact same woman and studio as reference image. No text, no UI. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  홈 스튜디오에서 모니터 쪽으로 살짝 몸을 기울이는 나디아의 클로즈업 인서트 샷. 화면 속에서 무언가를 발견한 듯 얼굴에 옅은 호기심과 조용한 긴장이 스친다. 얼굴에 비치는 차가운 모니터 블루 글로우, 뒤로 흐릿한 따뜻한 스튜디오 배경. 얕은 심도, 8K 포토리얼리즘. 레퍼런스 이미지와 동일한 인물·스튜디오 유지. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Close-up insert shot of Nadia in her home studio. Slow subtle lean-in toward the monitor, a flicker of curiosity and quiet tension crossing her face as she notices something on screen. Cool blue monitor glow on her face, warm studio background softly blurred. 8k motion realism. Keep exact same person and studio. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  홈 스튜디오에 있는 나디아의 클로즈업 인서트 샷. 모니터 쪽으로 천천히 살짝 몸을 기울이며, 화면 속에서 무언가를 발견한 듯 얼굴에 옅은 호기심과 조용한 긴장이 스친다. 얼굴에 비치는 차가운 모니터 블루 글로우, 흐릿한 따뜻한 스튜디오 배경. 8K 모션 실사. 텍스트·UI 없음.

#### Shot 3.3 — Follow One Thread
**Duration:** 13초 | **Shot Type:** Close focus pull

- **연출:** 그래프 전체를 보여주는 데서 끝내지 않고, 특정 파생 작품 하나를 선택하는 순간 Original → Remix → AI Variation이라는 하나의 경로만 밝게 강조되며 나머지는 어둡게 페이드된다. (컨설팅 피드백 원칙 동일 적용: "전체를 보는 것"이 아니라 "발견의 순간"이 와우 포인트)
- **오디오:** 포커스 전환 사운드 + 발견의 순간을 강조하는 상승 톤
- **Hero Text (EN/KR):** Every variation, traced back to you. / 모든 변형은, 당신에게로 이어집니다.
- **Lower Subtitle (EN/KR):** Follow the lineage of your creation, from the original to every derivative that follows. / 당신 작품의 계보를, 원본부터 모든 파생물까지 따라가 보세요.
- **First-Frame Prompt (EN):**
  `A cinematic close focus-pull shot within the light network, where one single glowing path (Original to Remix to AI Variation) brightens sharply while the surrounding network dims into soft blur. Deep navy background, elegant blue glow highlighting the single thread. No readable text, no UI. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  빛의 네트워크 안에서 하나의 경로(원본→리믹스→AI 변형)만 선명하게 밝아지고 주변 네트워크는 부드럽게 흐려지며 어두워지는 시네마틱 클로즈 포커스풀 샷. 짙은 네이비 배경, 우아한 블루 글로우가 하나의 실을 강조. 텍스트·UI 없음.
- **Seedance 2.0 Prompt (EN):**
  `Close focus-pull shot within the light network. Camera slowly racks focus as one glowing path sharpens and brightens while the surrounding network softly dims and blurs. Deep navy background, elegant blue glow. 8k motion realism. No text, no UI.`
- **Seedance 2.0 Prompt (KR 번역):**
  빛의 네트워크 안에서의 클로즈 포커스풀 샷. 카메라가 천천히 초점을 이동시키며 하나의 경로가 선명해지고 밝아지는 동안 주변 네트워크는 부드럽게 흐려진다. 짙은 네이비 배경, 우아한 블루 글로우. 8K 모션 실사. 텍스트·UI 없음.

---

### CHAPTER 4 — FROM DISCOVERY TO EVIDENCE (90–109초, 3샷 · 2026-08-18 수정: 실제 프로덕트 스크린샷 인서트 추가)

#### Shot 4.1 — The Report
**Duration:** 8초 | **Shot Type:** Insert sequence

- **연출:** 그래프에서 하나의 파생물을 선택하면 DeepStamp Report가 나타난다. 복잡한 리포트 전체가 아니라 세 요소만 순서대로 강조: ORIGIN(원본 + 최초 등록 시점) → RELATIONSHIP(Original → AI Variation) → TIMELINE(원본 → 변형 → 발견 시점).
- **오디오:** 세 요소가 순서대로 나타날 때마다 짧은 확인 사운드
- **Hero Text (EN/KR):** From connection to evidence. / 연결에서 증거로.
- **Lower Subtitle (EN/KR):** Turn discovery into evidence creators and rights holders can actually use. / 발견을 창작자와 권리자가 실제로 쓸 수 있는 증거로 바꿉니다.
- **First-Frame Prompt (EN):**
  `A cinematic clean insert shot of a minimal report card materializing in glowing light, showing three sequential elements — origin, relationship, timeline — each appearing with a soft light pulse. Deep navy background with a frosted glass (glassmorphism) report panel, translucent with soft blur and a thin light border. No readable text (placeholder blocks only), no logos. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  깔끔한 리포트 카드가 빛으로 형성되며, Origin·Relationship·Timeline 세 요소가 순서대로 부드러운 빛의 펄스와 함께 나타나는 시네마틱 인서트 샷. 짙은 네이비 배경 위에 깔끔한 화이트-블루 리포트 패널. 읽을 수 있는 텍스트 없음(플레이스홀더 블록만), 로고 없음.
- **Seedance 2.0 Prompt (EN):**
  `Clean insert shot of a minimal report panel forming in glowing light. Three placeholder sections appear one after another, each with a soft light pulse. Deep navy background, frosted glass (glassmorphism) panel glow with soft blur and thin light border. 8k motion realism. No text, no logos.`
- **Seedance 2.0 Prompt (KR 번역):**
  미니멀한 리포트 패널이 빛으로 형성되는 클린 인서트 샷. 세 개의 플레이스홀더 섹션이 순서대로 나타나며 각각 부드러운 빛의 펄스를 낸다. 짙은 네이비 배경, 깔끔한 화이트-블루 패널 글로우. 8K 모션 실사. 텍스트·로고 없음.

#### Shot 4.2 — Proof It's Real (신규, 2026-08-18)
**Duration:** 3초 | **Shot Type:** Real screen capture insert (AI 생성 아님)

- **연출:** Shot 4.1의 추상 리포트 리빌 직후, 실제 DeepStamp 프로덕트 화면으로 짧게 컷인. 오디오 감지 탭 — 원곡 파형과 서스펙트 파형을 나란히 비교하며 "91% High Similarity" 매치가 뜨는 실제 작동 화면. 지금까지의 추상적 글래스모피즘 비주얼과 대비되는 진짜 UI를 짧고 강하게 보여줘서 "이건 컨셉이 아니라 실제로 작동한다"는 신뢰를 준다.
- **소스:** AI 생성 이미지/영상 아님. 실제 DeepStamp 프로덕트 스크린샷(오디오 감지, 91% High Similarity 매치) 사용. 파일: `DeepStamp_real-screen_audio-detection.png` (`image:video` 폴더 저장)
- **AE 컴포지팅 노트:** 정지 스크린샷에 슬로우 push-in(105%→112%, 3초에 걸쳐), 살짝 vignette로 화면 프레임감 살리기, 브랜드 톤에 맞춰 약한 blue color grade. Shot 4.1의 네이비 배경에서 자연스럽게 이어지도록 페이드인/아웃 각 0.2초.
- **오디오:** 리포트 확인음 1회, 짧고 절제되게
- **Hero Text (EN/KR):** *(없음)*
- **Lower Subtitle (EN/KR):** This is DeepStamp, actually working. / 지금 보시는 건, 실제로 작동하는 DeepStamp 화면입니다.

#### Shot 4.3 — Report in Motion
**Duration:** 8초 | **Shot Type:** Fast transition montage

- **연출:** 리포트를 손에서 손으로 전달하는 대신, 서로 다른 창작 분야의 아티스트들이 각자의 작업 공간에서 자신의 화면으로 DeepStamp 리포트를 확인하는 병렬 몽타주. 뮤지션(홈 스튜디오) → 화가(아트 스튜디오) → 사진작가(밝은 로프트) → 영상 크리에이터(편집실) → 작가(미니멀한 책상) 순으로 빠르게 이어짐. DeepStamp가 특정 업계 하나가 아니라 다양한 창작자에게 두루 쓰인다는 걸 보여주는 게 목적.
- **오디오:** 빠른 전환 스위시 사운드 4~5회
- **Hero Text (EN/KR):** *(없음, 몽타주)*
- **First-Frame Prompt (EN):**
  `A fast cinematic montage of five different creative professionals, each in their own distinct workspace, looking fondly at a glowing DeepStamp report on their own screen: a musician in a home studio, a painter in an art studio, a photographer in a bright loft, a filmmaker at an editing bay, a writer at a minimal desk. Each vignette softly blurred into the next. Deep navy background with warm accent lighting per scene. No readable text, no logos. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  서로 다른 다섯 창작 분야의 사람들이 각자의 작업 공간에서 빛나는 DeepStamp 리포트를 자신의 화면으로 흐뭇하게 확인하는 빠른 시네마틱 몽타주: 홈 스튜디오의 뮤지션, 아트 스튜디오의 화가, 밝은 로프트의 사진작가, 편집실의 영상 크리에이터, 미니멀한 책상의 작가. 각 장면이 부드럽게 다음으로 블러 전환. 짙은 네이비 배경에 장면별 따뜻한 악센트 조명. 텍스트·로고 없음.
- **Seedance 2.0 Prompt (EN):**
  `Fast montage of five different creative professionals in their own distinct workspaces, each looking at a glowing report on their own screen: musician, painter, photographer, filmmaker, writer. Each cut softly blurred into the next for a seamless feel. Deep navy background, warm accent lighting per scene. 8k motion realism. No text, no logos.`
- **Seedance 2.0 Prompt (KR 번역):**
  서로 다른 다섯 창작 분야 사람들이 각자의 작업 공간에서 자신의 화면 속 리포트를 확인하는 빠른 몽타주: 뮤지션, 화가, 사진작가, 영상 크리에이터, 작가. 각 컷이 부드럽게 다음으로 블러 전환되며 매끄러운 흐름을 만든다. 짙은 네이비 배경, 장면별 따뜻한 악센트 조명. 8K 모션 실사. 텍스트·로고 없음.

---

### CHAPTER 5 — THE FUTURE OF CREATIVE OWNERSHIP (2샷, 약 21초 · 2026-08-13 수정: 테오 삭제, 나디아 스토리로 통일)

#### Shot 5.1 — From Dispute to License
**Duration:** 7초 | **Shot Type:** Transformation shot

- **연출:** (기존 Theo 등장 샷 삭제 → Shot 4.3의 나디아 리포트 화면에서 바로 이어짐) 나디아의 리포트 화면에서, 자신의 원곡이 허락 없이 브랜드 광고에 쓰인 파생물이 발견된다. (2026-08-14 수정) 포인트는 "소송을 피한다"가 아니라 "라이선스를 가질 수 있다" — 두 노드(원곡 ↔ 상업 광고 파생물) 사이의 긴장된 빨간 연결선이 부드럽게 풀리며, 나디아가 실제로 라이선스 계약을 맺는 초록색 연결선으로 바뀐다. Creative Provenance Graph에 Original → Licensed Derivative 관계가 새로 생기고, 리포트가 나디아 → 레이블/저작권 팀 → 브랜드로 전달되며 라이선스 수익이 나디아에게 돌아오는 구조를 암시한다.
- **오디오:** 갈등에서 해결로 전환되는 부드러운 톤
- **Hero Text (EN/KR):** From misuse to a license you control. / 무단 사용에서, 당신이 주도하는 라이선스로.
- **Lower Subtitle (EN/KR):** When your work is used without permission, DeepStamp turns it into a licensing deal you control. / 허락 없이 쓰인 걸 발견하면, DeepStamp가 이를 당신이 주도하는 라이선스 계약으로 바꿉니다.
- **First-Frame Prompt (EN):**
  `A cinematic transformation shot where a tense red connection line between two artwork nodes smoothly softens and turns into a calm glowing green "license" thread, pulsing gently as if an active exchange has begun. Deep navy background, elegant color shift from warning red to trust green. No readable text, no logos. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  두 작품 노드 사이의 긴장된 빨간 연결선이 부드럽게 누그러지며, 마치 실제 거래가 시작된 것처럼 은은하게 맥동하는 초록색 "라이선스" 실로 변하는 시네마틱 전환 샷. 짙은 네이비 배경, 경고의 빨강에서 신뢰의 초록으로 우아하게 색이 바뀜. 텍스트·로고 없음.
- **Seedance 2.0 Prompt (EN):**
  `Transformation shot of a tense red connection line between two glowing nodes smoothly softening and shifting into a calm green license thread that gently pulses, suggesting an active, ongoing exchange. Deep navy background, graceful color transition. 8k motion realism. No text, no logos.`
- **Seedance 2.0 Prompt (KR 번역):**
  두 개의 빛나는 노드 사이 긴장된 빨간 연결선이 부드럽게 누그러지며 차분한 초록색 라이선스 실로 바뀌고, 실제 거래가 이어지고 있는 듯 은은하게 맥동한다. 짙은 네이비 배경, 우아한 색 전환. 8K 모션 실사. 텍스트·로고 없음.

#### Shot 5.2 — One Network, Every Medium (Closing)
**Duration:** 14초 | **Shot Type:** Wide expansion → Logo card

- **연출:** 음악 → 미술 → 사진 → 영상 → 글, 서로 다른 창작물들이 하나의 DeepStamp 네트워크로 연결된다. 마지막에는 화면이 부드럽게 페이드되며 DeepStamp 로고가 중앙에 떠오른다.
- **오디오:** 상승하는 시네마틱 하모니 스웰 → 맑고 투명한 브랜드 징글로 마무리
- **Hero Text (EN/KR):**
  When anything can be generated, your origin still protects what's yours. / 무엇이든 생성될 수 있는 시대에도, 당신의 시작이 당신의 것을 지켜줍니다.
  → **DeepStamp. Protect. Trace. Prove.** / **DeepStamp. 지키다. 추적하다. 증명하다.**
- **Bottom Credit:** CES 2027 Innovation Awards Showcase | Powered by Factagora
- **First-Frame Prompt (EN):**
  `A cinematic wide shot of five distinct glowing creative-medium icons (music note, paint stroke, photo frame, film reel, text lines) connecting into one unified light network, then softly fading to a clean white background where a minimalist DeepStamp fingerprint logo gently animates in at the center. Deep navy transitioning to clean white, elegant blue glow, premium brand finish. 8k render. --ar 16:9 --style raw --v 6.0`
- **First-Frame Prompt (KR 번역):**
  음악·미술·사진·영상·글을 상징하는 다섯 개의 서로 다른 빛나는 아이콘이 하나로 통합된 빛의 네트워크로 연결되고, 이후 깨끗한 화이트 배경으로 부드럽게 페이드되며 중앙에 미니멀한 DeepStamp 지문 로고가 은은하게 애니메이션되는 시네마틱 와이드 샷. 짙은 네이비에서 화이트로 전환, 우아한 블루 글로우, 프리미엄 브랜드 마무리.
- **Seedance 2.0 Prompt (EN):**
  `Wide shot of five distinct creative-medium icons drifting together and connecting into one unified glowing network, then the whole scene softly fades to a clean white background as a minimalist fingerprint logo gently animates in at the center. Deep navy to white transition, elegant blue glow, premium motion graphic finish. 8k resolution.`
- **Seedance 2.0 Prompt (KR 번역):**
  다섯 개의 서로 다른 창작 매체 아이콘이 함께 모여 하나의 통합된 빛나는 네트워크로 연결되고, 전체 장면이 깨끗한 화이트 배경으로 부드럽게 페이드되며 중앙에 미니멀한 지문 로고가 은은하게 애니메이션되는 와이드 샷. 짙은 네이비에서 화이트로 전환, 우아한 블루 글로우, 프리미엄 모션 그래픽 마무리. 8K 해상도.

---

## 4. CES 제출 기술 스펙 체크리스트

- [ ] 파일 형식: mp4 / avi / mpeg4 / mov
- [ ] 용량: 100MB 이하
- [ ] 영문 버전 필수 (영상 자체는 영어, 자막도 영어 필수 / 한글은 참고용 병기)
- [ ] 영상 길이: 2분 내외 — 샷리스트 기준 합산은 약 131초(5장 축소 −7초, Ch2·Ch3 인서트샷 +10초, Ch2 발견 트리거샷 +6초, Ch4 실제 스크린샷 인서트 +3초, O.1 임팩트 강화로 −2초 반영). 2분(120초)을 넘으니 편집 단계에서 트리밍 필요할 수 있음. 실제 Higgsfield 렌더링 클립은 계획보다 짧게 나오는 경향도 있어 최종 길이는 클립 다 뽑은 뒤 재확인 필요
- [ ] 하단 자막(영문) 필수 — Lower Subtitle 문구가 곧 자막 스크립트
- [ ] 완성 후 Thomas에게 이메일로 최종 리뷰 요청 (컨설팅 노트 기준)

## 5. 다음 할 일

0. **(2026-08-17 완료)** ver1.mp4 검수 결과 O.2가 11초 동안 같은 루프를 반복해 늘어지고, O.3(3초)는 실사로 점프컷되며 브랜드 리빌치고 너무 짧다는 문제 확인. 두 샷 모두 재생성 완료 (Higgsfield seedance_2_0_mini, 720p, 6초, 무음):
   - O.2 신규 클립: https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260817_161601_ed9b3232-97a5-493d-9132-583c8cd2ec06.mp4
   - O.3 신규 클립: https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260817_155346_7ae254f3-feeb-4b0e-9fd7-05114d22b7b0.mp4
   - ver1.mp4의 해당 구간(약 6~20초)과 교체 필요, 편집 시 Thomas 카피 반영본으로 자막도 함께 교체
0-1. **(2026-08-18 신규)** Shot 4.2 "Proof It's Real" 추가 — 실제 DeepStamp 오디오 감지 화면(91% High Similarity) 스크린샷을 `image:video` 폴더에 `DeepStamp_real-screen_audio-detection.png`로 저장 필요 (원본은 채팅 첨부 이미지). 이 샷은 AI 생성이 아니므로 First-Frame/Seedance 프롬프트 없음 — 편집 시 실제 스크린샷에 push-in + vignette + blue grade만 적용.
1. 신규 샷 3개(Shot 2.1, Shot 2.3, Shot 3.2)는 아직 First-Frame 이미지 생성 전 — 나디아 레퍼런스로 생성 필요
2. 기존 샷들의 First-Frame 프롬프트로 레퍼런스 이미지 생성 → Seedance 2.0 프롬프트로 영상 생성 (seedance 스킬 활용 가능)
3. AE 합성 단계에서 Hero Text / Lower Subtitle / Report UI 라벨 삽입
4. 완성 영상 Thomas 리뷰 → CES 신청서 제출 (8/18 목표, 마감 8/19)

---

## 6. 음악 프롬프트 (Google Flow Music) — 원곡 + AI 리믹스 4종

캐릭터·원곡 톤은 그대로 유지. 대신 나디아의 원곡을 Chapter 2 파생 체인(원곡 → AI Cover → Remix → Short-form edit → Generated Variation, Shot 2.1 기준)에 맞춰 같은 곡의 리믹스 버전 4개로 확장한다. 실제 영상 속에서 "하나의 원곡이 AI로 여러 형태로 변형된다"는 스토리를 진짜 오디오로 보여주는 방식.

**작업 순서:** ① 아래 원곡 프롬프트로 먼저 생성 → ② 생성된 원곡을 Google Flow Music의 "AI Cover" 기능(멜로디·구조 유지, 스타일만 변형)에 넣고 ②~⑤ 스타일 프롬프트로 변형 버전 생성.

### ① 원곡 — Nadia's Original (Opening ~ Chapter 1 배경음악)
**Prompt (EN):** `A warm, intimate indie singer-songwriter ballad. Fingerpicked acoustic guitar, soft warm Rhodes/piano touches, gentle brushed percussion, subtle string swell in the last third. Hopeful, tender, quietly confident mood, like a demo recorded in a cozy home studio late at night. Simple memorable melody in a major key, moderate tempo around 78-84 BPM. Minimal production, warm analog tape texture, instrumental (no lead vocals), or a soft breathy female vocal humming the melody if a vocal texture is needed. Total length about 128 seconds, loopable.`
**Prompt (KR 번역):** 따뜻하고 내밀한 인디 싱어송라이터 발라드. 핑거피킹 어쿠스틱 기타, 부드러운 로즈/피아노 터치, 은은한 브러시 퍼커션, 마지막 1/3에 잔잔한 현악 스웰. 희망적이고 다정하며 조용히 자신감 있는 분위기, 늦은 밤 홈스튜디오에서 녹음한 데모 같은 느낌. 장조의 단순하고 기억에 남는 멜로디, 템포 78-84 BPM. 미니멀한 프로덕션, 따뜻한 아날로그 테이프 질감, 연주곡(리드 보컬 없음), 필요하면 멜로디를 허밍하는 부드럽고 숨소리 섞인 여성 보컬만. 총 길이 약 128초, 루프 가능.

### ② AI Cover 버전 (Shot O.2 / Shot 2.1 파생 체인 1번째 노드)
**Style prompt (원곡 멜로디·구조 유지, 스타일만 변형):** `Reimagine as a soulful lo-fi R&B cover: warm Rhodes electric piano, laid-back boom-bap drums, mellow sub bass, tape saturation, dreamy filtered vocal chops. Same melody and structure as the original, slower relaxed groove around 72 BPM.`
**KR 번역:** 원곡 멜로디·구조는 그대로, 소울풀한 로파이 R&B 커버로 재해석. 따뜻한 로즈 일렉트릭 피아노, 느긋한 붐뱁 드럼, 멜로우한 서브 베이스, 테이프 새추레이션, 몽환적인 필터링 보컬 촙. 템포는 원곡보다 느린 72 BPM 전후.

### ③ Remix 버전 (Shot O.2 / Shot 2.1 파생 체인 2번째 노드)
**Style prompt:** `Transform into an upbeat modern house / electronic fashion remix at 124 BPM. Same core melody as the original, now driven by filtered house piano chords, punchy four-on-the-floor kick, crisp hi-hats, deep rolling sub bass, airy synth pads. Confident, stylish, uplifting energy, runway or product-reveal ready. Reference style: AShamaluevMusic "Modern Fashion" / "Runway".`
**KR 번역:** 원곡의 핵심 멜로디는 유지한 채, 124 BPM의 경쾌한 모던 하우스/일렉트로닉 패션 리믹스로 변형. 필터링된 하우스 피아노 코드, 경쾌한 포 온 더 플로어 킥, 선명한 하이햇, 깊은 서브 베이스, 공기감 있는 신스 패드. 자신감 있고 세련되고 밝은 에너지, 런웨이·제품 공개 장면에 어울림. 레퍼런스 스타일: AShamaluevMusic "Modern Fashion" / "Runway".

### ④ Short-form Edit (Shot 2.1 파생 체인 3번째 노드)
**Style prompt:** `Compress into a punchy 15-second short-form hook edit of the same melody, built for TikTok/Reels: hyped-up tempo around 100 BPM, bright plucky synth lead carrying the hook, tight punchy drums, quick energetic build with a satisfying drop into the main hook line.`
**KR 번역:** 같은 멜로디를 15초 분량의 훅 중심 숏폼 에딧으로 압축. 틱톡·릴스용, 업된 템포(약 100 BPM), 밝고 톡톡 튀는 신스 리드가 훅을 담당, 타이트하고 펀치감 있는 드럼, 빠른 빌드업 후 메인 훅으로 떨어지는 구성.

### ⑤ Generated Variation (Shot 2.1 파생 체인 4번째 노드)
**Style prompt:** `Reinterpret as a fully AI-generated cinematic orchestral variation: same melodic motif carried by solo cello and warm string ensemble, soft piano underneath, sparse ambient textures, slow tempo around 66 BPM, more melancholic and reflective than the original, like a trailer-score reinterpretation.`
**KR 번역:** 같은 멜로디 모티프를 첼로 솔로와 따뜻한 현악 앙상블이 이끄는, 완전히 새로운 AI 생성 시네마틱 오케스트라 버전으로 재해석. 아래에 부드러운 피아노, 성긴 앰비언트 텍스처, 느린 템포(약 66 BPM), 원곡보다 더 멜랑콜리하고 사색적인, 트레일러 스코어 같은 재해석.

### 버전별 사용 위치

| 버전 | 사용 구간 |
|---|---|
| ① 원곡 | Opening ~ Chapter 1 배경음악 (나디아가 만들고 등록하는 그 곡) |
| ② AI Cover | Shot O.2 파생 카드 / Chapter 2 파생 체인 |
| ③ Remix | Shot O.2 파생 카드 / Chapter 2 파생 체인 |
| ④ Short-form Edit | Chapter 2 파생 체인 |
| ⑤ Generated Variation | Chapter 2 파생 체인 |
