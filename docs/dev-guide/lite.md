# Lite

Lite 是方案站（`lite.consult.quanttide.com`）：底部双导航，**方案**公开看卡片清单与详情、**我的**登录后看账号；只渲染 provider 下发的契约，不写死任何标准。

## 部署

- 桶 `<lite桶>`，CDN 域名 `lite.consult.quanttide.com`，SPA 回退到 `index.html`。
- 后端基址与身份云基址构建期注入：`QTCLOUD_CONSULT_PROVIDER_URL=https://api.quanttide.com/qtcloud-consult`、`QTCONSULT_AUTH_BASE_URL=https://api.quanttide.com/qtcloud-auth`（环境变量不带 `VITE_` 前缀，构建时经 vite `define` 映射进 `import.meta.env`）；方案清单读数据面的裸数组。
- 正式构建强制校验（`vite.config.ts` 的 `require-base-urls`）：缺任一变量直接构建失败。此前的故障正是产物带 `http://localhost:8080` 兜底上线，浏览器去连用户本机，页面报 `Failed to fetch`。
