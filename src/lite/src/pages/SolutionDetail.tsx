import { useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { findSolution, vibeWorking } from '../data/solutions'

export default function SolutionDetail() {
  const { slug } = useParams()
  const [passed, setPassed] = useState<Record<string, boolean>>({})
  const meta = slug ? findSolution(slug) : undefined
  if (!meta || meta.slug !== 'vibe-working') return <Navigate to="/" replace />

  const checks = vibeWorking.acceptance.checks
  const done = checks.filter((check) => passed[check.id]).length
  const verdict = done === checks.length ? '可交付' : `待验 ${done}/${checks.length}`

  return (
    <section className="liteCard">
      <Link to="/" className="liteBack">
        ← 解决方案
      </Link>
      <p className="liteTag">solutions/vibe-working</p>
      <h1>{vibeWorking.name}</h1>
      <p>{vibeWorking.problem}</p>
      <div className="liteBadge">{verdict}</div>
      <p className="liteConclusion">{vibeWorking.conclusion}</p>
      <div className="liteModules">
        <span>
          {vibeWorking.compute.name} · {vibeWorking.compute.role}
        </span>
        <span>
          {vibeWorking.storage.name} · {vibeWorking.storage.role}
        </span>
      </div>
      <section className="liteAcceptance">
        <h2>验收意图</h2>
        <p className="liteAcceptanceIntent">{vibeWorking.acceptance.intent}</p>
        <ul className="liteCheckList">
          {checks.map((check) => (
            <li key={check.id} className="liteCheck">
              <label>
                <input
                  type="checkbox"
                  checked={Boolean(passed[check.id])}
                  onChange={(event) =>
                    setPassed((prev) => ({ ...prev, [check.id]: event.target.checked }))
                  }
                />
                {check.action}
              </label>
              <p className="liteExpect">预期：{check.expect}</p>
            </li>
          ))}
        </ul>
      </section>
      <a className="liteSource" href={vibeWorking.source} target="_blank" rel="noopener">
        咨询档案 →
      </a>
    </section>
  )
}
