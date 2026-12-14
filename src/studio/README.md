# QtConsult Studio

量潮咨询的工作空间，Flutter Web。左侧导航按工作关系切换分区；方案模型接入标准库 `quanttide_consult` 六字段契约，不再有独立的方案管理页。

## 主线

1. **工作空间**从领域事实投影 `WorkItem`，默认进入 `待我处理`；左侧一级导航只放工作关系分区——`我的工作` 下是 `待我处理 / 等待他人`，`团队` 下是 `待认领`，导航项带数量，有已阻塞或已逾期时数字徽标变红；风险（已阻塞 / 已逾期 / 即将到期）作为标记、筛选与排序依据。`暂无待办` 不占一级导航，在待我处理页底部作为次要区出现。
2. 每条工作项回答：这是什么、为什么在这里、责任与等待对象、现在能做什么；主操作直接触发领域命令，完成后重新投影。
3. **Engagement 详情页是工作上下文**：顶部「当前工作」由投影 `WorkItem` 生成，显示责任、截止、完成条件与唯一主操作；同一实施按身份呈现不同视图（FDE 执行、方案作者评估反馈、管理者只读）；随后是工作记录（步骤、交付物、验收、反馈）与方案依据（标题、说明、验收标准）；阶段条只做进度指示，阶段推进收在底部「阶段管理」折叠区。
4. **方案登记不再独立成页**：`登记新方案` 是侧边栏底部的动作按钮，不是导航项；表单按标准库契约填 `name` / `parent` / `title` / `description` / `content`，校验走 `validateForCreate`；方案详情展示正文与 `criteria` 提取的验收标准；当前身份固定显示在底部。

交互模型、动作规则与投影规则见 `docs/dev-guide/studio-interaction-model.md`。数据暂存在内存（`lib/stores/workbench_store.dart` 的样例），方案是标准库 `Solution` 对象；provider 加 engagement 资源后换成接口读取。

## 运行

```bash
flutter run -d chrome
```

## 代码检查

```bash
flutter analyze
flutter test
```
