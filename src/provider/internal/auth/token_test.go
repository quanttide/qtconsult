package auth

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

// newRequest 造一个带 workspace_id 路径参数的请求。
func newRequest(token, workspaceID string) *http.Request {
	r := httptest.NewRequest(http.MethodPost, "/workspaces/"+workspaceID+"/projects/p/cards", nil)
	r.SetPathValue("workspace_id", workspaceID)
	if token != "" {
		r.Header.Set("Authorization", "Bearer "+token)
	}
	return r
}

func TestSplit(t *testing.T) {
	scope, secret := split("workspace1:secret")
	if scope != "workspace1" || secret != "secret" {
		t.Fatalf("范围令牌拆分错：%q %q", scope, secret)
	}
	scope, secret = split("secret")
	if scope != "" || secret != "secret" {
		t.Fatalf("全局令牌拆分错：%q %q", scope, secret)
	}
}

func TestGuardDisabled(t *testing.T) {
	next := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusCreated) })
	rec := httptest.NewRecorder()

	Guard("")(next).ServeHTTP(rec, newRequest("", "workspace1"))
	if rec.Code != http.StatusCreated {
		t.Fatalf("未开启鉴权时应放行，实际 %d", rec.Code)
	}
}

func TestGuardCases(t *testing.T) {
	next := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusCreated) })
	handler := Guard("secret")(next)

	cases := []struct {
		name        string
		token       string
		workspaceID string
		want        int
	}{
		{"无令牌", "", "workspace1", http.StatusUnauthorized},
		{"错令牌", "wrong", "workspace1", http.StatusUnauthorized},
		{"全局令牌", "secret", "workspace1", http.StatusCreated},
		{"范围令牌命中", "workspace1:secret", "workspace1", http.StatusCreated},
		{"范围令牌越界", "workspace0:secret", "workspace1", http.StatusForbidden},
	}

	for _, c := range cases {
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, newRequest(c.token, c.workspaceID))
		if rec.Code != c.want {
			t.Fatalf("%s: 期望 %d，实际 %d", c.name, c.want, rec.Code)
		}
	}
}
