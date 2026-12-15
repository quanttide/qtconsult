# tests

qtconsult 仓的测试。按「验什么」分三层，越往下越慢、越接近真实：

| 位置 | 层 | 跑法 |
|------|----|------|
| `src/provider/**/*_test.go` | 单元 | `cd src/provider && go test ./...` |
| `src/lite/**/*.test.tsx` | 单元 / 组件 | `cd src/lite && npm test` |
| `src/studio/test/**/*_test.dart` | 单元 / 组件 | `cd src/studio && flutter test` |
| `tests/0*.sh` | 端到端（场景） | `./tests/run-e2e.sh` |

## 端到端场景

每个场景一个脚本，只验一件事的完整链路：真身份云 → 真数据面 → 真 provider → 真落盘 → 真浏览器。场景之间有前后依赖，靠工作目录里的产物衔接，不靠内存。

```bash
./tests/run-e2e.sh                 # 全部场景
./tests/run-e2e.sh --list          # 看场景与依赖
./tests/run-e2e.sh --only 01,03    # 只跑指定场景（前置产物自己保证）
./tests/run-e2e.sh --keep          # 失败排查用：保留工作目录与在跑的栈
```

| 场景 | 验什么 | 依赖 | 产出（`$E2E_WORK` 下） |
|------|--------|------|------------------------|
| `01-register.sh` | 注册拿真 RS256 token → 用它取 `/userinfo` 得 `sub`；无凭据 401 | 无 | `token`、`subject`、`username` |
| `02-solutions.sh` | 方案契约匿名可读（provider 转数据面，裸数组 id 寻址）；标题/描述/正文齐备、正文含需求/意图/方案/验收四段、验收条目非空不重复、契约不带产品；按 id 单取一致、未知 id 404 | 无 | `solutions.json`、`criteria.json` |
| `03-claim.sh` | 无凭据 401 且不落记录 / 假 token 401 / 真 token 201 且 owner 由身份云回填 / 重复认领 200 幂等不覆盖产品 / 名单 / 管理面鉴权 / 判定 401 与未认领 404 / 判定带留痕 | `01`、`02` | store 里的记录 |
| `04-review.sh` | 认领人改判 200 且当前结论翻转、请求体塞 `by` 不生效 / 留痕两条顺序不乱 / 管理面改判入口已下线 404 / 重启 provider 后仍在（验落盘） | `01`、`03` | — |
| `05-lite-render.sh` | 浏览器里看真实构建的方案站：首页目录一行标题加描述且链到详情、详情四段与验收清单首条在、不摆按钮与输入框（只读回归） | `02` | — |
| `06-solution-write.sh` | 方案五动词写删（POST 新建 / PUT 替换 / DELETE 删除，id 寻址，Bearer 透传）：无凭据/假 token 401、缺字段 400、id 不一致 400、删除 200 且 GET 404、重复删 404、样例方案不受影响 | `01` | 数据面里的临时方案（用完即删） |

依赖是**数据依赖**：`03` 要 `01` 的真 token 和 `02` 的契约与标准 id；`05` 只要 `02` 的方案清单，验只读渲染；`06` 只要 `01` 的真 token，写自己的临时方案、不碰样例。单跑一个场景前先把它的前置跑过（或用 `--only 01,02,03`），缺前置会明确报「缺前置产物」而不是跑出奇怪结果。

依赖工具：`go`、`node`/`npm`、`openssl`、`curl`、`python3`；**身份云源码**（默认按单仓路径推断 `domains/quanttide-auth/apps/qtcloud-auth/src/provider`，可用 `QTCLOUD_AUTH_SRC` 指定）；**qtcloud-consult provider 源码**（默认取同级仓 `../qtcloud-consult/src/provider`，可用 `QTCLOUD_CONSULT_SRC` 指定）；浏览器场景需要 `google-chrome`/`chromium`，缺了跳过不算失败。

## 栈拓扑

```
lite（静态站 :18296）
   │  GET /solutions、POST /claims、PUT /claims/{name}/acceptance（Bearer）
   ▼
provider（:18281）── 身份核对 ──► 本地网关（:18280）── /qtcloud-auth/* ──► 身份云（:18290, SQLite 内存）
   │                                 ▲
   │ /solutions 五动词契约转数据面       │ 数据面写操作回查身份云
   ▼                                 │
数据面（qtcloud-consult provider :18282）── 方案落 $E2E_WORK/dataplane/solutions.json
   │
   └─ provider 的看板与认领落 $E2E_WORK/store/{board,solution}/（与桶内布局同构）
```

端口默认 `18290`（身份云）、`18280`（本地网关）、`18281`（provider）、`18282`（方案数据面）、`18296`（lite 静态站），可用 `E2E_*_PORT` 覆盖。**端口被占用直接报错停下**，不会"就着"已有进程跑——否则断言会打到上次残留的进程上，结果看着是绿的，测的却不是刚构建的东西。

- `tools/gateway`：补线上云 API 网关那段 `/qtcloud-auth` 前缀映射。provider 的上游基址是 `<API_BASE>/qtcloud-auth`，少了这层，本地地址口径就跟线上不一致；它顺带处理 CORS 预检。
- `tools/static`：给 lite 产物用的静态站（SPA 回退 `index.html`），不依赖 `node_modules` 里的 vite preview。
- `lib/stack.sh`：栈控（起停身份云 / 网关 / 数据面 / provider / 静态站、端口检查、等待）；状态全落文件，所以 `04` 能在自己进程里重启 provider。数据面启动前把 `assets/fixtures/solutions/` 转成六字段数组写入数据面文件，作为样例方案。
- `lib/assert.sh`：`pass`/`fail` 计数与状态码、响应体断言。

## 设计取舍

- **不桩替身份云**：认领记录的 `owner` 与判定的 `by` 由 provider 回查身份云得到，桩替不掉这两件事。
- **断言取实际返回值**：方案条数、name、验收条目都从 `/solutions` 现读，契约改了测试不用跟着改。
- **状态落文件**：每个场景是独立进程，token、pid、日志都在 `$E2E_WORK`，因此 `--only` 单跑也能读到上次的产物。
- **反例也断言**：401 不只查状态码，还查「没落记录」；未登录不只查文案，还查「没有认领按钮」。
- **幂等要查产品组合**：重复认领返回既有记录时，另外断言请求里带的新产品没覆盖原来的三个。

## 运行前提

端到端跑的是 `QTCONSULT_STORAGE=local` + `QTCONSULT_FIXTURES_DIR=assets/fixtures` 的本形态；生产是 OSS 桶 `qtconsult-provider`，两者键布局同构（见 `src/provider/README.md` 的数据出处一节），所以这里验的键路径对桶里同样成立。
