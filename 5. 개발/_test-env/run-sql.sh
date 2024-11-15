#!/bin/sh
# 테스트 DB에만 SQL 파일을 실행한다. check-env 를 통과해야 실행된다.
# 사용: ./run-sql.sh <file.sql>   (상대 경로는 이 폴더 기준, 워크트리 파일은 ../fsn-topic-paywall/scripts/...)
set -e
here=$(cd "$(dirname "$0")" && pwd)
"$here/check-env.sh" >/dev/null || { "$here/check-env.sh"; exit 1; }
db=$(grep -E "^TEST_DATABASE_URL=" "$here/../fsn-topic-paywall/.env.local" | tail -1 | cut -d= -f2- | tr -d '"'"'")
[ -n "$db" ] || { echo "FAIL: TEST_DATABASE_URL 비어 있음"; exit 1; }
cd "$here"
exec psql "$db" -X -q -v ON_ERROR_STOP=1 -f "$1"
