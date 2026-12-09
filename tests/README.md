# 测试

## 测试分层

| 层 | 位置 | 覆盖范围 |
|:---|:-----|:---------|
| Provider 单元/接口测试 | `src/provider/internal/**` 下 `*_test.go` | model、store（file / oss）、auth、config、api 六组 |
| Studio 测试 | `src/studio/test/` | 看板模型、状态、路由与 provider 客户端 |
| 端到端 | 尚未落地 | Provider → Studio 全链路联调（见 `docs/dev-guide/roadmap.md`） |

## Provider 测试

```bash
cd src/provider && go test ./...
```

接口测试用 `httptest` 直打路由，样例数据在临时目录里现造；存储测试覆盖本地目录与（假桶上的）对象存储键布局。

QA 总则与三组验收用例见 [开发指南](../docs/dev-guide.md) 的「质量保证」「工作区用例」「项目用例」「权限用例」各节。
