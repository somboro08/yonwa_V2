// Commande api : serveur HTTP Yonwa.
//
//	api            démarre le serveur
//	api migrate    applique les migrations SQL embarquées puis quitte
//	api healthcheck  sonde /health/live (pour Docker HEALTHCHECK)
package main

import (
	"context"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/app"
	"github.com/somboro08/yonwa_v2/backend/internal/config"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/migrate"
	"github.com/somboro08/yonwa_v2/backend/migrations"
)

func main() {
	if len(os.Args) > 1 && os.Args[1] == "healthcheck" {
		os.Exit(healthcheck())
	}
	cfg, err := config.Load()
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
	lvl := slog.LevelInfo
	_ = lvl.UnmarshalText([]byte(cfg.LogLevel))
	log := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: lvl})).With("service", "yonwa-api")
	slog.SetDefault(log)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	if len(os.Args) > 1 && os.Args[1] == "migrate" {
		d, err := db.Open(ctx, db.Options{URL: cfg.DatabaseURL, MaxConns: 2, ExecMode: cfg.DBExecMode, AppName: "yonwa-migrate"})
		if err != nil {
			log.Error("connexion impossible", "err", err)
			os.Exit(1)
		}
		defer d.Close()
		res, err := migrate.Up(ctx, d.Pool(), migrations.FS, log)
		if err != nil {
			log.Error("migration échouée", "err", err)
			os.Exit(1)
		}
		log.Info("migrations terminées", "nouvelles", res.Applied, "déjà_faites", res.Skipped)
		return
	}

	a, err := app.New(ctx, cfg, log)
	if err != nil {
		log.Error("démarrage impossible", "err", err)
		os.Exit(1)
	}
	if err := a.Run(ctx); err != nil {
		log.Error("arrêt sur erreur", "err", err)
		os.Exit(1)
	}
}

func healthcheck() int {
	addr := os.Getenv("HTTP_ADDR")
	if addr == "" {
		addr = ":8080"
	}
	if addr[0] == ':' {
		addr = "127.0.0.1" + addr
	}
	c := http.Client{Timeout: 3 * time.Second}
	res, err := c.Get("http://" + addr + "/health/live")
	if err != nil || res.StatusCode != 200 {
		return 1
	}
	return 0
}
