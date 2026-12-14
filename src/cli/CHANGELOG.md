# Changelog

## [v0.1.0-alpha.1] - 2026-12-14

### 新增

- **CLI**：Rust 命令行工具 `qtconsult`，支持 requirement / research / decision / execution 四个命令，对应咨询方法论的四阶段作业流（需求澄清、调研分析、决策方案、执行跟踪）
  - 每个命令读 Markdown 记录 → LLM 生成 JSON 结构化输出
  - 基于 `quanttide-agent` Rust crate 调 DeepSeek API
- `docs/dev-guide/index.md`：代码落位与一次转换的流程
- `ROADMAP.md`：现状、四阶段待办、目标数据结构与达成标志
