#!/usr/bin/env bash
# 场景 02 · 方案契约（匿名可读）
#
# 验四件事：
#   1. GET /solutions 匿名 200，方案数 ≥ 2
#   2. 每个契约都有 title / description / content，正文含需求、意图、方案、验收四段，
#      验收段的任务列表条目（- [ ] 原文）非空且不重复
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
    for key in ("title", "description", "content"):
        if not s.get(key):
            print(f"FAIL {s.get('slug')} 缺 {key}")
            raise SystemExit
    content = s["content"]
    for heading in ("需求", "意图", "方案", "验收"):
        if f"## {heading}" not in content:
            print(f"FAIL {s.get('slug')} 正文缺「{heading}」段")
            raise SystemExit
    standards = [line.strip() for line in content.splitlines() if line.strip().startswith("- [ ]")]
    if not standards or len(standards) != len(set(standards)):
        print(f"FAIL {s.get('slug')} 验收标准为空或重复")
        raise SystemExit
    # 契约不携带产品：产品属于「本企业接入」，只出现在认领记录上
    if "slots" in s or "deployment" in s:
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
out = {
    s["slug"]: [
        line.strip()[len("- [ ]"):].strip()
        for line in s["content"].splitlines()
        if line.strip().startswith("- [ ]")
    ]
    for s in d["solutions"]
}
json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False)
PY

exit 0
