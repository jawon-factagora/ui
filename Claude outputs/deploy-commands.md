# 배포 명령어 (네 터미널에서 순서대로 실행)

```
cd "/Users/jamac/Desktop/factagora/5. 개발/factagora-studio"
```

## 1. UI 작업 보존 (PR 없이 push만 — 나중에 이어서 작업)

```
git push -u origin ui/color-hierarchy
```

## 2. 배포 브랜치 push

```
git push -u origin fix/script-generation-and-language-fixes
```

## 3. PR 생성

`gh` CLI 있으면:

```
gh pr create --base main --head fix/script-generation-and-language-fixes \
  --title "fix: 스크립트 생성 버그 5건 + 프롬프트 규칙 개선" \
  --body "$(cat <<'EOF'
## 요약
- FactBlock 카드 텍스트 중복 표시 수정
- 스크립트 기본 언어/보이스 EN 통일
- 생성 실패 시 스크립트 단계 상태 표시 버그 수정
- package 메타데이터(제목/설명/태그/헤드라인) language 규칙 적용
- 스크립트 프롬프트 AI 티/CTA/브랜드 언급 규칙 추가 (+ 시스템 프롬프트 전면 개편)
- 패키지 편집기 CTA 수동 설정 UI 제거
- 영어 기본 생성 영상 내레이션 언어 토글·TTS·자막 아키텍처 수정

## 상세
- **FactBlock 중복 표시**: title/description이 같은 텍스트로 중복 저장된 항목, 픽커 카드에서 두 번 안 보이게
- **기본 언어/보이스 EN 통일**: 생성 기본값 language=en/voice=en_male_calm, placeholder·검증 로직도 동일하게 정리
- **실패 영상 상태 표시**: 스크립트 생성 실패 시 1단계가 "완료"로 잘못 표시되던 것 → 실패(✕) 표시 + 실제 에러 메시지 노출
- **package 메타데이터 언어 규칙**: narration은 언어 설정을 따르는데 titles/description/tags/thumbnail이 계속 한국어로 나오던 버그 수정
- **스크립트 프롬프트 규칙**: AI 티 나는 표현/템플릿 고정 워딩/outro 브랜드·구독 멘트 방지, 시스템 프롬프트 전면 개편(HOOK 6유형/NARRATIVE STRATEGY/ENDING STRATEGY 등), scenes[] hook 시작·outro 종료 규칙 명시(별도 CTA 씬 방지)
- **CTA 수동 설정 UI 제거**: package.cta는 모델이 채우므로 패키지 편집기 상단 수동 입력 UI 제거(값 자체엔 영향 없음)
- **언어 토글·TTS·자막 아키텍처 수정**: EN 기본 생성 영상에서 내레이션이 안 보이던 근본 원인(옛 "한국어 원문 고정" 가정) 수정 — scene.narration이 항상 현재 언어 텍스트라는 불변식으로 재정리, 번역 양방향화, TTS·ZIP 자막 파일명 로직 통일

## 테스트
- 모노레포 전체 typecheck 통과 (12개 패키지)
- 실제 영어 생성 영상(vid_20260910_955c850e_2)으로 언어 토글 라이브 테스트 — 번역 API 200, 캐시 스왑 즉시 복원 확인, 콘솔 에러 없음
- 실패 영상(vid_20260907_8821033b)으로 상태 표시 브라우저 확인

## 참고
- UI 색상 위계·FactBlock 체크포인트 작업은 미완성이라 별도 브랜치(`ui/color-hierarchy`)로 분리, 이번 PR에서 제외
- 과거 한국어 생성 영상에 저장된 번역 캐시는 필드명이 바뀌어 다음 언어 전환 시 1회 재번역됨(데이터 유실 아님)

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_012rJyV59BvGNfN2m1Y363Kf
EOF
)"
```

`gh` 없으면 웹에서:

```
https://github.com/factagora/factagora-studio/compare/main...fix/script-generation-and-language-fixes
```

위 본문을 복사해서 붙여넣으면 됨.
