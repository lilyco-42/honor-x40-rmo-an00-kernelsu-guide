package com.rmo.ksufdwrapfix;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.List;

/**
 * Offline installer for the RMO-AN00 5.4.295 KernelSU fd-wrapper hotfix.
 *
 * This app deliberately has no INTERNET permission. It embeds the exact
 * patched kernel module and the original module, verifies them in a root
 * script, and only replaces kernelsu.ko in the existing late-load chain.
 */
public final class MainActivity extends Activity {
    private static final String TAG = "KSU_FIX";
    private static final String MODEL = "RMO-AN00";
    private static final String KERNEL = "5.4.295-qgki-g572a92298ad8";
    private static final String MODULE_PATH = "/data/local/tmp/ksu_fne/kernelsu.ko";
    private static final String FIXED_SHA256 =
            "d3a664461c08a6fc3cd07ac58b35b6e816c2eff0b6237fab1237c401e08a2ad6";
    private static final String ORIGINAL_SHA256 =
            "6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3";

    private TextView stateView;
    private TextView resultView;
    private Button installButton;
    private Button rollbackButton;
    private Button rebootButton;
    private boolean supported;
    private boolean busy;
    private File payloadDir;

    private static final class ShellResult {
        final int code;
        final String output;

        ShellResult(int code, String output) {
            this.code = code;
            this.output = output;
        }
    }

    private int dp(int value) {
        return Math.round(TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, value, getResources().getDisplayMetrics()));
    }

    private TextView label(String text, float sizeSp, int color, boolean bold) {
        TextView view = new TextView(this);
        view.setText(text);
        view.setTextSize(TypedValue.COMPLEX_UNIT_SP, sizeSp);
        view.setTextColor(color);
        if (bold) {
            view.setTypeface(Typeface.DEFAULT_BOLD);
        }
        view.setLineSpacing(0f, 1.18f);
        return view;
    }

    private Button actionButton(String text, int background, int textColor) {
        Button button = new Button(this);
        button.setText(text);
        button.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
        button.setAllCaps(false);
        button.setTextColor(textColor);
        button.setBackgroundTintList(ColorStateList.valueOf(background));
        button.setPadding(dp(14), dp(8), dp(14), dp(8));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(10);
        button.setLayoutParams(lp);
        return button;
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        payloadDir = new File(getFilesDir(), "payload");

        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.setBackgroundColor(Color.rgb(244, 248, 245));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(20), dp(24), dp(20), dp(24));
        scroll.addView(root, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        TextView title = label("RMO KernelSU 修复安装器", 25, Color.rgb(18, 61, 40), true);
        root.addView(title);
        TextView subtitle = label("v1.2 · 仅用于 HONOR X40 (RMO-AN00)", 14, Color.rgb(74, 99, 85), false);
        subtitle.setPadding(0, dp(3), 0, dp(16));
        root.addView(subtitle);

        GradientDrawable panelBg = new GradientDrawable();
        panelBg.setColor(Color.WHITE);
        panelBg.setCornerRadius(dp(12));
        panelBg.setStroke(dp(1), Color.rgb(208, 224, 214));
        stateView = label("", 14, Color.rgb(43, 61, 51), false);
        stateView.setPadding(dp(14), dp(13), dp(14), dp(13));
        stateView.setBackground(panelBg);
        root.addView(stateView);

        TextView help = label(
                "用途：修补 RMO 专用 KernelSU 的 TTY fd-wrapper 崩溃。\n" +
                "首次使用：必须先有临时 Root，然后点击下面的按钮打开 KernelSU 管理器，在“超级用户”中搜索“KSU修复安装器”，点开它并打开“超级用户”开关。授权后返回本页再安装。\n" +
                "KernelSU 默认不会弹授权窗口。安装时会自动备份原版并校验哈希。\n" +
                "本工具不会获取 Root，也不会修改 boot / system / vendor 分区。",
                13, Color.rgb(75, 91, 82), false);
        help.setPadding(0, dp(15), 0, dp(15));
        root.addView(help);

        Button authorizeButton = actionButton("打开 KernelSU 管理器授权",
                Color.rgb(227, 238, 230), Color.rgb(25, 76, 48));
        root.addView(authorizeButton);
        installButton = actionButton("安装 / 更新修复（需要临时 Root）",
                Color.rgb(15, 122, 74), Color.WHITE);
        root.addView(installButton);
        rollbackButton = actionButton("恢复原版模块", Color.rgb(224, 232, 227), Color.rgb(34, 65, 49));
        root.addView(rollbackButton);
        rebootButton = actionButton("重启手机（安装后）", Color.rgb(222, 232, 240), Color.rgb(27, 65, 95));
        root.addView(rebootButton);

        TextView resultTitle = label("执行结果", 14, Color.rgb(40, 70, 52), true);
        resultTitle.setPadding(0, dp(7), 0, dp(6));
        root.addView(resultTitle);
        GradientDrawable resultBg = new GradientDrawable();
        resultBg.setColor(Color.rgb(235, 240, 237));
        resultBg.setCornerRadius(dp(10));
        resultView = label("尚未执行。首次使用请先点“打开 KernelSU 管理器授权”，授权后返回再点“安装 / 更新修复”。",
                12, Color.rgb(50, 61, 55), false);
        resultView.setTypeface(Typeface.MONOSPACE);
        resultView.setPadding(dp(12), dp(12), dp(12), dp(12));
        resultView.setBackground(resultBg);
        resultView.setTextIsSelectable(true);
        root.addView(resultView);

        TextView footer = label(
                "硬件/内核不匹配时按钮会被禁用。若未取得临时 Root，请先按原 RMO 方案恢复 Root 再打开本应用。",
                12, Color.rgb(110, 122, 114), false);
        footer.setPadding(0, dp(14), 0, dp(6));
        root.addView(footer);

        setContentView(scroll);

        String model = commandOutput("/system/bin/getprop", "ro.product.model").trim();
        String kernel = commandOutput("/system/bin/uname", "-r").trim();
        supported = MODEL.equals(model) && KERNEL.equals(kernel);
        rebootButton.setEnabled(false);
        refreshState(model, kernel);
        updateButtons();

        authorizeButton.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                openManager();
            }
        });
        installButton.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                runAction(true);
            }
        });
        rollbackButton.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                confirmRollback();
            }
        });
        rebootButton.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                confirmReboot();
            }
        });

    }

    private void openManager() {
        Intent launch = getPackageManager().getLaunchIntentForPackage("me.weishu.kernelsu");
        if (launch == null) {
            resultView.setText("没有找到 KernelSU 管理器（me.weishu.kernelsu）。请确认手机已正确安装并处于临时 Root 环境，然后手动打开管理器授权。");
            return;
        }
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        startActivity(launch);
    }

    private String moduleState() {
        File module = new File(MODULE_PATH);
        if (!module.isFile()) {
            return "未找到 /data/local/tmp/ksu_fne/kernelsu.ko\n请先恢复临时 Root。";
        }
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            FileInputStream in = new FileInputStream(module);
            try {
                byte[] buffer = new byte[8192];
                int n;
                while ((n = in.read(buffer)) != -1) {
                    md.update(buffer, 0, n);
                }
            } finally {
                in.close();
            }
            String hash = toHex(md.digest());
            if (FIXED_SHA256.equals(hash)) {
                return "磁盘上的模块：已修复\nSHA-256: " + hash;
            }
            if (ORIGINAL_SHA256.equals(hash)) {
                return "磁盘上的模块：原版（尚未修复）\nSHA-256: " + hash;
            }
            return "磁盘上的模块：未知版本，已拒绝自动处理\nSHA-256: " + hash;
        } catch (Exception e) {
            return "尚未能读取磁盘模块（可能还没有临时 Root）\n" + e.getClass().getSimpleName();
        }
    }

    private void refreshState(String model, String kernel) {
        String compatibility = supported ? "兼容：通过" : "兼容：不通过（本安装器不支持此设备）";
        stateView.setText("型号：" + model + "\n内核：" + kernel + "\n" + compatibility +
                "\n\n" + moduleState());
    }

    private void updateButtons() {
        installButton.setEnabled(supported && !busy);
        rollbackButton.setEnabled(supported && !busy);
        // Reboot is also offered after the first successful script action.
        rebootButton.setEnabled(supported && !busy && rebootButton.isEnabled());
    }

    private void setBusy(boolean value) {
        busy = value;
        installButton.setEnabled(supported && !value);
        rollbackButton.setEnabled(supported && !value);
        rebootButton.setEnabled(supported && !value && rebootButton.isEnabled());
    }

    private static String toHex(byte[] bytes) {
        StringBuilder sb = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) {
            sb.append(String.format("%02x", b & 0xff));
        }
        return sb.toString();
    }

    private void copyAsset(String name, File destination) throws IOException {
        InputStream in = getAssets().open(name);
        FileOutputStream out = new FileOutputStream(destination);
        try {
            byte[] buffer = new byte[16384];
            int n;
            while ((n = in.read(buffer)) != -1) {
                out.write(buffer, 0, n);
            }
            out.getFD().sync();
        } finally {
            try {
                out.close();
            } finally {
                in.close();
            }
        }
    }

    private void extractPayload() throws IOException {
        if (!payloadDir.isDirectory() && !payloadDir.mkdirs()) {
            throw new IOException("Cannot create payload dir");
        }
        copyAsset("kernelsu.ko", new File(payloadDir, "kernelsu.ko"));
        copyAsset("kernelsu-original.ko", new File(payloadDir, "kernelsu-original.ko"));
        copyAsset("install.sh", new File(payloadDir, "install.sh"));
        copyAsset("rollback.sh", new File(payloadDir, "rollback.sh"));
    }

    private void runAction(final boolean install) {
        if (busy || !supported) {
            return;
        }
        setBusy(true);
        installButton.setEnabled(false);
        rollbackButton.setEnabled(false);
        resultView.setText(install
                ? "正在准备修复模块并请求 Root...\n请确认已在 KernelSU 管理器中给本应用打开“超级用户”开关。"
                : "正在准备回滚并请求 Root...\n请确认已在 KernelSU 管理器中给本应用打开“超级用户”开关。");
        Log.i(TAG, "action start: " + (install ? "install" : "rollback"));
        new Thread(new Runnable() {
            @Override
            public void run() {
                int code = -1;
                String output = "";
                String exception = null;
                try {
                    extractPayload();
                    File script = new File(payloadDir, install ? "install.sh" : "rollback.sh");
                    ShellResult result = runRoot("sh " + script.getAbsolutePath());
                    code = result.code;
                    output = result.output;
                } catch (Exception e) {
                    if (e instanceof IOException) {
                        exception = "无法调用 su，本应用尚未获得 Root。\n请点“打开 KernelSU 管理器授权”，到“超级用户”里搜索“KSU修复安装器”并打开开关，然后返回重试。\n若管理器列表里看不到本应用，请先强行停止并重新打开管理器。\n\n技术信息：" + e.toString();
                    } else {
                        exception = e.toString();
                    }
                }
                final int finalCode = code;
                final String finalOutput = output;
                final String finalException = exception;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        String message;
                        boolean success = false;
                        if (finalException != null) {
                            message = "执行失败：" + finalException;
                        } else if (install) {
                            if (finalOutput.contains("HOTFIX_INSTALLED")) {
                                message = "安装完成。修补模块已写入。\n请点击“重启手机”。重启后临时 Root 会消失，请按原来的方式恢复临时 Root。\n\n" + finalOutput;
                                success = true;
                            } else if (finalOutput.contains("ALREADY_INSTALLED")) {
                                message = "当前磁盘上已经是修补版，无需重复安装。\n\n" + finalOutput;
                                success = true;
                            } else {
                                message = "安装未完成（退出码 " + finalCode + "）。\n请确认已经恢复临时 Root 并允许本应用使用 Root，且模块是已知原版。\n\n" + finalOutput;
                            }
                        } else {
                            if (finalOutput.contains("ROLLED_BACK")) {
                                message = "已恢复原版模块。重启后生效。\n\n" + finalOutput;
                                success = true;
                            } else if (finalOutput.contains("ALREADY_ORIGINAL")) {
                                message = "当前磁盘上已经是原版模块，无需回滚。\n\n" + finalOutput;
                                success = true;
                            } else {
                                message = "回滚未完成（退出码 " + finalCode + "）。\n\n" + finalOutput;
                            }
                        }
                        resultView.setText(message);
                        Log.i(TAG, "action done: code=" + finalCode + " success=" + success);
                        busy = false;
                        if (success) {
                            rebootButton.setEnabled(true);
                        }
                        installButton.setEnabled(supported);
                        rollbackButton.setEnabled(supported);
                        rebootButton.setEnabled(supported && (success || rebootButton.isEnabled()));
                        String model = commandOutput("/system/bin/getprop", "ro.product.model").trim();
                        String kernel = commandOutput("/system/bin/uname", "-r").trim();
                        refreshState(model, kernel);
                    }
                });
            }
        }, "ksu-fdwrap-installer").start();
    }

    private ShellResult runRoot(String command) throws IOException, InterruptedException {
        List<String> argv = new ArrayList<String>();
        argv.add("/system/bin/su");
        argv.add("-W");
        argv.add("-c");
        argv.add(command);
        ProcessBuilder builder = new ProcessBuilder(argv);
        builder.redirectErrorStream(true);
        Process process = builder.start();
        String output = readAll(process.getInputStream());
        int code = process.waitFor();
        return new ShellResult(code, output);
    }

    private static String readAll(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[4096];
        int n;
        try {
            while ((n = in.read(buffer)) != -1) {
                out.write(buffer, 0, n);
            }
        } finally {
            in.close();
        }
        return new String(out.toByteArray(), StandardCharsets.UTF_8)
                .replace("\u0000", "");
    }

    private String commandOutput(String... argv) {
        try {
            ProcessBuilder builder = new ProcessBuilder(argv);
            builder.redirectErrorStream(true);
            Process process = builder.start();
            String output = readAll(process.getInputStream());
            process.waitFor();
            return output;
        } catch (Exception e) {
            return "";
        }
    }

    private void confirmRollback() {
        if (busy || !supported) {
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle("恢复原版模块？")
                .setMessage("恢复后，普通 TTY su 的 fd-wrapper 崩溃问题会回来。仅在需要重新测试或排障时使用；操作后需要重启才生效。")
                .setNegativeButton("取消", null)
                .setPositiveButton("恢复原版", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface dialog, int which) {
                        runAction(false);
                    }
                })
                .show();
    }

    private void confirmReboot() {
        if (busy || !supported) {
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle("现在重启手机？")
                .setMessage("重启后临时 Root 会消失。请使用你原来的 Termux 重获 Root 方式（例如 reroot.sh）重新加载再测试。修补版文件已经保存，恢复 Root 后即会使用它。")
                .setNegativeButton("稍后", null)
                .setPositiveButton("立即重启", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface dialog, int which) {
                        final Thread thread = new Thread(new Runnable() {
                            @Override
                            public void run() {
                                try {
                                    runRoot("reboot");
                                } catch (Exception e) {
                                    Log.e(TAG, "reboot failed", e);
                                }
                            }
                        });
                        resultView.setText("正在请求重启...");
                        thread.start();
                    }
                })
                .show();
    }
}
