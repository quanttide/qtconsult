# Site

Site 是官网（`consult.quanttide.com`），对外的咨询服务介绍页。

## 部署

- 桶 `<site桶>`，CDN 域名 `consult.quanttide.com`（2026-12-10 前直挂 OSS，HTTPS 握手拿到的是 OSS 默认证书，浏览器判不匹配）。
- 证书：`acme.sh` 单域名签发（ZeroSSL ECC），CDN `cert_type=upload`；续期脚本已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`（HTTP 301 到 HTTPS）、`https_tls_version tls13=on`、`gzip=on`、`set_req_host_header` 指向 OSS 桶域；`back_to_origin_url_rewrite` 把不带扩展名的路径改写为 `/index.html`（深链 `/consultants` 等从 404 状态码改为 200，与 [Studio](./studio.md) 同口径），带扩展名的路径仍回源站，`assets/` 缓存透传不变。
- 缓存靠源站 `Cache-Control`（部署工作流已按入口 no-cache / 静态长缓存分流），CDN 不另配缓存规则。
