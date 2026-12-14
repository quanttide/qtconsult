# 路线图

## 现状

四个子命令的骨架与 Markdown 转换已实现（`src/main.rs`）：`requirement` / `research` / `decision` / `execution` 各为 clap 子命令，经 LLM 转成 JSON，写入 `--output` 指定的文件。

与目标结构的两处差距：输出路径由调用方显式给出，未落 `data/consult/<client>/` 结构；`workspace` 参数与默认值尚不存在。

方案维护已实现：`solution list|get|create|update|delete` 走 qtcloud-consult 数据面（标准库模型 + qtcloud-consult 仓储，读匿名、写凭据），方案事实源在 qtcloud-consult 数据面，不落本地结构；旧 qtconsult provider 的 `/solutions` 路由待数据迁移验收后退役。

## 待办

### 阶段一：需求澄清

- [ ] `requirement show` 查看当前需求记录
- [ ] 数据目录 `data/consult/` 自动创建
- [ ] `workspace` 参数解析（当前无此参数，输出路径全由 `--output` 指定）

### 阶段二：调研分析

- [ ] `research list` 列出所有工作空间的调研记录
- [ ] 调研发现按领域自动归组

### 阶段三：决策方案

- [ ] `decision show` 查看方案对比与客户倾向
- [ ] 客户沟通记录按时间线归并

### 阶段四：执行跟踪

- [ ] 任务清单索引 `execution/index.json`
- [ ] 单个任务记录 `execution/tasks/<id>.json`
- [ ] 推进进度与阻塞状态流转

## 目标数据结构（未实现）

当前每个命令只写调用方指定的单个文件，下列结构尚未实现：

```
data/consult/
  <client>/
    requirement.json
    research.json
    decision.json
    execution/
      index.json
      tasks/<id>.json
```

## 达成标志

- 四个命令在不传 `--output` 时按上述结构落盘；
- `requirement show` / `research list` / `decision show` 能从该结构读回；
- `requirement.json` 含客户诉求、现状与确认状态；`research.json` 含调研发现、领域归属与因果依赖；`decision.json` 含候选方案、对比维度、客户倾向与沟通记录——三条须给出样例文件作为证据，不接受「提示词已要求」；
- 执行跟踪的任务状态能改并留记录。
