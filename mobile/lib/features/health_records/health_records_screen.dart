import 'package:flutter/material.dart';

class HealthRecordsScreen extends StatelessWidget {
  const HealthRecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Health Records',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF212121),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Add records — Coming in next version')),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildComingSoonBanner(),
            const SizedBox(height: 16),
            _buildRecordTypeGrid(context),
            const SizedBox(height: 16),
            _buildSampleRecords(),
            const SizedBox(height: 16),
            _buildPrivacyCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildComingSoonBanner() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F2FD),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Column(
          children: [
            Text('🏥', style: TextStyle(fontSize: 32)),
            SizedBox(height: 8),
            Text('Health Records Vault',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1565C0))),
            SizedBox(height: 4),
            Text(
              'Securely store your prescriptions, test reports, and medical history.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF1976D2)),
            ),
            SizedBox(height: 8),
            Text('Full feature coming in next release',
                style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF90CAF9),
                    fontStyle: FontStyle.italic)),
          ],
        ),
      );

  Widget _buildRecordTypeGrid(BuildContext context) {
    final types = [
      ('💊', 'Prescriptions', 'Store doctor prescriptions'),
      ('🧪', 'Lab Reports', 'Blood test, urine test results'),
      ('🩻', 'Imaging', 'X-ray, MRI, ultrasound'),
      ('💉', 'Vaccinations', 'Vaccine history and schedule'),
      ('📋', 'Consultations', 'Doctor visit notes'),
      ('❤️', 'Vitals', 'BP, sugar, weight history'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.6,
      children: types
          .map((type) => GestureDetector(
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text('${type.$1} ${type.$2} — Coming soon')),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6)
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(type.$1, style: const TextStyle(fontSize: 28)),
                      const SizedBox(height: 4),
                      Text(type.$2,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF212121))),
                      Text(type.$3,
                          style: const TextStyle(
                              fontSize: 10, color: Color(0xFF9E9E9E)),
                          textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildSampleRecords() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('Recent Records',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF212121))),
              SizedBox(width: 8),
              Text('(Sample Data)',
                  style: TextStyle(fontSize: 11, color: Color(0xFFBDBDBD))),
            ],
          ),
          const SizedBox(height: 10),
          _buildRecordItem('💊', 'নমুনা প্রেসক্রিপশন · Sample data',
              'নমুনা ওষুধ — ৫ দিন', '৩ দিন আগে', const Color(0xFFE3F2FD)),
          _buildRecordItem(
              '🧪',
              'CBC Blood Test Report',
              'Hemoglobin: 13.2, WBC: Normal',
              '2 weeks ago',
              const Color(0xFFE8F5E9)),
          _buildRecordItem('❤️', 'Blood Pressure Reading',
              '120/80 mmHg — Normal', '1 week ago', const Color(0xFFFFF8E1)),
        ],
      );

  Widget _buildRecordItem(String icon, String title, String subtitle,
          String time, Color bgColor) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03), blurRadius: 4)
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: bgColor, borderRadius: BorderRadius.circular(10)),
              child: Center(
                  child: Text(icon, style: const TextStyle(fontSize: 22))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF212121))),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF757575))),
                ],
              ),
            ),
            Text(time,
                style: const TextStyle(fontSize: 10, color: Color(0xFFBDBDBD))),
          ],
        ),
      );

  Widget _buildPrivacyCard() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFA5D6A7)),
        ),
        child: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFF2E7D32), size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('🔒 Privacy Protected',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2E7D32))),
                  Text(
                      'Your records are encrypted and never shared without your consent.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF388E3C))),
                ],
              ),
            ),
          ],
        ),
      );
}
