import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  void _goNext(BuildContext context) {
    context.go('/map');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const SizedBox(height: 26),

                  Container(
                    width: 92,
                    height: 92,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEDEDED),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.bolt, size: 44, color: Colors.black87),
                    ),
                  ),

                  const SizedBox(height: 18),

                  const Text(
                    'Welcome to Wattup',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Sign in to find chargers, book slots, and track your charging history.',
                    style: TextStyle(
                      color: Colors.black54,
                      height: 1.4,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 28),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDEDED),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        // ✅ Sign in -> πάει σε κλασική σελίδα email/password
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            onPressed: () => context.push('/sign-in'),
                            child: const Text('Sign in'),
                          ),
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: const [
                            Expanded(
                              child: Divider(color: Colors.black26, height: 1),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'or',
                                style: TextStyle(color: Colors.black54),
                              ),
                            ),
                            Expanded(
                              child: Divider(color: Colors.black26, height: 1),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Google (mock) -> πάει κατευθείαν /location
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => _goNext(context),
                            icon: const Icon(Icons.g_mobiledata, size: 28),
                            label: const Text('Continue with Google'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),

                        // Apple (mock) -> πάει κατευθείαν /location
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () => _goNext(context),
                            icon: const Icon(Icons.apple, size: 20),
                            label: const Text('Continue with Apple'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // ✅ Create Account -> κλασική create account σελίδα
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => context.push('/create-account'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                            child: const Text(
                              'Create Account',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
