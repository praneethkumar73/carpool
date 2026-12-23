export const DEFAULT_TARGET_DRIVE_EMAIL = 'reneu.ev@gmail.com';
export const DEFAULT_BACKUP_FOLDER_NAME = 'RideFlow_Data';

export interface AppsScriptDriveConfig {
  webAppUrl: string;
  targetDriveEmail?: string;
  backupFolderName?: string;
}

export interface DriveUploadResult {
  fileId: string;
  fileName: string;
  sizeBytes: number;
  folderName: string;
  targetDriveEmail: string;
  rawResponse: Record<string, unknown>;
}

export interface DriveListedFile {
  id?: string;
  name: string;
  size?: number;
  updatedAt?: string;
  mimeType?: string;
  raw: Record<string, unknown>;
}

/**
 * Posts a JSON action payload to the RideFlow Google Apps Script Web App URL,
 * automatically following Google Apps Script's HTTP 302 echo redirect.
 */
async function postToAppsScript(
  webAppUrl: string,
  payload: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const url = webAppUrl.trim();
  if (!url) {
    throw new Error(
      'APPS_SCRIPT_WEB_APP_URL is not configured. Set it in functions/.env or Firebase Secret Manager.',
    );
  }

  const response = await fetch(url, {
    method: 'POST',
    redirect: 'follow',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/plain;q=0.9',
    },
    body: JSON.stringify(payload),
  });

  const text = await response.text();
  if (!response.ok) {
    throw new Error(`Apps Script HTTP ${response.status}: ${text.slice(0, 300)}`);
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(text);
  } catch {
    throw new Error(`Apps Script returned non-JSON response: ${text.slice(0, 300)}`);
  }

  if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
    const obj = parsed as Record<string, unknown>;
    if (obj.ok === false || obj.success === false || typeof obj.error === 'string') {
      throw new Error(`Apps Script error: ${String(obj.error ?? obj.message ?? text)}`);
    }
    return obj;
  }

  return { data: parsed };
}

/**
 * Encodes an AES-256-GCM encrypted `.enc` Buffer as Base64 and uploads/overwrites it
 * in `RideFlow_Data` via `{ action: "save", fileName, content }`.
 */
export async function uploadEncryptedBackup(
  config: AppsScriptDriveConfig,
  params: {
    fileName: string;
    encryptedBuffer: Buffer;
  },
): Promise<DriveUploadResult> {
  const targetDriveEmail = config.targetDriveEmail || DEFAULT_TARGET_DRIVE_EMAIL;
  const folderName = config.backupFolderName || DEFAULT_BACKUP_FOLDER_NAME;
  const contentBase64 = params.encryptedBuffer.toString('base64');

  const resp = await postToAppsScript(config.webAppUrl, {
    action: 'save',
    fileName: params.fileName,
    content: contentBase64,
  });

  const fileObj = (resp.file && typeof resp.file === 'object' ? resp.file : resp) as Record<string, unknown>;
  const fileId = String(fileObj.fileId ?? fileObj.id ?? 'apps_script_saved');

  return {
    fileId,
    fileName: String(fileObj.fileName ?? fileObj.name ?? params.fileName),
    sizeBytes: params.encryptedBuffer.length,
    folderName: String(resp.folder ?? resp.folderName ?? folderName),
    targetDriveEmail,
    rawResponse: resp,
  };
}

/**
 * Fetches an encrypted `.enc` file back via `{ action: "get", fileName }` and decodes Base64 to Buffer.
 */
export async function fetchEncryptedBackup(
  config: AppsScriptDriveConfig,
  fileName: string,
): Promise<Buffer> {
  const resp = await postToAppsScript(config.webAppUrl, {
    action: 'get',
    fileName,
  });

  const nested = resp.file && typeof resp.file === 'object' ? (resp.file as Record<string, unknown>) : undefined;
  const rawContent = resp.content ?? resp.data ?? nested?.content;
  if (typeof rawContent !== 'string' || rawContent.trim().length === 0) {
    throw new Error(`Apps Script "get" response missing base64 content for "${fileName}": ${JSON.stringify(resp)}`);
  }

  return Buffer.from(rawContent.trim(), 'base64');
}

/**
 * Lists backup files stored in `RideFlow_Data` via `{ action: "list" }`.
 */
export async function listEncryptedBackups(
  config: AppsScriptDriveConfig,
): Promise<DriveListedFile[]> {
  const resp = await postToAppsScript(config.webAppUrl, { action: 'list' });
  const rawList = Array.isArray(resp.files)
    ? resp.files
    : Array.isArray(resp.data)
      ? resp.data
      : [];

  return rawList.map((item) => {
    if (typeof item === 'string') {
      return { name: item, raw: { name: item } };
    }
    const obj = (item && typeof item === 'object' ? item : {}) as Record<string, unknown>;
    return {
      id: obj.id ? String(obj.id) : obj.fileId ? String(obj.fileId) : undefined,
      name: String(obj.name ?? obj.fileName ?? '(unnamed)'),
      size: typeof obj.size === 'number' ? obj.size : Number(obj.size) || undefined,
      updatedAt: obj.lastUpdated
        ? String(obj.lastUpdated)
        : obj.updatedAt
          ? String(obj.updatedAt)
          : obj.modifiedTime
            ? String(obj.modifiedTime)
            : undefined,
      mimeType: obj.mimeType ? String(obj.mimeType) : undefined,
      raw: obj,
    };
  });
}
