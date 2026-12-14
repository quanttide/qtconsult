# 量潮咨询 Studio 交互模型规范

本文定义 Studio 的交互层：领域模型、工作流模型与工作空间之间如何转换。它不规定页面样式，也不改现有页面；先回答一个问题：

> 系统如何知道一个人现在应该做什么？

当前实现落在 `src/studio/lib/interaction/`，投影测试在 `src/studio/test/work_item_projection_test.dart`。

## 三层模型

| 模型 | 回答的问题 | 在 Studio 里的位置 |
|:--|:--|:--|
| Domain Model | 业务中有哪些对象、事实和关系？ | `Engagement`、标准库 `Solution` 等事实源 |
| Workflow Model | 业务如何推进，有哪些条件和规则？ | 阶段准入退出、状态机、硬门槛、动作规则 |
| Interaction Model | 人现在要做什么，如何完成？ | `WorkItem`、`Action`、`Command` 与工作空间 |

关系如下：

```text
Domain Model
    │
    ▼
Workflow Model
    │
    ├── Action Rules
    └── Responsibility
              │
              ▼
        WorkItem Model
              │
              ▼
        Workspace UI
```

领域模型描述业务是什么，交互模型描述人如何工作。两者相互映射，不能直接等同；`Engagement` 不等于工作项，`Solution` 也不等于方案列表里的一行。

## WorkItem、Action 与 Command

三者不能混为一层：

- **WorkItem**：一个具有责任主体、完成条件和生命周期的工作单元。
- **Action**：完成工作项所需执行的操作；每个工作项有一个主操作。
- **Command**：真正改变领域事实的领域命令。

```text
WorkItem
    │
    ├── Action
    │     ├── type
    │     ├── available
    │     ├── blocked_by[]
    │     └── command
    │
    └── Completion
          │
          ▼
      Command → Domain Facts → 重新投影
```

不是每个领域命令都机械生成一个 WorkItem。例如实施阶段的「挂载交付物」是完成「完成实施交付」这个工作项的 Action，执行 `AddDeliverable` 命令后重新投影，才可能生成「推进到验收」工作项。

### WorkItem 结构

```text
WorkItem
├── id
├── title
├── description
├── sources[]
├── action
│   ├── type
│   ├── label
│   ├── available
│   ├── blocked_by[]
│   └── command
├── responsibility
│   ├── assignee
│   ├── waiting_on
│   └── participants[]
├── deadline
├── risk[]
├── origin
└── state
```

### 字段约束

- **一个领域对象可以生成多个 WorkItem**。例如一个 Engagement 可以同时有“等待客户确认需求”“等待负责人补充报价”“等待 FDE 上传交付物”。
- **一个 WorkItem 可以引用多个领域对象**。例如一个验收工作项同时引用 `Engagement` 与验收参与方。
- `sources` 第一项为主来源，其余为关联来源。
- `action` 描述当前主操作；`available` 与 `blocked_by` 只解释这个主操作的可执行状态。
- `responsibility.assignee` 是对完成工作项负主要责任的人；`waiting_on` 是当前工作推进依赖的对象；`participants` 是需要参与协作、但不承担主要完成责任的人。
- `deadline` 是事实，可空；`risk` 是由事实与时间计算出的结果。
- `origin` 区分投影生成与人工创建。
- 投影生成的 WorkItem 不把业务状态复制一份到自己身上；领域事实一变，重新投影即可。人工创建的 WorkItem 需要自己存生命周期。

## 阻塞针对动作，不针对对象

`blocked_by` 始终解释“当前主操作为什么不可执行”，不能笼统等同于领域对象不能推进。

例如实施阶段还没有交付物时：

```text
WorkItem: 补充交付物
    Action: add_deliverable
        available: true
        blocked_by: []
        command: AddDeliverable

Related Rule: engagement.advance_stage
    available: false
    blocked_by: ['先挂载交付物，再进入验收']
```

「挂载交付物」本身完全可执行；被阻塞的是「推进阶段」这个动作。所以投影此时选择 `add_deliverable` 作为主操作，`blocked_by` 为空；`advance_stage` 的阻断条件记录在动作规则目录里，等交付物补上、重新投影后才生成“推进到验收”工作项。

一个 Engagement 不能推进阶段，但仍然可以上传交付物。动作规则必须逐动作检查前置条件。

## 两个维度

工作关系与风险是两个独立维度，不能混在一个分组里。

### 维度 A：当前工作关系

| 类型 | 含义 |
|:--|:--|
| 待我处理 | 当前行动责任在我 |
| 等待他人 | 当前行动责任在其他人或外部方 |
| 暂无待办 | 正在进行，但当前没有明确的待办动作 |

工作空间默认按这个维度组织。风险是叠加在每条工作项上的标记，不作为并列分组。

### 维度 B：风险状态

| 类型 | 含义 |
|:--|:--|
| 正常 | 在预期时间内，无阻塞 |
| 即将到期 | 接近截止时间 |
| 已逾期 | 超过截止时间 |
| 已阻塞 | 因工作流条件不满足无法继续 |

边界：

- **阻塞**由工作流规则给出：主操作存在但前置条件没满足，`action.blocked_by` 非空。
- **逾期 / 即将到期**只看 `deadline`；没有 deadline 就不产生这两个状态。
- **已阻塞与已逾期可以同时成立**。内部保留全部风险标记，界面展示时取最紧急主标记（阻塞 > 逾期 > 即将到期 > 正常），不丢弃其他原因。
- “即将到期”的阈值由工作流规则按资源类型配置；当前实现默认剩余 3 天。

## 从领域规则到工作项

Workflow Model 同时输出两类结果：

1. **推进检查**：回答“为什么现在不能推进”，即 `advanceBlock` 这类硬门槛结果；
2. **动作建议**：回答“现在应该做什么”，即下一步动作。

两者不能互相替代。例如实施阶段缺少交付物时，推进检查给出“缺交付物”，工作项投影把同一事实转成：

- 阻塞原因：缺少交付物；
- 下一步动作：挂载交付物；
- 行动责任人：实施负责人；
- 完成条件：所需交付物已提交。

生成链路：

```text
Domain Facts
    +
Workflow Rules
    +
Responsibility Assignment
    ↓
WorkItem Projection
    ↓
Actor-specific Filtering
    ↓
Risk Evaluation
    ↓
Workspace View
```

顶层入口需要五个显式输入：

```text
buildWorkspace(
    domain_facts,
    workflow_rules,
    responsibility_assignments,
    actor,
    evaluated_at
) -> Workspace View
```

- `actor` 决定个人工作空间的责任过滤；
- `evaluated_at` 决定期限与风险计算；
- 同样的领域事实、规则、指派、actor 与时间，必须得到同样的投影结果。

纯函数可拆成三段实现，逻辑职责必须分开：

```text
projectWorkItems(domain_facts, rules, responsibility_assignments)
    -> List<WorkItem>
workspaceForActor(items, actor)
    -> List<ActorWorkItem>
evaluateWorkItemRisks(items, evaluated_at)
    -> List<WorkItem>
```

## 动作规则目录

动作规则目录是可测试的规则集合，每条规则包含：

- `id`：规则标识，如 `solution.submit_review`；
- `resource_type`：作用的领域资源类型；
- `action_type`：动作类型；
- `label`：人看到的动作名称；
- `command`：对应执行的领域命令；
- `blocked_by`：前置条件与阻断原因。

当前实现见 `lib/interaction/action_rules.dart`。

### Engagement 初始动作规则

| 当前处境 | 下一步动作 | 动作命令 | 责任默认 | 完成条件 |
|:--|:--|:--|:--|:--|
| 方案匹配 | 推进阶段 | `AdvanceEngagement` | FDE | 写入推进说明，进入报价签约 |
| 报价签约，缺报价单 | 挂载报价单 | `AddDeliverable` | FDE | 存在类型为报价单的交付物 |
| 报价签约，已有报价单 | 推进阶段 | `AdvanceEngagement` | FDE | 写入推进说明，进入实施 |
| 实施，缺交付物 | 挂载交付物 | `AddDeliverable` | FDE | 交付物非空 |
| 实施，已有交付物 | 推进阶段 | `AdvanceEngagement` | FDE | 写入推进说明，进入验收 |
| 验收，缺交付物 | 挂载交付物 | `AddDeliverable` | FDE | 交付物非空 |
| 验收，未通过或未填写 | 填写验收结论 | `SubmitAcceptance` | FDE 组织，客户参与 | 追加一条验收结论 |
| 验收通过 | 推进阶段 | `AdvanceEngagement` | FDE | 写入推进说明，进入反馈 |
| 反馈，未提交反馈 | 提交实施反馈 | `SubmitFeedback` | FDE | 反馈非空 |
| 反馈已提交 | 推进阶段 | `AdvanceEngagement` | FDE | 写入推进说明，进入沉淀 |
| 沉淀 | 无实施者工作项 | — | 方案作者 | 由方案作者迭代方案，工作台不生成实施者待办 |

### Solution 当前不投影工作项

方案模型已接入标准库 `quanttide_consult` 的六字段契约，不带状态、版本与审批流；当前工作台只为 Engagement 投影工作项，方案通过侧边栏「登记新方案」登记，先过 `validateForCreate` 校验。

## 责任分配

阶段和状态只决定“谁有资格行动”，具体责任人必须来自明确的指派关系。

当前模型映射：

| 业务角色 | 事实来源 | 说明 |
|:--|:--|:--|
| FDE / 实施负责人 | `Engagement.owner`，可被显式责任指派覆盖 | 若后续拆出商务负责人，不应继续复用 `owner` 猜执行人 |
| 方案作者 | 显式责任指派，`WorkbenchStore.solutionAuthors` 保存演示指派 | 方案模型本身不带作者字段，不猜人 |
| 客户 | `Engagement.client`，作为验收等流程的参与方 | 不自动视为内部负责人 |

原则：

- 未指派时不能猜一个默认人顶替；应保留“未认领”事实，进入团队待认领池；
- `assignee` 与 `participants` 分开：验收由 FDE 组织，客户参与确认；
- “等待他人”需要明确的等待对象。能从流程规则推导的（如验收等待客户确认）写入 `waiting_on`；需要人工说明的（如等待客户确认某个口径）应作为等待记录挂在领域对象上，不能由阶段硬猜。

## WorkItem 生命周期

| 属性 | 派生工作项 | 人工工作项 |
|:--|:--|:--|
| 创建 | 投影生成 | 用户创建 |
| 完成 | 领域事实变化后不再投影 | 人工标记完成 |
| 状态存储 | 不单独存储；出现在投影中即 `open` | 持久化 `open / completed / cancelled` |
| 消失 | 投影条件不再成立 | 完成后保留，可查记录 |
| 审计 | 领域事件 | 工作项操作记录 |
| 标识 | 规则 id + 资源 id，可重现 | 创建时生成 |

人工工作项区分 `completed` 与 `cancelled`，并保留取消原因，避免关闭原因丢失。

## 工作空间界面规则

- 首页默认进入“待我处理”，按“当前工作关系”组织；左侧一级导航只放工作关系分区——“我的工作”下是待我处理、等待他人，“团队”下是待认领。
- 风险作为标签、筛选与排序依据，不另设一套重复分组；导航项只显示数量，存在已阻塞或已逾期时数字徽标用错误色提示，不改变所属分区。
- “登记新方案”是动作不是分区，作为侧边栏底部按钮；当前身份固定在侧边栏底部，让“待我处理”有明确主语。
- “暂无待办”是待我处理页底部的次要区，不占一级导航；领域阶段、方案说明、验收标准等仍只作为上下文出现。
- 待我处理默认按风险紧急度排序：已阻塞 / 已逾期在前，其次即将到期，最后正常。
- 每条工作项必须回答四件事：这是什么、为什么在这里、责任与等待对象、现在能做什么。主操作只给一个，直接对应 `action.type`。
- **Engagement 详情页是工作上下文，不是领域对象详情表单**。页面以投影出的当前 `WorkItem` 为首要区块，给出当前工作标题、说明、责任人 / 参与方 / 等待对象、截止时间、完成条件与唯一主操作；工作记录（步骤、交付物、验收、反馈）是支撑行动的事实，方案依据（标题、说明、验收标准）是方法论依据。
- 同一 Engagement 随查看者身份呈现不同工作上下文：FDE 执行当前工作项；方案作者在实施反馈提交后进入“评估实施反馈”（打开方案查看反馈并评估方案迭代，不新增派生工作项、不改反馈处理状态）；管理者或其他人员只读查看“查看<阶段>进展”；未指派任务按待认领呈现。
- 阶段条退为业务进度指示，不再承担主要工作导航；阶段推进收在底部「阶段管理」折叠区，是管理操作而不是默认工作入口。主操作完成后重新投影，下一任务若为推进阶段才会出现为当前工作。
- 详情页全页只有一个主按钮层级（当前工作卡片的主操作）；工作记录中的挂载、填写验收、提交反馈退为次要操作，对应动作已是当前任务时隐藏，避免重复主入口。
- 方案不再生成工作项；登记从侧边栏「登记新方案」进入，详情展示标准库契约正文、验收标准、在用项目与实施反馈。

## 待定与边界

### 已确定的方向

- **未指派不伪装成等待他人**：保留未指派事实，团队工作空间单独显示待认领。
- **等待对象不靠阶段硬猜**：流程内等待由规则推导，外部临时等待用轻量等待记录。
- **反馈已处理前不生成假工作项**：在“反馈是否已处理”的事实落地前，不为方案生成“待迭代反馈”工作项。
- **身份不渗透业务规则**：投影把 `actor` 作为显式输入；原型阶段传固定身份，接身份云后不改规则。
- **不急于固化 provider 投影接口**：先以纯函数在 Studio 端实现并测试规则，稳定后再决定是否下沉 provider。

### 仍待定

#### 反馈处理状态如何表达

背景：方案详情可以看到实施反馈，但当前模型没有记录某条反馈是否已被方案作者处理。

选项：只要有反馈就生成工作项；给反馈加处理状态；手工忽略工作项。

影响：只要存在就生成会反复提醒已处理过的反馈；加处理状态要改方案反馈关联；手工忽略会丢审计。

建议：在方案迭代工作项落地前补一条轻量的反馈处理状态或关联，再投影“待评估反馈”工作项；没有该事实前不生成假工作项。

#### 角色映射何时从 `Engagement.owner` 拆开

背景：当前原型把 `Engagement.owner` 当实施负责人/FDE 用；报价、验收组织、客户确认分别涉及不同责任角色。

选项：继续复用 `owner` 作为单一责任入口；为每类动作显式绑定角色；为 `Engagement` 增加角色字段。

影响：继续复用实现最快，但商务负责人或项目负责人兼任时语义会混；显式角色绑定更清晰，需要指派界面与存储。

建议：投影已把责任读取放在可覆盖的 `ResponsibilityAssignment` 上；下一步在真实业务数据出现多角色前，先补齐角色映射表与指派入口，不让 `owner` 直接决定所有动作责任。
