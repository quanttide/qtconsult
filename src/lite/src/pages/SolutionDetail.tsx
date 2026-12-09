import { useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { findSolution, vibeWorking } from '../data/solutions'

export default function SolutionDetail() {
  const { slug } = useParams()
  const [passed, setPassed] = useState<Record<string, boolean>>({})
  const meta = slug ? findSolution(slug) : undefined
  if (!meta || meta.slug !== 'vibe-working') return <Navigate to="/" replace />

  const standards = vibeWorking.acceptance
  const done = standards.filter((item) => passed[item.id]).length
  const verdict = done === standards.length ? '可交付' : `待验 ${done}/${standards.length}`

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
      <section className="liteSection">
        <h2>目标</h2>
        <p className="liteGoal">{vibeWorking.goal}</p>
      </section>
      <section className="liteSection">
        <h2>步骤</h2>
        <ol className="liteDecisions">
          {vibeWorking.steps.map((node) => (
            <li key={node.id} className="liteDecision">
              <p className="liteQuestion">{node.question}</p>
              <ul className="liteBranches">
                {node.branches.map((branch) => (
                  <li key={branch.when}>
                    <span className="liteWhen">{branch.when}</span> → {branch.then}
                  </li>
                ))}
              </ul>
            </li>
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
      <a className="liteSource" href={vibeWorking.source} target="_blank" rel="noopener">
        咨询档案 →
      </a>
    </section>
  )
}
