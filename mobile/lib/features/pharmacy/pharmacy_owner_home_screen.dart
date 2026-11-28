import 'package:flutter/material.dart';
import '../../shared/theme/app_colors.dart';
import 'nearby_pharmacies_screen.dart';

class PharmacyOwnerHomeScreen extends StatelessWidget {
  const PharmacyOwnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('ফার্মেসি হোম / Pharmacy home')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.local_pharmacy_outlined,
                      color: AppColors.primary, size: 36),
                  SizedBox(height: 12),
                  Text(
                    'ফার্মেসি মালিকের ড্যাশবোর্ড / Pharmacy owner dashboard',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text('Sample data · DEMO'),
                  Text(
                    'এই প্রোটোটাইপে কোনো ব্যক্তিগত ফার্মেসি অ্যাকাউন্ট যুক্ত নেই।',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('স্টক তালিকা / Browse stock'),
              subtitle: const Text(
                'নমুনা ফার্মেসির তালিকা ও স্টক দেখুন',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NearbyPharmaciesScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'BUBT capstone prototype',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
