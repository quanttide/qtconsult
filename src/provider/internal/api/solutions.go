package api

// 方案契约：标题、一句话描述与 markdown 正文的读写。契约住 provider 的桶里，
// Lite 与 Site 每次读——改正文 = 传 OSS，不发版。
//
// 三个端点：
//   - GET  /solutions            契约列表（Lite 首页）
//   - GET  /solutions/{slug}     单个契约（Lite 详情）
//   - PUT  /solutions/{slug}     写入契约（管理面，过写令牌守卫）

import (
	"encoding/json"
	"errors"
	"net/http"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/store"
)

type solutionListResponse struct {
	Solutions []*model.Solution `json:"solutions"`
}

type solutionResponse struct {
	Solution *model.Solution `json:"solution"`
}

// ListSolutions GET /solutions。
func (s *Server) listSolutions(w http.ResponseWriter, _ *http.Request) {
	solutions, err := s.store.ListSolutions()
	if err != nil {
		WriteError(w, CodeInternal, "solutions not readable", http.StatusInternalServerError)
		return
	}
	if solutions == nil {
		solutions = []*model.Solution{}
	}
	WriteJSON(w, solutionListResponse{Solutions: solutions}, http.StatusOK)
}

// GetSolution GET /solutions/{slug}。
func (s *Server) getSolution(w http.ResponseWriter, r *http.Request) {
	slug := r.PathValue("slug")
	solution, err := s.store.LoadSolution(slug)
	if err != nil {
		if errors.Is(err, store.ErrNotFound) {
			WriteError(w, CodeNotFound, "solution not found", http.StatusNotFound)
			return
		}
		WriteError(w, CodeInternal, "solution not readable", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, solutionResponse{Solution: solution}, http.StatusOK)
}

// PutSolution PUT /solutions/{slug}：整体覆盖一个契约。
func (s *Server) putSolution(w http.ResponseWriter, r *http.Request) {
	slug := r.PathValue("slug")

	var solution model.Solution
	if err := json.NewDecoder(r.Body).Decode(&solution); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	if solution.Slug == "" {
		solution.Slug = slug
	}
	if solution.Slug != slug {
		WriteError(w, CodeValidation, "slug 与路径不一致", http.StatusBadRequest)
		return
	}
	if err := solution.Validate(); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	if err := s.store.SaveSolution(&solution); err != nil {
		WriteError(w, CodeInternal, "solution not saved", http.StatusInternalServerError)
		return
	}
	WriteJSON(w, solutionResponse{Solution: &solution}, http.StatusOK)
}
