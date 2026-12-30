package com.focuswall.bwallpaper.wallpaper

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder

class FocusWallpaperService : WallpaperService() {
    override fun onCreateEngine(): Engine = FocusEngine()

    inner class FocusEngine : Engine() {
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            color = Color.argb(45, 255, 255, 255)
        }

        override fun onSurfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            drawFrame(holder, width, height)
        }

        override fun onVisibilityChanged(visible: Boolean) {
            super.onVisibilityChanged(visible)
            if (visible) {
                val frame = surfaceHolder.surfaceFrame
                if (frame.width() > 0 && frame.height() > 0) {
                    drawFrame(surfaceHolder, frame.width(), frame.height())
                }
            }
        }

        private fun drawFrame(holder: SurfaceHolder, width: Int, height: Int) {
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas() ?: return
                paint.shader = LinearGradient(
                    0f, 0f, width.toFloat(), height.toFloat(),
                    intArrayOf(Color.rgb(12, 13, 16), Color.rgb(24, 26, 32), Color.rgb(8, 9, 11)),
                    null,
                    Shader.TileMode.CLAMP
                )
                canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
                canvas.drawCircle(width / 2f, height / 2f, minOf(width, height) * 0.18f, ringPaint)
            } finally {
                if (canvas != null) holder.unlockCanvasAndPost(canvas)
            }
        }
    }
}
