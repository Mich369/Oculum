#ifndef OCULUM_UPDATE_LOCK_H_
#define OCULUM_UPDATE_LOCK_H_

#include <dirent.h>
#include <fcntl.h>
#include <limits.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

#include <cerrno>
#include <cstdlib>
#include <string>

namespace oculum {

// Journal prefix is fixed by the writer before the variable-length file list.
// Unknown or pending receipts must go through the recovery helper.
inline bool ReadyForPortableLaunch(const std::string& parent) {
  DIR* stages = opendir(parent.c_str());
  if (!stages) return false;
  bool ready = true;
  while (ready) {
    errno = 0;
    dirent* entry = readdir(stages);
    if (!entry) {
      ready = errno == 0;
      break;
    }
    const std::string name = entry->d_name;
    if (name.compare(0, 20, ".oculum-linux-stage-") != 0) continue;
    const std::string stage = parent + "/" + name;
    struct stat directory;
    if (lstat(stage.c_str(), &directory) != 0 || !S_ISDIR(directory.st_mode) ||
        directory.st_uid != getuid() || (directory.st_mode & 077) != 0) {
      ready = false;
      break;
    }
    const std::string journal = stage + "/transaction.json";
    const int fd = open(journal.c_str(), O_RDONLY | O_NOFOLLOW | O_CLOEXEC |
                                        O_NONBLOCK);
    if (fd < 0) {
      ready = errno == ENOENT;
      continue;
    }
    struct stat receipt;
    char prefix[48];
    const ssize_t count =
        (fstat(fd, &receipt) == 0 && S_ISREG(receipt.st_mode))
            ? read(fd, prefix, sizeof(prefix))
            : -1;
    close(fd);
    if (count <= 0) {
      ready = false;
      break;
    }
    const std::string header(prefix, static_cast<size_t>(count));
    ready = header.find("{\"version\":1,\"phase\":\"committed\",") == 0 ||
            header.find("{\"version\":1,\"phase\":\"rolledBack\",") == 0;
  }
  closedir(stages);
  return ready;
}

inline bool ValidLockDescriptor(int fd, struct stat* info) {
  return fd >= 0 && fstat(fd, info) == 0 && S_ISREG(info->st_mode) &&
         info->st_uid == getuid() && (info->st_mode & 0777) == 0600 &&
         info->st_nlink == 1;
}

inline bool InheritedProbeHasExclusiveLock(int observer) {
  const char* value = getenv("OCULUM_LINUX_PROBE_LOCK_FD");
  if (!value || *value == '\0') return false;
  char* after = nullptr;
  errno = 0;
  const long inherited = strtol(value, &after, 10);
  if (inherited < 3 || inherited > INT_MAX || errno != 0 ||
      after == value || *after != '\0') {
    return false;
  }
  struct stat held, actual;
  const int fd = static_cast<int>(inherited);
  if (!ValidLockDescriptor(fd, &held) ||
      !ValidLockDescriptor(observer, &actual) || held.st_ino != actual.st_ino ||
      held.st_dev != actual.st_dev) {
    return false;
  }
  // A shared lock would allow this independent shared acquisition. Only the
  // updater's inherited exclusive descriptor admits the isolated test process.
  const int check = flock(observer, LOCK_SH | LOCK_NB);
  if (check != -1 || errno != EWOULDBLOCK) return false;
  return fcntl(fd, F_SETFD, FD_CLOEXEC) == 0;
}

inline bool AcquirePortableLaunchLock(bool probe) {
  char executable[PATH_MAX];
  const ssize_t size = readlink("/proc/self/exe", executable, sizeof(executable));
  if (size < 0 || static_cast<size_t>(size) == sizeof(executable)) return !probe;
  std::string path(executable, static_cast<size_t>(size));
  const std::string deleted_suffix = " (deleted)";
  const bool deleted =
      path.size() >= deleted_suffix.size() &&
      path.compare(path.size() - deleted_suffix.size(), deleted_suffix.size(),
                   deleted_suffix) == 0;
  if (deleted) path.erase(path.size() - deleted_suffix.size());
  const std::string tail = "/app/oculum";
  if (path.size() <= tail.size() ||
      path.compare(path.size() - tail.size(), tail.size(), tail) != 0) {
    return !probe;
  }
  if (deleted) return false;
  const std::string parent = path.substr(0, path.size() - tail.size());
  const std::string marker = parent + "/.oculum-linux-portable-v2";
  struct stat info;
  if (lstat(marker.c_str(), &info) != 0) return !probe && errno == ENOENT;
  if (!S_ISREG(info.st_mode)) return false;
  const std::string lock = parent + "/.oculum-linux-update.lock";
  const int fd = open(lock.c_str(), O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC,
                      0600);
  struct stat current;
  if (!ValidLockDescriptor(fd, &current)) {
    if (fd >= 0) close(fd);
    return false;
  }
  if (probe) {
    const bool permitted = InheritedProbeHasExclusiveLock(fd);
    close(fd);
    return permitted;
  }
  if (flock(fd, LOCK_SH | LOCK_NB) != 0 || !ReadyForPortableLaunch(parent)) {
    close(fd);
    return false;
  }
  // Keep the shared lock for the full native application lifetime.
  return true;
}

}  // namespace oculum
#endif  // OCULUM_UPDATE_LOCK_H_
