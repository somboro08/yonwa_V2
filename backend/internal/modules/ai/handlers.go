package ai

import (
	"net/http"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

type Handlers struct {
	Griot   *Griot
	Voice   VoiceProvider // peut être nil
	DB      *db.DB
	Guard   *auth.Guard
	Limiter ratelimit.Limiter
	IP      *httpx.ClientIP
}

var ruleAI = ratelimit.Rule{Name: "ai_user", Limit: 15, Window: time.Minute, FailClosed: true}

func (h *Handlers) Routes(r *httpx.Router) {
	authed := h.Guard.Authenticate(false)
	lim := httpx.RateLimit(h.Limiter, ruleAI, httpx.ByUser(h.IP))
	r.POST("/ai/griot", h.ask, authed, lim)
	r.GET("/ai/history", h.history, authed)
	r.DELETE("/ai/history", h.clearHistory, authed)
	r.POST("/voice/token", h.voice, authed, lim)
}

func (h *Handlers) ask(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	var in AskInput
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	reply, err := h.Griot.Ask(r.Context(), p, in)
	if err != nil {
		return err
	}
	// Historique persistant (meilleur effort : ne fait pas échouer la réponse).
	var expID any
	if httpx.IsUUID(in.ExperienceID) {
		expID = in.ExperienceID
	}
	_, _ = h.DB.Service().Exec(r.Context(), `insert into public.chat_messages(user_id, role, content, experience_id) values
		($1::uuid, 'user', $2, $4::uuid), ($1::uuid, 'assistant', $3, $4::uuid)`, p.UserID, in.Message, reply.Message, expID)
	return httpx.JSON(w, http.StatusOK, reply)
}

func (h *Handlers) history(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	limit, offset := httpx.Page(r, 100, 500)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select id, role, content, experience_id, timestamp from public.chat_messages
		where user_id = $1::uuid order by timestamp asc limit $2 offset $3`, p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) clearHistory(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	if _, err := h.DB.Service().Exec(r.Context(), "delete from public.chat_messages where user_id=$1::uuid", p.UserID); err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) voice(w http.ResponseWriter, r *http.Request) error {
	if h.Voice == nil {
		return apperr.NotConfigured("Le service vocal")
	}
	tok, ttl, err := h.Voice.Token(r.Context())
	if err != nil {
		return apperr.BadGateway("Le service vocal est indisponible.").Wrap(err)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"access_token": tok, "expires_in": ttl, "provider": h.Voice.Name()})
}
