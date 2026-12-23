package net.slowdownworld.visuals;

import android.annotation.SuppressLint;
import android.content.Context;
import android.graphics.Color;
import android.view.Gravity;
import android.view.TextureView;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import androidx.media3.common.MediaItem;
import androidx.media3.common.Player;
import androidx.media3.common.VideoSize;
import androidx.media3.exoplayer.ExoPlayer;
import java.util.ArrayList;
import java.util.List;

/** The picture itself: loops fading over one another, and a black shade on top. */
@SuppressLint("ViewConstructor")
final class StageView extends FrameLayout {
    private final Stage stage;
    private final FrameLayout pictures;
    private final View shade;
    private final List<Deck> decks = new ArrayList<>();

    StageView(Context context, Stage stage) {
        super(context);
        this.stage = stage;
        setBackgroundColor(Color.BLACK);
        pictures = new FrameLayout(context);
        shade = new View(context);
        shade.setBackgroundColor(Color.BLACK);
        shade.setAlpha(0f);
        addView(pictures, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
        addView(shade, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
    }

    void follow(double fade) {
        if (stage.uri == null) return;
        Deck top = decks.isEmpty() ? null : decks.get(decks.size() - 1);
        if (top != null && top.id.equals(stage.id)) { top.player.setPlaybackSpeed(stage.rate); return; }
        while (decks.size() > 1) decks.remove(0).release();            // most phones decode two or three films at once
        decks.add(new Deck(fade));
    }
    void shade(boolean on, double fade) { shade.animate().cancel(); shade.animate().alpha(on ? 1f : 0f).setDuration(ms(fade)).start(); }
    void pause(boolean paused) { for (Deck d : decks) d.player.setPlayWhenReady(!paused); }
    void release() { for (Deck d : decks) d.release(); decks.clear(); }
    private static long ms(double seconds) { return Math.round(seconds * 1000); }

    private void shown(Deck deck) {                                     // everything beneath it is hidden now
        int i = decks.indexOf(deck);
        while (i-- > 0) decks.remove(0).release();
    }

    private final class Deck implements Player.Listener {
        final String id = stage.id;
        final ExoPlayer player = new ExoPlayer.Builder(getContext()).build();
        private final TextureView picture = new TextureView(getContext());
        private final double fade;
        private boolean started;

        Deck(double fade) {
            this.fade = fade;
            picture.setAlpha(0f);
            pictures.addView(picture, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT, Gravity.CENTER));
            player.addListener(this);
            player.setVideoTextureView(picture);
            player.setVolume(0f);
            player.setRepeatMode(Player.REPEAT_MODE_ONE);
            player.setMediaItem(MediaItem.fromUri(stage.uri));
            player.setPlaybackSpeed(stage.rate);
            player.prepare();
            player.play();
        }
        @Override public void onRenderedFirstFrame() {
            if (started) return;
            started = true;
            picture.animate().alpha(1f).setDuration(ms(fade)).setInterpolator(null).withEndAction(() -> shown(this)).start();
        }
        @Override public void onVideoSizeChanged(VideoSize size) {      // fill the screen, trimming the edges if the shape differs
            float w = getWidth(), h = getHeight();
            if (size.width == 0 || size.height == 0 || w == 0 || h == 0) return;
            float k = Math.max(w / size.width, h / size.height);
            ViewGroup.LayoutParams p = picture.getLayoutParams();
            p.width = Math.round(size.width * k); p.height = Math.round(size.height * k);
            picture.setLayoutParams(p);
        }
        void release() { picture.animate().cancel(); player.removeListener(this); player.release(); pictures.removeView(picture); }
    }

    @Override protected void onSizeChanged(int w, int h, int ow, int oh) {
        super.onSizeChanged(w, h, ow, oh);
        post(() -> { for (Deck d : decks) d.onVideoSizeChanged(d.player.getVideoSize()); });
    }
}
