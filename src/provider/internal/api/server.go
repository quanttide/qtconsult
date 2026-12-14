// Package api 提供看板的 HTTP 接口：工作区、项目与任务卡。
//
// 状态放在进程内存里（启动时由样例与存储预热），写操作落盘后才算成功。
package api

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"

	"github.com/quanttide/qtconsult-provider/internal/model"
	"github.com/quanttide/qtconsult-provider/internal/store"
	"github.com/quanttide/qtconsult-provider/internal/version"
)

// Options 是服务装配参数。
type Options struct {
	// WorkspaceID 非空时只对外暴露该工作区。
	WorkspaceID string
	// FixturesDir 启动时导入的样例数据目录；为空跳过。
	FixturesDir string
	// AuthBase 身份云基址（qtcloud-auth）；为空则认领接口一律报上游不可用。
	AuthBase string
}

// Server 持有看板内存状态与存储句柄。
type Server struct {
	store store.Store
	opts  Options

	mu         sync.RWMutex
	workspaces map[string]map[string]*model.Project

	claims *ClaimsHandler

	feedbacks *FeedbacksHandler
}

// New 创建服务。
func New(st store.Store, opts Options) *Server {
	// 认领与实施反馈同一套身份回查，共用一个身份云客户端
	auth := identity.New(opts.AuthBase)
	return &Server{
		store:      st,
		opts:       opts,
		workspaces: make(map[string]map[string]*model.Project),
		claims:     NewClaimsHandler(auth, st),
		feedbacks:  NewFeedbacksHandler(auth, st),
	}
}

// Router 组装路由。健康检查与读接口公开，写接口过令牌守卫。
func (s *Server) Router() http.Handler {
	mux := http.NewServeMux()

	mux.HandleFunc("GET /healthz", s.health)
	mux.HandleFunc("GET /version", s.getVersion)

	mux.HandleFunc("GET /workspaces", s.listWorkspaces)
	mux.HandleFunc("GET /workspaces/{workspace_id}", s.getWorkspace)
	mux.HandleFunc("GET /workspaces/{workspace_id}/projects", s.listProjects)
	mux.HandleFunc("GET /workspaces/{workspace_id}/projects/{project_id}", s.getProject)

	mux.HandleFunc("GET /workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}", s.getCard)
	mux.Handle("POST /workspaces/{workspace_id}/projects/{project_id}/cards", s.requireUser(http.HandlerFunc(s.createCard)))
	mux.Handle("PUT /workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}", s.requireUser(http.HandlerFunc(s.updateCard)))
	mux.Handle("DELETE /workspaces/{workspace_id}/projects/{project_id}/cards/{card_id}", s.requireUser(http.HandlerFunc(s.deleteCard)))

	// 认领与验收判定：判定只有认领人自己能写，凭身份云身份，不另造令牌
	mux.HandleFunc("POST /claims", s.claims.Claim)
	mux.HandleFunc("GET /claims", s.claims.List)
	mux.HandleFunc("PUT /claims/{solution}/acceptance", s.claims.Mark)

	// 实施反馈：提交人与提交时间取身份云，读也要登录（反馈里是企业的问题原文）
	mux.HandleFunc("POST /feedbacks", s.feedbacks.Submit)
	mux.HandleFunc("GET /feedbacks", s.feedbacks.List)
	mux.HandleFunc("GET /feedbacks/{id}", s.feedbacks.Get)

	// 方案契约：读公开（Lite 直接读），写走写令牌守卫
	mux.HandleFunc("GET /solutions", s.listSolutions)
	mux.HandleFunc("GET /solutions/{name}", s.getSolution)
	mux.Handle("PUT /solutions/{name}", s.requireUser(http.HandlerFunc(s.putSolution)))
	mux.Handle("DELETE /solutions/{name}", s.requireUser(http.HandlerFunc(s.deleteSolution)))

	return mux
}

// Seed 预热内存：样例数据打底，存储中的版本覆盖，缺少的样例补写进存储。
func (s *Server) Seed() error {
	loaded, err := s.loadFixtures()
	if err != nil {
		return err
	}

	workspaceIDs, err := s.store.ListWorkspaces()
	if err != nil {
		return err
	}
	for _, wid := range workspaceIDs {
		if s.opts.WorkspaceID != "" && wid != s.opts.WorkspaceID {
			continue
		}
		projectIDs, err := s.store.ListProjects(wid)
		if err != nil {
			return err
		}
		for _, pid := range projectIDs {
			project, err := s.store.Load(wid, pid)
			if err != nil {
				if errors.Is(err, store.ErrNotFound) {
					continue
				}
				return err
			}
			if loaded[wid] == nil {
				loaded[wid] = make(map[string]*model.Project)
			}
			loaded[wid][pid] = project
		}
	}

	if s.opts.WorkspaceID != "" {
		for wid := range loaded {
			if wid != s.opts.WorkspaceID {
				delete(loaded, wid)
			}
		}
	}

	s.mu.Lock()
	s.workspaces = loaded
	s.mu.Unlock()

	// 方案契约同样以样例打底：桶里还没有的补写一份，之后改契约走 PUT 或直接传 OSS。
	if err := s.seedSolutions(); err != nil {
		return err
	}

	// 样例里还没有落存储的项目补写一份，重启后不必再从样例导入。
	for wid, projects := range loaded {
		for pid, project := range projects {
			if _, err := s.store.Load(wid, pid); err == nil {
				continue
			} else if !errors.Is(err, store.ErrNotFound) {
				return err
			}
			if err := s.store.Save(wid, pid, project); err != nil {
				slog.Warn("seed: persist fixture failed", "workspace", wid, "project", pid, "error", err)
			}
		}
	}

	return nil
}

// loadFixtures 读取 fixturesDir 下的 {workspace}/{project}.json。
func (s *Server) loadFixtures() (map[string]map[string]*model.Project, error) {
	out := make(map[string]map[string]*model.Project)
	if s.opts.FixturesDir == "" {
		return out, nil
	}

	entries, err := os.ReadDir(s.opts.FixturesDir)
	if err != nil {
		if os.IsNotExist(err) {
			slog.Info("seed: fixtures dir missing, skip", "dir", s.opts.FixturesDir)
			return out, nil
		}
		return nil, err
	}

	for _, entry := range entries {
		if !entry.IsDir() || strings.HasPrefix(entry.Name(), ".") {
			continue
		}
		// solutions/ 放的是方案契约快照，不是工作区
		if entry.Name() == "solutions" {
			continue
		}
		wid := entry.Name()
		projects, err := s.loadWorkspaceFixtures(wid, filepath.Join(s.opts.FixturesDir, wid))
		if err != nil {
			return nil, err
		}
		if len(projects) > 0 {
			out[wid] = projects
		}
	}
	return out, nil
}

// loadWorkspaceFixtures 读取一个工作区目录下的全部项目。
func (s *Server) loadWorkspaceFixtures(wid, dir string) (map[string]*model.Project, error) {
	files, err := os.ReadDir(dir)
	if err != nil {
		return nil, err
	}

	projects := make(map[string]*model.Project, len(files))
	for _, f := range files {
		if f.IsDir() || strings.HasPrefix(f.Name(), ".") || !strings.HasSuffix(f.Name(), ".json") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(dir, f.Name()))
		if err != nil {
			return nil, err
		}
		var project model.Project
		if err := json.Unmarshal(data, &project); err != nil {
			return nil, err
		}
		if project.WorkspaceID == "" {
			project.WorkspaceID = wid
		}
		projects[strings.TrimSuffix(f.Name(), ".json")] = &project
	}
	return projects, nil
}

// MigrateLegacy 把迁移前的扁平数据 data/{project}.json 搬进 data/{workspace}/。
// 只在本地文件驱动下有意义；已存在目标或没有旧文件时什么都不做。
func MigrateLegacy(dataDir, legacyFile, workspaceID, projectID string) (bool, error) {
	if dataDir == "" {
		return false, nil
	}
	legacyPath := filepath.Join(dataDir, legacyFile)
	target := filepath.Join(dataDir, workspaceID, projectID+".json")

	if _, err := os.Stat(legacyPath); err != nil {
		if os.IsNotExist(err) {
			return false, nil
		}
		return false, err
	}
	if _, err := os.Stat(target); err == nil {
		return false, nil
	}

	data, err := os.ReadFile(legacyPath)
	if err != nil {
		return false, err
	}
	var project model.Project
	if err := json.Unmarshal(data, &project); err != nil {
		return false, err
	}
	if project.WorkspaceID == "" {
		project.WorkspaceID = workspaceID
	}

	out, err := json.MarshalIndent(&project, "", "  ")
	if err != nil {
		return false, err
	}
	if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
		return false, err
	}
	if err := os.WriteFile(target, append(out, '\n'), 0o644); err != nil {
		return false, err
	}
	if err := os.Rename(legacyPath, legacyPath+".bak"); err != nil {
		return false, err
	}
	return true, nil
}

// health 是健康检查端点。
func (s *Server) health(w http.ResponseWriter, _ *http.Request) {
	WriteJSON(w, map[string]string{"status": "ok"}, http.StatusOK)
}

// getVersion 返回构建版本号，取自 internal/version。
func (s *Server) getVersion(w http.ResponseWriter, _ *http.Request) {
	WriteJSON(w, map[string]string{"version": version.Version}, http.StatusOK)
}

// listWorkspaces 列出全部工作区。
func (s *Server) listWorkspaces(w http.ResponseWriter, _ *http.Request) {
	s.mu.RLock()
	defer s.mu.RUnlock()

	ids := make([]string, 0, len(s.workspaces))
	for wid := range s.workspaces {
		ids = append(ids, wid)
	}
	sort.Strings(ids)

	items := make([]model.Workspace, 0, len(ids))
	for _, wid := range ids {
		items = append(items, s.workspaceOf(wid))
	}
	WriteJSON(w, items, http.StatusOK)
}

// getWorkspace 读取一个工作区。
func (s *Server) getWorkspace(w http.ResponseWriter, r *http.Request) {
	wid := r.PathValue("workspace_id")

	s.mu.RLock()
	defer s.mu.RUnlock()

	if _, ok := s.workspaces[wid]; !ok {
		WriteError(w, CodeNotFound, "Workspace '"+wid+"' not found", http.StatusNotFound)
		return
	}
	WriteJSON(w, s.workspaceOf(wid), http.StatusOK)
}

// listProjects 列出一个工作区下的项目。
func (s *Server) listProjects(w http.ResponseWriter, r *http.Request) {
	wid := r.PathValue("workspace_id")

	s.mu.RLock()
	defer s.mu.RUnlock()

	projects, ok := s.workspaces[wid]
	if !ok {
		WriteError(w, CodeNotFound, "Workspace '"+wid+"' not found", http.StatusNotFound)
		return
	}
	WriteJSON(w, sortedProjects(projects), http.StatusOK)
}

// getProject 读取一个项目，返回看板全量数据。
func (s *Server) getProject(w http.ResponseWriter, r *http.Request) {
	wid, pid := r.PathValue("workspace_id"), r.PathValue("project_id")

	s.mu.RLock()
	defer s.mu.RUnlock()

	project, ok := s.project(wid, pid)
	if !ok {
		WriteError(w, CodeNotFound, "Project '"+pid+"' not found in workspace '"+wid+"'", http.StatusNotFound)
		return
	}
	WriteJSON(w, project, http.StatusOK)
}

// getCard 读取一张任务卡。
func (s *Server) getCard(w http.ResponseWriter, r *http.Request) {
	wid, pid, cid := r.PathValue("workspace_id"), r.PathValue("project_id"), r.PathValue("card_id")

	s.mu.RLock()
	defer s.mu.RUnlock()

	project, ok := s.project(wid, pid)
	if !ok {
		WriteError(w, CodeNotFound, "Project '"+pid+"' not found in workspace '"+wid+"'", http.StatusNotFound)
		return
	}
	card, ok := project.TaskByID(cid)
	if !ok {
		WriteError(w, CodeNotFound, "Card '"+cid+"' not found", http.StatusNotFound)
		return
	}
	WriteJSON(w, card, http.StatusOK)
}

// createCard 新建一张任务卡；阶段由卡上的 type 决定。
func (s *Server) createCard(w http.ResponseWriter, r *http.Request) {
	wid, pid := r.PathValue("workspace_id"), r.PathValue("project_id")

	var card model.Task
	if err := json.NewDecoder(r.Body).Decode(&card); err != nil {
		WriteError(w, CodeBadRequest, "无效的卡片 JSON："+err.Error(), http.StatusBadRequest)
		return
	}
	if err := card.Validate(); err != nil {
		WriteError(w, CodeValidation, err.Error(), http.StatusUnprocessableEntity)
		return
	}

	_, err := s.mutate(wid, pid, func(project *model.Project) error {
		if _, exists := project.TaskByID(card.ID); exists {
			return errCardExists
		}
		project.Tasks = append(project.Tasks, card)
		return nil
	})
	if err != nil {
		writeMutationError(w, wid, pid, err)
		return
	}
	WriteJSON(w, card, http.StatusCreated)
}

// updateCard 局部更新一张任务卡：只覆盖请求体里出现的字段。
func (s *Server) updateCard(w http.ResponseWriter, r *http.Request) {
	wid, pid, cid := r.PathValue("workspace_id"), r.PathValue("project_id"), r.PathValue("card_id")

	var patch map[string]json.RawMessage
	if err := json.NewDecoder(r.Body).Decode(&patch); err != nil {
		WriteError(w, CodeBadRequest, "无效的卡片 JSON："+err.Error(), http.StatusBadRequest)
		return
	}
	// 卡片标识以路径为准，避免改名后按 id 再也找不到。
	delete(patch, "id")

	var merged model.Task
	_, err := s.mutate(wid, pid, func(project *model.Project) error {
		card, ok := project.TaskByID(cid)
		if !ok {
			return errCardNotFound
		}
		raw, err := json.Marshal(card)
		if err != nil {
			return err
		}
		var fields map[string]json.RawMessage
		if err := json.Unmarshal(raw, &fields); err != nil {
			return err
		}
		for k, v := range patch {
			fields[k] = v
		}
		next, err := json.Marshal(fields)
		if err != nil {
			return err
		}
		if err := json.Unmarshal(next, &merged); err != nil {
			return err
		}
		*card = merged
		return nil
	})
	if err != nil {
		writeMutationError(w, wid, pid, err)
		return
	}
	WriteJSON(w, merged, http.StatusOK)
}

// deleteCard 删除一张任务卡。
func (s *Server) deleteCard(w http.ResponseWriter, r *http.Request) {
	wid, pid, cid := r.PathValue("workspace_id"), r.PathValue("project_id"), r.PathValue("card_id")

	_, err := s.mutate(wid, pid, func(project *model.Project) error {
		if !project.RemoveTask(cid) {
			return errCardNotFound
		}
		return nil
	})
	if err != nil {
		writeMutationError(w, wid, pid, err)
		return
	}
	WriteJSON(w, map[string]string{"deleted": cid}, http.StatusOK)
}

// 变更过程的哨兵错误，用于区分状态码。
var (
	errWorkspaceNotFound = errors.New("workspace not found")
	errProjectNotFound   = errors.New("project not found")
	errCardNotFound      = errors.New("card not found")
	errCardExists        = errors.New("card exists")
)

// mutate 在项目副本上执行变更，落存储成功后才替换内存状态。
func (s *Server) mutate(wid, pid string, fn func(*model.Project) error) (*model.Project, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	project, ok := s.project(wid, pid)
	if !ok {
		return nil, errProjectNotFound
	}
	next, err := cloneProject(project)
	if err != nil {
		return nil, err
	}
	if err := fn(next); err != nil {
		return nil, err
	}
	if err := s.store.Save(wid, pid, next); err != nil {
		return nil, err
	}
	s.workspaces[wid][pid] = next
	return next, nil
}

// writeMutationError 把变更错误映射成响应。
func writeMutationError(w http.ResponseWriter, wid, pid string, err error) {
	switch {
	case errors.Is(err, errCardNotFound):
		WriteError(w, CodeNotFound, err.Error(), http.StatusNotFound)
	case errors.Is(err, errCardExists):
		WriteError(w, CodeValidation, "card id already exists", http.StatusUnprocessableEntity)
	case errors.Is(err, errProjectNotFound):
		WriteError(w, CodeNotFound, "Project '"+pid+"' not found in workspace '"+wid+"'", http.StatusNotFound)
	case errors.Is(err, errWorkspaceNotFound):
		WriteError(w, CodeNotFound, "Workspace '"+wid+"' not found", http.StatusNotFound)
	default:
		slog.Error("mutation failed", "workspace", wid, "project", pid, "error", err)
		WriteError(w, CodeInternal, "存储写入失败", http.StatusInternalServerError)
	}
}

// project 读锁下取项目。
func (s *Server) project(wid, pid string) (*model.Project, bool) {
	if _, ok := s.workspaces[wid]; !ok {
		return nil, false
	}
	project, ok := s.workspaces[wid][pid]
	return project, ok
}

// workspaceOf 组装工作区视图，调用方需持锁。
func (s *Server) workspaceOf(wid string) model.Workspace {
	projects := s.workspaces[wid]
	ids := make([]string, 0, len(projects))
	for pid := range projects {
		ids = append(ids, pid)
	}
	sort.Strings(ids)
	return model.Workspace{ID: wid, Name: wid, ProjectIDs: ids}
}

// sortedProjects 按项目名排序输出，调用方需持锁。
func sortedProjects(projects map[string]*model.Project) []*model.Project {
	ids := make([]string, 0, len(projects))
	for pid := range projects {
		ids = append(ids, pid)
	}
	sort.Strings(ids)

	out := make([]*model.Project, 0, len(ids))
	for _, pid := range ids {
		out = append(out, projects[pid])
	}
	return out
}

// cloneProject 深拷贝项目，变更失败时不污染内存状态。
func cloneProject(project *model.Project) (*model.Project, error) {
	raw, err := json.Marshal(project)
	if err != nil {
		return nil, err
	}
	var out model.Project
	if err := json.Unmarshal(raw, &out); err != nil {
		return nil, err
	}
	return &out, nil
}

// seedSolutions 把样例目录里的方案契约补写进存储（已存在的跳过，不覆盖线上改动）。
func (s *Server) seedSolutions() error {
	if s.opts.FixturesDir == "" {
		return nil
	}
	dir := filepath.Join(s.opts.FixturesDir, "solutions")
	entries, err := os.ReadDir(dir)
	if err != nil {
		if os.IsNotExist(err) {
			return nil
		}
		return err
	}

	for _, entry := range entries {
		if entry.IsDir() || !strings.HasSuffix(entry.Name(), ".json") {
			continue
		}
		name := strings.TrimSuffix(entry.Name(), ".json")
		if _, err := s.store.LoadSolution(name); err == nil {
			continue
		} else if !errors.Is(err, store.ErrNotFound) {
			return err
		}

		data, err := os.ReadFile(filepath.Join(dir, entry.Name()))
		if err != nil {
			return err
		}
		var solution model.Solution
		if err := json.Unmarshal(data, &solution); err != nil {
			return err
		}
		if solution.Name == "" {
			solution.Name = name
		}
		if err := s.store.SaveSolution(&solution); err != nil {
			slog.Warn("seed: persist solution fixture failed", "solution", name, "error", err)
		}
	}
	return nil
}

// requireUser 要求请求带有效身份云凭据：写操作对登录用户开放，不再有共享写令牌。
func (s *Server) requireUser(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		user, ok := s.claims.authenticate(w, r)
		if !ok {
			return
		}
		_ = user
		next.ServeHTTP(w, r)
	})
}
