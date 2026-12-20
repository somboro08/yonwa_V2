package storage

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/xml"
	"fmt"
	"net/http"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

type S3Options struct {
	Endpoint     string // https://s3.eu-west-1.amazonaws.com, https://<id>.r2.cloudflarestorage.com, MinIO...
	Region       string
	AccessKeyID  string
	SecretKey    string
	PathStyle    bool
	PublicBase   string
	BucketPrefix string
}

// S3 est un adaptateur S3-compatible (AWS S3, Cloudflare R2, MinIO, Scaleway...)
// avec signature AWS SigV4 implémentée sans dépendance.
type S3 struct {
	o   S3Options
	u   *url.URL
	hc  *httpc.Client
	now func() time.Time
}

func NewS3(o S3Options) (*S3, error) {
	u, err := url.Parse(o.Endpoint)
	if err != nil || u.Host == "" || (u.Scheme != "https" && u.Scheme != "http") {
		return nil, fmt.Errorf("S3_ENDPOINT invalide")
	}
	if o.AccessKeyID == "" || o.SecretKey == "" {
		return nil, fmt.Errorf("identifiants S3 manquants")
	}
	if o.Region == "" {
		o.Region = "auto"
	}
	return &S3{o: o, u: u, hc: httpc.New("s3", 60*time.Second), now: time.Now}, nil
}

func (s *S3) Name() string { return "s3" }

func (s *S3) bucketName(b string) string {
	return s.o.BucketPrefix + strings.ReplaceAll(b, "_", "-")
}

// target renvoie hôte et chemin (déjà encodé) pour un objet.
func (s *S3) target(bucket, key string) (host, path string) {
	b := s.bucketName(bucket)
	if s.o.PathStyle {
		path = "/" + b
		host = s.u.Host
	} else {
		host = b + "." + s.u.Host
		path = ""
	}
	if key != "" {
		path += "/" + escKey(key)
	}
	if path == "" {
		path = "/"
	}
	return
}

func (s *S3) PublicURL(bucket, key string) string {
	if s.o.PublicBase == "" {
		return ""
	}
	return s.o.PublicBase + "/" + s.bucketName(bucket) + "/" + escKey(key)
}

// ---------------------------------------------------------------------------
// SigV4

func hmacSHA256(key []byte, data string) []byte {
	h := hmac.New(sha256.New, key)
	h.Write([]byte(data))
	return h.Sum(nil)
}

func sha256Hex(b []byte) string {
	sum := sha256.Sum256(b)
	return hex.EncodeToString(sum[:])
}

// awsEscape : encodage RFC 3986 attendu par SigV4 (pas de '+', '/' encodé sauf si keepSlash).
func awsEscape(s string, keepSlash bool) string {
	var b strings.Builder
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c >= 'A' && c <= 'Z', c >= 'a' && c <= 'z', c >= '0' && c <= '9', c == '-', c == '_', c == '.', c == '~':
			b.WriteByte(c)
		case c == '/' && keepSlash:
			b.WriteByte(c)
		default:
			fmt.Fprintf(&b, "%%%02X", c)
		}
	}
	return b.String()
}

func canonicalQuery(q map[string]string) string {
	keys := make([]string, 0, len(q))
	for k := range q {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	parts := make([]string, len(keys))
	for i, k := range keys {
		parts[i] = awsEscape(k, false) + "=" + awsEscape(q[k], false)
	}
	return strings.Join(parts, "&")
}

func (s *S3) signingKey(date string) []byte {
	k := hmacSHA256([]byte("AWS4"+s.o.SecretKey), date)
	k = hmacSHA256(k, s.o.Region)
	k = hmacSHA256(k, "s3")
	return hmacSHA256(k, "aws4_request")
}

// presign construit une URL signée (paramètres dans la query string).
func (s *S3) presign(method, host, path string, extra map[string]string, ttl time.Duration, at time.Time) string {
	at = at.UTC()
	date := at.Format("20060102")
	stamp := at.Format("20060102T150405Z")
	scope := date + "/" + s.o.Region + "/s3/aws4_request"
	q := map[string]string{
		"X-Amz-Algorithm":     "AWS4-HMAC-SHA256",
		"X-Amz-Credential":    s.o.AccessKeyID + "/" + scope,
		"X-Amz-Date":          stamp,
		"X-Amz-Expires":       strconv.Itoa(int(ttl.Seconds())),
		"X-Amz-SignedHeaders": "host",
	}
	for k, v := range extra {
		q[k] = v
	}
	canonical := strings.Join([]string{method, path, canonicalQuery(q), "host:" + host + "\n", "host", "UNSIGNED-PAYLOAD"}, "\n")
	toSign := "AWS4-HMAC-SHA256\n" + stamp + "\n" + scope + "\n" + sha256Hex([]byte(canonical))
	sig := hex.EncodeToString(hmacSHA256(s.signingKey(date), toSign))
	return s.u.Scheme + "://" + host + path + "?" + canonicalQuery(q) + "&X-Amz-Signature=" + sig
}

// signHeaders ajoute Authorization & co. pour un appel direct.
func (s *S3) signHeaders(method, host, path string, query map[string]string, payload []byte, extraHeaders map[string]string) map[string]string {
	at := s.now().UTC()
	date := at.Format("20060102")
	stamp := at.Format("20060102T150405Z")
	scope := date + "/" + s.o.Region + "/s3/aws4_request"
	payloadHash := sha256Hex(payload)

	headers := map[string]string{"host": host, "x-amz-content-sha256": payloadHash, "x-amz-date": stamp}
	for k, v := range extraHeaders {
		headers[strings.ToLower(k)] = strings.TrimSpace(v)
	}
	names := make([]string, 0, len(headers))
	for k := range headers {
		names = append(names, k)
	}
	sort.Strings(names)
	var ch strings.Builder
	for _, k := range names {
		ch.WriteString(k + ":" + headers[k] + "\n")
	}
	signed := strings.Join(names, ";")
	canonical := strings.Join([]string{method, path, canonicalQuery(query), ch.String(), signed, payloadHash}, "\n")
	toSign := "AWS4-HMAC-SHA256\n" + stamp + "\n" + scope + "\n" + sha256Hex([]byte(canonical))
	sig := hex.EncodeToString(hmacSHA256(s.signingKey(date), toSign))

	out := map[string]string{
		"x-amz-content-sha256": payloadHash,
		"x-amz-date":           stamp,
		"Authorization": fmt.Sprintf("AWS4-HMAC-SHA256 Credential=%s/%s, SignedHeaders=%s, Signature=%s",
			s.o.AccessKeyID, scope, signed, sig),
	}
	for k, v := range extraHeaders {
		out[k] = v
	}
	return out
}

func (s *S3) call(ctx context.Context, method, bucket, key string, query map[string]string, body []byte, hdr map[string]string, retries bool) (*httpc.Response, error) {
	host, path := s.target(bucket, key)
	h := s.signHeaders(method, host, path, query, body, hdr)
	u := s.u.Scheme + "://" + host + path
	if len(query) > 0 {
		u += "?" + canonicalQuery(query)
	}
	return s.hc.Do(ctx, httpc.Request{Method: method, URL: u, Header: h, Body: body, Retries: retries})
}

func (s *S3) fail(op string, resp *httpc.Response, err error) error {
	if resp != nil && resp.Status == http.StatusNotFound {
		return ErrNotFound
	}
	if resp != nil {
		return fmt.Errorf("s3 %s : statut %d : %s", op, resp.Status, trunc(string(resp.Body)))
	}
	return fmt.Errorf("s3 %s : %w", op, err)
}

// ---------------------------------------------------------------------------

func (s *S3) Put(ctx context.Context, bucket, key string, data []byte, contentType string, upsert bool) error {
	h := map[string]string{"Content-Type": contentType}
	if !upsert {
		h["If-None-Match"] = "*"
	}
	resp, err := s.call(ctx, http.MethodPut, bucket, key, nil, data, h, true)
	if err != nil || !resp.OK() {
		return s.fail("put", resp, err)
	}
	return nil
}

func (s *S3) Get(ctx context.Context, bucket, key string) ([]byte, ObjectInfo, error) {
	resp, err := s.call(ctx, http.MethodGet, bucket, key, nil, nil, nil, true)
	if err != nil || !resp.OK() {
		return nil, ObjectInfo{}, s.fail("get", resp, err)
	}
	return resp.Body, ObjectInfo{Key: key, Size: int64(len(resp.Body)), ContentType: resp.Header.Get("Content-Type")}, nil
}

func (s *S3) Stat(ctx context.Context, bucket, key string) (ObjectInfo, error) {
	resp, err := s.call(ctx, http.MethodHead, bucket, key, nil, nil, nil, true)
	if err != nil || !resp.OK() {
		return ObjectInfo{}, s.fail("stat", resp, err)
	}
	size, _ := strconv.ParseInt(resp.Header.Get("Content-Length"), 10, 64)
	t, _ := http.ParseTime(resp.Header.Get("Last-Modified"))
	return ObjectInfo{Key: key, Size: size, ContentType: resp.Header.Get("Content-Type"), UpdatedAt: t}, nil
}

func (s *S3) Delete(ctx context.Context, bucket string, keys ...string) error {
	for _, k := range keys {
		resp, err := s.call(ctx, http.MethodDelete, bucket, k, nil, nil, nil, true)
		if err != nil || (!resp.OK() && resp.Status != http.StatusNotFound) {
			return s.fail("delete", resp, err)
		}
	}
	return nil
}

func (s *S3) List(ctx context.Context, bucket, prefix string, limit int) ([]ObjectInfo, error) {
	if limit <= 0 || limit > 1000 {
		limit = 100
	}
	q := map[string]string{"list-type": "2", "max-keys": strconv.Itoa(limit)}
	if prefix != "" {
		q["prefix"] = prefix
	}
	resp, err := s.call(ctx, http.MethodGet, bucket, "", q, nil, nil, true)
	if err != nil || !resp.OK() {
		return nil, s.fail("list", resp, err)
	}
	var doc struct {
		Contents []struct {
			Key          string `xml:"Key"`
			Size         int64  `xml:"Size"`
			LastModified string `xml:"LastModified"`
		} `xml:"Contents"`
	}
	if err := xml.Unmarshal(resp.Body, &doc); err != nil {
		return nil, fmt.Errorf("s3 list : XML invalide : %w", err)
	}
	out := make([]ObjectInfo, 0, len(doc.Contents))
	for _, c := range doc.Contents {
		t, _ := time.Parse(time.RFC3339, c.LastModified)
		out = append(out, ObjectInfo{Key: c.Key, Size: c.Size, UpdatedAt: t})
	}
	return out, nil
}

func (s *S3) SignedDownloadURL(_ context.Context, bucket, key string, ttl time.Duration) (string, error) {
	host, path := s.target(bucket, key)
	return s.presign(http.MethodGet, host, path, nil, ttl, s.now()), nil
}

func (s *S3) SignedUpload(_ context.Context, bucket, key, contentType string, ttl time.Duration) (SignedUpload, error) {
	host, path := s.target(bucket, key)
	return SignedUpload{URL: s.presign(http.MethodPut, host, path, nil, ttl, s.now()), Method: http.MethodPut,
		Headers: map[string]string{"Content-Type": contentType}}, nil
}

func (s *S3) Ping(ctx context.Context) error {
	resp, err := s.hc.Do(ctx, httpc.Request{Method: http.MethodHead, URL: s.u.String()})
	if err != nil {
		return err
	}
	if resp.Status >= 500 {
		return fmt.Errorf("s3 ping : statut %d", resp.Status)
	}
	return nil
}
