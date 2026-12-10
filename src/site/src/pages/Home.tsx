import { useCallback, useEffect, useState } from 'react'
import { EXTERNAL_LINKS } from '../routes'
import { criteriaOf } from 'quanttide-tech'
import { fetchSolutions, type Solution } from '../services/solutions'

type Load =
  | { status: 'loading' }
  | { status: 'ready'; solutions: Solution[] }
  | { status: 'error'; message: string }

// 首页：定位 + 方案目标引用 + 验收标准陈列；方案的目录、步骤与操作都在 Lite
function Home() {
  const [load, setLoad] = useState<Load>({ status: 'loading' })

  const fetchInto = useCallback(() => {
    fetchSolutions()
      .then((solutions) => {
        if (solutions.length > 0) {
          setLoad({ status: 'ready', solutions })
        } else {
          setLoad({ status: 'error', message: '服务端还没有方案，稍后再来。' })
        }
      })
      .catch(() => {
        setLoad({ status: 'error', message: '方案没拉到，检查网络后重试。' })
      })
  }, [])

  useEffect(() => {
    fetchInto()
  }, [fetchInto])

  // 重试是事件：先回 loading 再拉，拉不到不静默降级
  const retry = () => {
    setLoad({ status: 'loading' })
    fetchInto()
  }

  const ready = load.status === 'ready'
  const lead = ready ? load.solutions[0] : null

  return (
    <>
      <section className="hero">
        <div className="hero-text">
          <p className="eyebrow">量潮咨询</p>
          <h1>提高团队使用 AI 的协作效率</h1>
          <p className="lead">
            方案的四段（需求、意图、方案、验收）由服务端保存，做没做成，记录说了算。
          </p>
          <div className="hero-actions">
            <a
              className="btn-primary"
              href={EXTERNAL_LINKS.lite}
              target="_blank"
              rel="noreferrer"
            >
              去 Lite 认领方案
            </a>
            <a className="btn-ghost" href="#results">
              看验收标准
            </a>
          </div>
        </div>
        <aside className="hero-quote" aria-label="方案简介">
          {load.status === 'loading' && <p className="muted">正在读方案…</p>}
          {load.status === 'error' && <p className="muted">方案没拉到</p>}
          {lead && (
            <>
              <p className="quote-tag">{lead.title} · 一句话</p>
              <p className="quote-text">{lead.description}</p>
            </>
          )}
        </aside>
      </section>

      <section className="results" id="results">
        <h2>做成了，是这样</h2>
        {load.status === 'error' && (
          <div className="panel-error">
            <p>{load.message}</p>
            <button className="btn-retry" onClick={retry}>
              重新拉取
            </button>
          </div>
        )}
        {load.status === 'loading' && (
          <div className="skeleton-block" aria-hidden />
        )}
        {ready && (
          <>
            {load.solutions.map((solution) => (
              <div className="result-group" key={solution.name}>
                <p className="group-tag">{solution.title}</p>
                <ol className="standards">
                  {criteriaOf(solution.content).map((standard) => (
                    <li key={standard}>{standard}</li>
                  ))}
                </ol>
              </div>
            ))}
            <p className="results-note">
              逐条判定在 Lite 的「我的」里完成，服务端记下谁、什么时候。
            </p>
          </>
        )}
      </section>
    </>
  )
}

export default Home
