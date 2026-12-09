/**
 * 方案注册表：加一个方案 = 加一条记录再发版（lite/v0.x.y）。
 * 首页只列打包单元，详情走 /solutions/<slug>。
 */

export interface SolutionMeta {
  slug: string
  name: string
  summary: string
}

/** 验收标准：一条一个可判定结果，全勾才可交付 */
export interface AcceptanceCriterion {
  id: string
  standard: string
}

/** 判断图节点：问一句，按实地情况走一条分支 */
export interface DecisionNode {
  id: string
  question: string
  branches: { when: string; then: string }[]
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
  goal: '员工在自己的电脑上、用自己已登录的腾讯文档，就能让 AI 读到并改写文档，全程不需要顾问在场。',
  steps: [
    {
      id: 'read',
      question: 'AI 能不能读到员工这份文档的正文？',
      branches: [
        {
          when: '读不到',
          then: '先看登录态是不是别人的账号；换回员工账号仍读不到，停——这个环境不支持网页注入，等 MCP。',
        },
        { when: '读到了', then: '进判断 2。' },
      ],
    },
    {
      id: 'scope',
      question: '读到的是不是这份文档的全文？',
      branches: [
        { when: '缺段或串了别的文档', then: '记下缺的那段，停——先把权限交回顾问核对。' },
        { when: '就是全文', then: '进判断 3。' },
      ],
    },
    {
      id: 'write',
      question: '改写句写回去，刷新后还在吗？',
      branches: [
        { when: '刷新就没了', then: '只改了页面没落库，改从页面编辑入口粘贴，再验一次。' },
        { when: '写到了别人的文档里', then: '停——越权写入，先修权限再谈交付。' },
        { when: '还在，且只在本文档', then: '进判断 4。' },
      ],
    },
    {
      id: 'handover',
      question: '换个没参与部署的员工，不看说明能跑通吗？',
      branches: [
        { when: '卡住了', then: '把卡住的那一步补成一句说明写进这份文档，退回判断 1 重跑。' },
        { when: '跑通了', then: '可交付。' },
      ],
    },
  ] as DecisionNode[],
  acceptance: [
    { id: 'read', standard: '员工能让 AI 读到自己文档的正文，且读不到自己没权限的文档。' },
    { id: 'write', standard: '改写写回文档后刷新还在，内容不会串到别人的文档里。' },
    { id: 'handover', standard: '换一个没参与部署的员工，不看说明自己跑一遍就能跑通。' },
  ] as AcceptanceCriterion[],
  source:
    'https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md',
}
