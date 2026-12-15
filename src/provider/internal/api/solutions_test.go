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
// 写操作要求 Bearer good-token，用来验证透传与请求形状。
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
		parent := r.URL.Query().Get("parent")
		dp.mu.Lock()
		rows := make([]consult.Solution, 0, len(dp.items))
		for _, item := range dp.items {
			if parent != "" && item.Parent != parent {
				continue
			}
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

func TestSolutionsListAndGetArePublic(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	body := `{"name":"vibe-working","title":"AI 办公","description":"员工自己让 AI 读写文档。","content":"## 验收\n\n- [ ] 读得到自己的文档。\n"}`
	rec := do(t, h, http.MethodPost, "/solutions", body, "Bearer good-token")
	if rec.Code != http.StatusCreated {
		t.Fatalf("新建应 201，实际 %d: %s", rec.Code, rec.Body.String())
	}
	var created consult.Solution
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil {
		t.Fatalf("新建响应应是裸方案 JSON：%v，%s", err, rec.Body.String())
	}
	if created.ID == "" || created.Name != "vibe-working" {
		t.Fatalf("响应应含数据面生成的 id：%+v", created)
	}

	dp.mu.Lock()
	writes := append([]recordedWrite(nil), dp.writes...)
	dp.mu.Unlock()
	if len(writes) != 1 || writes[0].method != http.MethodPost || writes[0].authorization != dataPlaneAuth {
		t.Fatalf("新建应 POST 到数据面并透传 Authorization：%+v", writes)
	}
	if writes[0].body.ID != "" || writes[0].body.Name != "vibe-working" {
		t.Fatalf("新建请求体的 id 应可省（空）：%+v", writes[0].body)
	}

	rec = do(t, h, http.MethodGet, "/solutions", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("匿名读清单应 200：%d %s", rec.Code, rec.Body.String())
	}
	var list []consult.Solution
	if err := json.Unmarshal(rec.Body.Bytes(), &list); err != nil || len(list) != 1 || list[0].ID != created.ID {
		t.Fatalf("清单应是裸数组且含刚建的方案：%v %s", err, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/"+created.ID, "", "")
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"name":"vibe-working"`) {
		t.Fatalf("按 id 取单条应 200：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/00000000-0000-4000-8000-999999999999", "", "")
	if rec.Code != http.StatusNotFound || !strings.Contains(rec.Body.String(), "not_found") {
		t.Fatalf("未知 id 应 404 not_found：%d %s", rec.Code, rec.Body.String())
	}
}

func TestSolutionsUpdateAndDeleteUseId(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	body := `{"name":"vibe-working","title":"AI 办公","description":"员工自己让 AI 读写文档。","content":"## 验收\n\n- [ ] 读得到自己的文档。\n"}`
	rec := do(t, h, http.MethodPost, "/solutions", body, "Bearer good-token")
	var created consult.Solution
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil {
		t.Fatalf("新建响应解析失败：%v", err)
	}
	if rec.Code != http.StatusCreated || created.ID == "" {
		t.Fatalf("新建应 201 并带 id：%d %s", rec.Code, rec.Body.String())
	}

	updated := `{"name":"vibe-working","title":"AI 办公","description":"改一句话。","content":"## 验收\n\n- [ ] 改写写回文档后刷新还在。\n"}`
	rec = do(t, h, http.MethodPut, "/solutions/"+created.ID, updated, "Bearer good-token")
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), "改写写回文档后刷新还在。") {
		t.Fatalf("整条替换应 200 并回显新正文：%d %s", rec.Code, rec.Body.String())
	}

	dp.mu.Lock()
	writes := append([]recordedWrite(nil), dp.writes...)
	dp.mu.Unlock()
	if len(writes) != 2 || writes[1].method != http.MethodPut || writes[1].path != "/solutions/"+created.ID {
		t.Fatalf("替换应按原 id PUT：%+v", writes)
	}
	if writes[1].authorization != dataPlaneAuth || writes[1].body.ID != created.ID {
		t.Fatalf("替换请求应带 Bearer 且 body.id 与路径一致：%+v", writes[1])
	}

	rec = do(t, h, http.MethodDelete, "/solutions/"+created.ID, "", "Bearer good-token")
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"deleted":"`+created.ID+`"`) {
		t.Fatalf("删除应 200 并回报 id：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/"+created.ID, "", "")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("删后取不到应 404：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodDelete, "/solutions/"+created.ID, "", "Bearer good-token")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("重复删除应 404：%d %s", rec.Code, rec.Body.String())
	}
}

func TestSolutionsWritesRequireLogin(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusUnauthorized, `{"error":{"code":"authorization_required","message":"authorization required"}}`)

	body := `{"name":"vibe-working","title":"AI 办公","content":"正文"}`
	id := "00000000-0000-4000-8000-000000000001"
	cases := []struct{ method, path string }{
		{http.MethodPost, "/solutions"},
		{http.MethodPut, "/solutions/" + id},
		{http.MethodDelete, "/solutions/" + id},
	}
	for _, tc := range cases {
		rec := do(t, h, tc.method, tc.path, body, "Bearer bad-token")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("%s 未登录应 401：%d %s", tc.method, rec.Code, rec.Body.String())
		}
	}

	dp.mu.Lock()
	defer dp.mu.Unlock()
	if len(dp.writes) != 0 {
		t.Fatalf("未登录的写不应到达数据面：%+v", dp.writes)
	}
}

func TestSolutionsValidationRejectsBeforeDataPlane(t *testing.T) {
	h, dp := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodPost, "/solutions",
		`{"name":"vibe-working","title":"","content":"正文"}`, "Bearer good-token")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("缺 title 应 400：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodPost, "/solutions",
		`{"name":"claims","title":"标题","content":"正文"}`, "Bearer good-token")
	if rec.Code != http.StatusBadRequest || !strings.Contains(rec.Body.String(), "认领目录") {
		t.Fatalf("保留旧规矩：name 不能与认领目录重名：%d %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodPut, "/solutions/00000000-0000-4000-8000-000000000001",
		`{"id":"857b440a-6949-40b3-955c-c9ded90be30c","name":"vibe-working","title":"标题","content":"正文"}`,
		"Bearer good-token")
	if rec.Code != http.StatusBadRequest || !strings.Contains(rec.Body.String(), "不一致") {
		t.Fatalf("path 与 body 的 id 不一致应 400：%d %s", rec.Code, rec.Body.String())
	}

	dp.mu.Lock()
	defer dp.mu.Unlock()
	if len(dp.writes) != 0 {
		t.Fatalf("本地校验失败不应调用数据面：%+v", dp.writes)
	}
}

func TestSolutionsMapsDataPlaneFailure(t *testing.T) {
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
