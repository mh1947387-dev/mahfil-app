import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/models.dart';
import '../services/auth_controller.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';
import '../widgets/common.dart';

/// One-screen form, top to bottom:
/// banner, name, district, place, date, time, map pin, publish button.
/// Used for adding, for the owner's edit (banner/date/time only) and for
/// the admin's edit (every field).
class MahfilFormScreen extends StatefulWidget {
  final Mahfil? existing;
  const MahfilFormScreen({super.key, this.existing});

  @override
  State<MahfilFormScreen> createState() => _MahfilFormScreenState();
}

class _MahfilFormScreenState extends State<MahfilFormScreen> {
  final _repo = MahfilRepository.instance;
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _place = TextEditingController();

  List<District> _districts = const [];
  int? _districtId;
  DateTime? _date;
  TimeOfDay? _time;
  LatLng? _pin;

  Uint8List? _newBannerBytes;
  String? _newBannerName;
  String? _existingBannerUrl;

  GoogleMapController? _map;
  bool _busy = false;
  bool _locating = false;
  bool _triedSubmit = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    if (m != null) {
      _title.text = m.title;
      _place.text = m.placeName;
      _districtId = m.districtId;
      _date = m.date;
      _time = m.startTime;
      _pin = LatLng(m.latitude, m.longitude);
      _existingBannerUrl = m.bannerUrl;
    }
    _repo.districts().then((d) {
      if (mounted) setState(() => _districts = d);
    }).catchError((_) {
      if (mounted) showSnack(context, S.loadError);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _map?.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- pickers

  Future<void> _pickBanner() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _newBannerBytes = bytes;
      _newBannerName = file.name;
    });
  }

  Future<void> _pickDate() async {
    final now = today();
    final initial = _date ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _isEdit && initial.isBefore(now) ? initial : now,
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 19, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  void _setPin(LatLng p, {bool moveCamera = false}) {
    setState(() => _pin = p);
    if (moveCamera) {
      _map?.animateCamera(CameraUpdate.newLatLngZoom(p, 16));
    }
  }

  /// "Ami ekhon mahfil-er jaygay achi"
  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) showSnack(context, S.locationOff);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) showSnack(context, S.locationDenied);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      _setPin(LatLng(pos.latitude, pos.longitude), moveCamera: true);
    } catch (_) {
      if (mounted) showSnack(context, S.genericError);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  // ---------------------------------------------------------------- submit

  String? _missing({required bool fullEdit}) {
    if (_newBannerBytes == null && _existingBannerUrl == null) {
      return S.needBanner;
    }
    if (fullEdit && _districtId == null) return S.needDistrict;
    if (_date == null) return S.needDate;
    if (_time == null) return S.needTime;
    if (fullEdit && _pin == null) return S.needPin;
    return null;
  }

  Future<void> _submit({required bool fullEdit}) async {
    setState(() => _triedSubmit = true);
    final formOk = _form.currentState!.validate();
    final missing = _missing(fullEdit: fullEdit);
    if (!formOk || missing != null) {
      if (missing != null) showSnack(context, missing);
      return;
    }

    setState(() => _busy = true);
    String? uploadedUrl;
    try {
      if (_newBannerBytes != null) {
        uploadedUrl = await _repo.uploadBanner(
            _newBannerBytes!, _newBannerName ?? 'banner.jpg');
      }

      if (!_isEdit) {
        final id = await _repo.create(
          districtId: _districtId!,
          title: _title.text,
          placeName: _place.text,
          latitude: _pin!.latitude,
          longitude: _pin!.longitude,
          date: _date!,
          startTime: _time!,
          bannerUrl: uploadedUrl!,
        );
        debugPrint('Created mahfil $id');
        if (!mounted) return;
        showSnack(context, S.published);
      } else {
        final m = widget.existing!;
        final fields = <String, dynamic>{
          'mahfil_date': ymd(_date!),
          'start_time': hms(_time!),
          if (uploadedUrl != null) 'banner_url': uploadedUrl,
          if (fullEdit) ...{
            'title': _title.text.trim(),
            'place_name': _place.text.trim(),
            'district_id': _districtId,
            'latitude': _pin!.latitude,
            'longitude': _pin!.longitude,
          },
        };
        await _repo.update(m.id, fields);
        if (uploadedUrl != null) {
          await _repo.deleteBanner(m.bannerUrl);
        }
        if (!mounted) return;
        showSnack(context, S.saved);
      }
      Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (uploadedUrl != null) await _repo.deleteBanner(uploadedUrl);
      if (mounted) showSnack(context, e.message);
    } on StorageException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (e) {
      if (uploadedUrl != null) await _repo.deleteBanner(uploadedUrl);
      if (mounted) showSnack(context, S.genericError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    // Owner editing their own mahfil may change banner, date and time only.
    // Admin (and anyone adding a new mahfil) gets every field.
    final fullEdit = !_isEdit || auth.isAdmin;

    if (!auth.isLoggedIn) {
      return Scaffold(appBar: AppBar(), body: const LoginNeeded());
    }

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? S.editTitle : S.addTitle)),
      body: Form(
        key: _form,
        autovalidateMode: _triedSubmit
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!fullEdit)
              Card(
                color: Colors.amber.shade50,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(S.ownerEditNote),
                ),
              ),

            // 1. Banner
            _bannerPicker(),
            const SizedBox(height: 16),

            // 2. Name
            TextFormField(
              controller: _title,
              enabled: fullEdit,
              decoration: const InputDecoration(
                labelText: S.mahfilName,
                border: OutlineInputBorder(),
              ),
              maxLength: 200,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? S.required : null,
            ),
            const SizedBox(height: 8),

            // 3. District
            DropdownButtonFormField<int>(
              key: ValueKey('district-${_districts.length}'),
              initialValue: _districtId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: S.chooseDistrict,
                border: OutlineInputBorder(),
              ),
              items: [
                for (final d in _districts)
                  DropdownMenuItem(value: d.id, child: Text(d.name)),
              ],
              onChanged:
                  fullEdit ? (v) => setState(() => _districtId = v) : null,
              validator: (v) => v == null ? S.needDistrict : null,
            ),
            const SizedBox(height: 16),

            // 4. Place name
            TextFormField(
              controller: _place,
              enabled: fullEdit,
              decoration: const InputDecoration(
                labelText: S.placeName,
                border: OutlineInputBorder(),
              ),
              maxLength: 200,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? S.required : null,
            ),
            const SizedBox(height: 8),

            // 5. Date & 6. Time
            Row(
              children: [
                Expanded(
                  child: _pickerBox(
                    icon: Icons.calendar_month,
                    label: _date == null ? S.chooseDate : formatDate(_date!),
                    empty: _date == null,
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _pickerBox(
                    icon: Icons.access_time,
                    label: _time == null ? S.chooseTime : formatTime(_time!),
                    empty: _time == null,
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 7. Map pin
            Text(S.mapHint, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            _mapPicker(fullEdit),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: (!fullEdit || _locating) ? null : _useMyLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: Text(_locating ? S.gettingLocation : S.useMyLocation),
            ),
            const SizedBox(height: 24),

            // 8. Publish
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: brandGreen,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _busy ? null : () => _submit(fullEdit: fullEdit),
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(_isEdit ? S.saveChanges : S.publish,
                      style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _bannerPicker() {
    final hasImage = _newBannerBytes != null || _existingBannerUrl != null;
    final missing =
        _triedSubmit && !hasImage; // highlight in red after a failed submit
    return InkWell(
      onTap: _pickBanner,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 220,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: missing ? expiredRed : Colors.black26, width: 1.5),
          color: Colors.black12,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_newBannerBytes != null)
              Image.memory(_newBannerBytes!, fit: BoxFit.contain)
            else if (_existingBannerUrl != null)
              BannerImage(url: _existingBannerUrl, fit: BoxFit.contain)
            else
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_photo_alternate_outlined,
                        size: 48, color: brandGreen),
                    SizedBox(height: 8),
                    Text(S.pickBanner),
                  ],
                ),
              ),
            if (hasImage)
              Positioned(
                right: 8,
                bottom: 8,
                child: FilledButton.tonalIcon(
                  onPressed: _pickBanner,
                  icon: const Icon(Icons.photo_library),
                  label: const Text(S.changeBanner),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pickerBox({
    required IconData icon,
    required String label,
    required bool empty,
    required VoidCallback onTap,
  }) {
    final error = _triedSubmit && empty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          enabledBorder: error
              ? const OutlineInputBorder(
                  borderSide: BorderSide(color: expiredRed))
              : null,
          prefixIcon: Icon(icon),
        ),
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: empty ? Colors.black54 : Colors.black87)),
      ),
    );
  }

  Widget _mapPicker(bool editable) {
    final start = _pin ?? const LatLng(AppConfig.defaultLat, AppConfig.defaultLng);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 280,
        child: GoogleMap(
          initialCameraPosition:
              CameraPosition(target: start, zoom: _pin == null ? 6.5 : 15),
          onMapCreated: (c) => _map = c,
          onTap: editable ? _setPin : null,
          markers: {
            if (_pin != null)
              Marker(
                markerId: const MarkerId('pin'),
                position: _pin!,
                draggable: editable,
                onDragEnd: editable ? _setPin : null,
              ),
          },
          myLocationButtonEnabled: false,
          zoomControlsEnabled: true,
          mapToolbarEnabled: false,
          // Let the map take finger gestures even though it sits in a list.
          gestureRecognizers: {
            Factory<OneSequenceGestureRecognizer>(
                () => EagerGestureRecognizer()),
          },
        ),
      ),
    );
  }
}
