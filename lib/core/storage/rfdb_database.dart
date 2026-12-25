import 'dart:convert';

/// Plaintext JSON schema stored inside the encrypted `rideflow.rfdb` database file.
///
/// Top-level JSON structure:
/// ```json
/// {
///   "version": 1,
///   "updatedAt": "<ISO-8601>",
///   "users": [],
///   "drivers": [],
///   "vehicles": [],
///   "rides": [],
///   "bookings": [],
///   "payments": [],
///   "safety_reports": [],
///   "admin_audit_logs": []
/// }
/// ```
class RfdbDatabase {
  final int version;
  final String updatedAt;
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> rides;
  final List<Map<String, dynamic>> bookings;
  final List<Map<String, dynamic>> payments;
  final List<Map<String, dynamic>> safetyReports;
  final List<Map<String, dynamic>> adminAuditLogs;
  final List<Map<String, dynamic>> publishers;

  const RfdbDatabase({
    this.version = 1,
    required this.updatedAt,
    this.users = const [],
    this.drivers = const [],
    this.vehicles = const [],
    this.rides = const [],
    this.bookings = const [],
    this.payments = const [],
    this.safetyReports = const [],
    this.adminAuditLogs = const [],
    this.publishers = const [],
  });

  factory RfdbDatabase.empty() => RfdbDatabase(
        version: 1,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'updatedAt': updatedAt,
        'users': users,
        'drivers': drivers,
        'vehicles': vehicles,
        'rides': rides,
        'bookings': bookings,
        'payments': payments,
        'safety_reports': safetyReports,
        'admin_audit_logs': adminAuditLogs,
        if (publishers.isNotEmpty) 'publishers': publishers,
      };

  String toJsonString() => jsonEncode(toJson());

  factory RfdbDatabase.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> parseList(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    return RfdbDatabase(
      version: (json['version'] as num?)?.toInt() ?? 1,
      updatedAt: (json['updatedAt'] as String?) ?? DateTime.now().toUtc().toIso8601String(),
      users: parseList('users'),
      drivers: parseList('drivers'),
      vehicles: parseList('vehicles'),
      rides: parseList('rides'),
      bookings: parseList('bookings'),
      payments: parseList('payments'),
      safetyReports: parseList('safety_reports'),
      adminAuditLogs: parseList('admin_audit_logs'),
      publishers: parseList('publishers'),
    );
  }

  factory RfdbDatabase.fromJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('rideflow.rfdb JSON root must be an object.');
    }
    return RfdbDatabase.fromJson(decoded);
  }

  RfdbDatabase copyWith({
    int? version,
    String? updatedAt,
    List<Map<String, dynamic>>? users,
    List<Map<String, dynamic>>? drivers,
    List<Map<String, dynamic>>? vehicles,
    List<Map<String, dynamic>>? rides,
    List<Map<String, dynamic>>? bookings,
    List<Map<String, dynamic>>? payments,
    List<Map<String, dynamic>>? safetyReports,
    List<Map<String, dynamic>>? adminAuditLogs,
    List<Map<String, dynamic>>? publishers,
  }) {
    return RfdbDatabase(
      version: version ?? this.version,
      updatedAt: updatedAt ?? DateTime.now().toUtc().toIso8601String(),
      users: users ?? this.users,
      drivers: drivers ?? this.drivers,
      vehicles: vehicles ?? this.vehicles,
      rides: rides ?? this.rides,
      bookings: bookings ?? this.bookings,
      payments: payments ?? this.payments,
      safetyReports: safetyReports ?? this.safetyReports,
      adminAuditLogs: adminAuditLogs ?? this.adminAuditLogs,
      publishers: publishers ?? this.publishers,
    );
  }

  /// Immutably inserts or replaces an item in a table by its [idKey],
  /// collapsing any pre-existing duplicate rows with the same [idKey] into a single row (SRC-022).
  static List<Map<String, dynamic>> upsertById(
    List<Map<String, dynamic>> list,
    String idKey,
    Map<String, dynamic> record,
  ) {
    final targetId = record[idKey];
    final next = <Map<String, dynamic>>[];
    var replaced = false;
    for (final item in list) {
      if (targetId != null && item[idKey] == targetId) {
        if (!replaced) {
          next.add(Map<String, dynamic>.from(record));
          replaced = true;
        }
        // Drop any additional duplicate rows sharing the same ID
      } else {
        next.add(Map<String, dynamic>.from(item));
      }
    }
    if (!replaced) {
      next.insert(0, Map<String, dynamic>.from(record));
    }
    return next;
  }
}
