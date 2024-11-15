-- scripts/topic-credits.sql 로직 확인(테스트 DB, 끝에 롤백). 사용: ./run-sql.sh t8-credits-check.sql
-- 기대: insufficient / amount_mismatch / credited / duplicate / session_mismatch / purchased·paid / 0 / +500·-500 / already_owned
begin;
insert into users (id, name) values ('00000000-0000-4000-8000-0000000000c9','sql check');
select buy_topic_with_credits('00000000-0000-4000-8000-0000000000c9','kr-memory-semis@2026-10');
insert into credit_topups (id,user_id,credits,amount_cents,buy_version_id) values ('00000000-0000-4000-8000-0000000000d1','00000000-0000-4000-8000-0000000000c9',500,500,'kr-memory-semis@2026-10');
select fulfill_credit_topup('00000000-0000-4000-8000-0000000000d1','cs_x',null,400,'usd');
update credit_topups set status='pending', stripe_checkout_session_id=null where id='00000000-0000-4000-8000-0000000000d1';
select fulfill_credit_topup('00000000-0000-4000-8000-0000000000d1','cs_x','pi_x',500,'usd');
select fulfill_credit_topup('00000000-0000-4000-8000-0000000000d1','cs_x','pi_x',500,'usd');
select fulfill_credit_topup('00000000-0000-4000-8000-0000000000d1','cs_y','pi_x',500,'usd');
select purchase_result, status from credit_topups where id='00000000-0000-4000-8000-0000000000d1';
select balance from credit_wallets where user_id='00000000-0000-4000-8000-0000000000c9';
select kind, amount from credit_ledger where user_id='00000000-0000-4000-8000-0000000000c9' order by created_at;
select buy_topic_with_credits('00000000-0000-4000-8000-0000000000c9','kr-memory-semis@2026-10');
rollback;
