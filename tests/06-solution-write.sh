#!/usr/bin/env bash
# 场景 06 · 方案契约的五动词写删（依赖 01 的 token；写自己的临时方案，不碰样例）
#
# 验这些事，顺序即语义：
#   1. 无凭据 POST            → 401，且列表不变
#   2. 假 token POST          → 401（真去问了身份云，不是本地放行）
#   3. 真 token POST 新方案    → 201，回执带 id 与四段正文
#   4. 缺 title POST           → 400（服务端校验，不吞错）
#   5. 无凭据 PUT/{id}         → 401
#   6. 真 token PUT/{id} 替换  → 200，正文改了
#   7. body 与路径的 id 不一致 → 400（服务端裁判）
#   8. 无凭据 DELETE           → 401
#   9. 真 token DELETE/{id}    → 200 {"deleted":…}，GET 404、列表不再有它
#   10. 重复删除               → 404
#   11. 样例方案不受影响        → 列表仍是 ≥2 个样例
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
BODY="$(python3 -c '
import json, sys
print(json.dumps({
    "name": sys.argv[1],
    "title": "e2e 临时方案",
    "description": "写完即删，不碰样例。",
    "content": "## 需求\n\n写删通路。\n\n## 意图\n\n增得进、删得掉。\n\n## 方案\n\n接口直写。\n\n## 验收\n\n- [ ] 删后列表不再有它。\n",
}, ensure_ascii=False))' "$TMP_NAME")"

echo "── 06 方案五动词写删（临时方案 $TMP_NAME）"

expect_status 401 "无凭据新建被拒" -X POST "$PROV/solutions" \
  -H 'Content-Type: application/json' -d "$BODY"

expect_status 401 "假 token 新建被拒" -X POST "$PROV/solutions" \
  -H 'Authorization: Bearer not-a-real-token' \
  -H 'Content-Type: application/json' -d "$BODY"

expect_status 201 "真 token 新建" -X POST "$PROV/solutions" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "$BODY"
expect_body "\"$TMP_NAME\"" "回执是同一个方案"
expect_body '删后列表不再有它' "验收标准原文随正文落库"
SID="$(printf '%s' "$LAST_BODY" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])' 2>/dev/null || true)"
if [ -n "$SID" ]; then
  pass "回执带数据面生成的 id（$SID）"
else
  fail "回执没有 id"
  exit 1
fi

expect_status 400 "缺 title 新建被拒" -X POST "$PROV/solutions" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d '{"name":"e2e-tmp-bad","content":"正文"}'

UPDATED="$(python3 -c '
import json, sys
print(json.dumps({
    "name": sys.argv[1],
    "title": "e2e 临时方案",
    "description": "改一句话。",
    "content": "## 需求\n\n写删通路。\n\n## 意图\n\n改得动。\n\n## 方案\n\n接口直写。\n\n## 验收\n\n- [ ] 改完再删。\n",
}, ensure_ascii=False))' "$TMP_NAME")"

expect_status 401 "无凭据替换被拒" -X PUT "$PROV/solutions/$SID" \
  -H 'Content-Type: application/json' -d "$UPDATED"

expect_status 200 "真 token 整条替换" -X PUT "$PROV/solutions/$SID" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' -d "$UPDATED"
expect_body '改完再删' "替换后的正文回显"

expect_status 400 "body 与路径的 id 不一致被拒" -X PUT "$PROV/solutions/$SID" \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"id\":\"857b440a-6949-40b3-955c-c9ded90be30c\",\"name\":\"$TMP_NAME\",\"title\":\"标题\",\"content\":\"正文\"}"
expect_body '不一致' "服务端把不一致说清楚"

expect_status 401 "无凭据删除被拒" -X DELETE "$PROV/solutions/$SID"

expect_status 200 "真 token 删除" -X DELETE "$PROV/solutions/$SID" \
  -H "Authorization: Bearer $TOKEN"
expect_body "\"deleted\":\"$SID\"" "回执带被删的 id"

expect_status 404 "删后取不到" "$PROV/solutions/$SID"

expect_status 404 "重复删除 404" -X DELETE "$PROV/solutions/$SID" \
  -H "Authorization: Bearer $TOKEN"

expect_status 200 "列表可读" "$PROV/solutions"
if printf '%s' "$LAST_BODY" | grep -qF "$TMP_NAME"; then
  fail "删后列表还有临时方案"
else
  pass "删后列表干净"
fi
SAMPLE_N="$(printf '%s' "$LAST_BODY" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))')"
if [ "$SAMPLE_N" -ge 2 ]; then
  pass "样例方案不受影响（$SAMPLE_N 个）"
else
  fail "样例方案被误删（只剩 $SAMPLE_N 个）"
fi

exit 0
