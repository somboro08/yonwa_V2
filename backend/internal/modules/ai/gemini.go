package ai

import (
	"context"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

type Gemini struct {
	APIKey  string
	Model   string
	BaseURL string
	hc      *httpc.Client
}

func NewGemini(key, model string) *Gemini {
	return &Gemini{APIKey: key, Model: model, BaseURL: "https://generativelanguage.googleapis.com/v1beta", hc: httpc.New("gemini", 45*time.Second)}
}

func (g *Gemini) Name() string { return "gemini" }

// upperTypes convertit un JSON Schema ("object") vers l'énumération Gemini ("OBJECT").
func upperTypes(v any) any {
	switch t := v.(type) {
	case map[string]any:
		out := make(map[string]any, len(t))
		for k, val := range t {
			if k == "type" {
				if s, ok := val.(string); ok {
					out[k] = strings.ToUpper(s)
					continue
				}
			}
			out[k] = upperTypes(val)
		}
		return out
	case []any:
		out := make([]any, len(t))
		for i := range t {
			out[i] = upperTypes(t[i])
		}
		return out
	}
	return v
}

func (g *Gemini) Chat(ctx context.Context, req ChatRequest, run ToolRunner) (string, error) {
	var contents []map[string]any
	for _, t := range req.History {
		role := "user"
		if t.Role == "assistant" {
			role = "model"
		}
		contents = append(contents, map[string]any{"role": role, "parts": []map[string]any{{"text": t.Content}}})
	}
	contents = append(contents, map[string]any{"role": "user", "parts": []map[string]any{{"text": req.Message}}})
	var decls []map[string]any
	for _, t := range req.Tools {
		decls = append(decls, map[string]any{"name": t.Name, "description": t.Description, "parameters": upperTypes(t.Parameters)})
	}
	for step := 0; step < 4; step++ {
		body := map[string]any{
			"systemInstruction": map[string]any{"parts": []map[string]any{{"text": req.System}}},
			"contents":          contents,
			"generationConfig":  map[string]any{"maxOutputTokens": req.MaxTokens, "temperature": req.Temperature},
		}
		if len(decls) > 0 {
			body["tools"] = []map[string]any{{"functionDeclarations": decls}}
		}
		resp, err := g.hc.PostJSON(ctx, g.BaseURL+"/models/"+g.Model+":generateContent", map[string]string{"x-goog-api-key": g.APIKey}, body, false)
		if err != nil {
			if resp != nil {
				return "", classify("gemini", resp.Status, string(resp.Body))
			}
			return "", &ProviderError{Provider: "gemini", Code: CodeDown, Detail: err.Error()}
		}
		if !resp.OK() {
			return "", classify("gemini", resp.Status, string(resp.Body))
		}
		var out struct {
			Candidates []struct {
				Content map[string]any `json:"content"`
			} `json:"candidates"`
			PromptFeedback struct {
				BlockReason string `json:"blockReason"`
			} `json:"promptFeedback"`
		}
		if err := resp.JSON(&out); err != nil || len(out.Candidates) == 0 {
			return "", &ProviderError{Provider: "gemini", Code: CodeEmpty, Detail: out.PromptFeedback.BlockReason}
		}
		content := out.Candidates[0].Content
		parts, _ := content["parts"].([]any)
		var calls []map[string]any
		for _, p := range parts {
			if pm, ok := p.(map[string]any); ok {
				if fc, ok := pm["functionCall"].(map[string]any); ok {
					calls = append(calls, fc)
				}
			}
		}
		if len(calls) == 0 {
			return textOf(parts), nil
		}
		contents = append(contents, content)
		var responses []map[string]any
		for _, fc := range calls {
			name, _ := fc["name"].(string)
			args, _ := fc["args"].(map[string]any)
			fr := map[string]any{"name": name, "response": run(ctx, name, args)}
			if id, ok := fc["id"].(string); ok && id != "" {
				fr["id"] = id
			}
			responses = append(responses, map[string]any{"functionResponse": fr})
		}
		contents = append(contents, map[string]any{"role": "user", "parts": responses})
	}
	return "", &ProviderError{Provider: "gemini", Code: CodeEmpty, Detail: "trop d'appels d'outils"}
}
