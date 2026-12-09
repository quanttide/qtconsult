import { useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { findSolutionDetail } from '../data/solutions'

export default function SolutionDetail() {
  const { slug } = useParams()
  const [passed, setPassed] = useState<Record<string, boolean>>({})
  const solution = slug ? findSolutionDetail(slug) : undefined
  if (!solution) return <Navigate to="/" replace />

  const standards = solution.acceptance
  const done = standards.filter((item) => passed[item.id]).length
  const verdict = done === standards.length ? '可交付' : `待验 ${done}/${standards.length}`

  return (
    <section className="liteCard">
      <Link to="/" className="liteBack">
        ← 解决方案
      </Link>
      <p className="liteTag">solutions/{solution.slug}</p>
      <h1>{solution.name}</h1>
      <p>{solution.problem}</p>
      <div className="liteBadge">{verdict}</div>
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
          {standards.map((item) => (
            <li key={item.id} className="liteCheck">
              <label>
                <input
                  type="checkbox"
                  checked={Boolean(passed[item.id])}
                  onChange={(event) =>
                    setPassed((prev) => ({ ...prev, [item.id]: event.target.checked }))
                  }
                />
                {item.standard}
              </label>
            </li>
          ))}
        </ul>
      </section>
      {solution.source && (
        <a className="liteSource" href={solution.source} target="_blank" rel="noopener">
          咨询档案 →
        </a>
      )}
    </section>
  )
}
