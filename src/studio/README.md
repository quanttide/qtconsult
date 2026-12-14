# QtConsult Studio

量潮咨询的 Engagement 工作台，Flutter Web。按阶段看每个实施到哪一步，点进去推进主线。

## 主线

1. 首页按当前阶段分组列出全部 Engagement：方案匹配 → 报价签约 → 实施 → 验收 → 反馈 → 沉淀。
2. 详情页五件事：阶段推进、步骤勾选、交付物挂载、验收结论、实施反馈。
3. 硬门槛：报价签约退出前挂报价单，实施退出前有交付物，验收通过后才出现反馈入口，反馈提交后才能进沉淀；推进必须写说明。

数据暂存在内存（`lib/stores/engagement_store.dart` 的样例），provider 加 engagement 资源后换成接口读取。

## 运行

```bash
flutter run -d chrome
```

## 代码检查

```bash
flutter analyze
flutter test
```
