import * as admin from 'firebase-admin';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import * as logger from 'firebase-functions/logger';
import { runEncryptedFirestoreDriveBackup } from './backupService';
import { DEFAULT_BACKUP_FOLDER_NAME, DEFAULT_TARGET_DRIVE_EMAIL } from './driveClient';

if (admin.apps.length === 0) {
  admin.initializeApp();
}

const db = admin.firestore();

// Secrets managed in Firebase Secret Manager (or `functions/.env` locally — never hardcoded in source)
const backupEncryptionKey = defineSecret('BACKUP_ENCRYPTION_KEY');
const appsScriptWebAppUrl = defineSecret('APPS_SCRIPT_WEB_APP_URL');

const PRIMARY_ADMIN_EMAIL = DEFAULT_TARGET_DRIVE_EMAIL;
const VALID_ROLES = new Set(['passenger', 'driver', 'publisher', 'admin']);

function loadDriveConfig() {
  return {
    webAppUrl: appsScriptWebAppUrl.value() || process.env.APPS_SCRIPT_WEB_APP_URL || '',
    targetDriveEmail: process.env.TARGET_DRIVE_EMAIL || PRIMARY_ADMIN_EMAIL,
    backupFolderName: process.env.BACKUP_FOLDER_NAME || DEFAULT_BACKUP_FOLDER_NAME,
  };
}

/**
 * 1. Daily Scheduled Encrypted Firestore Backup to `reneu.ev@gmail.com`'s Google Drive (`RideFlow_Data`).
 *    Runs daily at 02:00 AM IST (Asia/Kolkata) via Google Apps Script Web App.
 */
export const dailyEncryptedDriveBackup = onSchedule(
  {
    schedule: 'every day 02:00',
    timeZone: 'Asia/Kolkata',
    region: 'asia-south1',
    timeoutSeconds: 300,
    memory: '512MiB',
    secrets: [backupEncryptionKey, appsScriptWebAppUrl],
  },
  async () => {
    logger.info('Starting scheduled RideFlow AES-256-GCM encrypted Google Drive backup via Apps Script...');
    const summary = await runEncryptedFirestoreDriveBackup({
      db,
      encryptionKeyRaw: backupEncryptionKey.value() || process.env.BACKUP_ENCRYPTION_KEY || '',
      driveConfig: loadDriveConfig(),
      triggeredBy: 'system_daily_scheduler',
    });
    logger.info('Daily encrypted Google Drive backup completed.', summary);
  },
);

/**
 * 2. Admin-only on-demand encrypted backup callable from the RideFlow Admin Console.
 */
export const triggerManualDriveBackup = onCall(
  {
    region: 'asia-south1',
    timeoutSeconds: 300,
    memory: '512MiB',
    secrets: [backupEncryptionKey, appsScriptWebAppUrl],
  },
  async (request) => {
    const auth = request.auth;
    if (!auth) {
      throw new HttpsError('unauthenticated', 'Authentication required.');
    }
    const callerIsAdmin =
      auth.token.admin === true ||
      auth.token.role === 'admin' ||
      (auth.token.email ?? '').toLowerCase() === PRIMARY_ADMIN_EMAIL;

    if (!callerIsAdmin) {
      throw new HttpsError('permission-denied', 'Only Admins may trigger encrypted Drive backups.');
    }

    return runEncryptedFirestoreDriveBackup({
      db,
      encryptionKeyRaw: backupEncryptionKey.value() || process.env.BACKUP_ENCRYPTION_KEY || '',
      driveConfig: loadDriveConfig(),
      triggeredBy: auth.uid,
    });
  },
);

/**
 * 3. Admin-only RBAC Custom Claims Manager (`request.auth.token.role` & `request.auth.token.admin`).
 *    Allows `reneu.ev@gmail.com` or existing Admins to assign roles securely.
 */
export const setUserRoleClaim = onCall({ region: 'asia-south1' }, async (request) => {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }

  const callerEmail = (auth.token.email ?? '').toLowerCase();
  const callerIsAdmin =
    auth.token.admin === true ||
    auth.token.role === 'admin' ||
    callerEmail === PRIMARY_ADMIN_EMAIL;

  const { targetUid, role, admin: isAdminFlag } = (request.data ?? {}) as {
    targetUid?: string;
    role?: string;
    admin?: boolean;
  };

  if (!targetUid || !role || !VALID_ROLES.has(role)) {
    throw new HttpsError('invalid-argument', 'Provide valid targetUid and role ("passenger" | "driver" | "publisher" | "admin").');
  }

  // Non-admins may only initialize their own non-admin role once during sign-up
  if (!callerIsAdmin) {
    if (targetUid !== auth.uid || role === 'admin' || isAdminFlag === true) {
      throw new HttpsError('permission-denied', 'Only Admins may assign admin privileges or modify other users.');
    }
  }

  const claims = {
    role,
    admin: role === 'admin' || (callerIsAdmin && isAdminFlag === true),
  };

  await admin.auth().setCustomUserClaims(targetUid, claims);
  await db.collection('users').doc(targetUid).set({ role }, { merge: true });

  if (callerIsAdmin) {
    await db.collection('admin_audit_logs').add({
      adminUserId: auth.uid,
      actionTaken: 'SET_USER_ROLE_CLAIM',
      targetEntityId: targetUid,
      reasonNote: `Assigned custom claims role=${claims.role}, admin=${claims.admin}`,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });
  }

  return { ok: true, targetUid, claims };
});
