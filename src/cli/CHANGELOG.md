# Changelog

## [Unreleased]

### 新增

- `solution` 子命令对接 provider `/solutions`（`list` / `get` / `update` / `delete`）：`list` / `get` 匿名读，`update` 整体写入、`delete` 删除，凭据 `QTCONSULT_TOKEN`，或 `QTCONSULT_USERNAME` + `QTCONSULT_PASSWORD` 口令模式，基址走 `QTCONSULT_API_BASE_URL` / `QTCONSULT_AUTH_BASE_URL`
- HTTP 依赖补 `ureq` 2（原已在 `quanttide-agent` 依赖树，lock 零新增包）；`origin_of` 基址派生的单元测试
- 四个转换命令补 `--input` / `--output` 长参数（`-i` / `-o` 仍可用）——README 与两份 dev-guide 的示例本来就按长参数写，代码补上后文档与实现一致

## [v0.1.0-alpha.1] - 2026-12-14

### 新增

- **CLI**：Rust 命令行工具 `qtconsult`，支持 requirement / research / decision / execution 四个命令，对应咨询方法论的四阶段作业流（需求澄清、调研分析、决策方案、执行跟踪）
  - 每个命令读 Markdown 记录 → LLM 生成 JSON 结构化输出
  - 基于 `quanttide-agent` Rust crate 调 DeepSeek API
- `docs/dev-guide/index.md`：代码落位与一次转换的流程
- `ROADMAP.md`：现状、四阶段待办、目标数据结构与达成标志
