# shellcheck shell=bash
# 端到端测试的「栈控」（场景脚本与 run-e2e.sh 共用）：起停身份云 / 网关代理 / provider / lite 静态站，以及端口与等待。
#
# 设计约定：
#   - 所有状态都落文件（$E2E_WORK/pids/*.pid、$E2E_WORK/logs/*.log），因此任意场景脚本
#     可以在自己的进程里 source 本文件后停/起某一层，不必和编排脚本共享内存。
#   - 端口被占用直接报错退出，不"就着"已有进程跑：否则断言会打到上一次残留的进程上，
#     结果看着是绿的，其实测的不是刚构建的东西。
#
# 环境变量（编排脚本会导出，单跑某场景时也可自己给）：
#   E2E_WORK         工作目录（产物、日志、token、store 都在这里）
#   E2E_AUTH_PORT    身份云端口，默认 18290
#   E2E_GW_PORT      本地网关端口，默认 18280
#   E2E_PROV_PORT    provider 端口，默认 18281
#   E2E_DATA_PORT    方案数据面端口，默认 18282
#   E2E_LITE_PORT    lite 静态站端口，默认 18296
#   QTCLOUD_AUTH_SRC 身份云 provider 源码目录（默认按单仓路径推断）
#   QTCLOUD_CONSULT_SRC qtcloud-consult provider 源码目录（默认取同级仓 apps/qtcloud-consult）

TESTS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QTCONSULT_ROOT="$(cd "$TESTS_ROOT/.." && pwd)"

: "${E2E_WORK:?E2E_WORK 未设置——请通过 tests/run-e2e.sh 运行，或自行导出工作目录}"
: "${E2E_AUTH_PORT:=18290}"
: "${E2E_GW_PORT:=18280}"
: "${E2E_PROV_PORT:=18281}"
: "${E2E_DATA_PORT:=18282}"
: "${E2E_LITE_PORT:=18296}"

export E2E_WORK TESTS_ROOT QTCONSULT_ROOT
export E2E_AUTH_PORT E2E_GW_PORT E2E_PROV_PORT E2E_DATA_PORT E2E_LITE_PORT

mkdir -p "$E2E_WORK/pids" "$E2E_WORK/logs" "$E2E_WORK/bin"

# ── 端口 ──

port_in_use() {
  ss -ltn 2>/dev/null | awk '{print $4}' | grep -qE "[:.]$1\$"
}

require_free_port() {
  local port="$1" who="$2"
  if port_in_use "$port"; then
    echo "端口 $port 已被占用（$who）。可能有上次没停的进程——先停掉再跑：" >&2
    echo "  ss -ltnp | grep :$port" >&2
    exit 1
  fi
}

# wait_http 只认「连得上」：不看状态码，因为 /userinfo 这类端点在无凭据时本就是 401
wait_http() {
  local url="$1" tries="${2:-60}" code
  for _ in $(seq 1 "$tries"); do
    code="$(curl -s --noproxy '*' -m 2 -o /dev/null -w '%{http_code}' "$url" 2>/dev/null || true)"
    if [ -n "$code" ] && [ "$code" != "000" ]; then return 0; fi
    sleep 0.5
  done
  return 1
}

# ── 身份云 ──

auth_src() {
  if [ -n "${QTCLOUD_AUTH_SRC:-}" ]; then
    echo "$QTCLOUD_AUTH_SRC"; return
  fi
  # 单仓路径：<root>/domains/quanttide-auth/apps/qtcloud-auth/src/provider
  # qtconsult 在 <root>/defaults/quanttide-tech/apps/qtconsult，故上溯四级
  echo "$QTCONSULT_ROOT/../../../../domains/quanttide-auth/apps/qtcloud-auth/src/provider"
}

auth_build() {
  local src; src="$(auth_src)"
  if [ ! -f "$src/go.mod" ]; then
    echo "找不到身份云源码：$src" >&2
    echo "用 QTCLOUD_AUTH_SRC=/path/to/qtcloud-auth/src/provider 指定。" >&2
    echo "为什么必须真身份云：认领记录的人由身份云回填，桩替不掉这件事。" >&2
    exit 1
  fi
  (cd "$src" && go build -o "$E2E_WORK/bin/qtcloud-auth" ./cmd/server)
}

auth_start() {
  require_free_port "$E2E_AUTH_PORT" 身份云
  local pem="$E2E_WORK/auth-key.pem"
  if [ ! -f "$pem" ]; then
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$pem" 2>/dev/null
  fi
  local key; key="$(base64 -w0 "$pem")"

  DB_SQLITE_DSN=:memory: \
  LISTEN_ADDR="127.0.0.1:$E2E_AUTH_PORT" \
  JWT_PRIVATE_KEY="$key" \
  ADMIN_PASSWORD="${E2E_ADMIN_PASSWORD:-admin123}" \
  nohup "$E2E_WORK/bin/qtcloud-auth" > "$E2E_WORK/logs/auth.log" 2>&1 &
  echo $! > "$E2E_WORK/pids/auth.pid"

  if ! wait_http "http://127.0.0.1:$E2E_AUTH_PORT/userinfo"; then
    echo "身份云没起来，日志：$E2E_WORK/logs/auth.log" >&2
    tail -5 "$E2E_WORK/logs/auth.log" >&2 || true
    exit 1
  fi
}

# ── 本地网关（/qtcloud-auth 前缀映射）──

gateway_build() {
  (cd "$TESTS_ROOT/tools" && go build -o "$E2E_WORK/bin/gateway" ./gateway)
}

gateway_start() {
  require_free_port "$E2E_GW_PORT" 本地网关
  nohup "$E2E_WORK/bin/gateway" \
    -listen "127.0.0.1:$E2E_GW_PORT" \
    -auth "http://127.0.0.1:$E2E_AUTH_PORT" \
    > "$E2E_WORK/logs/gateway.log" 2>&1 &
  echo $! > "$E2E_WORK/pids/gateway.pid"
  sleep 0.5
  if ! curl -s --noproxy '*' -m 2 -o /dev/null "http://127.0.0.1:$E2E_GW_PORT/qtcloud-auth/userinfo"; then
    echo "网关没起来，日志：$E2E_WORK/logs/gateway.log" >&2
    exit 1
  fi
}

# ── 方案数据面（qtcloud-consult provider）──

dataplane_src() {
	if [ -n "${QTCLOUD_CONSULT_SRC:-}" ]; then
		echo "$QTCLOUD_CONSULT_SRC"; return
	fi
	echo "$QTCONSULT_ROOT/../qtcloud-consult/src/provider"
}

dataplane_build() {
	local src; src="$(dataplane_src)"
	if [ ! -f "$src/go.mod" ]; then
		echo "找不到 qtcloud-consult provider 源码：$src" >&2
		echo "用 QTCLOUD_CONSULT_SRC=/path/to/qtcloud-consult/src/provider 指定。" >&2
		echo "为什么必须真数据面：provider 的 /solutions 经它读写方案。" >&2
		exit 1
	fi
	(cd "$src" && go build -o "$E2E_WORK/bin/qtcloud-consult-provider" ./cmd/server)
}

dataplane_seed() {
	mkdir -p "$E2E_WORK/dataplane"
	python3 - "$QTCONSULT_ROOT/assets/fixtures/solutions" "$E2E_WORK/dataplane/solutions.json" << 'PY'
import json, pathlib, sys, uuid
src = pathlib.Path(sys.argv[1])
rows = []
for path in sorted(src.glob("*.json")):
    sol = json.loads(path.read_text(encoding="utf-8"))
    sol["id"] = str(uuid.uuid5(uuid.NAMESPACE_URL, "qtconsult-e2e/" + sol["name"]))
    rows.append(sol)
pathlib.Path(sys.argv[2]).write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")
PY
}

dataplane_start() {
	require_free_port "$E2E_DATA_PORT" qtcloud-consult-数据面
	dataplane_seed
	QTCLOUD_CONSULT_ADDR="127.0.0.1:$E2E_DATA_PORT" \
	QTCLOUD_CONSULT_API_BASE_URL="http://127.0.0.1:$E2E_GW_PORT" \
	QTCLOUD_CONSULT_STORE_DRIVER=file \
	QTCLOUD_CONSULT_STORE_PATH="$E2E_WORK/dataplane/solutions.json" \
	nohup "$E2E_WORK/bin/qtcloud-consult-provider" > "$E2E_WORK/logs/dataplane.log" 2>&1 &
	echo $! > "$E2E_WORK/pids/dataplane.pid"

	if ! wait_http "http://127.0.0.1:$E2E_DATA_PORT/healthz"; then
		echo "方案数据面没起来，日志：$E2E_WORK/logs/dataplane.log" >&2
		tail -5 "$E2E_WORK/logs/dataplane.log" >&2 || true
		exit 1
	fi
}

# ── provider ──

provider_build() {
	(cd "$QTCONSULT_ROOT/src/provider" && go build -o "$E2E_WORK/bin/qtconsult-provider" ./cmd/server)
}

provider_start() {
	require_free_port "$E2E_PROV_PORT" qtconsult-provider
	mkdir -p "$E2E_WORK/store"
	QTCONSULT_ADDR="127.0.0.1:$E2E_PROV_PORT" \
	QTCONSULT_API_BASE_URL="http://127.0.0.1:$E2E_GW_PORT" \
	QTCONSULT_SOLUTIONS_BASE_URL="http://127.0.0.1:$E2E_DATA_PORT" \
	QTCONSULT_STORAGE=local \
	QTCONSULT_DATA_DIR="$E2E_WORK/store" \
	QTCONSULT_FIXTURES_DIR="$QTCONSULT_ROOT/assets/fixtures" \
	nohup "$E2E_WORK/bin/qtconsult-provider" > "$E2E_WORK/logs/provider.log" 2>&1 &
	echo $! > "$E2E_WORK/pids/provider.pid"

  if ! wait_http "http://127.0.0.1:$E2E_PROV_PORT/healthz"; then
    echo "provider 没起来，日志：$E2E_WORK/logs/provider.log" >&2
    tail -5 "$E2E_WORK/logs/provider.log" >&2 || true
    exit 1
  fi
}

provider_stop() {
  local pidfile="$E2E_WORK/pids/provider.pid"
  [ -f "$pidfile" ] || return 0
  local pid; pid="$(cat "$pidfile")"
  kill "$pid" 2>/dev/null || true
  for _ in $(seq 1 40); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
  done
  kill -9 "$pid" 2>/dev/null || true
  rm -f "$pidfile"
}

provider_restart() {
  provider_stop
  provider_start
}

# ── lite 静态站 ──

lite_build() {
  local lite="$QTCONSULT_ROOT/src/lite"
  if [ ! -d "$lite/node_modules" ]; then
    (cd "$lite" && npm ci > "$E2E_WORK/logs/npm-ci.log" 2>&1)
  fi
  (cd "$lite" && \
    QTCLOUD_CONSULT_PROVIDER_URL="http://127.0.0.1:$E2E_LITE_PORT" \
    npm run build > "$E2E_WORK/logs/lite-build.log" 2>&1)
}

lite_serve() {
  require_free_port "$E2E_LITE_PORT" lite 静态站
  (cd "$TESTS_ROOT/tools" && go build -o "$E2E_WORK/bin/static" ./static)
  nohup "$E2E_WORK/bin/static" \
    -listen "127.0.0.1:$E2E_LITE_PORT" \
    -dir "$QTCONSULT_ROOT/src/lite/dist" \
    > "$E2E_WORK/logs/static.log" 2>&1 &
  echo $! > "$E2E_WORK/pids/static.pid"
  if ! wait_http "http://127.0.0.1:$E2E_LITE_PORT/"; then
    echo "lite 静态站没起来，日志：$E2E_WORK/logs/static.log" >&2
    exit 1
  fi
}

# ── 停全部 ──

stack_stop() {
  	for name in static provider dataplane gateway auth; do
    local pidfile="$E2E_WORK/pids/$name.pid"
    [ -f "$pidfile" ] || continue
    local pid; pid="$(cat "$pidfile")"
    kill "$pid" 2>/dev/null || true
    sleep 0.2
    kill -9 "$pid" 2>/dev/null || true
    rm -f "$pidfile"
  done
}

stack_status() {
  	for name in auth gateway dataplane provider static; do
    local pidfile="$E2E_WORK/pids/$name.pid"
    if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
      echo "$name: 在跑（pid $(cat "$pidfile")）"
    else
      echo "$name: 未运行"
    fi
  done
}

# 作为 CLI 用：bash lib/stack.sh provider-restart
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  cmd="${1:-}"
  case "$cmd" in
    provider-restart) provider_restart ;;
    provider-stop) provider_stop ;;
    provider-start) provider_start ;;
    stop) stack_stop ;;
    status) stack_status ;;
    *)
      echo "用法：$0 {provider-restart|provider-stop|provider-start|stop|status}" >&2
      exit 2
      ;;
  esac
fi
