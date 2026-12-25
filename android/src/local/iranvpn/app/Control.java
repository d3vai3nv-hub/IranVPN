package local.iranvpn.app;

import android.content.Context;
import android.net.ConnectivityManager;
import android.net.LinkProperties;
import android.net.LocalServerSocket;
import android.net.LocalSocket;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.RouteInfo;
import android.net.VpnService;
import android.os.ParcelFileDescriptor;
import android.os.Process;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.telephony.TelephonyManager;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileDescriptor;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetAddress;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.security.SecureRandom;
import java.util.Arrays;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Answers the core, which cannot ask Android itself. One line, one answer. */
final class Control {
    static final String NAME = "iranvpn-" + hex(random(16));
    private static LocalSocket device;

    private Control() {
    }

    static void start(App app) {
        try {
            LocalServerSocket server = new LocalServerSocket(NAME);
            Thread t = new Thread(() -> accept(app, server), "control");
            t.setDaemon(true);
            t.start();
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void accept(App app, LocalServerSocket server) {
        while (true) {
            try {
                LocalSocket s = server.accept();
                new Thread(() -> answer(app, s), "answer").start();
            } catch (IOException e) {
                return;
            }
        }
    }

    private static void answer(App app, LocalSocket socket) {
        try (LocalSocket s = socket) {
            if (s.getPeerCredentials().getUid() != Process.myUid()) {
                return;
            }
            s.setSoTimeout(5000);
            BufferedReader in = new BufferedReader(new InputStreamReader(s.getInputStream(), StandardCharsets.US_ASCII));
            String question = in.readLine();
            if ("vpn".equals(question)) {
                s.setSoTimeout(0);
                vpn(app, s, in);
                return;
            }
            String text = "";
            if ("key".equals(question)) {
                text = hex(key(app));
            } else if ("dns".equals(question)) {
                text = resolvers(app);
            } else if ("net".equals(question)) {
                text = network(app);
            }
            s.getOutputStream().write((text + "\n").getBytes(StandardCharsets.UTF_8));
        } catch (IOException | GeneralSecurityException | RuntimeException e) {
            // The core sees the closed socket and takes its default.
        }
    }

    private static void vpn(App app, LocalSocket s, BufferedReader in) throws IOException {
        OutputStream out = s.getOutputStream();
        if (VpnService.prepare(app) != null) {
            out.write('d');
            return;
        }
        // The service was started a moment ago by the screens.
        for (int i = 0; i < 50 && TunnelService.running == null; i++) {
            android.os.SystemClock.sleep(100);
        }
        TunnelService service = TunnelService.running;
        ParcelFileDescriptor tun = service == null ? null : service.open();
        if (tun == null) {
            out.write('f');
            return;
        }
        synchronized (Control.class) {
            device = s;
        }
        try (ParcelFileDescriptor d = tun) {
            s.setFileDescriptorsForSend(new FileDescriptor[]{d.getFileDescriptor()});
            out.write('y');
            out.flush();
            s.setFileDescriptorsForSend(null);
        }
        // From now on only the engine has the device. Its end is the end of
        // the VPN. This connection says when one side is done.
        try {
            while (in.read() >= 0) {
                continue;
            }
        } finally {
            synchronized (Control.class) {
                if (device == s) {
                    device = null;
                }
            }
        }
    }

    /** Tells the core that Android has ended the VPN. */
    static void drop() {
        LocalSocket s;
        synchronized (Control.class) {
            s = device;
            device = null;
        }
        if (s != null) {
            try {
                s.shutdownInput();
                s.shutdownOutput();
            } catch (IOException e) {
                // The core has closed it already.
            }
        }
    }

    /** This app is outside its own VPN, so it always sees the real network. */
    private static LinkProperties link(Context c) {
        ConnectivityManager m = c.getSystemService(ConnectivityManager.class);
        Network n = m.getActiveNetwork();
        return n == null ? null : m.getLinkProperties(n);
    }

    private static String resolvers(Context c) {
        LinkProperties p = link(c);
        StringBuilder out = new StringBuilder();
        if (p != null) {
            for (InetAddress a : p.getDnsServers()) {
                String text = a.getHostAddress();
                if (text != null && !text.contains("%")) { // A link-local address needs its interface.
                    out.append(out.length() == 0 ? "" : ",").append(text);
                }
            }
        }
        return out.toString();
    }

    /** The same text for the same network. The core stores only a hash of it. */
    private static String network(Context c) {
        ConnectivityManager m = c.getSystemService(ConnectivityManager.class);
        Network n = m.getActiveNetwork();
        NetworkCapabilities can = n == null ? null : m.getNetworkCapabilities(n);
        LinkProperties p = n == null ? null : m.getLinkProperties(n);
        if (can == null || p == null) {
            return "none";
        }
        if (can.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
            return "cell|" + c.getSystemService(TelephonyManager.class).getNetworkOperator();
        }
        StringBuilder out = new StringBuilder(p.getInterfaceName() == null ? "" : p.getInterfaceName());
        for (RouteInfo r : p.getRoutes()) {
            if (r.isDefaultRoute() && r.getGateway() != null) {
                out.append('|').append(r.getGateway().getHostAddress());
            }
        }
        return out.append('|').append(resolvers(c)).toString();
    }

    /** The key of the storage. The key store of the phone protects the file. */
    private static synchronized byte[] key(Context c) throws IOException, GeneralSecurityException {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        SecretKey lock = (SecretKey) store.getKey("storage", null);
        File file = new File(c.getFilesDir(), "key");
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        if (lock != null && file.exists()) {
            byte[] all = Files.readAllBytes(file.toPath());
            cipher.init(Cipher.DECRYPT_MODE, lock, new GCMParameterSpec(128, all, 0, 12));
            return cipher.doFinal(all, 12, all.length - 12);
        }
        if (file.exists()) {
            // Never replace a key that saved profiles still need.
            throw new GeneralSecurityException("the key store has lost the key");
        }
        if (lock == null) {
            KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
            g.init(new KeyGenParameterSpec.Builder("storage", KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256).build());
            lock = g.generateKey();
        }
        byte[] key = random(32);
        cipher.init(Cipher.ENCRYPT_MODE, lock);
        byte[] sealed = cipher.doFinal(key);
        byte[] all = Arrays.copyOf(cipher.getIV(), 12 + sealed.length);
        System.arraycopy(sealed, 0, all, 12, sealed.length);
        File part = new File(c.getFilesDir(), "key.new");
        Files.write(part.toPath(), all);
        if (!part.renameTo(file)) {
            throw new IOException("the key was not saved");
        }
        return key;
    }

    private static byte[] random(int size) {
        byte[] b = new byte[size];
        new SecureRandom().nextBytes(b);
        return b;
    }

    private static String hex(byte[] bytes) {
        StringBuilder out = new StringBuilder();
        for (byte b : bytes) {
            out.append(String.format("%02x", b));
        }
        return out.toString();
    }
}
