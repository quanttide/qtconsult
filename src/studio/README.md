# QtConsult Studio

量潮咨询的内部管理面。只管 Lite 产生的事实——**认领台账**与**咨询团队视图**；方案契约、客户入口都不在这里。

## 三块界面

- **登录**（`screens/login_screen.dart`）：用量潮账号换身份云 `access_token`，之后每个请求带 Bearer
- **我的认领**（`screens/claims_screen.dart`）：谁认领了哪个方案、企业名、接入的三个产品、认领人、验收进度
- **咨询团队**（`screens/team_screen.dart`，只读）：列工作区（带项目数），选中后看该工作区的项目清单；拉不到给错误文案与重试，清单为空给空态

复核（改判）界面在 v0.4.1 已移除，`claim_review_screen.dart` 不再存在。

## 接口

| 方法 | 路径 | 用途 |
|------|------|------|
| GET | `/claims` | 本人认领 |
| GET | `/solutions` | 方案契约（方案名与验收条数）——走 qtcloud-consult 数据面，裸数组，独立基址 |
| GET | `/workspaces` | 工作区清单（**裸数组**，与上面两条的带键对象分开读） |
| GET | `/workspaces/{workspace_id}/projects` | 某工作区的项目清单（同上，裸数组） |

身份一律走身份云 Bearer，Studio 侧不再持有写令牌。

## 运行

```bash
QTCONSULT_PROVIDER_URL=https://<provider> \
QTCLOUD_CONSULT_PROVIDER_URL=https://api.quanttide.com/qtcloud-consult \
QTCONSULT_AUTH_BASE_URL=https://api.quanttide.com/qtcloud-auth \
dart run environment_config:generate

flutter run -d chrome
```

未生成配置时页面会提示怎么生成，不静默白屏。

## 代码检查

```bash
flutter analyze
flutter test
```
