# CHANGELOG

## [Unreleased]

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
