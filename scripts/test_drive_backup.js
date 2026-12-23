#!/usr/bin/env node
/**
 * RideFlow — Encrypted `rideflow.rfdb` Google Drive Round-Trip & Conflict Verification Script
 * Target Google Drive Account : reneu.ev@gmail.com
 * Target Folder               : RideFlow_Data
 * Custom DB File              : rideflow.rfdb
 * Wire Format                 : RFDB1|<base64_iv>|<base64_ciphertext_and_tag>  (AES-256-GCM)
 *
 * End-to-end verification steps:
 *  1. Read `rideflow.rfdb` via `{ action: "read", secret }` (or initialize empty v1 payload if empty).
 *  2. Encrypt with `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>` using `BACKUP_ENCRYPTION_KEY`,
 *     write with `expectedRev`, and confirm `rev` increments.
 *  3. Read `rideflow.rfdb` back, decrypt, and verify exact byte-for-byte JSON match.
 *  4. Send a simulated stale `expectedRev` write to confirm optimistic concurrency `CONFLICT`
 *     handling returns `{ ok: false, error: "CONFLICT", rev, content }`.
 *  5. List files in `RideFlow_Data` (does NOT delete any existing files!).
 *
 * Usage:
 *   node scripts/test_drive_backup.js
 */

'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const FORMAT_PREFIX = 'RFDB1';
const IV_LENGTH = 12;
const AUTH_TAG_LENGTH = 16;

function loadEnvFiles() {
  const candidates = [
    path.join(__dirname, '..', 'functions', '.env'),
    path.join(__dirname, '.env'),
    path.join(__dirname, '..', '.env'),
  ];
  for (const envPath of candidates) {
    if (!fs.existsSync(envPath)) continue;
    const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
    for (const rawLine of lines) {
      const line = rawLine.trim();
      if (!line || line.startsWith('#')) continue;
      const eq = line.indexOf('=');
      if (eq <= 0) continue;
      const key = line.slice(0, eq).trim();
      let val = line.slice(eq + 1).trim();
      if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
        val = val.slice(1, -1);
      }
      if (!process.env[key] && val) {
        process.env[key] = val;
      }
    }
  }
}

function parseAes256Key(rawKey) {
  const trimmed = (rawKey || '').trim();
  if (!trimmed) {
    throw new Error('BACKUP_ENCRYPTION_KEY is missing in functions/.env.');
  }
  const buf = /^[0-9a-fA-F]{64}$/.test(trimmed)
    ? Buffer.from(trimmed, 'hex')
    : Buffer.from(trimmed, 'base64');
  if (buf.length !== 32) {
    throw new Error(`Invalid BACKUP_ENCRYPTION_KEY length (${buf.length} bytes). Expected 32 bytes.`);
  }
  return buf;
}

/**
 * Encrypts UTF-8 plaintext into `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>` (AES-256-GCM).
 * Matches `lib/core/storage/rfdb_crypto.dart` byte-for-byte.
 */
function encryptRfdb(plaintext, keyBuf) {
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv('aes-256-gcm', keyBuf, iv, { authTagLength: AUTH_TAG_LENGTH });
  const ciphertext = Buffer.concat([cipher.update(Buffer.from(plaintext, 'utf8')), cipher.final()]);
  const authTag = cipher.getAuthTag();
  const combined = Buffer.concat([ciphertext, authTag]);
  return `${FORMAT_PREFIX}|${iv.toString('base64')}|${combined.toString('base64')}`;
}

/**
 * Decrypts `RFDB1|<base64_iv>|<base64_ciphertext_and_tag>` back to UTF-8 plaintext.
 */
function decryptRfdb(envelope, keyBuf) {
  const parts = String(envelope || '').trim().split('|');
  if (parts.length !== 3 || parts[0] !== FORMAT_PREFIX) {
    throw new Error('Invalid .rfdb envelope (expected RFDB1|<base64_iv>|<base64_ciphertext_and_tag>).');
  }
  const iv = Buffer.from(parts[1], 'base64');
  const combined = Buffer.from(parts[2], 'base64');
  if (iv.length !== IV_LENGTH || combined.length < AUTH_TAG_LENGTH) {
    throw new Error('Corrupt .rfdb payload (invalid IV or auth tag length).');
  }
  const ciphertext = combined.subarray(0, combined.length - AUTH_TAG_LENGTH);
  const authTag = combined.subarray(combined.length - AUTH_TAG_LENGTH);

  const decipher = crypto.createDecipheriv('aes-256-gcm', keyBuf, iv, { authTagLength: AUTH_TAG_LENGTH });
  decipher.setAuthTag(authTag);
  const clear = Buffer.concat([decipher.update(ciphertext), decipher.final()]);
  return clear.toString('utf8');
}

function createEmptyV1Payload() {
  return {
    version: 1,
    updatedAt: new Date().toISOString(),
    users: [],
    drivers: [],
    vehicles: [],
    rides: [],
    bookings: [],
    payments: [],
    safety_reports: [],
    admin_audit_logs: [],
  };
}

async function postToAppsScript(webAppUrl, payload) {
  const res = await fetch(webAppUrl, {
    method: 'POST',
    redirect: 'follow',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/plain;q=0.9',
    },
    body: JSON.stringify(payload),
  });
  const text = await res.text();
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} from Apps Script: ${text.slice(0, 300)}`);
  }
  try {
    return JSON.parse(text);
  } catch {
    throw new Error(`Non-JSON response from Apps Script: ${text.slice(0, 300)}`);
  }
}

async function main() {
  loadEnvFiles();

  const webAppUrl = (process.env.APPS_SCRIPT_WEB_APP_URL || '').trim();
  const appSecret = (process.env.RFDB_APP_SECRET || '').trim();
  const dbFileName = (process.env.RFDB_FILE_NAME || 'rideflow.rfdb').trim();
  const folderName = (process.env.BACKUP_FOLDER_NAME || 'RideFlow_Data').trim();
  const targetEmail = (process.env.TARGET_DRIVE_EMAIL || 'reneu.ev@gmail.com').trim();

  console.log('========================================================================');
  console.log(' RideFlow — Direct Encrypted `.rfdb` Google Drive Verification');
  console.log(` Target Account : ${targetEmail}`);
  console.log(` Target Folder  : ${folderName}`);
  console.log(` Database File  : ${dbFileName}`);
  console.log(` RFDB_APP_SECRET: ${appSecret ? '(configured)' : '(NOT SET — sending empty secret)'}`);
  console.log('========================================================================\n');

  if (!webAppUrl) {
    console.error('[FAIL] APPS_SCRIPT_WEB_APP_URL is missing in functions/.env');
    process.exit(1);
  }
  const keyBuf = parseAes256Key(process.env.BACKUP_ENCRYPTION_KEY);

  // Verify local RFDB1 format encrypt/decrypt first
  const sampleCheck = createEmptyV1Payload();
  const localEnv = encryptRfdb(JSON.stringify(sampleCheck), keyBuf);
  if (!localEnv.startsWith('RFDB1|') || JSON.stringify(JSON.parse(decryptRfdb(localEnv, keyBuf))) !== JSON.stringify(sampleCheck)) {
    console.error('[FAIL] Local RFDB1 AES-256-GCM round-trip failed!');
    process.exit(1);
  }
  console.log(`[PASS] 0. Local RFDB1|<iv>|<ct+tag> AES-256-GCM encryption/decryption verified (${localEnv.length} chars).`);

  // Step 1: Read `rideflow.rfdb` (or initialize empty v1 payload if empty)
  console.log(`\n[INFO] 1. POST action="read" (${dbFileName}) ...`);
  const readResp = await postToAppsScript(webAppUrl, {
    action: 'read',
    secret: appSecret,
    fileName: dbFileName,
  });

  if (!readResp.ok) {
    console.error('[FAIL] 1. Apps Script "read" failed:', JSON.stringify(readResp));
    if (String(readResp.error || '').toLowerCase().includes('secret') || String(readResp.error || '').toLowerCase().includes('unauthorized')) {
      console.error('          -> Set RFDB_APP_SECRET in functions/.env to match your Apps Script secret.');
    } else if (String(readResp.error || '').toLowerCase().includes('action')) {
      console.error('          -> Ensure your deployed Apps Script handles actions: "read", "write", "save", "get", "list".');
    }
    process.exit(1);
  }

  const initialRev = typeof readResp.rev === 'number' ? readResp.rev : Number(readResp.rev || 0);
  const rawExisting = typeof readResp.content === 'string' ? readResp.content.trim() : '';
  let dbPayload;
  if (!rawExisting) {
    dbPayload = createEmptyV1Payload();
    console.log(`[PASS] 1. ${dbFileName} is currently empty (rev=${initialRev}) — initialized empty v1 payload.`);
  } else {
    dbPayload = JSON.parse(decryptRfdb(rawExisting, keyBuf));
    console.log(`[PASS] 1. Read & decrypted existing ${dbFileName} (rev=${initialRev}, version=${dbPayload.version}).`);
  }

  // Step 2: Encrypt with RFDB1|..., write with expectedRev, confirm rev increments
  const updatedPayload = {
    ...createEmptyV1Payload(),
    ...dbPayload,
    version: 1,
    updatedAt: new Date().toISOString(),
  };
  const encryptedRfdb = encryptRfdb(JSON.stringify(updatedPayload), keyBuf);

  console.log(`\n[INFO] 2. POST action="write" (expectedRev=${initialRev}) -> ${dbFileName} ...`);
  const writeResp = await postToAppsScript(webAppUrl, {
    action: 'write',
    secret: appSecret,
    fileName: dbFileName,
    expectedRev: initialRev,
    content: encryptedRfdb,
  });

  if (!writeResp.ok) {
    console.error('[FAIL] 2. Apps Script "write" failed:', JSON.stringify(writeResp));
    process.exit(1);
  }
  const newRev = typeof writeResp.rev === 'number' ? writeResp.rev : Number(writeResp.rev);
  if (!(newRev > initialRev)) {
    console.error(`[FAIL] 2. Expected rev to increment (> ${initialRev}), got ${newRev}`);
    process.exit(1);
  }
  console.log(`[PASS] 2. Wrote RFDB1 encrypted ${dbFileName} — rev incremented ${initialRev} -> ${newRev}!`);

  // Step 3: Read back, decrypt, and verify exact match
  console.log(`\n[INFO] 3. POST action="read" <- verifying round-trip match ...`);
  const verifyReadResp = await postToAppsScript(webAppUrl, {
    action: 'read',
    secret: appSecret,
    fileName: dbFileName,
  });
  if (!verifyReadResp.ok || !verifyReadResp.content) {
    console.error('[FAIL] 3. Verification read failed:', JSON.stringify(verifyReadResp));
    process.exit(1);
  }
  const decryptedBack = JSON.parse(decryptRfdb(verifyReadResp.content, keyBuf));
  if (JSON.stringify(decryptedBack) !== JSON.stringify(updatedPayload)) {
    console.error('[FAIL] 3. Decrypted payload does NOT match what was written!');
    process.exit(1);
  }
  console.log(`[PASS] 3. Read back & decrypted ${dbFileName} (rev=${verifyReadResp.rev}) — EXACT JSON match verified!`);

  // Step 4: Test simulated stale expectedRev write -> must return CONFLICT
  const staleRev = Math.max(0, newRev - 1);
  console.log(`\n[INFO] 4. POST action="write" with STALE expectedRev=${staleRev} (current rev=${newRev}) ...`);
  const conflictResp = await postToAppsScript(webAppUrl, {
    action: 'write',
    secret: appSecret,
    fileName: dbFileName,
    expectedRev: staleRev,
    content: encryptRfdb(JSON.stringify({ ...updatedPayload, updatedAt: 'stale-write-should-reject' }), keyBuf),
  });

  if (conflictResp.ok === false && String(conflictResp.error || '').toUpperCase() === 'CONFLICT') {
    console.log(`[PASS] 4. Stale write properly rejected with CONFLICT (server rev=${conflictResp.rev}, returned latest content=${Boolean(conflictResp.content)})!`);
    if (conflictResp.content) {
      const latestOnConflict = JSON.parse(decryptRfdb(conflictResp.content, keyBuf));
      if (JSON.stringify(latestOnConflict) === JSON.stringify(updatedPayload)) {
        console.log('          Verified conflict response contains latest decryptable RFDB1 payload.');
      }
    }
  } else {
    console.error('[FAIL] 4. Expected { ok: false, error: "CONFLICT" }, got:', JSON.stringify(conflictResp));
    process.exit(1);
  }

  // Step 5: List files in RideFlow_Data (non-destructive)
  console.log(`\n[INFO] 5. POST action="list" (${folderName}) ...`);
  const listResp = await postToAppsScript(webAppUrl, {
    action: 'list',
    secret: appSecret,
  });
  const files = Array.isArray(listResp.files) ? listResp.files : Array.isArray(listResp.data) ? listResp.data : [];
  console.log(`[PASS] 5. Files in ${folderName} (${files.length} file(s)):`);
  for (const f of files) {
    if (typeof f === 'string') {
      console.log(`          - ${f}`);
    } else {
      console.log(`          - ${f.name || f.fileName} | ID: ${f.id || f.fileId || '-'} | Size: ${f.size ?? '-'} bytes`);
    }
  }

  console.log('\n========================================================================');
  console.log(' ALL LIVE `.rfdb` ENCRYPTED DRIVE & CONFLICT CHECKS PASSED!');
  console.log('========================================================================\n');
}

main().catch((err) => {
  console.error('\n[FAIL] RFDB Drive verification failed:', err.message || err);
  process.exit(1);
});
