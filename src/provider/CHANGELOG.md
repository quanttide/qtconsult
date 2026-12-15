# Changelog

## [Unreleased]

## [0.5.0-alpha.3] - 2026-12-15

### 变更（破坏性）

- `/solutions` 从旧兼容壳（name 寻址、四字段、信封响应、四动词）换成与 qtcloud-consult 数据面同形的五动词 id 寻址裸 JSON 契约：`GET /solutions?parent=` 裸数组、`POST /solutions`（201，id 可省）、`GET /solutions/{id}`、`PUT /solutions/{id}`、`DELETE /solutions/{id}`；写操作仍过登录守卫并把 Bearer 透传给数据面，领域校验复用标准库 Go 包，保留「name 不能与认领目录重名」规矩。qtconsult-cli 改调自己的 provider 后走这套契约。
- 版本升到 `0.5.0-alpha.3`。

## [0.5.0-alpha.2] - 2026-12-14

### 变更

- 标准库 `quanttide-consult-toolkit` Go 包从 `v0.1.0-rc.1` 升到正式版 `v0.1.1`；身份库 `quanttide-auth-toolkit` Go 包从 `v0.1.0-alpha.2` 升到正式版 `v0.1.0`

## [0.5.0-alpha.1] - 2026-12-14

### 新增

- `DELETE /solutions/{name}` 路由（登录守卫）：删掉一个方案契约，返回 `{"deleted": name}`，未知 name 404；只删契约对象，认领与反馈是独立记录不动。`Store` 接口补 `DeleteSolution`（file 删文件，oss 先探测再 `DeleteObject`），样例方案冷启动仍会被种子补回
- 实施反馈资源：`POST /feedbacks` 提交（关联方案、企业、实际效果、成果文档链接、问题反馈；提交人与提交时间由服务端按身份云盖章）、`GET /feedbacks?solution=` 列表、`GET /feedbacks/{id}` 详情；`Store` 接口与 file/oss 两个实现同步补齐，一条反馈一个对象、按 id 定键
- `GET /version` 路由：返回 `{"version":"<internal/version.Version>"}`，线上可查构建版本
- 发布流水线 `.github/workflows/deploy-provider.yml`：`provider/v*` 标签触发，先跑质量门禁（`go vet` / `go test`）再构建推送镜像（Docker Hub + ACR 双通道）；deploy 段待 terraform 补 FC 函数与 API 网关资源后接上

### 变更

- 方案契约改为兼容壳：`/solutions` 四支保留旧四字段与 name 寻址，内部改用 `quanttide-consult-toolkit` Go 包的 `Resolve` / `Create` / `Update` / `Delete`，经 `internal/solutionrepo` 转给 qtcloud-consult 数据面；写操作把调用方 Bearer 透传给数据面，provider 不再存方案对象、不再持有方案桶写权限（删 `internal/store/solutionstore.go`、本地方案种子与 `Store` 方案读写方法）；新增 `QTCONSULT_SOLUTIONS_BASE_URL`（空则派生 `<API_BASE_URL>/qtcloud-consult`）
- 方案契约模型改用 `quanttide-consult-toolkit` Go 包（`v0.1.0-rc.1`）的 `Solution` 与领域/应用操作，provider 只在工具包校验外多一条「name 不能与认领目录重名」

### 移除

- 编译产物 `src/provider/qtconsult-server` 移出版本库（`git rm --cached`，`.gitignore` 忽略；本地文件保留）

## [0.4.0] - 2026-12-10

### 变更

- 方案契约改为四字段：`name`（原名 slug）、`title`（原名 name）、`description`（原名 summary）、`content`（markdown 正文，含需求、意图、方案、验收四段）；校验改为 name / title / content 必填
- 路由改 `GET /solutions/{name}`、`PUT /solutions/{name}`；桶内对象键仍 `<prefix>/solution/<name>.json`，seed 按文件名回填 `name`

## [0.3.2] - 2026-12-10

### 修复

- 内部版本号补齐：`internal/version` 未随 provider/v0.3.1 发布更新，构建产物自称 0.3.0；本次起版本号随发布同步

## [0.3.1] - 2026-12-09

收口共享写令牌。

### 移除

- 删除共享写令牌：`QTCONSULT_API_TOKEN` / `internal/auth.Guard` / 作用域令牌全部删除。写操作（卡片增删改、方案契约写入）改为要求身份云登录凭据，判定只有认领人自己能写（`PUT /claims/{solution}/acceptance` 早就是身份云鉴权）
- 删除 `GET /claims/all`（管理员台账）与 `PUT /admin/claims/{owner}/{solution}/acceptance`（管理员复核）：判定归认领人，另设一套令牌复核等于把判定权复制一份


## [0.3.0] - 2026-12-09

正式版（同 0.3.0-beta.1，无功能变更）。

### 新增

- 方案认领接口三支：`GET /claims`（我的认领与判定）、`POST /claims`（认领方案，幂等，产品组合不被覆盖）、`PUT /claims/{solution}/acceptance`（落一条验收结论）；身份拿 Bearer 回查 `qtcloud-auth/userinfo`，认领人与判定人由服务端回填
- 方案契约三支：`GET /solutions`、`GET /solutions/{slug}`、`PUT /solutions/{slug}`（写走令牌守卫），契约落 `<prefix>/solution/<slug>.json`，样例 `assets/fixtures/solutions/` 打底
- 管理面两支：`GET /claims/all`（全部认领台账）、`PUT /admin/claims/{owner}/{solution}/acceptance`（顾问复核改判，判定追加留痕）
- 判定追加留痕：`Claim.History` 记每次判定原文，`marks` 只记当前结论，改判不覆盖

### 变更

- 存储按业务域分组，对齐 qtclass provider 惯例：桶 `<数据桶>`，键 `<prefix>/board/<workspace>/<project>.json`（看板）与 `<prefix>/solution/claims/<owner>/<solution>.json`（认领）；`QTCONSULT_S3_BUCKET` 默认改 `<数据桶>`
- 老键 `<prefix>/<workspace>/<project>.json` 仍可读，写入一律落新键，桶里已有对象不用搬家
- `local` 驱动启动时打警告（容器盘随实例回收即失），README 补「数据出处」节：桶布局、ossutil 用法、生产形态


### Changed

- FastAPI → Go 全量重写：目录改为 `cmd/server` + `internal/{api,auth,config,middleware,model,store,version}`，删除 `app/`、`tests/` 与 `pyproject.toml`
- 卡片模型改为扁平任务：`Project{id,name,title,tasks}`，阶段由卡上的 `type`（clarify / research / decide / execute）决定；原来的 `lists` 四列表与 fixtures、Studio 已经脱节，随之取消
- 写接口改为按卡 id 操作：`POST/PUT/DELETE /workspaces/{wid}/projects/{pid}/cards[/{cid}]`；`PUT` 局部更新，只覆盖提交的字段
- 存储驱动改名：`local` / `s3` 值不变，`Store` 接口改为项目级 `Load / Save / ListWorkspaces / ListProjects`，本地写盘先写临时文件再改名
- 错误响应统一为 `{"error":{"code","message"}}`

### Added

- `GET /healthz` 健康检查
- 优雅关闭（SIGINT / SIGTERM，10 秒超时）与 `slog` 日志（`QTCONSULT_LOG_LEVEL` / `QTCONSULT_LOG_FORMAT`）
- CORS 中间件（回显 Origin、允许 Authorization、`OPTIONS` 204）
- `internal/version` 版本号
- Go 测试：model / store / ossstore / auth / config / api 六组

### Removed

- `GET /workspaces/{wid}/projects/{pid}/lists/{name}` 与 `POST /cards?list_name=`：扁平任务模型下没有列表层
- `QTCONSULT_S3_REGION` / `QTCONSULT_S3_ADDRESSING_STYLE`：改用 OSS 原生端点与 SDK，地域由 endpoint 表达

## [0.2.0] - 2026-05-08

### Added
- Workspace model and routes: `GET /workspaces`, `GET /workspaces/{wid}/projects/{pid}`, scoped CRUD.
- Token scope authentication (`{wid}:{secret}`), cross-workspace write returns 403.
- `QTCONSULT_WORKSPACE_ID` for locking Provider to a single workspace.
- Fixture auto-scan: loads all `assets/fixtures/workspace*/project*.json` on startup.
- Legacy data migration: `data/project1.json` → `data/workspace1/project1.json`.
- 64 tests across unit and integration modes (79% line coverage).

### Changed
- Storage path from `<data_dir>/{pid}.json` to `<data_dir>/{wid}/{pid}.json`.
- All API paths now include workspace ID.
- Tests split into unit (TestClient, default) and integration (real uvicorn, `QTCONSULT_TEST_MODE=integration`).

## [0.1.0] - 2026-05-08

### Changed
- S3Storage supports S3-compatible endpoint, region, addressing style, and explicit access key configuration.
- Missing S3 objects are mapped to `FileNotFoundError`, allowing provider startup to seed from fixtures.
- Added S3 prefix, read/write, and missing-object tests while keeping local mode independent from boto3 imports.

## [0.0.3] - 2026-05-07

### 变更
- 重写测试：结构化断言、新增认证测试（无/错/正确 token）、校验测试（422）

## [0.0.2] - 2026-05-07

### 变更
- 集成 `app.storage`：写操作持久化到文件，重启不丢失
- Pydantic 模型加 `extra='allow'` 保留自定义字段
- 新增 `CardPatch` 模型支持部分更新
- `date` 字段改为 `str | CardDate | None` 兼容字符串和对象格式
- `types` 字段改为 `str | None` 对齐 fixtures
- 移除观察列子列表，扁平化为单层

### 修复
- 测试覆盖认证（无/错/正确 token）和校验（缺失字段 422）

## [0.0.1] - 2026-05-07

### 新增
- FastAPI 后端服务，基于看板卡片模型的 CRUD API
- 数据模型：统一卡片 schema（title, description, category, types, tags, date, assignee, upstream）
- 存储层抽象：支持本地文件系统（LocalStorage）和 S3（S3Storage）
- Token 鉴权：通过 `QTCONSULT_API_TOKEN` 环境变量控制
- 配置中心：集中管理 storage、data_dir、s3 等配置
- 单元测试：覆盖增查改删全流程
- 样例数据：`assets/fixtures/project.json`
