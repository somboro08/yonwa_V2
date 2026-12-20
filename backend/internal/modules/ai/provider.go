// Package ai : assistant conversationnel derrière une interface de modèle.
// Changer de modèle ou de fournisseur (Mistral, Gemini, OpenAI-compatible...)
// se fait en ajoutant un adaptateur Provider et en l'ajoutant à AI_PROVIDERS ;
// la chaîne bascule automatiquement sur le suivant en cas de panne ou de quota.
package ai

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
)

type Turn struct {
	Role    string `json:"role"` // user | assistant
	Content string `json:"content"`
}

// Tool décrit une fonction que le modèle peut appeler (schéma JSON).
type Tool struct {
	Name        string
	Description string
	Parameters  map[string]any // JSON Schema (types en minuscules)
}

// ToolRunner exécute un appel d'outil demandé par le modèle.
type ToolRunner func(ctx context.Context, name string, args map[string]any) any

type ChatRequest struct {
	System      string
	History     []Turn
	Message     string
	Tools       []Tool
	MaxTokens   int
	Temperature float64
}

type Provider interface {
	Name() string
	Chat(ctx context.Context, req ChatRequest, run ToolRunner) (string, error)
}

// Code d'erreur stable renvoyé au client.
const (
	CodeQuota    = "AI_QUOTA_EXCEEDED"
	CodeKey      = "AI_INVALID_API_KEY"
	CodeModel    = "AI_MODEL_UNAVAILABLE"
	CodeRejected = "AI_PROVIDER_REQUEST_REJECTED"
	CodeEmpty    = "AI_EMPTY_RESPONSE"
	CodeDown     = "AI_PROVIDER_UNAVAILABLE"
)

// ProviderError qualifie l'échec d'un fournisseur (jamais exposé tel quel).
type ProviderError struct {
	Provider string
	Status   int
	Code     string
	Detail   string
}

func (e *ProviderError) Error() string {
	return fmt.Sprintf("%s : %s (HTTP %d) %s", e.Provider, e.Code, e.Status, e.Detail)
}

func classify(provider string, status int, body string) *ProviderError {
	n := strings.ToLower(body)
	code := CodeDown
	switch {
	case status == 429 || status == 402 || strings.Contains(n, "quota") || strings.Contains(n, "rate limit") ||
		strings.Contains(n, "resource_exhausted") || strings.Contains(n, "insufficient_quota"):
		code = CodeQuota
	case status == 401 || status == 403 || strings.Contains(n, "api key not valid") || strings.Contains(n, "api_key_invalid"):
		code = CodeKey
	case status == 404 || strings.Contains(n, "model not found") || strings.Contains(n, "not supported for generatecontent"):
		code = CodeModel
	case status == 400:
		code = CodeRejected
	}
	if len(body) > 300 {
		body = body[:300]
	}
	return &ProviderError{Provider: provider, Status: status, Code: code, Detail: strings.ReplaceAll(body, "\n", " ")}
}

func textOf(v any) string {
	switch t := v.(type) {
	case string:
		return t
	case []any:
		var b strings.Builder
		for _, p := range t {
			switch x := p.(type) {
			case string:
				b.WriteString(x)
			case map[string]any:
				if s, ok := x["text"].(string); ok {
					b.WriteString(s)
				}
			}
		}
		return b.String()
	}
	return ""
}

func mustJSON(v any) string {
	b, _ := json.Marshal(v)
	return string(b)
}
