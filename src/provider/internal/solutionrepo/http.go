// Package solutionrepo 是方案数据面的 HTTP 仓储：实现标准库的 SolutionRepository Port，
// 读写 qtcloud-consult provider 的五个 /solutions 动作。
//
// 读公开不带令牌；写带调用方的 Authorization（Bearer），由数据面回查身份云。
// 第三方错误（HTTP、网络、JSON 解析）一律转换为标准库的三种仓储错误。
package solutionrepo

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	consult "github.com/quanttide/quanttide-consult-toolkit/packages/go/pkg"
)

// HTTPSolutionRepository 基址 + 写操作 Authorization 的 HTTP 仓储。
type HTTPSolutionRepository struct {
	baseURL       string
	authorization string
	client        *http.Client
}

// NewHTTP 构造数据面仓储：baseURL 尾部斜杠会去掉；authorization 是完整的
// Authorization 头（如 "Bearer …"），只在写操作时带上。
func NewHTTP(baseURL, authorization string, client *http.Client) *HTTPSolutionRepository {
	if client == nil {
		client = &http.Client{Timeout: 10 * time.Second}
	}
	return &HTTPSolutionRepository{
		baseURL:       strings.TrimRight(baseURL, "/"),
		authorization: authorization,
		client:        client,
	}
}

func (r *HTTPSolutionRepository) endpoint(path string) string { return r.baseURL + path }

func (r *HTTPSolutionRepository) do(
	ctx context.Context,
	method, path string,
	payload any,
	write bool,
) (*http.Response, consult.RepositoryError) {
	if write && strings.TrimSpace(r.authorization) == "" {
		return nil, &consult.RepositoryRejectedError{Message: "写操作要登录身份云"}
	}

	var body io.Reader
	if payload != nil {
		raw, err := json.Marshal(payload)
		if err != nil {
			return nil, &consult.RepositoryUnavailableError{Message: fmt.Sprintf("序列化请求失败：%v", err)}
		}
		body = bytes.NewReader(raw)
	}

	req, err := http.NewRequestWithContext(ctx, method, r.endpoint(path), body)
	if err != nil {
		return nil, &consult.RepositoryUnavailableError{Message: fmt.Sprintf("构造请求失败：%v", err)}
	}
	if payload != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if write {
		req.Header.Set("Authorization", r.authorization)
	}

	resp, err := r.client.Do(req)
	if err != nil {
		return nil, &consult.RepositoryUnavailableError{Message: err.Error()}
	}
	return resp, nil
}

func rejected(resp *http.Response) *consult.RepositoryRejectedError {
	defer resp.Body.Close()
	raw, _ := io.ReadAll(resp.Body)
	return &consult.RepositoryRejectedError{
		Status:  resp.StatusCode,
		Message: errorMessage(resp.StatusCode, raw),
	}
}

// errorMessage 从数据面错误体 {"error":{"code","message"}} 里取说明，取不到用正文或状态文本。
func errorMessage(status int, raw []byte) string {
	var envelope struct {
		Error struct {
			Code    string `json:"code"`
			Message string `json:"message"`
		} `json:"error"`
	}
	if err := json.Unmarshal(raw, &envelope); err == nil && envelope.Error.Message != "" {
		return envelope.Error.Message
	}
	if text := strings.TrimSpace(string(raw)); text != "" {
		return text
	}
	return http.StatusText(status)
}

func decodeList(resp *http.Response) ([]consult.Solution, consult.RepositoryError) {
	defer resp.Body.Close()
	var out []consult.Solution
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return nil, &consult.RepositoryUnavailableError{
			Message: fmt.Sprintf("数据面给的清单读不出来：%v", err),
		}
	}
	return out, nil
}

func decodeOne(resp *http.Response) (consult.Solution, consult.RepositoryError) {
	defer resp.Body.Close()
	var out consult.Solution
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return consult.Solution{}, &consult.RepositoryUnavailableError{
			Message: fmt.Sprintf("数据面给的方案读不出来：%v", err),
		}
	}
	return out, nil
}

// List 列方案；parent 非空时作为查询参数精确过滤。
func (r *HTTPSolutionRepository) List(ctx context.Context, parent string) ([]consult.Solution, consult.RepositoryError) {
	path := "/solutions"
	if parent != "" {
		path += "?parent=" + url.QueryEscape(parent)
	}
	resp, repoErr := r.do(ctx, http.MethodGet, path, nil, false)
	if repoErr != nil {
		return nil, repoErr
	}
	if resp.StatusCode != http.StatusOK {
		return nil, rejected(resp)
	}
	return decodeList(resp)
}

// Get 按 id 取方案；不存在回 (nil, nil)，其余错误照报。
func (r *HTTPSolutionRepository) Get(ctx context.Context, id string) (*consult.Solution, consult.RepositoryError) {
	resp, repoErr := r.do(ctx, http.MethodGet, "/solutions/"+url.PathEscape(id), nil, false)
	if repoErr != nil {
		return nil, repoErr
	}
	if resp.StatusCode == http.StatusNotFound {
		resp.Body.Close()
		return nil, nil
	}
	if resp.StatusCode != http.StatusOK {
		return nil, rejected(resp)
	}
	solution, repoErr := decodeOne(resp)
	if repoErr != nil {
		return nil, repoErr
	}
	return &solution, nil
}

// Create 新建方案；id 可空，由数据面生成。
func (r *HTTPSolutionRepository) Create(ctx context.Context, solution consult.Solution) (consult.Solution, consult.RepositoryError) {
	resp, repoErr := r.do(ctx, http.MethodPost, "/solutions", solution, true)
	if repoErr != nil {
		return consult.Solution{}, repoErr
	}
	if resp.StatusCode != http.StatusCreated && resp.StatusCode != http.StatusOK {
		return consult.Solution{}, rejected(resp)
	}
	return decodeOne(resp)
}

// Update 整条替换；路径 id 是唯一来源。
func (r *HTTPSolutionRepository) Update(ctx context.Context, id string, solution consult.Solution) (consult.Solution, consult.RepositoryError) {
	solution.ID = id
	resp, repoErr := r.do(ctx, http.MethodPut, "/solutions/"+url.PathEscape(id), solution, true)
	if repoErr != nil {
		return consult.Solution{}, repoErr
	}
	if resp.StatusCode == http.StatusNotFound {
		resp.Body.Close()
		return consult.Solution{}, &consult.RepositoryNotFoundError{ID: id}
	}
	if resp.StatusCode != http.StatusOK {
		return consult.Solution{}, rejected(resp)
	}
	return decodeOne(resp)
}

// Delete 删除方案；不存在回 NotFound。
func (r *HTTPSolutionRepository) Delete(ctx context.Context, id string) consult.RepositoryError {
	resp, repoErr := r.do(ctx, http.MethodDelete, "/solutions/"+url.PathEscape(id), nil, true)
	if repoErr != nil {
		return repoErr
	}
	if resp.StatusCode == http.StatusNotFound {
		resp.Body.Close()
		return &consult.RepositoryNotFoundError{ID: id}
	}
	if resp.StatusCode != http.StatusOK && resp.StatusCode != http.StatusNoContent {
		return rejected(resp)
	}
	resp.Body.Close()
	return nil
}
