import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../services/auth_controller.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';
import '../widgets/common.dart';
import 'mahfil_form_screen.dart';

class MahfilDetailScreen extends StatefulWidget {
  final String mahfilId;

  /// Shown immediately while the latest copy loads.
  final Mahfil? initial;

  const MahfilDetailScreen({super.key, required this.mahfilId, this.initial});

  @override
  State<MahfilDetailScreen> createState() => _MahfilDetailScreenState();
}

class _MahfilDetailScreenState extends State<MahfilDetailScreen> {
  final _repo = MahfilRepository.instance;
  Mahfil? _m;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _m = widget.initial;
    _load();
    _repo.changes.addListener(_load);
  }

  @override
  void dispose() {
    _repo.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await _repo.get(widget.mahfilId);
      if (!mounted) return;
      setState(() {
        _m = m;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _share(Mahfil m) => Share.share(m.shareText, subject: m.title);

  Future<void> _edit(Mahfil m) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MahfilFormScreen(existing: m)));

  void _viewBanner(String url) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: BannerImage(url: url, fit: BoxFit.contain),
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final m = _m;

    if (m == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : const Text(S.notFound),
        ),
      );
    }

    // Edit button only for the creator and for admins (the database
    // enforces the same rule).
    final canEdit =
        auth.isLoggedIn && (auth.userId == m.createdBy || auth.isAdmin);
    final pin = LatLng(m.latitude, m.longitude);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(m.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: S.share,
            icon: const Icon(Icons.share),
            onPressed: () => _share(m),
          ),
          if (canEdit)
            IconButton(
              tooltip: S.edit,
              icon: const Icon(Icons.edit),
              onPressed: () => _edit(m),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Big banner so the speaker's name is easy to read. Tap to zoom.
          GestureDetector(
            onTap: m.bannerUrl == null ? null : () => _viewBanner(m.bannerUrl!),
            child: Container(
              color: Colors.black,
              constraints: BoxConstraints(
                minHeight: 200,
                maxHeight: MediaQuery.of(context).size.height * 0.6,
              ),
              width: double.infinity,
              child: BannerImage(url: m.bannerUrl, fit: BoxFit.contain),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(m.title,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ),
          _info(
            Icons.event,
            S.date,
            m.isExpired
                ? '${formatDate(m.date, withWeekday: true)}  •  ${S.expired}'
                : formatDate(m.date, withWeekday: true),
            color: m.isExpired ? expiredRed : null,
          ),
          _info(Icons.schedule, S.time, formatTime(m.startTime)),
          _info(Icons.place, S.place, m.placeName),
          _info(Icons.map, S.district, m.districtName),
          const SizedBox(height: 12),
          // Map pin
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 220,
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(target: pin, zoom: 15),
                  markers: {
                    Marker(
                      markerId: const MarkerId('mahfil'),
                      position: pin,
                      infoWindow: InfoWindow(title: m.placeName),
                    ),
                  },
                  liteModeEnabled: true, // Android: static, light map
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  mapToolbarEnabled: false,
                  onTap: (_) => openDirections(context, m),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: brandGreen,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: () => openDirections(context, m),
                    icon: const Icon(Icons.directions),
                    label: const Text(S.direction),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50)),
                    onPressed: () => _share(m),
                    icon: const Icon(Icons.share),
                    label: const Text(S.share),
                  ),
                ),
              ],
            ),
          ),
          if (canEdit)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => _edit(m),
                icon: const Icon(Icons.edit),
                label: const Text(S.edit),
              ),
            ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value, {Color? color}) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color ?? brandGreen),
      title: Text(label, style: const TextStyle(color: Colors.black54)),
      subtitle: Text(
        value,
        style: TextStyle(
          fontSize: 16,
          color: color ?? Colors.black87,
          fontWeight: color != null ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}
