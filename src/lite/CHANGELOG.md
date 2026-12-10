# CHANGELOG

所有显著变更都将记录在此文件中。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)。

---


## [0.2.0] - 2026-12-10

### Added
- 新增 AI 编程方案契约完整链路，覆盖本地 Git → 客户端 → 云端仓库 → 流水线 → 发布渠道，并支持连接器回流反馈
- site 按产品制重做，新增方案速览、目录、解剖、开始等模块，数据与 Lite 同源读取 provider

### Changed
- 方案契约标识字段由 slug 改名为 name
- 方案契约收束为单篇 markdown 文档，包含 title/description 及需求、意图、方案、验收四段内容
- site 重写为「定位与结果」，定位调整为协作效率，结果屏展示验收标准
- lite 前端环境变量去除 VITE_ 前缀，统一为无前缀命名
- consult.quanttide.com 改由 CDN 承载 HTTPS，并补充拓扑与上线记录

### Fixed
- 修复 lite 线上登录必失败问题，部署构建时注入身份云基址
- 修复 site 首屏标题断行问题，采用 h1 38px 与 text-wrap balance 避免孤字成行
- 修复 site 深链 /consultants 返回 404 的问题，通过改写 index.html 使其返回 200，与 studio 保持一致

### Removed
- 删除 site 的方案目录、解剖与三卡模块
## [0.1.2] - 2026-12-10

### 修复

- 线上登录必失败：部署构建从未注入身份云基址，产物带 `localhost:8080` 兜底，浏览器去连本机（与 studio 能登、lite 不能登的差异对上）；deploy-lite 注入 `QTCONSULT_AUTH_BASE_URL`（默认 `https://api.quanttide.com/qtcloud-auth`，与 studio 的 dart-define 同名同值），构建时经 vite `define` 映射给 quanttide-auth 包

### 变更

- 环境变量不带 `VITE_` 前缀：`QTCONSULT_API_BASE_URL` 统一无前缀，构建时经 vite `define` 映射进 `import.meta.env`（命名向 studio 的 `environment_config.yaml` 看齐）

## [0.1.1] - 2026-12-10

### 修复

- 修线上 Failed to fetch：部署工作流构建时未注入 `VITE_QTCONSULT_API_BASE_URL`，产物只带 localhost:8080 兜底，浏览器去连本机 8080。工作流按 API 网关惯例注入 `https://api.quanttide.com/qtconsult`（仓库变量 `QTCONSULT_API_BASE_URL` 可覆盖），前端把空串与未设按同一情况处理（不再拼成相对路径）
- 正式构建硬拦：`vite.config.ts` 加 `require-api-base-url` 插件，缺后端基址直接构建失败，不再把带 localhost 兜底的产物发上线

## [0.1.0] - 2026-12-09

正式版（同 0.1.0-beta.3，无功能变更）。

- 方案契约改为读 provider：目标、步骤、验收标准由 `GET /solutions` 下发（改标准 = 传 OSS，不发版），本端只渲染；契约拉不到给重试，不静默降级成空清单
- 认领表单改为填本企业接入的三个产品（存储单元 / 计算单元 / 连接器），不再由本端写死默认值

- 方案认领与验收判定接通服务端：登录后填企业名认领方案（带本企业接入的三个产品），验收标准逐条判定写服务端、由服务端盖「谁、什么时候」；首页方案卡标「已认领」、详情页显示验收进度、新增「我的」页列出我认领的方案与结论——验收勾选不再存浏览器内存，刷新即丢的问题一并解决

- 新增打包单元 `solutions/ai-coding`（AI 编程）：代码仓库 + AI 编程客户端 + 仓库连接器，目标与验收标准围绕新员工自己接入——读得到有权限的仓库、改动落在本人分支、换人只看手册能跑通；方案主体不含产品名，产品落在「本企业接入」段
- 方案详情页改为按 slug 通用渲染（`solutionDetails` 注册表），不再写死单个方案

- 方案按槽位定义：目标、步骤、验收标准里不再出现产品名，产品只落在新增的「本企业接入」段（存储单元 / 计算单元 / 连接器）——换一家企业只改这一段，验收标准不动；我们自己这套接入为飞书云文档 + WorkBuddy + 飞书连接器

- 方案详情的步骤删掉走不通的网页注入路线，改为人工接入腾讯文档连接器：接入由员工按 WorkBuddy 界面提示完成并确认授权是本人账号，接入后读一次测试文档第一句才算接上

## [0.1.0-beta.2] - 2026-12-09

- 方案详情从「步骤待分解」改为「目标 / 步骤 / 验收标准」三段：目标一句话说交付效果，步骤是部署方案的步骤（开通文档目录、装 WorkBuddy、注入脚本存书签、试跑后铺开），验收标准三条可逐条勾选，全勾即标「可交付」，否则显示「待验 n/3」（网页注入为临时口径，MCP 未开工）

## [0.1.0-beta.1] - 2026-11-27

### 修复

- 补外壳与卡片样式；正式上架去掉研发中状态标记
