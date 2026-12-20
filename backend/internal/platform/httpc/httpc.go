// Package httpc est le client HTTP sortant commun des adaptateurs : délais
// stricts, taille de réponse bornée, nouvelles tentatives et disjoncteur.
package httpc

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

type Client struct {
	HC        *http.Client
	Retry     resilience.RetryPolicy
	Breaker   *resilience.Breaker
	UserAgent string
	MaxBody   int64
}

// New construit un client pour un fournisseur nommé.
func New(name string, timeout time.Duration) *Client {
	return &Client{
		HC:        &http.Client{Timeout: timeout},
		Retry:     resilience.DefaultRetry,
		Breaker:   resilience.NewBreaker(name, 5, 30*time.Second),
		UserAgent: "yonwa-backend/1.0",
		MaxBody:   8 << 20,
	}
}

type Response struct {
	Status int
	Header http.Header
	Body   []byte
}

func (r *Response) OK() bool { return r.Status >= 200 && r.Status < 300 }

// JSON décode le corps dans v.
func (r *Response) JSON(v any) error { return json.Unmarshal(r.Body, v) }

// StatusError signale un statut rejouable (429/5xx) persistant après les tentatives.
type StatusError struct {
	Status int
	Body   string
}

func (e *StatusError) Error() string { return fmt.Sprintf("statut HTTP %d", e.Status) }

// Request décrit un appel ; Body est relu à chaque tentative.
type Request struct {
	Method  string
	URL     string
	Header  map[string]string
	Body    []byte
	Retries bool // autorise de rejouer (GET, appels idempotents)
}

// Do exécute la requête. Un statut 4xx n'est pas une erreur (la réponse est
// rendue à l'appelant) ; 429/5xx sont rejoués si Retries, puis renvoyés avec
// une erreur *StatusError (la réponse reste disponible).
func (c *Client) Do(ctx context.Context, rq Request) (*Response, error) {
	policy := c.Retry
	if !rq.Retries {
		policy.Attempts = 1
	}
	var last *Response
	err := c.Breaker.Do(ctx, func(ctx context.Context) error {
		return resilience.Retry(ctx, policy, func(ctx context.Context) error {
			resp, err := c.once(ctx, rq)
			if err != nil {
				return err
			}
			last = resp
			if resp.Status == http.StatusTooManyRequests || resp.Status >= 500 {
				return &StatusError{Status: resp.Status, Body: truncate(string(resp.Body), 300)}
			}
			return nil
		})
	})
	return last, err
}

func (c *Client) once(ctx context.Context, rq Request) (*Response, error) {
	var body io.Reader
	if rq.Body != nil {
		body = bytes.NewReader(rq.Body)
	}
	req, err := http.NewRequestWithContext(ctx, rq.Method, rq.URL, body)
	if err != nil {
		return nil, resilience.Permanent{Err: err}
	}
	req.Header.Set("User-Agent", c.UserAgent)
	for k, v := range rq.Header {
		req.Header.Set(k, v)
	}
	res, err := c.HC.Do(req)
	if err != nil {
		return nil, err
	}
	defer res.Body.Close()
	data, err := io.ReadAll(io.LimitReader(res.Body, c.MaxBody+1))
	if err != nil {
		return nil, err
	}
	if int64(len(data)) > c.MaxBody {
		return nil, resilience.Permanent{Err: fmt.Errorf("réponse supérieure à %d octets", c.MaxBody)}
	}
	return &Response{Status: res.StatusCode, Header: res.Header, Body: data}, nil
}

// PostJSON est un raccourci pour les API JSON.
func (c *Client) PostJSON(ctx context.Context, url string, header map[string]string, payload any, retries bool) (*Response, error) {
	b, err := json.Marshal(payload)
	if err != nil {
		return nil, resilience.Permanent{Err: err}
	}
	h := map[string]string{"Content-Type": "application/json", "Accept": "application/json"}
	for k, v := range header {
		h[k] = v
	}
	return c.Do(ctx, Request{Method: http.MethodPost, URL: url, Header: h, Body: b, Retries: retries})
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n] + "…"
}
