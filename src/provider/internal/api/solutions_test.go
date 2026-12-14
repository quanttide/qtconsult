package api_test

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"sort"
	"strings"
	"sync"
	"testing"

	consult "github.com/quanttide/quanttide-consult-toolkit/packages/go/pkg"

	"github.com/quanttide/qtconsult-provider/internal/api"
)

const dataPlaneAuth = "Bearer good-token"

type recordedWrite struct {
	method        string
	path          string
	authorization string
	body          consult.Solution
}

// fakeDataPlane 是 qtcloud-consult provider 的内存桩：五支接口与真实数据面同形，
// 写操作要求 Bearer good-token，用来验证旧接口的令牌透传。
type fakeDataPlane struct {
	mu     sync.Mutex
	items  map[string]consult.Solution
	writes []recordedWrite
	seq    int
}

func newFakeDataPlane(t *testing.T) (*httptest.Server, *fakeDataPlane) {
	t.Helper()
	dp := &fakeDataPlane{items: map[string]consult.Solution{}}
	srv := httptest.NewServer(http.HandlerFunc(dp.serveHTTP))
	t.Cleanup(srv.Close)
	return srv, dp
}

func writeDPJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeDPError(w http.ResponseWriter, status int, code, message string) {
	writeDPJSON(w, status, map[string]any{
		"error": map[string]string{"code": code, "message": message},
	})
}

func (dp *fakeDataPlane) authorized(w http.ResponseWriter, r *http.Request) bool {
	if r.Header.Get("Authorization") != dataPlaneAuth {
		writeDPError(w, http.StatusUnauthorized, "authorization_required", "authorization required")
		return false
	}
	return true
}

func (dp *fakeDataPlane) serveHTTP(w http.ResponseWriter, r *http.Request) {
	switch {
	case r.Method == http.MethodGet && r.URL.Path == "/solutions":
		dp.mu.Lock()
		rows := make([]consult.Solution, 0, len(dp.items))
		for _, item := range dp.items {
			rows = append(rows, item)
		}
		dp.mu.Unlock()
		sort.Slice(rows, func(i, j int) bool {
			if rows[i].Name != rows[j].Name {
				return rows[i].Name < rows[j].Name
			}
			return rows[i].ID < rows[j].ID
		})
		writeDPJSON(w, http.StatusOK, rows)

	case r.Method == http.MethodGet && strings.HasPrefix(r.URL.Path, "/solutions/"):
		id := strings.TrimPrefix(r.URL.Path, "/solutions/")
		dp.mu.Lock()
		item, ok := dp.items[id]
		dp.mu.Unlock()
		if !ok {
			writeDPError(w, http.StatusNotFound, "not_found", "方案不存在")
			return
		}
		writeDPJSON(w, http.StatusOK, item)

	case r.Method == http.MethodPost && r.URL.Path == "/solutions":
		if !dp.authorized(w, r) {
			return
		}
		var in consult.Solution
		if err := json.NewDecoder(r.Body).Decode(&in); err != nil {
			writeDPError(w, http.StatusBadRequest, "bad_request", "请求体不是合法 JSON")
			return
		}
		recorded := in
		dp.mu.Lock()
		if in.ID == "" {
			dp.seq++
			in.ID = fmt.Sprintf("00000000-0000-4000-8000-%012d", dp.seq)
		}
		if _, exists := dp.items[in.ID]; exists {
			dp.mu.Unlock()
			writeDPError(w, http.StatusConflict, "conflict", "同 id 的方案已存在")
			return
		}
		dp.items[in.ID] = in
		dp.writes = append(dp.writes, recordedWrite{
			method: r.Method, path: r.URL.Path, authorization: r.Header.Get("Authorization"), body: recorded,
		})
		dp.mu.Unlock()
		writeDPJSON(w, http.StatusCreated, in)

	case r.Method == http.MethodPut && strings.HasPrefix(r.URL.Path, "/solutions/"):
		if !dp.authorized(w, r) {
			return
		}
		id := strings.TrimPrefix(r.URL.Path, "/solutions/")
		var in consult.Solution
		if err := json.NewDecoder(r.Body).Decode(&in); err != nil {
			writeDPError(w, http.StatusBadRequest, "bad_request", "请求体不是合法 JSON")
			return
		}
		dp.mu.Lock()
		if _, exists := dp.items[id]; !exists {
			dp.mu.Unlock()
			writeDPError(w, http.StatusNotFound, "not_found", "方案不存在")
			return
		}
		in.ID = id
		dp.items[id] = in
		dp.writes = append(dp.writes, recordedWrite{
			method: r.Method, path: r.URL.Path, authorization: r.Header.Get("Authorization"), body: in,
		})
		dp.mu.Unlock()
		writeDPJSON(w, http.StatusOK, in)

	case r.Method == http.MethodDelete && strings.HasPrefix(r.URL.Path, "/solutions/"):
		if !dp.authorized(w, r) {
			return
		}
		id := strings.TrimPrefix(r.URL.Path, "/solutions/")
		dp.mu.Lock()
		if _, exists := dp.items[id]; !exists {
			dp.mu.Unlock()
			writeDPError(w, http.StatusNotFound, "not_found", "方案不存在")
			return
		}
		delete(dp.items, id)
		dp.writes = append(dp.writes, recordedWrite{
			method: r.Method, path: r.URL.Path, authorization: r.Header.Get("Authorization"),
		})
		dp.mu.Unlock()
		writeDPJSON(w, http.StatusOK, map[string]string{"deleted": id})

	default:
		writeDPError(w, http.StatusNotFound, "not_found", "not found")
	}
}

func TestSolutionsFacadeUpsertsThroughDataPlane(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	body := `{"name":"vibe-working","title":"AI 办公","description":"员工自己让 AI 读写文档。","content":"## 验收\n\n- [ ] 读得到自己的文档。\n"}`
	rec := do(t, h, http.MethodPut, "/solutions/vibe-working", body, "Bearer good-token")
	if rec.Code != http.StatusOK {
		t.Fatalf("首次写入应 200，实际 %d: %s", rec.Code, rec.Body.String())
	}
	if strings.Contains(rec.Body.String(), `"id"`) {
		t.Fatalf("旧接口响应仍应是四字段，不带 id：%s", rec.Body.String())
	}

	dp.mu.Lock()
	if len(dp.writes) != 1 || dp.writes[0].method != http.MethodPost || dp.writes[0].authorization != dataPlaneAuth {
		dp.mu.Unlock()
		t.Fatalf("首次写入应 POST 到数据面并透传 Authorization：%+v", dp.writes)
	}
	if dp.writes[0].body.ID != "" || dp.writes[0].body.Name != "vibe-working" {
		dp.mu.Unlock()
		t.Fatalf("旧接口提交的应是无 id 的方案：%+v", dp.writes[0].body)
	}
	var created consult.Solution
	for _, item := range dp.items {
		created = item
	}
	dp.mu.Unlock()

	updated := `{"name":"vibe-working","title":"AI 办公","description":"员工自己让 AI 读写文档。","content":"## 验收\n\n- [ ] 改写写回文档后刷新还在。\n"}`
	rec = do(t, h, http.MethodPut, "/solutions/vibe-working", updated, "Bearer good-token")
	if rec.Code != http.StatusOK {
		t.Fatalf("同名再写入应整条替换，实际 %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "改写写回文档后刷新还在。") {
		t.Fatalf("更新后的内容应回显：%s", rec.Body.String())
	}

	dp.mu.Lock()
	defer dp.mu.Unlock()
	if len(dp.writes) != 2 || dp.writes[1].method != http.MethodPut || dp.writes[1].path != "/solutions/"+created.ID {
		t.Fatalf("同名再写入应按原 id PUT：%+v", dp.writes)
	}
	if dp.writes[1].authorization != dataPlaneAuth {
		t.Fatalf("写请求应透传承载方 Bearer：%+v", dp.writes[1])
	}
	if len(dp.items) != 1 {
		t.Fatalf("替换语义不应新增第二条：%+v", dp.items)
	}
}

func TestSolutionsFacadeRejectsInvalidBeforeDataPlane(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodPut, "/solutions/vibe-working",
		`{"name":"another-name","title":"标题","content":"正文"}`, "Bearer good-token")
	if rec.Code != http.StatusBadRequest || !strings.Contains(rec.Body.String(), "name 与路径不一致") {
		t.Fatalf("name 与路径不一致应 400：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodPut, "/solutions/vibe-working",
		`{"name":"vibe-working","title":"","content":"正文"}`, "Bearer good-token")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("缺 title 应 400：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodPut, "/solutions/claims",
		`{"name":"claims","title":"标题","content":"正文"}`, "Bearer good-token")
	if rec.Code != http.StatusBadRequest || !strings.Contains(rec.Body.String(), "认领目录") {
		t.Fatalf("保留旧规矩：name 不能与认领目录重名：%d %s", rec.Code, rec.Body.String())
	}

	dp.mu.Lock()
	defer dp.mu.Unlock()
	if len(dp.writes) != 0 {
		t.Fatalf("本地校验失败不应调用数据面：%+v", dp.writes)
	}
}

func TestSolutionsFacadeMapsDataPlaneFailure(t *testing.T) {
	dp := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		writeDPError(w, http.StatusBadGateway, "auth_upstream_unavailable", "身份云不可用")
	}))
	t.Cleanup(dp.Close)

	auth := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(okUser))
	}))
	t.Cleanup(auth.Close)

	st := newTestStore(t)
	t.Cleanup(func() { _ = st.Close() })
	h := api.New(st, api.Options{AuthBase: auth.URL, SolutionsBase: dp.URL}).Router()

	rec := do(t, h, http.MethodGet, "/solutions", "", "")
	if rec.Code != http.StatusBadGateway || !strings.Contains(rec.Body.String(), "upstream_unavailable") {
		t.Fatalf("数据面故障应 502 upstream_unavailable：%d %s", rec.Code, rec.Body.String())
	}
}
