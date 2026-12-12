package api_test

import (
	"encoding/json"
	"net/http"
	"testing"
)

// feedbackBody 组装一条反馈请求体。
func feedbackBody(solution, effect string) string {
	b, _ := json.Marshal(map[string]any{
		"solution":   solution,
		"enterprise": "量潮科技",
		"effect":     effect,
		"artifacts":  []string{"https://example.com/report", "  "},
		"issues":     "部署手册缺一节",
	})
	return string(b)
}

// feedbackPayload 是反馈响应的最小解析结构。
type feedbackPayload struct {
	Feedback struct {
		ID              string   `json:"id"`
		Solution        string   `json:"solution"`
		Enterprise      string   `json:"enterprise"`
		Effect          string   `json:"effect"`
		Artifacts       []string `json:"artifacts"`
		Issues          string   `json:"issues"`
		SubmittedBy     string   `json:"submitted_by"`
		SubmittedByName string   `json:"submitted_by_name"`
		SubmittedAt     string   `json:"submitted_at"`
	} `json:"feedback"`
}

func TestFeedbackRequiresIdentity(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	for _, tc := range []struct{ method, path, body string }{
		{http.MethodPost, "/feedbacks", feedbackBody("vibe-working", "上线了")},
		{http.MethodGet, "/feedbacks", ""},
		{http.MethodGet, "/feedbacks/any-id", ""},
	} {
		rec := do(t, h, tc.method, tc.path, tc.body, "")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("%s %s: want 401, got %d", tc.method, tc.path, rec.Code)
		}
	}
}

func TestFeedbackSubmitStampsSubmitterFromIdentity(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	// 请求体里塞 submitted_by 也不该生效：提交人只从身份云取。
	body := `{"solution":"vibe-working","enterprise":"量潮科技","effect":"一个月后人均省两小时","artifacts":["https://example.com/report",""],"issues":"","submitted_by":"伪造"}`
	rec := do(t, h, http.MethodPost, "/feedbacks", body, "Bearer qtpat_1")
	if rec.Code != http.StatusCreated {
		t.Fatalf("want 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var got feedbackPayload
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("解响应: %v", err)
	}
	f := got.Feedback
	if f.ID == "" || f.SubmittedAt == "" {
		t.Fatalf("id 与提交时间应由服务端盖章，实得 id=%q at=%q", f.ID, f.SubmittedAt)
	}
	if f.SubmittedBy != "sub-1" || f.SubmittedByName != "顾问甲" {
		t.Fatalf("提交人应取身份云，实得 %q / %q", f.SubmittedBy, f.SubmittedByName)
	}
	if len(f.Artifacts) != 1 || f.Artifacts[0] != "https://example.com/report" {
		t.Fatalf("空链接应被丢掉，实得 %v", f.Artifacts)
	}
}

func TestFeedbackRequiresSolutionAndEffect(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	for name, body := range map[string]string{
		"缺方案": `{"enterprise":"量潮科技","effect":"有变化"}`,
		"缺效果": `{"solution":"vibe-working","enterprise":"量潮科技"}`,
	} {
		rec := do(t, h, http.MethodPost, "/feedbacks", body, "Bearer qtpat_1")
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("%s: want 400, got %d: %s", name, rec.Code, rec.Body.String())
		}
	}
}

func TestFeedbackListFiltersBySolutionAndGetByID(t *testing.T) {
	h := newClaimsServer(t, http.StatusOK, okUser)

	submit := func(solution, effect string) feedbackPayload {
		t.Helper()
		rec := do(t, h, http.MethodPost, "/feedbacks", feedbackBody(solution, effect), "Bearer qtpat_1")
		if rec.Code != http.StatusCreated {
			t.Fatalf("提交 %s: want 201, got %d: %s", solution, rec.Code, rec.Body.String())
		}
		var got feedbackPayload
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("解响应: %v", err)
		}
		return got
	}
	first := submit("vibe-working", "人均省两小时")
	submit("data-recipe", "报表自动化了")

	// 全量 2 条。
	rec := do(t, h, http.MethodGet, "/feedbacks", "", "Bearer qtpat_1")
	if rec.Code != http.StatusOK {
		t.Fatalf("列表: want 200, got %d", rec.Code)
	}
	var list struct {
		Feedbacks []struct {
			ID       string `json:"id"`
			Solution string `json:"solution"`
		} `json:"feedbacks"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &list); err != nil {
		t.Fatalf("解列表: %v", err)
	}
	if len(list.Feedbacks) != 2 {
		t.Fatalf("want 2 条，got %d", len(list.Feedbacks))
	}

	// 按方案过滤只剩 1 条。
	rec = do(t, h, http.MethodGet, "/feedbacks?solution=vibe-working", "", "Bearer qtpat_1")
	if err := json.Unmarshal(rec.Body.Bytes(), &list); err != nil {
		t.Fatalf("解过滤列表: %v", err)
	}
	if len(list.Feedbacks) != 1 || list.Feedbacks[0].Solution != "vibe-working" {
		t.Fatalf("过滤应只剩 vibe-working，实得 %+v", list.Feedbacks)
	}

	// 按 id 取详情。
	rec = do(t, h, http.MethodGet, "/feedbacks/"+first.Feedback.ID, "", "Bearer qtpat_1")
	if rec.Code != http.StatusOK {
		t.Fatalf("详情: want 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var got feedbackPayload
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("解详情: %v", err)
	}
	if got.Feedback.Effect != "人均省两小时" {
		t.Fatalf("详情效果不对: %q", got.Feedback.Effect)
	}

	// 不存在的 id 给 404。
	rec = do(t, h, http.MethodGet, "/feedbacks/nope", "", "Bearer qtpat_1")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("未知 id: want 404, got %d: %s", rec.Code, rec.Body.String())
	}
}
