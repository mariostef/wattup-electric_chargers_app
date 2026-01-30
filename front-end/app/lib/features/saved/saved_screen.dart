import 'package:flutter/material.dart';
import '../../data/mock_stations.dart';
import '../../data/stations/station.dart';
import '../../data/stations/stations_repository_factory.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  late final Future<List<Station>> _stationsFuture;
  List<Station> _stations = const [];

  @override
  void initState() {
    super.initState();
    final repo = buildStationsRepository();
    _stationsFuture = repo.fetchStations();
    _stationsFuture.then((list) {
      if (!mounted) return;
      setState(() => _stations = list);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: savedStationIds, // ✅ ValueNotifier<Set<String>>
      builder: (context, ids, _) {
        final mySavedStations =
            _stations.where((s) => ids.contains(s.id)).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Saved Stations',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            automaticallyImplyLeading: false,
          ),
          backgroundColor: Colors.white,

          // ❌ ΜΗΝ βάζεις bottomNavigationBar εδώ (το βάζει ο TabsScaffold)
          body: FutureBuilder<List<Station>>(
            future: _stationsFuture,
            builder: (context, snapshot) {
              final list = snapshot.data ?? mySavedStations;
              final saved = list.where((s) => ids.contains(s.id)).toList();

              if (saved.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.bookmark_border,
                        size: 60,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "No saved stations yet",
                        style:
                            TextStyle(fontSize: 16, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: saved.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final station = saved[index];

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F5F5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.ev_station,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                station.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                station.address,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.bookmark,
                            color: Colors.black,
                          ),
                          onPressed: () {
                            // ✅ update ValueNotifier safely
                            final next = {...savedStationIds.value};
                            next.remove(station.id);
                            savedStationIds.value = next;

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Removed from saved"),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
