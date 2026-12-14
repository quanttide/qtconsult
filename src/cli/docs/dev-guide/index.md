# 开发指南

`qtconsult` 是量潮咨询的命令行工具。四阶段转换的输入是 Markdown 记录、输出是结构化 JSON，由 LLM 完成；另有 `solution` 子命令对接 provider 维护方案契约。提示词、HTTP 与写盘逻辑都在 `src/main.rs`。

命令怎么用、四个命令各管什么，见 [README](../../README.md)。当前实现状态、待办与目标数据结构见 [路线图](../../ROADMAP.md)。

## 代码落位

```text
src/cli/
├── src/main.rs     全部实现：clap 定义四阶段转换与 solution 维护子命令 + run_llm（DeepSeek）+ md_to_file（读 Markdown、写目标文件）+ provider HTTP（ureq：/solutions 读写与口令登录）
├── Cargo.toml      依赖 clap、quanttide-agent（LLM 客户端）与 ureq（provider HTTP）
├── docs/dev-guide/ 本文
├── README.md       用法与命令结构
└── CHANGELOG.md    变更记录
```

## 一次转换怎么走

`qtconsult requirement --input <md> --output <file>` → clap 解析出子命令 → `md_to_file` 读入 Markdown → `run_llm` 以「将以下 Markdown 解析为 JSON requirement 结构，只输出结果」调 DeepSeek（`DEEPSEEK_API_KEY` 必需）→ 建父目录、写文件、把内容打到标准输出。

无状态：不读缓存、不记历史、不校验产出形状。四个子命令的唯一差别是提示词里的目标字段。

## 文档怎么分

使用与命令结构在 README；实现现状、待办与目标结构在本目录的路线图。用户侧目前没有独立手册——这份 CLI 还处在「四命令能转格式、目录结构未实现」的阶段，写使用手册会先于实现。
