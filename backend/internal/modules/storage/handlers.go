package storage

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"mime"
	"net/http"
	"path"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/audit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

type Handlers struct {
	M     *Manager
	DB    *db.DB
	Audit *audit.Logger
}

var extByMime = map[string]string{
	"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "image/gif": ".gif",
	"application/pdf": ".pdf", "video/mp4": ".mp4", "video/webm": ".webm",
	"audio/mpeg": ".mp3", "audio/mp4": ".m4a", "audio/wav": ".wav", "audio/ogg": ".ogg", "audio/webm": ".webm",
}

// Routes : /storage/... (à monter derrière l'authentification).
func (h *Handlers) Routes(r *httpx.Router, upload ...httpx.Middleware) {
	r.POST("/storage/{bucket}/upload", h.upload, upload...)
	r.POST("/storage/{bucket}/uploads", h.createIntent)
	r.POST("/storage/{bucket}/uploads/{id}/complete", h.completeIntent)
	r.GET("/storage/{bucket}/sign", h.sign)
	r.GET("/storage/{bucket}/object", h.download)
	r.DELETE("/storage/{bucket}/object", h.remove)
}

func (h *Handlers) newKey(userID, mimeType string) string {
	return userID + "/" + uuid.NewString() + extByMime[mimeType]
}

// sniff détermine le vrai type d'après le contenu, jamais d'après l'en-tête déclaré.
func sniff(data []byte) string {
	n := len(data)
	if n > 512 {
		n = 512
	}
	t := http.DetectContentType(data[:n])
	if i := strings.Index(t, ";"); i >= 0 {
		t = t[:i]
	}
	switch {
	case t == "application/octet-stream" && len(data) > 12 && string(data[4:8]) == "ftyp":
		if string(data[8:12]) == "M4A " {
			return "audio/mp4"
		}
		return "video/mp4"
	case t == "video/mp4" && len(data) > 12 && string(data[8:12]) == "M4A ":
		return "audio/mp4"
	case t == "text/plain" || t == "text/html" || t == "text/xml":
		return t
	}
	return t
}

func (h *Handlers) upload(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	pol, err := h.M.Policy(r.PathValue("bucket"))
	if err != nil {
		return err
	}
	if err := pol.CanWrite(p); err != nil {
		return err
	}
	limit := pol.MaxBytes
	if limit > 30<<20 {
		return apperr.BadRequest("Ce bucket n'accepte que l'envoi direct (POST …/uploads).")
	}
	r.Body = http.MaxBytesReader(w, r.Body, limit+(64<<10))

	var data []byte
	name := r.Header.Get("X-File-Name")
	if mt, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type")); mt == "multipart/form-data" {
		mr, err := r.MultipartReader()
		if err != nil {
			return apperr.BadRequest("Formulaire multipart invalide.")
		}
		for {
			part, err := mr.NextPart()
			if err == io.EOF {
				break
			}
			if err != nil {
				return apperr.BadRequest("Formulaire multipart invalide.")
			}
			if part.FormName() != "file" {
				continue
			}
			name = part.FileName()
			data, err = io.ReadAll(io.LimitReader(part, limit+1))
			if err != nil {
				return err
			}
			break
		}
	} else {
		data, err = io.ReadAll(io.LimitReader(r.Body, limit+1))
		if err != nil {
			return err
		}
	}
	if len(data) == 0 {
		return apperr.BadRequest("Fichier manquant ou vide.")
	}
	if int64(len(data)) > limit {
		return apperr.PayloadTooLarge(fmt.Sprintf("Fichier trop volumineux (max %d Mo).", limit>>20))
	}
	detected := sniff(data)
	if !pol.allows(detected) {
		return apperr.New(http.StatusUnsupportedMediaType, "unsupported_media_type", "Type de fichier non autorisé.")
	}
	key := h.newKey(p.UserID, detected)
	if err := h.M.Provider(pol.Bucket).Put(r.Context(), pol.Bucket, key, data, detected, false); err != nil {
		return apperr.BadGateway("Le stockage est momentanément indisponible.").Wrap(err)
	}
	out := map[string]any{"bucket": pol.Bucket, "path": key, "size": len(data), "content_type": detected, "name": path.Base(name)}
	if pol.Public {
		out["url"] = h.M.PublicURL(pol.Bucket, key)
	}
	return httpx.JSON(w, http.StatusCreated, out)
}

func (h *Handlers) createIntent(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	pol, err := h.M.Policy(r.PathValue("bucket"))
	if err != nil {
		return err
	}
	if err := pol.CanWrite(p); err != nil {
		return err
	}
	var in struct {
		ContentType string `json:"content_type"`
		Size        int64  `json:"size"`
		Purpose     string `json:"purpose"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Check(pol.allows(in.ContentType), "content_type", "Type de fichier non autorisé.")
	v.Check(in.Size > 0 && in.Size <= pol.MaxBytes, "size", fmt.Sprintf("Entre 1 octet et %d Mo.", pol.MaxBytes>>20))
	if err := v.Err(); err != nil {
		return err
	}
	if !pol.DirectUpload {
		return apperr.BadRequest("Utilise l'envoi via l'API pour ce bucket.")
	}
	key := h.newKey(p.UserID, in.ContentType)
	ttl := 15 * time.Minute
	signed, err := h.M.Provider(pol.Bucket).SignedUpload(r.Context(), pol.Bucket, key, in.ContentType, ttl)
	if err != nil {
		if err == ErrUnsupported {
			return apperr.BadRequest("L'envoi direct n'est pas disponible : utilise l'envoi via l'API.")
		}
		return apperr.BadGateway("Le stockage est momentanément indisponible.").Wrap(err)
	}
	var id string
	err = h.DB.Service().QueryRow(r.Context(), `insert into public.api_upload_intents
		(user_id, bucket, object_path, mime_type, max_bytes, purpose, expires_at)
		values ($1::uuid, $2, $3, $4, $5, $6, now() + $7::interval) returning id::text`,
		p.UserID, pol.Bucket, key, in.ContentType, in.Size, in.Purpose, fmt.Sprintf("%d seconds", int(ttl.Seconds()))).Scan(&id)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusCreated, map[string]any{"id": id, "path": key, "upload": signed,
		"expires_at": time.Now().Add(ttl).UTC()})
}

func (h *Handlers) completeIntent(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var bucket, key, mimeType, status string
	var maxBytes int64
	var expired bool
	err = h.DB.Service().QueryRow(r.Context(), `select bucket, object_path, mime_type, max_bytes, status, expires_at < now()
		from public.api_upload_intents where id = $1::uuid and user_id = $2::uuid and bucket = $3`, id, p.UserID, r.PathValue("bucket")).
		Scan(&bucket, &key, &mimeType, &maxBytes, &status, &expired)
	if err != nil {
		return apperr.NotFound("Envoi introuvable.")
	}
	if status == "completed" {
		return h.completed(w, bucket, key, mimeType, 0)
	}
	if status != "pending" || expired {
		return apperr.Conflict("Cet envoi a expiré.")
	}
	prov := h.M.Provider(bucket)
	info, err := prov.Stat(r.Context(), bucket, key)
	if err == ErrNotFound {
		return apperr.Conflict("Le fichier n'a pas encore été reçu.")
	}
	if err != nil {
		return apperr.BadGateway("").Wrap(err)
	}
	ct := strings.ToLower(strings.SplitN(info.ContentType, ";", 2)[0])
	if info.Size <= 0 || info.Size > maxBytes || (ct != "" && ct != mimeType) {
		_ = prov.Delete(context.WithoutCancel(r.Context()), bucket, key)
		_, _ = h.DB.Service().Exec(r.Context(), "update public.api_upload_intents set status='rejected' where id=$1::uuid", id)
		return apperr.Unprocessable("Le fichier reçu ne correspond pas à la demande (taille ou type).")
	}
	if _, err := h.DB.Service().Exec(r.Context(), `update public.api_upload_intents
		set status='completed', size_bytes=$2, completed_at=now() where id=$1::uuid`, id, info.Size); err != nil {
		return err
	}
	h.Audit.Record(r, "storage.upload_completed", "object", bucket+"/"+key, map[string]any{"size": info.Size})
	return h.completed(w, bucket, key, mimeType, info.Size)
}

func (h *Handlers) completed(w http.ResponseWriter, bucket, key, mimeType string, size int64) error {
	out := map[string]any{"bucket": bucket, "path": key, "content_type": mimeType, "size": size}
	if pol, err := h.M.Policy(bucket); err == nil && pol.Public {
		out["url"] = h.M.PublicURL(bucket, key)
	}
	return httpx.JSON(w, http.StatusOK, out)
}

// authorizeRead : propriétaire (préfixe uid/), administrateur, ou règle du bucket.
func (h *Handlers) authorizeRead(ctx context.Context, pol Policy, p *httpx.Principal, key string) error {
	if key == "" || strings.Contains(key, "..") {
		return apperr.BadRequest("Chemin invalide.")
	}
	if pol.Public || p.IsAdmin || strings.HasPrefix(key, p.UserID+"/") {
		return nil
	}
	if pol.CanRead != nil {
		ok, err := pol.CanRead(ctx, h.DB, p.UserID, key)
		if err != nil {
			return err
		}
		if ok {
			return nil
		}
	}
	return apperr.Forbidden("Accès à ce fichier refusé.")
}

func (h *Handlers) sign(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	pol, err := h.M.Policy(r.PathValue("bucket"))
	if err != nil {
		return err
	}
	key := r.URL.Query().Get("path")
	if err := h.authorizeRead(r.Context(), pol, p, key); err != nil {
		return err
	}
	if pol.Public {
		return httpx.JSON(w, http.StatusOK, map[string]any{"url": h.M.PublicURL(pol.Bucket, key)})
	}
	u, err := h.M.Provider(pol.Bucket).SignedDownloadURL(r.Context(), pol.Bucket, key, SignedTTL)
	if err == ErrUnsupported {
		// pas d'URL signée possible : le client passe par le téléchargement via l'API
		return httpx.JSON(w, http.StatusOK, map[string]any{"url": "/v1/storage/" + pol.Bucket + "/object?path=" + key, "requires_auth": true})
	}
	if err != nil {
		return apperr.BadGateway("").Wrap(err)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"url": u, "expires_in": int(SignedTTL.Seconds())})
}

func (h *Handlers) download(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	pol, err := h.M.Policy(r.PathValue("bucket"))
	if err != nil {
		return err
	}
	key := r.URL.Query().Get("path")
	if err := h.authorizeRead(r.Context(), pol, p, key); err != nil {
		return err
	}
	data, info, err := h.M.Provider(pol.Bucket).Get(r.Context(), pol.Bucket, key)
	if err == ErrNotFound {
		return apperr.NotFound("Fichier introuvable.")
	}
	if err != nil {
		return apperr.BadGateway("").Wrap(err)
	}
	ct := strings.SplitN(info.ContentType, ";", 2)[0]
	if !pol.allows(ct) {
		ct = "application/octet-stream"
	}
	w.Header().Set("Content-Type", ct)
	w.Header().Set("Content-Disposition", "inline; filename=\""+path.Base(key)+"\"")
	w.Header().Set("Cache-Control", "private, max-age=300")
	http.ServeContent(w, r, path.Base(key), time.Time{}, bytes.NewReader(data))
	return nil
}

func (h *Handlers) remove(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	pol, err := h.M.Policy(r.PathValue("bucket"))
	if err != nil {
		return err
	}
	key := r.URL.Query().Get("path")
	if key == "" || strings.Contains(key, "..") {
		return apperr.BadRequest("Chemin invalide.")
	}
	if !p.IsAdmin && !strings.HasPrefix(key, p.UserID+"/") {
		return apperr.Forbidden("Tu ne peux supprimer que tes propres fichiers.")
	}
	if err := h.M.Provider(pol.Bucket).Delete(r.Context(), pol.Bucket, key); err != nil {
		return apperr.BadGateway("").Wrap(err)
	}
	h.Audit.Record(r, "storage.delete", "object", pol.Bucket+"/"+key, nil)
	return httpx.NoContent(w)
}
