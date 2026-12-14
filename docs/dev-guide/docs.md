# Docs

Docs 是产品文档站（`docs.consult.quanttide.com`），MyST 构建：介绍、用户指南、API参考与开发者指南，站点目录由 `docs/myst.yml` 决定，注册了的页才构建、才公开。

## 部署

两条发布链路，触发条件不同：`docs/` 合入 `main` 发 GitHub Pages（预览可见），推 `docs/*` tag 发 OSS + CDN（正式发布）。

- 桶 `<docs桶>`：公共读、桶级 BlockPublicAccess 关闭、静态网站托管（`IndexDocument=index.html` + `SupportSubDir=true`，多页站点的 `/user-guide/` 这类子目录才回得到首页）；`ErrorDocument` 指向 `404.html`。
- CDN 域名 `docs.consult.quanttide.com`，回源桶域名；`https_force=on`、`tls13=on`、`gzip=on`、`set_req_host_header` 指向桶域。证书 `acme.sh` 单域名签发（ZeroSSL ECC，DNS-01），续期脚本已挂 `--reloadcmd`。
- DNS：`docs.consult` CNAME 到 CDN 加速域名。
- 发布：推 `docs/*` tag 触发 `.github/workflows/deploy-docs.yml`（`myst build --html` → ossutil 分流上传 → 刷新 CDN）。工作流只覆盖上传、不删对象：删页或改页名后要手动清桶里残留的旧对象，否则旧 URL 仍然 200。首版内容为手动上传（`cp index.html 404.html` 后按入口 no-cache / `_assets/` 长缓存分流），工作流与 qtcloud-data 的 `deploy-docs.yml` 只差桶名与域名。
- 预览链路：`.github/workflows/deploy-docs-preview.yml`，`docs/**` 或该 workflow 自身合入 `main` 即构建发布到 `https://quanttide.github.io/qtconsult/`，`BASE_URL=/qtconsult` 对子路径，`--ci` 不启服务。它不碰桶也不刷 CDN；正式域名 `docs.consult.quanttide.com` 仍由 tag 那条链路更新。
