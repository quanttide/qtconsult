# CHANGELOG

## [Unreleased]

### 变更

- 方案模型接入标准库 `quanttide_consult` 0.1.0-alpha.2：删本地 `Solution` / `SolutionStatus` / `SolutionVersion`、方案状态机与步骤清单，改用六字段契约（`id` / `name` / `parent` / `title` / `description` / `content`）；登记表单按契约字段并用 `validateForCreate` 校验，台账生成 UUID；方案详情展示正文与 `criteria` 提取的验收标准；Engagement 去掉 `solutionVersion`，方案作者改由显式指派维护；旧 `quanttide_tech` 依赖移除。

## [0.5.0-alpha.2] - 2026-12-14

### 新增

- Studio 工作空间：从领域事实投影 `WorkItem`，按工作关系分区（待我处理 / 等待他人 / 待认领）；风险作为独立维度做标记、筛选与排序；左侧导航只列工作关系分区并带数量与紧急提示，「登记新方案」与当前身份沉到底部，「暂无待办」退为待我处理页次要区；方案管理不再独立成页，方案动作融入工作项
- Studio 交互模型规范（`docs/dev-guide/studio-interaction-model.md`）：WorkItem / Action / Command 分层、动作级阻塞、责任关系与投影规则

### 变更

- Engagement 详情页重构为工作上下文：顶部当前工作由 `WorkItem` 投影生成（当前任务、责任人、截止、完成条件、唯一主操作），工作记录与方案依据退为支撑信息；同一实施按身份切换（FDE 执行、方案作者评估实施反馈、管理者只读）；阶段条只做业务进度，阶段推进收进底部「阶段管理」
- 左侧导航重设计：一级导航只放工作关系分区，当前身份固定底部

### 修复

- Studio 部署改为推送 `studio/*` tag 触发，main 分支推送不再直接上线

## [0.5.0-alpha.1] - 2026-12-14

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
