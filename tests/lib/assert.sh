# shellcheck shell=bash
# 断言小工具：PASS/FAIL 计数写进 $E2E_WORK/counters/*，场景脚本各自进程运行也能汇总。

ASSERT_DIR="${E2E_WORK:?E2E_WORK 未设置}/counters"
mkdir -p "$ASSERT_DIR"

_pass_n() { echo $(( $(cat "$ASSERT_DIR/pass" 2>/dev/null || echo 0) + 1 )) > "$ASSERT_DIR/pass"; }
_fail_n() { echo $(( $(cat "$ASSERT_DIR/fail" 2>/dev/null || echo 0) + 1 )) > "$ASSERT_DIR/fail"; }

pass() { _pass_n; echo "  PASS  $1"; }
fail() { _fail_n; echo "  FAIL  $1"; }

# need <条件描述> <命令…>：命令成功即 PASS，失败即 FAIL
need() {
  local desc="$1"; shift
  if "$@" > /dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi
}

# expect_status <期望状态码> <说明> <curl 参数…>
# 例：expect_status 401 "无凭据被拒" -X POST "$BASE/enroll" -d '{"cohortId":"x"}'
expect_status() {
  local want="$1" desc="$2"; shift 2
  local code
  code="$(curl -s --noproxy '*' -m 20 -o /tmp/e2e-body.$$ -w '%{http_code}' "$@" || true)"
  if [ "$code" = "$want" ]; then
    pass "$desc（$code）"
  else
    fail "$desc：期望 $want，实得 $code；响应 $(head -c 200 /tmp/e2e-body.$$ 2>/dev/null)"
  fi
  LAST_BODY="$(cat /tmp/e2e-body.$$ 2>/dev/null || true)"
  rm -f /tmp/e2e-body.$$
}

# expect_body <子串> <说明>：对上一次 expect_status 的响应体做包含断言
expect_body() {
  local needle="$1" desc="$2"
  if printf '%s' "${LAST_BODY:-}" | grep -qF -- "$needle"; then
    pass "$desc"
  else
    fail "$desc：响应里没有「$needle」；实得 $(printf '%s' "${LAST_BODY:-}" | head -c 200)"
  fi
}

# json_get <文件> <python 表达式，d 为解析后的对象>
json_get() {
  python3 - "$1" "$2" << 'PY'
import json, sys
d = json.load(open(sys.argv[1]))
print(eval(sys.argv[2]))
PY
}

assert_file() {
  local path="$1" desc="$2"
  if [ -f "$path" ]; then pass "$desc"; else fail "$desc：文件不存在 $path"; fi
}

assert_counters_clean() {
  local failed; failed="$(cat "$ASSERT_DIR/fail" 2>/dev/null || echo 0)"
  [ "$failed" = "0" ]
}
