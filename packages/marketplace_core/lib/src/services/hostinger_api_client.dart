import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_domain.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user_profile.dart';

/// Live Road Route Result from OSRM / Routing Engine
class LiveRoadRouteResult {
  final List<LocationCoordinates> polyline;
  final double distanceKm;
  final int durationMinutes;

  const LiveRoadRouteResult({
    required this.polyline,
    required this.distanceKm,
    required this.durationMinutes,
  });
}

/// Location Search Result from OpenStreetMap Nominatim
class LocationSearchResult {
  final String displayName;
  final String shortName;
  final double lat;
  final double lng;

  const LocationSearchResult({
    required this.displayName,
    required this.shortName,
    required this.lat,
    required this.lng,
  });
}

/// Live Hostinger MySQL + PHP REST API Client & Real-Time Geo Engine for Parsalpanda
class HostingerApiClient {
  static final HostingerApiClient instance = HostingerApiClient._();
  HostingerApiClient._();

  static const String apiUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://batkhela.zeelman.online/api/index.php',
  );
  static const MethodChannel _locationChannel = MethodChannel('batkhela/location');
  static const String _prefTokenKey = 'btk_auth_jwt_token';
  static const String _prefProfileKey = 'btk_auth_user_profile';
  static const String _prefCustLatKey = 'btk_customer_lat';
  static const String _prefCustLngKey = 'btk_customer_lng';
  static const String _prefCustAddrKey = 'btk_customer_address';

  String? _authToken;
  String? _adminToken;
  String? _lastError;
  MarketplaceOrder? _lastPlacedServerOrder;

  /// Active unified JWT session token (Customer, Vendor, Rider, or Admin)
  String? get authToken => _authToken ?? _adminToken;

  /// Active administrator session token (alias for backward compatibility)
  String? get adminToken => _adminToken ?? _authToken;

  String? get lastError => _lastError;
  MarketplaceOrder? get lastPlacedServerOrder => _lastPlacedServerOrder;

  /// Sets or clears unified JWT session token
  void setAuthToken(String? token) {
    final clean = (token != null && token.trim().isNotEmpty) ? token.trim() : null;
    _authToken = clean;
    if (clean == null) {
      _adminToken = null;
    }
  }

  /// Sets or clears administrator session token
  void setAdminToken(String? token) {
    final clean = (token != null && token.trim().isNotEmpty) ? token.trim() : null;
    _adminToken = clean;
    _authToken = clean;
  }

  /// Persists JWT token and user profile to device storage / browser localStorage
  Future<void> persistSession({
    String? token,
    UserProfile? profile,
  }) async {
    if (isTestEnvironment && !allowPersistenceInTests) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final effectiveToken = token ?? authToken;
      if (effectiveToken != null && effectiveToken.isNotEmpty) {
        await prefs.setString(_prefTokenKey, effectiveToken);
      } else {
        await prefs.remove(_prefTokenKey);
      }
      if (profile != null) {
        await prefs.setString(_prefProfileKey, jsonEncode(profile.toJson()));
      } else {
        await prefs.remove(_prefProfileKey);
      }
    } catch (e) {
      debugPrint('HostingerApiClient.persistSession skipped: $e');
    }
  }

  /// Restores persisted JWT token and profile from device storage / browser localStorage
  Future<({String? token, UserProfile? profile})> restorePersistedSession() async {
    if (isTestEnvironment && !allowPersistenceInTests) {
      return (token: _authToken ?? _adminToken, profile: null);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      try {
        await prefs.reload();
      } catch (_) {}
      final token = prefs.getString(_prefTokenKey)?.trim();
      final profileJson = prefs.getString(_prefProfileKey);

      UserProfile? profile;
      if (profileJson != null && profileJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(profileJson);
          if (decoded is Map<String, dynamic>) {
            profile = UserProfile.fromJson(decoded);
          } else if (decoded is Map) {
            profile = UserProfile.fromJson(Map<String, dynamic>.from(decoded));
          }
        } catch (e) {
          debugPrint('HostingerApiClient.restorePersistedSession profile parse error: $e');
        }
      }

      if (token != null && token.isNotEmpty) {
        setAuthToken(token);
        if (profile != null &&
            (profile.role == UserRole.admin || profile.role == UserRole.superAdmin)) {
          _adminToken = token;
        }
      }
      return (token: (token != null && token.isNotEmpty) ? token : null, profile: profile);
    } catch (e) {
      debugPrint('HostingerApiClient.restorePersistedSession skipped: $e');
      return (token: null, profile: null);
    }
  }

  /// Clears persisted JWT token and profile from local storage
  Future<void> clearPersistedSession() async {
    _authToken = null;
    _adminToken = null;
    _lastError = null;
    _lastPlacedServerOrder = null;
    if (isTestEnvironment && !allowPersistenceInTests) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefTokenKey);
      await prefs.remove(_prefProfileKey);
    } catch (e) {
      debugPrint('HostingerApiClient.clearPersistedSession skipped: $e');
    }
  }

  /// Builds authorization headers for authenticated marketplace & admin API calls
  Map<String, String> _buildAuthHeaders({bool json = true}) {
    final headers = <String, String>{};
    if (json) {
      headers['Content-Type'] = 'application/json';
    }
    final activeToken = authToken;
    if (activeToken != null && activeToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $activeToken';
    }
    return headers;
  }

  Map<String, String> _buildAdminHeaders({bool json = true}) => _buildAuthHeaders(json: json);

  bool? _overrideIsTestEnvironment;
  set overrideIsTestEnvironment(bool? val) => _overrideIsTestEnvironment = val;
  bool allowPersistenceInTests = false;

  /// Returns true ONLY when running inside `flutter test` (never for normal debug builds)
  bool get isTestEnvironment {
    if (_overrideIsTestEnvironment != null) return _overrideIsTestEnvironment!;
    final bindingType = BindingBase.debugBindingType();
    if (bindingType != null && bindingType.toString().contains('Test')) {
      return true;
    }
    if (!kIsWeb) {
      try {
        if (Platform.environment['FLUTTER_TEST'] == 'true') return true;
      } catch (_) {}
    }
    return false;
  }

  Uri _buildUri(String action) => Uri.parse('$apiUrl?action=$action&_t=${DateTime.now().millisecondsSinceEpoch}');

  /// Fetch role-filtered marketplace state from Hostinger MySQL (with optional Haversine nearby filtering)
  Future<Map<String, dynamic>?> fetchState({
    double? customerLat,
    double? customerLng,
  }) async {
    if (isTestEnvironment) return null;
    try {
      var url = '$apiUrl?action=state&_t=${DateTime.now().millisecondsSinceEpoch}';
      if (customerLat != null && customerLng != null) {
        url += '&customer_lat=${customerLat.toStringAsFixed(6)}&customer_lng=${customerLng.toStringAsFixed(6)}';
      }
      final response = await http
          .get(Uri.parse(url), headers: _buildAuthHeaders(json: false))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.fetchState error: $e');
    }
    return null;
  }

  /// Persist customer's resolved GPS or searched delivery location locally
  Future<void> saveCustomerLocation({
    required double lat,
    required double lng,
    required String address,
  }) async {
    if (isTestEnvironment && !allowPersistenceInTests) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefCustLatKey, lat);
      await prefs.setDouble(_prefCustLngKey, lng);
      await prefs.setString(_prefCustAddrKey, address);
    } catch (e) {
      debugPrint('HostingerApiClient.saveCustomerLocation skipped: $e');
    }
  }

  /// Load customer's previously saved GPS/selected delivery location
  Future<({double lat, double lng, String address})?> loadSavedCustomerLocation() async {
    if (isTestEnvironment && !allowPersistenceInTests) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble(_prefCustLatKey);
      final lng = prefs.getDouble(_prefCustLngKey);
      final addr = prefs.getString(_prefCustAddrKey);
      if (lat != null && lng != null && addr != null && addr.trim().isNotEmpty) {
        return (lat: lat, lng: lng, address: addr.trim());
      }
    } catch (e) {
      debugPrint('HostingerApiClient.loadSavedCustomerLocation skipped: $e');
    }
    return null;
  }

  /// Fetch authenticated user's live profile, role, store_id, and refreshed JWT
  Future<Map<String, dynamic>?> fetchMyProfile() async {
    if (isTestEnvironment) return null;
    final token = authToken;
    if (token == null || token.isEmpty) return null;
    try {
      final response = await http
          .get(_buildUri('me'), headers: _buildAuthHeaders(json: false))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) {
        return {'ok': false, 'unauthorized': true, 'status_code': response.statusCode};
      }
      if (response.statusCode == 403) {
        try {
          final decodedErr = jsonDecode(response.body);
          final code = decodedErr is Map ? decodedErr['code']?.toString() : null;
          if (code == 'FORBIDDEN' || code == 'ACCOUNT_DISABLED') {
            return {'ok': false, 'unauthorized': true, 'status_code': response.statusCode, 'code': code};
          }
        } catch (_) {}
        return null;
      }
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
          final refreshedToken = decoded['token']?.toString();
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            setAuthToken(refreshedToken);
            if (_adminToken != null) {
              _adminToken = refreshedToken;
            }
          }
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.fetchMyProfile error: $e');
    }
    return null;
  }

  /// Seed initial Batkhela stores, products, orders, categories, and promotions into MySQL (Admin Only)
  Future<bool> seedInitialData({
    required List<Map<String, dynamic>> stores,
    required List<Map<String, dynamic>> products,
    required List<Map<String, dynamic>> orders,
    List<Map<String, dynamic>>? categories,
    List<Map<String, dynamic>>? promotions,
  }) async {
    if (isTestEnvironment) return false;
    try {
      final response = await http
          .post(
            _buildUri('seed'),
            headers: _buildAdminHeaders(json: true),
            body: jsonEncode({
              'stores': stores,
              'products': products,
              'orders': orders,
              'categories': ?categories,
              'promotions': ?promotions,
            }),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.seedInitialData error: $e');
      return false;
    }
  }

  /// Save or update a store in MySQL (Authenticated Vendor Owner or Admin)
  Future<bool> saveStore(Map<String, dynamic> storeJson) async {
    if (isTestEnvironment) return false;
    try {
      final response = await http
          .post(
            _buildUri('save_store'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({'store': storeJson}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.saveStore error: $e');
      return false;
    }
  }

  /// Save or update a product in MySQL and return full server response (Authenticated Vendor Owner or Admin)
  Future<Map<String, dynamic>?> saveProductWithResult(Product product) async {
    _lastError = null;
    if (isTestEnvironment) {
      return {'ok': true, 'id': product.id};
    }
    try {
      final prodJson = product.toJson();
      prodJson['store_id'] = product.vendorId;
      final response = await http
          .post(
            _buildUri('save_product'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({'product': prodJson}),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['ok'] == true) {
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString() ?? 'Failed to save product (${response.statusCode})';
        return decoded;
      }
      _lastError = 'Failed to save product (${response.statusCode})';
    } catch (e) {
      _lastError = 'Network error while saving product: $e';
      debugPrint('HostingerApiClient.saveProduct error: $e');
    }
    return null;
  }

  /// Save or update a product in MySQL (Authenticated Vendor Owner or Admin)
  Future<bool> saveProduct(Product product) async {
    if (isTestEnvironment) return true;
    final res = await saveProductWithResult(product);
    return res != null && res['ok'] == true;
  }

  /// Delete a product from MySQL (Authenticated Vendor Owner or Admin)
  Future<bool> deleteProduct(String productId, {String? vendorId}) async {
    _lastError = null;
    if (isTestEnvironment) return true;
    try {
      final response = await http
          .post(
            _buildUri('delete_product'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({
              'id': productId,
              if (vendorId != null && vendorId.isNotEmpty) 'vendor_id': vendorId,
            }),
          )
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['ok'] == true) {
        return true;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString() ?? 'Failed to delete product (${response.statusCode})';
      }
      return false;
    } catch (e) {
      _lastError = 'Network error while deleting product: $e';
      debugPrint('HostingerApiClient.deleteProduct error: $e');
      return false;
    }
  }

  /// Place a customer order in MySQL (returns server-recalculated order JSON on success)
  Future<Map<String, dynamic>?> placeOrderWithResult(MarketplaceOrder order) async {
    _lastError = null;
    _lastPlacedServerOrder = null;
    if (isTestEnvironment) {
      return {'ok': true, 'id': order.id, 'order': order.toJson()};
    }
    try {
      final response = await http
          .post(
            _buildUri('place_order'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({'order': order.toJson()}),
          )
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map<String, dynamic> && decoded['ok'] == true) {
        if (decoded['order'] is Map) {
          _lastPlacedServerOrder = MarketplaceOrder.fromJson(
            Map<String, dynamic>.from(decoded['order'] as Map),
          );
        }
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString();
      }
      return null;
    } catch (e) {
      _lastError = e.toString();
      debugPrint('HostingerApiClient.placeOrder error: $e');
      return null;
    }
  }

  /// Place or save a customer order in MySQL
  Future<bool> placeOrder(MarketplaceOrder order) async {
    if (isTestEnvironment) return false;
    final res = await placeOrderWithResult(order);
    return res != null && res['ok'] == true;
  }

  /// Update order status / assign rider in MySQL and return full decoded response
  Future<Map<String, dynamic>?> updateOrderStatusWithResult(
    String orderId,
    OrderStatus status, {
    double? riderLat,
    double? riderLng,
    double? riderHeading,
    String? assignedRiderId,
    String? assignedRiderName,
    String? riderPhone,
    String? deliveryAssignmentType,
    String? proofType,
    String? proofPhotoUrl,
  }) async {
    _lastError = null;
    if (isTestEnvironment) {
      return {'ok': true, 'id': orderId, 'status': status.toDbString()};
    }
    try {
      final payload = <String, dynamic>{
        'id': orderId,
        'status': status.toDbString(),
      };
      if (riderLat != null) payload['rider_lat'] = riderLat;
      if (riderLng != null) payload['rider_lng'] = riderLng;
      if (riderHeading != null) payload['rider_heading'] = riderHeading;
      if (assignedRiderId != null && assignedRiderId.isNotEmpty) {
        payload['assigned_rider_id'] = assignedRiderId;
        payload['rider_id'] = assignedRiderId;
      }
      if (assignedRiderName != null && assignedRiderName.isNotEmpty) {
        payload['assigned_rider_name'] = assignedRiderName;
        payload['rider_name'] = assignedRiderName;
      }
      if (riderPhone != null && riderPhone.isNotEmpty) {
        payload['rider_phone'] = riderPhone;
      }
      if (deliveryAssignmentType != null && deliveryAssignmentType.isNotEmpty) {
        payload['delivery_assignment_type'] = deliveryAssignmentType;
      }
      if (proofType != null) payload['proof_type'] = proofType;
      if (proofPhotoUrl != null) payload['proof_photo_url'] = proofPhotoUrl;

      final response = await http
          .post(
            _buildUri('update_order_status'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['ok'] == true) {
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString() ?? 'Order update failed (${response.statusCode})';
        return decoded;
      }
      _lastError = 'Order update failed (${response.statusCode})';
      return null;
    } catch (e) {
      _lastError = 'Unable to connect to server. Please check your internet connection.';
      debugPrint('HostingerApiClient.updateOrderStatus error: $e');
      return null;
    }
  }

  /// Update order status in MySQL (Protected by RBAC & valid transitions)
  Future<bool> updateOrderStatus(
    String orderId,
    OrderStatus status, {
    double? riderLat,
    double? riderLng,
    double? riderHeading,
    String? assignedRiderId,
    String? assignedRiderName,
    String? riderPhone,
    String? deliveryAssignmentType,
    String? proofType,
    String? proofPhotoUrl,
  }) async {
    if (isTestEnvironment) return true;
    final res = await updateOrderStatusWithResult(
      orderId,
      status,
      riderLat: riderLat,
      riderLng: riderLng,
      riderHeading: riderHeading,
      assignedRiderId: assignedRiderId,
      assignedRiderName: assignedRiderName,
      riderPhone: riderPhone,
      deliveryAssignmentType: deliveryAssignmentType,
      proofType: proofType,
      proofPhotoUrl: proofPhotoUrl,
    );
    return res != null && res['ok'] == true;
  }

  /// Update Rider's real-time GPS location in MySQL (keyed per rider/order, Authenticated)
  Future<bool> updateRiderLocation({
    String? orderId,
    required double riderLat,
    required double riderLng,
    double riderHeading = 0.0,
    String? locationName,
  }) async {
    if (isTestEnvironment) return false;
    try {
      final response = await http
          .post(
            _buildUri('update_rider_location'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({
              'order_id': orderId ?? '',
              'rider_lat': riderLat,
              'rider_lng': riderLng,
              'rider_heading': riderHeading,
              if (locationName != null && locationName.trim().isNotEmpty)
                'location_name': locationName.trim(),
            }),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.updateRiderLocation error: $e');
      return false;
    }
  }

  /// Toggle authenticated Rider online/offline status in MySQL
  Future<bool> setRiderOnlineStatus(bool isOnline) async {
    if (isTestEnvironment) return true;
    try {
      final response = await http
          .post(
            _buildUri('rider_set_online_status'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({'is_online': isOnline}),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.setRiderOnlineStatus error: $e');
      return false;
    }
  }

  /// Fetch real hardware GPS coordinates from Android LocationManager (or Web/IP geolocation fallback)
  Future<LocationCoordinates?> getCurrentDeviceGps() async {
    if (isTestEnvironment) {
      return LocationCoordinates(
        latitude: 34.6186,
        longitude: 71.9723,
        timestamp: DateTime.now(),
      );
    }

    // 1. Try native Android hardware GPS channel first
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final result = await _locationChannel
            .invokeMapMethod<String, dynamic>('getCurrentLocation')
            .timeout(const Duration(seconds: 7));
        if (result != null && result['lat'] != null && result['lng'] != null) {
          final lat = (result['lat'] as num).toDouble();
          final lng = (result['lng'] as num).toDouble();
          final heading = (result['bearing'] as num?)?.toDouble() ?? 0.0;
          final accuracy = (result['accuracy'] as num?)?.toDouble() ?? 5.0;
          return LocationCoordinates(
            latitude: lat,
            longitude: lng,
            heading: heading,
            accuracy: accuracy,
            timestamp: DateTime.now(),
          );
        }
      } catch (e) {
        debugPrint('Android native GPS fallback: $e');
      }
    }

    // 2. Fallback to network geolocation so Web & desktop/emulators without GPS lock still get real coordinates
    try {
      final resp = await http
          .get(Uri.parse('https://get.geojs.io/v1/ip/geo.json'))
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        final lat = double.tryParse(data['latitude']?.toString() ?? '');
        final lng = double.tryParse(data['longitude']?.toString() ?? '');
        if (lat != null && lng != null) {
          return LocationCoordinates(
            latitude: lat,
            longitude: lng,
            accuracy: 15.0,
            timestamp: DateTime.now(),
          );
        }
      }
    } catch (_) {}

    // 3. Default Batkhela Central Bazaar coordinates if offline
    return LocationCoordinates(
      latitude: 34.6186,
      longitude: 71.9723,
      accuracy: 10.0,
      timestamp: DateTime.now(),
    );
  }

  /// Reverse-geocode exact GPS (lat, lng) into a human-readable street address
  Future<String> reverseGeocode(double lat, double lng) async {
    if (isTestEnvironment) {
      return 'Main Bazaar Road, Near Clock Tower, Batkhela (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})';
    }
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&zoom=18&addressdetails=1&accept-language=en',
      );
      final resp = await http.get(
        uri,
        headers: {'User-Agent': 'ParsalpandaApp/1.0'},
      ).timeout(const Duration(seconds: 5));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic>) {
          final displayName = data['display_name']?.toString() ?? '';
          if (displayName.isNotEmpty) {
            final parts = displayName
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty && !RegExp(r'^\d{4,6}$').hasMatch(s))
                .take(3)
                .toList();
            if (parts.isNotEmpty) {
              return parts.join(', ');
            }
          }
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.reverseGeocode error: $e');
    }
    return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
  }

  /// Search cities/areas via OpenStreetMap Nominatim (free, zero API key required)
  Future<List<LocationSearchResult>> searchLocations(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    if (isTestEnvironment) {
      return [
        LocationSearchResult(
          displayName: '$trimmed, Khyber Pakhtunkhwa, Pakistan',
          shortName: '$trimmed, KP',
          lat: 34.6186,
          lng: 71.9723,
        ),
      ];
    }
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': trimmed,
        'limit': '6',
        'countrycodes': 'pk',
        'accept-language': 'en',
      });
      final resp = await http.get(
        uri,
        headers: {'User-Agent': 'ParsalpandaApp/1.0'},
      ).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is List) {
          final results = <LocationSearchResult>[];
          for (final item in decoded) {
            if (item is! Map) continue;
            final lat = double.tryParse(item['lat']?.toString() ?? '');
            final lng = double.tryParse(item['lon']?.toString() ?? '');
            final full = item['display_name']?.toString().trim() ?? '';
            if (lat == null || lng == null || full.isEmpty) continue;
            final parts = full
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty && !RegExp(r'^\d{4,6}$').hasMatch(s))
                .take(3)
                .toList();
            results.add(
              LocationSearchResult(
                displayName: full,
                shortName: parts.isNotEmpty ? parts.join(', ') : full,
                lat: lat,
                lng: lng,
              ),
            );
          }
          return results;
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.searchLocations error: $e');
    }
    return const [];
  }

  /// Fetch real road-following route polyline, distance (KM), and ETA (minutes) via OSRM
  Future<LiveRoadRouteResult> fetchRoadRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) async {
    final now = DateTime.now();
    final directDistMeters = LocationCoordinates(
      latitude: startLat,
      longitude: startLng,
      timestamp: now,
    ).distanceTo(
      LocationCoordinates(
        latitude: endLat,
        longitude: endLng,
        timestamp: now,
      ),
    );
    final fallbackKm = math.max(0.3, (directDistMeters / 1000.0) * 1.25);
    final fallbackMin = math.max(2, (fallbackKm * 3.5).round());

    if (!isTestEnvironment) {
      try {
        final uri = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/$startLng,$startLat;$endLng,$endLat?overview=full&geometries=geojson',
        );
        final resp = await http.get(uri).timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body);
          final routes = data['routes'];
          if (routes is List && routes.isNotEmpty) {
            final firstRoute = routes.first as Map<String, dynamic>;
            final distMeters = (firstRoute['distance'] as num?)?.toDouble() ?? directDistMeters;
            final durSeconds = (firstRoute['duration'] as num?)?.toDouble() ?? (fallbackMin * 60.0);
            final geom = firstRoute['geometry'] as Map<String, dynamic>?;
            final coords = geom?['coordinates'];
            if (coords is List && coords.isNotEmpty) {
              final poly = <LocationCoordinates>[];
              for (final pt in coords) {
                if (pt is List && pt.length >= 2) {
                  poly.add(
                    LocationCoordinates(
                      latitude: (pt[1] as num).toDouble(),
                      longitude: (pt[0] as num).toDouble(),
                      timestamp: now,
                    ),
                  );
                }
              }
              if (poly.length >= 2) {
                return LiveRoadRouteResult(
                  polyline: poly,
                  distanceKm: math.max(0.1, distMeters / 1000.0),
                  durationMinutes: math.max(1, (durSeconds / 60.0).round()),
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint('HostingerApiClient.fetchRoadRoute fallback: $e');
      }
    }

    return LiveRoadRouteResult(
      polyline: [
        LocationCoordinates(latitude: startLat, longitude: startLng, timestamp: now),
        LocationCoordinates(
          latitude: (startLat + endLat) / 2 + 0.0008,
          longitude: (startLng + endLng) / 2 - 0.0006,
          timestamp: now,
        ),
        LocationCoordinates(latitude: endLat, longitude: endLng, timestamp: now),
      ],
      distanceKm: fallbackKm,
      durationMinutes: fallbackMin,
    );
  }

  /// Send OTP via WhatsApp Click-to-Verify or Email OTP
  Future<Map<String, dynamic>?> sendPhoneOtp(
    String phone, {
    String channel = 'whatsapp',
    String? email,
    String? fullName,
  }) async {
    final cleanChannel = channel.trim().toLowerCase() == 'email' ? 'email' : 'whatsapp';
    final cleanEmail = email?.trim();
    final cleanFullName = fullName?.trim();
    if (isTestEnvironment) {
      if (cleanChannel == 'email' && (cleanEmail == null || !cleanEmail.contains('@'))) {
        _lastError = 'Please provide a valid email address for Email OTP';
        return {
          'ok': false,
          'error': _lastError,
          'code': 'INVALID_EMAIL',
        };
      }
      final waMsg = 'Verify my Parsalpanda login for $phone. Code: 123456';
      final waVerifyUrl = 'https://wa.me/923451234567?text=${Uri.encodeComponent(waMsg)}';
      return {
        'ok': true,
        'otp_code': '123456',
        'phone': phone,
        'channel': cleanChannel,
        if (cleanEmail != null && cleanEmail.isNotEmpty) 'email': cleanEmail,
        if (cleanFullName != null && cleanFullName.isNotEmpty) 'full_name': cleanFullName,
        if (cleanChannel == 'whatsapp') 'whatsapp_verify_url': waVerifyUrl,
        if (cleanChannel == 'whatsapp') 'whatsapp_url': waVerifyUrl,
      };
    }
    _lastError = null;
    try {
      final response = await http
          .post(
            _buildUri('send_otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phone': phone,
              'channel': cleanChannel,
              if (cleanEmail != null && cleanEmail.isNotEmpty) 'email': cleanEmail,
              if (cleanFullName != null && cleanFullName.isNotEmpty) 'full_name': cleanFullName,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['ok'] == true) {
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString();
        return decoded;
      }
    } catch (e) {
      _lastError = e.toString();
      debugPrint('HostingerApiClient.sendPhoneOtp error: $e');
    }
    return null;
  }

  /// Verify phone OTP against MySQL backend and return signed JWT + user profile
  Future<Map<String, dynamic>?> verifyPhoneOtp({
    required String phone,
    required String token,
    String? fullName,
    String? password,
  }) async {
    final cleanFullName = fullName?.trim();
    final cleanPassword = password;
    if (isTestEnvironment) {
      if (token == 'invalid' || token.trim().length < 4) {
        return {
          'ok': false,
          'error': 'Invalid verification code',
          'code': 'INVALID_OTP',
        };
      }
      const mockJwt = 'test_jwt_header.test_jwt_payload.test_jwt_signature';
      setAuthToken(mockJwt);
      return {
        'ok': true,
        'verified': true,
        'token': mockJwt,
        'expires_in': 7776000,
        'user': {
          'id': 'user-${phone.replaceAll(RegExp(r'\D'), '')}',
          'phone': phone,
          'full_name': (cleanFullName != null && cleanFullName.isNotEmpty)
              ? cleanFullName
              : 'Batkhela User',
          'role': 'customer',
          'status': 'active',
          'is_active': true,
        },
      };
    }
    try {
      final response = await http
          .post(
            _buildUri('verify_otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'phone': phone,
              'token': token,
              if (cleanFullName != null && cleanFullName.isNotEmpty) 'full_name': cleanFullName,
              if (cleanPassword != null && cleanPassword.isNotEmpty) 'password': cleanPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200 && decoded['ok'] == true) {
          final jwtToken = decoded['token']?.toString();
          if (jwtToken != null && jwtToken.isNotEmpty) {
            setAuthToken(jwtToken);
          }
          return decoded;
        }
        _lastError = decoded['error']?.toString();
        return decoded;
      }
    } catch (e) {
      _lastError = e.toString();
      debugPrint('HostingerApiClient.verifyPhoneOtp error: $e');
    }
    return null;
  }

  /// Sign in an existing Customer using Phone or Email + Password, returning 90-day JWT
  Future<Map<String, dynamic>?> customerLogin({
    required String identifier,
    required String password,
  }) async {
    _lastError = null;
    if (isTestEnvironment) {
      if (password.length < 6) {
        return {
          'ok': false,
          'error': 'Invalid phone/email or password',
          'code': 'INVALID_CREDENTIALS',
        };
      }
      const mockJwt = 'test_customer_jwt_header.test_customer_jwt_payload.test_sig';
      setAuthToken(mockJwt);
      return {
        'ok': true,
        'token': mockJwt,
        'expires_in': 7776000,
        'user': {
          'id': 'user-customer-test',
          'phone': identifier.contains('@') ? '+923451234567' : identifier,
          if (identifier.contains('@')) 'email': identifier,
          'full_name': 'Batkhela Customer',
          'role': 'customer',
          'status': 'active',
          'is_active': true,
        },
      };
    }
    try {
      final response = await http
          .post(
            _buildUri('customer_login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identifier': identifier.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200 && decoded['ok'] == true) {
          final jwtToken = decoded['token']?.toString();
          if (jwtToken != null && jwtToken.isNotEmpty) {
            setAuthToken(jwtToken);
          }
          return decoded;
        }
        _lastError = decoded['error']?.toString() ?? 'Invalid phone/email or password';
        return decoded;
      }
    } catch (e) {
      _lastError = 'Unable to connect to server. Please check your internet connection.';
      debugPrint('HostingerApiClient.customerLogin error: $e');
    }
    return null;
  }

  /// Register a new Vendor or Rider partner account with username & password, returning 90-day JWT
  Future<Map<String, dynamic>?> partnerRegister(Map<String, dynamic> payload) async {
    _lastError = null;
    if (isTestEnvironment) {
      const mockJwt = 'test_partner_jwt_header.test_partner_jwt_payload.test_sig';
      setAuthToken(mockJwt);
      final role = (payload['role'] ?? 'vendor').toString();
      final phone = (payload['phone'] ?? '+923450000000').toString();
      return {
        'ok': true,
        'token': mockJwt,
        'expires_in': 7776000,
        'user': {
          'id': 'user-partner-test',
          'phone': phone,
          'username': payload['username']?.toString() ?? 'partner_test',
          'full_name': payload['full_name']?.toString() ?? 'Test Partner',
          'role': role,
          'status': 'pending',
          'is_active': false,
          if (role == 'vendor') 'store_id': 'store-test-1',
          if (role == 'vendor') 'store_name': payload['store_name']?.toString() ?? 'Test Store',
        },
      };
    }
    try {
      final response = await http
          .post(
            _buildUri('partner_register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200 && decoded['ok'] == true) {
          final jwtToken = decoded['token']?.toString();
          if (jwtToken != null && jwtToken.isNotEmpty) {
            setAuthToken(jwtToken);
          }
          return decoded;
        }
        _lastError = decoded['error']?.toString() ?? 'Registration failed (${response.statusCode})';
        return decoded;
      }
    } catch (e) {
      _lastError = 'Unable to connect to server. Please check your internet connection.';
      debugPrint('HostingerApiClient.partnerRegister error: $e');
    }
    return null;
  }

  /// Sign in an existing Vendor or Rider partner using username/phone/email + password
  Future<Map<String, dynamic>?> partnerLogin({
    required String identifier,
    required String password,
    String? role,
  }) async {
    _lastError = null;
    if (isTestEnvironment) {
      if (password.length < 6) {
        return {
          'ok': false,
          'error': 'Invalid username/phone or password',
          'code': 'INVALID_CREDENTIALS',
        };
      }
      const mockJwt = 'test_partner_jwt_header.test_partner_jwt_payload.test_sig';
      setAuthToken(mockJwt);
      final resolvedRole = (role == 'rider') ? 'rider' : 'vendor';
      return {
        'ok': true,
        'token': mockJwt,
        'expires_in': 7776000,
        'user': {
          'id': 'user-partner-test',
          'phone': '+923451234567',
          'username': identifier,
          'full_name': 'Verified Partner',
          'role': resolvedRole,
          'status': 'approved',
          'is_active': true,
          if (resolvedRole == 'vendor') 'store_id': 'store-1',
          if (resolvedRole == 'vendor') 'store_name': 'Test Store',
        },
      };
    }
    try {
      final response = await http
          .post(
            _buildUri('partner_login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identifier': identifier.trim(),
              'password': password,
              if (role != null && role.trim().isNotEmpty) 'role': role.trim().toLowerCase(),
            }),
          )
          .timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (response.statusCode == 200 && decoded['ok'] == true) {
          final jwtToken = decoded['token']?.toString();
          if (jwtToken != null && jwtToken.isNotEmpty) {
            setAuthToken(jwtToken);
          }
          return decoded;
        }
        _lastError = decoded['error']?.toString() ?? 'Invalid username/phone or password';
        return decoded;
      }
    } catch (e) {
      _lastError = 'Unable to connect to server. Please check your internet connection.';
      debugPrint('HostingerApiClient.partnerLogin error: $e');
    }
    return null;
  }

  /// Save or register user in MySQL and update refreshed JWT if issued
  Future<Map<String, dynamic>?> saveUserWithResult(Map<String, dynamic> userJson) async {
    if (isTestEnvironment) {
      return {'ok': true, 'user': userJson};
    }
    try {
      final response = await http
          .post(
            _buildUri('save_user'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({'user': userJson}),
          )
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded is Map<String, dynamic> && decoded['ok'] == true) {
        final refreshedToken = decoded['token']?.toString();
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          setAuthToken(refreshedToken);
        }
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (e) {
      debugPrint('HostingerApiClient.saveUser error: $e');
    }
    return null;
  }

  /// Save or register user in MySQL
  Future<bool> saveUser(Map<String, dynamic> userJson) async {
    if (isTestEnvironment) return true;
    final res = await saveUserWithResult(userJson);
    return res != null && res['ok'] == true;
  }

  /// Authenticate administrator against server and obtain cryptographic session token
  Future<Map<String, dynamic>?> adminLogin({
    required String email,
    required String password,
  }) async {
    if (isTestEnvironment) {
      if (email == 'admin@batkhela.marketplace' && password == 'admin123') {
        const mockToken = 'mock_jwt_header.mock_jwt_payload.mock_jwt_signature';
        _adminToken = mockToken;
        return {
          'ok': true,
          'token': mockToken,
          'user': {
            'id': 'admin-test-01',
            'email': email,
            'full_name': 'Super Administrator',
            'role': 'super_admin',
          },
        };
      }
      return {
        'ok': false,
        'error': 'Invalid administrator email or password',
        'code': 'INVALID_CREDENTIALS',
      };
    }

    try {
      final response = await http
          .post(
            _buildUri('admin_login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
          final token = decoded['token']?.toString();
          if (token != null && token.isNotEmpty) {
            setAdminToken(token);
          }
          return decoded;
        }
        return decoded is Map<String, dynamic> ? decoded : null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (e) {
      debugPrint('HostingerApiClient.adminLogin error: $e');
    }
    return null;
  }

  /// Fetch users for admin dashboard (Protected action)
  Future<List<Map<String, dynamic>>?> fetchAdminUsers({String? role}) async {
    if (isTestEnvironment) return null;
    try {
      final action = role != null && role.isNotEmpty ? 'admin_users&role=$role' : 'admin_users';
      final response = await http
          .get(_buildUri(action), headers: _buildAdminHeaders(json: false))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) {
        _adminToken = null;
        return null;
      }
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['users'] is List) {
          return List<Map<String, dynamic>>.from(
            (decoded['users'] as List).map((u) => Map<String, dynamic>.from(u as Map)),
          );
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.fetchAdminUsers error: $e');
    }
    return null;
  }

  /// Update user approval status in admin (Protected action — supports atomic sync & rider vendor assignment)
  Future<bool> updateUserStatus(
    String userId,
    String status, {
    String? storeId,
    String? assignedStoreId,
    String? assignedStoreName,
  }) async {
    if (isTestEnvironment) return true;
    try {
      final response = await http
          .post(
            _buildUri('admin_update_user_status'),
            headers: _buildAdminHeaders(json: true),
            body: jsonEncode({
              'id': userId,
              if (userId.isNotEmpty) 'user_id': userId,
              if (storeId != null && storeId.isNotEmpty) 'store_id': storeId,
              'status': status,
              if (assignedStoreId != null && assignedStoreId.isNotEmpty)
                'assigned_store_id': assignedStoreId,
              if (assignedStoreName != null && assignedStoreName.isNotEmpty)
                'assigned_store_name': assignedStoreName,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) {
        _adminToken = null;
        return false;
      }
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.updateUserStatus error: $e');
      return false;
    }
  }

  /// Super Admin: assign or reassign a rider to "ALL" (platform pool) or a specific store
  Future<bool> assignRiderToVendor({
    required String riderId,
    required String assignedStoreId,
    String? assignedStoreName,
  }) async {
    if (isTestEnvironment) return true;
    try {
      final response = await http
          .post(
            _buildUri('admin_assign_rider_vendor'),
            headers: _buildAdminHeaders(json: true),
            body: jsonEncode({
              'rider_id': riderId,
              'assigned_store_id': assignedStoreId,
              if (assignedStoreName != null && assignedStoreName.isNotEmpty)
                'assigned_store_name': assignedStoreName,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) {
        _adminToken = null;
        return false;
      }
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.assignRiderToVendor error: $e');
      return false;
    }
  }

  /// Fetch platform settings
  Future<Map<String, dynamic>?> fetchPlatformSettings() async {
    if (isTestEnvironment) return null;
    try {
      final response = await http
          .get(_buildUri('admin_settings'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['settings'] is Map) {
          return Map<String, dynamic>.from(decoded['settings'] as Map);
        }
      }
    } catch (e) {
      debugPrint('HostingerApiClient.fetchPlatformSettings error: $e');
    }
    return null;
  }

  /// Uploads an image (JPEG/PNG/WebP, max 5 MB) directly to Hostinger PHP server.
  Future<String> uploadImage({
    required Uint8List bytes,
    required String folder,
    String fileName = 'upload.jpg',
  }) async {
    const allowedFolders = {'products', 'stores', 'payments', 'deliveries', 'kyc'};
    final cleanFolder = folder.trim().toLowerCase();
    if (!allowedFolders.contains(cleanFolder)) {
      throw Exception('Invalid upload folder: $folder');
    }
    if (bytes.isEmpty) {
      throw Exception('Selected image is empty');
    }
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Image exceeds the 5 MB upload size limit');
    }

    if (isTestEnvironment) {
      final safe = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      return 'https://batkhela.zeelman.online/api/uploads/$cleanFolder/test_${DateTime.now().millisecondsSinceEpoch}_$safe';
    }

    _lastError = null;
    final response = await http
        .post(
          _buildUri('upload_image'),
          headers: _buildAuthHeaders(json: true),
          body: jsonEncode({
            'folder': cleanFolder,
            'filename': fileName,
            'image_base64': base64Encode(bytes),
          }),
        )
        .timeout(const Duration(seconds: 25));

    final decoded = jsonDecode(response.body);
    if (response.statusCode == 200 &&
        decoded is Map<String, dynamic> &&
        decoded['ok'] == true &&
        decoded['url'] != null &&
        decoded['url'].toString().isNotEmpty) {
      return decoded['url'].toString();
    }
    final err = decoded is Map<String, dynamic>
        ? decoded['error']?.toString() ?? 'Upload failed (${response.statusCode})'
        : 'Upload failed (${response.statusCode})';
    _lastError = err;
    throw Exception(err);
  }

  /// Verify or reject customer digital payment proof for an order (Admin or Store Vendor)
  Future<Map<String, dynamic>?> verifyOrderPayment({
    required String orderId,
    required String paymentStatus,
    String? note,
  }) async {
    _lastError = null;
    if (isTestEnvironment) {
      return {
        'ok': true,
        'id': orderId,
        'payment_status': paymentStatus,
      };
    }
    try {
      final response = await http
          .post(
            _buildUri('verify_order_payment'),
            headers: _buildAuthHeaders(json: true),
            body: jsonEncode({
              'id': orderId,
              'payment_status': paymentStatus,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          decoded is Map<String, dynamic> &&
          decoded['ok'] == true) {
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        _lastError = decoded['error']?.toString();
      }
    } catch (e) {
      _lastError = e.toString();
      debugPrint('HostingerApiClient.verifyOrderPayment error: $e');
    }
    return null;
  }

  Future<bool> _postAdminAction(String action, Map<String, dynamic> payload) async {
    if (isTestEnvironment) return true;
    try {
      final response = await http
          .post(
            _buildUri(action),
            headers: _buildAdminHeaders(json: true),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) {
        _adminToken = null;
        return false;
      }
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('HostingerApiClient.$action error: $e');
      return false;
    }
  }

  /// Save platform settings (Protected action)
  Future<bool> savePlatformSettings(Map<String, dynamic> settings) =>
      _postAdminAction('admin_settings', {'settings': settings});

  /// Save or update a marketplace category in MySQL (Admin Only)
  Future<bool> saveCategory(Map<String, dynamic> category) =>
      _postAdminAction('admin_save_category', {'category': category});

  /// Delete a marketplace category from MySQL (Admin Only)
  Future<bool> deleteCategory(String categoryId) =>
      _postAdminAction('admin_delete_category', {'id': categoryId});

  /// Save or toggle a promotion campaign in MySQL (Admin Only)
  Future<bool> savePromotion(Map<String, dynamic> promotion) =>
      _postAdminAction('admin_save_promotion', {'promotion': promotion});

  /// Delete a promotion campaign from MySQL (Admin Only)
  Future<bool> deletePromotion(String promotionId) =>
      _postAdminAction('admin_delete_promotion', {'id': promotionId});

  /// Permanently delete a vendor store (and optionally its owner user + products) from MySQL (Super Admin Only)
  Future<bool> deleteStore({
    String? storeId,
    String? userId,
    bool deleteOwnerUser = true,
  }) =>
      _postAdminAction('admin_delete_store', {
        if (storeId != null && storeId.isNotEmpty) 'store_id': storeId,
        if (userId != null && userId.isNotEmpty) 'user_id': userId,
        'delete_owner_user': deleteOwnerUser,
      });

  /// Permanently delete a rider account from MySQL (Super Admin Only)
  Future<bool> deleteRider(String riderId) =>
      _postAdminAction('admin_delete_rider', {'rider_id': riderId, 'id': riderId});

  /// Permanently delete a non-admin user account from MySQL (Super Admin Only)
  Future<bool> deleteUser(String userId) =>
      _postAdminAction('admin_delete_user', {'user_id': userId, 'id': userId});
}
