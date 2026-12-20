package storage

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

// Replicated écrit sur le fournisseur primaire puis recopie en arrière-plan sur
// le secondaire (avec nouvelles tentatives). Les lectures basculent sur le
// secondaire si le primaire est en panne : le service reste disponible malgré
// l'indisponibilité d'un des deux stockages.
type Replicated struct {
	Primary, Secondary Provider
	Log                *slog.Logger

	wg  sync.WaitGroup
	sem chan struct{}
}

func NewReplicated(primary, secondary Provider, log *slog.Logger) *Replicated {
	return &Replicated{Primary: primary, Secondary: secondary, Log: log, sem: make(chan struct{}, 8)}
}

func (r *Replicated) Name() string { return r.Primary.Name() + "+" + r.Secondary.Name() }

func (r *Replicated) mirror(what, bucket, key string, fn func(ctx context.Context) error) {
	r.sem <- struct{}{}
	r.wg.Add(1)
	go func() {
		defer r.wg.Done()
		defer func() { <-r.sem }()
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
		defer cancel()
		pol := resilience.RetryPolicy{Attempts: 5, Base: 500 * time.Millisecond, Max: 15 * time.Second}
		if err := resilience.Retry(ctx, pol, fn); err != nil {
			r.Log.Error("miroir de stockage : échec définitif", "op", what, "bucket", bucket, "key", key, "err", err)
		}
	}()
}

// Wait attend la fin des recopies en cours (arrêt propre, tests).
func (r *Replicated) Wait() { r.wg.Wait() }

func (r *Replicated) Put(ctx context.Context, bucket, key string, data []byte, ct string, upsert bool) error {
	if err := r.Primary.Put(ctx, bucket, key, data, ct, upsert); err != nil {
		return err
	}
	r.mirror("put", bucket, key, func(c context.Context) error {
		return r.Secondary.Put(c, bucket, key, data, ct, true)
	})
	return nil
}

func (r *Replicated) Get(ctx context.Context, bucket, key string) ([]byte, ObjectInfo, error) {
	b, info, err := r.Primary.Get(ctx, bucket, key)
	if err == nil {
		return b, info, nil
	}
	if b2, info2, err2 := r.Secondary.Get(ctx, bucket, key); err2 == nil {
		r.Log.Warn("lecture servie par le miroir", "bucket", bucket, "key", key, "primary_err", err)
		return b2, info2, nil
	}
	return nil, ObjectInfo{}, err
}

func (r *Replicated) Stat(ctx context.Context, bucket, key string) (ObjectInfo, error) {
	info, err := r.Primary.Stat(ctx, bucket, key)
	if err == nil {
		return info, nil
	}
	if info2, err2 := r.Secondary.Stat(ctx, bucket, key); err2 == nil {
		return info2, nil
	}
	return ObjectInfo{}, err
}

func (r *Replicated) Delete(ctx context.Context, bucket string, keys ...string) error {
	if err := r.Primary.Delete(ctx, bucket, keys...); err != nil {
		return err
	}
	r.mirror("delete", bucket, "", func(c context.Context) error { return r.Secondary.Delete(c, bucket, keys...) })
	return nil
}

func (r *Replicated) List(ctx context.Context, bucket, prefix string, limit int) ([]ObjectInfo, error) {
	out, err := r.Primary.List(ctx, bucket, prefix, limit)
	if err != nil {
		return r.Secondary.List(ctx, bucket, prefix, limit)
	}
	return out, nil
}

func (r *Replicated) PublicURL(bucket, key string) string { return r.Primary.PublicURL(bucket, key) }

func (r *Replicated) SignedDownloadURL(ctx context.Context, bucket, key string, ttl time.Duration) (string, error) {
	u, err := r.Primary.SignedDownloadURL(ctx, bucket, key, ttl)
	if err != nil {
		return r.Secondary.SignedDownloadURL(ctx, bucket, key, ttl)
	}
	return u, nil
}

// L'envoi direct n'est pas recopié automatiquement : on le désactive pour que
// le fichier passe par l'API (et donc par le miroir).
func (r *Replicated) SignedUpload(context.Context, string, string, string, time.Duration) (SignedUpload, error) {
	return SignedUpload{}, ErrUnsupported
}

func (r *Replicated) Ping(ctx context.Context) error {
	if err := r.Primary.Ping(ctx); err != nil {
		// dégradé mais fonctionnel si le miroir répond
		return r.Secondary.Ping(ctx)
	}
	return nil
}
