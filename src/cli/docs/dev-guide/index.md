# 开发指南

`qtconsult` 是量潮咨询的命令行工具。四阶段转换的输入是 Markdown 记录、输出是结构化 JSON，由 LLM 完成；另有 `solution` 子命令对接 qtcloud-consult 数据面维护方案。转换提示词与写盘在 `src/main.rs`，命令树与 `solution` 子在 `src/lib.rs`。

命令怎么用、四个命令各管什么，见 [README](../../README.md)。当前实现状态、待办与目标数据结构见 [路线图](../../ROADMAP.md)。

## 代码落位

```text
src/cli/
├── src/lib.rs      命令树（四阶段 + solution 五动词）、solution 执行、文件读取、排版与错误
├── src/main.rs     二进制入口：四阶段转换（run_llm / md_to_file）与分发
├── Cargo.toml      依赖 clap、quanttide-agent、quanttide-consult、qtcloud-consult-cli、ureq 等
├── tests/command.rs 命令树形状测试
├── tests/adapter.rs 本地桩服务上的 Adapter 契约测试
├── docs/dev-guide/ 本文
├── README.md       用法与命令结构
└── CHANGELOG.md    变更记录
```

方案模型、存取 Port（`SolutionRepository`）、定位（`Target` / `resolve`）与错误语义来自标准库 `quanttide-consult`；HTTP 仓储来自 `qtcloud-consult` 的库 `HttpSolutionRepository`。本仓不另写 HTTP、模型与定位逻辑。

## 一次转换怎么走

`qtconsult requirement --input <md> --output <file>` → clap 解析出子命令 → `md_to_file` 读入 Markdown → `run_llm` 以「将以下 Markdown 解析为 JSON requirement 结构，只输出结果」调 DeepSeek（`DEEPSEEK_API_KEY` 必需）→ 建父目录、写文件、把内容打到标准输出。

无状态：不读缓存、不记历史、不校验产出形状。四个子命令的唯一差别是提示词里的目标字段。

## 文档怎么分

使用与命令结构在 README；实现现状、待办与目标结构在本目录的路线图。用户侧目前没有独立手册——这份 CLI 还处在「四命令能转格式、目录结构未实现」的阶段，写使用手册会先于实现。
