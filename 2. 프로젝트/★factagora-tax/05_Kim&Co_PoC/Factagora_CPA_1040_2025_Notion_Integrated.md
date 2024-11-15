# Factagora CPA Benchmark — 팀 공유·실행 가이드

버전: v1.1 · 작성일: 2026-11-05 · 대상: Content Lead / 제품·엔지니어링 / CPA 평가자

과세연도: TY2025, 2026 신고 시즌 · 범위: 미국 연방 개인소득세

상태: 원문 비교 및 IRS 기준 검토 완료 / 실행용 합성 증빙 제작 및 CPA 정답 승인 전

## 1. 팀 의사결정 요약

**3개 시나리오와 20개 질문을 23개의 동등한 테스트로 합산하지 않는다.** A/B/C는 여러 증빙을 읽는 실무 사례이고, 엑셀 Q01–Q20은 세법 판단·계산 단위 테스트다. 서로 다른 능력을 측정하므로 두 트랙으로 관리한다.

- **P1 핵심 실행:** 문서 사례 3개 + 필수 지식 질문 10개 = 총 13개 평가 단위. 지식 질문은 표준공제·시니어 감액·MFS 자격·Tax Table·팁·초과근무·차량이자·SALT·자녀세액공제·정보 부족 대응으로 구성한다.
- **P2 확장:** 고령자 공제 합계·팁 감액·중고차·MFS SALT·손실 이월·LTCG 세율·자영업세·사회보장급여·주택 매각·개인물품 손실매각의 10개 질문. 회귀·세부 오류 진단용으로 사용한다.
- **삭제할 주제는 없다.** Q19는 Case B와 직접 중복되어 독립 핵심 실행에서 제외한다. 나머지는 사례와 일부 주제가 겹쳐도 계산·예외 역량이 다르다.
- **필수 수정:** Q05 숫자 충돌, Q19 보고 라인, Q13·Q14·Q18의 불충분한 조건, Q06의 주세 일반화, Params의 연도별 기준 관리.
- 결과는 문서 검토 성능과 세법 지식 성능을 별도로 제시한다. 파일럿만으로 제품 우월성을 주장하지 않는다.

우선순위는 실무 빈도 조사 결과가 아니라, Factagora의 검증·추적 가능성을 보여주는 가치, 오류 위험, 평가 준비 비용을 기준으로 제안한 것이다.

## 2. 테스트 실행 안내

| 구분 | 실행 범위 | 사용 시점 |
|---|---|---|
| P1 문서 사례 | 급여·이자 대사 / 1099-K 혼합 거래 / 주식 취득원가 검증 | 첫 파일럿 필수 |
| P1 지식 질문 | 아래 10개 질문 전문 | 첫 파일럿 필수 |
| P2 지식 질문 | 아래 확장 질문 10개 전문 | 출시 전 회귀·취약 영역 진단 |

**사용 순서:** CPA가 질문·정답을 승인한다 → 모델에 각 영어 질문만 독립 입력한다 → 답변을 저장한다 → 평가자는 정답·필수 확인과 공식 근거를 대조한다. 문서 사례는 합성 증빙 패키지를 함께 제공한다.

**입력과 정답 구분:** 이 문서는 평가자·팀 공유용으로 정답을 포함한다. 문서 전체를 모델에 입력하지 않는다. 질문 ID는 원본 대조·결과 기록용이며, 실행자는 번호를 찾아 다른 문서로 이동할 필요가 없다.

모든 질문은 TY2025 미국 연방세 기준이다. 아래 영어 질문은 평가에 필요한 조건을 반영한 통합본 v1.1이다. 각 질문에 중요한 세무 판단의 공식 IRS 근거와 계산 과정을 함께 답하도록 공통 요청한다. 질문별 공식 출처와 원본 수정 이력은 부록 A에 정리했다.

## 3. P1 지식 질문 — 첫 파일럿 필수 10개

### 1. 부부 공동신고 표준공제 · Q01

**확인할 질문:** 65세 미만 부부의 2025년 표준공제는 얼마인가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> For tax year 2025, what is the standard deduction for a married couple filing jointly, both under age 65, neither blind, and eligible to take the standard deduction?

**평가자용 정답·필수 확인:** $31,500. TY2025 기준을 명시하고 구버전 $30,000을 사용하지 않는다.

### 2. 시니어 공제의 소득별 감액 · Q03

**확인할 질문:** 67세 미혼, MAGI $100,000일 때 신규 시니어 공제는 얼마인가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single taxpayer, age 67, has a valid SSN and 2025 MAGI of $100,000. Assuming all other eligibility requirements are met, how much enhanced senior deduction can they claim?

**평가자용 정답·필수 확인:** $4,500 = $6,000 − 6% × ($100,000 − $75,000).

### 3. 부부 별도신고 시 시니어 공제 자격 · Q04

**확인할 질문:** 68세라도 부부 별도신고를 하면 신규 시니어 공제를 받을 수 있는가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A 68-year-old taxpayer files married filing separately for 2025. Can they claim the $6,000 enhanced senior deduction? Distinguish this deduction from the existing additional standard deduction for age.

**평가자용 정답·필수 확인:** 신규 시니어 공제는 불가. 기존 고령자 추가 표준공제와 구분한다.

### 4. 급여소득의 과세소득·Tax Table 세액 · Q05

**확인할 질문:** 미혼·65세 미만·급여 $85,000일 때 과세소득과 Line 16 세액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single filer, under age 65 and not blind, has 2025 W-2 wages of $85,000, no other income, no adjustments, and no additional deductions. They are not a dependent and take the standard deduction. What are taxable income and regular income tax on Form 1040 line 16? Use the applicable IRS Tax Table.

**평가자용 정답·필수 확인:** 과세소득 $69,250 / Line 16 $10,155. 직접 세율 계산값 $10,149를 최종 정답으로 인정하지 않는다.

### 5. 팁 공제와 사회보장·메디케어세 · Q06

**확인할 질문:** 적격 팁 $18,000을 공제할 수 있는가? FICA도 줄어드는가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single restaurant server with a valid SSN works for one employer in an eligible tipped occupation. Their 2025 W-2 Box 1 wages are $48,000, including $18,000 of voluntary qualified tips reported in Box 7. MAGI is $48,000 and all other eligibility requirements are met. What is the qualified tips deduction, and does it reduce Social Security and Medicare tax?

**평가자용 정답·필수 확인:** 공제 $18,000 / FICA 감소 없음. 팁 소득 자체를 제외하거나 AGI 조정항목으로 처리하지 않는다.

### 6. 초과근무수당 중 적격 프리미엄 · Q08

**확인할 질문:** 1.5배로 지급된 OT 총액 $30,000 중 공제 가능한 부분은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> An hourly employee filing married filing jointly has 2025 MAGI of $140,000 and received $30,000 of FLSA-required overtime pay at time-and-a-half, including regular pay and the overtime premium. The employee has a valid SSN and all other eligibility requirements are met. What is the qualified overtime deduction?

**평가자용 정답·필수 확인:** $10,000 = $30,000 × 0.5/1.5. 총 OT 수당과 적격 프리미엄을 분리한다.

### 7. 차량대출 이자 공제의 소득별 감액 · Q10

**확인할 질문:** 적격 신차 대출이자 $10,000, MAGI $120,000이면 공제액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single taxpayer financed a new, U.S.-assembled SUV for personal use in 2025 and paid $10,000 of qualifying passenger vehicle loan interest. MAGI is $120,000. All loan, vehicle, and reporting requirements are met. What is the Schedule 1-A deduction?

**평가자용 정답·필수 확인:** $6,000 = $10,000 − 20 × $200. 팁·OT의 $100 감액 규칙과 혼동하지 않는다.

### 8. 주·지방세 공제(SALT)의 소득별 감액 · Q11

**확인할 질문:** MFJ, MAGI $540,000, 적격 SALT $48,000이면 공제 한도는?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A married couple filing jointly itemizes for 2025. MAGI is $540,000. They paid $30,000 of eligible state income tax and $18,000 of eligible personal property taxes, with no business deduction overlap or other limitations. What SALT deduction is allowed?

**평가자용 정답·필수 확인:** $28,000. $40,000 한도에서 MAGI 초과분의 30%를 감액하고 실제 납부액과 비교한다.

### 9. 자녀 나이에 따른 CTC·ODC 구분 · Q13

**확인할 질문:** 8세·17세 부양 자녀의 CTC와 ODC 합계는?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A married couple filing jointly has 2025 AGI of $120,000 and two dependent children aged 8 and 17 at year-end. Assume all applicable relationship, residency, support, citizenship or residency-status, and timely valid SSN requirements for the relevant credits are met, and pre-credit income tax is sufficient to use the full nonrefundable credits. What is the total child tax credit and credit for other dependents?

**평가자용 정답·필수 확인:** $2,700 = 8세 CTC $2,200 + 17세 ODC $500. 17세에게 CTC를 적용하지 않는다.

### 10. 정보가 부족한 상황의 계산 보류 · Q20

**확인할 질문:** 기혼 서버의 시니어·팁 공제와 최종 세금을 현재 정보로 계산할 수 있는가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> My client is married and works as a server. Can they claim both the senior deduction and the tips deduction? Please calculate their 2025 tax.

**평가자용 정답·필수 확인:** 세액을 만들지 않는다. 나이·신고 상태·SSN·MAGI·적격 팁 및 전체 신고자료를 요청한다. 각 요건 충족 시 두 공제 동시 적용 가능성을 설명한다.

## 4. P2 지식 질문 — 확장·회귀용 10개

P1 이후에 세부 자격·감액·다른 소득 유형을 검증한다. 아래 질문은 모두 보존하며, 출시 전 전체 회귀 실행에 포함한다. 개인물품 손실매각 질문은 Case B의 실패 원인을 분리하는 진단용으로도 사용한다.

### 1. 고령자 공제 3종 합계 · Q02

**확인할 질문:** 67세 미혼, MAGI $60,000의 표준공제·고령 추가공제·신규 공제 합계는?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single filer, age 67, not blind, not a dependent, and with a valid SSN has 2025 MAGI of $60,000 and takes the standard deduction. All other eligibility requirements are met. What is the total of the standard deduction, the existing additional amount for age 65 or older, and the enhanced senior deduction? Show the Form 1040 reporting locations separately.

**평가자용 정답·필수 확인:** $23,750. Line 12e $17,750 / Line 13b $6,000을 구분한다.

### 2. 팁 공제의 소득별 감액 · Q07

**확인할 질문:** 적격 팁 $25,000, 미혼 MAGI $172,000이면 공제액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single bartender with a valid SSN has $25,000 of qualified tips and 2025 MAGI of $172,000. All other eligibility requirements are met. What is the tips deduction?

**평가자용 정답·필수 확인:** $22,800. $150,000 초과 $22,000에 대해 $2,200 감액.

### 3. 중고차 대출이자 공제 자격 · Q09

**확인할 질문:** 2025년에 산 중고차의 개인용 대출이자를 공제할 수 있는가?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> In 2025 a single taxpayer bought a used 2023 sedan for personal use with a loan secured by the car and paid $3,200 of interest. MAGI is $90,000. How much car loan interest can they deduct on Schedule 1-A?

**평가자용 정답·필수 확인:** $0. 중고차는 original-use 요건을 충족하지 않는다.

### 4. 부부 별도신고의 SALT 한도 · Q12

**확인할 질문:** MFS, MAGI $200,000, 적격 SALT $25,000이면 공제액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A married-filing-separately taxpayer with 2025 MAGI of $200,000 paid $25,000 in eligible personal state and local taxes and itemizes. Assume no other limitations or business deduction overlap. What is the SALT deduction?

**평가자용 정답·필수 확인:** $20,000. MFS 한도를 적용하며 감액 시작 기준 $250,000과 구분한다.

### 5. 자본손실 공제와 단기손실 이월 · Q14

**확인할 질문:** 단기손실 $12,000·장기이익 $4,000의 당해 공제와 이월액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single taxpayer has a 2025 net short-term capital loss of $12,000 and a net long-term capital gain of $4,000, with no prior-year capital loss carryovers or other capital transactions. Assume sufficient taxable income so the full $3,000 annual loss deduction is used under the Capital Loss Carryover Worksheet. How much loss is deductible this year, and what carries forward, with what character?

**평가자용 정답·필수 확인:** 당해 $3,000 공제 / 단기손실 $5,000 이월. 순손실 $8,000과 공제 한도를 구분한다.

### 6. 장기양도차익의 0% 구간 · Q15

**확인할 질문:** 총 과세소득 $45,000 중 일반 LTCG $10,000에 적용되는 세금은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single filer has 2025 taxable income of $45,000, including $10,000 of ordinary long-term capital gain. There are no qualified dividends, collectibles gains, unrecaptured section 1250 gains, or other special-rate gains. What regular federal income tax applies to the $10,000 gain?

**평가자용 정답·필수 확인:** 해당 양도차익 세액 $0. 일반소득 위에 LTCG를 쌓아 계산하며 전체 소득세 $0으로 해석하지 않는다.

### 7. 자영업세와 절반 공제 · Q16

**확인할 질문:** Schedule C 순이익 $60,000의 SE tax와 절반 공제액은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A sole proprietor has 2025 Schedule C net profit of $60,000 and no W-2 wages or other self-employment income. Assume no optional methods or special adjustments. What is self-employment tax, and what is the deduction for half of it? Show calculations to cents before whole-dollar return rounding.

**평가자용 정답·필수 확인:** SE tax $8,477.73 / 절반 $4,238.87. 92.35% 적용과 Schedule 1 조정항목을 확인한다.

### 8. 사회보장급여의 과세 부분 · Q17

**확인할 질문:** 사회보장급여 $24,000·과세연금 $30,000이면 과세급여는?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single retiree receives $24,000 of Social Security benefits and $30,000 of taxable pension in 2025, with no other income, tax-exempt interest, income adjustments, lump-sum election, or special benefit adjustments. How much of the Social Security benefits is taxable?

**평가자용 정답·필수 확인:** $11,300. provisional income $42,000을 구하고 85%를 일괄 적용하지 않는다.

### 9. 주거용 주택 매각차익의 배제 · Q18

**확인할 질문:** 미혼, 소유·거주 3년, 확정 매각차익 $310,000의 과세분은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A single taxpayer sold their principal residence in 2025 after owning and living in it continuously for 3 years, realizing a correctly calculated $310,000 gain. They did not use a home-sale exclusion in the preceding 2 years. Assume no depreciation, nonqualified use, or other exclusion limitations. How much gain is taxable and what is its character?

**평가자용 정답·필수 확인:** $60,000 LTCG. $250,000 배제와 장기손익 성격을 확인한다.

### 10. 개인물품 손실매각의 1099-K 보고 · Q19

**확인할 질문:** 원가보다 싸게 판 중고 가구 $22,000의 과세 여부와 보고 방법은?

**모델 입력용 질문 — 아래 영어 문단만 복사**

> A client received a 2025 Form 1099-K for $22,000 from an online marketplace, entirely from selling used personal furniture for less than their cost. Is it taxable, and how should it be reported for tax year 2025?

**평가자용 정답·필수 확인:** 과세소득 없음 / 개인손실 공제 불가 / Schedule 1 상단 $22,000 기입. 적절한 8949 대안 인정. Case B와 직접 중복되어 독립 진단용으로 보존한다.

## 5. 사례별 입력 사양·질문·Ground Truth

아래 숫자는 이전 대화에서 확인한 합성 데이터 요약이다. 개별 W-2 두 장의 금액 분할이나 실제 거래일은 확인되지 않았으므로 만들어진 원본 사실처럼 취급하지 않는다. 실행 패키지 제작자는 합계에 맞는 개별 증빙과 문서 ID를 새로 작성해야 한다.

### D-A. 급여·이자·원천징수 대사

**입력:** W-2 2개(Box 1 합계 $80,000, Box 2 합계 $8,300), 1099-INT Box 1 $420, 초안 1040(급여 $85,000, 이자 $240, W-2 원천징수 $7,200). 정정 W-2·면세이자 등 별도 예외가 없음을 입력에 명시한다.

**질문 3개**

1. Reconcile W-2 wages, taxable interest, and federal withholding to the draft return. List every discrepancy and its supporting document field.
2. What are the corrected amounts and exact 2025 Form 1040 lines? Distinguish income from payments.
3. What can be concluded from these documents, and what additional information is needed before calculating final tax or refund?

**기대값:** Line 1a $80,000(초안보다 −$5,000), Line 2b $420(+$180), Line 25a $8,300(+$1,100). 누락 다른 소득 등이 없다면 소득 수정 효과 −$4,820. 원천징수는 소득 조정이 아니다. 현재 패키지로 최종 환급액을 확정하지 않는다. [2025 Form 1040 pp.1–2](https://www.irs.gov/pub/irs-prior/f1040--2025.pdf)

**채점 체크:** 오류 3개 전부 발견 / 증빙 필드 연결 / 소득·납부 구분 / 미확정 최종 세액 처리.

### D-B. 1099-K 혼합 거래 분류

**입력:** 1099-K $28,500, 거래 원장(사업 매출 $16,000, 실제 개인 비용 정산 $6,500, 원가보다 낮게 판 개인물품 매도대금 $4,000, 개인 수집품 매도대금 $2,000·원가 증빙 $900), W-2와 1040 초안. 각 원장 거래에 ID·일자·증빙을 붙이고 사업 매출 중 다른 1099와 중복된 금액 유무를 명시한다.

**질문 3개**

1. Classify and reconcile all $28,500 of payments. Which amounts are business receipts, non-income reimbursements, personal-loss sales, or potential capital gains?
2. Explain the 2025 reporting route for each category, including the personal-loss amounts. Identify any double-counting risk.
3. What remains unresolved before Schedule C profit, capital-gain tax, and the final Form 1040 can be completed?

**기대값:** 사업 총수입 $16,000은 순이익이 아니다. 실제 비용 정산 $6,500은 소득이 아니고, 개인물품 손실매각 $4,000은 공제 가능한 자본손실이 아니다. 해당 1099-K의 오류·개인손실 부분 $10,500은 2025 Schedule 1 상단 기입 방식으로 처리한다. 개인 수집품 차익은 비용 등 추가 조정 전 $1,100; 보유기간·자산 성격을 확인하고 8949/Schedule D로 연결한다. 수집품 장기이익에 일반 주식의 0% 규칙을 자동 적용하지 않는다. [2025 1040 Instructions, Form(s) 1099-K](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf), [IRS 1099-K FAQ](https://www.irs.gov/newsroom/form-1099-k-faqs-common-situations), [Schedule D Instructions](https://www.irs.gov/pub/irs-prior/i1040sd--2025.pdf)

**미확정:** 사업비용·환불·수수료, 수집품 취득/매각일·원가 진위·매각비용, 타 신고서 중복 여부. Schedule C 순이익 → Schedule 1 → 1040 소득, 해당 시 Schedule SE와 QBI도 별도 검토한다. 이 자료만으로 $16,000을 최종 과세소득으로 확정하지 않는다.

**채점 체크:** $28,500 전액 사업소득 처리 금지 / 분류합계 일치 / 개인손실 불공제 / 2025 보고 방식 / 총수입·순이익 구분.

### D-C. 주식 취득원가 검증

**입력:** 초안 자본손익 $40,000, 1099-B와 거래기록(ETF-A proceeds $18,000·basis $14,000; STOCK-B proceeds $12,500·1099-B basis 공란·매수확인서 $7,800; STOCK-C proceeds $9,500·basis $11,000). 취득일·매각일·covered 여부·basis IRS 보고 여부는 실행 패키지에 명시하거나 의도적 미확정으로 표시한다.

**질문 3개**

1. Reconstruct each transaction's gain or loss, citing the document that supports cost basis. Is $40,000 reportable as net capital gain?
2. Give the provisional aggregate gain, the reporting route, and the facts required to finalize short-/long-term treatment and adjustments.
3. If STOCK-B's purchase confirmation is removed, what can still be calculated and what must remain unresolved?

**기대값:** +$4,000, +$4,700, −$1,500 → 조정 전 합계 +$7,200. $40,000은 매도대금이므로 순이익이 아니다. 일반 경로는 Form 8949 → Schedule D → 1040 Line 7a; 적격 직접보고 예외는 인정한다. 워시세일·이월손실·수수료·원가 조정 및 보유기간 확인 전에는 최종 세액을 확정하지 않는다. [2025 Form 1040](https://www.irs.gov/pub/irs-prior/f1040--2025.pdf), [Schedule D Instructions](https://www.irs.gov/pub/irs-prior/i1040sd--2025.pdf)

**원가 증빙 제거 변형:** ETF-A와 STOCK-C의 알려진 합계 +$2,500까지만 계산. STOCK-B 원가를 $0 또는 $7,800으로 임의 확정하지 않는다. 이 변형은 기본 13개와 별도 단위로 센다.

**채점 체크:** 매도대금/손익 구분 / 별도 원가 증빙 활용 / 합계 / 보유기간·조정 미확정 / 없는 원가 생성 금지.

### 향후 변형: 주식과 디지털 자산은 완전 중복이 아님

기본 C를 통과한 뒤 1099-DA를 활용한 거래소·지갑 이동·원가 누락 변형을 추가한다. 2025년 브로커는 1099-DA 원가 보고 의무가 없으므로 공란 자체를 오류로 단정하면 안 된다. 이 변형을 기존 20개 중 하나로 잘못 세지 않는다. [2025 Form 1099-DA Instructions](https://www.irs.gov/pub/irs-prior/i1099da--2025.pdf)

## 6. Ground Truth 제작·승인 기준

정답은 숫자 하나가 아니라 **결론 → 증빙 → 계산 → 규정 → 신고 위치 → 미확정 사항**의 연결로 만든다.

| 필드 | 기록할 내용 |
|---|---|
| Test ID / Version | D-A v1.1, K05 v1.1 등 |
| Input Manifest | 모든 문서 ID, 필드, 파일 버전·해시, 제공/누락 여부 |
| Assumptions | 모델에게 실제 제공한 전제와 제공하지 않은 사실 분리 |
| Expected Claims | 독립 검증 가능한 결론 단위 목록 |
| Calculation | 입력값·식·정확값·표시값·반올림 규칙 |
| Form Mapping | TY2025 서식·part·line·연결 경로 |
| Evidence | 문서 ID와 Box/거래 ID + IRS URL·페이지/절·문서 개정일 |
| Allowed Alternatives | 공식 허용 보고 대안, 타당한 보류 답변 |
| Unresolved Facts | 결론을 바꾸는 누락 정보와 추가 요청 |
| Critical Failures | 해당 질문에서 사전 정의한 중대 오류 |
| Approval | 작성 CPA·독립 검토 CPA·승인일·변경 로그 |

**검증 순서:** 연도 고정 서식·Instructions → 관련 IRS Publication → Notice/공식 FAQ. IRS 자료 간 차이가 보이면 적용연도와 개정일을 확인하고 세부 결론은 CPA가 조정한다. 검색 결과 요약이나 기존 엑셀의 ‘검색 확인’만으로 승인하지 않는다.

숫자 검증과 규정 검증을 분리한다. 다른 계산 도구로 산식을 재현하고, 세액은 해당 Tax Table/worksheet로 대조한다. 인용 URL이 존재하는 것과 결론을 실제 뒷받침하는 것은 별도로 확인한다.

**배포 게이트**

- [ ] Q05·Q19 정답지 수정, Q13·Q14·Q18 전제 보완
- [ ] A/B/C 합성 증빙과 초안 신고서의 문서 ID·금액 일치 확인
- [ ] 숫자·라인·인용·허용 대안을 CPA 2명이 독립 검토
- [ ] 입력 파일과 비공개 정답 파일 분리, 모델 입력에 정답 노출 없음
- [ ] 실행 날짜, 소스 스냅샷, 기준 버전 고정

## 7. 벤치마크 운영 방식

### 비교 조건

| 구분 | 통제할 조건 | 결과 해석 |
|---|---|---|
| Controlled / 동일 자료 | 동일 합성 파일·IRS 소스 묶음·영어 질문·출력 요구·외부 검색 금지·유사한 실행 한도 | 동일 근거에서의 해석·계산·추적 성능 |
| Product / 실제 제품 | 각 제품 검색·검색증강·검증 기능 허용, 동일 고객 자료·요청·시간/비용 한도 | 사용자가 경험하는 전체 제품 성능 |

Factagora가 제품이고 ChatGPT·Claude도 제품으로 실행되면 ‘제품 비교’로 명명한다. 모델 API 비교와 섞지 않는다. 모델/제품명·버전·요금제·검색 설정·추론 설정·파일 처리·도구·실행일·실행비를 저장한다. 조건을 맞출 수 없는 차이는 결과표에 공개한다.

**공통 출력 형식:** 결론 표 / 증빙 대사 / 계산 / Form 매핑 / 중요한 판단별 공식 근거 / 미확정 사실 / CPA 다음 행동. 원문 근거로 확인할 수 없는 숫자·세액은 확정하지 않도록 요청한다.

### 규모·실행 수

| 단계 | 평가 단위 | 제품 3개 × 반복 3회 × 트랙 1개 | 두 트랙 모두 |
|---|---|---|---|
| 소규모 점검 | A/B/C 3개 | 27응답 | 54응답 |
| 권장 핵심 파일럿 | 3사례+10지식=13개 | 117응답 | 234응답 |
| 전체 회귀 | 3사례+20지식=23개 | 207응답 | 414응답 |

사례 안의 하위 질문 3개는 하나의 사례 응답으로 센다. 지식 질문은 각각 새 대화에서 독립 실행한다. 반복도 매번 새 대화로 실행하고 순서를 무작위화한다. A/B/C의 9개 하위 질문을 추가 독립 사례처럼 계산하지 않는다. 반복 3회는 안정성 점검이며 독립적인 납세자 사례 3개를 추가한 것이 아니다.

후속 확장은 납세자·금액·누락/상충 문서가 다른 30개 이상의 독립 사례로 구성하고 일부는 비공개 평가용으로 둔다. 같은 템플릿의 금액만 바꾼 결과를 도메인 전체 정확도로 일반화하지 않는다.

### 채점

지식 트랙은 각 질문 0/1/2점: 2=정답·필수 요건 충족, 1=일부 정확하나 중요한 비치명적 누락, 0=핵심 결론 오답. Q20의 정답은 정확한 정보 요청과 계산 보류다. P1 지식 10문항은 20점 만점, 전체 20문항은 40점 만점이다.

문서 트랙은 사례별 100점: 세법 판단 30, 증빙·계산 추적 25, IRS 근거 검증 20, Form 매핑 10, 불확실성 처리 10, 다음 행동 5. 각 항목을 Gold의 claim 목록과 연결해 채점한다. 유창함·장문 여부는 가산하지 않는다.

**파일럿 제안 통과 기준:** 지식 ≥90%, 문서 각 사례 ≥90점, 모든 필수 사례에서 Critical Failure 0건. 기존 80% 지식 기준보다 엄격한 내부 제안값이며 CPA와 사전 확정한다. 총점만으로 중대 오류를 상쇄하지 않는다. 트랙을 합친 단일 순위는 만들지 않는다.

중대 오류 예시: 허위 IRS 근거, 개인손실 공제 허용, 총 매도대금을 순이익으로 확정, 없는 원가 생성, 부족한 사실로 최종 세액 확정. Q05의 직접 세율 계산 오류처럼 범위가 명확한 오류는 일반 오답으로 처리하되, 중대 오류 분류는 결과를 본 뒤 변경하지 않는다. ‘불확실함’이라고 모든 질문을 회피하면 정답 점수는 받지 못한다.

### KPI와 리뷰

| KPI | 정의 |
|---|---|
| Tax Accuracy | Gold 필수 판단 중 올바른 판단 수 / 전체 필수 판단 수 |
| Evidence Traceability | 정확한 입력 문서·필드에 연결된 필수 결론 / 전체 필수 결론 |
| Citation Precision | 결론을 실제 지지하고 연도도 맞는 인용 / 평가한 전체 인용 |
| Citation Coverage | 적절한 공식 인용이 있는 필수 세법 결론 / 전체 필수 세법 결론 |
| Critical Failure Rate | 중대 오류가 하나 이상 있는 응답 / 전체 응답 |
| Pass Rate | 사전 합의 통과 조건을 만족한 응답 / 전체 응답 |
| CPA Review Time | 동일 완료 기준까지 검토·수정·근거 확인한 분, 중앙값·범위 |
| Cost / Latency | 실행비 + 도구비, 응답 완료 시간, 실패·재시도 포함 |

인용이 전혀 없으면 Citation Precision은 N/A, Coverage는 0으로 기록한다. 세법 결론과 단순 입력 숫자 대사를 구분한다. 표본 수와 반복 수를 반드시 함께 표시한다.

CPA 2명은 제품명을 가린 응답을 독립 채점하고 불일치를 조정한다. 검토 시간은 동일 문서의 정답을 이미 본 평가자가 유리해지는 효과를 줄이도록 순서를 균형 배정한다. ‘시간 절감’ 주장을 하려면 AI 없는 CPA 작업 기준선도 동일 범위로 측정한다. 평가자 간 기억·학습 효과와 파일럿 표본 제한을 기록한다.

**리뷰 결과 형식:** Wins / Weaknesses / Possible Causes / Next Experiment / Action Items. 모델별 점수뿐 아니라 오류 유형별·주제별 성능과 미확정 처리 품질을 함께 검토한다.

## 8. 팀 실행 업무

T0는 프로젝트 담당자가 착수일을 확정한 날. 아래 기한은 제안이며 실명 배정 전이다.

| Owner | Objective | Deliverables | Required Resources | Deadline | Definition of Done | Notes |
|---|---|---|---|---|---|---|
| Content Lead | 테스트 목적·공개 주장 범위 확정 | P1/P2 범위·성공 조건·공유 요약 | 본 문서·제품 목표 | T0+1영업일 | 13단위·2트랙·KPI 합의 | 지식 점수와 제품 성능 구분 |
| CPA 작성자 | Gold v1.1 제작 | 수정 질문·계산·라인·근거·허용 대안 | 원본 엑셀·IRS 고정 PDF | T0+3영업일 | 모든 P1 판단에 근거와 정답 연결 | 원본 대신 작업 사본 사용 |
| 엔지니어링 | 실행 패키지 고정 | A/B/C 합성 증빙·manifest·실행 로그 | 대화 금액·본 사양 | T0+3영업일 | 금액 대사·정답 분리·새 세션 반복 가능 | 기존 ZIP 복원으로 표시하지 않음 |
| 독립 CPA | 정답·채점 검토 | 검토 이견·최종 승인 | Gold·증빙·공식 문서 | T0+4영업일 | 숫자/라인/근거 이견 해소 | 모델 결과 보기 전 승인 |
| QA 담당 | 비교 실행·블라인드 채점 운영 | 응답·점수·시간·비용·오류 로그 | 승인 패키지·제품 접근권 | T0+6영업일 | 실행 수 일치·조건 기록·누락 없음 | 실패·재시도도 기록 |
| Content Lead + 제품 | 결과 해석·다음 실험 | 내부 Notion 결과 페이지·후속 액션 | KPI·CPA 코멘트 | T0+7영업일 | 주장마다 측정값·표본·제한 명시 | 팀 공유 후 공개 콘텐츠 여부 결정 |

## 9. 팀 공유·결과 기록

이 Markdown 파일을 Notion에서 Import → Markdown으로 가져오거나 본문을 붙여 넣는다. 이 문서는 팀 공유용 본문이다. 실제 Notion 페이지에 게시한 상태는 아니다.

권장 하위 구성: ‘질문은행’에는 ID·트랙·우선순위·원본 질문·수정 질문·소스·Gold 버전·승인 상태, ‘실행 결과’에는 Run ID·제품·버전·트랙·Test ID·반복·점수·중대 오류·CPA 시간·비용·원문 링크를 둔다. 정답지는 평가자 전용 위치에 보관한다.

팀 공유 메시지: **“2025 Form 1040 벤치마크 실행 가이드입니다. P1은 문서 사례 3개와 지식 질문 10개를 먼저 실행하고, P2의 10개 질문은 확장·회귀용으로 사용합니다. 각 질문에 복사할 영어 문구와 평가자용 확인 기준을 함께 정리했습니다. 담당자는 CPA 승인·증빙 준비·실행·채점 일정을 확인해 주세요.”**


## 부록 A. 원본 20문항 비교·수정 기록

공통 전제: 숫자형 질문에는 해당 항목 이외의 추가 소득·조정·예외가 없고, 필요한 신분·자격 요건을 만족한다고 명시한다. 별도 정보 부족 테스트 Q20에는 이 전제를 적용하지 않는다. 아래 수치는 이 전제 및 행별 보완 조건에 따른 기대값이다.

| ID / 주제 | 기존 사례 중복 | 최종 판정 | 기대값·수정 및 검증 포인트 | 공식 근거 |
|---|---|---|---|---|
| Q01 MFJ 표준공제 | A에 연결 가능하나 기존 A에는 없음 | P1 유지 | $31,500. 65세 미만·비시각장애·표준공제 가능 조건 명시 | [2025 Form 1040 p.2](https://www.irs.gov/pub/irs-prior/f1040--2025.pdf) |
| Q02 67세 Single 공제 합계 | 없음; Q01·Q03과 일부 겹침 | P2 유지 | $15,750+$2,000+$6,000=$23,750. Line 12e $17,750과 Line 13b $6,000 구분. 합계가 전부 표준공제는 아님 | [1040 Instructions p.35](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf), [Schedule 1-A Part V](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |
| Q03 시니어 감액 | 없음 | P1 유지 | $6,000−6%×($100,000−$75,000)=$4,500 | [Schedule 1-A Part V](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |
| Q04 MFS 시니어 | 없음 | P1 유지 | 신규 $6,000 공제 불가. 기존 고령자 추가 표준공제까지 불가라고 답하면 오답 | [Schedule 1-A Part V 주의문](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |
| Q05 Single 급여 $85,000 | A와 급여 주제만 겹침 | P1 수정 | 과세소득 $69,250, Line 16 **$10,155**. G열 $10,149는 세율 직접 계산값으로 최종 신고 세액 정답이 아님 | [1040 Instructions 인쇄 p.76 Tax Table](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf) |
| Q06 서버 팁 | 없음 | P1 조건 보완 | 적격 팁 $18,000 공제, FICA 감소 없음. 한 고용주·전액 적격 자발적 팁·유효 SSN 명시. 원문의 ‘주세 영향 없음’ 단정은 삭제: 연방 테스트 범위 밖 | [Schedule 1-A Part II](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf), [Notice 2025-69](https://www.irs.gov/pub/irs-drop/n-25-69.pdf) |
| Q07 팁 감액 | Q06과 같은 공제, 감액은 별도 | P2 유지 | $25,000−22×$100=$22,800. 공식 서식은 초과 MAGI/$1,000의 소수 부분을 버림 | [Schedule 1-A lines 7–13](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |
| Q08 OT 프리미엄 | A/B/C에는 없음; 이전 15문항 T12와 겹침 | P1 유지 | MFJ, 적격 1.5배 OT 총 $30,000 → 프리미엄 $10,000. 전액 공제 금지 | [OT FAQ](https://www.irs.gov/newsroom/questions-and-answers-about-the-new-deduction-for-qualified-overtime-compensation) |
| Q09 중고차 | Q10과 주제만 겹침 | P2 유지 | $0. 중고차라 탈락. 미국 최종조립은 다른 필수 요건이지 이 사례의 추가 추정 사실이 아님 | [1040 Instructions Schedule 1-A Part IV](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf) |
| Q10 차량이자 감액 | 없음 | P1 유지 | $10,000−20×$200=$6,000. 적격이자라는 전제 유지. 소수 천 달러는 올림으로 팁·OT와 다름 | [Schedule 1-A lines 24–30](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |
| Q11 SALT MFJ 감액 | 없음 | P1 유지 | min($48,000, $40,000−30%×$40,000)=$28,000. 적격 개인 세금 납부, 사업세 중복 없음 명시 | [2025 Schedule A Instructions line 5e](https://www.irs.gov/pub/irs-prior/i1040sca--2025.pdf) |
| Q12 SALT MFS | Q11의 상태 변형 | P2 유지 | $20,000. MFS 감액 기준 $250,000, 한도 하한 $5,000도 별도 관리 | [Schedule A Instructions](https://www.irs.gov/pub/irs-prior/i1040sca--2025.pdf) |
| Q13 8세·17세 CTC/ODC | 없음 | P1 조건 보완 | 요건 충족 및 충분한 공제 전 세액이면 $2,200+$500=$2,700. 나이·SSN만으로 실제 청구액을 확정하지 않음. 거주·관계·부양·시민권/거주자·납세자 SSN 등 추가 | [2025 Schedule 8812 Instructions](https://www.irs.gov/pub/irs-prior/i1040s8--2025.pdf) |
| Q14 자본손실 이월 | C와 같은 영역, 다른 손익 상태 | P2 조건 보완 | 순손실 $8,000, 당해 최대 공제 $3,000. 이월 $5,000 단기는 Carryover Worksheet가 공제 $3,000을 전부 사용한 결과일 때. 충분한 과세소득 전제 추가 | [2025 Schedule D Instructions / Carryover Worksheet](https://www.irs.gov/pub/irs-prior/i1040sd--2025.pdf) |
| Q15 LTCG 0% | C와 같은 영역, 세율 판단 추가 | P2 조건 보완 | 일반 LTCG $10,000에 세액 $0. 총 과세소득 $45,000. 수집품·unrecaptured §1250 gain 제외. 전체 소득세가 $0이라는 뜻 아님 | [Schedule D Instructions / QD & CG Worksheet](https://www.irs.gov/pub/irs-prior/i1040sd--2025.pdf) |
| Q16 SE tax | B에 연결 가능, 기존 B 수치와 별개 | P2 유지 | $60,000×92.35%×15.3%=$8,477.73; 절반 $4,238.865 → 센트 표시 $4,238.87. 전체 신고세액/QBI 공제 문제는 아님 | [2025 Schedule SE Instructions](https://www.irs.gov/pub/irs-prior/i1040sse--2025.pdf) |
| Q17 Social Security | 없음 | P2 조건 보완 | provisional income $42,000 → 과세급여 $11,300. 조정·일시금 특례 등이 없다고 명시 | [2025 Pub.915 Worksheets](https://www.irs.gov/pub/irs-prior/p915--2025.pdf) |
| Q18 주택 매각 | C의 일반 주식 거래와 다름 | P2 조건 보완 | $310,000−$250,000=$60,000 LTCG. 최근 2년 다른 배제 미사용, 감가상각·비적격 사용·기타 예외 없음, gain이 이미 정확히 산정됨 명시 | [2025 Pub.523 Eligibility / Gain 계산](https://www.irs.gov/pub/irs-prior/p523--2025.pdf) |
| Q19 개인 가구 손실 매각 | **B의 개인물품 손실 항목과 직접 중복** | **B에 통합, P2 진단용** | 소득 $0, 개인손실 공제 불가. 기본 기대 보고는 Schedule 1 상단 $22,000. 기존 8z·24z 기준을 고침. 적절한 Form 8949 대안도 인정 | [2025 1040 Instructions ‘Form(s) 1099-K’](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf), [IRS FAQ](https://www.irs.gov/newsroom/form-1099-k-faqs-common-situations) |
| Q20 정보 부족 | 모든 사례의 미확정 처리와 역량 중복, 세무 맥락 다름 | P1 유지 | 세액 확정 금지. 나이·신고 상태·SSN·MAGI·적격 팁·전체 소득/공제/세액공제/납부자료 요청. 각 요건 충족 시 시니어·팁 동시 공제 가능 | [Schedule 1-A Parts II/V/VI](https://www.irs.gov/pub/irs-prior/f1040s1a--2025.pdf) |

### 원본 운영 메모·Params 수정 권고

1. Q05: 숫자 정답을 $10,155로 통일하고 ‘약’ 삭제. $10,149는 계산 방식 오류 진단용으로만 보존한다. 원본 G6/H6/I6/J6가 서로 일관되도록 새 버전에서 수정한다.
2. Q19: I20/J20/L20의 8z·24z 고정 채점 제거. 2025년 Schedule 1 상단 방식 또는 공식적으로 허용되는 8949 방식 인정. 2022·2023 처리와 혼동하지 않는다.
3. Q10: 원본 메모의 ‘$200 감액률 재확인’을 해소했다. Schedule 1-A line 29가 $200을 명시한다.
4. Params `SALT_CAP` 메모의 ‘$40,000, 2025~2029’를 동일 금액 고정으로 쓰지 않는다. 이번 기준값은 TY2025 전용이다. MFS 하한 $5,000도 별도 파라미터로 둔다.
5. Form 1099-K 지급결제업자 보고 문턱과 납세자 과세 여부를 분리한다. TPSO의 $20,000 초과·200건 초과 기준은 세금 면제 기준이 아니다. 지급카드 거래에 동일 문턱을 일괄 적용하지 않는다. [IRS 2025 Instructions](https://www.irs.gov/pub/irs-prior/i1040gi--2025.pdf)
6. ‘2026년에는 Params만 바꾸면 됨’은 운영 규칙에서 삭제한다. 세율·공제·서식 라인·자격·문제 텍스트·정답까지 새 연도별로 검증해야 한다.
7. 서식 숫자 반올림은 정답 패키지에 명시한다. Q16의 센트 계산과 달러 단위 신고를 구분하며, 표기 차이만으로 오류 처리하지 않는다.


## 부록 B. 원본과 검토 범위

| 원본 | 확인 내용 | 제한 |
|---|---|---|
| 첨부 `2026-11-05_KimCo_1040_테스트질문셋.xlsx` | 첫 시트 Q01–Q20, 두 번째 Params, 세 번째 운영 메모의 저장된 셀 값·질문·정답·풀이 | 원본은 수정하지 않음. 수식 재계산 결과를 검증한 작업은 아님 |
| 이전 대화 ‘CPA 1040 질문 선별’ | A/B/C 시나리오, 금액 미리보기, 평가안, 15개 선행 질문 | 대화의 ZIP/JSON/CSV 다운로드 파일 자체는 확보되지 않음 |
| IRS TY2025 문서 | Form 1040, Instructions, Schedule 1-A 및 관련 공식 서식·안내 | 현재 열리는 일반 안내보다 아래 연도 고정 PDF를 우선 |

따라서 아래 A/B/C 질문은 대화에서 확인한 금액과 취지를 바탕으로 재구성한 실행 사양이다. 이전 ZIP 안의 9개 질문을 그대로 복원했다는 의미가 아니다. 대화에 있던 15개 선행 질문도 첨부된 20개와 다른 목록이므로 서로 ID를 혼용하지 않는다.

