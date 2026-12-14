# 量潮咨询命令行工具

CLI 按咨询方法论的四阶段作业流组织：需求澄清 → 调研分析 → 决策方案 → 执行跟踪。每个阶段把一份 Markdown 记录转成结构化数据（JSON），供看板读取与归档。

- 顾问写 Markdown 记录一线信息、方案与任务
- CLI 解析 Markdown，提取结构化字段
- 结构化文件供版本管理、状态流转、自动化校验

## 命令结构

```
qtconsult
│
├── requirement                 # 需求澄清：客户要什么、现状是什么、确认到哪一步
├── research                    # 调研分析：调研发现、领域归属、因果与依赖
├── decision                    # 决策方案：候选方案、对比维度、客户倾向、沟通记录
├── execution                   # 执行跟踪：任务、责任人、进度、阻塞
└── solution                    # 方案契约：对接 provider /solutions
    ├── list                    # 列全部契约（匿名）
    ├── get <name>              # 取单个契约（匿名）
    ├── update <name> -f <file> # 整体写入，不合并（需登录凭据）
    └── delete <name>           # 删除契约（需登录凭据）
```

## 用法

```bash
qtconsult requirement -i <记录.md> -o <requirement.json>
qtconsult solution list
qtconsult solution get vibe-coding
qtconsult solution update ai-coding --file ai-coding.json
qtconsult solution delete ai-coding
```

四个转换子命令的调用方式一致：`-i` 指定 Markdown 输入，`-o` 指定输出文件，父目录不存在时自动创建。转换由 LLM 完成，需要设置 `DEEPSEEK_API_KEY`。

方案契约的读走匿名接口，写要登录凭据：`QTCONSULT_TOKEN` 直接给 token，或 `QTCONSULT_USERNAME` 加 `QTCONSULT_PASSWORD` 走身份云口令模式。基址 `QTCONSULT_API_BASE_URL` 默认 `https://api.quanttide.com/qtconsult`，身份云基址默认由它派生 `/qtcloud-auth`，`QTCONSULT_AUTH_BASE_URL` 可覆盖。`update` 整体覆盖不合并，`delete` 只删契约对象（认领与反馈不动）；字段必填与 `name` 一致性由服务端校验。样例方案删掉后冷启动会被种子补回，正式删要重打代码包。

## 开发

实现状态、待办与达成标志见 [ROADMAP.md](ROADMAP.md)；代码落位与一次转换怎么走见 [docs/dev-guide/](docs/dev-guide/index.md)。
