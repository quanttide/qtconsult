# STATUS

qtconsult 各 scope 的当前状态快照（2026-12-15）。版本事实源在各 scope 的 tag 与 CHANGELOG；本文件只做快照，过时即刷新。

> 最新提交：`2a7aebf` feat(provider)!: /solutions 改五动词 id 寻址契约（0.5.0-alpha.3）
> 工作区：`ROADMAP.md` 1 处未提交改动

## 各 scope

| scope | 目录 | 技术栈 | 版本 | 最新 tag | 发布 / 部署 | 现状 |
|:--|:--|:--|:--|:--|:--|:--|
| `cli` | `src/cli` | Rust | `0.1.0-alpha.4` | `cli/v0.1.0-alpha.4` | crates.io + GitHub Release（`release-cli.yml`） | 已解除对 `qtcloud-consult-cli` 的依赖：HTTP 仓储改用 toolkit `quanttide-consult` 0.1.2 的 `http` feature；默认 provider 改为自己的 provider `https://api.quanttide.com/qtconsult`，环境变量 `QTCONSULT_PROVIDER_URL` / `QTCONSULT_AUTH_URL`。crates.io 已发；macOS 构建排队，二进制资产上传未收尾 |
| `provider` | `src/provider` | Go | `0.5.0-alpha.3` | `provider/v0.5.0-alpha.3` | Docker 镜像双通道（`deploy-provider.yml`）；FC 手动更新 | `/solutions` 从旧 name 寻址兼容壳换成五动词 id 寻址裸 JSON 契约（与 qtcloud-consult 数据面同形）；`go test` 全绿、e2e 51 断言通过、文档同步。镜像已构建推送；FC 线上未更新、网关 `POST /qtconsult/solutions` 路由未加 |
| `lite` | `src/lite` | TypeScript（React + Vite） | `0.2.2` | `lite/v0.2.2` | `lite.consult.quanttide.com`（`deploy-lite.yml`，`lite/**` tag） | 已是最新，未发布提交 0；只读方案站，读 qtcloud-consult 数据面裸数组 `GET /solutions` |
| `site` | `src/site` | TypeScript（React + Vite） | `0.1.3` | `site/v0.1.3` | `consult.quanttide.com`（`deploy-site.yml`，`site/**` tag） | 待发布：4 笔未发布提交（方案数据源切数据面、契约类型换 `quanttide-tech` 等） |
| `studio` | `src/studio` | Dart（Flutter Web） | `0.5.0-alpha.2` | `studio/v0.5.0-alpha.2` | `studio.consult.quanttide.com`（`deploy.yml`，`studio/**` tag） | 待发布：2 笔未发布提交（方案模型接入标准库 `quanttide_consult` 0.1.0 等） |
| `docs` | `docs/` | MyST | `0.1.0-alpha.2` | `docs/v0.1.0-alpha.2` | `docs.consult.quanttide.com`（`deploy-docs.yml`，`docs/**` tag）；main 推 `docs/**` 触发预览（`deploy-docs-preview.yml`） | 待发布：35 笔未发布提交（含本轮 CLI / provider 文档与 API 参考改写） |
| `(root)` | `.` | Python（uv） | `0.3.2` | `v0.3.2` | — | 待发布：84 笔未发布提交（仓级 CHANGELOG、脚本与测试目录） |

`tests/` 目录随仓提交，无独立版本文件与 tag（e2e 脚本随 provider / cli 变更一起改）。

## 本轮已发（2026-12-15）

- toolkit `quanttide-consult` 0.1.2（`rust/v0.1.2`）：新增 `http` feature，`HttpSolutionRepository` 下沉标准库。
- `qtcloud-consult-cli` 0.1.1（`cli/v0.1.1`）：HTTP 仓储改吃标准库 `http` feature。
- `qtconsult-cli` 0.1.0-alpha.4（`cli/v0.1.0-alpha.4`）：解除对 `qtcloud-consult-cli` 的依赖，改走自己的 provider。
- `provider` 0.5.0-alpha.3（`provider/v0.5.0-alpha.3`）：`/solutions` 五动词 id 寻址契约；镜像已推送。

## 上线待办（需手动）

- **provider**：FC 函数切到 `provider/v0.5.0-alpha.3` 镜像（`deploy-provider.yml` 只构建推送镜像，deploy 段待 terraform 补齐）。
- **API 网关**：补 `POST /qtconsult/solutions` → `/solutions`（`PASSTHROUGH`）并 `DeployApi`；否则 `qtconsult solution create` 线上 404（GET / PUT / DELETE 路由已有）。
- **docs / site / studio**：各自仍有未发布提交，发 `docs/v*` / `site/v*` / `studio/v*` tag 才会部署。
- **cli**：`cli/v0.1.0-alpha.4` 发版 run 的 macOS 构建仍在排队，`upload-release-assets` 未收尾（crates.io 已发布）。
