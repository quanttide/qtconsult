import { Link } from 'react-router-dom'
import { useSolutions } from '../components/solutionsContext'

export default function Home() {
  const { solutions } = useSolutions()

  return (
    <section className="liteList">
      <div className="grid">
        {solutions.map((solution) => (
          <article key={solution.id} className="card">
            <Link
              to={`/solutions/${solution.name}`}
              className="cardButton"
              aria-label={`查看 ${solution.title}`}
            >
              <span className="cardTitle">{solution.title}</span>
              <span className="description">{solution.description}</span>
              <span className="cardMore">查看详情 ›</span>
            </Link>
          </article>
        ))}
      </div>
    </section>
  )
}
