# Studio

Studio 是咨询团队的工作台，Flutter Web，落在 `studio.consult.quanttide.com`。当前按实验室原型 v0.2 重写：首页两个页签——工作台按阶段推进 Engagement，方案管理管方案状态机与版本；筛选、跳过、回退、需求单版本、步骤差异导出、管理日志等次要细节暂不做。

## 页面结构

只有一个 `MaterialApp` 和一层 `home`：`HomeScreen` 用 `TabBar` 切工作台与方案管理；列表进详情用 `Navigator.push` 跳转，没有路由表。

- `lib/models/engagement.dart`：阶段、步骤、交付物、验收、反馈与 Engagement；阶段硬门槛在 `advanceBlock` 里校验，`solutionVersion` 记录立项锁定的版本。
- `lib/models/solution.dart`：方案、状态机、版本与步骤清单；版本只增不改。
- `lib/stores/workbench_store.dart`：方案与 Engagement 共用的内存台账与样例数据，`ChangeNotifier` 通知界面刷新；provider 加 solution 与 engagement 资源后换成接口读取。
- `lib/screens/`：工作台列表/详情、方案列表/详情；推进、挂载交付物、验收、反馈、方案管理动作都用弹窗收必填字段。

## 主线规则

- 阶段六段：方案匹配 → 报价签约 → 实施 → 验收 → 反馈 → 沉淀。
- 报价签约退出前须挂类型为「报价单」的交付物；实施退出前须有交付物；验收通过后才出现反馈入口；反馈提交后才能进沉淀。
- 推进必须写说明；验收结论与反馈追加不覆盖；时间只显示还剩几天或已逾期几天。
- 方案状态机：草稿 → 待评审 → 已上架，可下架、重新上架、废弃；无来源不能提交评审；已上架只能发布新版本并写变更说明；Engagement 立项锁定版本，方案改版不影响在跑项目。

## 环境配置

`environment_config.yaml` 与生成文件暂留，部署工作流仍会执行 `dart run environment_config:generate`；当前页面不读后端地址。

## 部署

- 桶 `<studio桶>`，CDN 域名 `studio.consult.quanttide.com`（2026-12-09 前直挂 OSS，无 TLS）。
- 证书：`acme.sh` 单域名签发（通配证书不覆盖两层子域），CDN 绑定 `cert_type=upload`；续期脚本已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`、`https_tls_version tls13=on`、`gzip=on`、SPA 回退（`/` 与未知路径均回 `index.html`）、`set_req_host_header` 指向 OSS 桶域。
- 缓存：上传脚本按文件分流——`index.html`、`flutter_service_worker.js`、`version.json`、`manifest.json` 为 `no-cache`，其余 `max-age=31536000`。改版后必须刷新 CDN（`main.dart.js` 文件名不带 hash）。

## 测试

`flutter analyze` 与 `flutter test`；flutter 不在 PATH 时用绝对路径。页面测试直接注入内存 `EngagementStore`，覆盖列表分组、推进门槛、验收与反馈主线。
