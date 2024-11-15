-- T1 검증: scripts/topic-paywall.sql 적용 후 테스트 DB에서만 실행. 전부 ROLLBACK 되어 데이터가 남지 않는다.
-- 실행: ./run-sql.sh t1-verify.sql
\set ON_ERROR_STOP on
begin;

do $$
declare
  u uuid := gen_random_uuid();
  o1 uuid; o2 uuid; o3 uuid; o4 uuid;
  r text;
  n int;
  v text := 'kr-memory-semis@2026-10';
begin
  insert into users (id, name) values (u, 't1-verify');

  -- 0. 판매 버전 시드
  select count(*) into n from topic_versions where id = v and status = 'on_sale' and price_cents = 500 and price_credits = 500;
  assert n = 1, '판매 버전 시드 없음';
  begin
    insert into topic_versions (id, topic_slug, label, price_cents, price_credits) values ('kr-memory-semis@dup', 'kr-memory-semis', 'dup', 500, 500);
    assert false, '같은 토픽에 판매 중 버전이 두 개 들어감';
  exception when unique_violation then null;
  end;
  raise notice 'OK 0 판매 버전 시드 + 토픽당 판매 중 버전 1개';

  -- 1. 결제 대기 주문은 사람·버전당 하나
  insert into topic_orders (user_id, version_id, price_cents, currency, stripe_checkout_session_id)
    values (u, v, 500, 'usd', 'cs_t1_a') returning id into o1;
  begin
    insert into topic_orders (user_id, version_id, price_cents, currency) values (u, v, 500, 'usd');
    assert false, '결제 대기 주문이 두 개 들어감';
  exception when unique_violation then null;
  end;
  raise notice 'OK 1 결제 대기 주문 중복 차단';

  -- 2. 정상 이행
  r := fulfill_topic_order(o1, 'cs_t1_a', 'pi_t1_a', 500, 'usd');
  assert r = 'fulfilled', '정상 이행 결과: ' || r;
  select count(*) into n from topic_purchases where user_id = u and version_id = v and order_id = o1 and source = 'stripe' and amount_cents = 500;
  assert n = 1, '구매 권한 행 없음';
  select count(*) into n from topic_orders where id = o1 and payment_status = 'paid' and fulfillment_status = 'fulfilled' and stripe_payment_intent_id = 'pi_t1_a' and fulfilled_at is not null;
  assert n = 1, '주문 상태가 paid/fulfilled 아님';
  raise notice 'OK 2 정상 이행 → 권한 1행, 주문 paid/fulfilled';

  -- 3. 같은 주문 재전송(webhook 재시도) → 권한 추가 없음
  r := fulfill_topic_order(o1, 'cs_t1_a', 'pi_t1_a', 500, 'usd');
  assert r = 'duplicate', '재전송 결과: ' || r;
  select count(*) into n from topic_purchases where user_id = u;
  assert n = 1, '재전송으로 권한이 늘어남';
  raise notice 'OK 3 같은 주문 재전송 → duplicate, 권한 그대로 1행';

  -- 4. 이미 산 버전을 다른 주문으로 또 결제 → already_owned(수동 환불 대상), 권한 1행 유지
  insert into topic_orders (user_id, version_id, price_cents, currency, stripe_checkout_session_id)
    values (u, v, 500, 'usd', 'cs_t1_b') returning id into o2;
  r := fulfill_topic_order(o2, 'cs_t1_b', 'pi_t1_b', 500, 'usd');
  assert r = 'already_owned', '두 번째 결제 결과: ' || r;
  select count(*) into n from topic_purchases where user_id = u;
  assert n = 1, '두 번째 결제로 권한이 늘어남';
  select count(*) into n from topic_orders where id = o2 and payment_status = 'paid' and fulfillment_status = 'already_owned';
  assert n = 1, '두 번째 주문 상태가 paid/already_owned 아님';
  raise notice 'OK 4 이미 보유한 버전 재결제 → already_owned, 권한 1행';

  -- 5. 세션 불일치 → 아무것도 바꾸지 않음
  delete from topic_purchases where user_id = u;
  insert into topic_orders (user_id, version_id, price_cents, currency, stripe_checkout_session_id)
    values (u, v, 500, 'usd', 'cs_t1_c') returning id into o3;
  r := fulfill_topic_order(o3, 'cs_other', 'pi_t1_c', 500, 'usd');
  assert r = 'session_mismatch', '세션 불일치 결과: ' || r;
  select count(*) into n from topic_orders where id = o3 and payment_status = 'checkout_pending' and fulfillment_status = 'pending';
  assert n = 1, '세션 불일치인데 주문이 바뀜';
  raise notice 'OK 5 세션 불일치 → session_mismatch, 변경 없음';

  -- 6. 금액 불일치 → 권한 없음, 주문 failed
  r := fulfill_topic_order(o3, 'cs_t1_c', 'pi_t1_c', 300, 'usd');
  assert r = 'amount_mismatch', '금액 불일치 결과: ' || r;
  select count(*) into n from topic_purchases where user_id = u;
  assert n = 0, '금액 불일치인데 권한이 생김';
  select count(*) into n from topic_orders where id = o3 and payment_status = 'paid' and fulfillment_status = 'failed' and failure_reason = 'amount_mismatch';
  assert n = 1, '금액 불일치 주문 상태 이상';
  r := fulfill_topic_order(o3, 'cs_t1_c', 'pi_t1_c', 500, 'usd');
  assert r = 'duplicate', '실패 주문 재시도 결과: ' || r;
  raise notice 'OK 6 금액 불일치 → amount_mismatch, 권한 없음, 재시도해도 권한 없음';

  -- 7. 통화 불일치도 금액 불일치로 처리
  insert into topic_orders (user_id, version_id, price_cents, currency) values (u, v, 500, 'usd') returning id into o4;
  r := fulfill_topic_order(o4, 'cs_t1_d', 'pi_t1_d', 500, 'eur');
  assert r = 'amount_mismatch', '통화 불일치 결과: ' || r;
  raise notice 'OK 7 통화 불일치 → amount_mismatch';

  -- 8. 세션 id 저장 전에 webhook이 온 경우 → 받아들이고 세션 id 기록
  update topic_orders set payment_status = 'expired' where id = o4;
  insert into topic_orders (user_id, version_id, price_cents, currency) values (u, v, 500, 'usd') returning id into o4;
  r := fulfill_topic_order(o4, 'cs_t1_e', 'pi_t1_e', 500, 'USD');
  assert r = 'fulfilled', '세션 미기록 주문 결과: ' || r;
  select count(*) into n from topic_orders where id = o4 and stripe_checkout_session_id = 'cs_t1_e';
  assert n = 1, '세션 id가 기록되지 않음';
  raise notice 'OK 8 세션 id 미기록 주문 → fulfilled, 세션 id 기록(통화 대소문자 무시)';

  -- 9. 없는 주문
  r := fulfill_topic_order(gen_random_uuid(), 'cs_x', 'pi_x', 500, 'usd');
  assert r = 'order_not_found', '없는 주문 결과: ' || r;
  raise notice 'OK 9 없는 주문 → order_not_found';

  -- 10. 권한: 브라우저 키(anon/authenticated)로는 함수·테이블 접근 불가, service_role만 함수 실행
  assert not has_function_privilege('anon', 'public.fulfill_topic_order(uuid,text,text,int,text)', 'execute'), 'anon이 함수 실행 가능';
  assert not has_function_privilege('authenticated', 'public.fulfill_topic_order(uuid,text,text,int,text)', 'execute'), 'authenticated가 함수 실행 가능';
  assert has_function_privilege('service_role', 'public.fulfill_topic_order(uuid,text,text,int,text)', 'execute'), 'service_role이 함수 실행 불가';
  assert not has_table_privilege('anon', 'public.topic_purchases', 'select'), 'anon이 구매 테이블 조회 가능';
  assert not has_table_privilege('authenticated', 'public.topic_orders', 'insert'), 'authenticated가 주문 생성 가능';
  select count(*) into n from pg_class where relname in ('topic_versions', 'topic_orders', 'topic_purchases') and relrowsecurity;
  assert n = 3, 'RLS가 꺼진 테이블 있음';
  raise notice 'OK 10 anon/authenticated 접근 불가, service_role만 함수 실행, RLS 3개 on';
end $$;

rollback;
