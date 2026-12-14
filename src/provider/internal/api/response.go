package api

import (
	"encoding/json"
	"net/http"
)

// ErrorResponse 是统一的错误响应体。
type ErrorResponse struct {
	Error ErrorDetail `json:"error"`
}

// ErrorDetail 是错误码与说明。
type ErrorDetail struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

// 错误码。
const (
	CodeNotFound            = "not_found"
	CodeValidation          = "validation_error"
	CodeBadRequest          = "bad_request"
	CodeInternal            = "internal_error"
	CodeConflict            = "conflict"
	CodeUnauthorized        = "unauthorized"
	CodeUpstreamUnavailable = "upstream_unavailable"
)

// WriteJSON 输出 JSON 响应。
func WriteJSON(w http.ResponseWriter, v any, status int) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// WriteError 输出统一错误响应。
func WriteError(w http.ResponseWriter, code, message string, status int) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(ErrorResponse{Error: ErrorDetail{Code: code, Message: message}})
}
