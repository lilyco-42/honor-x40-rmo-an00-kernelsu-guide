#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/init.h>
static unsigned long fn;
static unsigned int appid = 10073;
module_param(fn, ulong, 0);
static inline unsigned long kcall1(void *f, unsigned long a0) {
    register unsigned long x0 asm("x0") = a0;
    register unsigned long x1 asm("x1") = 0;
    register unsigned long x9 asm("x9") = (unsigned long)f;
    asm volatile("mov x8, x9\n\tblr x8" : "+r"(x0), "+r"(x1), "+r"(x9) : : "x2","x3","x4","x5","x6","x7","x8","x10","x11","x12","x13","x14","x15","x16","x17","lr","cc","memory");
    return x0;
}
static int __init sm_init(void) {
    pr_info("rmo_setmgr: fn=0x%lx appid=%u\n", fn, appid);
    if (fn) kcall1((void *)fn, appid);
    return 0;
}
static void __exit sm_exit(void) { pr_info("rmo_setmgr: exit\n"); }
module_init(sm_init); module_exit(sm_exit);
MODULE_LICENSE("GPL");
