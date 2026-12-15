# qtconsult-provider

qtconsult 的数据面：看板（工作区 / 项目 / 任务卡）、认领与实施反馈的读写，Go 标准库单二进制，容器部署到阿里云 FC。方案契约由 qtcloud-consult 数据面承载，本服务以五动词 id 寻址的裸 JSON 契约（与数据面同形）对外转给它。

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
| GET | `/solutions` | 方案契约列表（裸数组，可带 `parent`，转 qtcloud-consult 数据面） | 否 |
| POST | `/solutions` | 新建方案契约（id 可省由数据面生成，Bearer 透传数据面） | 是 |
| GET | `/solutions/{id}` | 单个方案契约（按 id 定位） | 否 |
| PUT | `/solutions/{id}` | 整条替换方案契约（id 以路径为准，Bearer 透传数据面） | 是 |
| DELETE | `/solutions/{id}` | 删除方案契约（Bearer 透传数据面） | 是 |
| GET | `/claims` | 当前登录人认领的方案（含验收判定） | 身份云 |
| POST | `/claims` | 认领一个方案，带本企业接入的三个产品（幂等） | 身份云 |
| PUT | `/claims/{solution}/acceptance` | 给一条验收标准落结论（谁、什么时候由服务端盖章） | 身份云 |

方案契约的事实源是 qtcloud-consult 数据面（六个字段，UUID 定键）；本服务的 `/solutions` 对外提供同形的五动词 id 寻址裸 JSON 契约：`Resolve` / `Create` / `Update` / `Delete` 都走标准库 `quanttide-consult-toolkit` 的 Go 包，请求经 `internal/solutionrepo` 转给数据面，写操作把调用方 Bearer 原样透传，由数据面回查身份云。本服务不再存方案对象，也不再持有方案桶写权限。判定是追加式的——`marks` 记当前结论，`history` 留每次判定的原文，「谁在什么时候判的」改判也不冲掉。

认领接口的凭据不是写令牌，而是身份云的 Bearer：provider 拿它回查 `qtcloud-auth/userinfo`，认领人与判定人由服务端回填，客户端不传用户 id。认领记录落在 `<prefix>/solution/claims/<owner>/<solution>.json`，同一人同一方案只留一条——重复认领返回既有记录，产品组合不被后来的请求覆盖。

卡片是扁平任务模型：阶段用 `type` 区分（`clarify` / `research` / `decide` / `execute`），各阶段业务字段不同，未识别的字段原样保留，读写往返不丢。错误响应统一 `{"error":{"code","message"}}`。

## 数据出处

**事实源：OSS 桶 `<数据桶>`，按业务域分组**（对象键 = 本地目录相对路径，两侧同构）：

```
oss://<数据桶>/
├── board/      <workspace>/<project>.json                       交付看板（工作区 / 项目 / 任务卡）
├── solution/   claims/<owner>/<solution>.json                   方案认领与验收判定
└── feedback/   <id>.json                                        实施反馈
```

方案契约不在本桶，读写经 `/solutions` 转给 qtcloud-consult 数据面；旧桶里的 `solution/<name>.json` 不再读取。

- 数据不进二进制、不进镜像：改数据 = 传 OSS，不发版
- 生产一律走 `QTCONSULT_STORAGE=s3`（桶名由 `QTCONSULT_S3_BUCKET` 给）；`local` 只用于开发与测试，容器盘随实例回收即失，启动时会打警告
- 分组成型之前的老键 `<prefix>/<workspace>/<project>.json` 仍可读，写入一律落新键——桶里已有对象不用搬家
- 读失败回 500 / 503，不把「读不到」伪装成空数据

```bash
# 开发：本地目录直读，改文件立即生效
QTCONSULT_STORAGE=local QTCONSULT_DATA_DIR=data go run ./cmd/server

# 生产：对象存储 + 令牌
QTCONSULT_STORAGE=s3 \
QTCONSULT_S3_BUCKET=<数据桶> \
QTCONSULT_S3_PREFIX=platform \
go run ./cmd/server
```

## 结构

```
cmd/server/main.go        装配：config → 日志 → store → 样例与存储预热 → 路由 → 优雅关闭
internal/config           默认值 + 环境变量覆盖
internal/store            Store 接口 + Config{Driver,Path} + file / oss 两种驱动
internal/model            Project / Task / Workspace；方案名额外规矩
internal/solutionrepo     方案数据面的 HTTP 仓储（实现标准库 SolutionRepository Port）
internal/api              路由与处理函数（/solutions 五动词契约）、启动预热、旧数据迁移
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
go run ./cmd/server
```

## 配置

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `QTCONSULT_ADDR` | 监听地址 | `:8080` |
| `QTCONSULT_WORKSPACE_ID` | 只对外暴露该工作区 | `""` |
| `QTCONSULT_STORAGE` | 存储驱动：`local` / `s3` | `local` |
| `QTCONSULT_DATA_DIR` | `local` 驱动的数据目录 | `data` |
| `QTCONSULT_FIXTURES_DIR` | 启动时导入的样例目录 | `../../assets/fixtures` |
| `QTCONSULT_S3_BUCKET` | `s3` 驱动的桶名 | `""` |
| `QTCONSULT_S3_PREFIX` | 对象键前缀（`platform/` 与归档布局对齐） | `""` |
| `QTCONSULT_S3_ENDPOINT_URL` | OSS 地域端点 | `https://oss-cn-hangzhou.aliyuncs.com` |
| `QTCONSULT_S3_ACCESS_KEY_ID` / `_SECRET_ACCESS_KEY` | 显式凭证；空则取 `OSS_ACCESS_KEY_ID` / FC 角色注入 | `""` |
| `QTCONSULT_API_BASE_URL` | API 网关基址（派生身份云与默认数据面） | `https://api.quanttide.com` |
| `QTCONSULT_SOLUTIONS_BASE_URL` | 方案数据面基址（qtcloud-consult）；空则派生 `<API_BASE_URL>/qtcloud-consult` | 派生 |
| `QTCONSULT_LOG_LEVEL` / `QTCONSULT_LOG_FORMAT` | 日志级别与格式（`text` / `json`） | `info` / `text` |

存储键：`local` 为 `<数据目录>/<工作区>/<项目>.json`，`s3` 为 `<前缀>/<工作区>/<项目>.json`，两边同构。

## 令牌

- `Bearer <secret>`：全局令牌，可写任意工作区
- `Bearer <workspace>:<secret>`：范围令牌，写其他工作区返回 403

## 验证

```bash
go build ./... && go vet ./... && go test ./...
```

## 发布

发布流水线是 `.github/workflows/deploy-provider.yml`：推送 `provider/v*` 标签（如 `provider/v0.4.1`）触发，先跑质量门禁（`go vet ./...`、`go test ./...`，红了就停），再构建镜像并推送。

所需 GitHub secrets（org 级，缺一不可）：

- `ALIYUN_ACCESS_KEY_ID` / `ALIYUN_ACCESS_KEY_SECRET`：RAM 用户 AccessKey（terraform 用）
- `ALIYUN_ACR_REGISTRY` / `ALIYUN_ACR_USERNAME` / `ALIYUN_ACR_PASSWORD`：ACR 固定凭证（docker login）
- `DOCKERHUB_USERNAME` / `DOCKERHUB_PASSWORD`：Docker Hub 凭证

镜像发布要点：

- 镜像 tag 由标签推导：`TAG="${GITHUB_REF_NAME#provider/}"`，`provider/v0.4.1` → `v0.4.1`，另推一份 `latest`
- 双通道推送 Docker Hub + 阿里云 ACR（命名空间 `quanttide`，仓名 `qtconsult-provider`）：FC 中国区拉不到 Docker Hub 镜像，部署固定走 ACR；Docker Hub 留作对外分发
- `provenance: false`、`sbom: false` 必须关：attestation manifest 平台是 unknown/unknown，FC 3.0 镜像优化器会拒绝（`ImageOptimizingFailed`）
- 前置条件：ACR 仓库 `quanttide/qtconsult-provider` 需由主账号先创建，CI 的 RAM 用户没有 ACR 管理权限

版本号住在 `internal/version`（`Version`），线上 `GET /version` 返回 `{"version":"<版本号>"}` 可查。

deploy 段本轮是注释占位：`manifests/terraform` 只声明了 OSS 桶、ACL 与 DNS，没有 FC 函数也没有 API 网关资源，直接 apply 会空跑或报错；待 terraform 补齐后接上，接法照 qtcloud-product 的 deploy-provider.yml。

## 历史

- 2026-05-08 `provider/v0.2.0`：Workspace 模型与二级路由（Python FastAPI）
- FastAPI → Go 全量重写：接口路径与数据形状保持不变，卡片的阶段字段由 `lists` 四列表改为扁平 `tasks` + `type`，与 Studio 和样例数据对齐
