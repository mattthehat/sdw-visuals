package net.slowdownworld.visuals;

import android.content.Context;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.media.MediaMetadataRetriever;
import android.net.Uri;
import android.provider.OpenableColumns;
import android.util.Base64;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.Arrays;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** The loops that ship with the app, plus any added on this device. */
final class Library {
    private final Context context;
    private final File folder;

    Library(Context context) { this.context = context; folder = new File(context.getFilesDir(), "loops"); folder.mkdirs(); }

    Uri find(String id) throws IOException, JSONException {
        if (id.startsWith("file:")) { File f = inFolder(id); return f.exists() ? Uri.fromFile(f) : null; }
        JSONArray rows = shipped();
        for (int i = 0; i < rows.length(); i++) if (rows.getJSONObject(i).getString("id").equals(id)) return Uri.parse("asset:///loops/" + rows.getJSONObject(i).getString("file"));
        return null;
    }

    JSONArray describe() throws IOException, JSONException {
        JSONArray out = new JSONArray(), rows = shipped();
        String[] here = context.getAssets().list("loops");
        for (int i = 0; i < rows.length(); i++) if (here != null && Arrays.asList(here).contains(rows.getJSONObject(i).getString("file"))) out.put(rows.getJSONObject(i).put("imported", false));
        File[] files = folder.listFiles((d, n) -> n.toLowerCase().matches(".*\\.(mp4|mov|m4v)"));
        if (files != null) {
            Arrays.sort(files);
            for (File f : files) {
                JSONObject o = new JSONObject().put("id", "file:" + f.getName()).put("name", f.getName().replaceFirst("\\.[^.]+$", "")).put("file", f.getName()).put("imported", true);
                String still = still(f);
                if (still != null) o.put("poster", still);
                out.put(o);
            }
        }
        return out;
    }

    /** Copies one chosen film in. False if it isn't a film this phone can read. */
    boolean add(Uri from) {
        File to = null;
        try {
            String name = "Loop.mp4";
            try (Cursor c = context.getContentResolver().query(from, new String[] { OpenableColumns.DISPLAY_NAME }, null, null, null)) { if (c != null && c.moveToFirst() && c.getString(0) != null) name = c.getString(0); }
            name = name.replaceAll("[/\\\\]", "-");
            int dot = name.lastIndexOf('.');
            String stem = dot > 0 ? name.substring(0, dot) : name, ext = dot > 0 ? name.substring(dot) : ".mp4";
            to = new File(folder, stem + ext);
            for (int k = 2; to.exists(); k++) to = new File(folder, stem + " " + k + ext);
            try (InputStream in = context.getContentResolver().openInputStream(from); OutputStream out = new FileOutputStream(to)) {
                if (in == null) return false;
                byte[] b = new byte[1 << 16];
                for (int n; (n = in.read(b)) > 0; ) out.write(b, 0, n);
            }
            if (still(to) != null) return true;
        } catch (Exception e) { android.util.Log.w("SDW", "Could not add " + from, e); }
        if (to != null) to.delete();
        return false;
    }
    void remove(String id) throws IOException { File f = inFolder(id); Files.deleteIfExists(f.toPath()); Files.deleteIfExists(stillFile(f).toPath()); }

    private File inFolder(String id) { return new File(folder, new File(id.substring("file:".length())).getName()); }
    private File stillFile(File f) { return new File(context.getCacheDir(), "still-" + f.getName() + ".jpg"); }
    private JSONArray shipped() throws IOException, JSONException {
        try (InputStream in = context.getAssets().open("loops/loops.json")) {
            ByteArrayOutputStream b = new ByteArrayOutputStream(); byte[] k = new byte[4096];
            for (int n; (n = in.read(k)) > 0; ) b.write(k, 0, n);
            return new JSONArray(new String(b.toByteArray(), StandardCharsets.UTF_8));
        }
    }
    private String still(File f) {
        File cache = stillFile(f);
        try {
            if (!cache.exists()) {
                MediaMetadataRetriever r = new MediaMetadataRetriever();
                try {
                    r.setDataSource(f.getPath());
                    Bitmap b = r.getFrameAtTime(3_000_000);
                    if (b == null) b = r.getFrameAtTime(0);
                    if (b == null) return null;
                    int w = Math.min(960, b.getWidth());
                    b = Bitmap.createScaledBitmap(b, w, Math.max(1, b.getHeight() * w / b.getWidth()), true);
                    try (OutputStream out = new FileOutputStream(cache)) { b.compress(Bitmap.CompressFormat.JPEG, 75, out); }
                } finally { r.release(); }
            }
            return "data:image/jpeg;base64," + Base64.encodeToString(Files.readAllBytes(cache.toPath()), Base64.NO_WRAP);
        } catch (Exception e) { return null; }
    }
}
