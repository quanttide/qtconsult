# AGENTS

## 项目概述

量潮咨询服务平台，双端架构：
- `src/provider/` — Go 后端（`cmd/server` + `internal/`，数据面接口）
- `src/studio/` — Flutter 前端（咨询看板），单包结构
- 原 `src/studio/packages/`（data-sources、qtconsult-project）已取消，代码合并进 `src/studio/lib/`；`quanttide_project: ^0.2.0` 依赖 pub.dev

## 分层设计

- **`quanttide_project` / `flutter_quanttide_project`** (pub.dev) — 通用看板领域模型与组件（BoardCard, BoardList, Board, Project, Task）
- **`src/studio/lib/`** — 主应用，入口 barrel 为 `lib/qtconsult_studio.dart`
  - `app.dart` 根装配（路由/环境配置/主题）、`router.dart` 路由表（go_router，`/:wid/:pid` 深链）、`models/` 领域分组模型（ProjectLists）、`states/` 状态（ConsultCubit）、`views/` 通用组件、`screens/` 页面、`services/` 数据服务（缓存、provider API）
  - 优先复用 `quanttide_project` 的通用模型
  - 当通用层无法满足 OODA 特化需求时，可直接定义自有模型，不必迁就通用层
  - 原则：**抽象不该成为新需求的瓶颈。** 如果为了让某件事符合通用模型而扭曲业务代码，那就是本末倒置

## BoardCard 字段分组

```
// ===== 标识 =====
  id / title / description
// ===== 分类 =====
  category (String?) / tags (Map<String, String>)
// ===== 上下文 =====
  date (dynamic) / assignee (String?)
// ===== 扩展 =====
  custom (Map<String, dynamic>)
```

## 脱敏禁令

本仓公开（`github.com/quanttide/qtconsult`），文档与提交内容不写部署标识。一律写占位，实际值查云端控制台与本地环境变量：

- 桶名（数据桶、归档桶、四端静态站桶）——写 `<数据桶>`、`<docs桶>` 这类占位
- 函数计算函数名与函数域名、RAM 角色 ARN——写 `<函数名>`、`<函数角色>`
- API 网关组 id 与 API 名——写 `<网关组>`
- 账号 id、AccessKey、密钥、证书续期脚本路径

对外产品域名（`consult.quanttide.com`、`lite.consult.quanttide.com`、`api.quanttide.com/qtconsult` 等）可以写。Go 模块路径 `github.com/quanttide/qtconsult-provider` 与 Docker 镜像名是代码标识，不算部署标识。

发现已入仓的部署标识：当轮改成占位并报告来源文件；改 git 历史会重写全部提交 SHA 并需强推，非用户明示不动。

## 常用命令

```bash
# Flutter 前端
cd src/studio && flutter pub get
cd src/studio && flutter analyze
cd src/studio && flutter test
cd src/studio && flutter build web
cd src/studio && flutter run -d chrome

# Go 后端
cd src/provider && go build ./... && go vet ./... && go test ./...
cd src/provider && go run ./cmd/server

# Bloc 静态检查（一次性安装 CLI）
dart pub global activate bloc_tools
cd src/studio && bloc lint .
```

## 代码约定

- 不添加代码注释（`///` 文档注释除外），公开成员必须有 `///` 文档（`public_member_api_docs` 门禁）
- `main.dart` 只做入口：仅允许 `main()` + `runApp`（个位数行）。根组件与依赖装配在 `app.dart`，页面在 `screens/`，业务逻辑在 `states/`——任何代码不得回流 `main.dart`
- 页面路由集中在 `lib/router.dart`（平台契约：Studio 统一用 go_router）：站内跳转一律 `context.go(projectLocation(...))`，禁止 widget 内直接 `Navigator.push`；状态门用 `redirect` + `refreshListenable`（`/`=阶段占位、就绪后归一化到 `/:wid/:pid`，未知路径回 `/`）；`HomeScreen` 不依赖看板，看板装配内联在 `router.dart` 的路由构建器（不设独立宿主组件）；URL↔状态在路由层 `reconcile` 单点收敛（只认当前 URI）
- 不添加多余空行/分隔符以外的格式化
- 领域模型分层：通用模型 → 业务适配 → 应用 UI
- 状态管理用 bloc：状态类 `*State`（`*_state.dart`）、逻辑类 `*Cubit`（`*_cubit.dart`）；bloc_lint 约束 cubit 文件不引 Flutter、公有方法返回 `void`/`Future<void>`、无公有字段
- 环境配置走 `environment_config`：`environment_config.yaml` → `dart run environment_config:generate` → `lib/environment_config.dart`，不用 `--dart-define`
- **环境变量不带 `VITE_` 前缀**：前端构建变量一律无前缀（如 `QTCLOUD_CONSULT_PROVIDER_URL`、`QTCONSULT_AUTH_BASE_URL`，与 studio 的 `environment_config.yaml` 同风格），构建时经 vite `define` 映射进 `import.meta.env`；`VITE_QTCLOUD_AUTH_BASE_URL` 是 quanttide-auth 包内的读法（包在另一仓，名字不动），本仓不依赖它——身份云基址在 `App.tsx` 显式传给 `AuthClient`
- JSON 键名小写蛇形，`board` 而非 `lists`
- 所有 fixture 同步维护两份：`src/studio/assets/fixtures/` 和 `assets/fixtures/`
