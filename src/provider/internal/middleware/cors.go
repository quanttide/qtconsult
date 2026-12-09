// Package middleware 提供跨域等通用 HTTP 中间件。
package middleware

import "net/http"

// WithCORS 跨域支持（Studio 走 Flutter Web 时跨源直连）：
// 回显 Origin，允许 Authorization 头，OPTIONS 预检直接 204。
// 注：鉴权仍靠令牌本身，CORS 只是浏览器同源策略的配套，不是安全边界。
func WithCORS(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if origin := r.Header.Get("Origin"); origin != "" {
			w.Header().Set("Access-Control-Allow-Origin", origin)
			w.Header().Set("Vary", "Origin")
			w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
			w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type")
			w.Header().Set("Access-Control-Max-Age", "600")
		}
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}
