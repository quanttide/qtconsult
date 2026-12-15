package api

// 方案契约：五动词 id 寻址的裸 JSON 契约，与 qtcloud-consult 数据面同形；
// 语义复用标准库的 Application 操作，数据落在 qtcloud-consult 数据面。
// 本服务不再存方案对象，也不再持有方案桶的写权限。
//
// 五个端点：
//   - GET    /solutions?parent=   列表，裸数组（读公开）
//   - POST   /solutions           新建，id 可省由数据面生成（过登录守卫，Bearer 透传给数据面）
//   - GET    /solutions/{id}      单个，裸对象（读公开）
//   - PUT    /solutions/{id}      整条替换，id 以路径为准（过登录守卫，Bearer 透传给数据面）
//   - DELETE /solutions/{id}      删除（过登录守卫，Bearer 透传给数据面）

import (
	"encoding/json"
	"net/http"
	"sort"

	consult "github.com/quanttide/quanttide-consult-toolkit/packages/go/pkg"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/solutionrepo"
)

func (s *Server) solutionRepository(r *http.Request) *solutionrepo.HTTPSolutionRepository {
	return solutionrepo.NewHTTP(s.opts.SolutionsBase, r.Header.Get("Authorization"), nil)
}

// writeSolutionsError 把 ApplicationError 映射成 provider 的统一错误体。
func writeSolutionsError(w http.ResponseWriter, err consult.ApplicationError) {
	if err == nil {
		return
	}
	switch e := err.(type) {
	case *consult.NotFoundError:
		WriteError(w, CodeNotFound, "方案不存在", http.StatusNotFound)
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
		WriteError(w, CodeNotFound, "方案不存在", http.StatusNotFound)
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
			WriteError(w, CodeNotFound, "方案不存在", http.StatusNotFound)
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

// listSolutions GET /solutions?parent=：裸数组返回，按 name 排序（同名按 id 兜底）。
func (s *Server) listSolutions(w http.ResponseWriter, r *http.Request) {
	parent := r.URL.Query().Get("parent")
	solutions, repoErr := s.solutionRepository(r).List(r.Context(), parent)
	if repoErr != nil {
		writeSolutionsError(w, consult.ConvertRepositoryError(repoErr))
		return
	}
	if solutions == nil {
		solutions = []consult.Solution{}
	}
	sort.Slice(solutions, func(i, j int) bool {
		if solutions[i].Name != solutions[j].Name {
			return solutions[i].Name < solutions[j].Name
		}
		return solutions[i].ID < solutions[j].ID
	})
	WriteJSON(w, solutions, http.StatusOK)
}

// getSolution GET /solutions/{id}：按 id 取单条，不存在回 404。
func (s *Server) getSolution(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	solution, repoErr := s.solutionRepository(r).Get(r.Context(), id)
	if repoErr != nil {
		writeSolutionsError(w, consult.ConvertRepositoryError(repoErr))
		return
	}
	if solution == nil {
		WriteError(w, CodeNotFound, "方案不存在", http.StatusNotFound)
		return
	}
	WriteJSON(w, *solution, http.StatusOK)
}

// createSolution POST /solutions：新建；id 可省，由数据面生成。
func (s *Server) createSolution(w http.ResponseWriter, r *http.Request) {
	var solution consult.Solution
	if err := json.NewDecoder(r.Body).Decode(&solution); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	if err := model.ValidateName(solution.Name); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	created, appErr := consult.Create(r.Context(), s.solutionRepository(r), solution)
	if appErr != nil {
		writeSolutionsError(w, appErr)
		return
	}
	WriteJSON(w, created, http.StatusCreated)
}

// updateSolution PUT /solutions/{id}：整条替换，id 以路径为准。
func (s *Server) updateSolution(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	var solution consult.Solution
	if err := json.NewDecoder(r.Body).Decode(&solution); err != nil {
		WriteError(w, CodeBadRequest, "invalid body", http.StatusBadRequest)
		return
	}
	// 路径是 id 的唯一来源：body 里的 id 与路径不一致就拒绝。
	if solution.ID != "" && solution.ID != id {
		WriteError(w, CodeBadRequest, "路径里的 id 与请求体里的 id 不一致", http.StatusBadRequest)
		return
	}
	if err := model.ValidateName(solution.Name); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusBadRequest)
		return
	}
	updated, appErr := consult.Update(r.Context(), s.solutionRepository(r), id, solution)
	if appErr != nil {
		writeSolutionsError(w, appErr)
		return
	}
	WriteJSON(w, updated, http.StatusOK)
}

// deleteSolution DELETE /solutions/{id}：删除这一条；认领与反馈是独立记录，不动。
func (s *Server) deleteSolution(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if appErr := consult.Delete(r.Context(), s.solutionRepository(r), id); appErr != nil {
		writeSolutionsError(w, appErr)
		return
	}
	WriteJSON(w, map[string]string{"deleted": id}, http.StatusOK)
}
