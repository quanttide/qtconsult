#!/usr/bin/env bash
# 场景 02 · 方案契约（匿名可读）
#
# 验四件事：
#   1. GET /solutions 匿名 200，方案数 ≥ 2
#   2. 每个契约都有 slots / goal / steps / acceptance，验收标准 id 唯一
#   3. GET /solutions/{slug} 与列表里的一致
#   4. 未知 slug 404
#
# 断言取实际返回值（方案条数、slug、标准条数从响应现读），不写死——
# 契约改了测试不用跟着改。
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"

PROV="http://127.0.0.1:$E2E_PROV_PORT"
BODY="$E2E_WORK/solutions.json"

echo "── 02 方案契约（匿名）"

expect_status 200 "匿名可读方案清单" "$PROV/solutions"
printf '%s' "$LAST_BODY" > "$BODY"

SUMMARY="$(python3 - "$BODY" << 'PY'
import json, sys
d = json.load(open(sys.argv[1]))
rows = d.get("solutions") or []
if len(rows) < 2:
    print("FAIL 方案少于两个")
    raise SystemExit
for s in rows:
    slots = s.get("slots") or {}
    if not all(slots.get(k) for k in ("storage", "compute", "connector")):
        print(f"FAIL {s.get('slug')} 缺槽位")
        raise SystemExit
    if not s.get("goal") or not s.get("steps"):
        print(f"FAIL {s.get('slug')} 缺目标或步骤")
        raise SystemExit
    ids = [c.get("id") for c in (s.get("acceptance") or [])]
    if not ids or len(ids) != len(set(ids)):
        print(f"FAIL {s.get('slug')} 验收标准为空或 id 重复")
        raise SystemExit
    # 契约不携带产品：产品属于「本企业接入」，只出现在认领记录上
    if "deployment" in s:
        print(f"FAIL {s.get('slug')} 契约里带了本企业接入产品")
        raise SystemExit
print("PASS 结构完整：" + "、".join(x["slug"] for x in rows))
PY
)"
case "$SUMMARY" in
  PASS*) pass "${SUMMARY#PASS }" ;;
  *) fail "${SUMMARY#FAIL }" ;;
esac

SLUG="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["solutions"][0]["slug"])' "$BODY")"
expect_status 200 "单个契约可取（$SLUG）" "$PROV/solutions/$SLUG"
expect_body "\"$SLUG\"" "取回的是同一个方案"

expect_status 404 "未知方案 404" "$PROV/solutions/no-such-solution"

# 契约条数以响应为准，记下来给后续场景比对（认领记录要按同一份标准判定）
python3 - "$BODY" "$E2E_WORK/criteria.json" << 'PY'
import json, sys
d = json.load(open(sys.argv[1]))
out = {s["slug"]: [c["id"] for c in s["acceptance"]] for s in d["solutions"]}
json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False)
PY

exit 0
