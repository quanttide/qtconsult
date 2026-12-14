# Studio

Studio 是咨询团队的工作台，Flutter Web，落在 `studio.consult.quanttide.com`。登录后读自己的认领、看咨询团队的工作区与项目、查看与提交实施反馈。

## 登录

账号密码走身份云口令模式（`POST /qtcloud-auth/oauth/token`）换 `access_token`，之后每个请求带 `Authorization: Bearer`。Studio 不传用户 ID，provider 侧按 token 回查身份云认人。登录态是内存里的一个 token，刷新页面即退出。

## 页面结构

只有一个 `MaterialApp` 和一层 `home`：provider 地址为空时提示怎么生成配置，没有 token 时进登录页，有 token 时进「我的认领」。页面之间用 `Navigator.push` 加 `MaterialPageRoute`，没有路由表。

0.4.0 删掉看板之后，`bloc`、`go_router`、`quanttide_project` 三项依赖仍留在 `pubspec.yaml` 里，代码不再引用。新页面按 `StatefulWidget` 持 `Future`、`FutureBuilder` 渲染的方式写。

## 一页三态

每页一个 `Scaffold` 加 `AppBar`，数据走 `FutureBuilder`：加载中转圈，出错给错误文案加「重试」，清单为空给一句空态。

## 入口

首页是「我的认领」，顶部图标进咨询团队与实施反馈，右下角浮动按钮登记认领；实施反馈页右下角浮动按钮提交反馈。

- 我的认领：原 provider 的 `GET /claims` 与 qtcloud-consult 数据面的 `GET /solutions` 拼成清单，显示方案、企业、三样产品、认领人与验收进度
- 咨询团队：`GET /workspaces` 列工作区，点进去按 `GET /workspaces/{workspace_id}/projects` 列该工作区的项目
- 实施反馈：`GET /feedbacks` 列方案、企业、提交时间与效果摘要，点开看效果全文、成果链接与问题反馈
- 登记认领、提交反馈：提交成功后回到列表并刷新

两个表单的方案下拉从 qtcloud-consult 数据面的 `GET /solutions` 来（裸数组，独立基址），清单取不到时降级为手填并在字段下提示；认领接口回 `created=false` 时提示已登记、本次未覆盖，台账不刷新。

## 数据契约

方案契约直接用工具包 `quanttide_tech` 的 `ConsultSolution`（git 依赖 pin 到 commit），本仓不另存一份。`lib/models/` 只放 provider 独有的形状：认领、工作区、项目、实施反馈；JSON 键名小写蛇形。

## 环境配置

`environment_config.yaml` 声明 `providerUrl`（认领、反馈、看板）、`solutionsUrl`（方案契约，qtcloud-consult 数据面）与 `authBaseUrl`，构建前生成并注入：

```bash
QTCONSULT_PROVIDER_URL=https://api.quanttide.com/qtconsult \
QTCLOUD_CONSULT_PROVIDER_URL=https://api.quanttide.com/qtcloud-consult \
QTCONSULT_AUTH_BASE_URL=https://api.quanttide.com/qtcloud-auth \
dart run environment_config:generate
```

地址缺失时首屏显示上述命令，不进登录页。

## 部署

- 桶 `<studio桶>`，CDN 域名 `studio.consult.quanttide.com`（2026-12-09 前直挂 OSS，无 TLS）。
- 证书：`acme.sh` 单域名签发（通配证书不覆盖两层子域），CDN 绑定 `cert_type=upload`；续期脚本已挂 `--reloadcmd`。
- CDN 配置：`https_force=on`、`https_tls_version tls13=on`、`gzip=on`、SPA 回退（`/` 与未知路径均回 `index.html`）、`set_req_host_header` 指向 OSS 桶域。
- 缓存：上传脚本按文件分流——`index.html`、`flutter_service_worker.js`、`version.json`、`manifest.json` 为 `no-cache`，其余 `max-age=31536000`。改版后必须刷新 CDN（`main.dart.js` 文件名不带 hash）。
- 后端基址由 `dart run environment_config:generate` 注入：`QTCONSULT_PROVIDER_URL`（原 provider，`https://api.quanttide.com/qtconsult`）与 `QTCLOUD_CONSULT_PROVIDER_URL`（qtcloud-consult 数据面，`https://api.quanttide.com/qtcloud-consult`）。变量缺失时构建产物只显示「未配置 provider 地址」页——这是 studio 首屏空白的一个已发生成因。

## 测试

`flutter analyze` 与 `flutter test`；flutter 不在 PATH 时用绝对路径。页面测试用 `package:http/testing.dart` 的 `MockClient` 造 provider 响应，断言渲染内容、错误重试与提交行为。
