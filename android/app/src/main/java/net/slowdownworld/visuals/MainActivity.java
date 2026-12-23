package net.slowdownworld.visuals;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.Presentation;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.hardware.display.DisplayManager;
import android.net.Uri;
import android.os.Bundle;
import android.view.Display;
import android.view.GestureDetector;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.widget.FrameLayout;
import android.widget.Toast;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONException;
import org.json.JSONObject;

/** The controls on the phone, and the picture on whatever screen is plugged in. */
public final class MainActivity extends Activity implements DisplayManager.DisplayListener {
    private static final int PICK = 1;
    private final Stage stage = new Stage();
    private final ExecutorService work = Executors.newSingleThreadExecutor();
    private Library library;
    private SharedPreferences saved;
    private DisplayManager displays;
    private FrameLayout root;
    private WebView web;
    private Projector projector;
    private StageView full;
    private int picking = -1;

    @SuppressLint("SetJavaScriptEnabled")
    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        library = new Library(this);
        saved = getSharedPreferences("sdw", MODE_PRIVATE);
        root = new FrameLayout(this);
        root.setBackgroundColor(Color.rgb(12, 17, 19));
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(12, 17, 19));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(true);
        s.setTextZoom(100);
        web.addJavascriptInterface(new Door(), "StageAndroid");
        root.addView(web);
        root.setOnApplyWindowInsetsListener((v, i) -> {                 // stay clear of the camera cut-out and system bars
            web.setPadding(0, 0, 0, 0);
            FrameLayout.LayoutParams p = (FrameLayout.LayoutParams) web.getLayoutParams();
            p.setMargins(i.getSystemWindowInsetLeft(), i.getSystemWindowInsetTop(), i.getSystemWindowInsetRight(), i.getSystemWindowInsetBottom());
            web.setLayoutParams(p);
            return i;
        });
        setContentView(root);
        web.loadUrl("file:///android_asset/www/index.html");
        displays = (DisplayManager) getSystemService(Context.DISPLAY_SERVICE);
        displays.registerDisplayListener(this, null);
        findProjector();
    }
    @Override protected void onStart() { super.onStart(); stage.pause(false); findProjector(); }
    @Override protected void onStop() { super.onStop(); if (projector == null) stage.pause(true); }
    @Override protected void onDestroy() {
        displays.unregisterDisplayListener(this);
        if (projector != null) projector.dismiss();
        stage.close(full);
        web.destroy();
        work.shutdown();
        super.onDestroy();
    }

    // ---------- the projector ----------
    @Override public void onDisplayAdded(int id) { findProjector(); }
    @Override public void onDisplayRemoved(int id) { findProjector(); }
    @Override public void onDisplayChanged(int id) { }

    private void findProjector() {
        Display[] all = displays.getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION);
        Display want = all.length > 0 ? all[0] : null;
        if (projector != null && (want == null || projector.getDisplay().getDisplayId() != want.getDisplayId())) { Projector p = projector; projector = null; p.dismiss(); }
        if (projector == null && want != null) {
            showHere(false);
            try { projector = new Projector(want); projector.show(); }
            catch (WindowManager.InvalidDisplayException e) { projector = null; }       // unplugged again already
        }
        changed();
    }
    private final class Projector extends Presentation {
        private StageView view;
        Projector(Display d) { super(MainActivity.this, d); }
        @Override protected void onCreate(Bundle state) { super.onCreate(state); view = stage.open(getContext()); setContentView(view); }
        @Override public void onDetachedFromWindow() { super.onDetachedFromWindow(); stage.close(view); view = null; if (projector == this) { projector = null; changed(); } }
    }

    // ---------- on this phone, for when its screen is being mirrored ----------
    @SuppressLint("ClickableViewAccessibility")
    private void showHere(boolean on) {
        if (!on) {
            if (full != null) { root.removeView(full); stage.close(full); full = null; root.setSystemUiVisibility(0); setRequestedOrientation(android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED); }
            return;
        }
        if (full != null || projector != null) return;
        full = stage.open(this);
        GestureDetector g = new GestureDetector(this, new GestureDetector.SimpleOnGestureListener() {
            @Override public boolean onDown(MotionEvent e) { return true; }
            @Override public boolean onDoubleTap(MotionEvent e) { showHere(false); changed(); return true; }
            @Override public boolean onFling(MotionEvent a, MotionEvent b, float vx, float vy) { if (Math.abs(vx) > Math.abs(vy)) send("step", "{\"by\":" + (vx < 0 ? 1 : -1) + "}"); return true; }
        });
        full.setOnTouchListener((v, e) -> g.onTouchEvent(e));
        root.addView(full);
        root.setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        setRequestedOrientation(android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
        Toast.makeText(this, "Swipe to change loop. Double-tap to leave.", Toast.LENGTH_LONG).show();
    }

    // ---------- talking to the interface ----------
    private final class Door {
        @JavascriptInterface public void call(int id, String method, String json) { runOnUiThread(() -> { try { handle(id, method, new JSONObject(json)); } catch (Exception e) { fail(id, e); } }); }
    }
    private void handle(int id, String method, JSONObject a) throws Exception {
        double fade = a.optDouble("fade", 0);
        switch (method) {
            case "info": ok(id, info()); break;
            case "list": work.execute(() -> { try { ok(id, new JSONObject().put("loops", library.describe())); } catch (Exception e) { fail(id, e); } }); break;
            case "load": ok(id, new JSONObject().put("json", saved.contains("set") ? saved.getString("set", "") : JSONObject.NULL)); break;
            case "save": saved.edit().putString("set", a.getString("json")).apply(); ok(id, null); break;
            case "play": { Uri u = library.find(a.getString("id")); if (u == null) throw new Exception("That loop is missing"); stage.play(a.getString("id"), u, (float) a.optDouble("rate", 1), fade); ok(id, null); break; }
            case "black": stage.setBlack(a.optBoolean("on"), fade); ok(id, null); break;
            case "show": showHere(a.optBoolean("on")); ok(id, info()); break;
            case "importLoops": {
                if (picking >= 0) throw new Exception("Already choosing files");
                picking = id;
                Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("video/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
                startActivityForResult(i, PICK); break;
            }
            case "remove": library.remove(a.getString("id")); work.execute(() -> { try { ok(id, new JSONObject().put("loops", library.describe())); } catch (Exception e) { fail(id, e); } }); break;
            default: throw new Exception("Unknown request: " + method);
        }
    }
    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != PICK || picking < 0) return;
        int id = picking; picking = -1;
        List<Uri> chosen = new ArrayList<>();
        if (result == RESULT_OK && data != null) {
            ClipData c = data.getClipData();
            if (c != null) for (int i = 0; i < c.getItemCount(); i++) chosen.add(c.getItemAt(i).getUri());
            else if (data.getData() != null) chosen.add(data.getData());
        }
        work.execute(() -> {
            int n = 0;
            for (Uri u : chosen) if (library.add(u)) n++;
            try { ok(id, new JSONObject().put("loops", library.describe()).put("added", n)); } catch (Exception e) { fail(id, e); }
        });
    }
    private JSONObject info() throws JSONException {
        return new JSONObject().put("platform", "android").put("external", projector != null).put("screen", projector != null ? projector.getDisplay().getName() : "").put("showing", full != null);
    }
    private void changed() { try { send("info", info().toString()); } catch (JSONException ignored) { } }
    private void send(String name, String json) { run("window.stageEvent && window.stageEvent('" + name + "'," + json + ")"); }
    private void ok(int id, JSONObject v) { run("window.stageReply(" + id + ",true," + JSONObject.quote(v == null ? "" : v.toString()) + ")"); }
    private void fail(int id, Exception e) { android.util.Log.w("SDW", e); run("window.stageReply(" + id + ",false," + JSONObject.quote(JSONObject.quote(String.valueOf(e.getMessage()))) + ")"); }
    private void run(String js) { runOnUiThread(() -> { if (!isDestroyed()) web.evaluateJavascript(js, null); }); }

    @Override public void onBackPressed() { if (full != null) { showHere(false); changed(); } else super.onBackPressed(); }
}
