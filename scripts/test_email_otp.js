/**
 * RideFlow Email OTP End-to-End Test Script (sent from reneu.ev@gmail.com via Apps Script MailApp)
 *
 * Usage:
 *   node scripts/test_email_otp.js send <recipient@example.com> [Full Name]
 *   node scripts/test_email_otp.js verify <recipient@example.com> <6-digit-otp>
 */

const fs = require('fs');
const path = require('path');

function loadEnv() {
  const envPath = path.join(__dirname, '..', 'functions', '.env');
  const env = {};
  if (fs.existsSync(envPath)) {
    const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
    for (const line of lines) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith('#')) continue;
      const idx = trimmed.indexOf('=');
      if (idx > 0) {
        env[trimmed.slice(0, idx).trim()] = trimmed.slice(idx + 1).trim();
      }
    }
  }
  return env;
}

async function postAppsScript(url, payload) {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify(payload),
    redirect: 'follow',
  });
  const text = await res.text();
  try {
    return { status: res.status, json: JSON.parse(text) };
  } catch {
    return { status: res.status, raw: text.slice(0, 300) };
  }
}

async function main() {
  const env = loadEnv();
  const url = process.env.APPS_SCRIPT_WEB_APP_URL || env.APPS_SCRIPT_WEB_APP_URL;
  const secret = process.env.RFDB_APP_SECRET || env.RFDB_APP_SECRET;

  if (!url) {
    console.error('FAIL: APPS_SCRIPT_WEB_APP_URL not found in functions/.env');
    process.exit(1);
  }

  const mode = (process.argv[2] || 'send').toLowerCase();
  const email = process.argv[3] || env.TARGET_DRIVE_EMAIL || 'reneu.ev@gmail.com';

  if (mode === 'send') {
    const fullName = process.argv[4] || 'RideFlow Tester';
    console.log(`Sending 6-digit OTP email from reneu.ev@gmail.com to ${email}...`);
    const result = await postAppsScript(url, {
      action: 'send_email_otp',
      secret,
      email,
      fullName,
      purpose: 'verification',
    });
    console.log('Response:', JSON.stringify(result, null, 2));
    if (!result.json || !result.json.ok) {
      if (result.json && result.json.error === 'Invalid action') {
        console.error(
          '\nACTION REQUIRED: Deploy the updated scripts/apps_script_rfdb.gs to script.google.com,\n' +
          'run authorizeMailPermission() once, then Deploy -> Manage deployments -> Edit -> New version.'
        );
      }
      process.exit(1);
    }
    console.log(`PASS: OTP email dispatched from ${result.json.from} to ${result.json.email} (expires in ${result.json.expiresInSeconds}s).`);
    console.log(`Next: check inbox and run:\n  node scripts/test_email_otp.js verify ${email} <6-DIGIT-OTP>`);
  } else if (mode === 'verify') {
    const otp = process.argv[4] || '';
    if (!otp) {
      console.error('Usage: node scripts/test_email_otp.js verify <email> <6-digit-otp>');
      process.exit(1);
    }
    console.log(`Verifying OTP for ${email}...`);
    const result = await postAppsScript(url, {
      action: 'verify_email_otp',
      secret,
      email,
      otp,
    });
    console.log('Response:', JSON.stringify(result, null, 2));
    if (!result.json || !result.json.ok || !result.json.verified) {
      process.exit(1);
    }
    console.log(`PASS: Email ${email} verified successfully!`);
  } else {
    console.error('Unknown mode. Use "send" or "verify".');
    process.exit(1);
  }
}

main().catch((err) => {
  console.error('ERROR:', err);
  process.exit(1);
});
