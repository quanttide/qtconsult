# 上线拓扑与配置记录

各端的部署配置按 scope 记在对应页：[Provider](./provider.md)（函数计算与 API 网关）、[Lite](./lite.md)、[Site](./site.md)、[Studio](./studio.md)、[Docs](./docs.md)。本页只留跨端拓扑与未尽事项。

## 拓扑

```
浏览器
 ├─ consult.quanttide.com         CDN → oss://<site桶>（静态站，2026-12-10 前直挂 OSS 无 TLS）
 ├─ lite.consult.quanttide.com     CDN → oss://<lite桶>（静态站，构建期注入后端基址）
 ├─ studio.consult.quanttide.com   CDN → oss://<studio桶>（Flutter Web）
 ├─ docs.consult.quanttide.com    CDN → oss://<docs桶>（MyST 文档站）
 ├─ api.quanttide.com/qtconsult/*  API 网关 → FC：<函数名> → oss://<数据桶>
 └─ api.quanttide.com/qtcloud-consult/*  API 网关 → qtcloud-consult 数据面（方案契约）
```

## 待补

- provider 镜像路径未启用：仓内有 `Dockerfile`，但 ACR 推送凭证不在手，故本次改走 FC 代码包（`custom.debian12`）。改用镜像时需建镜像仓库 `<镜像仓库>` 并补 `deploy-provider.yml`。
- Studio 走登录：账号密码换 `access_token`（`POST /qtcloud-auth/oauth/token`），认领页读 `GET /claims`；共享写令牌已删除，卡片写操作要带登录凭据。方案契约读写已切到 qtcloud-consult 数据面，Studio 的 `GET /solutions` 走 `QTCLOUD_CONSULT_PROVIDER_URL` 独立基址；provider 的 `QTCONSULT_SOLUTIONS_BASE_URL` 指向该数据面（空则按 `QTCONSULT_API_BASE_URL` 派生），provider 的 `/solutions` 是五动词 id 寻址契约（与数据面同形，供 `qtconsult-cli` 调用）。登录页与认领、反馈的写入口已在 Studio 落地，方案上传没有界面入口，走 CLI 或接口。
- 网关缺实施反馈路由：`POST /feedbacks`、`GET /feedbacks`、`GET /feedbacks/{id}` 未建 API，路由表里没有这三支；线上访问 `/qtconsult/feedbacks` 仍返 404。
- terraform 未纳管：本轮 FC 函数与网关 API 均为手动配置，terraform init 因 provider 镜像不可达未能执行；后续纳管需 `terraform import` 现有资源。
- 遗留探针：调试期建的两个透传探针未能删除（其一报 `DependencyViolationApi`，另一个触发器已删、函数仍在），需在控制台清理。
