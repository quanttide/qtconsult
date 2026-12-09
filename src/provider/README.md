# qtconsult-provider

qtconsult 的看板数据面：工作区 / 项目 / 任务卡三层的读写，Go 标准库单二进制，容器部署到阿里云 FC。

## 接口

| 方法 | 路径 | 说明 | 鉴权 |
|------|------|------|------|
| GET | `/healthz` | 健康检查 | 否 |
| GET | `/workspaces` | 工作区列表（含 `project_ids`） | 否 |
| GET | `/workspaces/{wid}` | 单个工作区 | 否 |
| GET | `/workspaces/{wid}/projects` | 工作区下的项目 | 否 |
| GET | `/workspaces/{wid}/projects/{pid}` | 看板全量数据（`id` / `name` / `title` / `tasks`） | 否 |
| GET | `/workspaces/{wid}/projects/{pid}/cards/{cid}` | 单张任务卡 | 否 |
| POST | `/workspaces/{wid}/projects/{pid}/cards` | 新建任务卡，阶段由 `type` 决定 | 是 |
| PUT | `/workspaces/{wid}/projects/{pid}/cards/{cid}` | 局部更新任务卡，只覆盖提交的字段 | 是 |
| DELETE | `/workspaces/{wid}/projects/{pid}/cards/{cid}` | 删除任务卡 | 是 |
| GET | `/solutions` | 方案契约列表（目标 / 步骤 / 验收标准） | 否 |
| GET | `/solutions/{slug}` | 单个方案契约 | 否 |
| PUT | `/solutions/{slug}` | 写入方案契约（整体覆盖） | 是 |
| GET | `/claims` | 当前登录人认领的方案（含验收判定） | 身份云 |
| GET | `/claims/all` | 全部认领（管理面，Studio 台账） | 是 |
| POST | `/claims` | 认领一个方案，带本企业接入的三个产品（幂等） | 身份云 |
| PUT | `/claims/{solution}/acceptance` | 给一条验收标准落结论（谁、什么时候由服务端盖章） | 身份云 |
| PUT | `/admin/claims/{owner}/{solution}/acceptance` | 顾问复核改判，判定追加留痕 | 是 |

验收标准住在 `<prefix>/solution/<slug>.json`：改标准 = 传 OSS 或 `PUT /solutions/{slug}`，Lite 不发版。判定是追加式的——`marks` 记当前结论，`history` 留每次判定的原文，「谁在什么时候判的」改判也不冲掉。

认领接口的凭据不是写令牌，而是身份云的 Bearer：provider 拿它回查 `qtcloud-auth/userinfo`，认领人与判定人由服务端回填，客户端不传用户 id。认领记录落在 `<prefix>/claims/<owner>/<solution>.json`，同一人同一方案只留一条——重复认领返回既有记录，产品组合不被后来的请求覆盖。

卡片是扁平任务模型：阶段用 `type` 区分（`clarify` / `research` / `decide` / `execute`），各阶段业务字段不同，未识别的字段原样保留，读写往返不丢。错误响应统一 `{"error":{"code","message"}}`。

## 数据出处

**事实源：OSS 桶 `qtconsult-provider`，按业务域分组**（对象键 = 本地目录相对路径，两侧同构）：

```
oss://qtconsult-provider/
├── board/      <workspace>/<project>.json                       交付看板（工作区 / 项目 / 任务卡）
└── solution/   <slug>.json                                      方案契约（目标/步骤/验收标准）
                claims/<owner>/<solution>.json                   方案认领与验收判定
```

- 数据不进二进制、不进镜像：改数据 = 传 OSS，不发版
- 生产一律走 `QTCONSULT_STORAGE=s3`（桶名默认 `qtconsult-provider`）；`local` 只用于开发与测试，容器盘随实例回收即失，启动时会打警告
- 分组成型之前的老键 `<prefix>/<workspace>/<project>.json` 仍可读，写入一律落新键——桶里已有对象不用搬家
- 读失败回 500 / 503，不把「读不到」伪装成空数据

```bash
# 开发：本地目录直读，改文件立即生效
QTCONSULT_STORAGE=local QTCONSULT_DATA_DIR=data go run ./cmd/server

# 生产：对象存储 + 令牌
QTCONSULT_STORAGE=s3 \
QTCONSULT_S3_BUCKET=qtconsult-provider \
QTCONSULT_S3_PREFIX=platform \
QTCONSULT_API_TOKEN=<令牌> \
go run ./cmd/server
```

## 结构

```
cmd/server/main.go        装配：config → 日志 → store → 样例与存储预热 → 路由 → 优雅关闭
internal/config           默认值 + 环境变量覆盖
internal/store            Store 接口 + Config{Driver,Path} + file / oss 两种驱动
internal/model            Project / Task / Workspace
internal/api              路由与处理函数、启动预热、旧数据迁移
internal/auth             写操作 Bearer 令牌与工作区范围
internal/middleware       CORS
internal/version          构建版本号
```

## 运行

```bash
# 本地：数据落 data/，样例从 ../../assets/fixtures 导入
cd src/provider && go run ./cmd/server

# 开发时只锁一个工作区
QTCONSULT_WORKSPACE_ID=workspace1 go run ./cmd/server

# 生产形态：对象存储驱动 + 令牌
QTCONSULT_STORAGE=s3 \
QTCONSULT_S3_BUCKET=<桶名> \
QTCONSULT_S3_PREFIX=platform \
QTCONSULT_API_TOKEN=<令牌> \
go run ./cmd/server
```

## 配置

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `QTCONSULT_ADDR` | 监听地址 | `:8080` |
| `QTCONSULT_API_TOKEN` | 写操作令牌；空表示不鉴权 | `""` |
| `QTCONSULT_WORKSPACE_ID` | 只对外暴露该工作区 | `""` |
| `QTCONSULT_STORAGE` | 存储驱动：`local` / `s3` | `local` |
| `QTCONSULT_DATA_DIR` | `local` 驱动的数据目录 | `data` |
| `QTCONSULT_FIXTURES_DIR` | 启动时导入的样例目录 | `../../assets/fixtures` |
| `QTCONSULT_S3_BUCKET` | `s3` 驱动的桶名 | `""` |
| `QTCONSULT_S3_PREFIX` | 对象键前缀（`platform/` 与归档布局对齐） | `""` |
| `QTCONSULT_S3_ENDPOINT_URL` | OSS 地域端点 | `https://oss-cn-hangzhou.aliyuncs.com` |
| `QTCONSULT_S3_ACCESS_KEY_ID` / `_SECRET_ACCESS_KEY` | 显式凭证；空则取 `OSS_ACCESS_KEY_ID` / FC 角色注入 | `""` |
| `QTCONSULT_LOG_LEVEL` / `QTCONSULT_LOG_FORMAT` | 日志级别与格式（`text` / `json`） | `info` / `text` |

存储键：`local` 为 `<数据目录>/<工作区>/<项目>.json`，`s3` 为 `<前缀>/<工作区>/<项目>.json`，两边同构。

## 令牌

- `Bearer <secret>`：全局令牌，可写任意工作区
- `Bearer <workspace>:<secret>`：范围令牌，写其他工作区返回 403

## 验证

```bash
go build ./... && go vet ./... && go test ./...
```

## 历史

- 2026-05-08 `provider/v0.2.0`：Workspace 模型与二级路由（Python FastAPI）
- FastAPI → Go 全量重写：接口路径与数据形状保持不变，卡片的阶段字段由 `lists` 四列表改为扁平 `tasks` + `type`，与 Studio 和样例数据对齐
