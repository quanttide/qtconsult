// 登录窗：量潮账号密码登录与注册（与身份云 Lite 同一账号系统）。
// 认领方案需要登录，不该为了弹窗把人赶回「我的」。
import { useState, type FormEvent } from 'react'
import { AuthError, WAKING_HINT, useAuth } from 'react-quanttide-auth'

type AuthMode = 'login' | 'register'

function LoginDialog(props: { onClose: () => void }) {
  const { login, register } = useAuth()
  const [mode, setMode] = useState<AuthMode>('login')
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [hint, setHint] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  const isLogin = mode === 'login'

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setLoading(true)
    setHint(null)
    setError(null)
    try {
      const account = username.trim()
      if (isLogin) {
        await login(account, password, { onRetry: ({ hint: h }) => setHint(h) })
      } else {
        await register(account, password)
      }
      props.onClose()
    } catch (err) {
      if (err instanceof AuthError) {
        setError(err.message)
        if (err.message === WAKING_HINT) setHint(WAKING_HINT)
      } else {
        setError('登录没成功，请稍后再试')
      }
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="liteDialogMask" role="presentation">
      <form className="liteDialog" aria-label="登录量潮账号" onSubmit={submit}>
        <h2>{isLogin ? '登录量潮账号' : '注册量潮账号'}</h2>
        <label>
          用户名
          <input
            value={username}
            onChange={(e) => setUsername(e.target.value)}
            autoComplete="username"
            required
          />
        </label>
        <label>
          密码
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            autoComplete={isLogin ? 'current-password' : 'new-password'}
            required
          />
        </label>
        {hint && <p className="liteHint">{hint}</p>}
        {error && <p className="liteError">{error}</p>}
        <div className="liteDialogActions">
          <button type="button" className="liteGhost" onClick={props.onClose} disabled={loading}>
            取消
          </button>
          <button type="submit" disabled={loading}>
            {loading ? '处理中…' : isLogin ? '登录' : '注册'}
          </button>
        </div>
        <button
          type="button"
          className="liteSwitch"
          onClick={() => {
            setMode(isLogin ? 'register' : 'login')
            setError(null)
          }}
        >
          {isLogin ? '没有账号？注册' : '已有账号？登录'}
        </button>
      </form>
    </div>
  )
}

export default LoginDialog
