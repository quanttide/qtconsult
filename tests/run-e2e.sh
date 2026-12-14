#!/usr/bin/env bash
# qtconsult 端到端编排：起栈 → 按顺序跑场景 → 汇总 → 收尾（除非 --keep）。
#
# 用法：
#   ./tests/run-e2e.sh                 # 跑全部场景
#   ./tests/run-e2e.sh --only 01,03    # 只跑指定场景（前置产物自己保证）
#   ./tests/run-e2e.sh --list          # 列场景与依赖
#   ./tests/run-e2e.sh --keep          # 保留工作目录与栈，便于排查
#
# 场景之间靠 $E2E_WORK 里的产物衔接（token、subject、契约、store 目录），不靠内存：
# 单跑某个场景时也能读到上一次留下的东西。详见 tests/README.md。
#
# 依赖：go、node/npm、openssl、curl、python3；身份云源码（QTCLOUD_AUTH_SRC 可指定）；
#      浏览器场景需要 chrome，缺了会跳过而不是失败。
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
export QTCONSULT_ROOT="$(cd "$HERE/.." && pwd)"

SCENARIOS=(
  "01-register.sh|注册与身份自证|无"
  "02-solutions.sh|方案契约（匿名可读、结构完整）|无"
  "03-claim.sh|认领：401/假 token/201/幂等/名单/管理面鉴权|01,02"
  "04-review.sh|认领人改判留痕、管理面已下线、重启后仍在|01,03"
  "05-lite-render.sh|浏览器里渲染方案站：目录行/四段详情/验收清单/不摆表单|02"
  "06-solution-write.sh|方案契约写与删：401/写入/name 校验/删除/重复删/样例无恙|01"
)

KEEP=false
ONLY=""

list_scenarios() {
  printf '%-24s %-46s %s\n' "场景" "内容" "依赖"
  for row in "${SCENARIOS[@]}"; do
    IFS='|' read -r name desc deps <<< "$row"
    printf '%-24s %-46s %s\n' "$name" "$desc" "$deps"
  done
}

while [ $# -gt 0 ]; do
  case "$1" in
    --only) ONLY="${2:-}"; shift 2 ;;
    --keep) KEEP=true; shift ;;
    --list) list_scenarios; exit 0 ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "未知参数：$1（--list 看场景）" >&2; exit 2 ;;
  esac
done

export E2E_WORK="${E2E_WORK:-$(mktemp -d -t qtconsult-e2e-XXXXXX)}"
mkdir -p "$E2E_WORK/pids" "$E2E_WORK/logs" "$E2E_WORK/bin" "$E2E_WORK/counters"
rm -f "$E2E_WORK/counters/pass" "$E2E_WORK/counters/fail"

# shellcheck source=./lib/stack.sh
source "$HERE/lib/stack.sh"

cleanup() {
  if [ "$KEEP" = true ]; then
    echo ""
    echo "栈与工作目录保留：$E2E_WORK"
    stack_status
  else
    stack_stop
    rm -rf "$E2E_WORK"
  fi
}
trap cleanup EXIT

wanted() {
  [ -z "$ONLY" ] && return 0
  case ",$ONLY," in *",$1,"*) return 0 ;; esac
  case ",$ONLY," in *",${1%%-*},"*) return 0 ;; esac
  return 1
}

echo "工作目录：$E2E_WORK"
echo ""
echo "── 起栈"
echo "  构建身份云…"; auth_build
echo "  构建网关与静态站…"; gateway_build
echo "  构建方案数据面…"; dataplane_build
echo "  构建 provider…"; provider_build
auth_start;  echo "  身份云   :$E2E_AUTH_PORT"
gateway_start; echo "  网关     :$E2E_GW_PORT（/qtcloud-auth → 身份云）"
dataplane_start; echo "  数据面   :$E2E_DATA_PORT（qtcloud-consult provider）"
provider_start; echo "  provider :$E2E_PROV_PORT（上游 = 网关，方案数据面 = :$E2E_DATA_PORT）"

# lite 只在浏览器场景里构建与起站，省一次 npm build
if wanted "05-lite-render.sh"; then
  echo "  构建 lite…"; lite_build
fi

FAILED_SCENARIOS=()
for row in "${SCENARIOS[@]}"; do
  IFS='|' read -r name desc deps <<< "$row"
  wanted "$name" || continue
  echo ""
  if ! bash "$HERE/$name"; then
    FAILED_SCENARIOS+=("$name")
  fi
done

PASS_N="$(cat "$E2E_WORK/counters/pass" 2>/dev/null || echo 0)"
FAIL_N="$(cat "$E2E_WORK/counters/fail" 2>/dev/null || echo 0)"
echo ""
echo "── 结果"
echo "  PASS $PASS_N  FAIL $FAIL_N  场景 ${#SCENARIOS[@]} 个（本次跑 $( [ -z "$ONLY" ] && echo 全部 || echo "$ONLY" )）"
if [ "${#FAILED_SCENARIOS[@]}" -gt 0 ]; then
  echo "  失败的场景：${FAILED_SCENARIOS[*]}"
  echo "  日志：$E2E_WORK/logs/"
  KEEP=true
  exit 1
fi
[ "$FAIL_N" = "0" ] || { KEEP=true; exit 1; }
echo "  端到端链路通过"
