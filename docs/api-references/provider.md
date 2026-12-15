# 咨询 API

qtconsult 的接口分三组：方案契约的读写、认领与验收判定、实施反馈。请求与响应都是 JSON。

## 基址与约定

| 项 | 值 |
|:---|:---|
| 基址 | `https://api.quanttide.com/qtconsult` |
| 鉴权 | 读方案契约匿名；认领、判定、实施反馈与写契约要身份云 Bearer token |
| 跨域 | 网关对浏览器预检返回 `Access-Control-Allow-Origin: *`，无需另配 |
| 成功响应 | JSON |
| 失败响应 | `{"error": {"code": "...", "message": "..."}}` |

错误码：

| code | HTTP | 场景 |
|:-----|:-----|:-----|
| `not_found` | 404 | 方案、认领记录或反馈不存在 |
| `validation_error` | 400 | 契约缺字段、`name` 与认领目录冲突、`criterion` 为空、反馈缺 `solution` 或 `effect` |
| `bad_request` | 400 | 请求体不是合法 JSON、路径 id 与请求体 id 不一致 |
| `unauthorized` | 401 | 没带 token，或 token 已失效 |
| `conflict` | 409 | 方案名对上了多条（数据面重名）或方案 id 冲突 |
| `identity_unavailable` | 502 | 身份云不可用，接口不自行放行 |
| `upstream_unavailable` | 502 | 方案数据面不可用或响应读不了 |
| `internal_error` | 500 | 存储读写失败 |

## 端点

> 下列 `/solutions` 五支与 qtcloud-consult 数据面同形（id 寻址、六字段、裸 JSON）：读写转给数据面，写操作把 Bearer 透传给数据面验证。认领、反馈与看板由本服务承载。

| 方法 | 路径 | 鉴权 | 说明 |
|:-----|:-----|:-----|:-----|
| GET | `/healthz` | 匿名 | 存活探针 |
| GET | `/solutions` | 匿名 | 契约列表（裸数组，可带 `parent`） |
| POST | `/solutions` | Bearer | 新建一个契约（id 可省） |
| GET | `/solutions/{id}` | 匿名 | 单个契约（按 id） |
| PUT | `/solutions/{id}` | Bearer | 整条替换一个契约 |
| DELETE | `/solutions/{id}` | Bearer | 删除一个契约 |
| POST | `/claims` | Bearer | 认领一个方案，幂等 |
| GET | `/claims` | Bearer | 当前登录人的认领列表 |
| PUT | `/claims/{solution}/acceptance` | Bearer | 给一条验收标准落结论 |
| POST | `/feedbacks` | Bearer | 提交一条实施反馈 |
| GET | `/feedbacks` | Bearer | 反馈列表，可按方案过滤 |
| GET | `/feedbacks/{id}` | Bearer | 单条反馈详情 |

## 方案契约

与 qtcloud-consult 数据面同形的五动词契约：id 寻址、六字段、裸 JSON 响应。读匿名，写要身份云 Bearer（透传给数据面回查）；本服务不存方案对象，读写转给数据面。

### 字段

| 字段 | 类型 | 说明 |
|:-----|:-----|:-----|
| `id` | string | UUID；新建可省，由数据面生成 |
| `name` | string | 标识，也是方案站地址与认领关联键；`claims` 留给认领目录，不能用作方案名 |
| `parent` | string | 父方案；顶层不填 |
| `title` | string | 方案标题，方案站与官网第一眼读到的一行 |
| `description` | string | 一句话说明：这套方案让人能做什么 |
| `content` | string | markdown 正文，固定四段：需求、意图、方案、验收 |

正文里的验收标准写成任务列表条目（`- [ ] 原文`），判定按原文落 key——标准文字一改，旧判定不再计入。正文不写产品名，产品只落在认领记录的三样产品上。

### GET /solutions

裸数组返回全部契约，按 `name` 排序，可带 `?parent=` 过滤（数据面清单读不到回 502 `upstream_unavailable`，不做半截渲染）。

```bash
curl https://api.quanttide.com/qtconsult/solutions
```

```json
[
  {
    "id": "a5424d1f-84ac-41bb-bb9f-ca2ad69729cb",
    "name": "vibe-coding",
    "title": "AI 编程",
    "description": "一个人把代码改动从自己电脑发到线上，不用人在旁边教。",
    "content": "## 需求\n\n新同事进项目，要能自己读代码、改代码，把改动发上线。…"
  }
]
```

### POST /solutions

新建，请求体是方案 JSON（`id` 可省，由数据面生成）。`name`、`title`、`content` 必填，校验在本服务过完后转给数据面；校验不过 400 `validation_error`，同 id 冲突 409 `conflict`。

```bash
curl -X POST https://api.quanttide.com/qtconsult/solutions \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d @vibe-coding.json
```

成功返回 201 与写入后的完整方案（裸对象，带 `id`）。

### GET /solutions/{id}

```bash
curl https://api.quanttide.com/qtconsult/solutions/a5424d1f-84ac-41bb-bb9f-ca2ad69729cb
```

返回 200 单条裸对象；未知 `id` 返回 404 `not_found`。

### PUT /solutions/{id}

整条替换，不合并字段。路径是 id 的唯一来源：请求体里的 `id` 与路径不一致返回 400 `bad_request`；`name`、`title`、`content` 必有，校验在本服务完成后转给数据面。

```bash
curl -X PUT https://api.quanttide.com/qtconsult/solutions/a5424d1f-84ac-41bb-bb9f-ca2ad69729cb \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d @vibe-coding.json
```

成功返回 200 与替换后的完整方案；未知 `id` 返回 404 `not_found`。

### DELETE /solutions/{id}

```bash
curl -X DELETE https://api.quanttide.com/qtconsult/solutions/a5424d1f-84ac-41bb-bb9f-ca2ad69729cb \
  -H "Authorization: Bearer $TOKEN"
```

成功返回 `{"deleted": "<id>"}`（200）。未知 `id` 返回 404 `not_found`，没带或已失效的 token 返回 401。只删契约对象——认领与实施反馈是独立记录，不随之删。

方案数据在 qtcloud-consult 数据面，删除后不回补；本服务不再本地存方案对象。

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

## 实施反馈

### POST /feedbacks

反馈记的是方案落地之后企业方的实际效果、成果文档与问题。提交人由服务端按身份云盖章，请求体只能填内容。

```bash
curl -X POST https://api.quanttide.com/qtconsult/feedbacks \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"solution":"vibe-coding","enterprise":"示例企业","effect":"新同事照手册一天把一处改动发上线。","artifacts":["https://example.com/report"],"issues":"换人复核时权限没配通。"}'
```

```json
{
  "feedback": {
    "id": "20261211T030405Z-9f2c1a4b7e88",
    "solution": "vibe-coding",
    "enterprise": "示例企业",
    "effect": "新同事照手册一天把一处改动发上线。",
    "artifacts": ["https://example.com/report"],
    "issues": "换人复核时权限没配通。",
    "submitted_by": "身份云 sub",
    "submitted_by_name": "张三",
    "submitted_at": "2026-12-11T03:04:05Z"
  }
}
```

成功返回 201。`solution` 与 `effect` 必填，缺一个返回 400 `validation_error`；`enterprise`、`artifacts`、`issues` 选填，空链接会在写入前被去掉。

| 字段 | 类型 | 说明 |
|:-----|:-----|:-----|
| `id` | string | 服务端生成：UTC 时间前缀加随机后缀，按字典序即按时间序 |
| `solution` | string | 关联方案的 `name`；不校验方案是否已存在 |
| `enterprise` | string | 企业名，可为空 |
| `effect` | string | 实际效果正文 |
| `artifacts` | string[] | 成果文档链接，可多个 |
| `issues` | string | 问题反馈 |
| `submitted_by` / `submitted_by_name` | string | 提交人的身份云 `sub` 与显示名 |
| `submitted_at` | string | 提交时间，RFC3339 |

### GET /feedbacks

返回反馈列表，按提交时间倒序，空时是空数组。带 `solution` 只取该方案的反馈。

```bash
curl "https://api.quanttide.com/qtconsult/feedbacks?solution=vibe-coding" \
  -H "Authorization: Bearer $TOKEN"
```

```json
{"feedbacks": [{"id": "20261211T030405Z-9f2c1a4b7e88", "solution": "vibe-coding", "enterprise": "示例企业", "effect": "…", "artifacts": [], "issues": "…", "submitted_by": "身份云 sub", "submitted_by_name": "张三", "submitted_at": "2026-12-11T03:04:05Z"}]}
```

### GET /feedbacks/{id}

```json
{"feedback": {"id": "20261211T030405Z-9f2c1a4b7e88", "solution": "vibe-coding", "effect": "…"}}
```

未知 `id` 返回 404 `not_found`。

## 看板端点（网关未挂路由）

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

网关路由表里没有这组 API，线上访问返回 404、空响应体；Studio 只用其中的工作区与项目列表。实施反馈三条已挂网关，路由清单在仓内 `docs/dev-guide/provider.md`。
