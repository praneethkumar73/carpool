package com.rideflow.core.designsystem.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import android.annotation.SuppressLint
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import com.rideflow.core.designsystem.theme.RideFlowColors
import com.rideflow.core.model.DailyEarningPoint
import com.rideflow.core.model.SeatSlot
import com.rideflow.core.model.SeatStatus

/**
 * Custom vector onboarding artwork matching Atlas Screens 02, 03, and 04.
 */
@Composable
fun OnboardingIllustration(pageIndex: Int, modifier: Modifier = Modifier) {
    Box(
        modifier = modifier
            .size(220.dp)
            .clip(CircleShape)
            .background(RideFlowColors.SoftBlueTint.copy(alpha = 0.65f)),
        contentAlignment = Alignment.Center
    ) {
        when (pageIndex) {
            0 -> {
                // Share Journeys: two travelers & speech bubbles
                Canvas(Modifier.fillMaxSize().padding(24.dp)) {
                    val w = size.width
                    val h = size.height
                    // Speech bubbles
                    drawRoundRect(
                        color = RideFlowColors.SkyAccent.copy(alpha = 0.35f),
                        topLeft = Offset(w * 0.28f, h * 0.12f),
                        size = Size(w * 0.28f, h * 0.16f),
                        cornerRadius = CornerRadius(14f, 14f)
                    )
                    drawRoundRect(
                        color = RideFlowColors.RoyalBlue.copy(alpha = 0.25f),
                        topLeft = Offset(w * 0.48f, h * 0.20f),
                        size = Size(w * 0.26f, h * 0.14f),
                        cornerRadius = CornerRadius(14f, 14f)
                    )
                    // Left traveler
                    drawCircle(RideFlowColors.DeepNavy, radius = w * 0.08f, center = Offset(w * 0.30f, h * 0.44f))
                    drawRoundRect(
                        color = RideFlowColors.RoyalBlue,
                        topLeft = Offset(w * 0.21f, h * 0.54f),
                        size = Size(w * 0.18f, h * 0.28f),
                        cornerRadius = CornerRadius(24f, 24f)
                    )
                    // Right traveler
                    drawCircle(RideFlowColors.DeepNavy, radius = w * 0.08f, center = Offset(w * 0.70f, h * 0.44f))
                    drawRoundRect(
                        color = RideFlowColors.DeepNavy,
                        topLeft = Offset(w * 0.61f, h * 0.54f),
                        size = Size(w * 0.18f, h * 0.28f),
                        cornerRadius = CornerRadius(24f, 24f)
                    )
                    // Connecting road arc
                    drawLine(
                        color = RideFlowColors.SkyAccent,
                        start = Offset(w * 0.15f, h * 0.86f),
                        end = Offset(w * 0.85f, h * 0.86f),
                        strokeWidth = 10f,
                        cap = StrokeCap.Round
                    )
                }
            }
            1 -> {
                // Save Costs & Eco: emerald savings bag + eco leaves
                Box(contentAlignment = Alignment.Center) {
                    Canvas(Modifier.fillMaxSize().padding(28.dp)) {
                        val w = size.width
                        val h = size.height
                        // Eco leaves
                        drawOval(
                            color = RideFlowColors.Emerald.copy(alpha = 0.85f),
                            topLeft = Offset(w * 0.68f, h * 0.16f),
                            size = Size(w * 0.22f, h * 0.14f)
                        )
                        drawOval(
                            color = RideFlowColors.SkyAccent.copy(alpha = 0.6f),
                            topLeft = Offset(w * 0.12f, h * 0.26f),
                            size = Size(w * 0.18f, h * 0.12f)
                        )
                        // Money bag body
                        drawCircle(
                            color = RideFlowColors.Emerald,
                            radius = w * 0.26f,
                            center = Offset(w * 0.5f, h * 0.54f)
                        )
                        drawRoundRect(
                            color = Color(0xFF059669),
                            topLeft = Offset(w * 0.37f, h * 0.25f),
                            size = Size(w * 0.26f, h * 0.10f),
                            cornerRadius = CornerRadius(12f, 12f)
                        )
                        // Supporting hand base
                        drawRoundRect(
                            color = RideFlowColors.RoyalBlue,
                            topLeft = Offset(w * 0.14f, h * 0.72f),
                            size = Size(w * 0.22f, h * 0.16f),
                            cornerRadius = CornerRadius(16f, 16f)
                        )
                        drawRoundRect(
                            color = Color(0xFFFDBA74),
                            topLeft = Offset(w * 0.30f, h * 0.74f),
                            size = Size(w * 0.44f, h * 0.12f),
                            cornerRadius = CornerRadius(18f, 18f)
                        )
                    }
                    Text("₹", fontSize = 42.sp, fontWeight = FontWeight.ExtraBold, color = Color.White, modifier = Modifier.offset(y = 6.dp))
                }
            }
            else -> {
                // Verified Members: trio of trusted profiles + green verified shield
                Box(contentAlignment = Alignment.Center) {
                    Canvas(Modifier.fillMaxSize().padding(22.dp)) {
                        val w = size.width
                        val h = size.height
                        // Left member
                        drawCircle(RideFlowColors.SkyAccent, radius = w * 0.11f, center = Offset(w * 0.26f, h * 0.40f))
                        drawRoundRect(RideFlowColors.RoyalBlue.copy(alpha = 0.75f), Offset(w * 0.14f, h * 0.53f), Size(w * 0.24f, h * 0.26f), CornerRadius(24f, 24f))
                        // Right member
                        drawCircle(RideFlowColors.SkyAccent, radius = w * 0.11f, center = Offset(w * 0.74f, h * 0.40f))
                        drawRoundRect(RideFlowColors.RoyalBlue.copy(alpha = 0.75f), Offset(w * 0.62f, h * 0.53f), Size(w * 0.24f, h * 0.26f), CornerRadius(24f, 24f))
                        // Center primary member
                        drawCircle(RideFlowColors.DeepNavy, radius = w * 0.13f, center = Offset(w * 0.50f, h * 0.36f))
                        drawRoundRect(RideFlowColors.DeepNavy, Offset(w * 0.34f, h * 0.51f), Size(w * 0.32f, h * 0.32f), CornerRadius(28f, 28f))
                    }
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomEnd)
                            .padding(26.dp)
                            .size(50.dp)
                            .clip(CircleShape)
                            .background(RideFlowColors.Emerald)
                            .border(4.dp, Color.White, CircleShape),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Default.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(28.dp))
                    }
                }
            }
        }
    }
}

/**
 * Sleek modern sedan graphic matching Atlas Screens 23, 40, 49, and 57.
 */
@Composable
fun VehicleShowcaseGraphic(
    accentColor: Color = RideFlowColors.RoyalBlue,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        // Ground shadow
        drawOval(
            color = Color(0x220F172A),
            topLeft = Offset(w * 0.10f, h * 0.76f),
            size = Size(w * 0.80f, h * 0.14f)
        )
        // Car body silhouette
        val body = Path().apply {
            moveTo(w * 0.12f, h * 0.66f)
            lineTo(w * 0.15f, h * 0.50f)
            lineTo(w * 0.30f, h * 0.44f)
            lineTo(w * 0.42f, h * 0.24f)
            lineTo(w * 0.68f, h * 0.24f)
            lineTo(w * 0.80f, h * 0.46f)
            lineTo(w * 0.90f, h * 0.52f)
            lineTo(w * 0.90f, h * 0.68f)
            lineTo(w * 0.12f, h * 0.68f)
            close()
        }
        drawPath(body, color = Color(0xFFE2E8F0))
        drawPath(body, color = RideFlowColors.DeepNavy, style = Stroke(width = 3f, join = StrokeJoin.Round))

        // Windows
        val cabin = Path().apply {
            moveTo(w * 0.35f, h * 0.44f)
            lineTo(w * 0.44f, h * 0.29f)
            lineTo(w * 0.65f, h * 0.29f)
            lineTo(w * 0.75f, h * 0.44f)
            close()
        }
        drawPath(cabin, color = RideFlowColors.DeepNavy.copy(alpha = 0.82f))

        // Accent headlight strip
        drawRoundRect(
            color = accentColor,
            topLeft = Offset(w * 0.82f, h * 0.53f),
            size = Size(w * 0.07f, h * 0.05f),
            cornerRadius = CornerRadius(6f, 6f)
        )

        // Wheels
        val wheelRadius = h * 0.14f
        listOf(w * 0.28f, w * 0.73f).forEach { cx ->
            drawCircle(RideFlowColors.MidnightNavy, radius = wheelRadius, center = Offset(cx, h * 0.69f))
            drawCircle(Color(0xFFCBD5E1), radius = wheelRadius * 0.52f, center = Offset(cx, h * 0.69f))
        }
    }
}

/**
 * Interactive top-down vehicle seat selector matching Atlas Screen 24.
 */
@Composable
fun TopDownSeatSelector(
    seats: List<SeatSlot>,
    selectedSeatIds: Set<String>,
    onToggleSeat: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    Box(
        modifier = modifier
            .width(210.dp)
            .height(330.dp),
        contentAlignment = Alignment.Center
    ) {
        // Sleek car chassis top-down silhouette
        Canvas(modifier = Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            drawRoundRect(
                color = Color(0xFFE2E8F0),
                topLeft = Offset(w * 0.06f, h * 0.03f),
                size = Size(w * 0.88f, h * 0.94f),
                cornerRadius = CornerRadius(72f, 72f)
            )
            drawRoundRect(
                color = Color(0xFFF8FAFC),
                topLeft = Offset(w * 0.10f, h * 0.06f),
                size = Size(w * 0.80f, h * 0.88f),
                cornerRadius = CornerRadius(62f, 62f)
            )
            // Front windshield
            drawRoundRect(
                color = RideFlowColors.DeepNavy.copy(alpha = 0.14f),
                topLeft = Offset(w * 0.18f, h * 0.16f),
                size = Size(w * 0.64f, h * 0.13f),
                cornerRadius = CornerRadius(24f, 24f)
            )
            // Rear window
            drawRoundRect(
                color = RideFlowColors.DeepNavy.copy(alpha = 0.12f),
                topLeft = Offset(w * 0.20f, h * 0.78f),
                size = Size(w * 0.60f, h * 0.09f),
                cornerRadius = CornerRadius(20f, 20f)
            )
            // Chassis outline
            drawRoundRect(
                color = RideFlowColors.Border,
                topLeft = Offset(w * 0.06f, h * 0.03f),
                size = Size(w * 0.88f, h * 0.94f),
                cornerRadius = CornerRadius(72f, 72f),
                style = Stroke(width = 3f)
            )
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = 104.dp, bottom = 76.dp, start = 28.dp, end = 28.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            val frontRow = seats.filter { it.row == 0 }.sortedBy { it.column }
            val rearRow = seats.filter { it.row == 1 }.sortedBy { it.column }

            // Front row: Driver (left) + Front Passenger (right)
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                frontRow.forEach { seat ->
                    SeatTile(
                        seat = seat,
                        isSelected = seat.seatId in selectedSeatIds,
                        onClick = {
                            if (seat.status == SeatStatus.AVAILABLE || seat.seatId in selectedSeatIds) {
                                onToggleSeat(seat.seatId)
                            }
                        }
                    )
                }
            }

            // Rear row: up to 3 passenger seats
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                rearRow.forEach { seat ->
                    SeatTile(
                        seat = seat,
                        isSelected = seat.seatId in selectedSeatIds,
                        onClick = {
                            if (seat.status == SeatStatus.AVAILABLE || seat.seatId in selectedSeatIds) {
                                onToggleSeat(seat.seatId)
                            }
                        }
                    )
                }
            }
        }
    }
}

@Composable
private fun SeatTile(
    seat: SeatSlot,
    isSelected: Boolean,
    onClick: () -> Unit
) {
    val bgColor = when {
        seat.status == SeatStatus.DRIVER -> Color(0xFFCBD5E1)
        seat.status == SeatStatus.BOOKED -> Color(0xFF94A3B8)
        isSelected -> RideFlowColors.RoyalBlue
        else -> Color.White
    }
    val borderColor = when {
        isSelected -> RideFlowColors.RoyalBlueDark
        seat.status == SeatStatus.AVAILABLE -> RideFlowColors.Border
        else -> Color.Transparent
    }
    val iconTint = when {
        isSelected -> Color.White
        seat.status == SeatStatus.AVAILABLE -> RideFlowColors.DeepNavy
        else -> Color.White
    }

    Box(
        modifier = Modifier
            .size(width = 44.dp, height = 54.dp)
            .clip(RoundedCornerShape(10.dp))
            .background(bgColor)
            .border(1.5.dp, borderColor, RoundedCornerShape(10.dp))
            .clickable(enabled = seat.status == SeatStatus.AVAILABLE || isSelected, onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(
                imageVector = if (seat.status == SeatStatus.DRIVER) Icons.Default.DirectionsCar else Icons.Default.EventSeat,
                contentDescription = seat.label,
                tint = iconTint,
                modifier = Modifier.size(20.dp)
            )
            Text(
                text = if (seat.status == SeatStatus.DRIVER) "DRV" else seat.seatId,
                fontSize = 9.sp,
                fontWeight = FontWeight.Bold,
                color = iconTint
            )
        }
    }
}

/**
 * Live interactive street map (CartoDB Voyager / OpenStreetMap tiles via Leaflet)
 * matching Atlas Screens 13, 14, 20, and 48.
 * Renders real zoomable/pannable road tiles immediately without requiring Google Cloud Billing,
 * with JS bridge callbacks for tap-to-pick coordinates and car marker selection.
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun InteractiveRideMapCanvas(
    modifier: Modifier = Modifier,
    originLat: Double = 19.0760,
    originLng: Double = 72.8777,
    destLat: Double = 18.5204,
    destLng: Double = 73.8567,
    showPickupHalo: Boolean = false,
    showRouteLine: Boolean = true,
    showCarPins: Boolean = false,
    showLiveNavMarker: Boolean = false,
    carPrices: List<String> = listOf("₹650", "₹850", "₹480"),
    selectedCarIndex: Int = 0,
    onCarPinClick: (Int) -> Unit = {},
    onMapTap: ((Double, Double) -> Unit)? = null
) {
    if (LocalInspectionMode.current) {
        Box(
            modifier = modifier
                .fillMaxSize()
                .background(Color(0xFFEEF2F6)),
            contentAlignment = Alignment.Center
        ) {
            Text("Interactive Map Preview", color = RideFlowColors.TextSecondary)
        }
        return
    }

    val latestOnMapTap by rememberUpdatedState(onMapTap)
    val latestOnCarPinClick by rememberUpdatedState(onCarPinClick)

    val pricesJson = remember(carPrices) {
        carPrices.take(3).joinToString(prefix = "[", postfix = "]") { "\"${it.replace("\"", "")}\"" }
    }

    val mapHtml = remember {
        """
        <!DOCTYPE html>
        <html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
          <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
          <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
          <style>
            html, body, #map { margin: 0; padding: 0; width: 100%; height: 100%; background: #eef2f6; }
            .leaflet-control-attribution { font-size: 9px !important; opacity: 0.65; }
            .rf-pin-origin {
              width: 18px; height: 18px; border-radius: 50%;
              background: #141D33; border: 3px solid #ffffff;
              box-shadow: 0 2px 6px rgba(15,23,42,0.4);
            }
            .rf-pin-dest {
              width: 20px; height: 20px; border-radius: 50%;
              background: #EF4444; border: 3px solid #ffffff;
              box-shadow: 0 2px 8px rgba(239,68,68,0.5);
            }
            .rf-pin-pickup {
              width: 22px; height: 22px; border-radius: 50%;
              background: #2563EB; border: 3.5px solid #ffffff;
              box-shadow: 0 3px 10px rgba(37,99,235,0.55);
            }
            .rf-pin-live {
              width: 28px; height: 28px; border-radius: 50%;
              background: #2563EB; border: 3px solid #ffffff;
              color: #fff; display: flex; align-items: center; justify-content: center;
              font-weight: bold; font-size: 13px;
              box-shadow: 0 0 0 8px rgba(37,99,235,0.22);
            }
            .rf-price-pill {
              padding: 4px 10px; border-radius: 20px; font-family: sans-serif;
              font-size: 12px; font-weight: 700; white-space: nowrap;
              box-shadow: 0 2px 8px rgba(15,23,42,0.22);
              border: 1.5px solid #E2E8F0;
            }
          </style>
        </head>
        <body>
          <div id="map"></div>
          <script>
            var map = L.map('map', { zoomControl: false }).setView([19.0760, 72.8777], 11);
            L.tileLayer('https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png', {
              maxZoom: 19,
              subdomains: 'abcd',
              attribution: '&copy; OpenStreetMap &copy; CARTO'
            }).addTo(map);

            var overlayGroup = L.layerGroup().addTo(map);
            var initializedView = false;

            map.on('click', function(e) {
              if (window.RideFlowBridge) {
                window.RideFlowBridge.onMapTap(e.latlng.lat, e.latlng.lng);
              }
            });

            window.updateRideFlowMap = function(oLat, oLng, dLat, dLng, showHalo, showRoute, showCars, showLive, prices, selectedIdx) {
              overlayGroup.clearLayers();
              var origin = [oLat, oLng];
              var dest = [dLat, dLng];

              if (showHalo) {
                L.circle(origin, {
                  radius: 1200,
                  color: '#2563EB',
                  weight: 2,
                  fillColor: '#2563EB',
                  fillOpacity: 0.16
                }).addTo(overlayGroup);
                var pIcon = L.divIcon({ className: '', html: '<div class="rf-pin-pickup"></div>', iconSize: [22, 22], iconAnchor: [11, 11] });
                L.marker(origin, { icon: pIcon }).addTo(overlayGroup);
                map.setView(origin, 13, { animate: true });
                initializedView = true;
              }

              if (showRoute) {
                var midLat = (oLat + dLat) / 2 + 0.06;
                var midLng = (oLng + dLng) / 2 - 0.04;
                L.polyline([origin, [midLat, midLng], dest], {
                  color: '#2563EB',
                  weight: 5,
                  opacity: 0.92
                }).addTo(overlayGroup);

                var oIcon = L.divIcon({ className: '', html: '<div class="rf-pin-origin"></div>', iconSize: [18, 18], iconAnchor: [9, 9] });
                var dIcon = L.divIcon({ className: '', html: '<div class="rf-pin-dest"></div>', iconSize: [20, 20], iconAnchor: [10, 10] });
                L.marker(origin, { icon: oIcon }).addTo(overlayGroup);
                L.marker(dest, { icon: dIcon }).addTo(overlayGroup);

                if (!initializedView) {
                  map.fitBounds(L.latLngBounds([origin, dest]), { padding: [70, 140] });
                  initializedView = true;
                }
              }

              if (showCars && prices && prices.length > 0) {
                var spots = [
                  [oLat + (dLat - oLat) * 0.25, oLng + (dLng - oLng) * 0.25],
                  [oLat + (dLat - oLat) * 0.52 + 0.05, oLng + (dLng - oLng) * 0.52 - 0.03],
                  [oLat + (dLat - oLat) * 0.78, oLng + (dLng - oLng) * 0.78]
                ];
                prices.forEach(function(price, idx) {
                  var active = idx === selectedIdx;
                  var bg = active ? '#2563EB' : '#FFFFFF';
                  var fg = active ? '#FFFFFF' : '#141D33';
                  var cIcon = L.divIcon({
                    className: '',
                    html: '<div class="rf-price-pill" style="background:' + bg + ';color:' + fg + ';">' + price + '</div>',
                    iconSize: [64, 28],
                    iconAnchor: [32, 14]
                  });
                  var m = L.marker(spots[idx], { icon: cIcon }).addTo(overlayGroup);
                  m.on('click', function() {
                    if (window.RideFlowBridge) window.RideFlowBridge.onCarPinClick(idx);
                  });
                });
              }

              if (showLive) {
                var livePos = [(oLat + dLat) / 2 + 0.04, (oLng + dLng) / 2 - 0.02];
                var lIcon = L.divIcon({ className: '', html: '<div class="rf-pin-live">&#10148;</div>', iconSize: [28, 28], iconAnchor: [14, 14] });
                L.marker(livePos, { icon: lIcon }).addTo(overlayGroup);
              }
            };
          </script>
        </body>
        </html>
        """.trimIndent()
    }

    var webViewRef by remember { mutableStateOf<WebView?>(null) }
    var pageLoaded by remember { mutableStateOf(false) }

    fun pushStateToJs(wv: WebView?) {
        if (wv == null || !pageLoaded) return
        val js = "window.updateRideFlowMap($originLat, $originLng, $destLat, $destLng, $showPickupHalo, $showRouteLine, $showCarPins, $showLiveNavMarker, $pricesJson, $selectedCarIndex);"
        wv.evaluateJavascript(js, null)
    }

    LaunchedEffect(pageLoaded, originLat, originLng, destLat, destLng, showPickupHalo, showRouteLine, showCarPins, showLiveNavMarker, pricesJson, selectedCarIndex) {
        pushStateToJs(webViewRef)
    }

    Box(modifier = modifier.fillMaxSize()) {
        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { ctx ->
                WebView(ctx).apply {
                    settings.javaScriptEnabled = true
                    settings.domStorageEnabled = true
                    settings.useWideViewPort = true
                    settings.loadWithOverviewMode = true
                    webChromeClient = WebChromeClient()
                    addJavascriptInterface(
                        object {
                            @JavascriptInterface
                            fun onMapTap(lat: Double, lng: Double) {
                                post { latestOnMapTap?.invoke(lat, lng) }
                            }

                            @JavascriptInterface
                            fun onCarPinClick(index: Int) {
                                post { latestOnCarPinClick(index) }
                            }
                        },
                        "RideFlowBridge"
                    )
                    webViewClient = object : WebViewClient() {
                        override fun onPageFinished(view: WebView?, url: String?) {
                            pageLoaded = true
                            pushStateToJs(view)
                        }
                    }
                    loadDataWithBaseURL("https://rideflow.app/", mapHtml, "text/html", "UTF-8", null)
                    webViewRef = this
                }
            }
        )

        // Floating quick-select price pills overlay on Map-Based Search (Screen 20)
        if (showCarPins) {
            Row(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .statusBarsPadding()
                    .padding(top = 84.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                carPrices.take(3).forEachIndexed { idx, price ->
                    val isSelected = idx == selectedCarIndex
                    Surface(
                        onClick = { onCarPinClick(idx) },
                        shape = RoundedCornerShape(50),
                        color = if (isSelected) RideFlowColors.RoyalBlue else Color.White,
                        shadowElevation = 4.dp
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(
                                Icons.Default.DirectionsCar,
                                contentDescription = null,
                                tint = if (isSelected) Color.White else RideFlowColors.DeepNavy,
                                modifier = Modifier.size(14.dp)
                            )
                            Spacer(Modifier.width(4.dp))
                            Text(
                                text = price,
                                style = MaterialTheme.typography.labelMedium,
                                fontWeight = FontWeight.Bold,
                                color = if (isSelected) Color.White else RideFlowColors.DeepNavy
                            )
                        }
                    }
                }
            }
        }
    }
}

/**
 * Smooth blue area + line chart matching Atlas Screen 36 (Driver Dashboard Earnings).
 */
@Composable
fun EarningsAreaChart(
    points: List<DailyEarningPoint>,
    modifier: Modifier = Modifier
) {
    if (points.isEmpty()) return
    val maxVal = (points.maxOfOrNull { it.amount } ?: 100.0).coerceAtLeast(1.0)

    Column(modifier = modifier.fillMaxWidth()) {
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(120.dp)
        ) {
            val w = size.width
            val h = size.height
            val stepX = w / (points.size - 1).coerceAtLeast(1)

            // Subtle horizontal grid lines
            for (g in 0..2) {
                val gy = h * (g / 2f)
                drawLine(
                    color = RideFlowColors.Border,
                    start = Offset(0f, gy),
                    end = Offset(w, gy),
                    strokeWidth = 1.5f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 8f))
                )
            }

            val coords = points.mapIndexed { idx, pt ->
                val x = idx * stepX
                val y = h - ((pt.amount / maxVal).toFloat() * (h * 0.85f)) - (h * 0.08f)
                Offset(x, y)
            }

            val linePath = Path().apply {
                moveTo(coords.first().x, coords.first().y)
                for (i in 1 until coords.size) {
                    val prev = coords[i - 1]
                    val curr = coords[i]
                    val midX = (prev.x + curr.x) / 2f
                    cubicTo(midX, prev.y, midX, curr.y, curr.x, curr.y)
                }
            }

            val fillPath = Path().apply {
                addPath(linePath)
                lineTo(coords.last().x, h)
                lineTo(coords.first().x, h)
                close()
            }

            drawPath(
                path = fillPath,
                brush = Brush.verticalGradient(
                    listOf(RideFlowColors.RoyalBlue.copy(alpha = 0.25f), Color.Transparent)
                )
            )
            drawPath(
                path = linePath,
                color = RideFlowColors.RoyalBlue,
                style = Stroke(width = 5f, cap = StrokeCap.Round, join = StrokeJoin.Round)
            )
            coords.forEach { pt ->
                drawCircle(Color.White, radius = 6f, center = pt)
                drawCircle(RideFlowColors.RoyalBlue, radius = 4f, center = pt)
            }
        }
        Spacer(Modifier.height(6.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            points.forEach { pt ->
                Text(pt.label, style = MaterialTheme.typography.labelSmall, color = RideFlowColors.TextMuted)
            }
        }
    }
}
