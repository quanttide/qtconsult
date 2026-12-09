#!/usr/bin/env bash
# 场景 01 · 注册与身份自证
#
# 前置：栈已起（编排脚本负责）；无前置产物。
# 产出：$E2E_WORK/token（真 JWT）、$E2E_WORK/subject（身份云回的用户 id）、$E2E_WORK/username
# 后续：03、04、05 依赖这里的 token——它们读文件，不重新注册。
#
# 验的是"身份这条路真的通"：注册拿到 RS256 真 token → 用它打 /userinfo 得到 sub。
# 认领记录的 owner 由 provider 回填，所以 sub 必须来自身份云而不是客户端传。
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"

AUTH="http://127.0.0.1:$E2E_GW_PORT/qtcloud-auth"
USERNAME="e2e-consult-$(date +%s)"

echo "── 01 注册与身份自证（$USERNAME）"

expect_status 200 "注册真账号" -X POST "$AUTH/oauth/register" \
  -H 'Content-Type: application/json' \
  -d "{\"username\":\"$USERNAME\",\"password\":\"secret123\"}"
TOKEN="$(printf '%s' "$LAST_BODY" | python3 -c 'import json,sys; print(json.load(sys.stdin)["access_token"])')"
expect_body "access_token" "响应带 access_token"

if [ -z "$TOKEN" ]; then
  fail "没拿到 token，后续场景无法继续"
  exit 1
fi
printf '%s' "$TOKEN" > "$E2E_WORK/token"
printf '%s' "$USERNAME" > "$E2E_WORK/username"

expect_status 200 "真 token 可取身份" "$AUTH/userinfo" -H "Authorization: Bearer $TOKEN"
SUBJECT="$(printf '%s' "$LAST_BODY" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("sub",""))')"
if [ -n "$SUBJECT" ]; then
  printf '%s' "$SUBJECT" > "$E2E_WORK/subject"
  pass "身份云回 sub（$SUBJECT）"
else
  fail "身份云没回 sub"
fi

expect_status 401 "无凭据取身份被拒" "$AUTH/userinfo"

exit 0
