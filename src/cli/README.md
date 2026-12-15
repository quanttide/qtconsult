# 量潮咨询命令行工具

CLI 按咨询方法论的四阶段作业流组织：需求澄清 → 调研分析 → 决策方案 → 执行跟踪。每个阶段把一份 Markdown 记录转成结构化数据（JSON），供看板读取与归档。

- 顾问写 Markdown 记录一线信息、方案与任务
- CLI 解析 Markdown，提取结构化字段
- 结构化文件供版本管理、状态流转、自动化校验

## 安装

### 方式一：从 crates.io 装

```bash
cargo install qtconsult-cli --version 0.1.0-alpha.3
```

预发布版不会被裸 `cargo install qtconsult-cli` 选中（版本匹配跳过 prerelease），要显式给 `--version`；正式版发布后裸命令即可。

### 方式二：从源码装

```bash
cargo install --git https://github.com/quanttide/qtconsult --tag cli/v0.1.0-alpha.3 qtconsult-cli
```

### 方式三：下载预编译二进制

从 [GitHub Releases](https://github.com/quanttide/qtconsult/releases) 下载对应平台的压缩包：

| 平台 | 架构 | 文件 |
|------|------|------|
| Linux | x86_64 | `qtconsult-x86_64-unknown-linux-gnu.tar.gz` |
| Linux | ARM64 | `qtconsult-aarch64-unknown-linux-gnu.tar.gz` |
| macOS | Intel | `qtconsult-x86_64-apple-darwin.tar.gz` |
| macOS | Apple Silicon | `qtconsult-aarch64-apple-darwin.tar.gz` |
| Windows | x86_64 | `qtconsult-x86_64-pc-windows-msvc.tar.gz` |

## 命令结构

```
qtconsult
│
├── requirement                 # 需求澄清：客户要什么、现状是什么、确认到哪一步
├── research                    # 调研分析：调研发现、领域归属、因果与依赖
├── decision                    # 决策方案：候选方案、对比维度、客户倾向、沟通记录
├── execution                   # 执行跟踪：任务、责任人、进度、阻塞
└── solution                    # 方案：五动词（与 qtcloud-consult 同一套命令形状）
    ├── list [--parent <name>]  # 列清单（读公开）
    ├── get <target>            # 看一条：id 或 name（读公开）
    ├── create <file>           # 新建（需登录凭据）
    ├── update <target> <file>  # 整条替换（需登录凭据）
    └── delete <target>         # 删除（需登录凭据）
```

## 用法

```bash
qtconsult requirement -i <记录.md> -o <requirement.json>
qtconsult solution list
qtconsult solution get vibe-coding
qtconsult solution create ai-coding.json
qtconsult solution update ai-coding ai-coding.json
qtconsult solution delete ai-coding
```

四个转换子命令的调用方式一致：`-i` 指定 Markdown 输入，`-o` 指定输出文件，父目录不存在时自动创建。转换由 LLM 完成，需要设置 `DEEPSEEK_API_KEY`。

方案子命令指向自己的 provider（默认 `https://api.quanttide.com/qtconsult`），与 `qtcloud-consult` 命令行同一套命令形状、定位与错误语义：`--provider` / `--auth` 或 `QTCONSULT_PROVIDER_URL` / `QTCONSULT_AUTH_URL` 配 provider 与身份云地址，默认 `https://api.quanttide.com/qtconsult` 与 `https://api.quanttide.com/qtcloud-auth`。读公开，写要登录凭据：优先 `QTCONSULT_TOKEN`，否则读身份云的共享登录状态 `~/.config/quanttide/credentials.json`（`QTCLOUD_CREDENTIALS` 可改路径，与 `qtcloud-consult` 命令行共用），再退回 `QTCONSULT_USERNAME` 加 `QTCONSULT_PASSWORD` 口令模式。`update` 整体替换不合并，文件里的 `id` 与目标不一致直接报错；`create` 的 `id` 可省，服务端生成。

## 开发

实现状态、待办与达成标志见 [ROADMAP.md](ROADMAP.md)；代码落位与一次转换怎么走见 [docs/dev-guide/](docs/dev-guide/index.md)。
