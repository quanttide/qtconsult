import { Link, Navigate, Route, Routes, BrowserRouter } from 'react-router-dom'
import { SolutionsProvider } from './components/SolutionsProvider'
import Home from './pages/Home'
import SolutionDetail from './pages/SolutionDetail'
import { ROUTE_PATHS } from './routes'
import './App.css'

// 路由表单独导出，便于测试
export function AppRoutes() {
  return (
    <Routes>
      <Route path={ROUTE_PATHS.home} element={<Home />} />
      <Route path={ROUTE_PATHS.solutionItem} element={<SolutionDetail />} />
      <Route path="*" element={<Navigate to={ROUTE_PATHS.home} replace />} />
    </Routes>
  )
}

// 外壳：品牌顶栏 + 页面。Lite 只读方案文档——认领与判定在 Studio，这里没有表单。
function App() {
  return (
    <BrowserRouter>
      <SolutionsProvider>
        <div className="liteApp">
          <header className="liteHeader">
            <Link to={ROUTE_PATHS.home} className="liteBrand">
              量潮咨询 <span className="liteBrandMark">Lite</span>
            </Link>
          </header>
          <main className="liteMain">
            <AppRoutes />
          </main>
        </div>
      </SolutionsProvider>
    </BrowserRouter>
  )
}

export default App
