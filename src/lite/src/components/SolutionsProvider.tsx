// 方案契约的单一落点：装载时读一次 provider，页面从这里取。
// 读不到就给重试，不静默降级成空清单——空清单会让「没方案」和「服务挂了」看起来一样。
import { useCallback, useEffect, useMemo, useState, type ReactNode } from 'react'
import { SolutionsContext, type SolutionsContextValue } from './solutionsContext'
import { listSolutions, type Solution } from '../services/solutions'

type Load =
  | { state: 'loading' }
  | { state: 'failed'; message: string }
  | { state: 'ready'; solutions: Solution[] }

export function SolutionsProvider({ children }: { children: ReactNode }) {
  const [load, setLoad] = useState<Load>({ state: 'loading' })
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    let alive = true
    void listSolutions().then(
      (solutions) => {
        if (alive) setLoad({ state: 'ready', solutions })
      },
      (err: unknown) => {
        if (alive) {
          setLoad({ state: 'failed', message: err instanceof Error ? err.message : '方案清单拉不到' })
        }
      },
    )
    return () => {
      alive = false
    }
  }, [attempt])

  const reload = useCallback(() => {
    setLoad({ state: 'loading' })
    setAttempt((n) => n + 1)
  }, [])

  const value = useMemo<SolutionsContextValue>(
    () => ({
      solutions: load.state === 'ready' ? load.solutions : [],
      find: (name: string) =>
        load.state === 'ready' ? load.solutions.find((s) => s.name === name) : undefined,
      reload,
    }),
    [load, reload],
  )

  if (load.state === 'failed') {
    return (
      <div className="liteNotFound">
        <h2>{load.message}</h2>
        <button type="button" onClick={reload}>
          重试
        </button>
      </div>
    )
  }

  if (load.state === 'loading') {
    return <p className="liteMuted">正在加载方案…</p>
  }

  return <SolutionsContext.Provider value={value}>{children}</SolutionsContext.Provider>
}
