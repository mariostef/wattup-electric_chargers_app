import 'package:flutter/material.dart';

class MapFilters {
  final double maxDistanceKm;
  final bool onlyAvailable;
  final bool ccs;
  final bool type2;
  final bool chademo;

  const MapFilters({
    required this.maxDistanceKm,
    required this.onlyAvailable,
    required this.ccs,
    required this.type2,
    required this.chademo,
  });

  factory MapFilters.defaults() => const MapFilters(
        maxDistanceKm: 10,
        onlyAvailable: true,
        ccs: true,
        type2: true,
        chademo: false,
      );

  MapFilters copyWith({
    double? maxDistanceKm,
    bool? onlyAvailable,
    bool? ccs,
    bool? type2,
    bool? chademo,
  }) {
    return MapFilters(
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
      onlyAvailable: onlyAvailable ?? this.onlyAvailable,
      ccs: ccs ?? this.ccs,
      type2: type2 ?? this.type2,
      chademo: chademo ?? this.chademo,
    );
  }
}

Future<MapFilters?> showFilterSheet(
  BuildContext context, {
  required MapFilters initial,
}) {
  return showModalBottomSheet<MapFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FilterSheet(initial: initial),
  );
}

class _FilterSheet extends StatefulWidget {
  final MapFilters initial;
  const _FilterSheet({required this.initial});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late MapFilters filters;

  @override
  void initState() {
    super.initState();
    filters = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.40,
      maxChildSize: 0.92,
      builder: (context, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() => filters = MapFilters.defaults());
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),

              const SizedBox(height: 6),
              const Text(
                'Distance',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),

              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Up to ${filters.maxDistanceKm.toStringAsFixed(0)} km',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Slider(
                      value: filters.maxDistanceKm,
                      min: 1,
                      max: 50,
                      divisions: 49,
                      label: '${filters.maxDistanceKm.toStringAsFixed(0)} km',
                      onChanged: (v) {
                        setState(() => filters = filters.copyWith(maxDistanceKm: v));
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              const Text(
                'Availability',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),

              _Card(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Only show available stations'),
                  value: filters.onlyAvailable,
                  onChanged: (v) {
                    setState(() => filters = filters.copyWith(onlyAvailable: v));
                  },
                ),
              ),

              const SizedBox(height: 14),
              const Text(
                'Connectors',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),

              _Card(
                child: Column(
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('CCS'),
                      value: filters.ccs,
                      onChanged: (v) {
                        setState(() => filters = filters.copyWith(ccs: v ?? false));
                      },
                    ),
                    const Divider(height: 1),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Type 2'),
                      value: filters.type2,
                      onChanged: (v) {
                        setState(() => filters = filters.copyWith(type2: v ?? false));
                      },
                    ),
                    const Divider(height: 1),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('CHAdeMO'),
                      value: filters.chademo,
                      onChanged: (v) {
                        setState(() => filters = filters.copyWith(chademo: v ?? false));
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(filters),
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Apply'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}
