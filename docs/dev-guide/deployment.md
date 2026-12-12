# 上线拓扑与配置记录

三端各自落点，以及 2026-12-09 首次把 provider 与 studio 真正接到线上的实际配置。网关为手动配置，此处为审计记录（与 qtcloud-crowd 同惯例）。

## 拓扑

```
浏览器
 ├─ consult.quanttide.com         CDN → oss://qtconsult-site（静态站，2026-12-10 前直挂 OSS 无 TLS）
 ├─ lite.consult.quanttide.com     CDN → oss://qtconsult-lite（静态站，构建期注入后端基址）
 ├─ studio.consult.quanttide.com   CDN → oss://qtconsult-studio（Flutter Web）
 ├─ docs.consult.quanttide.com    CDN → oss://qtconsult-docs（MyST 文档站）
 └─ api.quanttide.com/qtconsult/*  API 网关 → FC：qtconsult-prod → oss://qtconsult-provider
```

## Provider（函数计算）

| 项 | 值 |
|----|-----|
| 函数名 | `qtconsult-prod`（FC 3.0，`custom.debian12`） |
| 代码包 | `oss://qtconsult-provider/code/qtconsult-provider-<日期>.zip`（静态编译二进制 + `bootstrap` + `fixtures/`） |
| 服务角色 | `acs:ram::<账号>:role/qtconsult-fc`（读代码包与数据桶） |
| 端口 | 9000（`QTCONSULT_ADDR=:9000`，与 FC 健康检查口径一致） |
| 健康检查 | `GET /healthz`，失败 3 次判实例未起 |
| 内存 / CPU / 并发 | 1024MB / 1 核 / 10 |

环境变量（凭证不在函数配置里写死，走角色注入的 `ALIBABA_CLOUD_*`）：

| 变量 | 值 |
|------|-----|
| `QTCONSULT_STORAGE` | `s3` |
| `QTCONSULT_S3_BUCKET` | `qtconsult-provider` |
| `QTCONSULT_S3_ENDPOINT_URL` | `oss-cn-hangzhou.aliyuncs.com` |
| `QTCONSULT_FIXTURES_DIR` | `./fixtures` |
| `QTCONSULT_API_BASE_URL` | `https://api.quanttide.com`（派生身份云 `<base>/qtcloud-auth`） |
| `QTCONSULT_LOG_FORMAT` | `json` |

打包口径：`CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w"`，zip 根目录放 `bootstrap`（`exec ./qtconsult-server`）、`qtconsult-server`、`fixtures/`（取自 `assets/fixtures`）。

启动时 `seedSolutions()` 用代码包里的 `fixtures/` 补齐桶内缺失的对象，只补缺不覆盖。因此**改方案名或删方案，必须同时重打代码包**——否则下一次冷启动会把删掉的对象按旧 `fixtures/` 补回来（现网发生过一次：`ai-coding` 改名 `vibe-coding` 后又被补出重复方案）。只改正文不受影响：桶里有对象就不会被覆盖。

## API 网关路由

组：`qtcloud`（`34c138c4bec1405d942a57d9bb5ede37`），AuthType `ANONYMOUS`，后端 `http://qtconsult-prod-<id>.cn-hangzhou.fcapp.run`。

| API 名 | 请求路径 | 方法 | 后端路径 |
|--------|----------|------|----------|
| `qtconsult-healthz` | `/qtconsult/healthz` | GET | `/healthz` |
| `qtconsult-solutions` | `/qtconsult/solutions` | GET | `/solutions` |
| `qtconsult-solution` | `/qtconsult/solutions/{slug}` | GET | `/solutions/{slug}` |
| `qtconsult-claims` | `/qtconsult/claims` | GET | `/claims` |
| `qtconsult-claims-post` | `/qtconsult/claims` | POST | `/claims` |
| `qtconsult-claims-mark` | `/qtconsult/claims/{solution}/acceptance` | PUT | `/claims/{solution}/acceptance` |

`/claims/all`（管理员台账）与 `/admin/claims/{owner}/{solution}/acceptance`（管理员复核）已随 v0.3.1 删除：判定归认领人，不再有第二个判定入口，也没有共享写令牌。这两支网关路由待清理（删除时若报 `DependencyViolationApi`，先在控制台解绑）。

要点：

- **`Authorization` 头不会自动透传**。需要 `RequestParameters`（`Location=HEAD`）、`ServiceParameters`（`Location=HEAD`）与 `ServiceParametersMap`（`RequestParameterName` → `ServiceParameterName`）三件一起给；缺 `ServiceParametersMap` 会报 `Parameters must be fully mapped`。已给 `claims*` 四支配置，认领与验收入口依赖它。
- 参数是 JSON **数组**串，不是 `{"RequestParameter": [...]}` 包裹体（后者只在 `DescribeApi` 响应里出现）。
- 改配置后必须 `DeployApi`（`StageName=RELEASE`），否则线上 404。
- 网关对浏览器预检返回 `Access-Control-Allow-Origin: *`，跨域不需要额外配置。

## Lite（静态站）

- 桶 `qtconsult-lite`，CDN 域名 `lite.consult.quanttide.com`，SPA 回退到 `index.html`。
- 后端基址**构建期注入**：`QTCONSULT_API_BASE_URL=https://api.quanttide.com/qtconsult`（环境变量不带 `VITE_` 前缀，构建时经 vite `define` 映射进 `import.meta.env`）。
- 正式构建强制校验（`vite.config.ts` 的 `require-api-base-url`）：缺变量直接构建失败。此前的故障正是产物带 `http://localhost:8080` 兜底上线，浏览器去连用户本机，页面报 `Failed to fetch`。

## Site（静态站）

- 桶 `qtconsult-site`，CDN 域名 `consult.quanttide.com`（2026-12-10 前直挂 OSS，HTTPS 握手拿到的是 OSS 默认证书 `CN=cn-hangzhou.oss.aliyuncs.com`，浏览器判不匹配）。
- 证书：`acme.sh` 单域名签发（ZeroSSL ECC），CDN `cert_type=upload`；续期脚本 `~/.acme.sh/deploy-cdn-cert-consult-site.sh` 已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`（HTTP 301 到 HTTPS）、`https_tls_version tls13=on`、`gzip=on`、`set_req_host_header` 指向 OSS 桶域；`back_to_origin_url_rewrite` 把不带扩展名的路径改写为 `/index.html`（深链 `/consultants` 等从 404 状态码改为 200，与 studio 同口径），带扩展名的路径仍回源站，`assets/` 缓存透传不变。
- 缓存靠源站 `Cache-Control`（部署工作流已按入口 no-cache / 静态长缓存分流），CDN 不另配缓存规则。

## Studio（Flutter Web）

- 桶 `qtconsult-studio`，CDN 域名 `studio.consult.quanttide.com`（2026-12-09 前直挂 OSS，无 TLS）。
- 证书：`acme.sh` 单域名签发（`*.quanttide.com` 与 `*.cloud.quanttide.com` 均不覆盖两层子域），CDN 绑定 `cert_type=upload`；续期脚本 `~/.acme.sh/deploy-cdn-cert-consult-studio.sh` 已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`、`https_tls_version tls13=on`、`gzip=on`、SPA 回退（`/` 与未知路径均回 `index.html`）、`set_req_host_header` 指向 OSS 桶域。
- 缓存：上传脚本按文件分流——`index.html`、`flutter_service_worker.js`、`version.json`、`manifest.json` 为 `no-cache`，其余 `max-age=31536000`。改版后必须刷新 CDN（`main.dart.js` 文件名不带 hash）。
- 后端基址由 `dart run environment_config:generate` 注入，取仓库变量 `QTCONSULT_PROVIDER_URL`（现为 `https://api.quanttide.com/qtconsult`）。变量缺失时构建产物只显示「未配置 provider 地址」页——这是 studio 首屏空白的一个已发生成因。

## Docs（MyST 文档站）

两条发布链路，触发条件不同：`docs/` 合入 `main` 发 GitHub Pages（持续可见），推 `docs/*` tag 发 OSS + CDN（正式发布）。

- 桶 `qtconsult-docs`：公共读、桶级 BlockPublicAccess 关闭、静态网站托管（`IndexDocument=index.html` + `SupportSubDir=true`，多页站点的 `/user-guide/` 这类子目录才回得到首页）；`ErrorDocument` 指向 `404.html`。
- CDN 域名 `docs.consult.quanttide.com`，回源桶域名；`https_force=on`、`tls13=on`、`gzip=on`、`set_req_host_header` 指向桶域。证书 `acme.sh` 单域名签发（ZeroSSL ECC，DNS-01），续期脚本 `~/.acme.sh/deploy-cdn-cert-docs-consult.sh` 已挂 `--reloadcmd`。
- DNS：`docs.consult` CNAME 到 CDN 加速域名。
- 发布：推 `docs/*` tag 触发 `.github/workflows/deploy-docs.yml`（`myst build --html` → ossutil 分流上传 → 刷新 CDN）。工作流只覆盖上传、不删对象：**删页或改页名后要手动清桶里残留的旧对象**（如删 `dev-guide/roadmap.md` 后 `ossutil rm oss://qtconsult-docs/dev-guide/roadmap/ -r -f`），否则旧 URL 仍然 200。首版内容为手动上传（`cp index.html 404.html` 后按入口 no-cache / `_assets/` 长缓存分流），工作流与 qtcloud-data 的 `deploy-docs.yml` 只差桶名与域名。
- 预览链路：`.github/workflows/deploy-docs-preview.yml`，`docs/**` 或该 workflow 自身合入 `main` 即构建发布到 `https://quanttide.github.io/qtconsult/`，`BASE_URL=/qtconsult` 对子路径，`--ci` 不启服务。它不碰桶也不刷 CDN；正式域名 `docs.consult.quanttide.com` 仍由 tag 那条链路更新。

## 待补

- **provider 镜像路径未启用**：仓内有 `Dockerfile`，但 ACR 推送凭证不在手，故本次改走 FC 代码包（`custom.debian12`）。改用镜像时需建 ACR 仓库 `quanttide/qtconsult-provider` 并补 `deploy-provider.yml`。
- **Studio 走登录**：账号密码换 `access_token`（`POST /qtcloud-auth/oauth/token`），认领页读 `GET /claims`；共享写令牌已删除，`PUT /solutions/{name}` 与卡片写操作都要带登录凭据。登录页与写入口已在 Studio 落地。
- **网关缺实施反馈路由**：`POST /feedbacks`、`GET /feedbacks`、`GET /feedbacks/{id}` 未建 API，上表只有 healthz、solutions、claims 六支；线上访问 `/qtconsult/feedbacks` 仍返 404。
- **terraform 未纳管**：本轮 FC 函数与网关 API 均为手动配置，terraform init 因 provider 镜像不可达未能执行；后续纳管需 `terraform import` 现有资源。
- **遗留探针**：调试期建的 `qtconsult-echo`（指向 httpbin 的透传探针）与 `qtconsult-probe` 函数未能删除（前者报 `DependencyViolationApi`，后者触发器已删、函数仍在），需在控制台清理。
