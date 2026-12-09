// 后端基址的唯一来源：provider 的网关地址，构建时注入。
const injected: string | undefined = import.meta.env.VITE_QTCONSULT_API_BASE_URL

// 空串与未设同义：缺配置时退回本地开发地址，而不是拼出相对路径
export const API_BASE_URL: string = injected && injected.trim() !== '' ? injected : 'http://localhost:8080'
