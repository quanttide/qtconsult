# 咨询 API

qtconsult 的接口只做两件事：读方案契约，记认领与验收判定。请求与响应都是 JSON。

## 基址与约定

| 项 | 值 |
|:---|:---|
| 基址 | `https://api.quanttide.com/qtconsult` |
| 鉴权 | 读方案匿名；认领、判定与写契约要身份云 Bearer token |
| 跨域 | 网关对浏览器预检返回 `Access-Control-Allow-Origin: *`，无需另配 |
| 成功响应 | JSON |
| 失败响应 | `{"error": {"code": "...", "message": "..."}}` |

错误码：

| code | HTTP | 场景 |
|:-----|:-----|:-----|
| `not_found` | 404 | 方案不存在；方案还没被认领 |
| `validation_error` | 400 | 契约缺字段、`name` 与路径不一致、`criterion` 为空 |
| `bad_request` | 400 | 请求体不是合法 JSON |
| `unauthorized` | 401 | 没带 token，或 token 已失效 |
| `identity_unavailable` | 502 | 身份云不可用，接口不自行放行 |
| `internal_error` | 500 | 存储读写失败 |

## 端点

| 方法 | 路径 | 鉴权 | 说明 |
|:-----|:-----|:-----|:-----|
| GET | `/healthz` | 匿名 | 存活探针 |
| GET | `/solutions` | 匿名 | 契约列表（方案站首页） |
| GET | `/solutions/{name}` | 匿名 | 单个契约（方案站详情） |
| PUT | `/solutions/{name}` | Bearer | 整体覆盖一个契约 |
| POST | `/claims` | Bearer | 认领一个方案，幂等 |
| GET | `/claims` | Bearer | 当前登录人的认领列表 |
| PUT | `/claims/{solution}/acceptance` | Bearer | 给一条验收标准落结论 |

## 方案契约

### GET /solutions

按 `name` 排序返回全部契约。单条契约解析失败时跳过，不中断整页。

```bash
curl https://api.quanttide.com/qtconsult/solutions
```

```json
{
  "solutions": [
    {
      "name": "vibe-coding",
      "title": "AI 编程",
      "description": "一个人把代码改动从自己电脑发到线上，不用人在旁边教。",
      "content": "## 需求\n\n新同事进项目，要能自己读代码、改代码，把改动发上线。…"
    }
  ]
}
```

| 字段 | 类型 | 说明 |
|:-----|:-----|:-----|
| `name` | string | 标识，也是存储键与认领关联键；`claims` 留给认领目录，不能用作方案名 |
| `title` | string | 方案标题，方案站与官网第一眼读到的一行 |
| `description` | string | 一句话说明：这套方案让人能做什么 |
| `content` | string | markdown 正文，固定四段：需求、意图、方案、验收 |

正文里的验收标准写成任务列表条目（`- [ ] 原文`），判定按原文落 key——标准文字一改，旧判定不再计入。正文不写产品名，产品只落在认领记录的三样产品上。

### GET /solutions/{name}

```bash
curl https://api.quanttide.com/qtconsult/solutions/vibe-coding
```

```json
{"solution": {"name": "vibe-coding", "title": "AI 编程", "description": "…", "content": "…"}}
```

未知 `name` 返回 404 `not_found`。

### PUT /solutions/{name}

整体覆盖，不合并。请求体省略 `name` 时按路径补；给了但与路径不一致返回 400。`name`、`title`、`content` 三者必填。

```bash
curl -X PUT https://api.quanttide.com/qtconsult/solutions/vibe-coding \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d @vibe-coding.json
```

成功返回写入后的契约（200）。改正文通常不走接口：直接覆盖 OSS 对象 `solution/<name>.json` 更快。

## 认领与判定

### POST /claims

```bash
curl -X POST https://api.quanttide.com/qtconsult/claims \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"solution":"vibe-coding","org":"示例企业","storage":"文档平台","compute":"AI 客户端","connector":"飞书"}'
```

```json
{
  "claim": {
    "solution": "vibe-coding",
    "org": "示例企业",
    "storage": "文档平台",
    "compute": "AI 客户端",
    "connector": "飞书",
    "owner": "身份云 sub",
    "username": "张三",
    "created_at": "2026-12-10T21:40:00Z",
    "marks": {}
  },
  "created": true
}
```

首次认领返回 201；同一个人同一方案再认领返回既有记录、200、`created` 为 false，企业名与三样产品都不被覆盖。`owner` 由身份云回填，请求体里给不了。

| 字段 | 类型 | 说明 |
|:-----|:-----|:-----|
| `solution` | string | 方案 `name` |
| `org` | string | 认领企业名 |
| `storage` / `compute` / `connector` | string | 本企业接入的三样产品 |
| `owner` / `username` | string | 认领人的身份云 `sub` 与显示名 |
| `created_at` | string | 认领时间，RFC3339 |
| `marks` | object | 验收标准原文 → 当前结论 |
| `history` | array | 每次判定追加一条，改判不覆盖 |

### GET /claims

返回当前登录人的认领列表，没有认领时是空数组而不是 null。

```json
{"claims": [{"solution": "vibe-coding", "org": "…", "marks": {"员工能让 AI 读到自己有权限的文档正文…": {"passed": true, "by": "张三", "at": "2026-12-10T21:42:00Z"}}}]}
```

### PUT /claims/{solution}/acceptance

给一条验收标准落结论。`criterion` 传标准的原文，`passed` 传判定结果。

```bash
curl -X PUT https://api.quanttide.com/qtconsult/claims/vibe-coding/acceptance \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"criterion":"推送后流水线自动构建，这次改动能在官网等渠道的线上地址打开。","passed":true}'
```

未认领该方案返回 404。判定追加进 `marks` 与 `history`，返回更新后的整条记录。

## 看板端点（未上网关）

provider 还带看板数据：工作区、项目与四阶段任务卡。

| 方法 | 路径 | 鉴权 |
|:-----|:-----|:-----|
| GET | `/workspaces` | 匿名 |
| GET | `/workspaces/{workspace_id}` | 匿名 |
| GET | `/workspaces/{workspace_id}/projects` | 匿名 |
| GET | `/workspaces/{workspace_id}/projects/{project_id}` | 匿名 |
| GET | `/workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}` | 匿名 |
| POST | `/workspaces/{workspace_id}/projects/{project_id}/cards` | Bearer |
| PUT | `/workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}` | Bearer |
| DELETE | `/workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}` | Bearer |

卡片的 `type` 标明阶段（`clarify` / `research` / `decide` / `execute`），固定字段之外的键原样收在卡片上，读写往返不丢字段。

这组接口目前只在源码里：API 网关没挂路由（线上访问返回 404、空响应体），前端也没有接。看板要真上，先补网关路由再谈界面。
