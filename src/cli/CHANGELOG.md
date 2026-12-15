# Changelog

## [0.1.0-alpha.4] - 2026-12-15

### 变更（破坏性）

- 彻底解除对 `qtcloud-consult-cli` 的依赖：HTTP 仓储改用标准库 `quanttide-consult` 0.1.2 的 `http` feature（`quanttide_consult::http::HttpSolutionRepository`），`Cargo.lock` 不再含 `qtcloud-consult-cli`
- 默认 provider 改为自己的 provider `https://api.quanttide.com/qtconsult`（原为借用 qtcloud-consult 的默认地址 `https://api.quanttide.com/qtcloud-consult`）
- 环境变量改名：`QTCLOUD_CONSULT_PROVIDER_URL` / `QTCLOUD_CONSULT_AUTH_URL` → `QTCONSULT_PROVIDER_URL` / `QTCONSULT_AUTH_URL`；共享凭据路径 `QTCLOUD_CREDENTIALS` 不变

## [0.1.0-alpha.3] - 2026-12-15

### Changed
- 依赖 `qtcloud-consult-cli` 改为从 crates.io 获取，禁止使用 git 依赖

## [0.1.0-alpha.2] - 2026-12-14

### 变更（破坏性）

- 消费标准库 `quanttide-consult` 0.1.1 的 `serde` 与 `cli` feature：删本地 `SolutionCommand`、`execute` 编排、渲染、校验与私有报文 DTO，命令形状与终端行为统一由标准库提供；`lib.rs` 只留全局参数、凭据与 `solution` 入口
- `solution` 子命令改走 qtcloud-consult 数据面，接入标准库 `quanttide-consult` 与 `qtcloud-consult` 的 `HttpSolutionRepository`；删本地 HTTP 实现、错误类型与基址派生；补 lib target（`qtconsult`），命令树移入 `src/lib.rs`，新增 `tests/command.rs`
- `solution` 补齐 `create`，五动词与 qtcloud-consult 一致（`list` / `get` / `create` / `update` / `delete`）；目标支持 id 或 name（UUID 形状按 id、否则按 name，撞名报错）
- 文件入参改为位置参数：`update <target> -f <file>` → `update <target> <file>`；旧 `--file` / `-f` 不再接受
- 全局参数新增 `--provider` / `--auth`（环境变量 `QTCLOUD_CONSULT_PROVIDER_URL` / `QTCLOUD_CONSULT_AUTH_URL`），默认 `https://api.quanttide.com/qtcloud-consult` 与 `https://api.quanttide.com/qtcloud-auth`；旧 `QTCONSULT_API_BASE_URL` / `QTCONSULT_AUTH_BASE_URL` 不再用于 `solution`
- 输出与错误语义对齐标准库与 qtcloud-consult：清单计数行与缩进行、单条 `id:` 块、`已新建 / 已替换 / 已删除` 回执；错误文案随 `ApplicationError`（`没有方案：…`、`方案不合规：…`），运行失败退出码 1

### 新增

- 写操作接入身份云共享登录状态：优先 `QTCONSULT_TOKEN`，否则按 `--auth` 地址读 `~/.config/quanttide/credentials.json`（`QTCLOUD_CREDENTIALS` 可改路径，与 `qtcloud-consult` 命令行共用），再退回 `QTCONSULT_USERNAME` / `QTCONSULT_PASSWORD` 口令模式；补共享凭据取 token 的 adapter 测试
- 四个转换命令补 `--input` / `--output` 长参数（`-i` / `-o` 仍可用）——README 与两份 dev-guide 的示例本来就按长参数写，代码补上后文档与实现一致

## [v0.1.0-alpha.1] - 2026-12-14

### 新增

- **CLI**：Rust 命令行工具 `qtconsult`，支持 requirement / research / decision / execution 四个命令，对应咨询方法论的四阶段作业流（需求澄清、调研分析、决策方案、执行跟踪）
  - 每个命令读 Markdown 记录 → LLM 生成 JSON 结构化输出
  - 基于 `quanttide-agent` Rust crate 调 DeepSeek API
- `docs/dev-guide/index.md`：代码落位与一次转换的流程
- `ROADMAP.md`：现状、四阶段待办、目标数据结构与达成标志
