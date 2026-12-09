# QtConsult Studio

量潮咨询的内部管理面。只管 Lite 产生的事实——**认领台账**与**验收复核**；方案契约、客户入口都不在这里。

## 两块界面

- **认领台账**（`screens/claims_screen.dart`）：谁认领了哪个方案、企业名、接入的三个产品、认领人、验收进度
- **复核**（`screens/claim_review_screen.dart`）：逐条看企业自判，可以改判；改判**追加留痕**，企业原来的判定不会被覆盖

## 接口

| 方法 | 路径 | 用途 |
|------|------|------|
| GET | `/claims/all` | 全部认领（台账，写令牌守卫） |
| GET | `/solutions` | 方案契约（方案名与验收条数） |
| PUT | `/admin/claims/{owner}/{solution}/acceptance` | 复核改判（写令牌守卫，`by` 为复核人） |

复核人由 Studio 在请求体里带上（`by`）：Studio 以写令牌接入，还没有顾问角色模型；角色模型落地后改由身份云 Bearer 取人。

## 运行

```bash
QTCONSULT_PROVIDER_URL=https://<provider> \
QTCONSULT_API_TOKEN=<令牌> \
dart run environment_config:generate

flutter run -d chrome
```

未生成配置时页面会提示怎么生成，不静默白屏。

## 代码检查

```bash
flutter analyze
flutter test
```
