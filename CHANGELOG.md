# Changelog

## [Unreleased]

### 新增

- `tests/`：端到端测试目录，与 qtclass 同构（`run-e2e.sh` + `lib/{stack,assert}.sh` + `tools/{gateway,static}` + 五个场景）。场景验真身份云 → 真 provider → 真落盘的完整链路：注册取 sub、契约匿名可读且不带产品、认领 401/假 token/201/幂等不覆盖产品/管理面鉴权、判定 401 与未认领 404、复核改判翻转结论并留两条痕迹、重启后仍在、浏览器里点认领与未登录入口。本地栈端口 18290/18280/18281/18296

### 新增

- 复核改判接口 `PUT /admin/claims/{owner}/{solution}/acceptance`（写令牌守卫）：顾问复核不覆盖企业自判，判定追加留痕
- Studio 整体重写为「认领台账 + 验收复核」两块：删除旧看板实现（工作区 / 四阶段任务卡 / bloc 状态机 / 本地缓存 / 内置 fixture），数据一律来自 provider


### 新增

- 方案契约进 provider：`GET /solutions`、`GET /solutions/{slug}`、`PUT /solutions/{slug}`（写走令牌守卫），契约落 `<prefix>/solution/<slug>.json`，样例在 `assets/fixtures/solutions/` 打底——改验收标准不再需要发 Lite
- 判定追加留痕：`Claim.History` 记每次判定原文，`marks` 只记当前结论，改判不覆盖历史
- `GET /claims/all`（令牌守卫）：全部认领的管理面视图，供 Studio 台账
- Lite 方案页改为读 provider 契约（`services/solutions.ts` + `SolutionsProvider`），删除仓内写死的方案数据；认领表单改为填本企业三个产品

### 新增

- Provider 认领接口三支：`GET /claims`（我的认领与验收判定）、`POST /claims`（认领方案，幂等，产品组合不被覆盖）、`PUT /claims/{solution}/acceptance`（落一条验收结论）；身份走身份云回查，认领人与判定人由服务端回填，记录落 `<prefix>/claims/<owner>/<solution>.json`，file 与 oss 两种驱动同布局
- 身份上游接入：`QTCONSULT_API_BASE_URL` 派生 `qtcloud-auth`，依赖 `quanttide-auth-toolkit/packages/go` 的 `pkg/identity`；身份云故障按上游故障报 502，不自行放行
- Lite 认领与判定：`services/claims.ts` + `ClaimProvider` 单一落点，首页「已认领」徽标、详情页认领与逐条判定、新增「我的」页；登录走 `react-quanttide-auth`

### 新增

- Lite 方案详情按「目标 / 步骤 / 验收标准」三段重组：咨询交付从「方案说明书」转向「可验收的结果」——目标说交付效果、步骤是部署方案的步骤、验收标准可逐条勾选且全勾标「可交付」；注入脚本先走线上网页，MCP 未开工前的临时口径

### 变更

- Provider 由 Python FastAPI 全量重写为 Go：`cmd/server` + `internal/{api,auth,config,middleware,model,store,version}`，接口路径与响应形状保持不变（工作区、项目、任务卡）
- 卡片模型改为扁平任务：`Project{id,name,title,tasks}`，阶段由 `type`（clarify / research / decide / execute）区分；`lists` 四列表与样例数据、Studio 早已脱节，随之取消
- 写接口按卡 id 操作：`PUT /workspaces/{wid}/projects/{pid}/cards/{cid}` 局部更新，只覆盖提交的字段
- 存储驱动保留 `local` / `s3` 两个取值，对象键仍为 `<前缀>/<工作区>/<项目>.json`，已有桶数据直接可读

### 新增

- `GET /healthz`、优雅关闭、`slog` 日志（`QTCONSULT_LOG_LEVEL` / `QTCONSULT_LOG_FORMAT`）、CORS 中间件
- Provider Go 测试 28 个：model / store（file、oss）/ auth / config / api

### 移除

- `src/provider/app/`、`src/provider/tests/`、`src/provider/pyproject.toml`、`src/provider/uv.lock`
- `lists/{name}` 读取与 `POST /cards?list_name=` 写入：扁平任务模型下没有列表层

## [0.2.0] - 2026-05-08

### 新增
- Provider Workspace 模型与二级路由体系：`GET /workspaces`、`GET /workspaces/{wid}/projects/{pid}` 及 CRUD
- Studio workspace 选择界面：启动时列出工作区，展开后选择项目进入看板
- 认证机制支持 token scope（`{wid}:{secret}` 格式），跨 workspace 写操作返回 403
- Provider 启动时自动扫描 `assets/fixtures/workspace*/` 加载全量项目
- Provider 启动自动检测并迁移旧格式数据（`data/project1.json` → `data/workspace1/project1.json`）
- 迁移脚本 `scripts/migrate_to_workspace.py`
- `QTCONSULT_WORKSPACE_ID` 环境变量支持锁定单一 workspace
- 测试覆盖：旧路由 404、多 workspace 隔离、LocalStorage list 方法、token scope

### 变更
- Storage 路径从 `<data_dir>/{pid}.json` 改为 `<data_dir>/{wid}/{pid}.json`
- Studio 缓存键从 `qtconsult:{pid}` 改为 `qtconsult:{wid}:{pid}`，移除硬编码编译参数
- `ProviderService` API 调用增加 workspaceId/projectId 路径参数
- `pyproject.toml` 补齐 `fastapi`、`pydantic`、`uvicorn` 依赖

### 修复
- Provider `FIXTURE_PATH` 指向已删除的 `projects/` 目录（损坏路径）
- Flutter `act_column` 头部 Row 溢出

### 发布
- provider/v0.2.0
- studio/v0.2.0

## [0.1.0] - 2026-05-08

### Changed
- Provider S3-compatible configuration completed for Aliyun OSS endpoints and `platform/` archive prefix usage.
- Studio is wired to provider API with provider-first loading, local cache, and bundled fixture fallback.
- Board data read/write path now aligns on the unified project model for `provider/v0.1.0`, `studio/v0.1.0`, and `v0.1.0`.

## [0.0.4] - 2026-05-07

### 变更
- CI: upload_oss.py 替换为 aliyun CLI
- Studio 缓存路径改为环境变量 `QTCONSULT_STUDIO_CACHE_PATH`
- 加宽执行列（Act）宽度
- Provider 测试重写：结构化断言、认证/校验测试

### 修复
- 隐藏洞察卡片上游 ID 显示
- 修复 env var 名不匹配导致缓存加载失败
- Flutter 模型 Card 改名为 BoardCard 避免与 Material 冲突

### 发布
- provider/v0.0.3
- studio/v0.0.3

## [0.0.3] - 2026-05-07

### 新增
- Studio 本地缓存（CacheService）：废除静态 JSON 加载，支持离线调试
- Provider 数据持久化（app.storage）：写操作自动保存，重启不丢失
- 端到端测试：根目录 `tests/test_e2e.py` + `pyproject.toml` uv 配置
- OSS 存储设计方案文档

### 变更
- Flutter 模型统一为 BoardCard，对齐 fixtures 结构
- Provider Pydantic 模型加 extra='allow' 支持自定义字段，新增 CardPatch 部分更新
- PMD 项目计划重构为迭代

### 发布
- provider/v0.0.2：Storage 集成完成
- studio/v0.0.2：客户端改造完成

## [0.0.2] - 2026-05-07

### 新增
- Terraform 部署配置：阿里云 OSS + CDN 一键部署
- Python OSS 上传脚本：Flutter Web 构建产物自动发布
- FastAPI 后端服务（provider）：CRUD API、统一卡片模型、存储层抽象
- 领域模型需求分析文档：统一卡片 schema（title, description, category, types, tags, upstream）
- 样例数据：`assets/fixtures/project.json`

### 变更
- 重构 terraform 配置至 `manifests/terraform/`
- 重写技术架构文档为看板概念的需求分析文档

## [0.0.1] - 2026-05-06

### 新增
- 交互设计文档（IxD）：横向四栏 OODA 布局
- 数据需求文档（DRD）：四层数据模型定义
- 咨询服务看板原型：OODA 循环可视化
- Flutter Studio 客户端：四栏看板桌面应用
- Linux 构建与运行脚本
- 演示视频自动录制脚本
