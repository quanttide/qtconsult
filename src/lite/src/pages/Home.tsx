import { Link } from 'react-router-dom'
import { useSolutions } from '../components/solutionsContext'

export default function Home() {
  const { solutions } = useSolutions()

  return (
    <section className="courseSection">
      <div className="grid">
        {solutions.map((solution) => (
          <Link
            key={solution.id}
            to={`/solutions/${solution.name}`}
            className="learnCard"
            aria-label={`查看 ${solution.title}`}
          >
            <div className="courseTop">
              <h3>{solution.title}</h3>
            </div>
            <p className="summary">{solution.description}</p>
            <span className="courseHomeLink" aria-hidden="true">
              方案详情 ›
            </span>
          </Link>
        ))}
      </div>
    </section>
  )
}
