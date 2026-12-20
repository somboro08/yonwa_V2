// Package seal regroupe la cryptographie applicative :
//   - chiffrement AES-256-GCM avec trousseau de clés (rotation par identifiant) ;
//   - jetons signés HMAC-SHA256 à durée courte et à audience restreinte
//     (autorisations d'upload, liens privés, tickets de flux SSE...) ;
//   - utilitaires de jetons aléatoires et de comparaisons à temps constant.
package seal

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"
)

// Keyring contient des clés de 32 octets identifiées par un kid. La première
// clé déclarée est la clé active (chiffrement/signature) ; les autres restent
// valides pour déchiffrer/vérifier le temps d'une rotation.
type Keyring struct {
	active string
	keys   map[string][]byte
}

// ParseKeyring lit "kid1:base64,kid2:base64" (base64 standard ou URL, 32 octets).
func ParseKeyring(spec string) (*Keyring, error) {
	kr := &Keyring{keys: map[string][]byte{}}
	for _, item := range strings.Split(spec, ",") {
		item = strings.TrimSpace(item)
		if item == "" {
			continue
		}
		kid, b64, ok := strings.Cut(item, ":")
		if !ok || kid == "" || strings.ContainsAny(kid, ".: ") {
			return nil, fmt.Errorf("clé invalide %q : format attendu kid:base64", item)
		}
		raw, err := decodeB64(b64)
		if err != nil {
			return nil, fmt.Errorf("clé %q : base64 invalide", kid)
		}
		if len(raw) != 32 {
			return nil, fmt.Errorf("clé %q : %d octets au lieu de 32", kid, len(raw))
		}
		if _, dup := kr.keys[kid]; dup {
			return nil, fmt.Errorf("clé %q déclarée deux fois", kid)
		}
		kr.keys[kid] = raw
		if kr.active == "" {
			kr.active = kid
		}
	}
	if kr.active == "" {
		return nil, errors.New("aucune clé fournie")
	}
	return kr, nil
}

func decodeB64(s string) ([]byte, error) {
	s = strings.TrimSpace(s)
	for _, enc := range []*base64.Encoding{base64.StdEncoding, base64.RawStdEncoding, base64.URLEncoding, base64.RawURLEncoding} {
		if b, err := enc.DecodeString(s); err == nil {
			return b, nil
		}
	}
	return nil, errors.New("base64 invalide")
}

// NewKeyringForTest crée un trousseau déterministe (tests).
func NewKeyringForTest(kid string, key [32]byte) *Keyring {
	return &Keyring{active: kid, keys: map[string][]byte{kid: key[:]}}
}

func (k *Keyring) ActiveKID() string { return k.active }

// GenerateKey renvoie une clé aléatoire de 32 octets encodée en base64.
func GenerateKey() string {
	b := make([]byte, 32)
	_, _ = rand.Read(b)
	return base64.StdEncoding.EncodeToString(b)
}

const encPrefix = "enc:v1:"

// Encrypt chiffre en AES-256-GCM. aad lie le chiffré à son contexte (table,
// colonne, identifiant) : un chiffré copié ailleurs ne se déchiffre pas.
func (k *Keyring) Encrypt(plaintext string, aad string) (string, error) {
	gcm, err := k.gcm(k.active)
	if err != nil {
		return "", err
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return "", err
	}
	sealed := gcm.Seal(nonce, nonce, []byte(plaintext), []byte(aad))
	return encPrefix + k.active + ":" + base64.RawURLEncoding.EncodeToString(sealed), nil
}

// Decrypt déchiffre une valeur produite par Encrypt avec n'importe quelle clé du trousseau.
func (k *Keyring) Decrypt(value string, aad string) (string, error) {
	if !strings.HasPrefix(value, encPrefix) {
		return "", errors.New("valeur non chiffrée")
	}
	kid, payload, ok := strings.Cut(strings.TrimPrefix(value, encPrefix), ":")
	if !ok {
		return "", errors.New("format de chiffré invalide")
	}
	gcm, err := k.gcm(kid)
	if err != nil {
		return "", err
	}
	raw, err := base64.RawURLEncoding.DecodeString(payload)
	if err != nil || len(raw) < gcm.NonceSize()+gcm.Overhead() {
		return "", errors.New("chiffré invalide")
	}
	plain, err := gcm.Open(nil, raw[:gcm.NonceSize()], raw[gcm.NonceSize():], []byte(aad))
	if err != nil {
		return "", errors.New("échec du déchiffrement")
	}
	return string(plain), nil
}

// IsEncrypted indique si la valeur a déjà été chiffrée par Encrypt.
func IsEncrypted(value string) bool { return strings.HasPrefix(value, encPrefix) }

func (k *Keyring) gcm(kid string) (cipher.AEAD, error) {
	key, ok := k.keys[kid]
	if !ok {
		return nil, fmt.Errorf("clé %q inconnue", kid)
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return nil, err
	}
	return cipher.NewGCM(block)
}

// ---------------------------------------------------------------------------
// Jetons signés

// Claims est le contenu d'un jeton signé.
type Claims struct {
	Audience string          `json:"aud"`
	Subject  string          `json:"sub,omitempty"`
	Expires  int64           `json:"exp"`
	IssuedAt int64           `json:"iat"`
	ID       string          `json:"jti"`
	Data     json.RawMessage `json:"data,omitempty"`
}

// Signer émet et vérifie des jetons "yw1.<kid>.<payload>.<mac>".
type Signer struct {
	ring *Keyring
	now  func() time.Time
}

func NewSigner(ring *Keyring) *Signer { return &Signer{ring: ring, now: time.Now} }

// WithClock remplace l'horloge (tests).
func (s *Signer) WithClock(now func() time.Time) *Signer { return &Signer{ring: s.ring, now: now} }

// Sign émet un jeton pour une audience précise, valable ttl.
func (s *Signer) Sign(audience, subject string, ttl time.Duration, data any) (string, Claims, error) {
	var raw json.RawMessage
	if data != nil {
		b, err := json.Marshal(data)
		if err != nil {
			return "", Claims{}, err
		}
		raw = b
	}
	now := s.now()
	claims := Claims{Audience: audience, Subject: subject, IssuedAt: now.Unix(),
		Expires: now.Add(ttl).Unix(), ID: RandomToken(12), Data: raw}
	payload, err := json.Marshal(claims)
	if err != nil {
		return "", Claims{}, err
	}
	body := base64.RawURLEncoding.EncodeToString(payload)
	kid := s.ring.active
	mac := s.mac(kid, "yw1."+kid+"."+body)
	return "yw1." + kid + "." + body + "." + base64.RawURLEncoding.EncodeToString(mac), claims, nil
}

var (
	ErrTokenInvalid = errors.New("jeton invalide")
	ErrTokenExpired = errors.New("jeton expiré")
)

// Verify contrôle signature, expiration et audience.
func (s *Signer) Verify(token, audience string) (Claims, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 4 || parts[0] != "yw1" {
		return Claims{}, ErrTokenInvalid
	}
	kid, body, sig := parts[1], parts[2], parts[3]
	if _, ok := s.ring.keys[kid]; !ok {
		return Claims{}, ErrTokenInvalid
	}
	got, err := base64.RawURLEncoding.DecodeString(sig)
	if err != nil || !hmac.Equal(got, s.mac(kid, "yw1."+kid+"."+body)) {
		return Claims{}, ErrTokenInvalid
	}
	payload, err := base64.RawURLEncoding.DecodeString(body)
	if err != nil {
		return Claims{}, ErrTokenInvalid
	}
	var c Claims
	if err := json.Unmarshal(payload, &c); err != nil {
		return Claims{}, ErrTokenInvalid
	}
	if subtle.ConstantTimeCompare([]byte(c.Audience), []byte(audience)) != 1 {
		return Claims{}, ErrTokenInvalid
	}
	if s.now().Unix() >= c.Expires {
		return Claims{}, ErrTokenExpired
	}
	return c, nil
}

func (s *Signer) mac(kid, message string) []byte {
	h := hmac.New(sha256.New, s.ring.keys[kid])
	h.Write([]byte(message))
	return h.Sum(nil)
}

// ---------------------------------------------------------------------------
// Utilitaires

// RandomToken renvoie n octets aléatoires encodés en base64 URL sans padding.
func RandomToken(n int) string {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		panic("crypto/rand indisponible : " + err.Error())
	}
	return base64.RawURLEncoding.EncodeToString(b)
}

// RandomIntn renvoie un entier uniforme dans [0,n) avec crypto/rand.
func RandomIntn(n int) int {
	if n <= 1 {
		return 0
	}
	max := uint32(n)
	// rejet pour éviter le biais modulo
	limit := (^uint32(0) / max) * max
	for {
		var b [4]byte
		_, _ = rand.Read(b[:])
		v := uint32(b[0])<<24 | uint32(b[1])<<16 | uint32(b[2])<<8 | uint32(b[3])
		if v < limit {
			return int(v % max)
		}
	}
}

// HashHex renvoie le SHA-256 hexadécimal (empreintes de jetons, de corps...).
func HashHex(parts ...string) string {
	h := sha256.New()
	for _, p := range parts {
		h.Write([]byte(p))
		h.Write([]byte{0})
	}
	return hex.EncodeToString(h.Sum(nil))
}

// EqualConstTime compare deux chaînes sans fuite temporelle.
func EqualConstTime(a, b string) bool {
	return subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1
}
