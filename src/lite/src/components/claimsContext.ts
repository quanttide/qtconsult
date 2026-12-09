// 认领状态的单一落点：登录后问一次服务端「我认领了哪些方案」，认领与判定成功即时并入。
// 首页方案卡、详情页验收进度、「我的」页共用同一份名单——
// 写完没人接的一类问题，第一次落点就把它接住。
import { createContext, useContext } from 'react'
import type { Claim, ClaimInput } from '../services/claims'

export interface ClaimsContextValue {
  /** 已认领的方案 slug */
  claimed: string[]
  /** 名单本体：详情页按 slug 取验收进度 */
  claims: Claim[]
  claim: (input: ClaimInput) => Promise<Claim>
  mark: (solution: string, criterion: string, passed: boolean) => Promise<Claim>
}

export const ClaimsContext = createContext<ClaimsContextValue | null>(null)

export function useClaims(): ClaimsContextValue {
  const ctx = useContext(ClaimsContext)
  if (!ctx) throw new Error('useClaims 必须在 ClaimProvider 内使用')
  return ctx
}

/** 验收进度：已判定条数与总数 */
export function progressOf(claim: Claim | undefined, total: number): { done: number; passed: boolean } {
  if (!claim) return { done: 0, passed: false }
  const marks = Object.values(claim.marks ?? {})
  return { done: marks.length, passed: marks.length > 0 && marks.length >= total && marks.every((m) => m.passed) }
}
