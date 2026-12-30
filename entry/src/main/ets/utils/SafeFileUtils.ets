import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'SafeFileUtils';
const MAX_SAFE_TEXT_FILE_BYTES = 16 * 1024 * 1024;

export function readFdUtf8Safe(fd: number, maxBytes: number = MAX_SAFE_TEXT_FILE_BYTES): string {
  try {
    const stat = fileIo.statSync(fd);
    if (stat.size <= 0) {
      return '';
    }
    if (stat.size > maxBytes) {
      throw new Error(`FILE_TOO_LARGE:${stat.size}`);
    }
    const totalSize = stat.size;
    const fullBytes = new Uint8Array(totalSize);
    let offset = 0;
    while (offset < totalSize) {
      const chunkLen = Math.min(65536, totalSize - offset);
      const chunkBuf = new ArrayBuffer(chunkLen);
      const readCount = fileIo.readSync(fd, chunkBuf, { offset: offset, length: chunkLen });
      if (readCount <= 0) {
        break;
      }
      fullBytes.set(new Uint8Array(chunkBuf, 0, readCount), offset);
      offset += readCount;
    }
    const decoder = util.TextDecoder.create('utf-8');
    return decoder.decodeToString(fullBytes.subarray(0, offset));
  } catch (err) {
    if (err instanceof Error && err.message.startsWith('FILE_TOO_LARGE:')) {
      throw err;
    }
    hilog.warn(DOMAIN, TAG, `readFdUtf8Safe failed: ${JSON.stringify(err)}`);
    return '';
  }
}

export function ensureDirectorySafe(dirPath: string): boolean {
  if (!dirPath) {
    return false;
  }
  try {
    if (!fileIo.accessSync(dirPath)) {
      fileIo.mkdirSync(dirPath, true);
    }
    return true;
  } catch (err) {
    try {
      fileIo.mkdirSync(dirPath, true);
      return true;
    } catch (mkdirErr) {
      hilog.debug(DOMAIN, TAG, `ensureDirectorySafe skipped for ${dirPath}: ${JSON.stringify(mkdirErr)}`);
      return false;
    }
  }
}

export function writeFileAtomically(filePath: string, content: string): boolean {
  if (!filePath) {
    return false;
  }
  const tmpPath = `${filePath}.tmp`;
  let file: fileIo.File | null = null;
  try {
    file = fileIo.openSync(
      tmpPath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
    );
    fileIo.writeSync(file.fd, content);
    try {
      fileIo.fsyncSync(file.fd);
    } catch (fsyncErr) {
      // Ignore fsync unsupported in previewer
    }
    fileIo.closeSync(file.fd);
    file = null;
    fileIo.renameSync(tmpPath, filePath);
    return true;
  } catch (err) {
    hilog.warn(DOMAIN, TAG, `atomic write fallback for ${filePath}: ${JSON.stringify(err)}`);
    if (file) {
      try {
        fileIo.closeSync(file.fd);
      } catch (closeErr) {
        // Ignore
      }
      file = null;
    }
    unlinkFileSafe(tmpPath);
    let directFile: fileIo.File | null = null;
    try {
      directFile = fileIo.openSync(
        filePath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC
      );
      fileIo.writeSync(directFile.fd, content);
      return true;
    } catch (directErr) {
      hilog.error(DOMAIN, TAG, `direct write failed for ${filePath}: ${JSON.stringify(directErr)}`);
      return false;
    } finally {
      if (directFile) {
        try {
          fileIo.closeSync(directFile.fd);
        } catch (closeErr2) {
          // Ignore
        }
      }
    }
  }
}

export function readFileUtf8Safe(filePath: string): string {
  if (!filePath) {
    return '';
  }
  let file: fileIo.File | null = null;
  try {
    if (!fileIo.accessSync(filePath)) {
      return '';
    }
    file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
    return readFdUtf8Safe(file.fd, MAX_SAFE_TEXT_FILE_BYTES);
  } catch (err) {
    hilog.debug(DOMAIN, TAG, `readFileUtf8Safe skipped for ${filePath}: ${JSON.stringify(err)}`);
    return '';
  } finally {
    if (file) {
      try {
        fileIo.closeSync(file.fd);
      } catch (closeErr) {
        // Ignore
      }
    }
  }
}

export function unlinkFileSafe(filePath: string): void {
  if (!filePath) {
    return;
  }
  try {
    if (fileIo.accessSync(filePath)) {
      fileIo.unlinkSync(filePath);
    }
  } catch (err) {
    hilog.debug(DOMAIN, TAG, `unlinkFileSafe skipped for ${filePath}`);
  }
}
