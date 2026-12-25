package local.iranvpn.app;

import android.content.Intent;
import android.os.Bundle;

import io.flutter.embedding.android.FlutterActivity;

public final class MainActivity extends FlutterActivity {
    private Bridge bridge;

    @Override
    protected void onCreate(Bundle saved) {
        bridge = ((App) getApplication()).bridge();
        bridge.window = this;
        super.onCreate(saved);
    }

    @Override
    public String getCachedEngineId() {
        return App.ENGINE;
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        if (!bridge.answered(request, result, data)) {
            super.onActivityResult(request, result, data);
        }
    }

    @Override
    protected void onDestroy() {
        if (bridge.window == this) {
            bridge.window = null;
            bridge.answered(Bridge.ANY, RESULT_CANCELED, null);
        }
        super.onDestroy();
    }
}
