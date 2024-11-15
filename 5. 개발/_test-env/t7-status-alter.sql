-- 테스트 DB 전용: 이미 적용된 T1 구조를 scripts/topic-paywall.sql 의 새 판매 상태(on_sale·paused·retired)로 맞춘다.
-- 프로덕션은 아직 SQL을 적용하지 않았으므로 필요 없다(파일 그대로 적용).
\set ON_ERROR_STOP on
begin;
alter table public.topic_versions drop constraint if exists topic_versions_status_check;
alter table public.topic_versions add constraint topic_versions_status_check check (status in ('on_sale', 'paused', 'retired'));
drop index if exists public.topic_versions_one_on_sale;
create unique index if not exists topic_versions_one_active on public.topic_versions (topic_slug) where status in ('on_sale', 'paused');
commit;
