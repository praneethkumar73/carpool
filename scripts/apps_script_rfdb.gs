/**
 * RideFlow Google Apps Script Web App (`RideFlow_Data` folder + Email OTP from `reneu.ev@gmail.com`)
 *
 * Supports:
 * - Direct encrypted `.rfdb` `read` / `write` with optimistic concurrency locking (`expectedRev` + `CONFLICT`)
 * - Standalone encrypted `.enc` document `save` / `get` / `list`
 * - Email OTP verification (`send_email_otp` / `verify_email_otp`) sent directly from `reneu.ev@gmail.com` via MailApp
 *
 * Deployment steps (signed in as `reneu.ev@gmail.com`):
 * 1. Open https://script.google.com -> open your existing RideFlow project.
 * 2. Replace the entire `Code.gs` with this file and click Save (Ctrl+S).
 * 3. In the toolbar dropdown, select `authorizeMailPermission` and click Run ONCE -> click Review Permissions -> Allow
 *    (grants `reneu.ev@gmail.com` permission to send OTP verification emails via MailApp).
 * 4. Click Deploy -> Manage deployments -> Edit (pencil icon) -> Version: "New version" -> Deploy.
 *    (Keep Execute as: Me (`reneu.ev@gmail.com`), Who has access: Anyone — your Web App URL stays unchanged!)
 */

const FOLDER_NAME = 'RideFlow_Data';
const DEFAULT_DB_FILE = 'rideflow.rfdb';
const REV_PROP_KEY = 'RFDB_REV';
const SENDER_NAME = 'RideFlow India';
const SENDER_FALLBACK_EMAIL = 'reneu.ev@gmail.com';
const OTP_TTL_SECONDS = 600; // 10 minutes
const OTP_RESEND_COOLDOWN_MS = 25000; // 25 seconds
const OTP_MAX_ATTEMPTS = 5;

/**
 * Run this function ONCE inside the Apps Script editor after pasting this code
 * so Google prompts `reneu.ev@gmail.com` to grant MailApp + DriveApp scopes.
 */
function authorizeMailPermission() {
  const quota = MailApp.getRemainingDailyQuota();
  const folder = getOrCreateFolder_();
  Logger.log('Authorized as: ' + (Session.getEffectiveUser().getEmail() || SENDER_FALLBACK_EMAIL));
  Logger.log('Drive folder ready: ' + folder.getName());
  Logger.log('MailApp remaining daily quota: ' + quota);
}

function getOrCreateFolder_() {
  const it = DriveApp.getFoldersByName(FOLDER_NAME);
  return it.hasNext() ? it.next() : DriveApp.createFolder(FOLDER_NAME);
}

function getFileByName_(folder, fileName) {
  const it = folder.getFilesByName(fileName);
  return it.hasNext() ? it.next() : null;
}

function jsonOut_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}

function sha256Hex_(input) {
  const bytes = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, String(input), Utilities.Charset.UTF_8);
  return bytes
    .map(function (b) {
      const v = b < 0 ? b + 256 : b;
      return (v < 16 ? '0' : '') + v.toString(16);
    })
    .join('');
}

function normalizeEmail_(raw) {
  return String(raw || '').trim().toLowerCase();
}

function isValidEmail_(email) {
  return /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/.test(email);
}

function generateSixDigitOtp_() {
  // Combine UUID entropy + timestamp + Math.random for unpredictable 6-digit OTP (100000..999999)
  const seed = Utilities.getUuid() + ':' + Date.now() + ':' + Math.random();
  const digest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, seed, Utilities.Charset.UTF_8);
  const num =
    (((digest[0] & 0xff) << 24) |
      ((digest[1] & 0xff) << 16) |
      ((digest[2] & 0xff) << 8) |
      (digest[3] & 0xff)) >>>
    0;
  return String(100000 + (num % 900000));
}

function otpCacheKey_(email) {
  return 'RFDB_OTP_' + sha256Hex_(email).slice(0, 32);
}

function handleSendEmailOtp_(body, expectedSecret) {
  const email = normalizeEmail_(body.email);
  if (!isValidEmail_(email)) {
    return jsonOut_({ ok: false, error: 'INVALID_EMAIL', message: 'Please provide a valid email address.' });
  }

  const fullName = String(body.fullName || '').trim() || 'Rider';
  const purpose = String(body.purpose || 'verification').trim().toLowerCase();
  const isReset = purpose === 'password_reset';
  const cache = CacheService.getScriptCache();
  const key = otpCacheKey_(email);

  // Cooldown guard against accidental rapid double-taps
  const existingRaw = cache.get(key);
  if (existingRaw) {
    try {
      const existing = JSON.parse(existingRaw);
      const elapsed = Date.now() - Number(existing.sentAt || 0);
      if (elapsed < OTP_RESEND_COOLDOWN_MS) {
        const waitSec = Math.ceil((OTP_RESEND_COOLDOWN_MS - elapsed) / 1000);
        return jsonOut_({
          ok: false,
          error: 'RATE_LIMITED',
          message: 'Please wait ' + waitSec + 's before requesting another OTP.',
          retryAfterSeconds: waitSec,
        });
      }
    } catch (_) {}
  }

  const otp = generateSixDigitOtp_();
  const otpHash = sha256Hex_(otp + ':' + email + ':' + (expectedSecret || 'rideflow'));
  const nowMs = Date.now();
  const record = {
    hash: otpHash,
    purpose: purpose,
    sentAt: nowMs,
    expiresAt: nowMs + OTP_TTL_SECONDS * 1000,
    attempts: 0,
  };
  cache.put(key, JSON.stringify(record), OTP_TTL_SECONDS);

  const subject = isReset
    ? 'RideFlow Password Reset OTP: ' + otp
    : 'Your RideFlow Verification Code: ' + otp;

  const heading = isReset ? 'Password Reset Verification' : 'Verify Your Email Address';
  const intro = isReset
    ? 'Use the 6-digit code below to reset your RideFlow India account password.'
    : 'Welcome to RideFlow India! Use the 6-digit verification code below to verify your email address.';

  const spacedOtp = otp.split('').join(' ');
  const plainBody =
    'Hi ' + fullName + ',\n\n' +
    intro + '\n\n' +
    'Your 6-digit OTP: ' + otp + '\n\n' +
    'This code expires in 10 minutes. For your security, never share this OTP with anyone.\n\n' +
    'Regards,\nRideFlow India Support (' + SENDER_FALLBACK_EMAIL + ')';

  const htmlBody =
    '<div style="font-family:Arial,Helvetica,sans-serif;max-width:520px;margin:0 auto;padding:24px;background:#f8fafc;border-radius:14px;border:1px solid #e2e8f0;">' +
    '  <div style="background:#0f172a;color:#ffffff;padding:18px 22px;border-radius:10px;text-align:center;">' +
    '    <div style="font-size:20px;font-weight:800;letter-spacing:0.5px;">RideFlow India</div>' +
    '    <div style="font-size:12px;color:#93c5fd;margin-top:4px;">' + heading + '</div>' +
    '  </div>' +
    '  <div style="background:#ffffff;padding:24px;margin-top:16px;border-radius:10px;border:1px solid #e2e8f0;">' +
    '    <p style="margin:0 0 12px;color:#0f172a;font-size:15px;">Hi <strong>' + fullName.replace(/[<>&]/g, '') + '</strong>,</p>' +
    '    <p style="margin:0 0 20px;color:#475569;font-size:14px;line-height:1.5;">' + intro + '</p>' +
    '    <div style="background:#eff6ff;border:2px dashed #2563eb;border-radius:12px;padding:18px;text-align:center;margin:0 0 20px;">' +
    '      <div style="font-size:11px;font-weight:700;color:#1d4ed8;text-transform:uppercase;letter-spacing:1px;">One-Time Verification Code</div>' +
    '      <div style="font-size:32px;font-weight:800;color:#0f172a;letter-spacing:6px;margin-top:8px;">' + spacedOtp + '</div>' +
    '    </div>' +
    '    <p style="margin:0 0 8px;color:#64748b;font-size:12px;">This code is valid for <strong>10 minutes</strong> and can only be used once.</p>' +
    '    <p style="margin:0;color:#dc2626;font-size:12px;font-weight:600;">Do not share this OTP with anyone — RideFlow staff will never ask for it.</p>' +
    '  </div>' +
    '  <p style="text-align:center;color:#94a3b8;font-size:11px;margin:16px 0 0;">Sent by RideFlow India &bull; ' + SENDER_FALLBACK_EMAIL + '</p>' +
    '</div>';

  MailApp.sendEmail({
    to: email,
    subject: subject,
    body: plainBody,
    htmlBody: htmlBody,
    name: SENDER_NAME,
    replyTo: SENDER_FALLBACK_EMAIL,
  });

  const senderEmail = Session.getEffectiveUser().getEmail() || SENDER_FALLBACK_EMAIL;
  return jsonOut_({
    ok: true,
    email: email,
    from: senderEmail,
    purpose: purpose,
    expiresInSeconds: OTP_TTL_SECONDS,
    remainingDailyQuota: MailApp.getRemainingDailyQuota(),
  });
}

function handleVerifyEmailOtp_(body, expectedSecret) {
  const email = normalizeEmail_(body.email);
  const otp = String(body.otp || '').replace(/\s+/g, '');

  if (!isValidEmail_(email)) {
    return jsonOut_({ ok: false, error: 'INVALID_EMAIL', message: 'Please provide a valid email address.' });
  }
  if (!/^[0-9]{6}$/.test(otp)) {
    return jsonOut_({ ok: false, error: 'INVALID_OTP_FORMAT', message: 'Enter the 6-digit numeric OTP from your email.' });
  }

  const cache = CacheService.getScriptCache();
  const key = otpCacheKey_(email);
  const raw = cache.get(key);
  if (!raw) {
    return jsonOut_({
      ok: false,
      error: 'OTP_EXPIRED',
      message: 'Verification code expired or not found. Please tap Resend Code.',
    });
  }

  const record = JSON.parse(raw);
  if (Date.now() > Number(record.expiresAt || 0)) {
    cache.remove(key);
    return jsonOut_({
      ok: false,
      error: 'OTP_EXPIRED',
      message: 'Verification code has expired. Please tap Resend Code.',
    });
  }

  const attempts = Number(record.attempts || 0);
  if (attempts >= OTP_MAX_ATTEMPTS) {
    cache.remove(key);
    return jsonOut_({
      ok: false,
      error: 'OTP_MAX_ATTEMPTS',
      message: 'Too many incorrect attempts. Please request a new OTP.',
    });
  }

  const candidateHash = sha256Hex_(otp + ':' + email + ':' + (expectedSecret || 'rideflow'));
  if (candidateHash !== record.hash) {
    record.attempts = attempts + 1;
    const remainingSec = Math.max(10, Math.ceil((Number(record.expiresAt) - Date.now()) / 1000));
    cache.put(key, JSON.stringify(record), remainingSec);
    const remainingAttempts = Math.max(0, OTP_MAX_ATTEMPTS - record.attempts);
    return jsonOut_({
      ok: false,
      error: 'OTP_INVALID',
      message:
        remainingAttempts > 0
          ? 'Incorrect 6-digit OTP. ' + remainingAttempts + ' attempt(s) remaining.'
          : 'Too many incorrect attempts. Please request a new OTP.',
      remainingAttempts: remainingAttempts,
    });
  }

  // Single-use OTP: invalidate immediately upon successful verification
  cache.remove(key);
  return jsonOut_({
    ok: true,
    verified: true,
    email: email,
    purpose: record.purpose || 'verification',
  });
}

function doPost(e) {
  const lock = LockService.getScriptLock();
  lock.waitLock(25000);
  try {
    const body = JSON.parse((e.postData && e.postData.contents) || '{}');
    const props = PropertiesService.getScriptProperties();

    // Verify shared app secret if configured in Script Properties
    const expectedSecret = (props.getProperty('RFDB_APP_SECRET') || '').trim();
    if (expectedSecret && String(body.secret || '').trim() !== expectedSecret) {
      return jsonOut_({ ok: false, error: 'UNAUTHORIZED' });
    }

    const action = String(body.action || '').trim();

    if (action === 'send_email_otp') {
      return handleSendEmailOtp_(body, expectedSecret);
    }

    if (action === 'verify_email_otp') {
      return handleVerifyEmailOtp_(body, expectedSecret);
    }

    const folder = getOrCreateFolder_();

    if (action === 'read') {
      const fileName = String(body.fileName || DEFAULT_DB_FILE);
      const file = getFileByName_(folder, fileName);
      const rev = Number(props.getProperty(REV_PROP_KEY) || '0');
      const content = file ? file.getBlob().getDataAsString('UTF-8') : '';
      return jsonOut_({ ok: true, rev: rev, fileName: fileName, content: content });
    }

    if (action === 'write') {
      const fileName = String(body.fileName || DEFAULT_DB_FILE);
      const currentRev = Number(props.getProperty(REV_PROP_KEY) || '0');
      const expectedRev = Number(body.expectedRev);
      const file = getFileByName_(folder, fileName);

      if (expectedRev !== currentRev) {
        const latestContent = file ? file.getBlob().getDataAsString('UTF-8') : '';
        return jsonOut_({
          ok: false,
          error: 'CONFLICT',
          rev: currentRev,
          fileName: fileName,
          content: latestContent,
        });
      }

      const content = String(body.content || '');
      if (file) {
        file.setContent(content);
      } else {
        folder.createFile(fileName, content, MimeType.PLAIN_TEXT);
      }
      const nextRev = currentRev + 1;
      props.setProperty(REV_PROP_KEY, String(nextRev));
      return jsonOut_({ ok: true, rev: nextRev, fileName: fileName, size: content.length });
    }

    if (action === 'save') {
      const fileName = String(body.fileName || '');
      const content = String(body.content || '');
      if (!fileName) return jsonOut_({ ok: false, error: 'Missing fileName' });
      let file = getFileByName_(folder, fileName);
      if (file) {
        file.setContent(content);
      } else {
        file = folder.createFile(fileName, content, MimeType.PLAIN_TEXT);
      }
      return jsonOut_({ ok: true, fileId: file.getId(), fileName: file.getName(), size: content.length });
    }

    if (action === 'get') {
      const fileName = String(body.fileName || '');
      const file = getFileByName_(folder, fileName);
      if (!file) return jsonOut_({ ok: false, error: 'NOT_FOUND', fileName: fileName });
      return jsonOut_({
        ok: true,
        fileId: file.getId(),
        fileName: file.getName(),
        content: file.getBlob().getDataAsString('UTF-8'),
      });
    }

    if (action === 'list') {
      const files = [];
      const it = folder.getFiles();
      while (it.hasNext()) {
        const f = it.next();
        files.push({
          id: f.getId(),
          name: f.getName(),
          size: f.getSize(),
          lastUpdated: f.getLastUpdated().toISOString(),
        });
      }
      return jsonOut_({ ok: true, folder: FOLDER_NAME, files: files });
    }

    return jsonOut_({ ok: false, error: 'Invalid action' });
  } catch (err) {
    return jsonOut_({ ok: false, error: String(err && err.message ? err.message : err) });
  } finally {
    lock.releaseLock();
  }
}
