package storage

import (
	"context"
	"errors"
	"io/fs"
	"mime"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

// Local stocke sur disque (développement, tests, secours). Aucune URL signée :
// les téléchargements passent par l'API.
type Local struct{ root string }

func NewLocal(root string) (*Local, error) {
	abs, err := filepath.Abs(root)
	if err != nil {
		return nil, err
	}
	if err := os.MkdirAll(abs, 0o750); err != nil {
		return nil, err
	}
	return &Local{root: abs}, nil
}

func (l *Local) Name() string { return "local" }

// path empêche toute sortie du répertoire racine.
func (l *Local) path(bucket, key string) (string, error) {
	if bucket == "" || strings.ContainsAny(bucket, "/\\") || bucket == "." || bucket == ".." {
		return "", errors.New("bucket invalide")
	}
	clean := filepath.Clean("/" + key)
	if strings.Contains(key, "\x00") || clean == "/" {
		return "", errors.New("clé invalide")
	}
	return filepath.Join(l.root, bucket, clean), nil
}

func (l *Local) Put(_ context.Context, bucket, key string, data []byte, contentType string, upsert bool) error {
	p, err := l.path(bucket, key)
	if err != nil {
		return err
	}
	if !upsert {
		if _, err := os.Stat(p); err == nil {
			return errors.New("l'objet existe déjà")
		}
	}
	if err := os.MkdirAll(filepath.Dir(p), 0o750); err != nil {
		return err
	}
	tmp := p + ".tmp"
	if err := os.WriteFile(tmp, data, 0o640); err != nil {
		return err
	}
	if contentType != "" {
		_ = os.WriteFile(p+".ct", []byte(contentType), 0o640)
	}
	return os.Rename(tmp, p)
}

func (l *Local) Get(_ context.Context, bucket, key string) ([]byte, ObjectInfo, error) {
	p, err := l.path(bucket, key)
	if err != nil {
		return nil, ObjectInfo{}, err
	}
	data, err := os.ReadFile(p)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, ObjectInfo{}, ErrNotFound
	}
	if err != nil {
		return nil, ObjectInfo{}, err
	}
	return data, ObjectInfo{Key: key, Size: int64(len(data)), ContentType: l.contentType(p)}, nil
}

func (l *Local) contentType(p string) string {
	if b, err := os.ReadFile(p + ".ct"); err == nil {
		return string(b)
	}
	return mime.TypeByExtension(filepath.Ext(p))
}

func (l *Local) Stat(_ context.Context, bucket, key string) (ObjectInfo, error) {
	p, err := l.path(bucket, key)
	if err != nil {
		return ObjectInfo{}, err
	}
	st, err := os.Stat(p)
	if errors.Is(err, fs.ErrNotExist) {
		return ObjectInfo{}, ErrNotFound
	}
	if err != nil {
		return ObjectInfo{}, err
	}
	return ObjectInfo{Key: key, Size: st.Size(), ContentType: l.contentType(p), UpdatedAt: st.ModTime()}, nil
}

func (l *Local) Delete(_ context.Context, bucket string, keys ...string) error {
	for _, k := range keys {
		p, err := l.path(bucket, k)
		if err != nil {
			return err
		}
		_ = os.Remove(p + ".ct")
		if err := os.Remove(p); err != nil && !errors.Is(err, fs.ErrNotExist) {
			return err
		}
	}
	return nil
}

func (l *Local) List(_ context.Context, bucket, prefix string, limit int) ([]ObjectInfo, error) {
	base, err := l.path(bucket, "x")
	if err != nil {
		return nil, err
	}
	base = filepath.Dir(base)
	var out []ObjectInfo
	_ = filepath.WalkDir(base, func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || strings.HasSuffix(p, ".ct") || strings.HasSuffix(p, ".tmp") {
			return nil
		}
		rel, _ := filepath.Rel(base, p)
		rel = filepath.ToSlash(rel)
		if prefix != "" && !strings.HasPrefix(rel, strings.TrimLeft(prefix, "/")) {
			return nil
		}
		info, _ := d.Info()
		out = append(out, ObjectInfo{Key: rel, Size: info.Size(), ContentType: l.contentType(p), UpdatedAt: info.ModTime()})
		return nil
	})
	sort.Slice(out, func(i, j int) bool { return out[i].UpdatedAt.After(out[j].UpdatedAt) })
	if limit > 0 && len(out) > limit {
		out = out[:limit]
	}
	return out, nil
}

func (l *Local) PublicURL(string, string) string { return "" }
func (l *Local) SignedDownloadURL(context.Context, string, string, time.Duration) (string, error) {
	return "", ErrUnsupported
}
func (l *Local) SignedUpload(context.Context, string, string, string, time.Duration) (SignedUpload, error) {
	return SignedUpload{}, ErrUnsupported
}
func (l *Local) Ping(context.Context) error {
	_, err := os.Stat(l.root)
	return err
}
