package local.iranvpn.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.VpnService;
import android.os.ParcelFileDescriptor;

import java.util.Set;
import java.util.TreeSet;

/** Keeps the app alive while it is connected, and opens the VPN device. */
public final class TunnelService extends VpnService {
    private static final String STOP = "stop";
    static volatile TunnelService running;
    /** The choice of apps that the open VPN device was made with. */
    private static volatile String used;

    private static String choice(App app) {
        String mode = Bridge.saved(app).getString("mode", "all");
        Set<String> chosen = Bridge.chosen(app);
        return mode.equals("all") || chosen.isEmpty() ? "all" : mode + new TreeSet<>(chosen);
    }

    /** True when the choice waits for the next connection. */
    static boolean differs(App app) {
        String now = used;
        return now != null && !now.equals(choice(app));
    }

    static void begin(App app) {
        app.startForegroundService(new Intent(app, TunnelService.class));
    }

    static void end(App app) {
        if (running != null) {
            app.stopService(new Intent(app, TunnelService.class));
        }
    }

    @Override
    public void onCreate() {
        super.onCreate();
        running = this;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int id) {
        if (intent != null && STOP.equals(intent.getAction())) {
            ((App) getApplication()).disconnect();
            return START_NOT_STICKY;
        }
        boolean persian = !"en".equals(Bridge.saved((App) getApplication()).getString("language", "fa"));
        getSystemService(NotificationManager.class).createNotificationChannel(
                new NotificationChannel("session", persian ? "اتصال" : "Connection", NotificationManager.IMPORTANCE_LOW));
        PendingIntent open = PendingIntent.getActivity(this, 0, new Intent(this, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop = PendingIntent.getService(this, 1, new Intent(this, TunnelService.class).setAction(STOP), PendingIntent.FLAG_IMMUTABLE);
        startForeground(1, new Notification.Builder(this, "session")
                .setSmallIcon(R.drawable.status)
                .setContentTitle("IranVPN")
                .setContentText(persian ? "برنامه روشن است" : "The app is running")
                .setContentIntent(open)
                .setOngoing(true)
                .addAction(new Notification.Action.Builder(null, persian ? "قطع اتصال" : "Disconnect", stop).build())
                .build());
        return START_NOT_STICKY;
    }

    /** Null when Android refuses, because the user or another VPN took it. */
    ParcelFileDescriptor open() {
        App app = (App) getApplication();
        String mode = Bridge.saved(app).getString("mode", "all");
        Set<String> chosen = Bridge.chosen(app);
        chosen.remove(getPackageName());
        Builder b = new Builder().setSession("IranVPN").setMtu(1500).setMetered(false)
                .addAddress("172.19.187.1", 30).addAddress("fdfe:dcba:9876::1", 126)
                .addRoute("0.0.0.0", 0).addRoute("::", 0)
                .addDnsServer("172.19.187.2");
        boolean only = false;
        try {
            // The engines are programs of this app and must reach the network.
            if (!mode.equals("only") || chosen.isEmpty()) {
                b.addDisallowedApplication(getPackageName());
            }
            if (!mode.equals("all")) {
                for (String name : chosen) {
                    try {
                        if (mode.equals("only")) {
                            b.addAllowedApplication(name);
                            only = true;
                        } else {
                            b.addDisallowedApplication(name);
                        }
                    } catch (PackageManager.NameNotFoundException e) {
                        // It was removed from the phone.
                    }
                }
            }
            if (mode.equals("only") && !chosen.isEmpty() && !only) {
                b.addDisallowedApplication(getPackageName());
            }
            ParcelFileDescriptor device = b.establish();
            used = device == null ? null : choice(app);
            return device;
        } catch (PackageManager.NameNotFoundException | RuntimeException e) {
            return null;
        }
    }

    @Override
    public void onRevoke() {
        Control.drop(); // The core then ends the connection and says so.
    }

    @Override
    public void onDestroy() {
        running = null;
        used = null;
        Control.drop();
        super.onDestroy();
    }
}
