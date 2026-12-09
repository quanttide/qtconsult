import '@testing-library/jest-dom/vitest'
import { fireEvent, render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { describe, expect, it } from 'vitest'
import { AppRoutes } from './App'
import { solutions, vibeWorking, vibeWorkingDeployment } from './data/solutions'

function renderAt(path: string) {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <AppRoutes />
    </MemoryRouter>,
  )
}

describe('解决方案 lite', () => {
  it('首页是方案列表，AI 办公是其中一个打包单元', () => {
    renderAt('/')

    expect(screen.getByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
    expect(solutions.map((s) => s.slug)).toEqual(['vibe-working'])
    const link = screen.getByRole('link', { name: /AI 办公平台选择/ })
    expect(link).toHaveAttribute('href', '/solutions/vibe-working')
  })

  it('solutions/vibe-working 详情把槽位与产品分开：产品落在本企业接入', () => {
    renderAt('/solutions/vibe-working')

    expect(screen.getByRole('heading', { level: 2, name: '本企业接入' })).toBeInTheDocument()
    Object.values(vibeWorkingDeployment).forEach((product) => {
      expect(screen.getByText(product)).toBeInTheDocument()
    })

    const plan = [
      vibeWorking.goal,
      ...vibeWorking.steps,
      ...vibeWorking.acceptance.map((item) => item.standard),
    ].join()
    Object.values(vibeWorkingDeployment).forEach((product) => {
      expect(plan).not.toContain(product)
    })
  })

  it('solutions/vibe-working 详情给出目标、部署步骤与验收标准', () => {
    renderAt('/solutions/vibe-working')

    expect(screen.getByRole('heading', { level: 2, name: '目标' })).toBeInTheDocument()
    expect(screen.getByText(vibeWorking.goal)).toBeInTheDocument()
    expect(screen.getByRole('heading', { level: 2, name: '步骤' })).toBeInTheDocument()
    vibeWorking.steps.forEach((step) => expect(screen.getByText(step)).toBeInTheDocument())
    expect(screen.getByRole('heading', { level: 2, name: '验收标准' })).toBeInTheDocument()
  })

  it('验收标准全部勾选后标可交付', () => {
    renderAt('/solutions/vibe-working')

    const boxes = screen.getAllByRole('checkbox')
    expect(boxes).toHaveLength(vibeWorking.acceptance.length)
    expect(screen.getByText(`待验 0/${boxes.length}`)).toBeInTheDocument()

    boxes.forEach((box) => fireEvent.click(box))

    expect(screen.getByText('可交付')).toBeInTheDocument()
  })

  it('未知方案回首页', () => {
    renderAt('/solutions/nope')

    expect(screen.getByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
  })
})
