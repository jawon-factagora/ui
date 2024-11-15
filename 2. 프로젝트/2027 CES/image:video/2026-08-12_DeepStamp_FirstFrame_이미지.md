# DeepStamp 영상 First-Frame 이미지 13종

작성일: 2026-08-12
생성 방식: Higgsfield (nano_banana_pro), 2K, 16:9. 나디아/테오 등장 샷은 `DeepStamp asset` 폴더의 캐릭터·배경 레퍼런스 4장을 이미지 레퍼런스로 사용.
참고: `2026-08-11_DeepStamp_영상브리프.md`의 샷 순서와 동일. 영상은 아직 제작 안 함 (요청대로).

> ⚠️ 아래 URL은 Higgsfield CDN 링크야. 이 환경에서 자동 다운로드가 막혀 있어서, 직접 열어서 저장해줘야 해 (우클릭 → 다른 이름으로 저장). 원본 해상도는 2752×1536.

## 캐릭터 등장 샷 (레퍼런스 반영)

| 샷 | 제목 | 링크 |
|---|------|------|
| O.1 | The Original (나디아 클로즈업) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141205_da7383d5-6951-47da-9aee-63a916cf3373.png |
| 1.1 | Registering the Work (나디아, 웨이브폼+DNA구조) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_9870b800-805e-44fe-b089-44f3a8e684eb.png |
| 5.1 | Discovery (테오, 스플릿 컴포지션) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_fe36575e-c92b-4e14-b4f1-53a4b099713c.png |

나디아/테오 얼굴·헤어·의상·공간 모두 레퍼런스와 일관되게 나왔어. 검수 완료.

**주의 — 5.1만 재작업 권장**: 오른쪽 보조 화면(상업 캠페인 장면)에 읽을 수 있어 보이는 가짜 텍스트(빌보드/자막)가 생겼어. 브리프 원칙상 "No Fake Text/UI in AI Video"라 이 상태로 쓰면 안 돼. AE에서 크롭/마스킹하거나, 다음 라운드에서 "no readable text, no signage, no captions" 문구를 더 강하게 넣어 재생성하는 걸 추천해.

## 추상/UI 샷 (레퍼런스 없음)

| 샷 | 제목 | 링크 |
|---|------|------|
| O.2 | Infinite Variations | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_bc6c128c-2064-4047-8e76-9502ebb58cec.png |
| O.3 | Convergence & Reveal | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_ccd386b3-7e05-445c-8b0d-9dbfad803e3c.png |
| 2.1 | The Derivation Chain | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_d3ec35d7-29dc-44ad-a9e8-74652f81cd28.png |
| 2.2 | Scan & Classify | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_0a8345ef-0672-40e9-a5ea-ff55e950b467.png |
| 3.1 | The Provenance Graph Forms | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_26c9725b-081d-45a8-a4d9-17d618032189.png |
| 3.2 | Follow One Thread | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_a161fe6b-92e3-4b7b-9eee-f8ddfe3ccdb1.png |
| 4.1 | The Report (글래스모피즘 패널) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_1bea69e8-72bd-4275-a092-948ea0fbe5fd.png |
| 4.2 | Report in Motion (글래스모피즘 패널) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_58ff2ffb-d6bd-4bbc-83de-2b97c4317bd9.png |
| 5.2 | From Dispute to License | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141204_5e216d67-4198-4445-b3ed-1cd4b9c6e852.png |
| 5.3 | One Network, Every Medium (Closing) | https://d8j0ntlcm91z4.cloudfront.net/user_3FE1GF9XLHXSaVxox7v8k9j5sHN/hf_20260812_141252_5fd1b048-3d95-4492-b098-bce9ffe1de92.png |

## 다음 단계

1. (선택) Shot 5.1 텍스트 노이즈 재작업
2. First-Frame 확정되면 각 샷 Seedance 2.0 프롬프트로 영상 생성 (아직 미착수)
3. AE 합성 단계에서 Hero Text / Lower Subtitle / Report UI 라벨 삽입
