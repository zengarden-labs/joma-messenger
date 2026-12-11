/*
 * copper: video messages as the desktop shows them (0.5.4.dev14) and Telegram plays them: a
 * square, the picture filling it and centred (a tall video cut equally above and below).
 * A tap on the play button plays it inside the chat; a tap while it plays opens it full
 * screen (Jami's viewer); at the end it goes back to its first picture.
 * A video message is a video file named video_… or video-… (crates/copper/src/media.rs).
 * android/tools/look.py calls bind() from Jami's ConversationAdapter.configureVideo and
 * release() when a row is recycled.
 */
package cx.ring.copper

import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.graphics.drawable.Drawable
import android.media.MediaPlayer
import android.net.Uri
import android.util.Log
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageView
import java.io.File

object CopperVideo {
    private const val TAG = "CopperVideo"
    private val EXTENSIONS = setOf("webm", "mp4", "mkv", "mov")

    @JvmStatic
    fun isVideoMessage(name: String?): Boolean {
        val n = name?.substringAfterLast('/') ?: return false
        val ext = n.substringAfterLast('.', "").lowercase()
        return ext in EXTENSIONS && (n.startsWith("video_") || n.startsWith("video-"))
    }

    private class Playing(val texture: TextureView, var player: MediaPlayer?, var surface: Surface?)

    /** Makes [image] (inside [card]) a square video message; false when [name] is not
     *  one (Jami's own look stays). [full] opens it full screen. */
    @JvmStatic
    fun bind(
        image: ImageView,
        card: FrameLayout,
        path: File,
        name: String?,
        thumbnail: Bitmap?,
        side: Int,
        play: Drawable?,
        full: View.OnClickListener,
    ): Boolean {
        release(image)
        if (!isVideoMessage(name ?: path.name)) return false
        image.adjustViewBounds = false
        image.maxHeight = Int.MAX_VALUE
        image.scaleType = ImageView.ScaleType.CENTER_CROP
        image.layoutParams = image.layoutParams.apply {
            width = side
            height = side
        }
        card.foreground = play
        image.setOnClickListener { v ->
            if (image.getTag(cx.ring.R.id.copper_video) != null) {
                // Playing: the second tap goes full screen.
                release(image)
                card.foreground = play
                full.onClick(v)
            } else if (path.exists()) {
                start(image, card, path, side, play)
            } else {
                full.onClick(v)
            }
        }
        return true
    }

    private fun start(image: ImageView, card: FrameLayout, path: File, side: Int, play: Drawable?) {
        val texture = TextureView(image.context)
        val state = Playing(texture, null, null)
        image.setTag(cx.ring.R.id.copper_video, state)
        card.foreground = null
        card.addView(texture, FrameLayout.LayoutParams(side, side))
        // Taps on the playing video reach the picture's listener (full screen).
        texture.setOnClickListener { image.performClick() }
        texture.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(st: SurfaceTexture, w: Int, h: Int) {
                if (image.getTag(cx.ring.R.id.copper_video) !== state) return
                try {
                    val surface = Surface(st)
                    state.surface = surface
                    val player = MediaPlayer()
                    state.player = player
                    player.setDataSource(image.context, Uri.fromFile(path))
                    player.setSurface(surface)
                    player.setOnVideoSizeChangedListener { _, vw, vh -> crop(texture, vw, vh, side) }
                    player.setOnPreparedListener { it.start() }
                    player.setOnCompletionListener {
                        release(image)
                        card.foreground = play
                    }
                    player.setOnErrorListener { _, what, extra ->
                        Log.w(TAG, "can't play $path: $what/$extra")
                        release(image)
                        card.foreground = play
                        true
                    }
                    player.prepareAsync()
                } catch (e: Exception) {
                    Log.w(TAG, "can't play $path", e)
                    release(image)
                    card.foreground = play
                }
            }

            override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, w: Int, h: Int) {}
            override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean = true
            override fun onSurfaceTextureUpdated(st: SurfaceTexture) {}
        }
    }

    /** Fills the square, centred: the longer side cut equally on both ends. */
    private fun crop(texture: TextureView, vw: Int, vh: Int, side: Int) {
        if (vw <= 0 || vh <= 0) return
        val k = maxOf(side.toFloat() / vw, side.toFloat() / vh)
        // The texture stretches the video to the square; scale it back to its proportions.
        val sx = vw * k / side
        val sy = vh * k / side
        texture.setTransform(Matrix().apply { setScale(sx, sy, side / 2f, side / 2f) })
    }

    /** Stops what [image]'s row plays (it scrolled away, or it ended). */
    @JvmStatic
    fun release(image: View?) {
        val state = image?.getTag(cx.ring.R.id.copper_video) as? Playing ?: return
        image.setTag(cx.ring.R.id.copper_video, null)
        state.player?.let { p ->
            try {
                if (p.isPlaying) p.stop()
            } catch (_: Exception) {
            }
            p.release()
        }
        state.surface?.release()
        (state.texture.parent as? ViewGroup)?.removeView(state.texture)
    }
}
