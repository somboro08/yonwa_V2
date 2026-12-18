package storage

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

// Supabase implémente Provider via l'API REST de Supabase Storage (clé service).
type Supabase struct {
	base       string // https://xxx.supabase.co
	serviceKey string
	hc         *httpc.Client
}

func NewSupabase(baseURL, serviceKey string) *Supabase {
	return &Supabase{base: strings.TrimRight(baseURL, "/"), serviceKey: serviceKey, hc: httpc.New("supabase-storage", 60*time.Second)}
}

func (s *Supabase) Name() string { return "supabase" }

func (s *Supabase) auth() map[string]string {
	return map[string]string{"Authorization": "Bearer " + s.serviceKey, "apikey": s.serviceKey}
}

func escKey(key string) string {
	parts := strings.Split(key, "/")
	for i, p := range parts {
		parts[i] = url.PathEscape(p)
	}
	return strings.Join(parts, "/")
}

func (s *Supabase) objURL(kind, bucket, key string) string {
	u := s.base + "/storage/v1/object/"
	if kind != "" {
		u += kind + "/"
	}
	u += url.PathEscape(bucket)
	if key != "" {
		u += "/" + escKey(key)
	}
	return u
}

func (s *Supabase) fail(op string, resp *httpc.Response, err error) error {
	if resp != nil && resp.Status == http.StatusNotFound {
		return ErrNotFound
	}
	if resp != nil && resp.Status == 400 && strings.Contains(string(resp.Body), "not_found") {
		return ErrNotFound
	}
	if resp != nil {
		return fmt.Errorf("supabase storage %s : statut %d : %s", op, resp.Status, trunc(string(resp.Body)))
	}
	return fmt.Errorf("supabase storage %s : %w", op, err)
}

func trunc(s string) string {
	if len(s) > 200 {
		return s[:200]
	}
	return s
}

func (s *Supabase) Put(ctx context.Context, bucket, key string, data []byte, contentType string, upsert bool) error {
	h := s.auth()
	h["Content-Type"] = contentType
	h["x-upsert"] = fmt.Sprint(upsert)
	h["Cache-Control"] = "max-age=3600"
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodPost, URL: s.objURL("", bucket, key), Header: h, Body: data, Retries: upsert})
	if err != nil || !resp.OK() {
		return s.fail("put", resp, err)
	}
	return nil
}

func (s *Supabase) Get(ctx context.Context, bucket, key string) ([]byte, ObjectInfo, error) {
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodGet, URL: s.objURL("authenticated", bucket, key), Header: s.auth(), Retries: true})
	if err != nil || !resp.OK() {
		return nil, ObjectInfo{}, s.fail("get", resp, err)
	}
	return resp.Body, ObjectInfo{Key: key, Size: int64(len(resp.Body)), ContentType: resp.Header.Get("Content-Type")}, nil
}

func (s *Supabase) Stat(ctx context.Context, bucket, key string) (ObjectInfo, error) {
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodGet, URL: s.objURL("info", bucket, key), Header: s.auth(), Retries: true})
	if err != nil || !resp.OK() {
		return ObjectInfo{}, s.fail("stat", resp, err)
	}
	var info struct {
		Size        int64  `json:"size"`
		ContentType string `json:"content_type"`
		Metadata    struct {
			Size     int64  `json:"size"`
			MimeType string `json:"mimetype"`
		} `json:"metadata"`
	}
	_ = resp.JSON(&info)
	size, ct := info.Size, info.ContentType
	if size == 0 {
		size = info.Metadata.Size
	}
	if ct == "" {
		ct = info.Metadata.MimeType
	}
	return ObjectInfo{Key: key, Size: size, ContentType: ct}, nil
}

func (s *Supabase) Delete(ctx context.Context, bucket string, keys ...string) error {
	if len(keys) == 0 {
		return nil
	}
	b, _ := json.Marshal(map[string]any{"prefixes": keys})
	h := s.auth()
	h["Content-Type"] = "application/json"
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodDelete, URL: s.objURL("", bucket, ""), Header: h, Body: b, Retries: true})
	if err != nil || !resp.OK() {
		return s.fail("delete", resp, err)
	}
	return nil
}

func (s *Supabase) List(ctx context.Context, bucket, prefix string, limit int) ([]ObjectInfo, error) {
	if limit <= 0 || limit > 1000 {
		limit = 100
	}
	resp, err := s.hc.PostJSON(ctx, s.objURL("list", bucket, ""), s.auth(), map[string]any{
		"prefix": prefix, "limit": limit, "offset": 0, "sortBy": map[string]string{"column": "created_at", "order": "desc"}}, true)
	if err != nil || !resp.OK() {
		return nil, s.fail("list", resp, err)
	}
	var rows []struct {
		Name      string `json:"name"`
		UpdatedAt string `json:"updated_at"`
		ID        any    `json:"id"`
		Metadata  *struct {
			Size     int64  `json:"size"`
			MimeType string `json:"mimetype"`
		} `json:"metadata"`
	}
	if err := resp.JSON(&rows); err != nil {
		return nil, err
	}
	out := make([]ObjectInfo, 0, len(rows))
	for _, r := range rows {
		if r.Metadata == nil { // dossier
			continue
		}
		t, _ := time.Parse(time.RFC3339, r.UpdatedAt)
		key := r.Name
		if prefix != "" {
			key = strings.TrimRight(prefix, "/") + "/" + r.Name
		}
		out = append(out, ObjectInfo{Key: key, Size: r.Metadata.Size, ContentType: r.Metadata.MimeType, UpdatedAt: t})
	}
	return out, nil
}

func (s *Supabase) PublicURL(bucket, key string) string { return s.objURL("public", bucket, key) }

func (s *Supabase) SignedDownloadURL(ctx context.Context, bucket, key string, ttl time.Duration) (string, error) {
	resp, err := s.hc.PostJSON(ctx, s.objURL("sign", bucket, key), s.auth(), map[string]any{"expiresIn": int(ttl.Seconds())}, true)
	if err != nil || !resp.OK() {
		return "", s.fail("sign", resp, err)
	}
	var out struct {
		SignedURL string `json:"signedURL"`
	}
	if err := resp.JSON(&out); err != nil || out.SignedURL == "" {
		return "", fmt.Errorf("supabase storage sign : réponse invalide")
	}
	if strings.HasPrefix(out.SignedURL, "http") {
		return out.SignedURL, nil
	}
	return s.base + "/storage/v1" + out.SignedURL, nil
}

func (s *Supabase) SignedUpload(ctx context.Context, bucket, key, contentType string, ttl time.Duration) (SignedUpload, error) {
	resp, err := s.hc.PostJSON(ctx, s.objURL("upload/sign", bucket, key), s.auth(), map[string]any{}, false)
	if err != nil || !resp.OK() {
		return SignedUpload{}, s.fail("sign-upload", resp, err)
	}
	var out struct {
		URL   string `json:"url"`
		Token string `json:"token"`
	}
	if err := resp.JSON(&out); err != nil || out.URL == "" {
		return SignedUpload{}, fmt.Errorf("supabase storage sign-upload : réponse invalide")
	}
	full := out.URL
	if !strings.HasPrefix(full, "http") {
		full = s.base + "/storage/v1" + out.URL
	}
	return SignedUpload{URL: full, Method: http.MethodPut, Headers: map[string]string{"Content-Type": contentType, "x-upsert": "false"}}, nil
}

func (s *Supabase) Ping(ctx context.Context) error {
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodGet, URL: s.base + "/storage/v1/bucket", Header: s.auth()})
	if err != nil || !resp.OK() {
		return s.fail("ping", resp, err)
	}
	return nil
}
