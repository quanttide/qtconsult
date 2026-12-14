// 登录门：只用于「我的」页，方案页不经过这里。
//
// 未登录只给登录表单；登录成功后由 AuthProvider 把 token 落到本地，
// 组件重渲染显示账号卡与退出。失败照实说，不吞成"请重试"。
import { useState, type FormEvent } from 'react'
import { useAuth } from 'react-quanttide-auth'

export default function LoginGate() {
  const { token, info, login, logout } = useAuth()
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  if (token) {
    const name = info?.nickname || info?.username || '已登录'
    return (
      <section className="accountCard" aria-label="账号">
        <div className="accountAvatar" aria-hidden="true">
          {name.slice(0, 1)}
        </div>
        <div className="accountMeta">
          <span className="accountName">{name}</span>
          <span className="accountSub">{info?.username ? `@${info.username}` : '已登录'}</span>
        </div>
        <button type="button" className="accountLogout" onClick={logout}>
          退出
        </button>
      </section>
    )
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    setBusy(true)
    setError(null)
    void login(username.trim(), password).then(
      () => {
        setPassword('')
        setBusy(false)
      },
      (err: unknown) => {
        setError(err instanceof Error ? err.message : '登录失败')
        setBusy(false)
      },
    )
  }

  return (
    <section className="loginGate" aria-label="登录">
      <h2>登录</h2>
      <p className="loginHint">登录后查看账号信息。</p>
      <form className="loginForm" onSubmit={submit}>
        <label>
          用户名
          <input
            value={username}
            onChange={(event) => setUsername(event.target.value)}
            autoComplete="username"
            required
          />
        </label>
        <label>
          密码
          <input
            type="password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            autoComplete="current-password"
            required
          />
        </label>
        {error ? (
          <p className="loginError" role="alert">
            {error}
          </p>
        ) : null}
        <button type="submit" disabled={busy}>
          {busy ? '登录中…' : '登录'}
        </button>
      </form>
    </section>
  )
}
