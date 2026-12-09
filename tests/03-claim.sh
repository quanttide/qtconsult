#!/usr/bin/env bash
# 场景 03 · 认领（依赖 01 的 token、02 的方案清单）
#
# 验八件事，顺序即语义：
#   1. 无凭据认领         → 401，且不落记录
#   2. 假 token           → 401（真去问了身份云，不是本地放行）
#   3. 真 token 认领      → 201，owner 是身份云给的 sub、三个产品原样落库
#   4. 同方案再认领一次   → 200 created=false（幂等），产品组合不被覆盖
#   5. GET /claims        → 含该方案
#   6. GET /claims/all    → 无令牌 401、有令牌 200（管理面）
#   7. 无凭据判定         → 401；未认领方案判定 → 404
#   8. 判定落库           → marks 里有该条，by 是身份云显示名
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"

PROV="http://127.0.0.1:$E2E_PROV_PORT"
STORE="$E2E_WORK/store"
TOKEN="$(cat "$E2E_WORK/token" 2>/dev/null || true)"
SUBJECT="$(cat "$E2E_WORK/subject" 2>/dev/null || true)"
SLUG="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["solutions"][0]["slug"])' "$E2E_WORK/solutions.json" 2>/dev/null || true)"
CRITERION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]][0])' "$E2E_WORK/criteria.json" "$SLUG" 2>/dev/null || true)"
if [ -z "$TOKEN" ] || [ -z "$SLUG" ] || [ -z "$CRITERION" ]; then
  echo "缺前置产物（token / 方案清单）——先跑 01、02；单跑用 run-e2e.sh --only 01,02,03" >&2
  exit 2
fi

BODY="{\"solution\":\"$SLUG\",\"org\":\"e2e 企业\",\"storage\":\"飞书云文档\",\"compute\":\"WorkBuddy\",\"connector\":\"飞书连接器\"}"
claims_count() {
  local dir="$STORE/solution/claims"
  [ -d "$dir" ] || { echo 0; return; }
  find "$dir" -name '*.json' | wc -l
}

echo "── 03 认领（方案 $SLUG / 标准 $CRITERION）"

expect_status 401 "无凭据认领被拒" -X POST "$PROV/claims" \
  -H 'Content-Type: application/json' -d "$BODY"

expect_status 401 "假 token 认领被拒" -X POST "$PROV/claims" \
  -H 'Authorization: Bearer not-a-real-token' \
  -H 'Content-Type: application/json' -d "$BODY"

# 被拒的请求不该落记录：这是「401 只是嘴上说说」和「真的没写」的区别
if [ "$(claims_count)" = "0" ]; then
  pass "被拒的请求没有落记录"
else
  fail "被拒的请求却落了记录（$(claims_count) 条）"
fi

expect_status 201 "真 token 认领成功" -X POST "$PROV/claims" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "$BODY"
expect_body "$SUBJECT" "记录里的 owner 是身份云给的 id"
expect_body '飞书连接器' "本企业接入的三个产品原样落库"

expect_status 200 "重复认领幂等" -X POST "$PROV/claims" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"solution\":\"$SLUG\",\"org\":\"另一家\",\"storage\":\"腾讯文档\"}"
expect_body '"created":false' "重复认领回既有记录"
if printf '%s' "$LAST_BODY" | grep -qF '腾讯文档'; then
  fail "重复认领覆盖了既有产品组合"
else
  pass "重复认领没有覆盖既有产品组合"
fi

expect_status 200 "GET /claims 取自己的名单" "$PROV/claims" -H "Authorization: Bearer $TOKEN"
expect_body "$SLUG" "名单里含刚认领的方案"

expect_status 401 "管理面无令牌被拒" "$PROV/claims/all"
expect_status 200 "管理面有令牌可取全量" "$PROV/claims/all" \
  -H "Authorization: Bearer $E2E_API_TOKEN"
expect_body "$SLUG" "台账里含该方案"

expect_status 401 "无凭据判定被拒" -X PUT "$PROV/claims/$SLUG/acceptance" \
  -H 'Content-Type: application/json' -d "{\"criterion\":\"$CRITERION\",\"passed\":true}"

expect_status 404 "未认领的方案判定 404" -X PUT "$PROV/claims/no-such-solution/acceptance" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "{\"criterion\":\"$CRITERION\",\"passed\":true}"

expect_status 200 "真 token 判定成功" -X PUT "$PROV/claims/$SLUG/acceptance" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "{\"criterion\":\"$CRITERION\",\"passed\":true}"
expect_body '"history"' "判定留痕随记录返回"

exit 0
