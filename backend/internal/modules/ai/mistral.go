package ai

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

// Mistral parle l'API compatible OpenAI (chat/completions) : le même adaptateur
// fonctionne pour tout fournisseur compatible en changeant BaseURL et Model.
type Mistral struct {
	APIKey  string
	Model   string
	BaseURL string
	hc      *httpc.Client
}

func NewMistral(key, model string) *Mistral {
	return &Mistral{APIKey: key, Model: model, BaseURL: "https://api.mistral.ai/v1", hc: httpc.New("mistral", 45*time.Second)}
}

func (m *Mistral) Name() string { return "mistral" }

func (m *Mistral) Chat(ctx context.Context, req ChatRequest, run ToolRunner) (string, error) {
	msgs := []map[string]any{{"role": "system", "content": req.System}}
	for _, t := range req.History {
		role := "user"
		if t.Role == "assistant" {
			role = "assistant"
		}
		msgs = append(msgs, map[string]any{"role": role, "content": t.Content})
	}
	msgs = append(msgs, map[string]any{"role": "user", "content": req.Message})
	var tools []map[string]any
	for _, t := range req.Tools {
		tools = append(tools, map[string]any{"type": "function", "function": map[string]any{
			"name": t.Name, "description": t.Description, "parameters": t.Parameters}})
	}
	for step := 0; step < 4; step++ {
		body := map[string]any{"model": m.Model, "messages": msgs, "max_tokens": req.MaxTokens, "temperature": req.Temperature}
		if len(tools) > 0 {
			body["tools"], body["tool_choice"] = tools, "auto"
		}
		resp, err := m.hc.PostJSON(ctx, m.BaseURL+"/chat/completions", map[string]string{"Authorization": "Bearer " + m.APIKey}, body, false)
		if err != nil {
			if resp != nil {
				return "", classify("mistral", resp.Status, string(resp.Body))
			}
			return "", &ProviderError{Provider: "mistral", Code: CodeDown, Detail: err.Error()}
		}
		if !resp.OK() {
			return "", classify("mistral", resp.Status, string(resp.Body))
		}
		var out struct {
			Choices []struct {
				Message map[string]any `json:"message"`
			} `json:"choices"`
		}
		if err := resp.JSON(&out); err != nil || len(out.Choices) == 0 {
			return "", &ProviderError{Provider: "mistral", Code: CodeEmpty, Detail: "réponse vide"}
		}
		turn := out.Choices[0].Message
		calls, _ := turn["tool_calls"].([]any)
		if len(calls) == 0 {
			return textOf(turn["content"]), nil
		}
		msgs = append(msgs, turn)
		for _, c := range calls {
			call, _ := c.(map[string]any)
			fn, _ := call["function"].(map[string]any)
			name, _ := fn["name"].(string)
			args := map[string]any{}
			if raw, ok := fn["arguments"].(string); ok {
				_ = json.Unmarshal([]byte(raw), &args)
			}
			id, _ := call["id"].(string)
			msgs = append(msgs, map[string]any{"role": "tool", "tool_call_id": id, "content": mustJSON(run(ctx, name, args))})
		}
	}
	return "", &ProviderError{Provider: "mistral", Code: CodeEmpty, Detail: fmt.Sprint("trop d'appels d'outils")}
}
