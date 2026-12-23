/**
 * RideFlow Google Apps Script Web App (`RideFlow_Data` folder)
 * Supports direct encrypted `.rfdb` read/write with optimistic concurrency locking (`expectedRev` + `CONFLICT`),
 * plus standalone `.enc` document `save` / `get` / `list`.
 *
 * Deployment steps (as `reneu.ev@gmail.com`):
 * 1. Open script.google.com -> open your existing RideFlow project.
 * 2. Paste this code into `Code.gs`.
 * 3. Project Settings -> Script Properties -> Add property `RFDB_APP_SECRET` = <your-random-secret>
 *    (and put the exact same value in `functions/.env` as `RFDB_APP_SECRET=...`).
 * 4. Deploy -> Manage deployments -> Edit -> New version -> Deploy (keep Execute as: Me, Who has access: Anyone).
 */

const FOLDER_NAME = 'RideFlow_Data';
const DEFAULT_DB_FILE = 'rideflow.rfdb';
const REV_PROP_KEY = 'RFDB_REV';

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
