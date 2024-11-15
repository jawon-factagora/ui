-- 로컬 화면 확인용으로 만든 [테스트] 고객 1건과 그 요청·메모를 지운다. SQL Editor에서 실행.
-- 요청·메모는 on delete cascade로 같이 지워진다. 어드민 기록(log_admin_actions) 3줄은 지울 수 없게 되어 있어 남는다.
begin;
delete from enterprise.customers
where id = '75fe7e0b-36e8-4744-9992-0f03cc063d1b'
  and email = 'test-customers-tab@example.com';
commit;
