import type { ReactNode } from 'react'
import { EXTERNAL_LINKS, ROUTE_PATHS } from '../routes'

// 站点外框：导航 + 内容区 + 页脚，路由出口由调用方以 children 传入
function Layout({ children }: { children: ReactNode }) {
  return (
    <div className="app">
      <nav className="site-nav">
        <div className="nav-inner">
          <a className="site-brand" href={ROUTE_PATHS.home}>
            量潮咨询
          </a>
          <div className="site-links">
            <a href="#results">结果</a>
            <a href={EXTERNAL_LINKS.lite} target="_blank" rel="noreferrer">
              Lite
            </a>
            <a href={EXTERNAL_LINKS.studio} target="_blank" rel="noreferrer">
              Studio
            </a>
          </div>
        </div>
      </nav>

      <div className="content">{children}</div>

      <footer className="site-footer">
        <span>量潮咨询 · 提高团队使用 AI 的协作效率</span>
        <div className="footer-links">
          <a href={EXTERNAL_LINKS.lite} target="_blank" rel="noreferrer">
            Lite
          </a>
          <a href={EXTERNAL_LINKS.studio} target="_blank" rel="noreferrer">
            Studio
          </a>
        </div>
      </footer>
    </div>
  )
}

export default Layout
