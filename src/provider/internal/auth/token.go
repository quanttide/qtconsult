// Package auth 校验写操作的 Bearer 令牌，并把令牌限定到工作区。
//
// 令牌两种形态：
//   - "<secret>"：全局令牌，可写任意工作区
//   - "<workspace>:<secret>"：范围令牌，只能写该工作区，写别的工作区返回 403
package auth

import (
	"encoding/json"
	"net/http"
	"strings"
)

// Guard 返回写操作的守卫中间件。apiToken 为空表示未开启鉴权，直接放行。
func Guard(apiToken string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if apiToken == "" {
				next.ServeHTTP(w, r)
				return
			}

			raw, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
			if !ok || raw == "" {
				writeError(w, http.StatusUnauthorized, "unauthorized", "Missing token")
				return
			}

			scope, secret := split(raw)
			if secret != apiToken {
				writeError(w, http.StatusUnauthorized, "unauthorized", "Invalid token")
				return
			}
			if scope != "" && scope != r.PathValue("workspace_id") {
				writeError(w, http.StatusForbidden, "forbidden",
					"Token scoped to workspace '"+scope+"'")
				return
			}

			next.ServeHTTP(w, r)
		})
	}
}

// split 把令牌拆成范围与密钥；无冒号时范围为全局。
func split(token string) (scope, secret string) {
	if i := strings.Index(token, ":"); i >= 0 {
		return token[:i], token[i+1:]
	}
	return "", token
}

type errorDetail struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

type errorBody struct {
	Error errorDetail `json:"error"`
}

func writeError(w http.ResponseWriter, status int, code, message string) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(errorBody{Error: errorDetail{Code: code, Message: message}})
}
