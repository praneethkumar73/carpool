package com.rideflow.core.data.remote.maps

import com.rideflow.core.data.BuildConfig
import com.rideflow.core.domain.service.DirectionsResult
import com.rideflow.core.domain.service.LocationPlacesService
import com.rideflow.core.model.LocationPoint
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import javax.inject.Inject
import javax.inject.Singleton
import kotlin.math.*

@Singleton
class GoogleLocationPlacesService @Inject constructor() : LocationPlacesService {

    private val apiKey: String get() = BuildConfig.MAPS_API_KEY

    private val curatedPlaces = listOf(
        LocationPoint("Bandra Kurla Complex", "BKC Main Rd, Bandra East, Mumbai, MH", "Mumbai", 19.0653, 72.8687),
        LocationPoint("Lonavala Expressway Exit", "Mumbai–Pune Expy, Lonavala, MH", "Lonavala", 18.7557, 73.4091),
        LocationPoint("Shivajinagar Hub", "JM Road, Shivajinagar, Pune, MH", "Pune", 18.5308, 73.8475),
        LocationPoint("Silk Board Junction", "Outer Ring Rd, Bengaluru, KA", "Bengaluru", 12.9177, 77.6238),
        LocationPoint("Mysuru Palace Gate", "Sayyaji Rao Rd, Mysuru, KA", "Mysuru", 12.3052, 76.6552),
        LocationPoint("Connaught Place", "Inner Circle, New Delhi, DL", "New Delhi", 28.6315, 77.2167),
        LocationPoint("Jaipur Sindhi Camp", "Station Rd, Jaipur, RJ", "Jaipur", 26.9221, 75.7995),
        LocationPoint("Gachibowli Circle", "HITEC City Rd, Hyderabad, TS", "Hyderabad", 17.4401, 78.3489),
        LocationPoint("Benz Circle", "MG Road, Vijayawada, AP", "Vijayawada", 16.4997, 80.6561),
        LocationPoint("Koyambedu Terminal", "100 Feet Rd, Chennai, TN", "Chennai", 13.0694, 80.1948)
    )

    override suspend fun searchPlaces(query: String): List<LocationPoint> {
        if (query.isBlank()) return curatedPlaces
        if (apiKey.isNotBlank()) {
            val googleResults = fetchGooglePlacesTextSearch(query)
            if (googleResults.isNotEmpty()) return googleResults
        }
        val nominatimResults = fetchNominatimSearch(query)
        if (nominatimResults.isNotEmpty()) return nominatimResults

        return curatedPlaces.filter {
            it.name.contains(query, ignoreCase = true) ||
                it.city.contains(query, ignoreCase = true) ||
                it.address.contains(query, ignoreCase = true)
        }.ifEmpty {
            listOf(
                LocationPoint(
                    name = query.trim(),
                    address = "${query.trim()}, India",
                    city = query.trim(),
                    latitude = 19.0760,
                    longitude = 72.8777
                )
            )
        }
    }

    override suspend fun reverseGeocode(latitude: Double, longitude: Double): LocationPoint {
        if (apiKey.isNotBlank()) {
            fetchGoogleReverseGeocode(latitude, longitude)?.let { return it }
        }
        fetchNominatimReverseGeocode(latitude, longitude)?.let { return it }

        return curatedPlaces.minByOrNull { point ->
            hypot(point.latitude - latitude, point.longitude - longitude)
        }?.copy(latitude = latitude, longitude = longitude)
            ?: LocationPoint(
                name = "Pinned Location",
                address = String.format("%.4f, %.4f", latitude, longitude),
                city = "Selected Area",
                latitude = latitude,
                longitude = longitude
            )
    }

    override suspend fun getDirections(origin: LocationPoint, destination: LocationPoint): DirectionsResult {
        if (apiKey.isNotBlank()) {
            fetchGoogleDirections(origin, destination)?.let { return it }
        }
        val distanceKm = haversineKm(origin.latitude, origin.longitude, destination.latitude, destination.longitude)
            .roundToInt().coerceAtLeast(18)
        val hours = distanceKm / 65
        val minutes = ((distanceKm % 65) * 60) / 65
        val durationText = if (hours > 0) "${hours}h ${minutes}m" else "${minutes.coerceAtLeast(20)}m"
        val midLat = (origin.latitude + destination.latitude) / 2.0 + 0.06
        val midLng = (origin.longitude + destination.longitude) / 2.0 - 0.04
        return DirectionsResult(
            distanceKm = distanceKm,
            durationText = durationText,
            polylinePoints = listOf(
                origin.latitude to origin.longitude,
                midLat to midLng,
                destination.latitude to destination.longitude
            )
        )
    }

    override fun getRecentLocations(): List<LocationPoint> = curatedPlaces.take(6)

    private suspend fun fetchGooglePlacesTextSearch(query: String): List<LocationPoint> = withContext(Dispatchers.IO) {
        runCatching {
            val encoded = URLEncoder.encode(query, "UTF-8")
            val endpoint = "https://maps.googleapis.com/maps/api/place/textsearch/json?query=$encoded&key=$apiKey"
            val json = httpGet(endpoint) ?: return@withContext emptyList()
            val root = JSONObject(json)
            if (root.optString("status") != "OK") return@withContext emptyList()
            val results = root.optJSONArray("results") ?: return@withContext emptyList()
            val out = mutableListOf<LocationPoint>()
            for (i in 0 until min(results.length(), 8)) {
                val item = results.getJSONObject(i)
                val loc = item.getJSONObject("geometry").getJSONObject("location")
                val name = item.optString("name", query)
                val formatted = item.optString("formatted_address", name)
                val city = formatted.split(",").getOrNull(1)?.trim() ?: name
                out.add(LocationPoint(name, formatted, city, loc.getDouble("lat"), loc.getDouble("lng")))
            }
            out
        }.getOrDefault(emptyList())
    }

    private suspend fun fetchNominatimSearch(query: String): List<LocationPoint> = withContext(Dispatchers.IO) {
        runCatching {
            val encoded = URLEncoder.encode(query, "UTF-8")
            val endpoint = "https://nominatim.openstreetmap.org/search?q=$encoded&format=json&limit=6&addressdetails=1"
            val json = httpGet(endpoint) ?: return@withContext emptyList()
            val arr = JSONArray(json)
            val out = mutableListOf<LocationPoint>()
            for (i in 0 until arr.length()) {
                val item = arr.getJSONObject(i)
                val display = item.optString("display_name", query)
                val parts = display.split(",").map { it.trim() }
                val addr = item.optJSONObject("address")
                val city = addr?.optString("city")?.takeIf { it.isNotBlank() }
                    ?: addr?.optString("town")?.takeIf { it.isNotBlank() }
                    ?: addr?.optString("state_district")?.takeIf { it.isNotBlank() }
                    ?: parts.firstOrNull() ?: query
                out.add(
                    LocationPoint(
                        name = parts.firstOrNull() ?: query,
                        address = display,
                        city = city,
                        latitude = item.getString("lat").toDouble(),
                        longitude = item.getString("lon").toDouble()
                    )
                )
            }
            out
        }.getOrDefault(emptyList())
    }

    private suspend fun fetchGoogleReverseGeocode(lat: Double, lng: Double): LocationPoint? = withContext(Dispatchers.IO) {
        runCatching {
            val endpoint = "https://maps.googleapis.com/maps/api/geocode/json?latlng=$lat,$lng&key=$apiKey"
            val json = httpGet(endpoint) ?: return@withContext null
            val root = JSONObject(json)
            if (root.optString("status") != "OK") return@withContext null
            val results = root.optJSONArray("results") ?: return@withContext null
            if (results.length() == 0) return@withContext null
            val formatted = results.getJSONObject(0).optString("formatted_address", "Pinned Location")
            val parts = formatted.split(",").map { it.trim() }
            LocationPoint(parts.firstOrNull() ?: "Pinned Location", formatted, parts.getOrNull(1) ?: "City", lat, lng)
        }.getOrNull()
    }

    private suspend fun fetchNominatimReverseGeocode(lat: Double, lng: Double): LocationPoint? = withContext(Dispatchers.IO) {
        runCatching {
            val endpoint = "https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json&addressdetails=1"
            val json = httpGet(endpoint) ?: return@withContext null
            val root = JSONObject(json)
            val display = root.optString("display_name", "").takeIf { it.isNotBlank() } ?: return@withContext null
            val parts = display.split(",").map { it.trim() }
            val addr = root.optJSONObject("address")
            val city = addr?.optString("city")?.takeIf { it.isNotBlank() }
                ?: addr?.optString("town")?.takeIf { it.isNotBlank() }
                ?: addr?.optString("county")?.takeIf { it.isNotBlank() }
                ?: parts.getOrNull(1) ?: "City"
            LocationPoint(parts.firstOrNull() ?: "Pinned Location", display, city, lat, lng)
        }.getOrNull()
    }

    private suspend fun fetchGoogleDirections(origin: LocationPoint, destination: LocationPoint): DirectionsResult? =
        withContext(Dispatchers.IO) {
            runCatching {
                val endpoint = "https://maps.googleapis.com/maps/api/directions/json?" +
                    "origin=${origin.latitude},${origin.longitude}" +
                    "&destination=${destination.latitude},${destination.longitude}&key=$apiKey"
                val json = httpGet(endpoint) ?: return@withContext null
                val root = JSONObject(json)
                if (root.optString("status") != "OK") return@withContext null
                val routes = root.optJSONArray("routes") ?: return@withContext null
                if (routes.length() == 0) return@withContext null
                val route = routes.getJSONObject(0)
                val leg = route.getJSONArray("legs").getJSONObject(0)
                val distMeters = leg.getJSONObject("distance").getInt("value")
                val durText = leg.getJSONObject("duration").getString("text")
                DirectionsResult(
                    distanceKm = (distMeters / 1000.0).roundToInt().coerceAtLeast(1),
                    durationText = durText,
                    polylinePoints = listOf(origin.latitude to origin.longitude, destination.latitude to destination.longitude)
                )
            }.getOrNull()
        }

    private fun httpGet(urlString: String): String? {
        val conn = (URL(urlString).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            setRequestProperty("User-Agent", "RideFlowAndroid/1.0")
            connectTimeout = 5000
            readTimeout = 5000
        }
        return try {
            if (conn.responseCode == HttpURLConnection.HTTP_OK) {
                conn.inputStream.bufferedReader().use { it.readText() }
            } else null
        } finally {
            conn.disconnect()
        }
    }

    private fun haversineKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val r = 6371.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2).pow(2) + cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) * sin(dLon / 2).pow(2)
        return r * 2 * atan2(sqrt(a), sqrt(1 - a))
    }
}
