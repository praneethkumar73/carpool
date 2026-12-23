const FOLDER_NAME = "RideFlow_Data";
const DB_FILE_NAME = "rideflow.rfdb";
const REV_PROPERTY = "RFDB_REV";
const SECRET_PROPERTY = "RFDB_APP_SECRET";

function getOrCreateFolder() {
  const folders = DriveApp.getFoldersByName(FOLDER_NAME);
  return folders.hasNext() ? folders.next() : DriveApp.createFolder(FOLDER_NAME);
}

function getOrCreateDbFile(folder) {
  const files = folder.getFilesByName(DB_FILE_NAME);
  if (files.hasNext()) return files.next();
  return folder.createFile(DB_FILE_NAME, "", MimeType.PLAIN_TEXT);
}

function respond(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function doPost(e) {
  const lock = LockService.getScriptLock();
  try {
    const req = JSON.parse(e.postData.contents);
    const props = PropertiesService.getScriptProperties();
    const expectedSecret = props.getProperty(SECRET_PROPERTY);

    if (!expectedSecret) {
      return respond({ ok: false, error: "Server missing RFDB_APP_SECRET script property" });
    }
    if (req.secret !== expectedSecret) {
      return respond({ ok: false, error: "Unauthorized" });
    }

    lock.waitLock(15000);
    const folder = getOrCreateFolder();

    // 1. Read rideflow.rfdb
    if (req.action === "read") {
      const currentRev = Number(props.getProperty(REV_PROPERTY) || "0");
      const file = getOrCreateDbFile(folder);
      return respond({
        ok: true,
        rev: currentRev,
        fileName: DB_FILE_NAME,
        content: file.getBlob().getDataAsString()
      });
    }

    // 2. Write rideflow.rfdb with optimistic concurrency check (expectedRev)
    if (req.action === "write") {
      const currentRev = Number(props.getProperty(REV_PROPERTY) || "0");
      const file = getOrCreateDbFile(folder);
      if (Number(req.expectedRev) !== currentRev) {
        return respond({
          ok: false,
          error: "CONFLICT",
          rev: currentRev,
          fileName: DB_FILE_NAME,
          content: file.getBlob().getDataAsString()
        });
      }
      file.setContent(req.content || "");
      const nextRev = currentRev + 1;
      props.setProperty(REV_PROPERTY, String(nextRev));
      return respond({
        ok: true,
        rev: nextRev,
        fileName: DB_FILE_NAME
      });
    }

    // 3. Save or overwrite a separate encrypted file (e.g. .enc documents)
    if (req.action === "save") {
      const files = folder.getFilesByName(req.fileName);
      let file;
      if (files.hasNext()) {
        file = files.next();
        file.setContent(req.content || "");
      } else {
        file = folder.createFile(req.fileName, req.content || "", MimeType.PLAIN_TEXT);
      }
      return respond({
        ok: true,
        fileId: file.getId(),
        fileName: file.getName(),
        size: file.getSize()
      });
    }

    // 4. Fetch a separate encrypted file
    if (req.action === "get") {
      const files = folder.getFilesByName(req.fileName);
      if (!files.hasNext()) {
        return respond({ ok: false, error: "File not found" });
      }
      const file = files.next();
      return respond({
        ok: true,
        fileName: file.getName(),
        content: file.getBlob().getDataAsString()
      });
    }

    // 5. List all files in RideFlow_Data
    if (req.action === "list") {
      const files = folder.getFiles();
      const list = [];
      while (files.hasNext()) {
        const f = files.next();
        list.push({ id: f.getId(), name: f.getName(), size: f.getSize() });
      }
      return respond({ ok: true, files: list });
    }

    return respond({ ok: false, error: "Invalid action" });
  } catch (err) {
    return respond({ ok: false, error: err.toString() });
  } finally {
    lock.releaseLock();
  }
}