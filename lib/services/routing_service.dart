import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

enum VehicleType {
  motorbike('Xe máy', Icons.two_wheeler, 0.9),
  car4('Ô tô 4 chỗ', Icons.directions_car, 1.0),
  truck('Xe tải', Icons.local_shipping, 1.3);

  const VehicleType(this.label, this.icon, this.etaMultiplier);
  final String label;
  final IconData icon;
  final double etaMultiplier;
}

class NavigationStep {
  const NavigationStep({
    required this.instruction,
    required this.streetName,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.location,
    required this.maneuverType,
    required this.maneuverModifier,
  });

  final String instruction;
  final String streetName;
  final double distanceMeters;
  final double durationSeconds;
  final LatLng location;
  final String maneuverType;
  final String maneuverModifier;

  IconData get icon {
    if (maneuverType == 'arrive') return Icons.flag_rounded;
    if (maneuverType == 'depart') return Icons.navigation_rounded;
    if (maneuverType == 'roundabout' || maneuverType == 'rotary') {
      return Icons.roundabout_right_rounded;
    }
    switch (maneuverModifier) {
      case 'left':
        return Icons.turn_left_rounded;
      case 'sharp left':
        return Icons.turn_sharp_left_rounded;
      case 'slight left':
        return Icons.turn_slight_left_rounded;
      case 'right':
        return Icons.turn_right_rounded;
      case 'sharp right':
        return Icons.turn_sharp_right_rounded;
      case 'slight right':
        return Icons.turn_slight_right_rounded;
      case 'uturn':
        return Icons.u_turn_left_rounded;
      default:
        return Icons.straight_rounded;
    }
  }
}

class RouteOption {
  const RouteOption({
    required this.polyline,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.summary,
  });

  final List<LatLng> polyline;
  final double distanceMeters;
  final double durationSeconds;
  final List<NavigationStep> steps;
  final String summary;

  String formattedDuration(VehicleType vehicle) {
    final totalMin = ((durationSeconds * vehicle.etaMultiplier) / 60).round();
    if (totalMin < 60) return '$totalMin phút';
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h}g ${m}p';
  }

  String get formattedDistance {
    if (distanceMeters < 1000) return '${distanceMeters.round()} m';
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }
}

class RoutingService {
  static Future<List<RouteOption>> fetchRoutes({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?overview=full&geometries=geojson&steps=true&alternatives=true',
    );

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'driver_trip_tracker/1.0');
      final response = await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('OSRM HTTP ${response.statusCode}');
      }
      final body = await response.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') {
        throw Exception('Không tìm thấy tuyến đường (${data['code']})');
      }

      final rawRoutes = (data['routes'] as List<dynamic>? ?? []);
      final routes = <RouteOption>[];
      for (final item in rawRoutes) {
        final map = item as Map<String, dynamic>;
        final geom = map['geometry'] as Map<String, dynamic>;
        final coords = geom['coordinates'] as List<dynamic>;
        final polyline = coords
            .map((c) {
              final pair = c as List<dynamic>;
              return LatLng(
                (pair[1] as num).toDouble(),
                (pair[0] as num).toDouble(),
              );
            })
            .toList(growable: false);

        final legs = map['legs'] as List<dynamic>? ?? [];
        final steps = <NavigationStep>[];
        var summary = '';
        for (final leg in legs) {
          final legMap = leg as Map<String, dynamic>;
          if (summary.isEmpty && legMap['summary'] is String) {
            summary = legMap['summary'] as String;
          }
          final rawSteps = legMap['steps'] as List<dynamic>? ?? [];
          for (final s in rawSteps) {
            final sm = s as Map<String, dynamic>;
            final maneuver = sm['maneuver'] as Map<String, dynamic>? ?? {};
            final loc = maneuver['location'] as List<dynamic>? ?? [0, 0];
            final type = maneuver['type'] as String? ?? 'continue';
            final modifier = maneuver['modifier'] as String? ?? 'straight';
            final street = (sm['name'] as String? ?? '').trim();
            final dist = (sm['distance'] as num?)?.toDouble() ?? 0;
            final dur = (sm['duration'] as num?)?.toDouble() ?? 0;

            steps.add(
              NavigationStep(
                instruction: _buildVietnameseInstruction(
                  type: type,
                  modifier: modifier,
                  street: street,
                ),
                streetName: street,
                distanceMeters: dist,
                durationSeconds: dur,
                location: LatLng(
                  (loc[1] as num).toDouble(),
                  (loc[0] as num).toDouble(),
                ),
                maneuverType: type,
                maneuverModifier: modifier,
              ),
            );
          }
        }

        routes.add(
          RouteOption(
            polyline: polyline,
            distanceMeters: (map['distance'] as num?)?.toDouble() ?? 0,
            durationSeconds: (map['duration'] as num?)?.toDouble() ?? 0,
            steps: steps,
            summary: summary.isEmpty ? 'Tuyến đường chính' : summary,
          ),
        );
      }

      routes.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
      return routes;
    } finally {
      client.close(force: true);
    }
  }

  static String _buildVietnameseInstruction({
    required String type,
    required String modifier,
    required String street,
  }) {
    final road = street.isEmpty ? '' : ' vào $street';
    if (type == 'depart') {
      return street.isEmpty ? 'Xuất phát theo hướng chỉ dẫn' : 'Xuất phát trên $street';
    }
    if (type == 'arrive') {
      return 'Bạn đã đến điểm đích';
    }
    if (type == 'roundabout' || type == 'rotary') {
      return 'Đi vào vòng xuyến$road';
    }
    switch (modifier) {
      case 'left':
        return 'Rẽ trái$road';
      case 'sharp left':
        return 'Rẽ ngoặt trái$road';
      case 'slight left':
        return 'Chếch sang trái$road';
      case 'right':
        return 'Rẽ phải$road';
      case 'sharp right':
        return 'Rẽ ngoặt phải$road';
      case 'slight right':
        return 'Chếch sang phải$road';
      case 'uturn':
        return 'Quay đầu xe$road';
      default:
        return street.isEmpty ? 'Đi thẳng' : 'Đi thẳng theo $street';
    }
  }
}
