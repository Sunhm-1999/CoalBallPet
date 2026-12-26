package com.haimingsun.meiqiu.amap

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.view.View
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import com.amap.api.maps.AMap
import com.amap.api.maps.CameraUpdateFactory
import com.amap.api.maps.MapsInitializer
import com.amap.api.maps.TextureMapView
import com.amap.api.maps.model.BitmapDescriptorFactory
import com.amap.api.maps.model.CameraPosition
import com.amap.api.maps.model.CircleOptions
import com.amap.api.maps.model.LatLng
import com.amap.api.maps.model.LatLngBounds
import com.amap.api.maps.model.Marker
import com.amap.api.maps.model.MarkerOptions
import com.amap.api.maps.model.MyLocationStyle
import com.amap.api.maps.model.PolygonOptions
import com.amap.api.maps.model.PolylineOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import java.io.ByteArrayOutputStream
import java.util.HashMap

class NativeAmapPlatformView(
    context: Context,
    viewId: Int,
    args: Map<*, *>?,
    messenger: BinaryMessenger,
    private val lifecycleOwner: LifecycleOwner,
) : PlatformView,
    MethodChannel.MethodCallHandler,
    DefaultLifecycleObserver {

    private val channel = MethodChannel(messenger, "native_amap_$viewId")
    // 延迟创建地图视图：隐私声明必须先于 TextureMapView 构造执行，
    // 否则 SDK 会以 555570（隐私合规校验失败）拒绝渲染瓦片。
    private val mapView: TextureMapView by lazy { TextureMapView(context) }
    private val map: AMap by lazy { mapView.map }
    private var disposed = false
    private var destroyed = false
    private var mapViewCreated = false
    private var pendingScreenShot: MethodChannel.Result? = null
    private val markersById = HashMap<String, Marker>()

    init {
        MapsInitializer.updatePrivacyShow(context, true, true)
        MapsInitializer.updatePrivacyAgree(context, true)

        channel.setMethodCallHandler(this)
        lifecycleOwner.lifecycle.addObserver(this)
        configureMap(args)
    }

    private fun configureMap(args: Map<*, *>?) {
        val options = args?.asMap("options")
        configureCamera(args?.asMap("initialCameraPosition"))
        configureOptions(options)
        addPolygons(args?.get("polygons") as? List<*>)
        addCircles(args?.get("circles") as? List<*>)
        addMarkers(args?.get("markers") as? List<*>)
        addPolylines(args?.get("polylines") as? List<*>)
        configureLocation(options?.booleanValue("myLocationEnabled", false) ?: false)
        map.setOnMapClickListener { latLng ->
            channel.invokeMethod(
                "mapTapped",
                listOf(latLng.latitude, latLng.longitude),
            )
        }
        map.setOnMarkerClickListener { marker ->
            val id = markerId(marker)
            if (id != null) {
                channel.invokeMethod("markerTapped", id)
            }
            true
        }
        map.setOnMarkerDragListener(
            object : AMap.OnMarkerDragListener {
                override fun onMarkerDragStart(marker: Marker) = Unit

                override fun onMarkerDrag(marker: Marker) = Unit

                override fun onMarkerDragEnd(marker: Marker) {
                    val id = markerId(marker)
                    if (id == null) return
                    channel.invokeMethod(
                        "markerDragEnd",
                        mapOf(
                            "id" to id,
                            "position" to listOf(
                                marker.position.latitude,
                                marker.position.longitude,
                            ),
                        ),
                    )
                }
            },
        )
        map.setOnCameraChangeListener(
            object : AMap.OnCameraChangeListener {
                override fun onCameraChange(position: CameraPosition?) = notifyCameraMoved()

                override fun onCameraChangeFinish(position: CameraPosition?) = notifyCameraMoved()
            },
        )
    }

    private fun notifyCameraMoved() {
        if (disposed) return
        channel.invokeMethod("cameraMove", null)
    }

    private fun configureCamera(raw: Map<*, *>?) {
        if (raw == null) return
        val target = raw["target"] as? List<*>
        val lat = target?.getOrNull(0)?.toDoubleOrNull() ?: return
        val lng = target.getOrNull(1)?.toDoubleOrNull() ?: return
        val zoom = raw["zoom"]?.toDoubleOrNull() ?: 10.0
        map.moveCamera(CameraUpdateFactory.newLatLngZoom(LatLng(lat, lng), zoom.toFloat()))
    }

    private fun configureOptions(raw: Map<*, *>?) {
        if (raw == null) return
        map.setTrafficEnabled(raw.booleanValue("trafficEnabled", false))
        map.setTouchPoiEnable(raw.booleanValue("touchPoiEnabled", true))
        map.showBuildings(raw.booleanValue("buildingsEnabled", true))
        map.showMapText(raw.booleanValue("labelsEnabled", true))

        val uiSettings = map.uiSettings
        uiSettings.setCompassEnabled(raw.booleanValue("compassEnabled", false))
        uiSettings.setScaleControlsEnabled(raw.booleanValue("scaleEnabled", true))
        uiSettings.setZoomGesturesEnabled(raw.booleanValue("zoomGesturesEnabled", true))
        uiSettings.setScrollGesturesEnabled(raw.booleanValue("scrollGesturesEnabled", true))
        uiSettings.setRotateGesturesEnabled(raw.booleanValue("rotateGesturesEnabled", true))
        uiSettings.setTiltGesturesEnabled(raw.booleanValue("tiltGesturesEnabled", true))
        uiSettings.setZoomControlsEnabled(false)
        val renderFps = raw["renderFps"]?.toDoubleOrNull()?.toInt() ?: 0
        if (renderFps > 0) {
            map.setRenderFps(renderFps)
        }
    }

    private fun addMarkers(rawItems: List<*>?) {
        if (rawItems == null) return
        for (item in rawItems) {
            val raw = item as? Map<*, *> ?: continue
            val position = raw.latLng("position") ?: continue
            val hue = raw["hue"]?.toDoubleOrNull() ?: 0.0
            val iconBytes = raw["iconBytes"] as? ByteArray
            val anchor = raw["anchor"] as? List<*>
            val id = raw["id"] as? String
            val options = MarkerOptions()
                .position(position)
                .zIndex((raw["zIndex"]?.toDoubleOrNull() ?: 0.0).toFloat())
                .draggable(raw.booleanValue("draggable", false))
            val icon = customMarkerIcon(iconBytes)
            if (icon != null) {
                options.icon(icon)
            } else {
                options.icon(BitmapDescriptorFactory.defaultMarker(hue.toFloat()))
            }
            anchor?.let { values ->
                val x = values.getOrNull(0)?.toDoubleOrNull() ?: return@let
                val y = values.getOrNull(1)?.toDoubleOrNull() ?: return@let
                options.anchor(x.toFloat(), y.toFloat())
            }

            (raw["title"] as? String)?.let { options.title(it) }
            (raw["snippet"] as? String)?.let { options.snippet(it) }
            val marker = map.addMarker(options)
            if (id != null && marker != null) {
                markersById[id] = marker
            }
            marker?.isClickable = raw.booleanValue("clickable", true)
        }
    }

    private fun markerId(marker: Marker): String? {
        for ((id, stored) in markersById) {
            if (stored === marker) return id
        }
        return null
    }

    private fun customMarkerIcon(bytes: ByteArray?): com.amap.api.maps.model.BitmapDescriptor? {
        if (bytes == null || bytes.isEmpty()) return null
        val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val maxSize = 512f
        val scale = minOf(1f, maxSize / maxOf(decoded.width, decoded.height).toFloat())
        val bitmap = if (scale < 1f) {
            Bitmap.createScaledBitmap(
                decoded,
                maxOf(1, (decoded.width * scale).toInt()),
                maxOf(1, (decoded.height * scale).toInt()),
                true,
            )
        } else {
            decoded
        }
        return BitmapDescriptorFactory.fromBitmap(bitmap)
    }

    private fun addPolylines(rawItems: List<*>?) {
        if (rawItems == null) return
        for (item in rawItems) {
            val raw = item as? Map<*, *> ?: continue
            val points = raw.latLngList("points")
            if (points.isEmpty()) continue

            val options = PolylineOptions()
            options.setPoints(points)
            options.width((raw["width"]?.toDoubleOrNull() ?: 12.0).toFloat())
            options.color(colorInt(raw["color"]))
            options.lineCapType(lineCapType(raw["capType"] as? String))
            options.lineJoinType(lineJoinType(raw["joinType"] as? String))
            map.addPolyline(options)
        }
    }

    private fun addPolygons(rawItems: List<*>?) {
        if (rawItems == null) return
        for (item in rawItems) {
            val raw = item as? Map<*, *> ?: continue
            val points = raw.latLngList("points")
            if (points.size < 3) continue

            val options = PolygonOptions()
            options.addAll(points)
            options.strokeWidth((raw["strokeWidth"]?.toDoubleOrNull() ?: 3.0).toFloat())
            options.strokeColor(colorInt(raw["strokeColor"]))
            options.fillColor(colorInt(raw["fillColor"]))
            map.addPolygon(options)
        }
    }

    private fun addCircles(rawItems: List<*>?) {
        if (rawItems == null) return
        for (item in rawItems) {
            val raw = item as? Map<*, *> ?: continue
            val center = raw.latLng("center") ?: continue
            val radius = raw["radiusMeters"]?.toDoubleOrNull() ?: continue
            if (radius <= 0) continue

            val options = CircleOptions()
            options.center(center)
            options.radius(radius)
            options.strokeWidth((raw["strokeWidth"]?.toDoubleOrNull() ?: 3.0).toFloat())
            options.strokeColor(colorInt(raw["strokeColor"]))
            options.fillColor(colorInt(raw["fillColor"]))
            map.addCircle(options)
        }
    }

    private fun configureLocation(enabled: Boolean) {
        map.myLocationStyle = MyLocationStyle()
        map.setOnMyLocationChangeListener { location ->
            if (disposed) return@setOnMyLocationChangeListener
            channel.invokeMethod(
                "locationChanged",
                mapOf(
                    "latLng" to listOf(location.latitude, location.longitude),
                    "provider" to (location.provider ?: ""),
                    "accuracy" to location.accuracy.toDouble(),
                    "altitude" to location.altitude,
                    "bearing" to location.bearing,
                    "speed" to location.speed,
                    "time" to location.time,
                ),
            )
        }
        map.setMyLocationEnabled(enabled)
    }

    override fun getView(): View {
        mapViewCreated = true
        return mapView
    }

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "moveTo" -> {
                moveTo(call.arguments as? Map<*, *>)
                result.success(null)
            }

            "moveToBounds" -> {
                moveToBounds(call.arguments as? Map<*, *>)
                result.success(null)
            }

            "toScreenLocation" -> {
                val raw = call.arguments as? List<*>
                val lat = raw?.getOrNull(0)?.toDoubleOrNull()
                val lng = raw?.getOrNull(1)?.toDoubleOrNull()
                val projection = map.projection
                if (lat == null || lng == null || projection == null) {
                    result.error("invalid_point", "invalid point", null)
                    return
                }
                val point = projection.toScreenLocation(LatLng(lat, lng))
                val density = mapView.context.resources.displayMetrics.density
                result.success(listOf(point.x / density, point.y / density))
            }

            "screenShot" -> captureScreenShot(result)

            "getCameraPosition" -> {
                val position = map.cameraPosition
                val target = position?.target
                if (position == null || target == null) {
                    result.success(null)
                } else {
                    result.success(
                        listOf(
                            target.latitude,
                            target.longitude,
                            position.zoom.toDouble(),
                            position.bearing.toDouble(),
                            position.tilt.toDouble(),
                        ),
                    )
                }
            }

            "updateMap" -> {
                updateMap(call.arguments as? Map<*, *>)
                result.success(null)
            }

            "dispose" -> {
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    /// 截取当前地图画面为 PNG 字节。结果通过 AMap 异步截屏回调返回，
    /// 同一时刻只允许一个截屏请求。
    private fun captureScreenShot(result: MethodChannel.Result) {
        if (pendingScreenShot != null) {
            result.error("busy", "screen shot in progress", null)
            return
        }
        pendingScreenShot = result
        map.getMapScreenShot(
            object : AMap.OnMapScreenShotListener {
                override fun onMapScreenShot(bitmap: Bitmap?) {
                    deliverScreenShot(bitmap)
                }

                override fun onMapScreenShot(bitmap: Bitmap?, status: Int) {
                    deliverScreenShot(bitmap)
                }
            },
        )
    }

    private fun deliverScreenShot(bitmap: Bitmap?) {
        val current = pendingScreenShot ?: return
        pendingScreenShot = null
        if (bitmap == null) {
            current.success(null)
            return
        }
        try {
            val output = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
            current.success(output.toByteArray())
        } catch (error: Exception) {
            current.success(null)
        }
    }

    private fun moveTo(raw: Map<*, *>?) {
        if (raw == null) return
        val target = raw.latLng("target") ?: return
        val zoom = raw["zoom"]?.toDoubleOrNull()
        val update = if (zoom == null) {
            CameraUpdateFactory.newLatLng(target)
        } else {
            CameraUpdateFactory.newLatLngZoom(target, zoom.toFloat())
        }
        map.moveCamera(update)
    }

    private fun moveToBounds(raw: Map<*, *>?) {
        if (raw == null) return
        val southwest = raw.latLng("southwest") ?: return
        val northeast = raw.latLng("northeast") ?: return
        val padding = raw["padding"]?.toDoubleOrNull()?.toInt() ?: 72
        map.moveCamera(
            CameraUpdateFactory.newLatLngBounds(
                LatLngBounds(southwest, northeast),
                padding,
            ),
        )
    }

    private fun updateMap(raw: Map<*, *>?) {
        if (raw == null) return
        configureOptions(raw.asMap("options"))
        map.clear()
        markersById.clear()
        addPolygons(raw.get("polygons") as? List<*>)
        addCircles(raw.get("circles") as? List<*>)
        addMarkers(raw.get("markers") as? List<*>)
        addPolylines(raw.get("polylines") as? List<*>)
    }

    private fun lineCapType(name: String?): PolylineOptions.LineCapType {
        return when (name) {
            "square" -> PolylineOptions.LineCapType.LineCapSquare
            "round" -> PolylineOptions.LineCapType.LineCapRound
            else -> PolylineOptions.LineCapType.LineCapButt
        }
    }

    private fun lineJoinType(name: String?): PolylineOptions.LineJoinType {
        return when (name) {
            "miter" -> PolylineOptions.LineJoinType.LineJoinMiter
            "round" -> PolylineOptions.LineJoinType.LineJoinRound
            else -> PolylineOptions.LineJoinType.LineJoinBevel
        }
    }

    override fun onCreate(owner: LifecycleOwner) {
        if (disposed) return
        mapViewCreated = true
        mapView.onCreate(null)
    }

    override fun onResume(owner: LifecycleOwner) {
        if (disposed) return
        mapViewCreated = true
        mapView.onResume()
    }

    override fun onPause(owner: LifecycleOwner) {
        if (disposed) return
        mapViewCreated = true
        mapView.onPause()
    }

    override fun onDestroy(owner: LifecycleOwner) {
        destroyMapView()
    }

    override fun dispose() {
        if (disposed) return
        disposed = true
        pendingScreenShot?.success(null)
        pendingScreenShot = null
        channel.setMethodCallHandler(null)
        lifecycleOwner.lifecycle.removeObserver(this)
        destroyMapView()
    }

    private fun destroyMapView() {
        if (destroyed) return
        destroyed = true
        if (mapViewCreated) {
            mapView.onDestroy()
        }
    }
}

private fun Map<*, *>.asMap(key: String): Map<*, *>? {
    return this[key] as? Map<*, *>
}

private fun Map<*, *>.booleanValue(key: String, default: Boolean): Boolean {
    return this[key] as? Boolean ?: default
}

private fun Map<*, *>.latLng(key: String): LatLng? {
    val raw = this[key] as? List<*>
    val lat = raw?.getOrNull(0)?.toDoubleOrNull() ?: return null
    val lng = raw.getOrNull(1)?.toDoubleOrNull() ?: return null
    return LatLng(lat, lng)
}

private fun Map<*, *>.latLngList(key: String): List<LatLng> {
    val raw = this[key] as? List<*> ?: return emptyList()
    return raw.mapNotNull { item ->
        val point = item as? List<*>
        val lat = point?.getOrNull(0)?.toDoubleOrNull()
        val lng = point?.getOrNull(1)?.toDoubleOrNull()
        if (lat == null || lng == null) null else LatLng(lat, lng)
    }
}

private fun colorInt(value: Any?): Int {
    return when (value) {
        is Number -> value.toInt()
        else -> 0xFFFF5A7A.toInt()
    }
}

private fun Any?.toDoubleOrNull(): Double? {
    return when (this) {
        is Number -> toDouble()
        is String -> toDoubleOrNull()
        else -> null
    }
}
