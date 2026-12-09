import '@testing-library/jest-dom/vitest'
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from 'react-quanttide-auth'
import { AppRoutes } from './App'
import { ClaimProvider } from './components/ClaimProvider'
import { solutionDetails, solutions } from './data/solutions'
import type { Claim } from './services/claims'

const USERINFO = { sub: 'sub-1', username: 'zhangsan', email: '', phone: '', nickname: '张三' }

/** 按路径分派的 fetch 桩：身份、认领名单、认领、判定四类请求 */
function stubApi(rows: Claim[] = []) {
  const claims = [...rows]
  const mock = vi.fn(async (url: string, init?: RequestInit) => {
    const path = String(url)
    const method = init?.method ?? 'GET'
    if (path.endsWith('/userinfo')) {
      return { ok: true, status: 200, json: async () => USERINFO }
    }
    if (path.endsWith('/claims') && method === 'GET') {
      return { ok: true, status: 200, json: async () => ({ claims }) }
    }
    if (path.endsWith('/claims') && method === 'POST') {
      const input = JSON.parse(String(init?.body)) as Omit<Claim, 'owner' | 'username' | 'created_at' | 'marks'>
      const row: Claim = {
        ...input,
        owner: USERINFO.sub,
        username: USERINFO.username,
        created_at: '2026-12-09T00:00:00Z',
        marks: {},
      }
      claims.push(row)
      return { ok: true, status: 201, json: async () => ({ claim: row, created: true }) }
    }
    if (path.includes('/acceptance') && method === 'PUT') {
      const solution = path.split('/claims/')[1].split('/acceptance')[0]
      const { criterion, passed } = JSON.parse(String(init?.body)) as {
        criterion: string
        passed: boolean
      }
      const row = claims.find((c) => c.solution === solution)!
      row.marks = { ...row.marks, [criterion]: { passed, by: '张三', at: '2026-12-09T00:00:00Z' } }
      return { ok: true, status: 200, json: async () => ({ claim: row }) }
    }
    throw new Error(`未预期的请求：${method} ${path}`)
  })
  vi.stubGlobal('fetch', mock)
  return { mock, claims }
}

function renderAt(path: string) {
  return render(
    <AuthProvider>
      <MemoryRouter initialEntries={[path]}>
        <ClaimProvider>
          <AppRoutes />
        </ClaimProvider>
      </MemoryRouter>
    </AuthProvider>,
  )
}

function login() {
  localStorage.setItem('quanttide-auth-jwt', 'fake-token')
}

beforeEach(() => {
  localStorage.clear()
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('解决方案 lite', () => {
  it('首页是方案列表，AI 办公与 AI 编程都是打包单元', () => {
    stubApi()
    renderAt('/')

    expect(screen.getByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
    expect(solutions.map((s) => s.slug)).toEqual(['vibe-working', 'ai-coding'])
    expect(screen.getByRole('link', { name: /AI 办公平台选择/ })).toHaveAttribute(
      'href',
      '/solutions/vibe-working',
    )
    expect(screen.getByRole('link', { name: /AI 编程/ })).toHaveAttribute(
      'href',
      '/solutions/ai-coding',
    )
  })

  it('未知方案回首页', () => {
    stubApi()
    renderAt('/solutions/nope')

    expect(screen.getByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
  })

  describe.each(solutionDetails.map((s) => [s.slug, s] as const))('%s', (_slug, solution) => {
    it('给出本企业接入、目标、步骤与验收标准', () => {
      stubApi()
      renderAt(`/solutions/${solution.slug}`)

      expect(screen.getByRole('heading', { level: 2, name: '本企业接入' })).toBeInTheDocument()
      Object.values(solution.deployment).forEach((product) => {
        expect(screen.getByText(product)).toBeInTheDocument()
      })
      expect(screen.getByRole('heading', { level: 2, name: '目标' })).toBeInTheDocument()
      expect(screen.getByText(solution.goal)).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '步骤' })).toBeInTheDocument()
      solution.steps.forEach((step) => expect(screen.getByText(step)).toBeInTheDocument())
      expect(screen.getByRole('heading', { level: 2, name: '验收标准' })).toBeInTheDocument()
    })

    it('方案主体不含产品名，产品只落在本企业接入', () => {
      const plan = [
        solution.goal,
        ...solution.steps,
        ...solution.acceptance.map((item) => item.standard),
      ].join()

      Object.values(solution.deployment).forEach((product) => {
        expect(plan).not.toContain(product)
      })
    })

    it('未认领时按钮是登录后认领，勾选框不可用', () => {
      stubApi()
      renderAt(`/solutions/${solution.slug}`)

      expect(screen.getByRole('button', { name: '登录后认领' })).toBeInTheDocument()
      expect(screen.getByText('认领之后才能逐条判定。')).toBeInTheDocument()
      screen.getAllByRole('checkbox').forEach((box) => expect(box).toBeDisabled())
    })
  })

  it('已登录认领后勾满验收标准即标可交付，验收人由服务端盖章', async () => {
    login()
    const solution = solutionDetails[0]
    stubApi()
    renderAt(`/solutions/${solution.slug}`)

    const claimButton = await screen.findByRole('button', { name: '认领这个方案' })
    fireEvent.change(screen.getByLabelText('企业名'), { target: { value: '量潮科技' } })
    fireEvent.click(claimButton)

    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())

    const boxes = screen.getAllByRole('checkbox')
    expect(boxes).toHaveLength(solution.acceptance.length)
    boxes.forEach((box) => expect(box).not.toBeDisabled())

    for (const box of boxes) {
      fireEvent.click(box)
      await waitFor(() => expect(box).toBeChecked())
    }

    expect(await screen.findByText('可交付')).toBeInTheDocument()
    expect(screen.getAllByText(/张三 · 2026-12-09/)).toHaveLength(solution.acceptance.length)
  })

  it('认领后首页卡片标已认领', async () => {
    login()
    const solution = solutionDetails[0]
    stubApi()
    renderAt(`/solutions/${solution.slug}`)

    fireEvent.click(await screen.findByRole('button', { name: '认领这个方案' }))
    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())

    cleanup()
    renderAt('/')
    expect(await screen.findByText('已认领')).toBeInTheDocument()
  })

  it('我的页列出认领的方案与验收进度', async () => {
    login()
    const solution = solutionDetails[0]
    stubApi()
    renderAt(`/solutions/${solution.slug}`)

    fireEvent.click(await screen.findByRole('button', { name: '认领这个方案' }))
    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())

    cleanup()
    renderAt('/mine')
    expect(await screen.findByText('我认领的方案')).toBeInTheDocument()
    expect(await screen.findByText(`待验 0/${solution.acceptance.length}`)).toBeInTheDocument()
  })
})
