import { PDFDocument, StandardFonts, rgb } from 'npm:pdf-lib@1.17.1'
import qrcode from 'npm:qrcode-generator@1.4.4'

export type TicketPdfData = {
  title: string
  city: string | null
  when: string
  holder: string
  tickets: { ticket_code: string; qr_token: string }[]
}

// Les polices PDF standard ne couvrent que le latin occidental : on translittère
// le reste (ɛ, ɔ, ɖ… fréquents dans les noms béninois) au lieu d'échouer.
function printable(value: string): string {
  return value
    .replace(/ɛ/g, 'e').replace(/Ɛ/g, 'E')
    .replace(/ɔ/g, 'o').replace(/Ɔ/g, 'O')
    .replace(/ɖ/g, 'd').replace(/Ɖ/g, 'D')
    .replace(/[\u2018\u2019]/g, "'")
    .replace(/[\u2013\u2014]/g, '-')
    .replace(/\u202f/g, ' ')
    .normalize('NFC')
    .replace(/[^\x20-\x7e\xa0-\xffŒœ]/g, '')
}

export async function buildTicketsPdf(data: TicketPdfData): Promise<Uint8Array> {
  const doc = await PDFDocument.create()
  const regular = await doc.embedFont(StandardFonts.Helvetica)
  const bold = await doc.embedFont(StandardFonts.HelveticaBold)
  const ink = rgb(0.08, 0.09, 0.12)
  const soft = rgb(0.42, 0.44, 0.5)
  const accent = rgb(239 / 255, 142 / 255, 14 / 255)
  const width = 360
  const height = 520

  data.tickets.forEach((ticket, index) => {
    const page = doc.addPage([width, height])
    let y = height - 40
    const center = (text: string, size: number, font = regular, color = ink) => {
      let value = printable(text)
      while (value.length > 1 && font.widthOfTextAtSize(value, size) > width - 36) {
        value = `${value.slice(0, -4)}...`
      }
      page.drawText(value, { x: (width - font.widthOfTextAtSize(value, size)) / 2, y, size, font, color })
    }

    center('YONWA', 18, bold, accent)
    y -= 34
    center(data.title, 16, bold)
    y -= 22
    if (data.city) {
      center(data.city, 12, regular, soft)
      y -= 18
    }
    center(data.when, 12, regular, soft)
    y -= 18
    center(`Réservé par ${data.holder}`, 11, regular, soft)
    y -= 24

    const qr = qrcode(0, 'M')
    qr.addData(ticket.qr_token)
    qr.make()
    const modules = qr.getModuleCount()
    const size = 180
    const cell = size / modules
    const left = (width - size) / 2
    for (let row = 0; row < modules; row++) {
      for (let col = 0; col < modules; col++) {
        if (!qr.isDark(row, col)) continue
        page.drawRectangle({ x: left + col * cell, y: y - (row + 1) * cell, width: cell, height: cell, color: ink })
      }
    }
    y -= size + 30
    center(ticket.ticket_code, 18, bold)
    y -= 24
    center(`Ticket ${index + 1} sur ${data.tickets.length}`, 11, regular, soft)
    y -= 30
    center('Ce ticket n’est pas nominatif.', 11, bold)
    y -= 16
    center('Il ne peut être utilisé qu’une seule fois.', 10, regular, soft)
  })

  return await doc.save()
}
