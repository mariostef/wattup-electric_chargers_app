import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  void _back(BuildContext context) {
    final router = GoRouter.of(context);

    // ✅ πιο αξιόπιστο από Navigator.canPop() όταν χρησιμοποιείς go_router
    if (router.canPop()) {
      router.pop();
    } else {
      router.go('/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Help / FAQ',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => _back(context),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: const [
            _FaqItem(
              q: 'How do I find a station?',
              a: 'Open the Map tab and tap the markers. Use Filters to refine results.',
            ),
            _FaqItem(
              q: 'How do I save a station?',
              a: 'Open a station sheet and tap the bookmark icon.',
            ),
            _FaqItem(
              q: 'How do I view my history?',
              a: 'Go to History from the bottom navigation or Profile.',
            ),
          ],
        ),
      ),
    );
  }
}

class _FaqItem extends StatelessWidget {
  final String q;
  final String a;

  const _FaqItem({required this.q, required this.a});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(q, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(a, style: const TextStyle(color: Colors.black54, height: 1.35)),
        ],
      ),
    );
  }
}
