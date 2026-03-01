#define _GNU_SOURCE

#include <errno.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <sys/mount.h>
#include <linux/limits.h>
#include <unistd.h>
#include <string.h>

#include "cmdline.h"

pid_t child_proc = -1;
struct gengetopt_args_info args_info;
#define CAP_SYS_ADMIN_IDX 21
#define CAP_SYS_ADMIN_BIT (1ULL << CAP_SYS_ADMIN_IDX)

static void cleanupMounts() {
    if (umount("/data") != 0) {
      perror("umount /data");
    };
    if (umount("/dev") != 0) {
      perror("umount /dev");
    }
    if (umount("/proc") != 0) {
      perror("umount /proc");
    }
}

static void intHan(int signum) {
    if (child_proc != -1) {
        kill(child_proc, SIGKILL);
    }
    cleanupMounts();
}

int has_cap_sys_admin() {
    FILE *fp;
    char line[256];
    unsigned long long cap_eff = 0;
    int found_cap_eff = 0;

    fp = fopen("/proc/self/status", "r");
    if (fp == NULL) {
        return 0;
    }

    while (fgets(line, sizeof(line), fp) != NULL) {
        if (strncmp(line, "CapEff:", 7) == 0) {
            char *value_str = line + 7;
            while (*value_str == '\t' || *value_str == ' ') {
                value_str++;
            }
            cap_eff = strtoull(value_str, NULL, 16);
            found_cap_eff = 1;
            break;
        }
    }

    fclose(fp);

    if (!found_cap_eff) {
        return 0;
    }

    if (cap_eff & CAP_SYS_ADMIN_BIT) {
        return 1;
    } else {
        return 0;
    }
}

int main(int argc, char *argv[], char *envp[]) {
    cmdline_parser(argc, argv, &args_info);
    if (signal(SIGINT, intHan) == SIG_ERR) {
        perror("signal");
        return 1;
    }
    char data_path[PATH_MAX];
    char dev_path[PATH_MAX];

    char* main_executable = getenv("MAIN_EXECUTABLE");
    if (main_executable == NULL) {
      perror("main_executable");
      return 1;
    }

    char* rootfs_path = getenv("MAIN_ROOTFS");
    if (rootfs_path == NULL) {
      perror("rootfs_path");
      return 1;
    }

    snprintf(data_path, sizeof(data_path), "%s/data", rootfs_path);
    printf("data_path: %s\n", data_path);
    if (mount(args_info.base_dir_arg, data_path, NULL, MS_BIND, NULL) != 0) {
      perror("mount");
      return 1;
    }

    snprintf(dev_path, sizeof(dev_path), "%s/dev", rootfs_path);
    printf("dev_path: %s\n", dev_path);
    char *host_dev = getenv("DEV_DIR");
    printf("host_dev: %s\n", host_dev);
    if (host_dev == NULL) {
      printf("DEV_DIR is null\n");
      return 1;
    }
    if (mount(host_dev, dev_path, NULL, MS_BIND, NULL) != 0) {
      perror("mount");
      return 1;
    }

    if (chdir(rootfs_path) != 0) {
        perror("chdir");
        return 1;
    }
    if (chroot("./") != 0) {
        perror("chroot");
        return 1;
    }
    mount("proc", "/proc", "proc", 0, NULL);
    mknod("/dev/urandom", S_IFCHR | 0666, makedev(0x1, 0x9));
    mknod("/dev/null",    S_IFCHR | 0666, makedev(1, 3));
    mknod("/dev/zero",    S_IFCHR | 0666, makedev(1, 5));
    mknod("/dev/random",  S_IFCHR | 0666, makedev(1, 8));
    symlink("/proc/self/fd/0", "/dev/stdin");
    symlink("/proc/self/fd/1", "/dev/stdout");
    symlink("/proc/self/fd/2", "/dev/stderr");
    symlink("/proc/self/fd", "/dev/fd");


    // chmod("/system/bin/linker64", 0755);
    // chmod("/system/bin/main", 0755);

    if (has_cap_sys_admin()) {
        if (unshare(CLONE_NEWPID)) {
            perror("unshare");
            return 1;
        }
    }

    child_proc = fork();
    if (child_proc == -1) {
        perror("fork");
        return 1;
    }

    if (child_proc > 0) {
        wait(NULL);
        cleanupMounts();
        return 0;
    }

    // Child process logic
    printf("main_executable: %s\n", main_executable);
    printf("rootfs_path: %s\n", rootfs_path);
    printf("args_info.base_dir_arg: %s\n", args_info.base_dir_arg);
    char cwd[PATH_MAX];
    getcwd(cwd, sizeof(cwd));
    printf("Current working dir: %s\n", cwd);

    mkdir(args_info.base_dir_arg, 0777);
    mkdir(strcat(args_info.base_dir_arg, "/mpl_db"), 0777);
    execve(main_executable, argv, envp);
    perror("execve");
    return 1;
}
