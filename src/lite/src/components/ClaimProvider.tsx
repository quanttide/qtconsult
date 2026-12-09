import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import { useAuth } from 'react-quanttide-auth'
import { ClaimsContext, type ClaimsContextValue } from './claimsContext'
import { ClaimError, claimSolution, listClaims, markCriterion, type Claim, type ClaimInput } from '../services/claims'

export function ClaimProvider({ children }: { children: ReactNode }) {
  const { token } = useAuth()
  // 名单与它属于哪个登录态一起存：换号 / 退出时旧名单自动作废
  const [roster, setRoster] = useState<{ token: string | null; claims: Claim[] }>({
    token: null,
    claims: [],
  })

  // 名单随登录态刷新：登录、退出、换号都重新问一次服务端，不在本地记「已认领」
  useEffect(() => {
    if (!token) return
    let alive = true
    void listClaims(token).then(
      (rows) => {
        if (alive) setRoster({ token, claims: rows })
      },
      () => {
        // 名单拉不到不挡页面：各页按未认领渲染，按下认领按钮时服务端还会再校验一次
        if (alive) setRoster({ token, claims: [] })
      },
    )
    return () => {
      alive = false
    }
  }, [token])

  const merge = useCallback((claim: Claim) => {
    setRoster((prev) => {
      const rest = prev.claims.filter((row) => row.solution !== claim.solution)
      return { token: prev.token, claims: [...rest, claim] }
    })
  }, [])

  const claim = useCallback(
    async (input: ClaimInput) => {
      if (!token) throw new ClaimError('请先登录再认领')
      const row = await claimSolution(token, input)
      merge(row)
      return row
    },
    [token, merge],
  )

  const mark = useCallback(
    async (solution: string, criterion: string, passed: boolean) => {
      if (!token) throw new ClaimError('请先登录再判定')
      const row = await markCriterion(token, solution, criterion, passed)
      merge(row)
      return row
    },
    [token, merge],
  )

  const value = useMemo<ClaimsContextValue>(
    () => ({
      claims: roster.claims,
      claimed: roster.claims.map((row) => row.solution),
      claim,
      mark,
    }),
    [roster.claims, claim, mark],
  )

  return <ClaimsContext.Provider value={value}>{children}</ClaimsContext.Provider>
}
