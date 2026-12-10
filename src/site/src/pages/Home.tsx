import { useCallback, useEffect, useState } from 'react'
import { EXTERNAL_LINKS } from '../routes'
import { fetchSolutions, type Solution } from '../services/solutions'

type Load =
  | { status: 'loading' }
  | { status: 'error'; message: string }
  | { status: 'ready'; solutions: Solution[] }

// 首页：方案速览、方案目录、一个方案的解剖、开始路径。
// 数据与 Lite 同源（provider 的 GET /solutions），拉不到给重试，不静默降级
function Home() {
  const [load, setLoad] = useState<Load>({ status: 'loading' })
  const [selected, setSelected] = useState<string | null>(null)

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

  const solutions = load.status === 'ready' ? load.solutions : []
  const current = solutions.find((s) => s.slug === selected) ?? solutions[0]

  return (
    <main>
      <section className="hero">
        <div className="hero-text">
          <p className="eyebrow">量潮咨询 · 方案</p>
          <h1>一件事，做到换个人也能跑通</h1>
          <p className="lead">
            目标、步骤、验收标准全写在方案里。到 Lite 认领，自己接入，逐条勾过才算完。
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
            <a className="btn-ghost" href="#inside">
              看一个方案怎么解
            </a>
          </div>
        </div>
        <div className="hero-card" aria-label="方案速览">
          {current ? (
            <>
              <p className="card-name">{current.name}</p>
              <p className="card-summary">{current.summary}</p>
              <div className="card-meta">
                <span>{current.steps.length} 步</span>
                <span>{current.acceptance.length} 条验收</span>
              </div>
            </>
          ) : (
            <p className="muted">
              {load.status === 'loading' ? '正在读方案…' : '方案没拉到'}
            </p>
          )}
        </div>
      </section>

      {load.status === 'error' && (
        <section className="panel-error">
          <p>{load.message}</p>
          <button className="btn-retry" onClick={retry}>
            重试
          </button>
        </section>
      )}

      {load.status !== 'error' && (
        <>
          <section id="solutions" className="section">
            <h2>摆在这里的方案</h2>
            {load.status === 'ready' && (
              <p className="section-note">点一张卡，下面解剖它。</p>
            )}
            <div className="solution-grid">
              {load.status === 'ready'
                ? solutions.map((s) => (
                    <button
                      key={s.slug}
                      className={s.slug === current?.slug ? 'solution-card active' : 'solution-card'}
                      onClick={() => setSelected(s.slug)}
                      aria-pressed={s.slug === current?.slug}
                    >
                      <span className="card-name">{s.name}</span>
                      <span className="card-summary">{s.summary}</span>
                      <span className="card-meta">
                        <span>{s.steps.length} 步</span>
                        <span>{s.acceptance.length} 条验收</span>
                      </span>
                    </button>
                  ))
                : [0, 1].map((i) => (
                    <div key={i} className="solution-card skeleton" aria-hidden="true" />
                  ))}
            </div>
          </section>

          <section id="inside" className="section">
            <h2>{current ? `${current.name} · 解剖` : '方案解剖'}</h2>
            {current ? (
              <div className="contract">
                <div className="contract-row">
                  <span className="tag">问题</span>
                  <p>{current.problem}</p>
                </div>
                <div className="contract-row">
                  <span className="tag">目标</span>
                  <p className="goal">{current.goal}</p>
                </div>
                <div className="slots" aria-label="三个槽位">
                  {Object.values(current.slots).map((slot) => (
                    <span className="slot" key={slot}>
                      {slot}
                    </span>
                  ))}
                </div>
                <ol className="steps">
                  {current.steps.map((step, i) => (
                    <li
                      key={step}
                      className={
                        i === current.steps.length - 1 ? 'step handover' : 'step'
                      }
                    >
                      <span className="step-no">{i + 1}</span>
                      <span className="step-text">{step}</span>
                    </li>
                  ))}
                </ol>
                <div className="acceptance">
                  <h3>验收标准</h3>
                  <p className="section-note">
                    勾选在 Lite 的「我的」里做，判定由服务端记下谁、什么时候。
                  </p>
                  <ul>
                    {current.acceptance.map((c) => (
                      <li key={c.id}>
                        <span className="box" aria-hidden="true" />
                        {c.standard}
                      </li>
                    ))}
                  </ul>
                </div>
              </div>
            ) : (
              <div className="contract skeleton-block" aria-hidden="true" />
            )}
          </section>
        </>
      )}

      <section id="start" className="section">
        <h2>怎么开始</h2>
        <div className="start-grid">
          <div className="start-card">
            <span className="start-no">1</span>
            <h3>认领</h3>
            <p>
              到 Lite 登录，选中方案，填本企业接入的三个产品：存储、计算、连接器。
            </p>
          </div>
          <div className="start-card">
            <span className="start-no">2</span>
            <h3>接入</h3>
            <p>按方案步骤自己接入。每步都有硬标准：读得到、改得动、看得到。</p>
          </div>
          <div className="start-card">
            <span className="start-no">3</span>
            <h3>验收</h3>
            <p>
              逐条勾判定，服务端盖「谁、什么时候」。最后换个人只看手册走一遍，跑通才算完。
            </p>
          </div>
        </div>
      </section>
    </main>
  )
}

export default Home
