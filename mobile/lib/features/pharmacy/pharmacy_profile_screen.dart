import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/services/location_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyProfileScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final LocationService? locationService;

  const PharmacyProfileScreen({
    super.key,
    this.pharmacyService,
    this.locationService,
  });

  @override
  State<PharmacyProfileScreen> createState() => _PharmacyProfileScreenState();
}

class _PharmacyProfileScreenState extends State<PharmacyProfileScreen> {
  late final PharmacyService _pharmacy =
      widget.pharmacyService ?? PharmacyService();
  late final LocationService _location =
      widget.locationService ?? LocationService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _hoursController = TextEditingController();
  final _mapController = MapController();
  LatLng? _position;
  bool _mapReady = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  static const _sampleCenter = LatLng(23.7461, 90.3742);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _hoursController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _pharmacy.getOwnerProfile();
      if (!mounted) return;
      _nameController.text = profile['name']?.toString() ?? '';
      _addressController.text = profile['address']?.toString() ?? '';
      _phoneController.text = profile['phone']?.toString() ?? '';
      _hoursController.text = profile['opening_hours']?.toString() ?? '';
      final latitude = (profile['latitude'] as num?)?.toDouble();
      final longitude = (profile['longitude'] as num?)?.toDouble();
      setState(() {
        _position = latitude == null || longitude == null
            ? null
            : LatLng(latitude, longitude);
        _loading = false;
      });
      if (_mapReady && _position != null) {
        _mapController.move(_position!, 14);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _selectPosition(LatLng position) {
    setState(() => _position = position);
  }

  Future<void> _useCurrentLocation() async {
    try {
      final location = await _location.getUserLocation();
      if (!mounted) return;
      if (location.isSample) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'আসল অবস্থান পাওয়া যায়নি · Current location unavailable; nothing saved',
            ),
          ),
        );
        return;
      }
      final position = LatLng(location.latitude, location.longitude);
      _selectPosition(position);
      if (_mapReady) _mapController.move(position, 14);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('অবস্থান পাওয়া যায়নি · ${error.toString()}'),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final position = _position;
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('মানচিত্রে অবস্থান বাছুন · Select a map location'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _pharmacy.updateOwnerProfile(
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        phone: _phoneController.text.trim(),
        openingHours: _hoursController.text.trim(),
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ফার্মেসি প্রোফাইল সংরক্ষিত · Pharmacy profile saved'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ফার্মেসি প্রোফাইল / Pharmacy profile'),
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: false,
        onRetry: _load,
        emptyMessage: '',
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _nameController,
                decoration:
                    const InputDecoration(labelText: 'নাম / Pharmacy name'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                decoration:
                    const InputDecoration(labelText: 'ঠিকানা / Address'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'ফোন / Phone number'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _hoursController,
                decoration: const InputDecoration(
                  labelText: 'খোলার সময় / Opening hours',
                  hintText: 'e.g. 09:00-21:00',
                ),
                validator: _required,
              ),
              const SizedBox(height: 16),
              Text(
                'মানচিত্রে পিনে ট্যাপ করে অবস্থান বাছুন / Tap the map to set location',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 280,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _position ?? _sampleCenter,
                      initialZoom: _position == null ? 11 : 14,
                      onTap: (_, point) => _selectPosition(point),
                      onMapReady: () => _mapReady = true,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.healthbridge.bd',
                      ),
                      const RichAttributionWidget(
                        attributions: [
                          TextSourceAttribution('© OpenStreetMap contributors'),
                        ],
                      ),
                      if (_position != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _position!,
                              width: 44,
                              height: 44,
                              child: const Icon(
                                Icons.location_on,
                                color: AppColors.danger,
                                size: 38,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              if (_position != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '${_position!.latitude.toStringAsFixed(6)}, '
                    '${_position!.longitude.toStringAsFixed(6)}',
                  ),
                ),
              if (_position == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'নমুনা মানচিত্র কেন্দ্র, সংরক্ষিত নয় · '
                    'Sample map center only; not saved',
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _useCurrentLocation,
                icon: const Icon(Icons.my_location),
                label: const Text(
                    'বর্তমান অবস্থান ব্যবহার করুন / Use my current location'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('সংরক্ষণ / Save pharmacy profile'),
              ),
              const SizedBox(height: 12),
              const Center(child: Text('BUBT capstone prototype')),
            ],
          ),
        ),
      ),
    );
  }

  String? _required(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'তথ্য দিন / Required' : null;
}
