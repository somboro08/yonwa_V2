import { Buffer } from 'node:buffer'

const escapeHtml = (value: string) =>
  value.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!)

export type TicketEmail = {
  to: string
  holder: string
  title: string
  when: string
  amount: number
  bookingId: string
  codes: string[]
  pdf: Uint8Array
}

/** Envoie le ticket avec Resend. Retourne false (et journalise) en cas d'échec. */
export async function sendTicketEmail(mail: TicketEmail): Promise<boolean> {
  const apiKey = Deno.env.get('RESEND_API_KEY')
  const from = Deno.env.get('MAIL_FROM')
  const fromName = Deno.env.get('MAIL_FROM_NAME') || 'Yonwa'
  if (!apiKey || !from) {
    console.error('E-mail non envoyé : RESEND_API_KEY ou MAIL_FROM manquant')
    return false
  }

  const html = `
    <div style="font-family:Arial,sans-serif;max-width:520px;margin:auto;color:#15181f">
      <h2 style="color:#ef8e0e">Paiement réussi 🎉</h2>
      <p>Bonjour ${escapeHtml(mail.holder)},</p>
      <p>Ta réservation pour <strong>${escapeHtml(mail.title)}</strong> est confirmée.</p>
      <p>Date : <strong>${escapeHtml(mail.when)}</strong><br>
         Montant : <strong>${mail.amount} FCFA</strong><br>
         Code(s) : <strong>${mail.codes.map(escapeHtml).join(', ')}</strong></p>
      <p>Ton ticket est joint en PDF. Présente son QR code à l’artisan.</p>
      <p style="color:#6b7180;font-size:12px">Référence ${escapeHtml(mail.bookingId.slice(0, 8).toUpperCase())}</p>
    </div>`

  try {
    const response = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
        // Évite un doublon si la même réservation est renvoyée.
        'Idempotency-Key': `ticket-${mail.bookingId}`,
      },
      body: JSON.stringify({
        from: `${fromName.replace(/[<>"\r\n]/g, '')} <${from}>`,
        to: [mail.to],
        subject: `Ton ticket Yonwa · ${mail.title}`,
        html,
        attachments: [{ filename: 'ticket-yonwa.pdf', content: Buffer.from(mail.pdf).toString('base64') }],
      }),
      signal: AbortSignal.timeout(15000),
    })
    if (!response.ok) console.error('Resend', response.status, await response.text())
    return response.ok
  } catch (error) {
    console.error('Resend', error)
    return false
  }
}
