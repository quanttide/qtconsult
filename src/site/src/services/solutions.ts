// 后端基址的唯一来源：provider 的网关地址，构建时注入（与 Lite 同一口径）
const injected: string | undefined = import.meta.env.VITE_QTCONSULT_API_BASE_URL

// 空串与未设同义：缺配置时退回本地开发地址，而不是拼出相对路径
export const API_BASE_URL: string =
  injected && injected.trim() !== '' ? injected : 'http://localhost:8080'

// 验收标准一条：id 供客户端勾选，standard 是原文
export interface SolutionCriterion {
  id: string
  standard: string
}

// 方案三个槽位名。方案固定槽位，具体产品由企业认领时填
export interface SolutionSlots {
  storage: string
  compute: string
  connector: string
}

// 方案契约：与 provider 的 model.Solution 同构
export interface Solution {
  slug: string
  name: string
  summary: string
  problem: string
  conclusion: string
  slots: SolutionSlots
  goal: string
  steps: string[]
  acceptance: SolutionCriterion[]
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
