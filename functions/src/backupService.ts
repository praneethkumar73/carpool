import * as admin from 'firebase-admin';
import { compressAndEncryptJson, parseAes256Key } from './crypto';
import {
  AppsScriptDriveConfig,
  DEFAULT_BACKUP_FOLDER_NAME,
  DEFAULT_TARGET_DRIVE_EMAIL,
  DriveUploadResult,
  uploadEncryptedBackup,
} from './driveClient';

const BACKUP_COLLECTIONS = [
  'users',
  'drivers',
  'vehicles',
  'rides',
  'bookings',
  'payments',
  'safety_reports',
  'admin_audit_logs',
] as const;

/**
 * Recursively converts Firestore Timestamp, GeoPoint, and DocumentReference instances
 * into deterministic plain JSON values.
 */
function serializeFirestoreValue(val: unknown): unknown {
  if (val === null || val === undefined) return val;
  if (val instanceof admin.firestore.Timestamp) {
    return val.toDate().toISOString();
  }
  if (val instanceof admin.firestore.GeoPoint) {
    return { lat: val.latitude, lng: val.longitude };
  }
  if (val instanceof admin.firestore.DocumentReference) {
    return val.path;
  }
  if (Array.isArray(val)) {
    return val.map(serializeFirestoreValue);
  }
  if (typeof val === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(val as Record<string, unknown>)) {
      out[k] = serializeFirestoreValue(v);
    }
    return out;
  }
  return val;
}

export interface BackupRunSummary extends DriveUploadResult {
  exportedAt: string;
  collectionCounts: Record<string, number>;
  manifestEntriesCount: number;
}

/**
 * Exports all 8 RideFlow Firestore collections (including `rides/{rideId}/manifest` subcollections),
 * compresses & encrypts the JSON bundle using AES-256-GCM, Base64-encodes the ciphertext, and POSTs it
 * to the Google Apps Script Web App (`APPS_SCRIPT_WEB_APP_URL`) saving into `RideFlow_Data`.
 */
export async function runEncryptedFirestoreDriveBackup(params: {
  db: admin.firestore.Firestore;
  encryptionKeyRaw: string;
  driveConfig: AppsScriptDriveConfig;
  triggeredBy: string;
}): Promise<BackupRunSummary> {
  const exportedAt = new Date().toISOString();
  const targetEmail = params.driveConfig.targetDriveEmail || DEFAULT_TARGET_DRIVE_EMAIL;
  const folderName = params.driveConfig.backupFolderName || DEFAULT_BACKUP_FOLDER_NAME;

  const collectionsData: Record<string, Record<string, unknown>> = {};
  const collectionCounts: Record<string, number> = {};
  let manifestEntriesCount = 0;

  for (const colName of BACKUP_COLLECTIONS) {
    const snap = await params.db.collection(colName).get();
    const docsMap: Record<string, unknown> = {};

    for (const doc of snap.docs) {
      const serialized = serializeFirestoreValue(doc.data()) as Record<string, unknown>;

      // Also export the nested `manifest` subcollection for every ride document
      if (colName === 'rides') {
        const manifestSnap = await doc.ref.collection('manifest').get();
        const manifestDocs: Record<string, unknown> = {};
        for (const mDoc of manifestSnap.docs) {
          manifestDocs[mDoc.id] = serializeFirestoreValue(mDoc.data());
          manifestEntriesCount += 1;
        }
        serialized['_manifest'] = manifestDocs;
      }

      docsMap[doc.id] = serialized;
    }

    collectionsData[colName] = docsMap;
    collectionCounts[colName] = snap.size;
  }

  const bundle = {
    app: 'RideFlow',
    schemaVersion: 1,
    targetDriveEmail: targetEmail,
    exportedAt,
    triggeredBy: params.triggeredBy,
    collectionCounts,
    manifestEntriesCount,
    collections: collectionsData,
  };

  const aesKey = parseAes256Key(params.encryptionKeyRaw);
  const encryptedBuffer = compressAndEncryptJson(bundle, aesKey);

  const stamp = exportedAt.replace(/[:.]/g, '-').slice(0, 19);
  const fileName = `rideflow_backup_${stamp}Z.enc`;

  const uploadRes = await uploadEncryptedBackup(
    {
      webAppUrl: params.driveConfig.webAppUrl,
      targetDriveEmail: targetEmail,
      backupFolderName: folderName,
    },
    {
      fileName,
      encryptedBuffer,
    },
  );

  // Record immutable backup audit event in `admin_audit_logs`
  await params.db.collection('admin_audit_logs').add({
    adminUserId: params.triggeredBy,
    actionTaken: 'ENCRYPTED_GOOGLE_DRIVE_BACKUP',
    targetEntityId: uploadRes.fileId,
    reasonNote: `Uploaded ${uploadRes.fileName} (${uploadRes.sizeBytes} bytes) to ${uploadRes.folderName} via Apps Script Web App for ${targetEmail}`,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
  });

  return {
    ...uploadRes,
    exportedAt,
    collectionCounts,
    manifestEntriesCount,
  };
}
