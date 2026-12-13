# 文档贡献指南

本文件讲 `docs/` 怎么写、写完怎么验。它不注册到站点，只给改文档的人看。

## 落笔前先定两件事

**读者。** 从「他此刻卡在哪一步」取，不从既有文本反推。当前有三种读者：顾问读用户指南，接入方读 API 参考，维护本仓的人读仓内的开发者指南。读者定错，写的每节动作都会错——用户指南曾按企业写「点哪里认领」，而企业那时没有任何界面可点。

**公开面。** 站点由 `docs/myst.yml` 的目录决定，注册了的才构建、才公开；仓本身也是公开的，所以「没注册」不等于能放部署标识。部署标识一律写占位，见仓库 `AGENTS.md` 的脱敏禁令。

| 目录 | 去向 | 注册 |
|:-----|:-----|:-----|
| `index.md`、`intro/`、`user-guide/`、`api-references/` | 公开站（GitHub Pages + 正式域名） | 是 |
| `dev-guide/` | 仓内给维护者 | 否 |

## 减法在加法前

动笔前先问这一节该不该存在。既有的页不是模板：照着上一页的体例续写，会把上一页的判断一起继承过去——上线拓扑那份运维台账整页进了公开站，就是照文档站体例续写的结果。

新增一节前先确认它没有和已有页讲同一件事。同一件事写两处，口径一旦分叉，读者看到的就是互相打脸：指南说「界面上的填报入口尚未做回来」，工作台那页说「右下角浮动按钮登记认领」，两页都对不上当下的代码。

## 事实来源是代码与线上

写之前 grep 一遍，不拿旧文档当依据：

- 端点与鉴权：`src/provider/internal/api/server.go` 的路由与 `claims.go`、`feedbacks.go`
- 存储布局：`src/provider/internal/store/`
- 页面行为：`src/studio/lib/screens/`
- 发布链路：`.github/workflows/`
- 状态码与真实返回：本地起 provider 打一次，或看 `internal/api/*_test.go`

旧文档只提供线索。0.2.0 那批看板结构、数据需求与用例描述，与现行实现已经不是一件事。

## 写完必跑三件事

```bash
# 1. 构建：只有 toc 里的页会产出；BASE_URL 对 GitHub Pages 的子路径
cd docs && BASE_URL=/qtconsult myst build --html --ci

# 2. 格式：《量潮文档格式章程》
qtcloud-docs docs format docs/index.md docs/user-guide/index.md docs/api-references/provider.md

# 3. 脱敏：部署标识不该出现在仓里任何位置
grep -rnE "oss://[a-z0-9-]+|qtconsult-(prod|fc|archive)|acs:ram::[0-9]+|deploy-cdn-cert" docs src CHANGELOG.md AGENTS.md
```

第三条的命中里，`<数据桶>` 这类占位不算；`github.com/quanttide/qtconsult-provider` 模块路径与 `quanttide/qtconsult-provider` 镜像名属代码标识，可以留。构建若在起本地内容服务后报 `ECONNREFUSED 127.0.0.1:<port>`，先重跑一次——runner 侧偶发，不是内容问题。

## 站内链接

链接只指向已注册的页（`myst.yml` 里有的）。指向 `docs/dev-guide/` 这类未注册文件时用行内代码写路径，不做链接：站上没有那一页，读者会撞到 404。

## 两条发布链路

`docs/**` 合入 `main` 触发 `deploy-docs-preview.yml`，发布到 `https://quanttide.github.io/qtconsult/`，每次合入都换；推 `docs/*` tag 触发 `deploy-docs.yml`，发到 OSS 与 `docs.consult.quanttide.com`。

两条触发条件不同，不是重复配置。加页面要把两条都想到；删页或改页名之后，正式站要手动清桶里残留的旧对象——tag 工作流只覆盖上传，不删对象。

## 变更记录

`docs/CHANGELOG.md` 按发布 tag 记，与 `docs/*` tag 一起写。仓级的接口与实现变更写仓库根 `CHANGELOG.md`，两边各记各的。
