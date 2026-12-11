package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/quanttide/qtconsult-provider/internal/store"
	"github.com/quanttide/qtconsult-provider/internal/version"
)

const projectJSON = `{
  "id": "id-%s",
  "name": "%s",
  "title": "项目 %s",
  "tasks": [
    {"id": "c1", "title": "事实一", "description": "说明", "type": "research",
     "category": "团队效能", "status": "confirmed", "tags": {"source": "访谈"}},
    {"id": "c2", "title": "洞察一", "type": "decide", "category": "策略", "isSelected": true}
  ]
}`

// fixtures 造一份样例目录：workspace0/project0 与 workspace1/project1。
func fixtures(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	for _, item := range [][2]string{{"workspace0", "project0"}, {"workspace1", "project1"}} {
		ws, pid := item[0], item[1]
		path := filepath.Join(dir, ws)
		if err := os.MkdirAll(path, 0o755); err != nil {
			t.Fatalf("mkdir: %v", err)
		}
		body := strings.ReplaceAll(projectJSON, "%s", pid)
		if err := os.WriteFile(filepath.Join(path, pid+".json"), []byte(body), 0o644); err != nil {
			t.Fatalf("write fixture: %v", err)
		}
	}
	return dir
}

// newServer 起一个打完样例的测试服务。
func newServer(t *testing.T, opts Options) (*Server, store.Store, http.Handler) {
	t.Helper()
	if opts.AuthBase == "" {
		// 写操作要登录：测试统一挂一个假身份云，/userinfo 回固定账号
		auth := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			if r.Header.Get("Authorization") != "Bearer "+testToken {
				w.WriteHeader(http.StatusUnauthorized)
				_, _ = w.Write([]byte(`{"error":"invalid_token"}`))
				return
			}
			_, _ = w.Write([]byte(`{"sub":"sub-1","username":"顾问甲"}`))
		}))
		t.Cleanup(auth.Close)
		opts.AuthBase = auth.URL
	}
	st, err := store.New(store.Config{Path: t.TempDir()})
	if err != nil {
		t.Fatalf("new store: %v", err)
	}
	if opts.FixturesDir == "" {
		opts.FixturesDir = fixtures(t)
	}
	srv := New(st, opts)
	if err := srv.Seed(); err != nil {
		t.Fatalf("seed: %v", err)
	}
	return srv, st, srv.Router()
}

// do 发一个请求并返回响应。
func do(t *testing.T, h http.Handler, method, path, token, body string) *httptest.ResponseRecorder {
	t.Helper()
	var reader *strings.Reader
	if body == "" {
		reader = strings.NewReader("")
	} else {
		reader = strings.NewReader(body)
	}
	req := httptest.NewRequest(method, path, reader)
	// 空 token 表示「不带凭据」；常量 testToken 表示带有效登录凭据
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func decode[T any](t *testing.T, rec *httptest.ResponseRecorder) T {
	t.Helper()
	var out T
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		t.Fatalf("解析响应失败：%v（body=%s）", err, rec.Body.String())
	}
	return out
}

func TestListAndGetWorkspace(t *testing.T) {
	_, _, h := newServer(t, Options{})

	rec := do(t, h, http.MethodGet, "/workspaces", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("列工作区状态码 %d", rec.Code)
	}
	list := decode[[]struct {
		ID         string   `json:"id"`
		Name       string   `json:"name"`
		ProjectIDs []string `json:"project_ids"`
	}](t, rec)
	if len(list) != 2 || list[0].ID != "workspace0" || list[1].ID != "workspace1" {
		t.Fatalf("工作区列表不对：%+v", list)
	}
	if len(list[0].ProjectIDs) != 1 || list[0].ProjectIDs[0] != "project0" {
		t.Fatalf("工作区项目列表不对：%+v", list[0])
	}

	if rec := do(t, h, http.MethodGet, "/workspaces/workspace1", "", ""); rec.Code != http.StatusOK {
		t.Fatalf("取单个工作区状态码 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodGet, "/workspaces/nope", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("不存在的工作区应 404，实际 %d", rec.Code)
	}
}

func TestVersion(t *testing.T) {
	_, _, h := newServer(t, Options{})

	rec := do(t, h, http.MethodGet, "/version", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("/version 状态码 %d", rec.Code)
	}
	got := decode[struct {
		Version string `json:"version"`
	}](t, rec)
	if got.Version != version.Version {
		t.Fatalf("/version 返回 %q，期望 %q", got.Version, version.Version)
	}
}

func TestGetProjectKeepsTasksAndCustomFields(t *testing.T) {
	_, _, h := newServer(t, Options{})

	rec := do(t, h, http.MethodGet, "/workspaces/workspace1/projects/project1", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("取项目状态码 %d", rec.Code)
	}

	body := decode[map[string]any](t, rec)
	if body["name"] != "project1" || body["workspace_id"] != "workspace1" {
		t.Fatalf("项目字段不对：%v", body)
	}
	tasks, ok := body["tasks"].([]any)
	if !ok || len(tasks) != 2 {
		t.Fatalf("任务列表不对：%v", body["tasks"])
	}
	if _, ok := body["lists"]; ok {
		t.Fatalf("扁平任务模型不应再有 lists")
	}

	cardRec := do(t, h, http.MethodGet, "/workspaces/workspace1/projects/project1/cards/c2", "", "")
	card := decode[map[string]any](t, cardRec)
	if card["isSelected"] != true {
		t.Fatalf("自定义字段丢失：%v", card)
	}

	if rec := do(t, h, http.MethodGet, "/workspaces/workspace0/projects/project1", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("跨工作区取项目应 404，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodGet, "/workspaces/workspace1/projects/project1/cards/zzz", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("不存在的卡片应 404，实际 %d", rec.Code)
	}
}

// testToken 是假身份云认可的凭据（见 newServer 的假上游）。
const testToken = "good-token"

func TestCardCRUD(t *testing.T) {
	_, st, h := newServer(t, Options{})
	base := "/workspaces/workspace1/projects/project1"

	rec := do(t, h, http.MethodPost, base+"/cards", testToken,
		`{"id":"new-1","title":"新事实","description":"新建","type":"clarify"}`)
	if rec.Code != http.StatusCreated {
		t.Fatalf("建卡状态码 %d（body=%s）", rec.Code, rec.Body.String())
	}
	created := decode[map[string]any](t, rec)
	if created["id"] != "new-1" || created["type"] != "clarify" {
		t.Fatalf("建卡返回不对：%v", created)
	}

	// 落盘：重新从存储读，卡片应当在
	project, err := st.Load("workspace1", "project1")
	if err != nil {
		t.Fatalf("load: %v", err)
	}
	if _, ok := project.TaskByID("new-1"); !ok {
		t.Fatalf("新建卡片未落存储")
	}

	rec = do(t, h, http.MethodPut, base+"/cards/c1", testToken, `{"title":"改标题","status":"done"}`)
	if rec.Code != http.StatusOK {
		t.Fatalf("改卡状态码 %d（body=%s）", rec.Code, rec.Body.String())
	}
	updated := decode[map[string]any](t, rec)
	if updated["title"] != "改标题" || updated["status"] != "done" {
		t.Fatalf("改卡返回不对：%v", updated)
	}
	if updated["category"] != "团队效能" {
		t.Fatalf("局部更新丢了未提交的字段：%v", updated)
	}
	if updated["id"] != "c1" {
		t.Fatalf("id 不应被请求体改掉：%v", updated)
	}

	rec = do(t, h, http.MethodDelete, base+"/cards/new-1", testToken, "")
	if rec.Code != http.StatusOK {
		t.Fatalf("删卡状态码 %d", rec.Code)
	}
	if deleted := decode[map[string]any](t, rec); deleted["deleted"] != "new-1" {
		t.Fatalf("删卡返回不对：%v", deleted)
	}
	if rec := do(t, h, http.MethodGet, base+"/cards/new-1", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("删除后读应 404，实际 %d", rec.Code)
	}
}

func TestValidationAndMissing(t *testing.T) {
	_, _, h := newServer(t, Options{})
	base := "/workspaces/workspace1/projects/project1"

	if rec := do(t, h, http.MethodPost, base+"/cards", testToken, `{"title":"没有 id"}`); rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("缺 id 应 422，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPost, base+"/cards", testToken, `{"id":"x"}`); rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("缺 title 应 422，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPost, base+"/cards", testToken, `{"id":"c1","title":"重复"}`); rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("重复 id 应 422，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPost, base+"/cards", testToken, `not-json`); rec.Code != http.StatusBadRequest {
		t.Fatalf("坏 JSON 应 400，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPut, base+"/cards/zzz", testToken, `{"title":"x"}`); rec.Code != http.StatusNotFound {
		t.Fatalf("改不存在的卡片应 404，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodDelete, base+"/cards/zzz", testToken, ""); rec.Code != http.StatusNotFound {
		t.Fatalf("删不存在的卡片应 404，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPost, "/workspaces/workspace1/projects/nope/cards", testToken, `{"id":"x","title":"y"}`); rec.Code != http.StatusNotFound {
		t.Fatalf("往不存在的项目建卡应 404，实际 %d", rec.Code)
	}
}

// 写操作对登录用户开放：没有共享写令牌，只认身份云凭据。
func TestWritesRequireIdentity(t *testing.T) {
	_, _, h := newServer(t, Options{})
	base := "/workspaces/workspace1/projects/project1"
	body := `{"id":"auth-1","title":"鉴权"}`

	if rec := do(t, h, http.MethodPost, base+"/cards", "", body); rec.Code != http.StatusUnauthorized {
		t.Fatalf("无凭据写应 401，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodPost, base+"/cards", "wrong", body); rec.Code != http.StatusUnauthorized {
		t.Fatalf("错凭据写应 401，实际 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodGet, base, "", ""); rec.Code != http.StatusOK {
		t.Fatalf("读接口不需要凭据，实际 %d", rec.Code)
	}
}

func TestWorkspaceIsolationAndRestart(t *testing.T) {
	dir := fixtures(t)
	_, st, h := newServer(t, Options{FixturesDir: dir})

	rec := do(t, h, http.MethodPost, "/workspaces/workspace0/projects/project0/cards", testToken,
		`{"id":"w0-only","title":"只在 workspace0"}`)
	if rec.Code != http.StatusCreated {
		t.Fatalf("建卡状态码 %d", rec.Code)
	}
	if rec := do(t, h, http.MethodGet, "/workspaces/workspace1/projects/project1/cards/w0-only", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("跨工作区串数据：%d", rec.Code)
	}

	// 换一个进程内实例，用同一个存储重启，数据还在
	restarted := New(st, Options{FixturesDir: dir})
	if err := restarted.Seed(); err != nil {
		t.Fatalf("重启预热失败：%v", err)
	}
	rec = do(t, restarted.Router(), http.MethodGet, "/workspaces/workspace0/projects/project0/cards/w0-only", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("重启后数据丢失：%d", rec.Code)
	}
}

func TestWorkspaceFilter(t *testing.T) {
	_, _, h := newServer(t, Options{WorkspaceID: "workspace1"})

	list := decode[[]struct {
		ID string `json:"id"`
	}](t, do(t, h, http.MethodGet, "/workspaces", "", ""))
	if len(list) != 1 || list[0].ID != "workspace1" {
		t.Fatalf("锁定工作区后应只暴露 workspace1：%+v", list)
	}
	if rec := do(t, h, http.MethodGet, "/workspaces/workspace0/projects/project0", "", ""); rec.Code != http.StatusNotFound {
		t.Fatalf("被锁定的工作区应 404，实际 %d", rec.Code)
	}
}

func TestSeedPersistsFixtures(t *testing.T) {
	_, st, _ := newServer(t, Options{})

	projects, err := st.ListProjects("workspace0")
	if err != nil {
		t.Fatalf("list projects: %v", err)
	}
	if len(projects) != 1 || projects[0] != "project0" {
		t.Fatalf("样例未落存储：%v", projects)
	}
}

func TestMigrateLegacy(t *testing.T) {
	dir := t.TempDir()
	legacy := filepath.Join(dir, "project1.json")
	body := strings.ReplaceAll(projectJSON, "%s", "project1")
	if err := os.WriteFile(legacy, []byte(body), 0o644); err != nil {
		t.Fatalf("write legacy: %v", err)
	}

	migrated, err := MigrateLegacy(dir, "project1.json", "workspace1", "project1")
	if err != nil || !migrated {
		t.Fatalf("迁移失败：%v %v", migrated, err)
	}
	if _, err := os.Stat(filepath.Join(dir, "workspace1", "project1.json")); err != nil {
		t.Fatalf("迁移后目标文件不存在：%v", err)
	}
	if _, err := os.Stat(legacy + ".bak"); err != nil {
		t.Fatalf("旧文件未备份：%v", err)
	}

	// 再跑一次不重复迁移
	if again, err := MigrateLegacy(dir, "project1.json", "workspace1", "project1"); again || err != nil {
		t.Fatalf("重复迁移应无操作：%v %v", again, err)
	}
}
