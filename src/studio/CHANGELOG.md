# CHANGELOG

## [Unreleased]

### 变更

- 方案契约改用工具包的 `ConsultSolution`（git 依赖 `packages/dart`，pin 到 commit），删本仓自留的 `Solution` / `Criterion`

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
