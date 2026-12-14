# 上线拓扑与配置记录

各端的部署配置按 scope 记在对应页：[Provider](./provider.md)（函数计算与 API 网关）、[Lite](./lite.md)、[Site](./site.md)、[Studio](./studio.md)、[Docs](./docs.md)。本页只留跨端拓扑与未尽事项。

## 拓扑

```
浏览器
 ├─ consult.quanttide.com         CDN → oss://<site桶>（静态站，2026-12-10 前直挂 OSS 无 TLS）
 ├─ lite.consult.quanttide.com     CDN → oss://<lite桶>（静态站，构建期注入后端基址）
 ├─ studio.consult.quanttide.com   CDN → oss://<studio桶>（Flutter Web）
 ├─ docs.consult.quanttide.com    CDN → oss://<docs桶>（MyST 文档站）
 └─ api.quanttide.com/qtconsult/*  API 网关 → FC：<函数名> → oss://<数据桶>
```

## 待补

- provider 镜像路径未启用：仓内有 `Dockerfile`，但 ACR 推送凭证不在手，故本次改走 FC 代码包（`custom.debian12`）。改用镜像时需建镜像仓库 `<镜像仓库>` 并补 `deploy-provider.yml`。
- Studio 走登录：账号密码换 `access_token`（`POST /qtcloud-auth/oauth/token`），认领页读 `GET /claims`；共享写令牌已删除，`PUT /solutions/{name}` 与卡片写操作都要带登录凭据。登录页与认领、反馈的写入口已在 Studio 落地；方案上传与卡片写操作没有界面入口，只能走接口或直传对象。
- 网关缺实施反馈路由：`POST /feedbacks`、`GET /feedbacks`、`GET /feedbacks/{id}` 未建 API，网关路由表只有 healthz、solutions、claims 七支；线上访问 `/qtconsult/feedbacks` 仍返 404。
- 网关缺 DELETE 方案路由：provider 已有 `DELETE /solutions/{name}`（CLI `solution delete` 用它），网关未建 API，线上返 404 空体。控制台补路由——`Authorization` 透传三件套与 PUT 同配，改完 `DeployApi`——并把行补进 `provider.md` 的路由表。
- terraform 未纳管：本轮 FC 函数与网关 API 均为手动配置，terraform init 因 provider 镜像不可达未能执行；后续纳管需 `terraform import` 现有资源。
- 遗留探针：调试期建的两个透传探针未能删除（其一报 `DependencyViolationApi`，另一个触发器已删、函数仍在），需在控制台清理。
