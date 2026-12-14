import 'package:flutter/material.dart';

import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';

class GenericAlternativesSection extends StatelessWidget {
  final MedicineModel selectedMedicine;
  final List<MedicineAlternativeModel> alternatives;
  final bool emphasize;
  final Future<void> Function(AlternativePharmacyModel pharmacy) onViewPharmacy;

  const GenericAlternativesSection({
    super.key,
    required this.selectedMedicine,
    required this.alternatives,
    required this.emphasize,
    required this.onViewPharmacy,
  });

  String _bengaliDigits(String value) {
    const digits = '০১২৩৪৫৬৭৮৯';
    return value.replaceAllMapped(
      RegExp(r'\d'),
      (match) => digits[int.parse(match.group(0)!)],
    );
  }

  String _priceComparison(double? alternativePrice) {
    final selectedPrice = selectedMedicine.mrp;
    if (selectedPrice == null || alternativePrice == null) {
      return 'দাম তুলনা নেই / Price comparison unavailable';
    }

    final difference = selectedPrice - alternativePrice;
    if (difference > 0) {
      return '৳${_bengaliDigits(difference.toStringAsFixed(2))} কম / cheaper';
    }
    if (difference == 0) return 'একই দাম / Same price';
    return '৳${_bengaliDigits((-difference).toStringAsFixed(2))} বেশি / more expensive';
  }

  String _stockLabel(String status) {
    switch (status) {
      case 'in_stock':
        return 'স্টকে আছে / In Stock';
      case 'low_stock':
        return 'কম মজুত / Low Stock';
      case 'out_of_stock':
        return 'মজুত নেই / Out of Stock';
      default:
        return 'অজানা / Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.successLight,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.success),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'একই জেনেরিকের বিকল্প ওষুধ / Generic Alternatives',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (emphasize)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'বিকল্প ওষুধ উপলব্ধ / Smart Generic Substitutes',
                  style: TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (alternatives.isEmpty)
              const Text(
                'একই জেনেরিক ও dosage form-এর বিকল্প পাওয়া যায়নি। '
                'No exact generic-and-form match found.',
              )
            else
              for (final alternative in alternatives)
                _alternativeCard(alternative),
            const SizedBox(height: 6),
            const Text(
              'নমুনা ডেটা। এটি চিকিৎসকের পরামর্শ নয়; '
              'ওষুধ পরিবর্তনের আগে চিকিৎসক বা ফার্মাসিস্টের সঙ্গে কথা বলুন।',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _alternativeCard(MedicineAlternativeModel alternative) {
    final medicine = alternative.medicine;
    final pharmacies = alternative.pharmacyAvailability;
    final available = pharmacies
        .where((pharmacy) => pharmacy.stockStatus == 'in_stock')
        .toList();
    final shownPharmacies =
        (available.isEmpty ? pharmacies : available).take(2).toList();

    return Card(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              medicine.brandName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(medicine.manufacturer ?? 'Manufacturer unavailable'),
            if (medicine.mrp != null)
              Text(
                '৳${_bengaliDigits(medicine.mrp!.toStringAsFixed(2))} · '
                '${_priceComparison(medicine.mrp)}',
                style: const TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (shownPharmacies.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'কাছাকাছি স্টক তথ্য নেই / No nearby stock information',
                ),
              )
            else
              for (final pharmacy in shownPharmacies)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${pharmacy.pharmacyName} · '
                          '${_stockLabel(pharmacy.stockStatus)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: pharmacy.stockStatus == 'in_stock'
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => onViewPharmacy(pharmacy),
                        child: const Text('ফার্মেসি দেখুন / View'),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
