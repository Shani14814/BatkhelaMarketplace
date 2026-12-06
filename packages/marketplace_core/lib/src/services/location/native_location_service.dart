import 'dart:async';
import '../../models/location_domain.dart';
import '../hostinger_api_client.dart';
import 'location_service.dart';

/// Live hardware/network LocationService backed by the native `batkhela/location`
/// MethodChannel (and IP geolocation fallback on platforms without GPS hardware).
class NativeLocationService implements LocationService {
  LocationPermissionState _permission = LocationPermissionState.granted;

  @override
  Future<LocationPermissionState> checkPermission() async {
    return _permission;
  }

  @override
  Future<LocationPermissionState> requestPermission() async {
    // Native Android Channel prompts runtime permission automatically inside getCurrentLocation
    final coords = await HostingerApiClient.instance.getCurrentDeviceGps();
    _permission = coords != null
        ? LocationPermissionState.granted
        : LocationPermissionState.denied;
    return _permission;
  }

  @override
  Future<bool> isLocationServiceEnabled() async {
    return true;
  }

  @override
  Future<LocationCoordinates?> getCurrentLocation() async {
    return HostingerApiClient.instance.getCurrentDeviceGps();
  }

  @override
  Stream<LocationCoordinates> streamLocation({
    int distanceFilterMeters = 10,
    Duration interval = const Duration(seconds: 10),
  }) {
    late StreamController<LocationCoordinates> controller;
    Timer? timer;

    Future<void> pollGps() async {
      final coords = await getCurrentLocation();
      if (coords != null && !controller.isClosed) {
        controller.add(coords);
      }
    }

    controller = StreamController<LocationCoordinates>(
      onListen: () {
        unawaited(pollGps());
        timer = Timer.periodic(interval, (_) => unawaited(pollGps()));
      },
      onCancel: () {
        timer?.cancel();
      },
    );

    return controller.stream;
  }
}
