import tls from 'node:tls';
import type { Env } from '../types';

export interface EmailPayload {
  to: string;
  subject: string;
  html: string;
  text?: string;
  fromName?: string;
}

export interface EmailDispatchResult {
  provider: 'orbitmail' | 'gmail' | 'resend' | 'devlog';
  status: 'sent' | 'logged';
  messageId: string;
  sentAt: string;
}

export function escapeHtml(str: string): string {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function htmlToPlainText(html: string): string {
  return html
    .replace(/<style[^>]*>[\s\S]*?<\/style>/gi, '')
    .replace(/<script[^>]*>[\s\S]*?<\/script>/gi, '')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/\s{2,}/g, ' ')
    .trim();
}

function toBase64(str: string): string {
  if (typeof Buffer !== 'undefined') {
    return Buffer.from(str, 'utf-8').toString('base64');
  }
  return btoa(unescape(encodeURIComponent(str)));
}

/**
 * Dispatches an email via OrbitMail HTTP API
 */
export async function sendViaOrbitMail(env: Env, payload: EmailPayload): Promise<EmailDispatchResult> {
  if (!env.ORBITMAIL_API_URL || !env.ORBITMAIL_API_KEY) {
    throw new Error('OrbitMail API credentials not configured');
  }

  const endpoint = `${env.ORBITMAIL_API_URL.replace(/\/$/, '')}/v1/send`;
  const plainText = payload.text || htmlToPlainText(payload.html);

  const res = await fetch(endpoint, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${env.ORBITMAIL_API_KEY}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({
      from: {
        email: env.ORBITMAIL_FROM_EMAIL || env.GMAIL_USER || 'noreply@orbitsaas.cloud',
        name: payload.fromName || env.ORBITMAIL_FROM_NAME || 'OrbitMail · LifeSolver'
      },
      to: payload.to,
      subject: payload.subject,
      html: payload.html,
      text: plainText
    })
  });

  if (!res.ok) {
    const errBody = await res.text().catch(() => '');
    throw new Error(`OrbitMail API error [${res.status}]: ${errBody}`);
  }

  let messageId = `orbitmail_${crypto.randomUUID()}`;
  try {
    const data = (await res.json()) as { id?: string; messageId?: string; data?: { id?: string; messageId?: string } };
    const resolvedId = data?.messageId || data?.id || data?.data?.messageId || data?.data?.id;
    if (resolvedId) {
      messageId = String(resolvedId);
    }
  } catch {
    // non-JSON 2xx response is still valid
  }

  return {
    provider: 'orbitmail',
    status: 'sent',
    messageId,
    sentAt: new Date().toISOString()
  };
}

/**
 * Dispatches an email via direct Gmail SMTP TLS (smtp.gmail.com:465)
 */
async function sendViaGmailSMTP(
  user: string,
  appPassword: string,
  payload: EmailPayload,
  defaultFromName = 'LifeSolver'
): Promise<boolean> {
  return new Promise((resolve, reject) => {
    const cleanUser = user.trim().replace(/[\r\n\s]+/g, '');
    const cleanPass = appPassword.replace(/\s+/g, '');
    const cleanTo = payload.to.trim().replace(/[\r\n\s]+/g, '');
    const cleanSubject = payload.subject.replace(/[\r\n]+/g, ' ').trim();
    const fromName = (payload.fromName || defaultFromName).replace(/[\r\n]+/g, ' ').trim();
    const plainText = payload.text || htmlToPlainText(payload.html);

    const socket = tls.connect({
      host: 'smtp.gmail.com',
      port: 465,
      rejectUnauthorized: true
    });

    let step = 0;
    const send = (line: string) => {
      socket.write(line + '\r\n');
    };

    socket.setEncoding('utf-8');

    socket.on('data', (data: any) => {
      const response = data.toString();
      const code = parseInt(response.slice(0, 3), 10);

      if (code >= 400 && code < 600) {
        socket.end();
        return reject(new Error(`Gmail SMTP error [${code}]: ${response.trim()}`));
      }

      switch (step) {
        case 0: // 220 Service ready
          step++;
          send('EHLO lifesolver.app');
          break;
        case 1: // 250 EHLO response
          step++;
          send('AUTH LOGIN');
          break;
        case 2: // 334 Username challenge
          step++;
          send(toBase64(cleanUser));
          break;
        case 3: // 334 Password challenge
          step++;
          send(toBase64(cleanPass));
          break;
        case 4: // 235 Authentication succeeded
          step++;
          send(`MAIL FROM:<${cleanUser}>`);
          break;
        case 5: // 250 Sender OK
          step++;
          send(`RCPT TO:<${cleanTo}>`);
          break;
        case 6: // 250 Recipient OK
          step++;
          send('DATA');
          break;
        case 7: { // 354 Start mail input
          step++;
          const boundary = '----=_Part_' + Date.now();
          const mime = [
            `From: "${fromName}" <${cleanUser}>`,
            `To: <${cleanTo}>`,
            `Subject: ${cleanSubject}`,
            `MIME-Version: 1.0`,
            `Content-Type: multipart/alternative; boundary="${boundary}"`,
            ``,
            `--${boundary}`,
            `Content-Type: text/plain; charset=UTF-8`,
            `Content-Transfer-Encoding: 7bit`,
            ``,
            plainText,
            ``,
            `--${boundary}`,
            `Content-Type: text/html; charset=UTF-8`,
            `Content-Transfer-Encoding: 7bit`,
            ``,
            payload.html,
            ``,
            `--${boundary}--`,
            `.`
          ].join('\r\n');
          send(mime);
          break;
        }
        case 8: // 250 Message accepted for delivery
          send('QUIT');
          socket.end();
          resolve(true);
          break;
      }
    });

    socket.on('error', (err: any) => {
      reject(err);
    });

    socket.setTimeout(12000, () => {
      socket.destroy();
      reject(new Error('Gmail SMTP connection timed out after 12 seconds'));
    });
  });
}

export async function sendEmail(payload: EmailPayload, env: Env): Promise<EmailDispatchResult> {
  const provider = env.EMAIL_PROVIDER ?? 'gmail';

  // 1. OrbitMail Primary (when configured or explicitly selected)
  if ((provider === 'orbitmail' || (env.ORBITMAIL_API_URL && env.ORBITMAIL_API_KEY)) && env.ORBITMAIL_API_URL && env.ORBITMAIL_API_KEY) {
    try {
      const result = await sendViaOrbitMail(env, payload);
      console.log(`[EmailRouter:OrbitMail] Dispatched to ${payload.to} | Subject: "${payload.subject}"`);
      return result;
    } catch (err: any) {
      console.error(`[EmailRouter:OrbitMail] Dispatch error:`, err?.message || err);
    }
  }

  // 2. Gmail SMTP Fallback / Primary
  if ((provider === 'gmail' || !env.RESEND_API_KEY) && env.GMAIL_USER && env.GMAIL_APP_PASSWORD) {
    try {
      await sendViaGmailSMTP(
        env.GMAIL_USER,
        env.GMAIL_APP_PASSWORD,
        payload,
        env.GMAIL_FROM_NAME || 'LifeSolver'
      );
      console.log(`[EmailRouter:GmailSMTP] Dispatched to ${payload.to} | Subject: "${payload.subject}"`);
      return {
        provider: 'gmail',
        status: 'sent',
        messageId: `gmail_${crypto.randomUUID()}`,
        sentAt: new Date().toISOString()
      };
    } catch (err: any) {
      console.error(`[EmailRouter:GmailSMTP] Dispatch error:`, err?.message || err);
    }
  }

  // 3. Resend API Fallback
  if (env.RESEND_API_KEY) {
    try {
      const res = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.RESEND_API_KEY}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          from: `${payload.fromName || env.GMAIL_FROM_NAME || 'LifeSolver'} <noreply@lifesolver.app>`,
          to: [payload.to],
          subject: payload.subject,
          html: payload.html
        })
      });
      if (res.ok) {
        let messageId = `resend_${crypto.randomUUID()}`;
        try {
          const resData = (await res.json()) as { id?: string };
          if (resData?.id) messageId = String(resData.id);
        } catch {
          // ignore parse error
        }
        console.log(`[EmailRouter:Resend] Dispatched to ${payload.to} | Subject: "${payload.subject}"`);
        return {
          provider: 'resend',
          status: 'sent',
          messageId,
          sentAt: new Date().toISOString()
        };
      }
      console.error(`[EmailRouter:Resend] Failed with status ${res.status}:`, await res.text());
    } catch (err: any) {
      console.error(`[EmailRouter:Resend] Fetch error:`, err?.message || err);
    }
  }

  // 4. Fallback Dev Log
  console.log(`[EmailRouter:DevLog] To: ${payload.to} | Subject: ${payload.subject}`);
  return {
    provider: 'devlog',
    status: 'logged',
    messageId: `devlog_${crypto.randomUUID()}`,
    sentAt: new Date().toISOString()
  };
}
