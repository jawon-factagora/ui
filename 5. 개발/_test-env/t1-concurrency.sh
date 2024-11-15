#!/bin/sh
# T1 동시성 검증: 같은 주문에 fulfill_topic_order 를 N개 연결에서 동시에 호출해도 권한은 정확히 1번.
# seed.sql 의 고정 구매자(Test buyer)로 주문을 실제로 만들고, 끝나면 그 유저의 토픽 주문·권한만 지운다(유저는 지우지 않음).
# N 은 Session pooler 접속 한도(pool_size 15)보다 작게.
set -e
N=10
here=$(cd "$(dirname "$0")" && pwd)
"$here/check-env.sh" >/dev/null || { "$here/check-env.sh"; exit 1; }
db=$(grep -E "^TEST_DATABASE_URL=" "$here/../fsn-topic-paywall/.env.local" | tail -1 | cut -d= -f2- | tr -d '"'"'")
q() { psql "$db" -X -q -t -A -v ON_ERROR_STOP=1 -c "$1"; }
u=00000000-0000-4000-8000-0000000000b1

cleanup() { q "delete from topic_purchases where user_id = '$u'" >/dev/null; q "delete from topic_orders where user_id = '$u'" >/dev/null; }
cleanup
trap cleanup EXIT
o=$(q "insert into topic_orders (user_id, version_id, price_cents, currency, stripe_checkout_session_id) values ('$u', 'kr-memory-semis@2026-10', 500, 'usd', 'cs_t1_conc') returning id")

out=$(mktemp)
i=0
while [ $i -lt $N ]; do
  q "select fulfill_topic_order('$o', 'cs_t1_conc', 'pi_t1_conc', 500, 'usd')" >>"$out" 2>&1 &
  i=$((i + 1))
done
wait

fulfilled=$(grep -c '^fulfilled$' "$out" || true)
duplicate=$(grep -c '^duplicate$' "$out" || true)
other=$(grep -cvE '^(fulfilled|duplicate)$' "$out" || true)
rows=$(q "select count(*) from topic_purchases where user_id = '$u'")
rm -f "$out"
echo "calls=$N fulfilled=$fulfilled duplicate=$duplicate other=$other purchases=$rows"
[ "$fulfilled" = 1 ] && [ "$duplicate" = $((N - 1)) ] && [ "$rows" = 1 ] && echo "OK 동시 $N회 호출 → 권한 1번" && exit 0
echo "FAIL"; exit 1
