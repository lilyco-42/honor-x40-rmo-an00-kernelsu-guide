#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/init.h>
#include <linux/cred.h>
#include <linux/sched.h>
static unsigned long kln;
module_param(kln, ulong, 0);
static inline unsigned long kcall1(void *fn, unsigned long a0) {
    register unsigned long x0 asm("x0") = a0;
    register unsigned long x1 asm("x1") = 0;
    register unsigned long x9 asm("x9") = (unsigned long)fn;
    asm volatile("mov x8, x9\n\tblr x8" : "+r"(x0), "+r"(x1), "+r"(x9) : : "x2","x3","x4","x5","x6","x7","x8","x10","x11","x12","x13","x14","x15","x16","x17","lr","cc","memory");
    return x0;
}
static int __init gf_init(void) {
    struct cred *ic;
    unsigned long old_gid, old_suid, old_sgid, old_fsuid, old_fsgid, old_egid;
    if (!kln) return -EINVAL;
    ic = (struct cred *)kcall1((void *)kln, (unsigned long)"init_cred");
    if (!ic) { pr_err("rmo_gidfix: init_cred lookup failed\n"); return -ENOENT; }
    old_gid = ic->gid.val; old_egid = ic->egid.val; old_sgid = ic->sgid.val;
    old_fsuid = ic->fsuid.val; old_fsgid = ic->fsgid.val; old_suid = ic->suid.val;
    pr_info("rmo_gidfix: init_cred=%px uid=%u gid=%u suid=%u sgid=%u euid=%u egid=%u fsuid=%u fsgid=%u\n",
            ic, ic->uid.val, (unsigned)old_gid, ic->suid.val, (unsigned)old_sgid,
            ic->euid.val, (unsigned)old_egid, (unsigned)old_fsuid, (unsigned)old_fsgid);
    if (old_gid != 0 || old_sgid != 0 || old_egid != 0) {
        ic->gid = GLOBAL_ROOT_GID; ic->sgid = GLOBAL_ROOT_GID; ic->egid = GLOBAL_ROOT_GID;
        ic->fsgid = GLOBAL_ROOT_GID;
        if (old_suid) ic->suid = GLOBAL_ROOT_UID;
        if (old_fsuid) ic->fsuid = GLOBAL_ROOT_UID;
        pr_info("rmo_gidfix: fixed init_cred gids to 0\n");
    }
    return 0;
}
static void __exit gf_exit(void) { pr_info("rmo_gidfix: exit\n"); }
module_init(gf_init); module_exit(gf_exit);
MODULE_LICENSE("GPL");
