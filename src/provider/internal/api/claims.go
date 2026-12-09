package api

// 方案认领与验收判定：身份以 qtcloud-auth 为准，记录落仓内存储。
//
// 三个端点：
//   - POST /claims                         {"solution":"...","org":"...","storage":"...","compute":"...","connector":"..."}
//   - GET  /claims                         当前登录人的认领列表
//   - PUT  /claims/{solution}/acceptance   {"criterion":"read","passed":true}
//
// 认领幂等：同一人同一方案只留一条记录，重复认领返回既有记录。
// 验收判定只追加在记录上——「谁在什么时候判的」是事实，不能被后来的页面状态覆盖掉。

import (
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/store"
)

// ClaimsHandler 认领与验收判定的处理函数集合。
type ClaimsHandler struct {
	Auth  *identity.Client
	Store store.Store
	// Now 可替换（测试注入固定时间）。
	Now func() time.Time
}

// NewClaimsHandler 构造处理器。
func NewClaimsHandler(auth *identity.Client, st store.Store) *ClaimsHandler {
	return &ClaimsHandler{Auth: auth, Store: st, Now: time.Now}
}

type claimRequest struct {
	Solution  string `json:"solution"`
	Org       string `json:"org"`
	Storage   string `json:"storage"`
	Compute   string `json:"compute"`
	Connector string `json:"connector"`
}

type claimResponse struct {
	Claim model.Claim `json:"claim"`
	// Created=false 表示之前就认领过，本次只是把既有记录再返回一次。
	Created bool `json:"created"`
}

type claimListResponse struct {
	Claims []*model.Claim `json:"claims"`
}

type markRequest struct {
	Criterion string `json:"criterion"`
	Passed    bool   `json:"passed"`
}

// reviewRequest 是复核改判的请求体：复核人由 Studio 带上（by）。
type reviewRequest struct {
	Criterion string `json:"criterion"`
	Passed    bool   `json:"passed"`
	By        string `json:"by"`
}

// Claim POST /claims：登录后认领一个方案。
func (h *ClaimsHandler) Claim(w http.ResponseWriter, r *http.Request) {
	user, ok := h.authenticate(w, r)
	if !ok {
		return
	}

	var req claimRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}

	claim := model.Claim{
		Solution:  req.Solution,
		Org:       req.Org,
		Storage:   req.Storage,
		Compute:   req.Compute,
		Connector: req.Connector,
	}
	if err := claim.Validate(); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}

	if existing, err := h.Store.LoadClaim(user.Sub, req.Solution); err == nil {
		WriteJSON(w, claimResponse{Claim: *existing}, http.StatusOK)
		return
	} else if !store.IsNotFound(err) {
		WriteError(w, CodeInternal, "claim not readable", http.StatusInternalServerError)
		return
	}

	claim.Stamp(user.Sub, user.Username, h.Now())
	if err := h.Store.SaveClaim(&claim); err != nil {
		WriteError(w, CodeInternal, "claim not saved", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, claimResponse{Claim: claim, Created: true}, http.StatusCreated)
}

// List GET /claims：当前登录人的认领列表。
func (h *ClaimsHandler) List(w http.ResponseWriter, r *http.Request) {
	user, ok := h.authenticate(w, r)
	if !ok {
		return
	}

	claims, err := h.Store.ListClaims(user.Sub)
	if err != nil {
		WriteError(w, CodeInternal, "claims not readable", http.StatusInternalServerError)
		return
	}
	if claims == nil {
		claims = []*model.Claim{}
	}
	WriteJSON(w, claimListResponse{Claims: claims}, http.StatusOK)
}

// ListAll GET /claims/all：全部认领记录（管理面，过写令牌守卫）。
func (h *ClaimsHandler) ListAll(w http.ResponseWriter, r *http.Request) {
	claims, err := h.Store.ListAllClaims()
	if err != nil {
		WriteError(w, CodeInternal, "claims not readable", http.StatusInternalServerError)
		return
	}
	if claims == nil {
		claims = []*model.Claim{}
	}
	WriteJSON(w, claimListResponse{Claims: claims}, http.StatusOK)
}

// Mark PUT /claims/{solution}/acceptance：给一条验收标准落结论。
func (h *ClaimsHandler) Mark(w http.ResponseWriter, r *http.Request) {
	user, ok := h.authenticate(w, r)
	if !ok {
		return
	}

	solution := r.PathValue("solution")
	claim, err := h.Store.LoadClaim(user.Sub, solution)
	if err != nil {
		if store.IsNotFound(err) {
			WriteError(w, CodeNotFound, "claim not found", http.StatusNotFound)
			return
		}
		WriteError(w, CodeInternal, "claim not readable", http.StatusInternalServerError)
		return
	}

	var req markRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	if err := claim.MarkCriterion(req.Criterion, req.Passed, user.Username, h.Now()); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	if err := h.Store.SaveClaim(claim); err != nil {
		WriteError(w, CodeInternal, "claim not saved", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, claimResponse{Claim: *claim}, http.StatusOK)
}

// Review PUT /admin/claims/{owner}/{solution}/acceptance：顾问复核改判（管理面，令牌守卫）。
//
// 复核人由请求体带上（by）：Studio 以写令牌接入，还没有顾问角色模型；
// 待角色模型落地后改为身份云 Bearer 取人，这里的字段随之收掉。
func (h *ClaimsHandler) Review(w http.ResponseWriter, r *http.Request) {
	owner := r.PathValue("owner")
	solution := r.PathValue("solution")

	claim, err := h.Store.LoadClaim(owner, solution)
	if err != nil {
		if store.IsNotFound(err) {
			WriteError(w, CodeNotFound, "claim not found", http.StatusNotFound)
			return
		}
		WriteError(w, CodeInternal, "claim not readable", http.StatusInternalServerError)
		return
	}

	var req reviewRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	by := req.By
	if by == "" {
		by = "顾问复核"
	}
	if err := claim.MarkCriterion(req.Criterion, req.Passed, by, h.Now()); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	if err := h.Store.SaveClaim(claim); err != nil {
		WriteError(w, CodeInternal, "claim not saved", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, claimResponse{Claim: *claim}, http.StatusOK)
}

// authenticate 回查身份云取账号；上游故障按上游故障报，不自行放行。
func (h *ClaimsHandler) authenticate(w http.ResponseWriter, r *http.Request) (identity.User, bool) {
	user, err := h.Auth.UserInfo(r.Context(), r.Header.Get("Authorization"))
	if err != nil {
		switch {
		case errors.Is(err, identity.ErrUnauthorized),
			errors.Is(err, identity.ErrTokenRevoked),
			errors.Is(err, identity.ErrTokenExpired):
			WriteError(w, "unauthorized", "登录已失效，请重新登录", http.StatusUnauthorized)
		default:
			WriteError(w, "identity_unavailable", "身份服务不可用，稍后再试", http.StatusBadGateway)
		}
		return identity.User{}, false
	}
	return user, true
}
