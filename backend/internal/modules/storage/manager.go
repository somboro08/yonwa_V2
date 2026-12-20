package storage

import (
	"context"
	"fmt"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

// Who décrit les rôles autorisés à écrire dans un bucket.
type Who int

const (
	Anyone  Who = iota // tout utilisateur connecté
	Artisan            // artisans (et admins)
	Admin              // administrateurs uniquement
)

// Policy est la règle d'un bucket : indépendante du fournisseur qui le stocke.
type Policy struct {
	Bucket       string
	Public       bool
	MaxBytes     int64
	Mimes        []string // préfixes ou types exacts, ex. "image/", "application/pdf"
	Writers      Who
	DirectUpload bool // l'envoi direct client → stockage (gros fichiers) est autorisé
	// CanRead décide de l'accès à un objet privé (le propriétaire et les admins sont déjà traités).
	CanRead func(ctx context.Context, d *db.DB, userID, key string) (bool, error)
}

func (p Policy) allows(mime string) bool {
	for _, m := range p.Mimes {
		if mime == m || strings.HasSuffix(m, "/") && strings.HasPrefix(mime, m) {
			return true
		}
	}
	return false
}

// DefaultPolicies reprend les buckets utilisés par l'application.
func DefaultPolicies() []Policy {
	return []Policy{
		{Bucket: "avatars", Public: true, MaxBytes: 5 << 20, Mimes: []string{"image/jpeg", "image/png", "image/webp"}, Writers: Anyone},
		{Bucket: "experience-media", Public: true, MaxBytes: 15 << 20, Mimes: []string{"image/jpeg", "image/png", "image/webp"}, Writers: Artisan},
		{Bucket: "event-media", Public: true, MaxBytes: 15 << 20, Mimes: []string{"image/jpeg", "image/png", "image/webp"}, Writers: Admin},
		{Bucket: "video_immersive", Public: true, MaxBytes: 500 << 20, Mimes: []string{"video/mp4", "video/webm", "image/jpeg", "image/png", "image/webp"}, Writers: Artisan, DirectUpload: true},
		{Bucket: "artisan-applications", MaxBytes: 12 << 20, Mimes: []string{"image/jpeg", "image/png", "image/webp", "application/pdf"}, Writers: Anyone},
		{Bucket: "chat-attachments", MaxBytes: 25 << 20, Writers: Anyone,
			Mimes: []string{"image/jpeg", "image/png", "image/webp", "image/gif", "application/pdf", "audio/", "video/mp4"},
			CanRead: func(ctx context.Context, d *db.DB, userID, key string) (bool, error) {
				return db.Exists(ctx, d.Service(), `select 1 from public.messages m
					where m.attachment_path = $1 and (m.sender_id = $2::uuid or m.receiver_id = $2::uuid)`, key, userID)
			}},
	}
}

// Manager choisit le fournisseur et la politique de chaque bucket.
type Manager struct {
	def       Provider
	overrides map[string]Provider
	policies  map[string]Policy
}

func NewManager(def Provider, overrides map[string]Provider, policies []Policy) *Manager {
	m := &Manager{def: def, overrides: overrides, policies: map[string]Policy{}}
	for _, p := range policies {
		m.policies[p.Bucket] = p
	}
	return m
}

func (m *Manager) Provider(bucket string) Provider {
	if p, ok := m.overrides[bucket]; ok {
		return p
	}
	return m.def
}

func (m *Manager) Policy(bucket string) (Policy, error) {
	p, ok := m.policies[bucket]
	if !ok {
		return Policy{}, apperr.NotFound("Bucket inconnu.")
	}
	return p, nil
}

// Ping vérifie tous les fournisseurs distincts utilisés.
func (m *Manager) Ping(ctx context.Context) error {
	seen := map[Provider]bool{m.def: true}
	if err := m.def.Ping(ctx); err != nil {
		return fmt.Errorf("%s : %w", m.def.Name(), err)
	}
	for _, p := range m.overrides {
		if seen[p] {
			continue
		}
		seen[p] = true
		if err := p.Ping(ctx); err != nil {
			return fmt.Errorf("%s : %w", p.Name(), err)
		}
	}
	return nil
}

// PublicURL renvoie l'URL publique d'un objet d'un bucket public.
func (m *Manager) PublicURL(bucket, key string) string {
	return m.Provider(bucket).PublicURL(bucket, key)
}

// CanWrite contrôle le rôle de l'appelant.
func (p Policy) CanWrite(pr *httpx.Principal) error {
	switch p.Writers {
	case Admin:
		if !pr.IsAdmin {
			return apperr.Forbidden("Réservé aux administrateurs.")
		}
	case Artisan:
		if !pr.IsArtisan && !pr.IsAdmin {
			return apperr.Forbidden("Réservé aux artisans.")
		}
	}
	return nil
}

// SignedTTL est la durée de validité des liens de téléchargement privés.
const SignedTTL = 5 * time.Minute
