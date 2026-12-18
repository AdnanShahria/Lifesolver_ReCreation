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
  if (!env.ORBITMAIL_API_KEY) {
    throw new Error('OrbitMail API credentials not configured');
  }

  const endpoint =
    env.ORBITMAIL_URL ||
    (env.ORBITMAIL_API_URL
      ? `${env.ORBITMAIL_API_URL.replace(/\/$/, '')}/v1/send`
      : 'https://mail.orbitsaas.cloud/api/v1/send');
  const plainText = payload.text || htmlToPlainText(payload.html);
  const rawFrom = env.ORBITMAIL_FROM || env.ORBITMAIL_FROM_EMAIL || env.GMAIL_USER || 'contact@orbitsaas.cloud';
  const fromName = payload.fromName || env.ORBITMAIL_FROM_NAME;
  const from = rawFrom.includes('<') ? rawFrom : fromName ? `${fromName} <${rawFrom}>` : rawFrom;

  const res = await fetch(endpoint, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${env.ORBITMAIL_API_KEY}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({
      from,
      to: Array.isArray(payload.to) ? payload.to : [payload.to],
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
 * Wraps base64 output at 76 chars per RFC 2045 for clean SMTP MIME transport.
 */
function toBase64Mime(str: string): string {
  const b64 = toBase64(str);
  return b64.match(/.{1,76}/g)?.join('\r\n') || b64;
}

function buildSmtpMime(
  cleanUser: string,
  cleanTo: string,
  cleanSubject: string,
  fromName: string,
  plainText: string,
  html: string
): string {
  const boundary = '----=_Part_' + Date.now() + '_' + Math.random().toString(36).slice(2, 8);
  const encodedSubject = `=?UTF-8?B?${toBase64(cleanSubject)}?=`;
  const encodedFromName = `=?UTF-8?B?${toBase64(fromName)}?=`;
  return [
    `From: ${encodedFromName} <${cleanUser}>`,
    `To: <${cleanTo}>`,
    `Subject: ${encodedSubject}`,
    `MIME-Version: 1.0`,
    `Content-Type: multipart/alternative; boundary="${boundary}"`,
    ``,
    `--${boundary}`,
    `Content-Type: text/plain; charset=UTF-8`,
    `Content-Transfer-Encoding: base64`,
    ``,
    toBase64Mime(plainText),
    ``,
    `--${boundary}`,
    `Content-Type: text/html; charset=UTF-8`,
    `Content-Transfer-Encoding: base64`,
    ``,
    toBase64Mime(html),
    ``,
    `--${boundary}--`,
    `.`
  ].join('\r\n');
}

/**
 * Reads complete multi-line SMTP responses (terminated by `XYZ ...\\r\\n`) from a Cloudflare Worker socket.
 */
async function sendViaGmailWorkersSocket(
  cleanUser: string,
  cleanPass: string,
  cleanTo: string,
  mime: string
): Promise<boolean> {
  // Dynamic import so Node.js test environments do not fail at module evaluation time
  const { connect } = await import('cloudflare:sockets');
  const socket = connect(
    { hostname: 'smtp.gmail.com', port: 465 },
    { secureTransport: 'on', allowHalfOpen: false }
  );

  const reader = socket.readable.getReader();
  const writer = socket.writable.getWriter();
  const encoder = new TextEncoder();
  const decoder = new TextDecoder();
  let buffer = '';

  const readSmtpResponse = async (): Promise<{ code: number; text: string }> => {
    while (true) {
      const lines = buffer.split('\r\n');
      // Last element is either '' (ended cleanly on \r\n) or a partial line
      for (let i = 0; i < lines.length - 1; i++) {
        const line = lines[i];
        // Complete SMTP response ends with 3 digits followed by a space (not '-')
        if (/^\d{3} /.test(line)) {
          const consumed = lines.slice(0, i + 1).join('\r\n') + '\r\n';
          buffer = buffer.slice(consumed.length);
          const code = parseInt(line.slice(0, 3), 10);
          return { code, text: lines.slice(0, i + 1).join('\n') };
        }
      }
      const { value, done } = await reader.read();
      if (done) {
        throw new Error(`Gmail SMTP closed connection unexpectedly (buffer: ${buffer.trim()})`);
      }
      buffer += decoder.decode(value, { stream: true });
    }
  };

  const sendCmd = async (cmd: string, expectedMin = 200, expectedMax = 399) => {
    await writer.write(encoder.encode(cmd + '\r\n'));
    const resp = await readSmtpResponse();
    if (resp.code < expectedMin || resp.code > expectedMax) {
      throw new Error(`Gmail SMTP error [${resp.code}]: ${resp.text}`);
    }
    return resp;
  };

  const timeoutPromise = new Promise<never>((_, reject) =>
    setTimeout(() => reject(new Error('Gmail SMTP connection timed out after 12 seconds')), 12000)
  );

  try {
    await Promise.race([
      (async () => {
        const greeting = await readSmtpResponse();
        if (greeting.code !== 220) {
          throw new Error(`Gmail SMTP greeting error [${greeting.code}]: ${greeting.text}`);
        }
        await sendCmd('EHLO lifesolver.orbitsaas.cloud', 250, 250);
        await sendCmd('AUTH LOGIN', 334, 334);
        await sendCmd(toBase64(cleanUser), 334, 334);
        await sendCmd(toBase64(cleanPass), 235, 235);
        await sendCmd(`MAIL FROM:<${cleanUser}>`, 250, 250);
        await sendCmd(`RCPT TO:<${cleanTo}>`, 250, 251);
        await sendCmd('DATA', 354, 354);
        await sendCmd(mime, 250, 250);
        await writer.write(encoder.encode('QUIT\r\n')).catch(() => {});
      })(),
      timeoutPromise
    ]);
    return true;
  } finally {
    try {
      reader.releaseLock();
    } catch {
      // ignore
    }
    try {
      writer.releaseLock();
    } catch {
      // ignore
    }
    await socket.close().catch(() => {});
  }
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
  const cleanUser = user.trim().replace(/[\r\n\s]+/g, '');
  const cleanPass = appPassword.replace(/\s+/g, '');
  const cleanTo = payload.to.trim().replace(/[\r\n\s]+/g, '');
  const cleanSubject = payload.subject.replace(/[\r\n]+/g, ' ').trim();
  const fromName = (payload.fromName || defaultFromName).replace(/[\r\n]+/g, ' ').trim();
  const plainText = payload.text || htmlToPlainText(payload.html);
  const mime = buildSmtpMime(cleanUser, cleanTo, cleanSubject, fromName, plainText, payload.html);

  // Prefer native Cloudflare Workers TLS socket (node:tls is stubbed/unreliable in workerd)
  try {
    return await sendViaGmailWorkersSocket(cleanUser, cleanPass, cleanTo, mime);
  } catch (workerSockErr: any) {
    const msg = String(workerSockErr?.message || workerSockErr);
    // Only fall back to node:tls if `cloudflare:sockets` module itself does not exist (e.g. Node.js tests)
    if (!msg.includes('cloudflare:sockets') && !msg.includes('Cannot find module') && !msg.includes('ERR_UNSUPPORTED_ESM_URL_SCHEME')) {
      throw workerSockErr;
    }
  }

  return new Promise((resolve, reject) => {
    const socket = tls.connect({
      host: 'smtp.gmail.com',
      port: 465,
      rejectUnauthorized: true
    });

    let step = 0;
    let buffer = '';
    const send = (line: string) => {
      socket.write(line + '\r\n');
    };

    socket.setEncoding('utf-8');

    socket.on('data', (data: any) => {
      buffer += data.toString();
      const lines = buffer.split('\r\n');
      let finalLine: string | null = null;
      for (let i = 0; i < lines.length - 1; i++) {
        if (/^\d{3} /.test(lines[i])) {
          finalLine = lines[i];
          const consumed = lines.slice(0, i + 1).join('\r\n') + '\r\n';
          buffer = buffer.slice(consumed.length);
          break;
        }
      }
      if (!finalLine) return;

      const code = parseInt(finalLine.slice(0, 3), 10);
      if (code >= 400 && code < 600) {
        socket.end();
        return reject(new Error(`Gmail SMTP error [${code}]: ${finalLine.trim()}`));
      }

      switch (step) {
        case 0:
          step++;
          send('EHLO lifesolver.orbitsaas.cloud');
          break;
        case 1:
          step++;
          send('AUTH LOGIN');
          break;
        case 2:
          step++;
          send(toBase64(cleanUser));
          break;
        case 3:
          step++;
          send(toBase64(cleanPass));
          break;
        case 4:
          step++;
          send(`MAIL FROM:<${cleanUser}>`);
          break;
        case 5:
          step++;
          send(`RCPT TO:<${cleanTo}>`);
          break;
        case 6:
          step++;
          send('DATA');
          break;
        case 7:
          step++;
          send(mime);
          break;
        case 8:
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

/**
 * Dispatches an email via SendPulse REST API when configured.
 */
async function sendViaSendPulse(env: Env, payload: EmailPayload): Promise<EmailDispatchResult> {
  const tokenRes = await fetch('https://api.sendpulse.com/oauth/access_token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      grant_type: 'client_credentials',
      client_id: env.SENDPULSE_API_USER,
      client_secret: env.SENDPULSE_API_KEY
    })
  });

  if (!tokenRes.ok) {
    throw new Error(`SendPulse auth failed [${tokenRes.status}]: ${await tokenRes.text().catch(() => '')}`);
  }
  const tokenJson = (await tokenRes.json()) as { access_token?: string };
  if (!tokenJson?.access_token) {
    throw new Error('SendPulse auth did not return access_token');
  }

  const fromEmail = env.ORBITMAIL_FROM_EMAIL || env.GMAIL_USER || 'noreply@orbitsaas.cloud';
  const fromName = payload.fromName || env.GMAIL_FROM_NAME || 'LifeSolver';
  const plainText = payload.text || htmlToPlainText(payload.html);

  const sendRes = await fetch('https://api.sendpulse.com/smtp/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${tokenJson.access_token}`,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({
      email: {
        html: toBase64(payload.html),
        text: plainText,
        subject: payload.subject,
        from: { name: fromName, email: fromEmail },
        to: [{ email: payload.to }]
      }
    })
  });

  if (!sendRes.ok) {
    throw new Error(`SendPulse send failed [${sendRes.status}]: ${await sendRes.text().catch(() => '')}`);
  }

  return {
    provider: 'resend',
    status: 'sent',
    messageId: `sendpulse_${crypto.randomUUID()}`,
    sentAt: new Date().toISOString()
  };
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
          from: `${payload.fromName || env.GMAIL_FROM_NAME || 'LifeSolver'} <${env.ORBITMAIL_FROM_EMAIL || 'noreply@lifesolver.app'}>`,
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

  // 4. SendPulse REST Fallback
  if (env.SENDPULSE_API_USER && env.SENDPULSE_API_KEY) {
    try {
      const result = await sendViaSendPulse(env, payload);
      console.log(`[EmailRouter:SendPulse] Dispatched to ${payload.to} | Subject: "${payload.subject}"`);
      return result;
    } catch (err: any) {
      console.error(`[EmailRouter:SendPulse] Dispatch error:`, err?.message || err);
    }
  }

  // 5. Fallback Dev Log (never silently pretend it was sent in production)
  console.warn(`[EmailRouter:DevLog] No active email provider succeeded! To: ${payload.to} | Subject: ${payload.subject}`);
  return {
    provider: 'devlog',
    status: 'logged',
    messageId: `devlog_${crypto.randomUUID()}`,
    sentAt: new Date().toISOString()
  };
}
