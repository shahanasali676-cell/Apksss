package com.scanpro.app

import android.graphics.PointF
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.opencv.android.OpenCVLoader
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfPoint
import org.opencv.core.Point
import org.opencv.core.Size
import org.opencv.imgcodecs.Imgcodecs
import org.opencv.imgproc.Imgproc
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val channelName = "scanpro/document_detector"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "detect") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val width = call.argument<Int>("width") ?: 1
                val height = call.argument<Int>("height") ?: 1
                val format = call.argument<String>("sourceFormat") ?: "gray"
                executor.execute {
                    try {
                        OpenCVLoader.initLocal()
                        val detection = detect(bytes, width, height, format)
                        runOnUiThread { result.success(detection) }
                    } catch (error: Throwable) {
                        runOnUiThread { result.error("DETECTION_FAILED", error.message, null) }
                    }
                }
            }
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }

    private fun detect(bytes: ByteArray?, width: Int, height: Int, format: String): Map<String, Any>? {
        if (bytes == null || bytes.isEmpty()) return null
        val source = when (format) {
            "jpeg" -> Imgcodecs.imdecode(bytes, Imgcodecs.IMREAD_COLOR)
            "bgra" -> {
                val rgba = Mat(height, width, CvType.CV_8UC4)
                rgba.put(0, 0, bytes)
                Imgproc.cvtColor(rgba, rgba, Imgproc.COLOR_BGRA2BGR)
                rgba
            }
            else -> {
                val gray = Mat(height, width, CvType.CV_8UC1)
                gray.put(0, 0, bytes)
                gray
            }
        }
        if (source.empty()) return null
        val gray = Mat()
        Imgproc.cvtColor(source, gray, Imgproc.COLOR_BGR2GRAY)
        val blurred = Mat()
        Imgproc.GaussianBlur(gray, blurred, Size(5.0, 5.0), 0.0)
        val edges = Mat()
        Imgproc.Canny(blurred, edges, 55.0, 150.0)
        val kernel = Imgproc.getStructuringElement(Imgproc.MORPH_RECT, Size(5.0, 5.0))
        Imgproc.dilate(edges, edges, kernel)

        val contours = ArrayList<MatOfPoint>()
        Imgproc.findContours(edges, contours, org.opencv.core.RetrievalMode.RETR_LIST, org.opencv.core.ContourApproximationMode.APPROX_SIMPLE)
        var best: MatOfPoint? = null
        var bestArea = 0.0
        for (contour in contours) {
            val area = abs(Imgproc.contourArea(contour))
            if (area > bestArea) {
                bestArea = area
                best = contour
            }
        }
        val imageArea = source.width().toDouble() * source.height().toDouble()
        val areaRatio = bestArea / max(imageArea, 1.0)
        if (best == null || areaRatio < 0.08) return null

        val perimeter = Imgproc.arcLength(best, true)
        val approximation = MatOfPoint()
        Imgproc.approxPolyDP(best, approximation, 0.025 * perimeter, true)
        var points = approximation.toArray().map { PointF(it.x.toFloat(), it.y.toFloat()) }
        if (points.size != 4) {
            val rotated = MatOfPoint()
            Imgproc.boxPoints(Imgproc.minAreaRect(best), rotated)
            points = rotated.toArray().map { PointF(it.x.toFloat(), it.y.toFloat()) }
        }
        if (points.size != 4) return null
        val ordered = order(points)
        val topWidth = distance(ordered[0], ordered[1])
        val bottomWidth = distance(ordered[3], ordered[2])
        val leftHeight = distance(ordered[0], ordered[3])
        val rightHeight = distance(ordered[1], ordered[2])
        val aspect = ((topWidth + bottomWidth) / max(1f, leftHeight + rightHeight)) * 2f
        val pageType = when {
            aspect > 1.45f -> "book"
            aspect < 0.72f -> "receipt"
            else -> "document"
        }
        val confidence = min(0.92, 0.52 + areaRatio * 0.55).toDouble()
        val hint = when {
            areaRatio < 0.25 -> "moveCloser"
            confidence < 0.68 -> "holdSteady"
            else -> "none"
        }
        return mapOf(
            "quad" to mapOf(
                "topLeft" to ordered[0].toMap(),
                "topRight" to ordered[1].toMap(),
                "bottomRight" to ordered[2].toMap(),
                "bottomLeft" to ordered[3].toMap(),
            ),
            "confidence" to confidence,
            "pageType" to pageType,
            "hint" to hint,
        )
    }

    private fun order(points: List<PointF>): List<PointF> {
        val center = PointF(
            points.map { it.x.toDouble() }.sum().toFloat() / 4f,
            points.map { it.y.toDouble() }.sum().toFloat() / 4f,
        )
        return points.sortedWith(compareBy { kotlin.math.atan2(it.y - center.y, it.x - center.x).toDouble() }).toMutableList().also { ordered ->
            var start = 0
            for (i in 1 until ordered.size) {
                if (ordered[i].x + ordered[i].y < ordered[start].x + ordered[start].y) start = i
            }
            val rotated = ordered.subList(start, ordered.size).toMutableList()
            rotated.addAll(ordered.subList(0, start))
            val area = (0 until 4).sumOf { i ->
                val a = rotated[i]
                val b = rotated[(i + 1) % 4]
                a.x.toDouble() * b.y.toDouble() - b.x.toDouble() * a.y.toDouble()
            } / 2.0
            if (area > 0) {
                val tmp = rotated[1]
                rotated[1] = rotated[3]
                rotated[3] = tmp
            }
            ordered.clear()
            ordered.addAll(rotated)
        }
    }

    private fun distance(a: PointF, b: PointF): Float {
        val dx = a.x - b.x
        val dy = a.y - b.y
        return kotlin.math.sqrt(dx * dx + dy * dy)
    }

    private fun PointF.toMap(): Map<String, Double> = mapOf("x" to x.toDouble(), "y" to y.toDouble())
}
