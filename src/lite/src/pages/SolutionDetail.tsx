// 方案详情：槽位与产品分开——方案固定三个槽位与三条验收标准，产品落在「本企业接入」。
// 验收判定写服务端（谁在什么时候判的由服务端盖章），页面按名单渲染，不在本地记结论。
import { useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { progressOf, useClaims } from '../components/claimsContext'
import { findSolutionDetail } from '../data/solutions'

export default function SolutionDetail() {
  const { slug } = useParams()
  const { token } = useAuth()
  const { claims, claim, mark } = useClaims()
  const [org, setOrg] = useState('')
  const [busy, setBusy] = useState(false)
  const [notice, setNotice] = useState<string | null>(null)
  const [loginOpen, setLoginOpen] = useState(false)

  const solution = slug ? findSolutionDetail(slug) : undefined
  if (!solution) return <Navigate to="/" replace />

  const standards = solution.acceptance
  const mine = claims.find((row) => row.solution === solution.slug)
  const { done, passed } = progressOf(mine, standards.length)
  const verdict = passed ? '可交付' : `待验 ${done}/${standards.length}`
  const loggedIn = token !== null

  const onClaim = async () => {
    setNotice(null)
    if (!loggedIn) {
      setLoginOpen(true)
      return
    }
    setBusy(true)
    try {
      await claim({
        solution: solution.slug,
        org: org.trim(),
        storage: solution.deployment.storage,
        compute: solution.deployment.compute,
        connector: solution.deployment.connector,
      })
    } catch (err) {
      setNotice(err instanceof Error ? err.message : '认领没成功')
    } finally {
      setBusy(false)
    }
  }

  const onMark = async (criterion: string, next: boolean) => {
    setNotice(null)
    setBusy(true)
    try {
      await mark(solution.slug, criterion, next)
    } catch (err) {
      setNotice(err instanceof Error ? err.message : '判定没保存')
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="liteCard">
      <Link to="/" className="liteBack">
        ← 解决方案
      </Link>
      <p className="liteTag">solutions/{solution.slug}</p>
      <h1>{solution.name}</h1>
      <p>{solution.problem}</p>
      <div className="liteBadge">{mine ? verdict : '未认领'}</div>
      <p className="liteConclusion">{solution.conclusion}</p>
      <div className="liteModules">
        <span>{solution.slots.storage}</span>
        <span>{solution.slots.compute}</span>
        <span>{solution.slots.connector}</span>
      </div>
      <section className="liteSection">
        <h2>本企业接入</h2>
        <dl className="liteDeployment">
          <div>
            <dt>{solution.slots.storage}</dt>
            <dd>{solution.deployment.storage}</dd>
          </div>
          <div>
            <dt>{solution.slots.compute}</dt>
            <dd>{solution.deployment.compute}</dd>
          </div>
          <div>
            <dt>{solution.slots.connector}</dt>
            <dd>{solution.deployment.connector}</dd>
          </div>
        </dl>
        {mine ? (
          <p className="mineHint">
            已认领：{mine.org || '未填企业'} · 认领人 {mine.username}
          </p>
        ) : (
          <div className="liteClaimBox">
            <label>
              企业名
              <input
                value={org}
                onChange={(event) => setOrg(event.target.value)}
                placeholder="认领这个方案的企业"
              />
            </label>
            <button type="button" onClick={() => void onClaim()} disabled={busy}>
              {loggedIn ? '认领这个方案' : '登录后认领'}
            </button>
          </div>
        )}
        {notice && <p className="liteError">{notice}</p>}
      </section>
      <section className="liteSection">
        <h2>目标</h2>
        <p className="liteGoal">{solution.goal}</p>
      </section>
      <section className="liteSection">
        <h2>步骤</h2>
        <ol className="liteSteps">
          {solution.steps.map((step) => (
            <li key={step}>{step}</li>
          ))}
        </ol>
      </section>
      <section className="liteSection">
        <h2>验收标准</h2>
        <ul className="liteCheckList">
          {standards.map((item) => {
            const markRow = mine?.marks?.[item.id]
            return (
              <li key={item.id} className="liteCheck">
                <label>
                  <input
                    type="checkbox"
                    checked={Boolean(markRow?.passed)}
                    disabled={!mine || busy}
                    onChange={(event) => void onMark(item.id, event.target.checked)}
                  />
                  {item.standard}
                </label>
                {markRow && (
                  <p className="liteMarkBy">
                    {markRow.by} · {markRow.at}
                  </p>
                )}
              </li>
            )
          })}
        </ul>
        {!mine && <p className="mineHint">认领之后才能逐条判定。</p>}
      </section>
      {solution.source && (
        <a className="liteSource" href={solution.source} target="_blank" rel="noopener">
          咨询档案 →
        </a>
      )}
      {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
    </section>
  )
}
