// qtconsult provider：看板数据面（工作区 / 项目 / 任务卡）。
//
// 装配顺序：config.Load → 日志 → store.New → 样例与存储预热 → 路由 → 优雅关闭。
package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/quanttide/qtconsult-provider/internal/api"
	"github.com/quanttide/qtconsult-provider/internal/config"
	"github.com/quanttide/qtconsult-provider/internal/middleware"
	"github.com/quanttide/qtconsult-provider/internal/store"
)

func main() {
	cfg := config.Load()
	setupLogger(cfg.LogLevel, cfg.LogFormat)

	st, err := store.New(cfg.StoreConfig())
	if err != nil {
		slog.Error("store init failed", "error", err)
		os.Exit(1)
	}
	defer st.Close()

	if migrated, err := api.MigrateLegacy(cfg.DataDir, "project1.json", "workspace1", "project1"); err != nil {
		slog.Warn("legacy migration skipped", "error", err)
	} else if migrated {
		slog.Info("legacy data migrated", "from", "project1.json", "to", "workspace1/project1.json")
	}

	srv := api.New(st, api.Options{
		WorkspaceID:   cfg.WorkspaceID,
		FixturesDir:   cfg.FixturesDir,
		AuthBase:      cfg.AuthBase(),
		SolutionsBase: cfg.SolutionsBase(),
	})
	if err := srv.Seed(); err != nil {
		slog.Error("seed failed", "error", err)
		os.Exit(1)
	}

	if cfg.Storage == "" || cfg.Storage == "local" || cfg.Storage == "file" {
		slog.Warn("storage driver is local: 数据落在容器盘，实例回收即失；生产请用 s3（桶 qtconsult-provider）")
	}

	handler := middleware.WithCORS(loggingMiddleware(srv.Router()))
	server := &http.Server{Addr: cfg.Addr, Handler: handler}

	go func() {
		slog.Info("listening", "addr", cfg.Addr, "storage", cfg.Storage, "auth", "identity")
		if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			slog.Error("server error", "error", err)
			os.Exit(1)
		}
	}()

	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit

	slog.Info("shutting down")
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := server.Shutdown(ctx); err != nil {
		slog.Error("shutdown error", "error", err)
	}
}

// setupLogger 按配置装配 slog。
func setupLogger(level, format string) {
	var lv slog.Level
	switch level {
	case "debug":
		lv = slog.LevelDebug
	case "warn":
		lv = slog.LevelWarn
	case "error":
		lv = slog.LevelError
	default:
		lv = slog.LevelInfo
	}
	opts := &slog.HandlerOptions{Level: lv}

	var h slog.Handler
	if format == "json" {
		h = slog.NewJSONHandler(os.Stdout, opts)
	} else {
		h = slog.NewTextHandler(os.Stdout, opts)
	}
	slog.SetDefault(slog.New(h))
}

// loggingMiddleware 打印每个请求的处理结果。
func loggingMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		next.ServeHTTP(w, r)
		slog.Info("request", "method", r.Method, "path", r.URL.Path, "duration", time.Since(start))
	})
}
