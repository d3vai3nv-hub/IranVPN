package local.iranvpn.app;

import android.app.Application;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.FlutterEngineCache;
import io.flutter.embedding.engine.dart.DartExecutor;
import io.flutter.plugin.common.MethodChannel;

/** The screens and the core belong to the app, so they outlive the window. */
public final class App extends Application {
    static final String ENGINE = "main";
    private Bridge bridge;

    @Override
    public void onCreate() {
        super.onCreate();
        Control.start(this);
    }

    /** The first window starts the engine, a later one gets the same. */
    Bridge bridge() {
        if (bridge == null) {
            FlutterEngine engine = new FlutterEngine(this);
            MethodChannel channel = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "iranvpn/desktop");
            bridge = new Bridge(this, channel);
            channel.setMethodCallHandler(bridge);
            engine.getDartExecutor().executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault());
            FlutterEngineCache.getInstance().put(ENGINE, engine);
        }
        return bridge;
    }

    /** The user pressed the button of the notification. */
    void disconnect() {
        if (bridge != null) {
            bridge.channel.invokeMethod("disconnect", null);
        }
    }
}
