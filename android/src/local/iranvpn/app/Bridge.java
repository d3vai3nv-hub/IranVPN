package local.iranvpn.app;

import android.Manifest;
import android.app.Activity;
import android.content.ClipData;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.net.Uri;
import android.net.VpnService;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/** Answers what the screens ask of Android. */
final class Bridge implements MethodChannel.MethodCallHandler {
    static final int ANY = -1;
    private static final int VPN = 1;
    private static final int FILE = 2;
    private static final int NOTE = 3;
    private static final int MAX_FILE = 2 * 1024 * 1024;

    final MethodChannel channel;
    MainActivity window;
    private final App app;
    private final Handler main = new Handler(Looper.getMainLooper());
    private MethodChannel.Result waiting;
    private int asked;

    Bridge(App app, MethodChannel channel) {
        this.app = app;
        this.channel = channel;
    }

    static SharedPreferences saved(App app) {
        return app.getSharedPreferences("apps", App.MODE_PRIVATE);
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        switch (call.method) {
            case "core":
                result.success(core());
                break;
            case "session_begin":
                begin(Boolean.TRUE.equals(call.argument("vpn")), result);
                break;
            case "session_end":
                TunnelService.end(app);
                result.success(null);
                break;
            case "set_locale":
                saved(app).edit().putString("language", String.valueOf(call.arguments)).apply();
                result.success(null);
                break;
            case "open_link":
                result.success(open(new Intent(Intent.ACTION_VIEW, Uri.parse(String.valueOf(call.arguments)))));
                break;
            case "pick_profile_file":
            case "pick_rules_file":
                ask(FILE, new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), result);
                break;
            case "share_report":
                background(result, () -> share(new File(String.valueOf(call.arguments))));
                break;
            case "get_apps":
                Map<String, Object> choice = new HashMap<>();
                choice.put("mode", saved(app).getString("mode", "all"));
                choice.put("chosen", new ArrayList<>(chosen(app)));
                choice.put("waiting", TunnelService.differs(app));
                result.success(choice);
                break;
            case "set_apps":
                List<String> list = call.argument("chosen");
                saved(app).edit().putString("mode", call.argument("mode"))
                        .putStringSet("chosen", new HashSet<>(list == null ? Collections.emptyList() : list)).apply();
                result.success(TunnelService.differs(app));
                break;
            case "list_apps":
                background(result, this::installed);
                break;
            default:
                result.notImplemented();
        }
    }

    static Set<String> chosen(App app) {
        return new HashSet<>(saved(app).getStringSet("chosen", Collections.emptySet()));
    }

    /** How to start the core. Only files of the package may be run. */
    private Map<String, Object> core() {
        String folder = app.getApplicationInfo().nativeLibraryDir;
        List<String> arguments = new ArrayList<>();
        Collections.addAll(arguments, "-data", new File(app.getFilesDir(), "core").getPath(),
                "-native", folder, "-control", Control.NAME);
        Map<String, String> environment = new HashMap<>();
        environment.put("TMPDIR", app.getCacheDir().getPath());
        environment.put("HOME", app.getFilesDir().getPath());
        // The trusted authorities of Android 14 and later, then those of older ones.
        environment.put("SSL_CERT_DIR", "/apex/com.android.conscrypt/cacerts:/system/etc/security/cacerts");
        Map<String, Object> out = new HashMap<>();
        out.put("executable", folder + "/libcore.so");
        out.put("arguments", arguments);
        out.put("environment", environment);
        return out;
    }

    /** Asks for the permission of the VPN once, then keeps the app alive. */
    private void begin(boolean vpn, MethodChannel.Result result) {
        Intent question = vpn ? VpnService.prepare(app) : null;
        if (question != null) {
            ask(VPN, question, result);
            return;
        }
        begun(result);
    }

    private void begun(MethodChannel.Result result) {
        TunnelService.begin(app);
        if (Build.VERSION.SDK_INT >= 33 && window != null
                && app.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                && !saved(app).getBoolean("asked", false)) {
            saved(app).edit().putBoolean("asked", true).apply();
            window.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, NOTE);
        }
        result.success(true);
    }

    private boolean open(Intent intent) {
        try {
            app.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            return true;
        } catch (RuntimeException e) {
            return false;
        }
    }

    private void ask(int request, Intent intent, MethodChannel.Result result) {
        if (window == null || waiting != null) {
            result.error("busy", null, null);
            return;
        }
        waiting = result;
        asked = request;
        try {
            window.startActivityForResult(intent, request);
        } catch (RuntimeException e) {
            waiting = null;
            result.error("unavailable", null, null);
        }
    }

    /** False when nobody waits for this answer. */
    boolean answered(int request, int code, Intent data) {
        if (waiting == null || request != ANY && request != asked) {
            return false;
        }
        MethodChannel.Result result = waiting;
        waiting = null;
        boolean yes = code == Activity.RESULT_OK;
        if (asked == VPN) {
            if (yes) {
                begun(result);
            } else {
                result.success(false);
            }
        } else if (yes && data != null && data.getData() != null) {
            Uri uri = data.getData();
            background(result, () -> copy(uri));
        } else {
            result.success(null);
        }
        return true;
    }

    private interface Work {
        Object run() throws Exception;
    }

    private void background(MethodChannel.Result result, Work work) {
        new Thread(() -> {
            try {
                Object value = work.run();
                main.post(() -> result.success(value));
            } catch (Exception e) {
                main.post(() -> result.error("failed", null, null));
            }
        }).start();
    }

    /** The screens read files only, so the chosen document becomes one. */
    private String copy(Uri uri) throws IOException {
        File target = new File(app.getCacheDir(), "chosen");
        try (InputStream in = app.getContentResolver().openInputStream(uri); OutputStream out = java.nio.file.Files.newOutputStream(target.toPath())) {
            if (in == null) {
                throw new IOException("no file");
            }
            byte[] buffer = new byte[1 << 16];
            int total = 0;
            // One more than allowed is enough for the screens to refuse it.
            for (int n = in.read(buffer); n > 0 && total <= MAX_FILE; n = in.read(buffer)) {
                out.write(buffer, 0, n);
                total += n;
            }
        }
        return target.getPath();
    }

    /** Puts the report into the folder of downloads and offers to send it. */
    private Object share(File report) throws IOException {
        ContentValues v = new ContentValues();
        v.put(MediaStore.MediaColumns.DISPLAY_NAME, report.getName());
        v.put(MediaStore.MediaColumns.MIME_TYPE, "text/plain");
        v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS);
        ContentResolver r = app.getContentResolver();
        Uri uri = r.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
        if (uri == null) {
            throw new IOException("no file");
        }
        try (InputStream in = new FileInputStream(report); OutputStream out = r.openOutputStream(uri)) {
            byte[] buffer = new byte[1 << 16];
            for (int n = in.read(buffer); n > 0; n = in.read(buffer)) {
                out.write(buffer, 0, n);
            }
        }
        boolean ignored = report.delete(); // The copy is the one of the user.
        Intent send = new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_STREAM, uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        // Without it the list of programs shows a number instead of the name.
        send.setClipData(ClipData.newRawUri(report.getName(), uri));
        main.post(() -> open(Intent.createChooser(send, null)));
        return true;
    }

    private Object installed() {
        PackageManager p = app.getPackageManager();
        List<Map<String, Object>> out = new ArrayList<>();
        Set<String> seen = new HashSet<>();
        seen.add(app.getPackageName());
        for (ResolveInfo i : p.queryIntentActivities(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)) {
            String name = i.activityInfo.packageName;
            if (seen.add(name)) {
                Map<String, Object> one = new HashMap<>();
                one.put("id", name);
                one.put("name", String.valueOf(i.activityInfo.applicationInfo.loadLabel(p)));
                one.put("icon", picture(i.loadIcon(p)));
                out.add(one);
            }
        }
        return out;
    }

    private static byte[] picture(Drawable d) {
        Bitmap b = Bitmap.createBitmap(72, 72, Bitmap.Config.ARGB_8888);
        d.setBounds(0, 0, 72, 72);
        d.draw(new Canvas(b));
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        b.compress(Bitmap.CompressFormat.PNG, 100, out);
        return out.toByteArray();
    }
}
