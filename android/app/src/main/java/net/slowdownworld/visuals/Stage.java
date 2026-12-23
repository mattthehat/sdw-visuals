package net.slowdownworld.visuals;

import android.content.Context;
import android.net.Uri;
import java.util.ArrayList;
import java.util.List;

/** What the audience should see. Every open stage view follows this. */
final class Stage {
    String id = "";
    Uri uri;
    float rate = 1f;
    boolean black;
    private final List<StageView> views = new ArrayList<>();

    StageView open(Context context) {
        StageView v = new StageView(context, this);
        views.add(v);
        v.shade(black, 0);
        v.follow(0);
        return v;
    }
    void close(StageView v) { if (v != null) { views.remove(v); v.release(); } }
    void play(String id, Uri uri, float rate, double fade) {
        this.id = id; this.uri = uri; this.rate = rate;
        for (StageView v : views) v.follow(fade);
    }
    void setBlack(boolean on, double fade) { black = on; for (StageView v : views) v.shade(on, fade); }
    void pause(boolean paused) { for (StageView v : views) v.pause(paused); }
}
