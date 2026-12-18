// Package migrations embarque les migrations SQL propres au backend.
package migrations

import "embed"

//go:embed *.sql
var FS embed.FS
