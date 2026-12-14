#!/usr/bin/env bash
# 场景 05 · 浏览器里渲染方案站（依赖 02 的方案清单与标准）
#
# Lite 已改只读——认领与登录都移出了，浏览器里验「真人打开看到的东西」：
#   1. 首页目录：该方案一行标题 + 一句话描述，链到详情
#   2. 详情页：标题、需求/意图/方案/验收四段、验收清单首条原文在
#   3. 详情页不摆表单：没有按钮、输入框（认领不在这里做，摆了才是回归）
#
# 无 chrome 时跳过（不算失败）：渲染这一步在 CI 里常常没有浏览器。
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"
source "$HERE/lib/stack.sh"

LITE="http://127.0.0.1:$E2E_LITE_PORT"
SLUG="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["solutions"][0]["name"])' "$E2E_WORK/solutions.json" 2>/dev/null || true)"
if [ -z "$SLUG" ]; then
  echo "缺前置产物（方案清单）——先跑 02；单跑用 run-e2e.sh --only 02,05" >&2
  exit 2
fi

CHROME=""
for candidate in google-chrome chromium chromium-browser; do
  if command -v "$candidate" > /dev/null 2>&1; then CHROME="$candidate"; break; fi
done
if [ -z "$CHROME" ]; then
  echo "  SKIP  未装 chrome，浏览器场景跳过"
  exit 0
fi

echo "── 05 浏览器渲染方案站（$SLUG）"

DIST="$QTCONSULT_ROOT/src/lite/dist"
# Lite 读 qtcloud-consult 数据面的裸数组；本地用同源静态文件模拟数据面响应
python3 - "$E2E_WORK/solutions.json" "$DIST/solutions" << 'PY'
import json, pathlib, sys
rows = json.load(open(sys.argv[1]))["solutions"]
pathlib.Path(sys.argv[2]).write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")
PY
lite_serve
# 标题、描述与验收原文从 02 的产物现读，JS 字符串用 json.dumps 转义，不手拼
python3 - "$E2E_WORK/solutions.json" "$E2E_WORK/criteria.json" "$SLUG" "$DIST" << 'PY'
import json, pathlib, sys

sol = {s["name"]: s for s in json.load(open(sys.argv[1]))["solutions"]}
slug = sys.argv[3]
dist = pathlib.Path(sys.argv[4])
s = sol[slug]
crit = json.load(open(sys.argv[2])).get(slug, [""])[0]
title = json.dumps(s["title"], ensure_ascii=False)
desc = json.dumps(s["description"], ensure_ascii=False)
crit_js = json.dumps(crit, ensure_ascii=False)
slug_js = json.dumps(slug)

home = f"""<!doctype html><meta charset="utf-8"><title>pending</title>
<iframe id="f" src="/" style="width:1200px;height:2000px"></iframe>
<script>
document.getElementById('f').onload = () => setTimeout(() => {{
  const d = document.getElementById('f').contentDocument
  const text = d.body.innerText
  const link = [...d.querySelectorAll('a')].some(a => (a.getAttribute('href') || '').endsWith('/solutions/' + {slug_js}))
  document.title = 'HOME|link:' + link + '|title:' + text.includes({title}) + '|desc:' + text.includes({desc})
}}, 4000)
</script>
"""

detail = f"""<!doctype html><meta charset="utf-8"><title>pending</title>
<iframe id="f" src="/solutions/{slug}" style="width:1200px;height:2000px"></iframe>
<script>
document.getElementById('f').onload = () => setTimeout(() => {{
  const d = document.getElementById('f').contentDocument
  const text = d.body.innerText
  const h2s = ['需求', '意图', '方案', '验收'].every(h => [...d.querySelectorAll('h2')].some(x => x.textContent.trim() === h))
  const h1 = (d.querySelector('h1') || {{}}).textContent || ''
  const btn = d.querySelectorAll('button').length
  const input = d.querySelectorAll('input').length
  document.title = 'DETAIL|h2:' + h2s + '|h1:' + h1.includes({title}) +
    '|crit:' + text.includes({crit_js}) + '|btn:' + btn + '|input:' + input
}}, 5000)
</script>
"""

(dist / "_e2e-home.html").write_text(home, encoding="utf-8")
(dist / "_e2e-detail.html").write_text(detail, encoding="utf-8")
PY
trap 'rm -f "$DIST/_e2e-home.html" "$DIST/_e2e-detail.html" "$DIST/solutions"' EXIT

HOME_TITLE="$("$CHROME" --headless=new --disable-gpu --no-sandbox --virtual-time-budget=25000 \
  --dump-dom "$LITE/_e2e-home.html" 2>/dev/null | grep -o '<title>[^<]*</title>' | head -1)"
case "$HOME_TITLE" in
  *'HOME|link:true|title:true|desc:true'*) pass "首页目录：标题、一句话与详情链接都在" ;;
  *) fail "首页目录不对：$HOME_TITLE" ;;
esac

DETAIL_TITLE="$("$CHROME" --headless=new --disable-gpu --no-sandbox --virtual-time-budget=30000 \
  --dump-dom "$LITE/_e2e-detail.html" 2>/dev/null | grep -o '<title>[^<]*</title>' | head -1)"
case "$DETAIL_TITLE" in
  *'DETAIL|h2:true|h1:true|crit:true|btn:0|input:0'*)
    pass "详情页：四段、验收清单在，且不摆表单" ;;
  *) fail "详情页不对：$DETAIL_TITLE" ;;
esac

exit 0
