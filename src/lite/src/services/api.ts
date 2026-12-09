// 后端基址的唯一来源：provider 的网关地址，构建时注入。
export const API_BASE_URL: string =
  import.meta.env.VITE_QTCONSULT_API_BASE_URL ?? 'http://localhost:8080'
