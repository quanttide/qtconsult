package api_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/quanttide/qtconsult-provider/internal/api"
	"github.com/quanttide/qtconsult-provider/internal/store"
)

// newClaimsServer 起一个 provider，身份云用假上游（/userinfo 回固定账号）。
func newClaimsServer(t *testing.T, authStatus int, authBody string) http.Handler {
	t.Helper()
	h, _ := newClaimsServerWithDataPlane(t, authStatus, authBody)
	return h
}

// newClaimsServerWithDataPlane 同 newClaimsServer，另外返回方案数据面桩用于断言转发与写入。
func newClaimsServerWithDataPlane(t *testing.T, authStatus int, authBody string) (http.Handler, *fakeDataPlane) {
	t.Helper()

	auth := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/userinfo" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(authStatus)
		_, _ = w.Write([]byte(authBody))
	}))
	t.Cleanup(auth.Close)

	st, err := store.New(store.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("store: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	dpSrv, dp := newFakeDataPlane(t)
	return api.New(st, api.Options{AuthBase: auth.URL, SolutionsBase: dpSrv.URL}).Router(), dp
}

func newTestStore(t *testing.T) store.Store {
	t.Helper()
	st, err := store.New(store.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("store: %v", err)
	}
	return st
}

const okUser = `{"sub":"sub-1","username":"顾问甲"}`

func do(t *testing.T, h http.Handler, method, path, body, authorization string) *httptest.ResponseRecorder {
	t.Helper()
	var rdr *strings.Reader
	if body == "" {
		rdr = strings.NewReader("")
	} else {
		rdr = strings.NewReader(body)
	}
	req := httptest.NewRequest(method, path, rdr)
	if authorization != "" {
		req.Header.Set("Authorization", authorization)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestClaimRequiresIdentity(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodPost, "/claims", `{"solution":"vibe-working"}`, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("want 401, got %d: %s", rec.Code, rec.Body.String())
	}
	if got := rec.Header().Get("WWW-Authenticate"); got != "Bearer" {
		t.Fatalf("WWW-Authenticate = %q, want %q", got, "Bearer")
	}
}

func TestClaimMapsRevokedToken(t *testing.T) {
	h := newClaimsServer(t, http.StatusUnauthorized, `{"error":"token_revoked"}`)

	rec := do(t, h, http.MethodPost, "/claims", `{"solution":"vibe-working"}`, "Bearer qtpat_1")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("want 401, got %d: %s", rec.Code, rec.Body.String())
	}
	var payload struct {
		Error struct {
			Code string `json:"code"`
		} `json:"error"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &payload); err != nil {
		t.Fatal(err)
	}
	if payload.Error.Code != "token_revoked" {
		t.Fatalf("code = %q, want token_revoked", payload.Error.Code)
	}
	if got := rec.Header().Get("WWW-Authenticate"); !strings.Contains(got, `error="invalid_token"`) {
		t.Fatalf("WWW-Authenticate = %q", got)
	}
}

func TestClaimIsIdempotentAndKeepsFirstProducts(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)
	body := `{"solution":"vibe-working","org":"量潮科技","storage":"飞书云文档","compute":"WorkBuddy","connector":"飞书连接器"}`

	rec := do(t, h, http.MethodPost, "/claims", body, "Bearer qtpat_1")
	if rec.Code != http.StatusCreated {
		t.Fatalf("want 201, got %d: %s", rec.Code, rec.Body.String())
	}
	var first struct {
		Claim struct {
			Solution  string         `json:"solution"`
			Owner     string         `json:"owner"`
			Username  string         `json:"username"`
			CreatedAt string         `json:"created_at"`
			Storage   string         `json:"storage"`
			Marks     map[string]any `json:"marks"`
		} `json:"claim"`
		Created bool `json:"created"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &first); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if !first.Created {
		t.Fatal("first claim should be created")
	}
	if first.Claim.Owner != "sub-1" || first.Claim.Username != "顾问甲" {
		t.Fatalf("owner should come from identity: %+v", first.Claim)
	}
	if first.Claim.CreatedAt == "" {
		t.Fatal("created_at should be stamped")
	}
	if first.Claim.Marks == nil {
		t.Fatal("marks should default to empty map")
	}

	// 换一套产品再认领一次：记录不覆盖，返回既有那条
	rec = do(t, h, http.MethodPost, "/claims",
		`{"solution":"vibe-working","org":"另一家","storage":"腾讯文档"}`, "Bearer qtpat_1")
	if rec.Code != http.StatusOK {
		t.Fatalf("want 200 on repeat, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "飞书云文档") {
		t.Fatalf("existing claim should be returned: %s", rec.Body.String())
	}
	if strings.Contains(rec.Body.String(), "腾讯文档") {
		t.Fatal("repeat claim must not overwrite products")
	}
}

func TestClaimRejectsMissingSolution(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodPost, "/claims", `{"org":"量潮科技"}`, "Bearer qtpat_1")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("want 400, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestListClaimsReturnsOwnRecords(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodGet, "/claims", "", "Bearer qtpat_1")
	if rec.Code != http.StatusOK {
		t.Fatalf("want 200, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), `"claims":[]`) {
		t.Fatalf("empty roster should be an empty array: %s", rec.Body.String())
	}
}

func TestMarkAcceptanceRecordsWhoAndWhen(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	do(t, h, http.MethodPost, "/claims",
		`{"solution":"ai-coding","org":"量潮科技","storage":"GitHub","compute":"AI 编程客户端","connector":"GitHub 连接器"}`,
		"Bearer qtpat_1")

	rec := do(t, h, http.MethodPut, "/claims/ai-coding/acceptance",
		`{"criterion":"read","passed":true}`, "Bearer qtpat_1")
	if rec.Code != http.StatusOK {
		t.Fatalf("want 200, got %d: %s", rec.Code, rec.Body.String())
	}

	var got struct {
		Claim struct {
			Marks map[string]struct {
				Passed bool   `json:"passed"`
				By     string `json:"by"`
				At     string `json:"at"`
			} `json:"marks"`
		} `json:"claim"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("decode: %v", err)
	}
	mark, ok := got.Claim.Marks["read"]
	if !ok || !mark.Passed {
		t.Fatalf("mark not recorded: %s", rec.Body.String())
	}
	if mark.By != "顾问甲" || mark.At == "" {
		t.Fatalf("mark should carry who and when: %+v", mark)
	}
}

func TestMarkWithoutClaimIs404(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	rec := do(t, h, http.MethodPut, "/claims/vibe-working/acceptance",
		`{"criterion":"read","passed":true}`, "Bearer qtpat_1")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("want 404, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestClaimsReportIdentityOutage(t *testing.T) {
	h := newClaimsServer(t, http.StatusInternalServerError, `{"error":"boom"}`)

	rec := do(t, h, http.MethodGet, "/claims", "", "Bearer qtpat_1")
	if rec.Code != http.StatusBadGateway {
		t.Fatalf("want 502 on identity outage, got %d: %s", rec.Code, rec.Body.String())
	}
}

func TestSolutionsContractRoundTrip(t *testing.T) {
	h, _ := newClaimsServerWithDataPlane(t, http.StatusOK, okUser)

	body := `{"name":"vibe-working","title":"AI 办公平台选择","description":"员工自己让 AI 读写文档。","content":"## 验收标准\n\n- [ ] 读得到自己的文档。\n"}`

	// 写契约要登录用户：没有共享写令牌了
	rec := do(t, h, http.MethodPost, "/solutions", body, "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("无凭据写契约应 401，实际 %d: %s", rec.Code, rec.Body.String())
	}
	rec = do(t, h, http.MethodPost, "/solutions", body, "Bearer good-token")
	if rec.Code != http.StatusCreated {
		t.Fatalf("登录用户应能写契约，实际 %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil || created.ID == "" {
		t.Fatalf("新建响应应带 id：%v %s", err, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/"+created.ID, "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("want 200, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "读得到自己的文档。") {
		t.Fatalf("契约内容未读回：%s", rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions", "", "")
	if rec.Code != http.StatusOK {
		t.Fatalf("want 200, got %d: %s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), `"vibe-working"`) {
		t.Fatalf("列表里应有该方案：%s", rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/00000000-0000-4000-8000-999999999999", "", "")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("want 404, got %d", rec.Code)
	}
}

func TestDeleteSolutionRequiresAuthAndRemovesContract(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	body := `{"name":"temp-solution","title":"临时方案","description":"删掉用。","content":"## 验收\n\n- [ ] 用完即删。"}`
	rec := do(t, h, http.MethodPost, "/solutions", body, "Bearer good-token")
	if rec.Code != http.StatusCreated {
		t.Fatalf("先建契约，实际 %d: %s", rec.Code, rec.Body.String())
	}
	var created struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil || created.ID == "" {
		t.Fatalf("新建响应应带 id：%v %s", err, rec.Body.String())
	}

	// 删也要登录：没有共享写令牌了
	rec = do(t, h, http.MethodDelete, "/solutions/"+created.ID, "", "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("无凭据删契约应 401，实际 %d: %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodDelete, "/solutions/"+created.ID, "", "Bearer good-token")
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), `"deleted":"`+created.ID+`"`) {
		t.Fatalf("登录用户应能删契约，实际 %d: %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions/"+created.ID, "", "")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("删后取应 404，实际 %d: %s", rec.Code, rec.Body.String())
	}

	rec = do(t, h, http.MethodGet, "/solutions", "", "")
	if strings.Contains(rec.Body.String(), "temp-solution") {
		t.Fatalf("删后列表不应再有该方案：%s", rec.Body.String())
	}

	// 幂等探测：再删一次 404
	rec = do(t, h, http.MethodDelete, "/solutions/"+created.ID, "", "Bearer good-token")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("重复删除应 404，实际 %d: %s", rec.Code, rec.Body.String())
	}
}

func TestMarkKeepsHistory(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	do(t, h, http.MethodPost, "/claims", `{"solution":"vibe-working","org":"量潮科技"}`, "Bearer qtpat_1")
	do(t, h, http.MethodPut, "/claims/vibe-working/acceptance", `{"criterion":"read","passed":true}`, "Bearer qtpat_1")
	rec := do(t, h, http.MethodPut, "/claims/vibe-working/acceptance", `{"criterion":"read","passed":false}`, "Bearer qtpat_1")

	var got struct {
		Claim struct {
			Marks   map[string]struct{ Passed bool } `json:"marks"`
			History []struct {
				Criterion string
				Passed    bool
			} `json:"history"`
		} `json:"claim"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if got.Claim.Marks["read"].Passed {
		t.Fatal("改判后当前结论应为不通过")
	}
	if len(got.Claim.History) != 2 {
		t.Fatalf("改判不覆盖历史，应有两条留痕：%s", rec.Body.String())
	}
	if !got.Claim.History[0].Passed || got.Claim.History[1].Passed {
		t.Fatalf("留痕顺序应保持先通过后不通过：%+v", got.Claim.History)
	}
}
