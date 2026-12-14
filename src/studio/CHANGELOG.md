# CHANGELOG

## [Unreleased]

### 新增

- 方案契约读取拆出独立基址 `QTCLOUD_CONSULT_PROVIDER_URL`（`ProviderService.solutionsBaseUrl`）：方案走 qtcloud-consult 数据面并读裸数组，认领/反馈/看板仍走原 provider；环境配置、应用提示与测试同步
- 登记认领入口：入口在「我的认领」页右下角的浮动按钮，新建成功后关表单、回到台账并刷新出刚登记那一条
  - 方案从 `GET /solutions` 拉下拉选择；清单取不到时降级为手填并提示
  - 方案与企业名必填，前端先挡并给字段级提示；提交中按钮禁用防重复
  - 存储产品、算力产品、连接器按 provider 现有字段（`storage` / `compute` / `connector`）提交，选填
  - 服务端回 `created=false`（此前已登记过这个方案）时提示「该企业已登记此方案，本次未覆盖」，不谎称新建、台账不加项
  - 提交失败给错误文案，表单已填内容保留
- 实施反馈提交表单：入口在「实施反馈」页右下角的浮动按钮，提交成功后关闭表单、回到列表并刷新出刚提交那一条
  - 方案从 `GET /solutions` 拉下拉选择；清单取不到时降级为手填并提示
  - 实际效果必填、方案必填，前端先挡并给字段级提示；提交中按钮禁用防重复
  - 成果文档链接一行一个，提交时去掉空行再转成数组；企业、问题反馈选填
  - 提交失败给错误文案，表单已填内容保留
- 实施反馈只读视图：`GET /feedbacks` 列方案、企业、提交时间与效果摘要，点开看效果全文、成果链接与问题反馈；入口在「我的认领」页顶的实施反馈按钮
- 反馈拉不到时给错误文案与「重试」，清单为空时给空态文案，不静默留白
- 咨询团队只读视图：`GET /workspaces` 列工作区，选中后按 `GET /workspaces/{workspace_id}/projects` 列该工作区的项目（项目名与任务卡条数）；入口在「我的认领」页顶的咨询团队按钮
- 工作区与项目拉不到时给错误文案与「重试」，清单为空时给空态文案，不静默留白

### 变更

- 方案契约改用工具包的 `ConsultSolution`（git 依赖 `packages/dart`，pin 到 commit），删本仓自留的 `Solution` / `Criterion`
- provider 读入口补 `fetchWorkspaces` / `fetchProjects`：这两条接口下发裸数组，与 `/claims`、`/solutions` 的带键对象分开读
- provider 读入口补 `fetchFeedbacks({String? solution})`：这条接口下发带键对象（`{"feedbacks":[...]}`），走与 `/claims` 同一条读法
- provider 补写入口 `submitClaim`：`POST /claims` 只填方案、企业与三个产品，认领人与认领时间由服务端按身份云盖章，返回 `created` 区分本次是否新建
- provider 补写入口 `submitFeedback`：`POST /feedbacks` 只填内容，提交人与提交时间由服务端按身份云盖章

### 修复

- 「实施反馈」页刷新按钮的 `setState` 回调返回了 Future，点刷新会抛断言；改为块体赋值
- 「我的认领」页刷新同样有 `setState` 回调返回 Future 的问题（登记后刷新必踩），一并改为块体赋值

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
