// Package storage : stockage de fichiers derrière une interface unique.
// Les buckets sont routés vers un adaptateur par configuration (Supabase
// Storage, S3 compatible, disque local), avec miroir optionnel : déplacer ou
// dupliquer un bucket ne demande aucun changement de code.
package storage

import (
	"context"
	"errors"
	"time"
)

var (
	ErrNotFound    = errors.New("objet introuvable")
	ErrUnsupported = errors.New("opération non prise en charge par ce fournisseur")
)

type ObjectInfo struct {
	Key         string    `json:"key"`
	Size        int64     `json:"size"`
	ContentType string    `json:"content_type,omitempty"`
	UpdatedAt   time.Time `json:"updated_at,omitempty"`
}

// SignedUpload permet au client d'envoyer le fichier directement au stockage.
type SignedUpload struct {
	URL     string            `json:"url"`
	Method  string            `json:"method"`
	Headers map[string]string `json:"headers,omitempty"`
}

type Provider interface {
	Name() string
	Put(ctx context.Context, bucket, key string, data []byte, contentType string, upsert bool) error
	Get(ctx context.Context, bucket, key string) ([]byte, ObjectInfo, error)
	Stat(ctx context.Context, bucket, key string) (ObjectInfo, error)
	Delete(ctx context.Context, bucket string, keys ...string) error
	List(ctx context.Context, bucket, prefix string, limit int) ([]ObjectInfo, error)
	// URL publique (bucket public) ; "" si le fournisseur ne sert pas de public.
	PublicURL(bucket, key string) string
	SignedDownloadURL(ctx context.Context, bucket, key string, ttl time.Duration) (string, error)
	// SignedUpload renvoie ErrUnsupported si l'envoi direct n'existe pas.
	SignedUpload(ctx context.Context, bucket, key, contentType string, ttl time.Duration) (SignedUpload, error)
	// Ping vérifie la disponibilité (readiness).
	Ping(ctx context.Context) error
}
