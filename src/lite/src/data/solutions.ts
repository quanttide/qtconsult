/**
 * 方案注册表：加一个方案 = 加一条记录再发版（lite/v0.x.y）。
 * 首页只列打包单元，详情走 /solutions/<slug>。
 */

export interface SolutionMeta {
  slug: string
  name: string
  summary: string
}

/** 验收检查项：MCP 未开工，先用线上网页注入在客户已登录的页面里跑 */
export interface AcceptanceCheck {
  id: string
  action: string
  expect: string
}

export const solutions: SolutionMeta[] = [
  {
    slug: 'vibe-working',
    name: 'AI 办公平台选择',
    summary: 'WorkBuddy 计算单元 + 腾讯文档存储单元，服务一个企业的 AI 办公升级改造。',
  },
]

export function findSolution(slug: string): SolutionMeta | undefined {
  return solutions.find((s) => s.slug === slug)
}

/** vibe-working 打包单元的详情载荷 */
export const vibeWorking = {
  name: 'AI 办公平台选择',
  problem: '企业 AI 办公升级改造的平台选型：用什么平台组合把 AI 装进日常办公。',
  conclusion: 'WorkBuddy + 腾讯文档组合，用于一个企业的 AI 办公升级改造。',
  compute: { name: 'WorkBuddy', role: '计算单元' },
  storage: { name: '腾讯文档', role: '存储单元' },
  decidedAt: '2026-11-24',
  acceptance: {
    intent: '员工在自己电脑上、用自己已登录的腾讯文档，就能让 AI 读到并改写文档，全程不需要顾问在场。',
    checks: [
      {
        id: 'storage',
        action: '在腾讯文档网页版打开一份文档，注入脚本读一次正文开头',
        expect: '脚本返回的正文与页面上看到的一致，用的是员工自己的登录态',
      },
      {
        id: 'compute',
        action: '把读到的正文交给 WorkBuddy 改写一句，再注入脚本写回文档',
        expect: '文档里出现改写后的句子，刷新后还在',
      },
      {
        id: 'handover',
        action: '换一个非项目组员工，不看说明自己跑前两项',
        expect: '一次跑通，中间不需要顾问讲解',
      },
    ] as AcceptanceCheck[],
  },
  source:
    'https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md',
}
