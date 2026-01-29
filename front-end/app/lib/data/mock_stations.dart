// lib/data/mock_stations.dart

import 'package:flutter/foundation.dart';

// ✅ Saved stations state (observable)
final ValueNotifier<Set<String>> savedStationIds = ValueNotifier<Set<String>>(
  <String>{},
);

// ✅ Helpers (ένα σημείο αλήθειας)
bool isStationSaved(String stationId) {
  return savedStationIds.value.contains(stationId);
}

void toggleSavedStation(String stationId) {
  final next = Set<String>.from(savedStationIds.value);
  if (next.contains(stationId)) {
    next.remove(stationId);
  } else {
    next.add(stationId);
  }
  savedStationIds.value = next;
}

void removeSavedStation(String stationId) {
  final next = Set<String>.from(savedStationIds.value);
  next.remove(stationId);
  savedStationIds.value = next;
}

class Station {
  final String id;
  final String name;
  final String address;
  final double distanceKm;
  final int maxKw;
  final double pricePerKwh;
  final int available;
  final int total;
  final List<Connector> connectors;

  const Station({
    required this.id,
    required this.name,
    required this.address,
    required this.distanceKm,
    required this.maxKw,
    required this.pricePerKwh,
    required this.available,
    required this.total,
    required this.connectors,
  });
}

class Connector {
  final String type;
  final int powerKw;
  final bool available;

  const Connector({
    required this.type,
    required this.powerKw,
    required this.available,
  });
}

// Demo stations (shared)
const demoStations = <Station>[
  Station(
    id: 'st1',
    name: 'Wattup Station — Syntagma',
    address: 'Syntagma Square, Athens',
    distanceKm: 1.2,
    maxKw: 150,
    pricePerKwh: 0.45,
    available: 2,
    total: 4,
    connectors: [
      Connector(type: 'Type 2', powerKw: 22, available: false),
      Connector(type: 'Type 1', powerKw: 150, available: true),
    ],
  ),
  Station(
    id: 'st2',
    name: 'Wattup Station — Marousi',
    address: 'Kifisias Ave, Athens',
    distanceKm: 7.8,
    maxKw: 50,
    pricePerKwh: 0.39,
    available: 1,
    total: 3,
    connectors: [
      Connector(type: 'Type 2', powerKw: 50, available: true),
      Connector(type: 'Type 3', powerKw: 50, available: false),
    ],
  ),
  Station(
    id: 'st3',
    name: 'Wattup Station — Piraeus',
    address: 'Port of Piraeus',
    distanceKm: 11.4,
    maxKw: 22,
    pricePerKwh: 0.29,
    available: 3,
    total: 3,
    connectors: [Connector(type: 'Type 2', powerKw: 22, available: true)],
  ),
];
