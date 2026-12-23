import * as crypto from 'crypto';
import * as zlib from 'zlib';

const MAGIC_HEADER = Buffer.from('RFBK', 'ascii'); // RideFlow Backup envelope magic
const FORMAT_VERSION = 0x01;
const IV_LENGTH_BYTES = 12; // Standard 96-bit GCM nonce
const AUTH_TAG_LENGTH_BYTES = 16; // Standard 128-bit GCM authentication tag
const AAD = Buffer.from('RideFlow-Firestore-Backup-v1', 'utf8');

/**
 * Parses a 32-byte (256-bit) encryption key from either a 64-char hex string
 * or a Base64-encoded string loaded from Firebase Secret Manager / `.env`.
 */
export function parseAes256Key(rawKey: string): Buffer {
  const trimmed = rawKey.trim();
  if (!trimmed) {
    throw new Error('BACKUP_ENCRYPTION_KEY is empty. Provision a 32-byte AES-256 key in Firebase Secret Manager or .env.');
  }

  let keyBuf: Buffer;
  if (/^[0-9a-fA-F]{64}$/.test(trimmed)) {
    keyBuf = Buffer.from(trimmed, 'hex');
  } else {
    keyBuf = Buffer.from(trimmed, 'base64');
  }

  if (keyBuf.length !== 32) {
    throw new Error(`Invalid AES-256 key length: expected 32 bytes, got ${keyBuf.length} bytes.`);
  }
  return keyBuf;
}

/**
 * Compresses any JSON-serializable object with Gzip and encrypts it using AES-256-GCM.
 * Binary envelope format:
 *   [4B Magic 'RFBK'] [1B Version 0x01] [12B IV] [16B AuthTag] [NB Ciphertext]
 */
export function compressAndEncryptJson(payload: unknown, key: Buffer): Buffer {
  if (key.length !== 32) {
    throw new Error('AES-256-GCM requires a 32-byte key.');
  }
  const jsonBytes = Buffer.from(JSON.stringify(payload), 'utf8');
  const compressed = zlib.gzipSync(jsonBytes, { level: zlib.constants.Z_BEST_COMPRESSION });

  const iv = crypto.randomBytes(IV_LENGTH_BYTES);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv, {
    authTagLength: AUTH_TAG_LENGTH_BYTES,
  });
  cipher.setAAD(AAD);

  const encrypted = Buffer.concat([cipher.update(compressed), cipher.final()]);
  const authTag = cipher.getAuthTag();

  return Buffer.concat([
    MAGIC_HEADER,
    Buffer.from([FORMAT_VERSION]),
    iv,
    authTag,
    encrypted,
  ]);
}

/**
 * Authenticates, decrypts (AES-256-GCM), and Gunzip-decompresses a `.enc` backup buffer
 * back into the exact original JSON object.
 */
export function decryptAndDecompressJson<T = unknown>(encryptedBuffer: Buffer, key: Buffer): T {
  const minLength = MAGIC_HEADER.length + 1 + IV_LENGTH_BYTES + AUTH_TAG_LENGTH_BYTES;
  if (encryptedBuffer.length < minLength) {
    throw new Error('Corrupt backup file: payload shorter than envelope header.');
  }

  const magic = encryptedBuffer.subarray(0, 4);
  if (!magic.equals(MAGIC_HEADER)) {
    throw new Error('Invalid backup file header (expected RFBK).');
  }

  const version = encryptedBuffer[4];
  if (version !== FORMAT_VERSION) {
    throw new Error(`Unsupported backup envelope version: ${version}`);
  }

  const ivStart = 5;
  const tagStart = ivStart + IV_LENGTH_BYTES;
  const cipherStart = tagStart + AUTH_TAG_LENGTH_BYTES;

  const iv = encryptedBuffer.subarray(ivStart, tagStart);
  const authTag = encryptedBuffer.subarray(tagStart, cipherStart);
  const ciphertext = encryptedBuffer.subarray(cipherStart);

  const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv, {
    authTagLength: AUTH_TAG_LENGTH_BYTES,
  });
  decipher.setAAD(AAD);
  decipher.setAuthTag(authTag);

  const compressed = Buffer.concat([decipher.update(ciphertext), decipher.final()]);
  const jsonBytes = zlib.gunzipSync(compressed);
  return JSON.parse(jsonBytes.toString('utf8')) as T;
}
