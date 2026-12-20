// Package apperr définit les erreurs applicatives : chaque erreur porte un
// statut HTTP, un code stable lisible par les clients et un message public.
// Les détails internes (SQL, réponses de fournisseurs) restent dans Err et ne
// sont jamais sérialisés vers le client.
package apperr

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

type Error struct {
	Status     int
	Code       string
	Message    string
	Details    any
	RetryAfter time.Duration
	Err        error // cause interne, jamais exposée
}

func (e *Error) Error() string {
	if e.Err != nil {
		return fmt.Sprintf("%s: %s: %v", e.Code, e.Message, e.Err)
	}
	return fmt.Sprintf("%s: %s", e.Code, e.Message)
}

func (e *Error) Unwrap() error { return e.Err }

// Wrap conserve la cause interne pour les journaux.
func (e *Error) Wrap(err error) *Error {
	c := *e
	c.Err = err
	return &c
}

func New(status int, code, message string) *Error {
	return &Error{Status: status, Code: code, Message: message}
}

func BadRequest(message string) *Error { return New(http.StatusBadRequest, "bad_request", message) }
func Unauthorized(message string) *Error {
	if message == "" {
		message = "Authentification requise."
	}
	return New(http.StatusUnauthorized, "unauthorized", message)
}
func Forbidden(message string) *Error {
	if message == "" {
		message = "Action non autorisée."
	}
	return New(http.StatusForbidden, "forbidden", message)
}
func NotFound(message string) *Error {
	if message == "" {
		message = "Ressource introuvable."
	}
	return New(http.StatusNotFound, "not_found", message)
}
func Conflict(message string) *Error { return New(http.StatusConflict, "conflict", message) }
func Unprocessable(message string) *Error {
	return New(http.StatusUnprocessableEntity, "unprocessable", message)
}
func PayloadTooLarge(message string) *Error {
	return New(http.StatusRequestEntityTooLarge, "payload_too_large", message)
}
func Unavailable(message string) *Error {
	if message == "" {
		message = "Service momentanément indisponible. Réessaie dans un instant."
	}
	return New(http.StatusServiceUnavailable, "unavailable", message)
}
func BadGateway(message string) *Error {
	if message == "" {
		message = "Un service externe n'a pas répondu correctement."
	}
	return New(http.StatusBadGateway, "bad_gateway", message)
}
func NotConfigured(what string) *Error {
	return New(http.StatusServiceUnavailable, "not_configured", what+" n'est pas configuré.")
}
func Internal(err error) *Error {
	return (&Error{Status: http.StatusInternalServerError, Code: "internal",
		Message: "Une erreur interne est survenue."}).Wrap(err)
}
func TooManyRequests(retryAfter time.Duration) *Error {
	e := New(http.StatusTooManyRequests, "rate_limited", "Trop de requêtes. Réessaie dans un instant.")
	e.RetryAfter = retryAfter
	return e
}

// Validation regroupe les erreurs de champs.
func Validation(fields map[string]string) *Error {
	e := New(http.StatusBadRequest, "validation_failed", "Certaines informations sont invalides.")
	e.Details = fields
	return e
}

// From convertit n'importe quelle erreur en *Error sûre pour le client.
func From(err error) *Error {
	if err == nil {
		return nil
	}
	var ae *Error
	if errors.As(err, &ae) {
		return ae
	}
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		return NotFound("").Wrap(err)
	case errors.Is(err, context.DeadlineExceeded):
		return New(http.StatusGatewayTimeout, "timeout", "Le service a mis trop de temps à répondre.").Wrap(err)
	case errors.Is(err, context.Canceled):
		return New(499, "client_closed_request", "Requête annulée.").Wrap(err)
	}
	var syn *json.SyntaxError
	var typ *json.UnmarshalTypeError
	if errors.As(err, &syn) || errors.As(err, &typ) {
		return BadRequest("Corps de requête JSON invalide.").Wrap(err)
	}
	var pg *pgconn.PgError
	if errors.As(err, &pg) {
		return fromPG(pg)
	}
	var mbe *http.MaxBytesError
	if errors.As(err, &mbe) {
		return PayloadTooLarge("Requête trop volumineuse.").Wrap(err)
	}
	return Internal(err)
}

// fromPG traduit les erreurs PostgreSQL. Les "raise exception" applicatifs
// (SQLSTATE P0001) portent un message français destiné à l'utilisateur ; toutes
// les autres erreurs SQL restent opaques côté client.
func fromPG(pg *pgconn.PgError) *Error {
	switch pg.Code {
	case "P0001":
		return Conflict(strings.TrimSpace(pg.Message)).Wrap(pg)
	case "23505":
		return Conflict("Cet élément existe déjà.").Wrap(pg)
	case "23503":
		return BadRequest("Référence invalide.").Wrap(pg)
	case "23502", "23514", "22P02", "22001", "22003", "22007", "22008":
		return BadRequest("Valeur invalide.").Wrap(pg)
	case "42501":
		return Forbidden("").Wrap(pg)
	case "40001", "40P01", "55P03", "57014":
		return Unavailable("").Wrap(pg)
	case "53300", "08000", "08003", "08006", "57P01":
		return Unavailable("").Wrap(pg)
	}
	return Internal(pg)
}

// IsTransientPG indique si la transaction peut être rejouée sans risque.
func IsTransientPG(err error) bool {
	var pg *pgconn.PgError
	if errors.As(err, &pg) {
		return pg.Code == "40001" || pg.Code == "40P01"
	}
	return false
}
