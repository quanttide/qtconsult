# 开发者指南

本目录记现行实现的设计取舍与上线配置，给维护本仓的人读。不进公开文档站（`docs/myst.yml` 未注册），里面有桶名、函数与网关的部署配置。产品定位与用户旅程见[介绍](../intro/index.md)，对外可见的行为与接口见[用户指南](../user-guide/index.md)与[API参考](../api-references/provider.md)。

- [CLI](./cli.md) —— 命令行：四阶段命令、方案契约维护、一次转换、字段契约、发布与安装
- [Provider](./provider.md) —— 数据面：身份、落桶、认领与判定、实施反馈、存储与运维、部署与网关
- [Studio](./studio.md) —— 工作台：页面结构、数据契约、环境配置与部署
- [Studio 交互模型规范](./studio-interaction-model.md) —— 领域模型、工作流模型与 WorkItem 投影；工作关系与风险两个维度、责任分配与生成规则
- [Lite](./lite.md) —— 方案站：只读方案文档与部署配置
- [Site](./site.md) —— 官网：咨询服务介绍与部署配置
- [Docs](./docs.md) —— 产品文档站：桶、CDN 与两条发布链路
- [上线拓扑与配置记录](./deployment.md) —— 跨端拓扑与未尽事项
