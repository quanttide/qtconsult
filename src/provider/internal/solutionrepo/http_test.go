package solutionrepo_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"

	consult "github.com/quanttide/quanttide-consult-toolkit/packages/go/pkg"

	"github.com/quanttide/qtconsult-provider/internal/solutionrepo"
)

const auth = "Bearer good-token"

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func TestListAndGet(t *testing.T) {
	sol := consult.Solution{ID: "id-1", Name: "vibe-coding", Title: "AI 编程", Content: "## 方案\n"}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/solutions":
			if got := r.URL.Query().Get("parent"); got != "software-engineering" {
				t.Errorf("parent 查询参数不符：%q", got)
			}
			writeJSON(w, http.StatusOK, []consult.Solution{sol})
		case "/solutions/id-1":
			writeJSON(w, http.StatusOK, sol)
		case "/solutions/missing":
			writeJSON(w, http.StatusNotFound, map[string]any{"error": map[string]string{"code": "not_found", "message": "方案不存在"}})
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	t.Cleanup(srv.Close)

	repo := solutionrepo.NewHTTP(srv.URL, auth, nil)
	rows, repoErr := repo.List(context.Background(), "software-engineering")
	if repoErr != nil || len(rows) != 1 || rows[0].Name != "vibe-coding" {
		t.Fatalf("List 结果不对：%+v %v", rows, repoErr)
	}

	got, repoErr := repo.Get(context.Background(), "id-1")
	if repoErr != nil || got == nil || got.ID != "id-1" {
		t.Fatalf("Get 结果不对：%+v %v", got, repoErr)
	}

	missing, repoErr := repo.Get(context.Background(), "missing")
	if repoErr != nil || missing != nil {
		t.Fatalf("Get 404 应回 (nil, nil)：%+v %v", missing, repoErr)
	}
}

func TestWritesRequireAuthorization(t *testing.T) {
	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusOK)
	}))
	t.Cleanup(srv.Close)

	repo := solutionrepo.NewHTTP(srv.URL, "", nil)
	_, repoErr := repo.Create(context.Background(), consult.Solution{Name: "n", Title: "t", Content: "c"})
	var rejected *consult.RepositoryRejectedError
	if !errors.As(repoErr, &rejected) || rejected.Error() != "服务端拒绝：写操作要登录身份云" {
		t.Fatalf("无令牌写应拒绝：%v", repoErr)
	}
	if hits.Load() != 0 {
		t.Fatal("没有令牌不应发出请求")
	}
}

func TestWriteSemantics(t *testing.T) {
	var gotMethod, gotPath, gotAuth string
	var gotBody consult.Solution
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodPut || r.Method == http.MethodPost {
			gotMethod, gotPath, gotAuth = r.Method, r.URL.Path, r.Header.Get("Authorization")
			_ = json.NewDecoder(r.Body).Decode(&gotBody)
		}
		switch {
		case r.Method == http.MethodPost && r.URL.Path == "/solutions":
			gotBody.ID = "id-new"
			writeJSON(w, http.StatusCreated, gotBody)
		case r.Method == http.MethodPut && r.URL.Path == "/solutions/id-1":
			writeJSON(w, http.StatusOK, gotBody)
		case r.Method == http.MethodPut && r.URL.Path == "/solutions/missing":
			writeJSON(w, http.StatusNotFound, map[string]any{"error": map[string]string{"code": "not_found", "message": "方案不存在"}})
		case r.Method == http.MethodDelete && r.URL.Path == "/solutions/missing":
			writeJSON(w, http.StatusNotFound, map[string]any{"error": map[string]string{"code": "not_found", "message": "方案不存在"}})
		default:
			writeJSON(w, http.StatusConflict, map[string]any{"error": map[string]string{"code": "conflict", "message": "同 id 的方案已存在"}})
		}
	}))
	t.Cleanup(srv.Close)

	repo := solutionrepo.NewHTTP(srv.URL, auth, nil)
	created, repoErr := repo.Create(context.Background(), consult.Solution{Name: "vibe-coding", Title: "AI 编程", Content: "## 方案\n"})
	if repoErr != nil || created.ID != "id-new" || gotMethod != http.MethodPost || gotAuth != auth {
		t.Fatalf("Create 转发不对：%+v %v (%s %s %s)", created, repoErr, gotMethod, gotPath, gotAuth)
	}

	updated, repoErr := repo.Update(context.Background(), "id-1", consult.Solution{Name: "vibe-coding", Title: "AI 编程", Content: "## 方案\n"})
	if repoErr != nil || updated.ID != "id-1" || gotPath != "/solutions/id-1" || gotBody.ID != "id-1" {
		t.Fatalf("Update 应以路径 id 为准：%+v %v (%s %s)", updated, repoErr, gotPath, gotBody.ID)
	}

	_, repoErr = repo.Update(context.Background(), "missing", consult.Solution{Name: "n", Title: "t", Content: "c"})
	var notFound *consult.RepositoryNotFoundError
	if !errors.As(repoErr, &notFound) || notFound.ID != "missing" {
		t.Fatalf("Update 404 应回 NotFound：%v", repoErr)
	}

	repoErr = repo.Delete(context.Background(), "missing")
	if !errors.As(repoErr, &notFound) || notFound.ID != "missing" {
		t.Fatalf("Delete 404 应回 NotFound：%v", repoErr)
	}
}

func TestRejectedCarriesStatusAndMessage(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusUnauthorized, map[string]any{
			"error": map[string]string{"code": "token_expired", "message": "令牌已过期，请重新创建"},
		})
	}))
	t.Cleanup(srv.Close)

	repo := solutionrepo.NewHTTP(srv.URL, auth, nil)
	repoErr := repo.Delete(context.Background(), "id-1")
	var rejected *consult.RepositoryRejectedError
	if !errors.As(repoErr, &rejected) || rejected.Status != http.StatusUnauthorized || rejected.Message != "令牌已过期，请重新创建" {
		t.Fatalf("拒绝错误应带状态与文案：%v", repoErr)
	}
}

func TestUnavailableOnTransportAndDecodeErrors(t *testing.T) {
	closed := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {}))
	url := closed.URL
	closed.Close()

	repo := solutionrepo.NewHTTP(url, auth, nil)
	_, repoErr := repo.List(context.Background(), "")
	var unavailable *consult.RepositoryUnavailableError
	if !errors.As(repoErr, &unavailable) {
		t.Fatalf("连不上应回 Unavailable：%v", repoErr)
	}

	bad := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(strings.Repeat("not json", 1)))
	}))
	t.Cleanup(bad.Close)
	repo = solutionrepo.NewHTTP(bad.URL, auth, nil)
	if _, repoErr := repo.List(context.Background(), ""); !errors.As(repoErr, &unavailable) {
		t.Fatalf("响应读不了应回 Unavailable：%v", repoErr)
	}
}
