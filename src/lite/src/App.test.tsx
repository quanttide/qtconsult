import '@testing-library/jest-dom/vitest'
import { fireEvent, render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { describe, expect, it } from 'vitest'
import { AppRoutes } from './App'
import { solutionDetails, solutions } from './data/solutions'

function renderAt(path: string) {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <AppRoutes />
    </MemoryRouter>,
  )
}

describe('解决方案 lite', () => {
  it('首页是方案列表，AI 办公与 AI 编程都是打包单元', () => {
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
    renderAt('/solutions/nope')

    expect(screen.getByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
  })

  describe.each(solutionDetails.map((s) => [s.slug, s] as const))('%s', (_slug, solution) => {
    it('给出本企业接入、目标、步骤与验收标准', () => {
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

    it('验收标准全部勾选后标可交付', () => {
      renderAt(`/solutions/${solution.slug}`)

      const boxes = screen.getAllByRole('checkbox')
      expect(boxes).toHaveLength(solution.acceptance.length)
      expect(screen.getByText(`待验 0/${boxes.length}`)).toBeInTheDocument()

      boxes.forEach((box) => fireEvent.click(box))

      expect(screen.getByText('可交付')).toBeInTheDocument()
    })
  })
})
