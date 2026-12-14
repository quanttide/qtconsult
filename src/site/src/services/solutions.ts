import type { ConsultSolution } from 'quanttide-tech'

// 后端基址的唯一来源：qtcloud-consult 数据面地址，构建时注入（与 Lite 同一口径）
const injected: string | undefined = import.meta.env.QTCLOUD_CONSULT_PROVIDER_URL

// 空串与未设同义：缺配置时退回本地开发地址，而不是拼出相对路径
export const API_BASE_URL: string =
  injected && injected.trim() !== '' ? injected : 'http://localhost:8080'

// 方案契约：形状固化在 quanttide-tech-toolkit 的 ConsultSolution，本仓不再各存一份
export type Solution = ConsultSolution

// 方案清单：GET /solutions，与 Lite 读同一个接口
export async function fetchSolutions(): Promise<Solution[]> {
  const res = await fetch(`${API_BASE_URL}/solutions`)
  if (!res.ok) {
    throw new Error(`solutions ${res.status}`)
  }
  const body = (await res.json()) as unknown
  if (!Array.isArray(body)) {
    throw new Error('solutions 数据格式不对')
  }
  return body as Solution[]
}
