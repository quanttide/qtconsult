# CHANGELOG


## [0.1.3] - 2026-12-10

### Added
- 方案契约补全为完整链路：本地 Git → 客户端 → 云端仓库 → 流水线 → 发布渠道，并支持连接器回流反馈
- 站点新增「结果」屏，集中陈列验收标准，首屏定位调整为协作效率

### Changed
- 方案契约收敛为单篇 markdown 文档，采用 title/description 加内容结构（需求、意图、方案、验收四段）
- 契约标识字段由 slug 更名为 name
- 站点数据与 Lite 保持同源，统一从 provider 读取

### Fixed
- 优化首屏标题排版（h1 38px + text-wrap: balance），避免孤字成行
- 站点深链统一改写至 index.html，/consultants 由 404 恢复为 200
- consult.quanttide.com 改由 CDN 承载 HTTPS

### Removed
- 移除方案目录、方案解剖与三卡等旧版板块
## [Unreleased]

### 变更

- 环境变量不带 `VITE_` 前缀：`QTCONSULT_API_BASE_URL` 无前缀注入，构建时经 vite `define` 映射进 `import.meta.env`（deploy-site 同步改名）

## [0.1.2] - 2026-12-10

站只做定位与结果，不重复 Lite。

### 变更

- 定位改为「提高团队使用 AI 的协作效率」（原「一件事，做到换个人也能跑通」是 AI 编程方案的一条验收标准，不是产品定位）
- 删方案目录（点卡切换）、方案解剖（问题 / 槽位 chips / 步骤流水线 / 空勾选框）、「怎么开始」三卡——不罗列流程
- 首屏右侧改为方案目标引用；结果屏只陈列两个方案的验收标准原文，判定说明一句
- 导航「方案」改「结果」锚点，页脚与 meta description 同步定位句

## [0.1.1] - 2026-12-10

按产品制重做，以 lite / studio 的实现为准。

### 变更

- 删项目制内容与渲染层：按小时定价、优惠活动、四阶段调研叙述、咨询师名录占位，以及 `data/` 静态副本、Markdown 渲染、frontmatter 解析（`react-markdown`、`remark-gfm`、`js-yaml` 依赖一并移除）
- 首页改为四段：方案速览（真实方案卡）→ 方案目录（点卡切换）→ 方案解剖（问题 / 目标 / 槽位 / 步骤 / 验收标准原文，最后一步「换个人只看手册走一遍”高亮）→ 怎么开始（认领 / 接入 / 验收）
- 数据与 Lite 同源：读 provider `GET /solutions`，构建时注入 `VITE_QTCONSULT_API_BASE_URL`（deploy-site.yml，仓库变量可覆盖）；拉不到给重试，不静默降级
- 导航与页脚只留两个站外连接：Lite（客户认领入口）、Studio（咨询团队台账）；`/consultants` 路由下线，未知路径回首页

## [0.1.0] - 2026-11-18

### Added

- 站点初始化：React 19 + TypeScript + Vite，结构参照 qtclass-site
- 服务页 `/`：业务定义、定价与服务模式（静态副本 `data/home/`，取材宣传册 `data/brochure/qtconsult/`）
- 咨询师页 `/consultants`：咨询师名录（`data/consultants/`，名录整理中）
- 导航连接引用：studio（`studio.consult.quanttide.com`）站外链接
