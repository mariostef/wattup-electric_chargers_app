// lib/data/mock_stations.dart

import 'package:flutter/foundation.dart';
import 'stations/station.dart';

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

// Demo stations (shared)
const demoStations = <Station>[
  Station(
    id: 'st1',
    name: 'Wattup Station — Syntagma',
    address: 'Syntagma Square, Athens',
    city: 'Athens',
    lat: 37.975,
    lon: 23.734,
    operatorName: 'Wattup',
    status: true,
    distanceKm: 1.2,
    maxKw: 150,
    pricePerKwh: 0.45,
    available: 2,
    total: 4,
    connectors: [
      Connector(
        id: 'CHG-2001',
        type: 'Type 2',
        powerKw: 22,
        available: false,
        status: 'offline',
      ),
      Connector(
        id: 'CHG-2002',
        type: 'Type 1',
        powerKw: 150,
        available: true,
        status: 'available',
      ),
    ],
  ),
  Station(
    id: 'st2',
    name: 'Wattup Station — Marousi',
    address: 'Kifisias Ave, Athens',
    city: 'Athens',
    lat: 38.045,
    lon: 23.805,
    operatorName: 'Wattup',
    status: true,
    distanceKm: 7.8,
    maxKw: 50,
    pricePerKwh: 0.39,
    available: 1,
    total: 3,
    connectors: [
      Connector(
        id: 'CHG-2003',
        type: 'Type 2',
        powerKw: 50,
        available: true,
        status: 'available',
      ),
      Connector(
        id: 'CHG-2004',
        type: 'Type 3',
        powerKw: 50,
        available: false,
        status: 'charging',
      ),
    ],
  ),
  Station(
    id: 'st3',
    name: 'Wattup Station — Piraeus',
    address: 'Port of Piraeus',
    city: 'Piraeus',
    lat: 37.940,
    lon: 23.645,
    operatorName: 'Wattup',
    status: true,
    distanceKm: 11.4,
    maxKw: 22,
    pricePerKwh: 0.29,
    available: 3,
    total: 3,
    connectors: [
      Connector(
        id: 'CHG-2005',
        type: 'Type 2',
        powerKw: 22,
        available: true,
        status: 'available',
      ),
    ],
  ),
];
