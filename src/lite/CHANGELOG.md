# CHANGELOG

所有显著变更都将记录在此文件中。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)。

---

## [Unreleased]

### 变更

- UI 参考 lite.class 统一顶部与底部：顶栏 appBar（居中标题、详情返回、右侧登录/头像），底栏 tabBar（白底、蓝色激活态），卡片与登录样式对齐
- 顶部改为居中标题「量潮咨询」；删掉首页「解决方案」大标题与说明文字、「我的」页标题与说明
- 修复本地 dev 数据面与身份云基址未注入：`injectEnv` 改为 dev 与 build 都生效（原先只在 build 生效，dev 退回 `localhost:8080` 报 NetworkError）
- 按 qtcloud-consult-lite 改底部双导航与卡片：**方案**公开看卡片清单与详情，**我的**登录后看账号；重新接入 `quanttide-auth` / `react-quanttide-auth` 0.1.1，构建注入 `QTCONSULT_AUTH_BASE_URL`
- 方案数据源切到 qtcloud-consult 数据面：后端基址改用 `QTCLOUD_CONSULT_PROVIDER_URL`，`GET /solutions` 改读裸数组（原 provider 信封 `{solutions: [...]}` 不再使用）；部署工作流与测试同步
- 取消 Lite 的认领表单：删「本企业接入」四项输入与「登录后认领」，连带删「我的」页、登录弹窗、认领服务与 `react-quanttide-auth` / `quanttide-auth` 依赖——Lite 只读，认领与判定在 Studio
- 排版与信息展示重整：正文 16px / 行高 1.95 / 列宽 600px；节标题与正文同号加粗 + 上方细线分段（原小号字距标签改掉）；验收标准由勾选框改列清单；去掉路由编号小字与 `未认领 / 待验 n/N` 徽标；首页一句话改成「要解决什么、怎么做、怎么算做完」，`index.html` 的 description 同步
- 部署不再注入身份云基址（Lite 不登录），`vite.config.ts` 去掉对应 define

- 方案契约类型与验收标准提取改用 npm 包 `quanttide-consult@0.1.0`（标准库的 `Solution` / `criteriaOf`），本仓不再自留一份；正文四段同步为困境、原因、处方、反馈，`splitContent` 按 `## 反馈` 拆分

## [0.2.1] - 2026-12-10

### 变更

- 首页副标题改「点进去看正文四段与验收标准」——旧字段名（结论、步骤）已不存在

## [0.2.0] - 2026-12-10

### 变更

- 方案契约读四字段（`name` / `title` / `description` / `content`），正文用 react-markdown + remark-gfm 渲染
- 验收段渲染成可勾选的判定列表：标准取正文任务列表条目（`- [ ] 原文`），判定按原文落服务端 key
- 本企业接入的三个槽位名改为前端常量，未认领表单与已认领展示共用
- 依赖新增 react-markdown ^10.1.0、remark-gfm ^4.0.1（与 qtclass site 同版本）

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
