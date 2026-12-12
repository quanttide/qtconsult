package api

// 实施反馈：方案落地后企业方回填实际效果、成果文档与问题。
//
// 三个端点：
//   - POST /feedbacks                  {"solution":"...","enterprise":"...","effect":"...","artifacts":["..."],"issues":"..."}
//   - GET  /feedbacks?solution=<name>  反馈列表（不传 solution 为全部）
//   - GET  /feedbacks/{id}             单条反馈
//
// 鉴权与认领同一套：凭身份云 Bearer 回查 /userinfo，提交人与提交时间由服务端盖，
// 请求体只能填内容。读也要求登录——反馈里是企业的问题原文，不对匿名开放。

import (
	"encoding/json"
	"net/http"
	"strings"
	"time"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/store"
)

// FeedbacksHandler 实施反馈的处理函数集合。
type FeedbacksHandler struct {
	Auth  *identity.Client
	Store store.Store
	// Now 可替换（测试注入固定时间）。
	Now func() time.Time
}

// NewFeedbacksHandler 构造处理器。
func NewFeedbacksHandler(auth *identity.Client, st store.Store) *FeedbacksHandler {
	return &FeedbacksHandler{Auth: auth, Store: st, Now: time.Now}
}

type feedbackRequest struct {
	Solution   string   `json:"solution"`
	Enterprise string   `json:"enterprise"`
	Effect     string   `json:"effect"`
	Artifacts  []string `json:"artifacts"`
	Issues     string   `json:"issues"`
}

type feedbackResponse struct {
	Feedback *model.Feedback `json:"feedback"`
}

type feedbackListResponse struct {
	Feedbacks []*model.Feedback `json:"feedbacks"`
}

// Submit POST /feedbacks：提交一条实施反馈。
func (h *FeedbacksHandler) Submit(w http.ResponseWriter, r *http.Request) {
	user, ok := authenticateIdentity(h.Auth, w, r)
	if !ok {
		return
	}

	var req feedbackRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}

	feedback := model.Feedback{
		Solution:   req.Solution,
		Enterprise: req.Enterprise,
		Effect:     req.Effect,
		Artifacts:  keepLinks(req.Artifacts),
		Issues:     req.Issues,
	}
	if err := feedback.Validate(); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}

	now := h.Now()
	feedback.ID = model.NewFeedbackID(now)
	feedback.Stamp(user.Sub, user.Username, now)
	if err := h.Store.SaveFeedback(&feedback); err != nil {
		WriteError(w, CodeInternal, "feedback not saved", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, feedbackResponse{Feedback: &feedback}, http.StatusCreated)
}

// List GET /feedbacks：反馈列表，`?solution=` 只取该方案的反馈。
func (h *FeedbacksHandler) List(w http.ResponseWriter, r *http.Request) {
	if _, ok := authenticateIdentity(h.Auth, w, r); !ok {
		return
	}

	solution := r.URL.Query().Get("solution")
	feedbacks, err := h.Store.ListFeedbacks(solution)
	if err != nil {
		WriteError(w, CodeInternal, "feedbacks not readable", http.StatusInternalServerError)
		return
	}
	if feedbacks == nil {
		feedbacks = []*model.Feedback{}
	}
	WriteJSON(w, feedbackListResponse{Feedbacks: feedbacks}, http.StatusOK)
}

// Get GET /feedbacks/{id}：单条反馈。
func (h *FeedbacksHandler) Get(w http.ResponseWriter, r *http.Request) {
	if _, ok := authenticateIdentity(h.Auth, w, r); !ok {
		return
	}

	id := r.PathValue("id")
	feedback, err := h.Store.LoadFeedback(id)
	if err != nil {
		if store.IsNotFound(err) {
			WriteError(w, CodeNotFound, "feedback not found", http.StatusNotFound)
			return
		}
		WriteError(w, CodeInternal, "feedback not readable", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, feedbackResponse{Feedback: feedback}, http.StatusOK)
}

// keepLinks 去掉空链接，避免成果区出现空行。
func keepLinks(links []string) []string {
	kept := make([]string, 0, len(links))
	for _, link := range links {
		if link = strings.TrimSpace(link); link != "" {
			kept = append(kept, link)
		}
	}
	return kept
}
