-- 어드민 고객사 탭 마이그레이션 2개를 운영 .com DB(icxkrrfisiybdnhrqipc)에 한 번에 적용한다.
-- Supabase 대시보드 → SQL Editor에 전체를 붙여넣고 Run. 중간에 실패하면 전부 취소된다.
begin;

-- 어드민 "고객사" 탭. 데모·통화·문의·웨이트리스트로 들어온 사람을 한 행으로 모으고, 들어온 요청과 내부 메모를 따로 쌓는다.
-- 아직 조직·사용자가 아닌 영업 대상이라 organization 도메인과 따로 둔다. 어드민 서버 코드가 enterprise_app으로 읽고 쓴다.
create table enterprise.customers (
  id uuid primary key default gen_random_uuid(),
  name text,
  email text,
  company text,
  role text,
  product text,
  status text not null default 'new',
  owner text,
  scheduled_at timestamptz,
  schedule_all_day boolean not null default false,
  calendar_event_id text,
  merged_into uuid references enterprise.customers (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customers_product_check check (product in ('tax', 'enterprise', 'deepverify', 'other')),
  constraint customers_status_check check (status in ('new', 'contacted', 'scheduled', 'done', 'on_hold')),
  constraint customers_merged_into_check check (merged_into <> id)
);

-- 합쳐지지 않은 고객 중에서만 이메일(대소문자 무시)이 한 행이다. 이메일 없는 고객은 여러 행이 될 수 있다
create unique index customers_email_key on enterprise.customers (lower(email))
  where email is not null and merged_into is null;

create table enterprise.customer_requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references enterprise.customers (id) on delete cascade,
  kind text not null,
  source text not null,
  source_ref text,
  message text,
  slack_permalink text,
  created_at timestamptz not null default now(),
  constraint customer_requests_source_ref_key unique (source_ref),
  constraint customer_requests_kind_check check (kind in ('demo', 'call', 'inquiry', 'waitlist'))
);

create index customer_requests_customer_id_idx on enterprise.customer_requests (customer_id, created_at desc);

create table enterprise.customer_notes (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references enterprise.customers (id) on delete cascade,
  author_email text not null,
  body text not null,
  created_at timestamptz not null default now()
);

create index customer_notes_customer_id_idx on enterprise.customer_notes (customer_id, created_at desc);

comment on table enterprise.customers is '어드민 고객사 탭의 고객. 요청이 들어온 사람 한 명이 한 행이고, 중복은 merged_into로 합친다(앱 역할은 select, insert, update만)';
comment on column enterprise.customers.id is '고객 ID';
comment on column enterprise.customers.name is '고객 이름. 데모 신청이나 슬랙 요청에 이름이 없으면 비어 있다';
comment on column enterprise.customers.email is '업무 이메일. 비어 있을 수 있고, 합쳐지지 않은 행끼리는 대소문자 무시하고 하나다';
comment on column enterprise.customers.company is '회사 이름';
comment on column enterprise.customers.role is '직책·직역(받은 그대로)';
comment on column enterprise.customers.product is '관심 제품: tax, enterprise, deepverify, other';
comment on column enterprise.customers.status is '응대 상태: new(새 요청), contacted(연락함), scheduled(일정 잡힘), done(완료), on_hold(보류)';
comment on column enterprise.customers.owner is '담당자 이메일';
comment on column enterprise.customers.scheduled_at is '잡힌 미팅 시각. 일정이 없으면 비어 있다';
comment on column enterprise.customers.schedule_all_day is '미팅이 종일 일정인지';
comment on column enterprise.customers.calendar_event_id is '연결한 캘린더 일정 ID';
comment on column enterprise.customers.merged_into is '이 고객이 합쳐져 들어간 고객. 합쳐진 행은 목록에서 숨긴다';
comment on column enterprise.customers.created_at is '처음 만든 시각';
comment on column enterprise.customers.updated_at is '마지막으로 바뀐 시각';

comment on table enterprise.customer_requests is '고객이 보낸 요청(데모·통화·문의·웨이트리스트). 한 고객에 여러 건이 쌓이고 지우지 않는다(앱 역할은 select, insert, update만)';
comment on column enterprise.customer_requests.id is '요청 ID';
comment on column enterprise.customer_requests.customer_id is '요청한 고객. 고객이 지워지면 함께 지워진다';
comment on column enterprise.customer_requests.kind is '요청 종류: demo, call, inquiry, waitlist';
comment on column enterprise.customer_requests.source is '요청이 들어온 곳(예: slack, tax_waitlist)';
comment on column enterprise.customer_requests.source_ref is '원본 식별자(예: 슬랙 메시지 ts). 같은 요청을 두 번 넣지 않게 하나만 허용한다. 없으면 비어 있다';
comment on column enterprise.customer_requests.message is '요청 본문';
comment on column enterprise.customer_requests.slack_permalink is '슬랙 원본 메시지 링크';
comment on column enterprise.customer_requests.created_at is '요청이 들어온 시각';

comment on table enterprise.customer_notes is '고객에 대한 내부 메모. 지우지 않는다(앱 역할은 select, insert, update만)';
comment on column enterprise.customer_notes.id is '메모 ID';
comment on column enterprise.customer_notes.customer_id is '메모를 단 고객. 고객이 지워지면 함께 지워진다';
comment on column enterprise.customer_notes.author_email is '메모 쓴 어드민 이메일';
comment on column enterprise.customer_notes.body is '메모 내용';
comment on column enterprise.customer_notes.created_at is '메모 쓴 시각';

create trigger customers_set_updated_at before update on enterprise.customers
  for each row execute function enterprise.set_updated_at();

alter table enterprise.customers enable row level security;
alter table enterprise.customer_requests enable row level security;
alter table enterprise.customer_notes enable row level security;

-- 고객·요청·메모는 지우지 않는다(중복은 merged_into로 합친다). 앱은 쓰고 고치기만 한다
grant select, insert, update on enterprise.customers to enterprise_app;
grant select, insert, update on enterprise.customer_requests to enterprise_app;
grant select, insert, update on enterprise.customer_notes to enterprise_app;
revoke delete on enterprise.customers from enterprise_app;
revoke delete on enterprise.customer_requests from enterprise_app;
revoke delete on enterprise.customer_notes from enterprise_app;

-- admin 변경 기록의 대상 종류에 'customer'(고객사 탭)를 더한다. 'playground_user'는 예전 값이라 그대로 둔다.
alter table enterprise.log_admin_actions drop constraint log_admin_actions_target_kind_check;
alter table enterprise.log_admin_actions
  add constraint log_admin_actions_target_kind_check
  check (target_kind in ('admin_member', 'organization', 'playground_user', 'customer'));

insert into supabase_migrations.schema_migrations (version, name) values
  ('20261124120000', 'customers'),
  ('20261124130000', 'log_admin_actions_customer');

commit;
