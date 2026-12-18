package booking

import (
	"bytes"
	"fmt"
	"strings"
	"unicode/utf8"

	qrcode "github.com/skip2/go-qrcode"
)

// ticketData : contenu d'une page de billet.
type ticketData struct {
	Title, City, Date, Slot, Holder, Code, QRToken, Type string
	Quantity                                             int
}

// winAnsi convertit une chaîne UTF-8 en WinAnsi (Latin-1 + quelques signes) pour les polices PDF standard.
func winAnsi(s string) []byte {
	var out []byte
	for _, r := range s {
		switch {
		case r == '’' || r == '‘':
			out = append(out, '\'')
		case r == '“' || r == '”':
			out = append(out, '"')
		case r == '–' || r == '—':
			out = append(out, '-')
		case r == '€':
			out = append(out, 0x80)
		case r < 256:
			out = append(out, byte(r))
		default:
			out = append(out, '?')
		}
	}
	return out
}

func pdfEsc(b []byte) string {
	var sb strings.Builder
	for _, c := range b {
		switch c {
		case '(', ')', '\\':
			sb.WriteByte('\\')
			sb.WriteByte(c)
		case '\r', '\n':
			sb.WriteByte(' ')
		default:
			sb.WriteByte(c)
		}
	}
	return sb.String()
}

func clip(s string, n int) string {
	if utf8.RuneCountInString(s) <= n {
		return s
	}
	r := []rune(s)
	return string(r[:n-3]) + "..."
}

// renderTicketsPDF produit un PDF (une page par billet) avec QR code, sans dépendance externe de mise en page.
func renderTicketsPDF(tickets []ticketData) ([]byte, error) {
	var objs [][]byte
	add := func(b string) int { objs = append(objs, []byte(b)); return len(objs) } // numéro d'objet

	catalog := add("") // 1
	pages := add("")   // 2
	fontR := add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
	fontB := add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>")

	var kids []string
	for _, t := range tickets {
		// image du QR en niveaux de gris 8 bits décompressés
		q, err := qrcode.New(t.QRToken, qrcode.Medium)
		if err != nil {
			return nil, err
		}
		bm := q.Bitmap()
		n := len(bm)
		scale := 8
		sz := n * scale
		raw := make([]byte, 0, sz*sz)
		for y := 0; y < sz; y++ {
			for x := 0; x < sz; x++ {
				if bm[y/scale][x/scale] {
					raw = append(raw, 0)
				} else {
					raw = append(raw, 255)
				}
			}
		}
		var img bytes.Buffer
		fmt.Fprintf(&img, "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceGray /BitsPerComponent 8 /Length %d >>\nstream\n", sz, sz, len(raw))
		img.Write(raw)
		img.WriteString("\nendstream")
		imgObj := add(img.String())

		var c bytes.Buffer
		text := func(font string, size int, x, y int, s string) {
			fmt.Fprintf(&c, "BT /%s %d Tf %d %d Td (%s) Tj ET\n", font, size, x, y, pdfEsc(winAnsi(s)))
		}
		// bandeau
		c.WriteString("0.76 0.35 0.13 rg 0 770 595 72 re f\n1 1 1 rg\n")
		text("F2", 26, 40, 795, "YONWA")
		text("F1", 11, 40, 778, "Billet d'entree")
		c.WriteString("0.1 0.1 0.1 rg\n")
		text("F2", 20, 40, 720, clip(t.Title, 42))
		text("F1", 12, 40, 695, clip(t.City, 60))
		y := 650
		for _, kv := range [][2]string{{"Date", t.Date}, {"Creneau", t.Slot}, {"Titulaire", t.Holder}, {"Type", t.Type}, {"Code", t.Code}} {
			if kv[1] == "" {
				continue
			}
			c.WriteString("0.45 0.45 0.45 rg\n")
			text("F1", 9, 40, y+12, strings.ToUpper(kv[0]))
			c.WriteString("0.1 0.1 0.1 rg\n")
			text("F2", 13, 40, y-2, clip(kv[1], 60))
			y -= 46
		}
		fmt.Fprintf(&c, "q %d 0 0 %d 150 120 cm /Im1 Do Q\n", 300, 300)
		c.WriteString("0.45 0.45 0.45 rg\n")
		text("F1", 9, 120, 95, "Presente ce QR code a l'entree. Ce billet est personnel et n'est valable qu'une fois.")

		contentObj := add(fmt.Sprintf("<< /Length %d >>\nstream\n%s\nendstream", c.Len(), c.String()))
		pageObj := add(fmt.Sprintf("<< /Type /Page /Parent %d 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 %d 0 R /F2 %d 0 R >> /XObject << /Im1 %d 0 R >> >> /Contents %d 0 R >>",
			pages, fontR, fontB, imgObj, contentObj))
		kids = append(kids, fmt.Sprintf("%d 0 R", pageObj))
	}
	objs[pages-1] = []byte(fmt.Sprintf("<< /Type /Pages /Kids [%s] /Count %d >>", strings.Join(kids, " "), len(kids)))
	objs[catalog-1] = []byte(fmt.Sprintf("<< /Type /Catalog /Pages %d 0 R >>", pages))

	var out bytes.Buffer
	out.WriteString("%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
	offsets := make([]int, len(objs))
	for i, o := range objs {
		offsets[i] = out.Len()
		fmt.Fprintf(&out, "%d 0 obj\n", i+1)
		out.Write(o)
		out.WriteString("\nendobj\n")
	}
	xref := out.Len()
	fmt.Fprintf(&out, "xref\n0 %d\n0000000000 65535 f \n", len(objs)+1)
	for _, off := range offsets {
		fmt.Fprintf(&out, "%010d 00000 n \n", off)
	}
	fmt.Fprintf(&out, "trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n", len(objs)+1, catalog, xref)
	return out.Bytes(), nil
}
