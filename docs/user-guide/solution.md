# 上传新方案

方案是 provider 桶里的一个 JSON 对象：把对象写进去，方案站与官网下次刷新就能看到，不用发版。方案站、官网与工作台都不提供上传入口，上传走接口或直接传对象。

## 备一份契约

契约四个字段，形状与[API参考](../api-references/provider.md)的方案契约一致：

- `name` 标识：小写连字符，如 `ai-coding`。它同时是存储对象名、方案站地址与认领的关联键，定好就别改；`claims` 留给认领目录，不能用。
- `title` 标题与 `description` 一句话：方案站列表一行靠这两个。接口只校验 `name`、`title`、`content` 必填；`description` 缺了接口也收，但列表会少一句话。
- `content` 正文：固定四段 `## 需求`、`## 意图`、`## 方案`、`## 验收`，一段讲一件事；验收段把标准写成任务列表条目 `- [ ] 原文`，一条一句、不重复。

正文不写本企业接入的产品，产品只落在认领记录上。验收标准按原文记账：改了原文，按旧原文落下的判定不再计数。

骨架如下，照着填：

```json
{
  "name": "ai-coding",
  "title": "AI 编程",
  "description": "一个人把代码改动从自己电脑发到线上，不用人在旁边教。",
  "content": "## 需求\n\n…\n\n## 意图\n\n…\n\n## 方案\n\n…\n\n## 验收\n\n- [ ] …\n"
}
```

## 走接口上传

1. 用量潮账号换一个身份云 token，与工作台登录同一条路：

   ```bash
   curl -X POST https://api.quanttide.com/qtcloud-auth/oauth/token \
     -H 'Content-Type: application/x-www-form-urlencoded' \
     -d 'grant_type=password&username=<账号>&password=<密码>'
   ```

   取响应里的 `access_token`。

2. 把契约传上去。新增与改内容是同一条：整体覆盖，不合并。

   ```bash
   curl -X PUT https://api.quanttide.com/qtconsult/solutions/ai-coding \
     -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
     -d @ai-coding.json
   ```

   路径里的 `ai-coding` 要与 `name` 一致，请求体里的 `name` 可以省，接口按路径补。成功返回 200 与写入后的契约。

失败时按错误码查：没带或已失效的 token 是 401，`name` 对不上或缺必填字段是 400，身份云不可用是 502，全表见[API参考](../api-references/provider.md)。

## 直接传对象

不想走接口，也可以直接把 JSON 写进桶，对象键是 `<前缀>/solution/<name>.json`，与接口写入的位置相同；前缀为空时从 `solution/` 起。改正文、加新方案都行，同样不发版。

直传不经过接口校验：字段缺了、四段乱了没人拦，方案站的验收清单会空着，仓内测试也会挂。传完务必按最后一节核对。

## 本地先调顺

起本地 provider 时，把契约放进 `assets/fixtures/solutions/<name>.json`，启动会补写进存储——只补缺、不覆盖已有对象，适合先把正文调顺再传线上。

线上改方案名或删方案要同步重打代码包，否则下一次冷启动会按代码包里的旧样例把对象补回来；只改正文不受影响。这条记录在 `docs/dev-guide/deployment.md`。

## 传完核对

1. 匿名取一次：`curl https://api.quanttide.com/qtconsult/solutions/ai-coding`，200 且四个字段都在。
2. 打开方案站首页刷新，列表多出一行；点进去四段齐全，验收清单一条一句。
3. 仓内 `tests/02-solutions.sh` 按同一套标准断言：四段齐全、标准非空且不重复、契约不带产品字段。改动方案后跑一遍最稳。
