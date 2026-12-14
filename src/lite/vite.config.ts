import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

const REQUIRED_ENV = ['QTCLOUD_CONSULT_PROVIDER_URL', 'QTCONSULT_AUTH_BASE_URL'] as const

// 打正式包必须有后端与身份云基址：线上产物带着 localhost 兜底发出去，页面只会报 Failed to fetch。
// 在构建这一层拦住，而不是等用户在浏览器里发现。
function requireBaseUrls() {
  return {
    name: 'require-base-urls',
    apply: 'build' as const,
    configResolved(config: { mode: string }) {
      for (const key of REQUIRED_ENV) {
        const value = process.env[key]
        if (!value || value.trim() === '') {
          throw new Error(
            `缺 ${key}：正式构建必须给基址（数据面如 https://api.quanttide.com/qtcloud-consult，` +
              `身份云如 https://api.quanttide.com/qtcloud-auth）。当前 mode=${config.mode}`,
          )
        }
      }
    },
  }
}

// 环境变量不带 VITE_ 前缀（仓库约定）：构建期把进程环境映射进 import.meta.env；
// 缺省与未设同义，源码侧退回包内/本地默认
function injectEnv() {
  return {
    name: 'inject-env',
    apply: 'build' as const,
    config() {
      return {
        define: {
          'import.meta.env.QTCLOUD_CONSULT_PROVIDER_URL': JSON.stringify(
            process.env.QTCLOUD_CONSULT_PROVIDER_URL ?? '',
          ),
          'import.meta.env.QTCONSULT_AUTH_BASE_URL': JSON.stringify(
            process.env.QTCONSULT_AUTH_BASE_URL ?? '',
          ),
        },
      }
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), requireBaseUrls(), injectEnv()],
})
