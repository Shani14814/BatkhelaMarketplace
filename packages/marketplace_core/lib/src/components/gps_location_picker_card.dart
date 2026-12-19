import 'dart:async';
import 'package:flutter/material.dart';
import '../services/hostinger_api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

/// Reusable Real-Time GPS + OpenStreetMap Nominatim Search + Delivery Radius Picker.
/// Works seamlessly across Mobile (Vendor Signup, Vendor Store Settings) and Flutter Web (Super Admin).
class GpsLocationPickerCard extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;
  final double initialRadiusKm;
  final bool showRadiusField;
  final bool showManualCoords;
  final bool darkTheme;
  final String title;
  final ValueChanged<({double lat, double lng, String address, double deliveryRadiusKm})> onLocationChanged;

  const GpsLocationPickerCard({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
    this.initialRadiusKm = 5.0,
    this.showRadiusField = true,
    this.showManualCoords = false,
    this.darkTheme = false,
    this.title = 'Shop GPS Location & Delivery Radius',
    required this.onLocationChanged,
  });

  @override
  State<GpsLocationPickerCard> createState() => _GpsLocationPickerCardState();
}

class _GpsLocationPickerCardState extends State<GpsLocationPickerCard> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final TextEditingController _radiusCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;

  Timer? _debounce;
  bool _isDetectingGps = false;
  bool _isSearching = false;
  List<LocationSearchResult> _results = const [];

  double? _lat;
  double? _lng;
  String _address = '';
  double _radiusKm = 5.0;

  @override
  void initState() {
    super.initState();
    _lat = widget.initialLat;
    _lng = widget.initialLng;
    _address = widget.initialAddress?.trim() ?? '';
    _radiusKm = widget.initialRadiusKm.clamp(1.0, 50.0).toDouble();
    _radiusCtrl = TextEditingController(text: _radiusKm.toStringAsFixed(1));
    _latCtrl = TextEditingController(text: _lat?.toStringAsFixed(6) ?? '');
    _lngCtrl = TextEditingController(text: _lng?.toStringAsFixed(6) ?? '');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _radiusCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  void _emitUpdate() {
    if (_lat != null && _lng != null) {
      widget.onLocationChanged((
        lat: _lat!,
        lng: _lng!,
        address: _address.isNotEmpty
            ? _address
            : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
        deliveryRadiusKm: _radiusKm,
      ));
    }
  }

  Future<void> _detectGps() async {
    if (_isDetectingGps) return;
    setState(() => _isDetectingGps = true);
    try {
      final gps = await HostingerApiClient.instance.getCurrentDeviceGps();
      if (gps != null && mounted) {
        final addr = await HostingerApiClient.instance.reverseGeocode(
          gps.latitude,
          gps.longitude,
        );
        if (!mounted) return;
        setState(() {
          _lat = gps.latitude;
          _lng = gps.longitude;
          _address = addr;
          _latCtrl.text = gps.latitude.toStringAsFixed(6);
          _lngCtrl.text = gps.longitude.toStringAsFixed(6);
          _results = const [];
          _searchCtrl.clear();
        });
        _emitUpdate();
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = const [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 420), () async {
      final hits = await HostingerApiClient.instance.searchLocations(trimmed);
      if (!mounted) return;
      setState(() {
        _results = hits;
        _isSearching = false;
      });
    });
  }

  void _selectSearchResult(LocationSearchResult item) {
    setState(() {
      _lat = item.lat;
      _lng = item.lng;
      _address = item.shortName;
      _latCtrl.text = item.lat.toStringAsFixed(6);
      _lngCtrl.text = item.lng.toStringAsFixed(6);
      _results = const [];
      _searchCtrl.clear();
    });
    _emitUpdate();
  }

  void _onManualCoordOrRadiusChanged() {
    final parsedRadius = double.tryParse(_radiusCtrl.text.trim());
    if (parsedRadius != null && parsedRadius >= 1.0 && parsedRadius <= 50.0) {
      _radiusKm = parsedRadius;
    }
    if (widget.showManualCoords) {
      final pLat = double.tryParse(_latCtrl.text.trim());
      final pLng = double.tryParse(_lngCtrl.text.trim());
      if (pLat != null &&
          pLng != null &&
          pLat >= -90 &&
          pLat <= 90 &&
          pLng >= -180 &&
          pLng <= 180) {
        _lat = pLat;
        _lng = pLng;
      }
    }
    _emitUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.darkTheme;
    final cardBg = isDark ? const Color(0xFF1E293B).withValues(alpha: 0.9) : const Color(0xFFF8FAFC);
    final borderCol = isDark ? Colors.white24 : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textMuted = isDark ? Colors.white70 : const Color(0xFF64748B);
    final fieldFill = isDark ? const Color(0xFF0F172A).withValues(alpha: 0.7) : Colors.white;

    InputDecoration fieldDecoration(String label, String hint, IconData icon, {Widget? suffix}) {
      return InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: textMuted, fontSize: 12.5),
        hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey.shade400, fontSize: 13),
        prefixIcon: Icon(icon, color: isDark ? AppColors.primaryLight : AppColors.primary, size: 19),
        suffixIcon: suffix,
        filled: true,
        fillColor: fieldFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: AppRadius.roundedMd,
          borderSide: BorderSide(color: borderCol),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.roundedMd,
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.roundedMd,
          borderSide: BorderSide(color: isDark ? AppColors.primaryLight : AppColors.primary, width: 1.4),
        ),
      );
    }

    final hasPin = _lat != null && _lng != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_searching_rounded,
                size: 18,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 1. Live GPS Detection Button
          SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _isDetectingGps ? null : _detectGps,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedMd),
              ),
              icon: _isDetectingGps
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded, size: 18),
              label: Text(
                _isDetectingGps ? 'Detecting Real-Time GPS...' : 'Use Current GPS Location',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Debounced Location Search Input (OpenStreetMap Nominatim)
          TextField(
            controller: _searchCtrl,
            style: TextStyle(color: textPrimary, fontSize: 13.5),
            onChanged: _onSearchChanged,
            decoration: fieldDecoration(
              'Search City / Area / Bazaar',
              'e.g. Batkhela, Malakand, Mardan...',
              Icons.search_rounded,
              suffix: _isSearching
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (_searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, size: 18, color: textMuted),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _results = const []);
                          },
                        )
                      : null),
            ),
          ),

          if (_results.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 170),
              decoration: BoxDecoration(
                color: fieldFill,
                borderRadius: AppRadius.roundedMd,
                border: Border.all(color: borderCol),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _results.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: borderCol),
                itemBuilder: (ctx, i) {
                  final item = _results[i];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                    title: Text(
                      item.shortName,
                      style: TextStyle(color: textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${item.lat.toStringAsFixed(4)}, ${item.lng.toStringAsFixed(4)}',
                      style: TextStyle(color: textMuted, fontSize: 11),
                    ),
                    onTap: () => _selectSearchResult(item),
                  );
                },
              ),
            ),
          ],

          // 3. Pinned Coordinate Confirmation Chip
          if (hasPin) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.18 : 0.10),
                borderRadius: AppRadius.roundedMd,
                border: Border.all(color: AppColors.success.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _address.isNotEmpty ? _address : 'GPS Pin Set',
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF065F46),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Lat: ${_lat!.toStringAsFixed(5)}, Lng: ${_lng!.toStringAsFixed(5)}',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : const Color(0xFF047857),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 4. Optional Manual Lat/Lng Inputs (for Super Admin Web)
          if (widget.showManualCoords) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: fieldDecoration('Latitude', '34.6186', Icons.north_rounded),
                    onChanged: (_) => _onManualCoordOrRadiusChanged(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    style: TextStyle(color: textPrimary, fontSize: 13),
                    decoration: fieldDecoration('Longitude', '71.9723', Icons.east_rounded),
                    onChanged: (_) => _onManualCoordOrRadiusChanged(),
                  ),
                ),
              ],
            ),
          ],

          // 5. Delivery Radius (km) Field
          if (widget.showRadiusField) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _radiusCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: textPrimary, fontSize: 13.5),
              decoration: fieldDecoration(
                'Delivery Radius (km)',
                '5.0 (Range: 1 - 50 km)',
                Icons.radar_rounded,
              ),
              onChanged: (_) => _onManualCoordOrRadiusChanged(),
            ),
          ],
        ],
      ),
    );
  }
}
