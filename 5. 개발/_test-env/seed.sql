-- 테스트 DB 전용 시드. 프로덕션에는 실행하지 않는다(run-sql.sh 가 check-env 로 막는다).
-- 실행: ./run-sql.sh seed.sql  (다시 실행해도 안전)
--
-- users INSERT 트리거 add_user_to_factagora_usecase 가 아래 조직을 참조한다. 구조만 덤프한 테스트 DB에는
-- 이 행이 없어서 유저 생성(Google 로그인 포함)이 FK 오류로 실패한다.
-- 조직은 owner_id(users FK)가 필요하므로, 소유자 유저는 그 트리거만 잠시 끄고 만든다.
\set ON_ERROR_STOP on
begin;

alter table public.users disable trigger trigger_add_user_to_factagora_usecase;
insert into public.users (id, name) values ('00000000-0000-4000-8000-0000000000a1', 'Test org owner')
on conflict (id) do nothing;
alter table public.users enable trigger trigger_add_user_to_factagora_usecase;

insert into public.organizations (id, name, slug, owner_id)
values ('d010c549-fcd1-432d-b29b-8a0890c6a619', 'Factagora UseCase (test)', 'factagora-usecase', '00000000-0000-4000-8000-0000000000a1')
on conflict (id) do nothing;

-- 스크립트용 고정 구매자. 테스트 스크립트는 유저를 지우지 않는다: users 삭제가 연쇄되면
-- live_articles·relationships 트리거가 테스트 DB에 없는 unified_user_activity_mv 를 새로고침하다 실패한다.
insert into public.users (id, name) values ('00000000-0000-4000-8000-0000000000b1', 'Test buyer')
on conflict (id) do nothing;

commit;
