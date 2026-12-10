import { createContext, useContext } from 'react'
import type { Solution } from '../services/solutions'

export interface SolutionsContextValue {
  solutions: Solution[]
  find: (name: string) => Solution | undefined
  reload: () => void
}

export const SolutionsContext = createContext<SolutionsContextValue | null>(null)

export function useSolutions(): SolutionsContextValue {
  const ctx = useContext(SolutionsContext)
  if (!ctx) throw new Error('useSolutions 必须在 SolutionsProvider 内使用')
  return ctx
}
