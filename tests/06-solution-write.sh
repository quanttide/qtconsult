#!/usr/bin/env bash
# 场景 06 · 方案契约的写与删（依赖 01 的 token；写自己的临时方案，不碰样例）
#
# 验八件事，顺序即语义：
#   1. 无凭据 PUT            → 401，且列表不变
#   2. 假 token PUT          → 401（真去问了身份云，不是本地放行）
#   3. 真 token PUT 新方案   → 200，回执含四段正文
#   4. name 与路径不一致      → 400（服务端裁判，不吞错）
#   5. 无凭据 DELETE         → 401
#   6. 真 token DELETE       → 200 {"deleted":…}，GET 404、列表不再有它
#   7. 重复删除              → 404
#   8. 样例方案不受影响       → 列表仍是 ≥2 个样例
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"

PROV="http://127.0.0.1:$E2E_PROV_PORT"
TOKEN="$(cat "$E2E_WORK/token" 2>/dev/null || true)"
if [ -z "$TOKEN" ]; then
  echo "缺前置产物（token）——先跑 01；单跑用 run-e2e.sh --only 01,06" >&2
  exit 2
fi

TMP_NAME="e2e-tmp-solution"
# 正文里的换行必须是 JSON 转义，不能让 shell printf 展开成真换行
BODY="$(python3 -c '
import json, sys
print(json.dumps({
    "name": sys.argv[1],
    "title": "e2e 临时方案",
    "description": "写完即删，不碰样例。",
    "content": "## 需求\n\n写删通路。\n\n## 意图\n\n增得进、删得掉。\n\n## 方案\n\n接口直写。\n\n## 验收\n\n- [ ] 删后列表不再有它。\n",
}, ensure_ascii=False))' "$TMP_NAME")"

echo "── 06 方案写与删（临时方案 $TMP_NAME）"

expect_status 401 "无凭据写被拒" -X PUT "$PROV/solutions/$TMP_NAME" \
  -H 'Content-Type: application/json' -d "$BODY"

expect_status 401 "假 token 写被拒" -X PUT "$PROV/solutions/$TMP_NAME" \
  -H 'Authorization: Bearer not-a-real-token' \
  -H 'Content-Type: application/json' -d "$BODY"

expect_status 200 "真 token 写入" -X PUT "$PROV/solutions/$TMP_NAME" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "$BODY"
expect_body "\"$TMP_NAME\"" "回执是同一个方案"
expect_body '删后列表不再有它' "验收标准原文随正文落库"

expect_status 400 "name 与路径不一致被拒" -X PUT "$PROV/solutions/another-name" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "$BODY"
expect_body 'name 与路径不一致' "服务端把不一致说清楚"

expect_status 401 "无凭据删除被拒" -X DELETE "$PROV/solutions/$TMP_NAME"

expect_status 200 "真 token 删除" -X DELETE "$PROV/solutions/$TMP_NAME" \
  -H "Authorization: Bearer $TOKEN"
expect_body "\"deleted\":\"$TMP_NAME\"" "回执带被删的名字"

expect_status 404 "删后取不到" "$PROV/solutions/$TMP_NAME"

expect_status 404 "重复删除 404" -X DELETE "$PROV/solutions/$TMP_NAME" \
  -H "Authorization: Bearer $TOKEN"

expect_status 200 "列表可读" "$PROV/solutions"
if printf '%s' "$LAST_BODY" | grep -qF "$TMP_NAME"; then
  fail "删后列表还有临时方案"
else
  pass "删后列表干净"
fi
SAMPLE_N="$(printf '%s' "$LAST_BODY" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["solutions"]))')"
if [ "$SAMPLE_N" -ge 2 ]; then
  pass "样例方案不受影响（$SAMPLE_N 个）"
else
  fail "样例方案被误删（只剩 $SAMPLE_N 个）"
fi

exit 0
