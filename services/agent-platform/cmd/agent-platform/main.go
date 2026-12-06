package main

import (
	"context"
	"log/slog"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/edrayel/vcluster-prep/agent-platform/internal/server"
)

var (
	version = "dev"
	commit  = "none"
)

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	info := server.Info{
		Name:      "agent-platform",
		Version:   version,
		Commit:    commit,
		StartedAt: time.Now().UTC().Format(time.RFC3339),
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	if err := server.Run(ctx, ":"+port, info, log); err != nil {
		log.Error("server_error", "err", err)
		os.Exit(1)
	}
}
