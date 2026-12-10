#!/usr/bin/env bash
# 场景 05 · 浏览器里认领（依赖 01 的 token、02 的方案清单）
#
# 前面几个场景都在 curl 层，这一场景补最后一格：浏览器里真人点「认领这个方案」。
# 用同一份 token 注入 localStorage 进登录态，让页面自己点按钮，再看两处结果：
#   1. 页面变成「已认领」
#   2. provider 的落盘记录里多出这条认领
# 另跑一遍未登录访客，断言只给「登录后认领」——未登录就能认领才是 bug。
#
# 无 chrome 时跳过（不算失败）：渲染这一步在 CI 里常常没有浏览器。
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/assert.sh"
source "$HERE/lib/stack.sh"

LITE="http://127.0.0.1:$E2E_LITE_PORT"
TOKEN="$(cat "$E2E_WORK/token" 2>/dev/null || true)"
if [ -z "$TOKEN" ]; then
  echo "缺前置产物（token）——先跑 01" >&2
  exit 2
fi

# 挑一个「还没认领」的方案：03 已经认领过 solutions[0]，页面会直接显示已认领，
# 没有按钮可点；全都认领过就跳过，不把「已经认领」当成失败。
SLUG="$(python3 - "$E2E_WORK/solutions.json" "$TOKEN" "$E2E_PROV_PORT" << 'PY'
import json, sys, urllib.request
solutions = [s["name"] for s in json.load(open(sys.argv[1]))["solutions"]]
req = urllib.request.Request(f"http://127.0.0.1:{sys.argv[3]}/claims",
                             headers={"Authorization": f"Bearer {sys.argv[2]}"})
try:
    with urllib.request.urlopen(req, timeout=10) as resp:
        claimed = {c["solution"] for c in json.load(resp).get("claims", [])}
except Exception:
    claimed = set()
print(next((s for s in solutions if s not in claimed), ""))
PY
)"
if [ -z "$SLUG" ]; then
  echo "  SKIP  方案都已被认领，没有可点的按钮"
  exit 0
fi

CHROME=""
for candidate in google-chrome chromium chromium-browser; do
  if command -v "$candidate" > /dev/null 2>&1; then CHROME="$candidate"; break; fi
done
if [ -z "$CHROME" ]; then
  echo "  SKIP  未装 chrome，浏览器场景跳过"
  exit 0
fi

echo "── 05 浏览器认领（$SLUG）"

lite_serve

DIST="$QTCONSULT_ROOT/src/lite/dist"
cat > "$DIST/_e2e-click.html" << HTML
<!doctype html><meta charset="utf-8"><title>pending</title>
<script>localStorage.setItem('quanttide-auth-jwt', '$TOKEN')</script>
<iframe id="f" src="/solutions/$SLUG" style="width:1200px;height:2000px"></iframe>
<script>
const f = document.getElementById('f')
f.onload = () => setTimeout(() => {
  const d = f.contentDocument
  const text = d.body.innerText
  const seen = (text.match(/认领这个方案|登录后认领|已认领/) || ['无按钮'])[0]
  const inputs = [...d.querySelectorAll('input[type=text], input:not([type])')]
  inputs.forEach((el, i) => {
    const setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set
    setter.call(el, 'e2e 企业 ' + i)
    el.dispatchEvent(new Event('input', { bubbles: true }))
  })
  const btn = [...d.querySelectorAll('button')].find(b => b.textContent.includes('认领这个方案'))
  if (!btn) { document.title = 'NO_BUTTON | ' + seen; return }
  btn.click()
  setTimeout(() => {
    const after = f.contentDocument.body.innerText
    document.title = (after.includes('已认领') ? 'CLAIMED' : 'NOT_CLAIMED') + ' | 点前:' + seen
  }, 3000)
}, 4000)
</script>
HTML
cat > "$DIST/_e2e-anon.html" << HTML
<!doctype html><meta charset="utf-8"><title>pending</title>
<iframe id="f" src="/solutions/$SLUG" style="width:1200px;height:2000px"></iframe>
<script>
document.getElementById('f').onload = () => setTimeout(() => {
  const d = document.getElementById('f').contentDocument
  const text = d.body.innerText
  const seen = (text.match(/认领这个方案|登录后认领|已认领/) || ['无按钮'])[0]
  const claimable = [...d.querySelectorAll('button')].some(b => b.textContent.includes('认领这个方案'))
  document.title = 'ANON:' + seen + '|可认领:' + claimable
}, 4000)
</script>
HTML
trap 'rm -f "$DIST/_e2e-click.html" "$DIST/_e2e-anon.html"' EXIT

TITLE="$("$CHROME" --headless=new --disable-gpu --no-sandbox --virtual-time-budget=30000 \
  --dump-dom "$LITE/_e2e-click.html" 2>/dev/null | grep -o '<title>[^<]*</title>' | head -1)"
case "$TITLE" in
  *CLAIMED*"点前:认领这个方案"*) pass "浏览器点「认领这个方案」→ 页面变「已认领」" ;;
  *) fail "点击没把页面切到已认领：$TITLE" ;;
esac

if python3 - "$E2E_WORK/store/solution/claims" "$SLUG" << 'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
rows = list(root.rglob(f"{sys.argv[2]}.json")) if root.exists() else []
sys.exit(0 if rows else 1)
PY
then
  pass "provider 落盘记录里多出 $SLUG"
else
  fail "provider 落盘记录里没有 $SLUG（前端可能只是改了界面）"
fi

ANON="$("$CHROME" --headless=new --disable-gpu --no-sandbox --virtual-time-budget=25000 \
  --dump-dom "$LITE/_e2e-anon.html" 2>/dev/null | grep -o '<title>[^<]*</title>' | head -1)"
case "$ANON" in
  *"登录后认领"*"可认领:false"*) pass "未登录访客只给登录入口，没有认领按钮" ;;
  *) fail "未登录访客的按钮状态不对：$ANON" ;;
esac

exit 0
