#!/bin/sh
# fsn-topic-paywall/.env.local 이 테스트 전용인지 확인한다. 하나라도 걸리면 exit 1.
# 값은 출력하지 않는다.
here=$(cd "$(dirname "$0")" && pwd)
env="$here/../fsn-topic-paywall/.env.local"
prod_env="$here/../factagora-social-network/.env.local"   # 프로덕션 Supabase URL 비교용

val() { grep -E "^$1=" "$2" 2>/dev/null | tail -1 | cut -d= -f2- | tr -d '"'"'"; }
fail=0
bad() { echo "FAIL: $1"; fail=1; }

[ -f "$env" ] || { echo "FAIL: $env 없음"; exit 1; }

grep -vE "^[[:space:]]*#" "$env" | grep -qE "sk_live_|pk_live_|rk_live_" && bad "live Stripe 키가 들어 있음"

sk=$(val STRIPE_SECRET_KEY "$env")
case "$sk" in sk_test_*) ;; *) bad "STRIPE_SECRET_KEY 가 sk_test_ 로 시작하지 않음" ;; esac

url=$(val NEXT_PUBLIC_SUPABASE_URL "$env")
[ -n "$url" ] || bad "NEXT_PUBLIC_SUPABASE_URL 비어 있음"
prod_url=$(val NEXT_PUBLIC_SUPABASE_URL "$prod_env")
[ -n "$prod_url" ] && [ "$url" = "$prod_url" ] && bad "Supabase URL 이 프로덕션과 같음"

prod_key=$(val SUPABASE_SERVICE_ROLE_KEY "$prod_env")
key=$(val SUPABASE_SERVICE_ROLE_KEY "$env")
[ -n "$prod_key" ] && [ "$key" = "$prod_key" ] && bad "service role 키가 프로덕션과 같음"

# psql 용 TEST_DATABASE_URL (SQL 적용·검증 스크립트가 쓴다). 있으면 테스트 프로젝트 ref 를 포함하고 프로덕션 ref 는 없어야 한다.
ref() { echo "$1" | sed -E 's#^https?://([^.]+)\..*#\1#'; }
db=$(val TEST_DATABASE_URL "$env")
if [ -n "$db" ]; then
  test_ref=$(ref "$url"); prod_ref=$(ref "$prod_url")
  case "$db" in *"$test_ref"*) ;; *) bad "TEST_DATABASE_URL 에 테스트 프로젝트 ref 가 없음" ;; esac
  case "$db" in *YOUR-PASSWORD*) bad "TEST_DATABASE_URL 에 [YOUR-PASSWORD] 자리표시가 그대로 있음 — DB 비밀번호로 바꿔야 함" ;; esac
  [ -n "$prod_ref" ] && case "$db" in *"$prod_ref"*) bad "TEST_DATABASE_URL 이 프로덕션 DB 를 가리킴" ;; esac
fi

wm=$(val TCKG_WRITE_MODE "$env" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')
[ "$wm" = "off" ] || bad "TCKG_WRITE_MODE 가 off 가 아님 (tckg 쓰기 방지를 위해 off 로 명시)"

[ "$fail" -eq 0 ] && echo "OK: 테스트 전용 설정"
exit "$fail"
