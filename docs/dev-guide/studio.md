# Studio

Studio 是咨询团队的工作空间，Flutter Web，落在 `studio.consult.quanttide.com`。首页只有工作空间：从领域事实投影出工作项，左侧导航切换分区；方案模型用标准库 `quanttide_consult` 的六字段契约，不再有独立的方案管理页。交互模型与规则见[交互模型规范](./studio-interaction-model.md)。

## 页面结构

只有一个 `MaterialApp` 和一层 `home`：`HomeScreen` 是带侧边导航的工作空间外壳，一级导航只放工作关系分区——「我的工作」下是 `待我处理 / 等待他人`，「团队」下是 `待认领`；底部是当前身份与 `登记新方案` 动作。`暂无待办` 不占一级导航，作为待我处理页底部的次要区。列表进详情用 `Navigator.push` 跳转，没有路由表。

- `lib/models/engagement.dart`：阶段、步骤、交付物、验收、反馈与 Engagement；阶段硬门槛在 `advanceBlock` 里校验，`solution` 指向标准库 `Solution.name`。
- `package:quanttide_consult/quanttide_consult.dart`：方案模型 `Solution` 六字段契约（`id` / `name` / `parent` / `title` / `description` / `content`）、`validateForCreate` 校验与 `criteria` 验收标准提取入标准库，本仓不另存方案模型。
- `lib/interaction/`：`WorkItem`、动作规则目录与投影函数；`engagement_work_context.dart` 从当前工作项与身份推导详情页的当前工作（FDE 执行、方案作者评估反馈、管理者只读、未指派待认领）；工作空间按 `待我处理 / 等待他人 / 待认领` 分组，风险作为标记、筛选与排序依据；主操作映射到领域命令。
- `lib/stores/workbench_store.dart`：方案与 Engagement 共用的内存台账与样例数据，`ChangeNotifier` 通知界面刷新；方案登记走 `validateForCreate` 并由台账生成 UUID，方案作者由显式指派表维护；provider 加 engagement 资源后换成接口读取。
- `lib/screens/`：`workspace_view.dart` 是工作空间内容区，`home_screen.dart` 提供侧边导航；`engagement_detail_screen.dart` 是工作上下文——顶部当前工作来自投影，随后是工作记录与方案依据，阶段条只做进度，阶段推进收在底部「阶段管理」折叠区；`solution_detail_screen.dart` 展示契约字段、正文、验收标准、在用项目与实施反馈。
- `lib/widgets/`：方案登记表单（契约字段）、工作项动作弹窗（推进说明、挂载交付物、验收、反馈）与共享的 Engagement 动作执行器 `engagement_action_runner.dart`。

## 主线规则

- 阶段六段：方案匹配 → 报价签约 → 实施 → 验收 → 反馈 → 沉淀。
- 报价签约退出前须挂类型为「报价单」的交付物；实施退出前须有交付物；验收通过后才出现反馈入口；反馈提交后才能进沉淀。
- 推进必须写说明；验收结论与反馈追加不覆盖；时间只显示还剩几天或已逾期几天。
- 方案模型用标准库 `Solution` 六字段契约：登记先过 `validateForCreate`；正文里的 `## 反馈` 任务列表条目就是验收标准（`criteria`）；方案不带状态机与版本，当前不生成方案工作项。

## 环境配置

`environment_config.yaml` 与生成文件暂留，部署工作流仍会执行 `dart run environment_config:generate`；当前页面不读后端地址。

## 部署

- 触发：推送 `studio/*` tag 才构建并部署（`.github/workflows/deploy.yml`）；main 分支推送只进代码，不直接上线。
- 桶 `<studio桶>`，CDN 域名 `studio.consult.quanttide.com`（2026-12-09 前直挂 OSS，无 TLS）。
- 证书：`acme.sh` 单域名签发（通配证书不覆盖两层子域），CDN 绑定 `cert_type=upload`；续期脚本已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`、`https_tls_version tls13=on`、`gzip=on`、SPA 回退（`/` 与未知路径均回 `index.html`）、`set_req_host_header` 指向 OSS 桶域；回退白名单必须包含 `main.dart.js`、`main.<hash>.js`、`flutter_bootstrap.js`、`flutter_bootstrap.<hash>.js`、`flutter.js` 等入口文件，否则带 hash 的入口会被改写成 `index.html`。
- 缓存：部署工作流把 `main.dart.js` 与 `flutter_bootstrap.js` 改名为带 commit hash 的文件，`index.html` 引用带 hash 的 bootstrap；上传脚本按文件分流——入口文件与 asset manifest 为 `no-cache`，其余 `max-age=31536000`；`index.html` 最后上传，避免入口先换导致资源未就绪。`web/flutter_bootstrap.js` 指定加载本地 `canvaskit/`，不走 gstatic。改版后仍要刷新 CDN。

## 测试

`flutter analyze` 与 `flutter test`；flutter 不在 PATH 时用绝对路径。交互层测试见 `test/work_item_projection_test.dart`，用现有样例验证动作级阻塞、身份过滤、责任关系与风险计算；页面测试直接注入内存 `WorkbenchStore`，覆盖工作空间分组、主操作重新投影、推进门槛、验收与反馈主线。
