import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  static const _demoName = 'Lena A.';
  static const _demoEmail = 'lena@example.com';
  static const _supportEmail = 'support@wattup.app';

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Coming soon')));
  }

  void _showContactSupport(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Contact support',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEDED),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.mail_outline),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _supportEmail,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: _supportEmail),
                        );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Support email copied'),
                            ),
                          );
                        }
                      },
                      child: const Text('Copy'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Send us an email and we’ll get back to you.',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _logout(BuildContext context) {
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
          children: [
            _AccountCard(
              name: _demoName,
              email: _demoEmail,
              onEdit: () => _showComingSoon(context),
            ),
            const SizedBox(height: 16),

            // ✅ Shortcuts: μόνο Statistics
            _SectionTitle(title: 'Shortcuts'),
            const SizedBox(height: 8),
            _ActionTile(
              icon: Icons.bar_chart,
              title: 'Statistics',
              onTap: () {
                // ✅ PUSH ώστε το back να δουλεύει και να γυρνάει εδώ
                context.push('/statistics');
              },
            ),
            _ActionTile(
              icon: Icons.calendar_today,
              title: 'My Booking',
              onTap: () => context.push('/my-bookings'),
            ),

            const SizedBox(height: 18),

            _SectionTitle(title: 'Help'),
            const SizedBox(height: 8),
            _ActionTile(
              icon: Icons.help_outline,
              title: 'Help / FAQ',
              onTap: () => context.go('/help'),
            ),
            _ActionTile(
              icon: Icons.support_agent,
              title: 'Contact support',
              onTap: () => _showContactSupport(context),
            ),

            const SizedBox(height: 18),

            _SectionTitle(title: 'Account'),
            const SizedBox(height: 8),
            _ActionTile(
              icon: Icons.logout,
              title: 'Log out',
              destructive: true,
              onTap: () => _logout(context),
            ),
            _ActionTile(
              icon: Icons.delete_outline,
              title: 'Delete account',
              destructive: true,
              onTap: () => _showComingSoon(context),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- UI parts ---------------- */

class _AccountCard extends StatelessWidget {
  final String name;
  final String email;
  final VoidCallback onEdit;

  const _AccountCard({
    required this.name,
    required this.email,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final initial = (name.trim().isNotEmpty)
        ? name.trim()[0].toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(email, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: onEdit,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: Colors.black, width: 1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Edit',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontWeight: FontWeight.w900,
        fontSize: 13,
        color: Colors.black87,
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool destructive;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? const Color(0xFF8A1A1A) : Colors.black87;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: color),
        title: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w700, color: color),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
