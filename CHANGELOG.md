# Changelog
## [Unreleased]

### 新增

- Studio Engagement 详情页重构为工作上下文：顶部当前工作由 `WorkItem` 投影生成（当前任务、责任人、截止、完成条件、唯一主操作），工作记录与方案依据退为支撑信息；同一实施按身份切换，FDE 执行当前任务、方案作者在反馈提交后评估实施反馈、管理者只读查看进展；阶段条只做进度，阶段推进收进底部「阶段管理」管理操作
- Studio 工作空间与交互模型：`WorkItem` 从领域事实投影生成，按工作关系分区（待我处理 / 等待他人 / 待认领），风险作为独立维度做标记、筛选与排序；左侧一级导航只放工作关系分区并带数量与紧急提示，「登记新方案」与当前身份沉到底部，「暂无待办」退为待我处理页次要区；方案相关动作融入工作项，不再有独立方案管理页
- Studio 重写为简化版 Engagement 工作台：详情页只保留阶段推进、步骤勾选、交付物挂载、验收与实施反馈五件事，带阶段硬门槛与必填校验；数据暂用内存样例，去掉登录、认领、咨询团队与独立反馈页
- Studio 对齐实验室原型 v0.2：方案状态机（草稿 → 待评审 → 已上架，可下架/重上架/废弃）、来源必填、版本只增不改与发布新版本；Engagement 增加立项锁定的方案版本，详情可跳转方案；方案详情聚合在用项目与实施反馈；方案动作融入工作空间，不设独立方案管理页
- 新增 `scripts/migrate_solutions.py` 与 `tests/test_migrate_solutions.py`：把旧 provider `/solutions` 的方案迁到 qtcloud-consult 数据面——从端点或本地导出目录读取（跳过 `claims/`），逐条 `POST` 新数据面由服务端发 UUID，落 `legacy_name → id` 映射文件并回读逐字段对账；支持 `--dry-run` 与幂等重跑，冲突在写入前中止。

### 变更

- **provider `/solutions` 换成五动词 id 寻址契约（`0.5.0-alpha.3`）**：旧 name 寻址四字段信封壳退役，改成与 qtcloud-consult 数据面同形的 `GET /solutions`（裸数组）/ `POST /solutions` / `GET|PUT|DELETE /solutions/{id}`；写操作仍过登录守卫并透传 Bearer 到数据面；e2e 02/03/04/05/06 与文档同步
- **qtconsult-cli 解除对 qtcloud-consult-cli 的依赖（`0.1.0-alpha.4`）**：HTTP 仓储改用 toolkit `quanttide-consult` 0.1.2 的 `http` feature，默认 provider 改为自己的 provider `https://api.quanttide.com/qtconsult`，环境变量改名 `QTCONSULT_PROVIDER_URL` / `QTCONSULT_AUTH_URL`（共享凭据路径 `QTCLOUD_CREDENTIALS` 不变）
- **qtconsult-cli 发布到 crates.io**：`src/cli/Cargo.toml` 补 `description` / `license` / `repository` 发布元数据，`release-cli.yml` 接入 publish job（凭据 `CRATES_API_TOKEN`，支持 `workflow_dispatch` 补跑）；已发 `0.1.0-alpha.3`，预发布版安装需显式 `--version`
- **`qtconsult-cli` 对 `qtcloud-consult-cli` 的依赖从 git pin 改为 crates.io 版本依赖 `0.1.0`**：依赖必须走 crate、禁止 git 依赖；`qtcloud-consult-cli` 随 `cli/v0.1.0` 发布到 crates.io（release-cli.yml 新增 publish job，凭据 `CRATES_API_TOKEN`），`Cargo.lock` 同步切到 registry 源
- **Lite 统一手机版顶栏与底栏**：参考 lite.class.quanttide.com，顶栏 appBar 居中标题 + 详情返回 + 右侧登录/头像，底栏白底蓝激活；卡片与登录样式对齐
- **Lite 顶部改居中标题「量潮咨询」**：删掉方案页大标题与说明文字、「我的」页标题与说明
- **Lite 修复本地 dev 基址注入**：`vite.config.ts` 的 `injectEnv` 去掉 `apply: 'build'`，本地 dev 也注入数据面与身份云基址
- **Lite 改底部双导航与卡片**：按 qtcloud-consult-lite 的结构，方案页公开看卡片清单与详情，「我的」页才走身份云登录；重新接入 `quanttide-auth` / `react-quanttide-auth` 0.1.1，部署注入 `QTCONSULT_AUTH_BASE_URL`
- **qtconsult Studio 方案模型接入标准库 `quanttide_consult`（0.1.0）**：删本地 `Solution` / `SolutionStatus` / `SolutionVersion` 与方案状态机、版本、步骤清单，方案统一用六字段契约（`id` / `name` / `parent` / `title` / `description` / `content`）；登记表单按契约字段并用 `validateForCreate` 校验，台账生成 UUID；方案详情展示正文与 `criteria` 提取的验收标准；Engagement 去掉 `solutionVersion`，方案作者改由显式指派维护；旧 `quanttide_tech` 依赖移除。依赖暂以 `hosted: https://pub.dev` 解析（国内镜像尚未同步 0.1.0）
- **provider 生产收口**：网关补 `/feedbacks`、`/feedbacks/{id}` 三条路由并发布，实现反馈三端点线上可用；函数角色从 `AliyunOSSFullAccess` 收到自定义策略（读桶，只写 `board/`、`solution/claims/`、`feedback/` 前缀），`QTCONSULT_SOLUTIONS_BASE_URL` 显式配置到 qtcloud-consult 数据面
- **provider 的 `/solutions` 改为兼容壳**：保留旧 name 寻址、四字段与信封响应，内部改用标准库 `quanttide-consult-toolkit` Go 包（0.1.0-rc.1）的 `Resolve` / `Create` / `Update` / `Delete`，经新增的 `internal/solutionrepo` 转给 qtcloud-consult 数据面；写操作把调用方 Bearer 透传给数据面，provider 不再存方案对象、不再持有方案桶写权限（删本地方案存储与种子，新增 `QTCONSULT_SOLUTIONS_BASE_URL`，空则按 `QTCONSULT_API_BASE_URL` 派生）；e2e 栈新增方案数据面（:18282）并从旧 fixtures 播种，全量 48 断言通过
- **方案消费端切到 qtcloud-consult 数据面**：Lite / Site 改读 `QTCLOUD_CONSULT_PROVIDER_URL` 的裸数组 `GET /solutions`；Studio 拆出 `solutionsUrl` 独立基址（方案走数据面，认领/反馈/看板仍留原 provider）；部署工作流、环境变量与文档同步
- **`qtconsult` 消费标准库 `serde` 与 `cli` feature（`quanttide-consult` 0.1.0）**：删本地命令树、执行编排、渲染、校验与报文 DTO，`lib.rs` 只留全局参数、凭据与 `solution` 入口；qtcloud-consult 依赖同步到最新提交
- **`qtconsult solution` 改走 qtcloud-consult 数据面并接入标准库**：显式依赖 `quanttide-consult` 与 `qtcloud-consult` 的库（`HttpSolutionRepository`），删本地 HTTP 实现与错误类型；补 lib target（`qtconsult`），命令树移到 `src/lib.rs`；`solution` 补齐 `create`、`update` 文件入参从 `-f` 改为位置参数（破坏性变更），配置改为 `--provider` / `--auth` 与 `QTCLOUD_CONSULT_PROVIDER_URL` / `QTCLOUD_CONSULT_AUTH_URL`（默认指向 qtcloud-consult 数据面与身份云），凭据优先 `QTCONSULT_TOKEN`，其次读身份云共享登录状态 `~/.config/quanttide/credentials.json`（`QTCLOUD_CREDENTIALS` 可改路径，与 `qtcloud-consult` 命令行共用），再退回 `QTCONSULT_USERNAME`/`QTCONSULT_PASSWORD`；四个转换命令不变
- 新增 `src/cli/`：Rust 命令行工具 `qtconsult`，requirement / research / decision / execution 四子命令对应介绍页的四阶段作业流，读 Markdown 经 `quanttide-agent` 调 DeepSeek 转 JSON；随附 README、ROADMAP、CHANGELOG 与 `docs/dev-guide/cli.md`（四阶段对应、一次转换的路径、字段契约改三处、不带状态的取舍、命名与看板 `TaskTypes` 的冲突、发布与安装）。已发 `cli/v0.1.0-alpha.1`（预发布），安装走 `cargo install --git … --tag cli/v0.1.0-alpha.1 qtconsult-cli`，实测装得上、跑得通
- 文档站上线 `https://docs.consult.quanttide.com`：桶 `<docs桶>`（公共读 + 静态网站托管 + 子目录首页）、CDN 域名 + acme.sh 单域名证书 + DNS CNAME，发布工作流 `deploy-docs.yml` 与 qtcloud-data 的只差桶名与域名；配置与踩坑记进 `docs/dev-guide/docs.md`
- `docs/CHANGELOG.md` 立段：文档站按 `docs/*` tag 发版
- docs/ 新增两块：`user-guide/`（三个入口、读一个方案、认领与验收，按代码现状写：工作台只读我的认领，认领与判定只开接口）与 `api-references/`（端点清单、契约与认领记录结构、错误码、看板端点未上网关）；站点目录分「介绍 / 用户指南 / API参考 / 开发者指南」
- docs/ 按量潮云产品的文档站惯例重整：MyST 站点（`docs/myst.yml` + `book-theme`），首屏 `index.md` 只做目录；`docs/index.md` → `intro/index.md`（产品定位与用户旅程），`dev-guide.md` → `dev-guide/README.md`，`deployment.md` → `dev-guide/deployment.md`，与 `dev-guide/roadmap.md` 同层
- Lite 取消认领表单与登录（连带「我的」页、认领/判定交互全删），改成只读方案文档站：首页目录 + 方案页；验收标准由勾选框改列清单。排版重整：正文 16px / 行高 1.95 / 列宽 600px，节标题与正文同号加粗、上方细线分段，去掉路由编号与状态徽标
- 四端改用 `quanttide-tech-toolkit` 的 `ConsultSolution`，本仓不再各存一份契约形状：provider 走 Go 模块 `packages/go@v0.1.0`（`model.Solution` 变类型别名，provider 只在工具包校验外多一条「name 不能与认领目录重名」）；Lite / Site 走 npm `quanttide-tech@^0.1.0`（类型与验收标准提取都取包里的）；Studio 走 git 依赖（`packages/dart`，pin 到 commit）
- `docs/dev-guide/deployment.md` 按 scope 分解：函数计算配置与 API 网关路由并入 `provider.md`，CDN 与缓存并入 `studio.md`，新增 `lite.md`、`site.md`、`docs.md` 三页；`deployment.md` 只留跨端拓扑与待补，dev-guide 目录、API 参考与用户指南里的路径引用同步更新
- cli 新增 `solution` 子命令：从对接 qtconsult provider `/solutions` 迁到 qtcloud-consult 数据面，接入标准库 `quanttide-consult` 与 `qtcloud-consult` 的库（`HttpSolutionRepository`）；五动词、位置参数文件、`--provider` / `--auth` 配置与标准库错误语义与 `qtcloud-consult` 一致
- 方案契约补删除接口：provider 加 `DELETE /solutions/{name}`（登录守卫，返回 `{"deleted": name}`，只删契约对象，认领与反馈不动），CLI `solution` 命令面定为 `list / get / update / delete`；增删查改回环经本地栈与生产环境都验过
- 方案契约写删链路收口到生产：网关补 `DELETE /qtconsult/solutions/{slug}` 路由；`qtconsult-solution-put` 从 `MAPPING` + 空映射（剥 `Authorization`，真 token 也 401）改 `PASSTHROUGH` 并 `DeployApi`，真 token 实测 PUT / DELETE 200；provider 新代码包 `qtconsult-provider-20261214.zip` 上 FC，回滚参照 `qtconsult-provider-20261210b.zip`
- e2e 修整并全量通过（48 断言）：新增 `06-solution-write`（写与删全链）；`05-lite-click` 改为 `05-lite-render` 验只读渲染（旧认领点击随 Lite 改版退役）；`03` / `04` 的管理面断言反转为「已下线 404」、改判走认领人入口；`stack.sh` 修 lite 构建的环境变量改名残留（`VITE_*` → `QTCONSULT_API_BASE_URL`）并删死配置 `E2E_API_TOKEN`；CLI 四个转换命令补 `--input` / `--output` 长参数

## [0.3.2] - 2026-12-10

### 变更

- 方案契约收成一篇文档：字段定稿为 `name` + `title` + `description` + `content`，`content` 是 markdown，正文固定需求、意图、方案、验收四段；验收标准写成任务列表条目（`- [ ] 原文`），判定记录按原文落 key。原 problem / conclusion / slots / goal / steps / acceptance / source 全部并入正文
- 方案契约 `ai-coding`（AI 编程）补全为完整链路：本地 Git → 计算单元客户端 → 云端仓库 → 流水线自动构建 → 官网等发布渠道，连接器（飞书等）接住内外部反馈接着迭代；验收标准 5 条
- provider 0.4.0：模型与校验改四字段，路由改 `GET /solutions/{name}`、`PUT /solutions/{name}`，桶内对象键仍 `<prefix>/solution/<name>.json`
- lite 0.2.1：正文用 react-markdown + remark-gfm 渲染（与 qtclass site 同套），验收段渲染成可勾选的判定列表；三个槽位名改为前端常量
- site 0.1.3：首页引用改 `title` / `description`，验收标准取正文「验收」段
- studio 0.4.2：方案模型改四字段，`criteria` 从正文解析，台账按当前标准计 `待验 n/N`
- e2e `02-solutions.sh` 改验四段齐全、验收条目非空不重复、契约不带产品
- site 按产品制重做（v0.1.1）：删项目制定价与四阶段叙述、咨询师占位页，首页改为方案速览 / 目录 / 解剖 / 开始四段，数据与 Lite 同源读 provider `GET /solutions`，拉不到给重试
- site 重写为「定位与结果」（v0.1.2）：定位改「提高团队使用 AI 的协作效率」，删方案目录、方案解剖与「怎么开始」三卡（不罗列流程、不重复 Lite），首屏展示方案目标引用，结果屏陈列验收标准原文
- 前端环境变量不带 `VITE_` 前缀：`QTCONSULT_API_BASE_URL`、`QTCONSULT_AUTH_BASE_URL` 统一无前缀，构建时经 vite `define` 映射进 `import.meta.env`（命名向 studio 看齐）

### 修复

- lite 线上登录必失败：deploy 构建未注入身份云基址，产物带 `localhost:8080` 兜底（studio 能登、lite 不能登的根因）；deploy-lite 注入 `QTCONSULT_AUTH_BASE_URL`（与 studio 同名同值）
- site 上 HTTPS：`consult.quanttide.com` 改由 CDN 承载（2026-12-10 前直挂 OSS，握手拿到 OSS 默认证书，浏览器判不匹配），acme.sh 签单域名证书并绑定 CDN，`https_force`（HTTP 301 到 HTTPS）+ TLS1.3 + gzip，回源域设为 OSS 桶域；续期脚本已挂 `--reloadcmd`
- site 深链 404：CDN 加 `back_to_origin_url_rewrite`，不带扩展名的路径改写为 `/index.html`——`/consultants` 直达从 404 状态码改为 200（原靠 `404.html`（index.html 副本）兜底渲染，状态码不对），与 studio 同口径；带扩展名的路径仍回源站

## [0.3.1] - 2026-12-10

本次收口：Provider(v0.3.2)、Lite(v0.1.1)、Studio(v0.4.1)；Site(v0.1.0) 补发 Release。

### 修复

- studio 上 HTTPS：`studio.consult.quanttide.com` 改由 CDN 承载（原直挂 OSS 无 TLS），acme.sh 签单域名证书并绑定 CDN，`https_force` + TLS1.3，绑定续期脚本
- studio 加载慢：上传脚本按文件类别设 `Cache-Control`（入口文件 no-cache，其余长缓存），部署后刷新 CDN 边缘缓存
- studio 未配置后端：仓库变量补齐 `QTCONSULT_PROVIDER_URL` 与 `QTCONSULT_API_BASE_URL`，构建时注入 `https://api.quanttide.com/qtconsult`
- Studio 接身份云登录：账号密码换 `access_token`（`POST /qtcloud-auth/oauth/token` 口令模式），不再有共享写令牌；认领页改为「我的认领」（`GET /claims`，服务端按身份云回填的 owner 过滤），复核屏删除——判定归认领人自己
- provider 首次上线：FC 函数 `<函数名>`（静态二进制代码包 + `fixtures/`，数据落 OSS 桶 `<数据桶>`），API 网关按 `/qtconsult/*` 建七支路由并透传 `Authorization`；线上 `GET /qtconsult/solutions` 返回两份方案契约
- 新增 [docs/dev-guide/deployment.md](docs/dev-guide/deployment.md)：拓扑、FC 配置、网关七支路由与 `ServiceParametersMap` 透传要点、两端 CDN 与缓存分流
- lite 修线上 Failed to fetch：部署工作流构建时未注入 `VITE_QTCONSULT_API_BASE_URL`，工作流按 API 网关惯例注入 `https://api.quanttide.com/qtconsult`，缺配置不再指向本机 8080
- lite 正式构建硬拦：`vite.config.ts` 加 `require-api-base-url` 插件，缺后端基址直接构建失败
- provider/v0.3.1 收口共享写令牌：写操作改身份云鉴权，删 `GET /claims/all` 与 `PUT /admin/claims/{owner}/{solution}/acceptance`，判定归认领人自己
- provider 内部版本号补齐：`internal/version` 未随 v0.3.1 更新、构建产物自称 0.3.0，0.3.2 起随发布同步

### 发布

- provider/v0.3.1、provider/v0.3.2
- lite/v0.1.1（补 lite/v0.1.0-beta.1 的 GitHub Release）
- studio/v0.4.1
- site/v0.1.0（补 GitHub Release）

## [0.3.0] - 2026-12-09

本次三个 scope 一起发正式版：Lite(v0.1.0)、Studio(v0.4.0)、Provider(v0.3.0)。

### 新增

- Provider 由 FastAPI 重写为 Go 之后的三个业务面：方案认领（`GET/POST /claims`、`PUT /claims/{solution}/acceptance`）、方案契约（`GET /solutions`、`GET /solutions/{slug}`、`PUT /solutions/{slug}`）、管理面（`GET /claims/all`、`PUT /admin/claims/{owner}/{solution}/acceptance`）
- 方案契约落 OSS：目标、步骤、验收标准住 `<prefix>/solution/<slug>.json`，样例在 `assets/fixtures/solutions/` 打底——改标准 = 传 OSS，不发 Lite
- 判定追加留痕：`Claim.History` 记每次判定原文，`marks` 只记当前结论，企业自判与顾问复核互不覆盖
- Lite：方案页读 provider 契约；认领表单填本企业三个产品（存储/计算/连接器）；首页「已认领」徽标、逐条验收判定、新增「我的」页；登录走 `react-quanttide-auth`
- Studio：整体重写为「认领台账 + 验收复核」两块，数据一律来自 provider
- `tests/`：端到端测试目录，五个场景覆盖身份 → 契约 → 认领 → 复核 → 浏览器点击

### 变更

- 存储按业务域分组：桶 `qtconsult-provider`，键 `<prefix>/board/<workspace>/<project>.json` 与 `<prefix>/solution/...`；`QTCONSULT_S3_BUCKET` 默认改为 `qtconsult-provider`；老键仍可读
- Provider 内部结构：`cmd/server` + `internal/{api,auth,config,middleware,model,store,version}`；卡片改为扁平任务（阶段由 `type` 区分）
- Studio 删除旧看板实现（工作区切换、四阶段任务卡、bloc 状态机、本地缓存、内置 fixture）

### 移除

- `src/provider/app/`、`src/provider/tests/`、`src/provider/pyproject.toml`、`src/provider/uv.lock`
- `lists/{name}` 读取与 `POST /cards?list_name=` 写入：扁平任务模型下没有列表层

## [0.2.0] - 2026-05-08

> 本版本未发 root Release，只发了 provider/v0.2.0 与 studio/v0.2.0。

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
