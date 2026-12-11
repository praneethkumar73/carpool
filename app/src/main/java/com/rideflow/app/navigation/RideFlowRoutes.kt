package com.rideflow.app.navigation

/**
 * Canonical route registry mapping all 64 screens of the RideFlow UI/UX Design Atlas.
 */
object RideFlowRoutes {
    // 01–10: Auth & Verification
    const val SPLASH = "splash"                              // 01
    const val ONBOARDING = "onboarding"                      // 02, 03, 04 (3-page pager)
    const val LOGIN = "login"                                // 05
    const val REGISTER = "register"                          // 06
    const val FORGOT_PASSWORD = "forgot_password"            // 07
    const val OTP_VERIFICATION = "otp_verification"          // 08
    const val ID_VERIFICATION = "id_verification"            // 09
    const val PHONE_EMAIL_VERIFICATION = "phone_email_ver"   // 10

    // 11–24: Passenger Search & Ride Details
    const val PASSENGER_HOME = "passenger_home"              // 11
    const val SEARCH_LOCATIONS = "search_locations"          // 12
    const val PICKUP_SELECTION = "pickup_selection"          // 13
    const val DESTINATION_SELECTION = "destination_selection"// 14
    const val DATE_TIME_SELECTION = "date_time_selection"    // 15
    const val PASSENGER_COUNT = "passenger_count"            // 16
    const val SEARCH_RESULTS = "search_results"              // 17
    const val SEARCH_FILTERS = "search_filters"              // 18
    const val SORT_OPTIONS = "sort_options"                  // 19
    const val MAP_BASED_SEARCH = "map_based_search"          // 20
    const val RIDE_DETAILS = "ride_details/{rideId}"         // 21
    const val DRIVER_PUBLIC_PROFILE = "driver_profile/{rideId}" // 22
    const val VEHICLE_DETAILS = "vehicle_details/{rideId}"   // 23
    const val SEAT_SELECTION = "seat_selection/{rideId}"     // 24

    // 25–35: Booking & Payments
    const val BOOKING_REQUEST = "booking_request/{rideId}/{seats}" // 25
    const val BOOKING_PENDING = "booking_pending"            // 26
    const val BOOKING_CONFIRMED = "booking_confirmed"        // 27
    const val PAYMENT_METHOD = "payment_method"              // 28
    const val PAYMENT_CHECKOUT = "payment_checkout"          // 29
    const val PAYMENT_PROCESSING = "payment_processing"      // 30
    const val PAYMENT_SUCCESS = "payment_success"            // 31
    const val PAYMENT_FAILURE = "payment_failure"            // 32
    const val TRANSACTION_HISTORY = "transaction_history"    // 33
    const val REFUND_DETAILS = "refund_details/{txnId}"      // 34
    const val BOOKING_CANCELLATION = "booking_cancellation"  // 35

    // 36–49: Driver Dashboard & Ride Management
    const val DRIVER_DASHBOARD = "driver_dashboard"          // 36
    const val PUBLISH_STEP_1 = "publish_step_1"              // 37
    const val PUBLISH_STEP_2 = "publish_step_2"              // 38
    const val PUBLISH_STEP_3 = "publish_step_3"              // 39
    const val PUBLISH_STEP_4 = "publish_step_4"              // 40
    const val PUBLISH_STEP_5 = "publish_step_5"              // 41
    const val RIDE_PREVIEW = "ride_preview"                  // 42
    const val RIDE_PUBLISHED_SUCCESS = "ride_published_ok"   // 43
    const val BOOKING_REQUESTS_MGMT = "booking_requests_mgmt"// 44
    const val PASSENGER_LIST = "passenger_list"              // 45
    const val EDIT_RIDE_DETAILS = "edit_ride/{rideId}"       // 46
    const val CANCEL_RIDE_FORM = "cancel_ride/{rideId}"      // 47
    const val ACTIVE_TRIP_MAP = "active_trip/{rideId}"       // 48
    const val TRIP_COMPLETED = "trip_completed"              // 49

    // 50–53: Communication
    const val CHAT_LIST = "chat_list"                        // 50
    const val CHAT_CONVERSATION = "chat_conv/{threadId}"     // 51
    const val NOTIFICATIONS = "notifications"                // 52
    const val RIDE_ALERTS = "ride_alerts"                    // 53

    // 54–64: Profile, Safety, Reviews & Settings
    const val USER_PROFILE = "user_profile"                  // 54
    const val EDIT_PROFILE = "edit_profile"                  // 55
    const val VERIFICATION_CENTRE = "verification_centre"    // 56
    const val VEHICLE_MANAGEMENT = "vehicle_management"      // 57
    const val RATINGS_REVIEWS = "ratings_reviews"            // 58
    const val WRITE_REVIEW = "write_review"                  // 59
    const val SAFETY_CENTRE = "safety_centre"                // 60
    const val EMERGENCY_ASSISTANCE = "emergency_assistance"  // 61
    const val REPORT_USER_RIDE = "report_user_ride"          // 62
    const val HELP_CENTRE = "help_centre"                    // 63
    const val SETTINGS = "settings"                          // 64

    fun rideDetails(rideId: String) = "ride_details/$rideId"
    fun driverProfile(rideId: String) = "driver_profile/$rideId"
    fun vehicleDetails(rideId: String) = "vehicle_details/$rideId"
    fun seatSelection(rideId: String) = "seat_selection/$rideId"
    fun bookingRequest(rideId: String, seats: List<String>) = "booking_request/$rideId/${seats.joinToString(",")}"
    fun refundDetails(txnId: String) = "refund_details/$txnId"
    fun editRide(rideId: String) = "edit_ride/$rideId"
    fun cancelRide(rideId: String) = "cancel_ride/$rideId"
    fun activeTrip(rideId: String) = "active_trip/$rideId"
    fun chatConversation(threadId: String) = "chat_conv/$threadId"
}
