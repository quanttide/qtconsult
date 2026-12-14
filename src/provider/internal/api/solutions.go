package api

// 方案契约：旧接口保留兼容壳，语义复用标准库的 Application 操作，数据落在
// qtcloud-consult 数据面。本服务不再存方案对象，也不再持有方案桶的写权限。
//
// 四个端点（契约形状不变：name 寻址、四字段、信封响应）：
//   - GET    /solutions            契约列表（读公开）
//   - GET    /solutions/{name}     单个契约（读公开）
//   - PUT    /solutions/{name}     有则替换、无则新建（过登录守卫，Bearer 透传给数据面）
//   - DELETE /solutions/{name}     删除契约（过登录守卫，Bearer 透传给数据面）

import (
	"encoding/json"
	"net/http"
	"sort"

	consult "github.com/quanttide/quanttide-consult-toolkit/packages/go/pkg"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/solutionrepo"
)

// solutionView 是旧 /solutions 契约的四字段形状；id/parent 是数据面的内部标识，不出现在旧接口里。
type solutionView struct {
	Name        string `json:"name"`
	Title       string `json:"title"`
	Description string `json:"description"`
	Content     string `json:"content"`
}

func viewOf(solution consult.Solution) solutionView {
	return solutionView{
		Name:        solution.Name,
		Title:       solution.Title,
		Description: solution.Description,
		Content:     solution.Content,
	}
}

type solutionListResponse struct {
	Solutions []solutionView `json:"solutions"`
}

type solutionResponse struct {
	Solution solutionView `json:"solution"`
}

func (s *Server) solutionRepository(r *http.Request) *solutionrepo.HTTPSolutionRepository {
	return solutionrepo.NewHTTP(s.opts.SolutionsBase, r.Header.Get("Authorization"), nil)
}

// writeSolutionsError 把 ApplicationError 映射回旧接口的 HTTP 错误体。
func writeSolutionsError(w http.ResponseWriter, err consult.ApplicationError) {
	if err == nil {
		return
	}
	switch e := err.(type) {
	case *consult.NotFoundError:
		WriteError(w, CodeNotFound, "solution not found", http.StatusNotFound)
	case *consult.AmbiguousError:
		WriteError(w, CodeConflict, e.Error(), http.StatusConflict)
	case *consult.ValidationFailure:
		message := e.Error()
		if e.Err != nil {
			message = e.Err.Error()
		}
		WriteError(w, CodeValidation, message, http.StatusBadRequest)
	case *consult.RepositoryFailure:
		writeRepositoryFailure(w, e.Err)
	default:
		WriteError(w, CodeInternal, err.Error(), http.StatusInternalServerError)
	}
}

func writeRepositoryFailure(w http.ResponseWriter, err consult.RepositoryError) {
	switch e := err.(type) {
	case *consult.RepositoryNotFoundError:
		WriteError(w, CodeNotFound, "solution not found", http.StatusNotFound)
	case *consult.RepositoryRejectedError:
		status := e.Status
		message := e.Message
		if status == 0 {
			WriteError(w, CodeUnauthorized, message, http.StatusUnauthorized)
			return
		}
		switch {
		case status == http.StatusBadRequest:
			WriteError(w, CodeValidation, message, http.StatusBadRequest)
		case status == http.StatusUnauthorized || status == http.StatusForbidden:
			WriteError(w, CodeUnauthorized, message, http.StatusUnauthorized)
		case status == http.StatusNotFound:
			WriteError(w, CodeNotFound, "solution not found", http.StatusNotFound)
		case status == http.StatusConflict:
			WriteError(w, CodeConflict, message, http.StatusConflict)
		case status >= 500:
			WriteError(w, CodeUpstreamUnavailable, message, http.StatusBadGateway)
		default:
			WriteError(w, CodeBadRequest, message, status)
		}
	case *consult.RepositoryUnavailableError:
		WriteError(w, CodeUpstreamUnavailable, e.Message, http.StatusBadGateway)
	default:
		WriteError(w, CodeInternal, "solutions not readable", http.StatusInternalServerError)
	}
}

// ListSolutions GET /solutions：读出数据面全部方案，按旧四字段信封返回。
func (s *Server) listSolutions(w http.ResponseWriter, r *http.Request) {
	solutions, repoErr := s.solutionRepository(r).List(r.Context(), "")
	if repoErr != nil {
		writeSolutionsError(w, consult.ConvertRepositoryError(repoErr))
		return
	}
	views := make([]solutionView, 0, len(solutions))
	for _, solution := range solutions {
		views = append(views, viewOf(solution))
	}
	sort.Slice(views, func(i, j int) bool { return views[i].Name < views[j].Name })
	WriteJSON(w, solutionListResponse{Solutions: views}, http.StatusOK)
}

// GetSolution GET /solutions/{name}：按 name 定位，只认 name 语义。
func (s *Server) getSolution(w http.ResponseWriter, r *http.Request) {
	name := r.PathValue("name")
	solution, appErr := consult.Resolve(
		r.Context(),
		s.solutionRepository(r),
		consult.Target{Kind: consult.TargetName, Value: name},
	)
	if appErr != nil {
		writeSolutionsError(w, appErr)
		return
	}
	WriteJSON(w, solutionResponse{Solution: viewOf(solution)}, http.StatusOK)
}

// PutSolution PUT /solutions/{name}：有则替换、无则新建；校验在本服务完成，写入转给数据面。
func (s *Server) putSolution(w http.ResponseWriter, r *http.Request) {
	name := r.PathValue("name")

	var solution consult.Solution
	if err := json.NewDecoder(r.Body).Decode(&solution); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	if solution.Name == "" {
		solution.Name = name
	}
	if solution.Name != name {
		WriteError(w, CodeValidation, "name 与路径不一致", http.StatusBadRequest)
		return
	}
	if err := model.ValidateName(solution.Name); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	// 旧接口的契约没有 id：清掉请求体里可能混入的 id，字段先过领域校验再发请求。
	solution.ID = ""
	if err := solution.ValidateForCreate(); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}

	repo := s.solutionRepository(r)
	existing, appErr := consult.Resolve(
		r.Context(),
		repo,
		consult.Target{Kind: consult.TargetName, Value: name},
	)
	if appErr != nil {
		if _, ok := appErr.(*consult.NotFoundError); !ok {
			writeSolutionsError(w, appErr)
			return
		}
		created, createErr := consult.Create(r.Context(), repo, solution)
		if createErr != nil {
			writeSolutionsError(w, createErr)
			return
		}
		WriteJSON(w, solutionResponse{Solution: viewOf(created)}, http.StatusOK)
		return
	}

	updated, updateErr := consult.Update(r.Context(), repo, existing.ID, solution)
	if updateErr != nil {
		writeSolutionsError(w, updateErr)
		return
	}
	WriteJSON(w, solutionResponse{Solution: viewOf(updated)}, http.StatusOK)
}

// DeleteSolution DELETE /solutions/{name}：解析出 id 后删除这一条；认领与反馈是独立记录，不动。
func (s *Server) deleteSolution(w http.ResponseWriter, r *http.Request) {
	name := r.PathValue("name")
	repo := s.solutionRepository(r)

	existing, appErr := consult.Resolve(
		r.Context(),
		repo,
		consult.Target{Kind: consult.TargetName, Value: name},
	)
	if appErr != nil {
		writeSolutionsError(w, appErr)
		return
	}
	if err := consult.Delete(r.Context(), repo, existing.ID); err != nil {
		writeSolutionsError(w, err)
		return
	}
	WriteJSON(w, map[string]string{"deleted": name}, http.StatusOK)
}
