# CHANGELOG

## [0.5.0-alpha.1] - 2026-12-14

### Added
- 新增 Studio 方案管理功能，并锁定 Engagement 方案版本
- 新增认领入口，接入 `POST /claims` 接口；当 `created=false` 时明确提示未覆盖
- 新增实施反馈能力：支持提交反馈表单（含方案下拉、必填校验，提交后刷新列表），支持通过咨询端三个端点入库与查看反馈，同时提供 Studio 页面及测试
- 新增咨询团队只读视图（workspaces → projects），支持空状态提示和错误重试

### Changed
- 将 Studio 重写为简化版 Engagement 工作台
- Lite、Site、Studio 的方案读取统一切换到 qtcloud-consult 数据面
- 四端改用 quanttide-tech-toolkit 的 ConsultSolution，不再各自保存契约定义
- 更新 Studio 文档，并重写五个 CHANGELOG 的 0.x 条目使其与实际改动对应

### Fixed
- 配置校验现在同时要求提供 provider 与数据面地址

## [Unreleased]

### 新增

- Engagement 工作台：首页按阶段分组，详情页保留阶段推进、步骤勾选、交付物挂载、验收与实施反馈，带阶段硬门槛与推进说明必填
- 方案管理页签：方案状态机（草稿 → 待评审 → 已上架，可下架、重新上架、废弃）、来源必填、已上架只能发布新版本并写变更说明；方案详情聚合在用项目与实施反馈
- Engagement 立项锁定方案版本（`solutionVersion`），详情显示当前版本与方案新版提示，并可跳转方案详情

### 变更

- Studio 重写为简化版 Engagement 工作台 + 方案管理，数据暂用内存样例（`lib/stores/workbench_store.dart`）；provider 增加 solution 与 engagement 资源后替换

### 移除

- 登录页、我的认领、咨询团队、独立实施反馈页及其测试与 provider 客户端

## [0.4.2] - 2026-12-10

### 变更

- 方案契约模型改四字段（`name` / `title` / `description` / `content`），删 Criterion 类
- 验收标准改从正文里的任务列表条目解析（`- [ ] 原文`），台账按当前标准计 `待验 n/N`，正文删掉的标准不再计数

## [0.4.1] - 2026-12-10

### 变更

- 接身份云登录：账号密码换 `access_token`（`POST /qtcloud-auth/oauth/token` 口令模式），不再有共享写令牌
- 认领页改为「我的认领」：`GET /claims`，服务端按身份云回填的 owner 过滤
- 删除复核屏：判定归认领人自己（配合 provider/v0.3.1 移除的管理员复核入口）

## [0.4.0] - 2026-12-09

正式版（同 0.4.0-beta.1，无功能变更）。

### 变更

- Studio 按「认领台账 + 验收复核」整体重写：删除旧看板实现（工作区 / 四阶段任务卡 / bloc 状态机 / 本地缓存 / go_router 与 quanttide_project 依赖的用法），页面只留两块
- 认领台账读 provider `GET /claims/all`，复核写 `PUT /admin/claims/{owner}/{solution}/acceptance`；改判追加留痕，不覆盖企业原判
- 去掉 `assets/fixtures/` 内置样例：数据一律来自 provider
- 测试改为台账渲染与失败重试两例；`flutter analyze` 无告警

## [0.3.0] - 2026-05-08

### 新增

- 工作区切换、四阶段看板、任务卡增改删
