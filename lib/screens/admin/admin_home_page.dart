import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'add_event_page.dart';
import 'event_list_page.dart';

class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F8),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('SeminarAttend - Admin'),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.event_available,
                  size: 76,
                  color: primaryColor,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Selamat Datang, Admin!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Kelola acara seminar dan workshop '
                      'melalui aplikasi SeminarAttend.',
                  textAlign: TextAlign.center,
                ),


              const SizedBox(height: 24),

              FilledButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddEventPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('Tambah Acara'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                ),
              ),

                const SizedBox(height: 12),

                FilledButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const EventListPage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.event_note),
                  label: const Text('Daftar Acara'),
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                  ),
                ),

              ],
            ),
          ),
        ),
      ),
    );
  }
}
