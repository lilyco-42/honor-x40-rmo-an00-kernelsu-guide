/* HONOR RMO-AN00 (Honor X40, SM6375) — GhostLock profile.
 *
 * 5.4.295-qgki-g572a92298ad8: extracted from the kernel Image inside the
 * official full OTA update_full_base.zip (versionId 952699,
 * RMO-LGRP1-CHN 7.1.0.217).  Symbols were recovered with vmlinux-to-elf
 * from the untouched boot.img's kernel (boot v3, kernel at 0x1000).
 *
 * Values are link-time VAs minus kimage_text_base (0xffffffc010080000).
 * Runtime slide is supplied by the perf/memstart leak (memstart.c).
 */
OFFSETS_ENTRY("5.4.295-qgki-g572a92298ad8",
  /* SM6375 kernel physical load: 0xa8000000.  Honor 5.4 stores
   * L + P0_PHYS_OFFSET (0x80000000) in the alias base. */
  .kernel_phys_load=0x128000000, STRUCT_OFFSETS_5_4,
  /* RMO-AN00 / SM6375 task_struct differs from the FNE-AN00 (SM8350)
   * 5.4 layout used by STRUCT_OFFSETS_5_4.  These values were read
   * directly from 217 vmlinux machine code:
   *   rt_mutex_adjust_prio_chain: pi_lock@0x92c, pi_waiters@0x938,
   *     pi_leftmost@0x940, pi_blocked_on@0x950, usage@0x30, prio@0x11c,
   *     task->sched_task_group@0x448.
   *   rt_mutex_setprio: normal_prio@0x124, pi_top_task read/write@0x948,
   *     prio@0x11c, task_group compare@0x448.
   *   remove_waiter: current->pi_lock@0x92c, pi_blocked_on@0x950.
   *   commit_creds/get_task_cred: real_cred@0x838, cred@0x840.
   *   __get_task_comm: comm@0x850.  __secure_computing: seccomp@0x908.
   *   sched_show_task / __task_pid_nr_ns: pid@0x680, real_parent@0x690,
   *     thread_pid@0x6e8 (tgid is the adjacent 32-bit field @0x684).
   *   __arm64_sys_prctl PR_SET_NO_NEW_PRIVS: atomic_flags@0x648.
   *   try_to_freeze_tasks global process list: tasks@0x580.
   *   selinux_cred_getsecid: cred->security@0x78; cap_capset confirms
   *     cap_inheritable..cap_ambient@0x28..0x4f (effective starts 0x38). */
  .task_prio=0x11C, .task_normal_prio=0x124,
  .task_sched_task_group=0x448,
  .task_pi_lock=0x92C, .task_pi_waiters=0x938,
  .task_pi_top_task=0x948, .task_pi_blocked_on=0x950,
  .task_pid=0x680, .task_tgid=0x684, .task_real_parent=0x690,
  .task_real_cred=0x838, .task_cred=0x840, .task_comm=0x850,
  .task_seccomp=0x908,
  .task_atomic_flags=0x648, .task_tasks=0x580,
  .task_usage=0x30,
  .kimage_text_base=0xffffffc010080000ULL,
  .off_init_task=0x02CDC940,
  .off_init_cred=0x02CE8098,
  .off_init_uts_ns=0x02CDC708,
  .off_empty_zero_page=0x02ECB000,
  .off_root_task_group=0x02EDBF00,
  /* selinux_state at 0x02ECA000; enforcing is field +1 */
  .off_selinux_enforcing=0x02ECA001,
  .off_sig_enforce=0x02CF55E0,
  .off_kptr_restrict=0x02C77C48,
  .off_selinux_blob_sizes=0x026ACBF4,
  .off_security_hook_heads=0x026AC578,
  .off_kmalloc_caches=0x026AC0D8,
  .off_anon_pipe_buf_ops=0x02557538,
  .off_ashmem_misc_fops=0x02CC6D20,
  .off_ashmem_fops=0x025306C0,
  .off_ashmem_ioctl=0x0013BB38,
  .off_ashmem_compat_ioctl=0x0013C6CC,
  .off_ashmem_mmap=0x0013C718,
  .off_ashmem_open=0x0013C898,
  .off_ashmem_release=0x0013C908,
  .off_ashmem_show_fdinfo=0x0013CA1C,
  .off_configfs_read_iter=0x0056748C,
  .off_configfs_bin_write_iter=0x00567AA8,
  .off_copy_splice_read=0x004F22D4,
  .off_noop_llseek=0x004A5C24,
  .off_cap_capable_active=0,
  .off_slide_nfulnl_logger=0x02C6AB00,
  /* loggers[0][1] = loggers symbol 0x02C72AF0 + 8 */
  .off_slide_loggers_0_1=0x02C72AF8,
  .off_slide_boot_id=0x0312A2E1,
  .off_system_unbound_wq=0x02C6F5F0,
  .off_call_usermodehelper_exec_work=0x002867F0,
  .cfg_page_off=0x10,
  .cfg_needs_read_fill_off=0x48,
  .cfg_bin_buffer_off=0x50,
  .cfg_bin_buffer_size_off=0x58,
  .cfg_cb_max_size_off=0x5C,
  .cred_uid_off=4,
  .cred_securebits_off=0x24,
  .cred_caps_off=0x28,
  .cred_security_off=0x78,
  .fops_no_iter=1,
  .mcast_route=1,
  .dm_va_absolute=1,
),
