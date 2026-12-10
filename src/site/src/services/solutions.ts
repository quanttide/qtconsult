// 后端基址的唯一来源：provider 的网关地址，构建时注入（与 Lite 同一口径）
const injected: string | undefined = import.meta.env.QTCONSULT_API_BASE_URL

// 空串与未设同义：缺配置时退回本地开发地址，而不是拼出相对路径
export const API_BASE_URL: string =
  injected && injected.trim() !== '' ? injected : 'http://localhost:8080'

// 方案契约：与 provider 的 model.Solution 同构
export interface Solution {
  name: string
  title: string
  description: string
  /** markdown：需求、意图、方案、验收四段 */
  content: string
}

// 方案清单：GET /solutions，与 Lite 读同一个接口
export async function fetchSolutions(): Promise<Solution[]> {
  const res = await fetch(`${API_BASE_URL}/solutions`)
  if (!res.ok) {
    throw new Error(`solutions ${res.status}`)
  }
  const body = (await res.json()) as { solutions: Solution[] }
  return body.solutions ?? []
}

// 验收标准的唯一出处是正文「验收」段里的任务列表条目（- [ ] 标准原文）
const ACCEPTANCE_HEADING = /^##\s*验收\s*$/
const TASK_ITEM = /^\s*[-*+]\s+\[[ xX]\]\s+(.+?)[ \t]*$/

export interface SolutionContent {
  /** 验收段之前的正文 */
  body: string
  /** 验收标准原文，顺序与正文一致 */
  criteria: string[]
}

/** 正文拆两半：验收段之前的照常渲染，验收标准取任务列表条目原文 */
export function splitContent(content: string): SolutionContent {
  const lines = content.split('\n')
  const criteria: string[] = []
  for (const line of lines) {
    const match = TASK_ITEM.exec(line)
    if (match) criteria.push(match[1])
  }
  const at = lines.findIndex((line) => ACCEPTANCE_HEADING.test(line.trim()))
  const body = at < 0 ? content : lines.slice(0, at).join('\n').trimEnd()
  return { body, criteria }
}
