# CHANGELOG


## [0.4.2] - 2026-12-10

**Added**
- AI 编程方案契约补全为完整链路，覆盖本地 Git → 客户端 → 云端仓库 → 流水线 → 发布渠道，并支持连接器回流反馈。
- 站点按产品制重做，提供方案速览、目录、解剖与开始等模块，数据与 Lite 同源读取 provider。
- 站点重写为「定位与结果」结构，定位改为协作效率，结果屏陈列验收标准。

**Changed**
- 方案契约收敛为单篇 markdown 文档，包含 title/description 与需求、意图、方案、验收四段内容。
- 方案契约标识字段由 slug 重命名为 name。
- Lite 前端环境变量统一去除 `VITE_` 前缀，改用无前缀命名。
- 各包版本统一切至 provider 0.4.0 / lite 0.2.0 / site 0.1.3 / studio 0.4.2 / root 0.3.2。

**Fixed**
- 修复 Lite 线上登录必失败问题，部署构建时注入身份云基址。
- 修复站点首屏标题断行问题，调整字号并启用 `text-wrap: balance` 避免孤字成行。
- 修复站点深链访问返回 404 的问题，将其改写至 index.html 后返回 200，与 studio 口径一致。
- consult.quanttide.com 改由 CDN 承载 HTTPS，并补充部署拓扑与上线记录。

**Removed**
- 移除站点原有的方案目录、方案解剖与三卡模块。
## [Unreleased]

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
