#!/usr/bin/env bash
# 场景 04 · 认领人改判与落盘（依赖 01 的 token、03 的认领记录）
#
# 管理面（/admin/…、/claims/all）已随 v0.3.1 删除，判定归认领人——本场景验现役入口：
#   1. 认领人改判            → 200，当前结论翻转；请求体里塞 by 不生效（服务端盖章）
#   2. 改判不覆盖历史        → history 两条，顺序先通过后不通过
#   3. 管理面改判入口已下线  → 404（老路不能再判一次）
#   4. 重启 provider 后仍在  → 验的是落盘，不是内存
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"
source "$HERE/lib/stack.sh"

PROV="http://127.0.0.1:$E2E_PROV_PORT"
TOKEN="$(cat "$E2E_WORK/token" 2>/dev/null || true)"
SUBJECT="$(cat "$E2E_WORK/subject" 2>/dev/null || true)"
SLUG="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["solutions"][0]["name"])' "$E2E_WORK/solutions.json" 2>/dev/null || true)"
CRITERION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]][0])' "$E2E_WORK/criteria.json" "$SLUG" 2>/dev/null || true)"
if [ -z "$TOKEN" ] || [ -z "$SUBJECT" ] || [ -z "$SLUG" ] || [ -z "$CRITERION" ]; then
  echo "缺前置产物（token / subject / 方案清单）——先跑 01、02、03；单跑用 run-e2e.sh --only 01,02,03,04" >&2
  exit 2
fi

echo "── 04 认领人改判与落盘（$SLUG / $CRITERION）"

# by 故意塞一个假判定人：服务端盖章，请求体里的值不该生效
expect_status 200 "认领人改判成功" -X PUT "$PROV/claims/$SLUG/acceptance" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"criterion\":\"$CRITERION\",\"passed\":false,\"by\":\"e2e 顾问\"}"
printf '%s' "$LAST_BODY" > "$E2E_WORK/review.json"

CHECK="$(python3 - "$E2E_WORK/review.json" "$CRITERION" << 'PY'
import json, sys
d = json.load(open(sys.argv[1]))["claim"]
mark = (d.get("marks") or {}).get(sys.argv[2]) or {}
history = d.get("history") or []
if mark.get("passed") is not False:
    print("FAIL 改判后当前结论没翻转")
elif not mark.get("by"):
    print("FAIL 当前结论没有判定人")
elif mark.get("by") == "e2e 顾问":
    print("FAIL 判定人取了请求体里塞的值，服务端没盖章")
elif len(history) != 2:
    print(f"FAIL 留痕应有两条，实得 {len(history)} 条")
elif not history[0].get("passed") or history[1].get("passed"):
    print("FAIL 留痕顺序应保持先通过后不通过")
else:
    print("PASS 改判翻转结论、判定人由服务端盖章且留下两条痕迹")
PY
)"
case "$CHECK" in
  PASS*) pass "${CHECK#PASS }" ;;
  *) fail "${CHECK#FAIL }" ;;
esac

expect_status 404 "管理面改判入口已下线" -X PUT "$PROV/admin/claims/$SUBJECT/$SLUG/acceptance" \
  -H 'Content-Type: application/json' \
  -d "{\"criterion\":\"$CRITERION\",\"passed\":false}"

provider_restart
echo "  provider 已重启（验落盘）"

expect_status 200 "重启后认领与留痕仍在" "$PROV/claims" \
  -H "Authorization: Bearer $TOKEN"
printf '%s' "$LAST_BODY" > "$E2E_WORK/after-restart.json"

AFTER="$(python3 - "$E2E_WORK/after-restart.json" "$SLUG" "$CRITERION" << 'PY'
import json, sys
rows = json.load(open(sys.argv[1]))["claims"]
row = next((r for r in rows if r["solution"] == sys.argv[2]), None)
if row is None:
    print("FAIL 重启后找不到认领记录")
elif len(row.get("history") or []) != 2:
    print("FAIL 重启后留痕丢了")
elif (row.get("marks") or {}).get(sys.argv[3], {}).get("passed") is not False:
    print("FAIL 重启后当前结论回退了")
else:
    print("PASS 重启后认领、留痕与结论都在")
PY
)"
case "$AFTER" in
  PASS*) pass "${AFTER#PASS }" ;;
  *) fail "${AFTER#FAIL }" ;;
esac

exit 0
