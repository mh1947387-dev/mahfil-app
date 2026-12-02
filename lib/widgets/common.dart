import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../screens/auth_screens.dart';
import '../services/mahfil_repository.dart';
import '../strings.dart';
import '../utils/bn_format.dart';

const brandGreen = Color(0xFF0B7A3E);
const expiredRed = Color(0xFFD32F2F);

Future<void> openDirections(BuildContext context, Mahfil m) async {
  final ok = await launchUrl(m.directionsUri,
      mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showSnack(context, S.genericError);
  }
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Banner image with a placeholder while loading / when missing.
class BannerImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  const BannerImage({super.key, this.url, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: brandGreen.withValues(alpha: 0.08),
      alignment: Alignment.center,
      child: const Icon(Icons.mosque_outlined, color: brandGreen, size: 36),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return Image.network(
      url!,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder,
    );
  }
}

/// District dropdown used on Home, Search and Admin.
class DistrictDropdown extends StatelessWidget {
  final List<District> districts;
  final int? value;
  final ValueChanged<int?> onChanged;
  final bool dense;
  final String allLabel;

  const DistrictDropdown({
    super.key,
    required this.districts,
    required this.value,
    required this.onChanged,
    this.dense = false,
    this.allLabel = S.allDistricts,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButton<int?>(
      value: value,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      icon: const Icon(Icons.keyboard_arrow_down),
      items: [
        DropdownMenuItem<int?>(value: null, child: Text(allLabel)),
        for (final d in districts)
          DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
      ],
      onChanged: onChanged,
    );
  }
}

/// One listing card (Home, Search, My mahfils).
/// Banner on the left; name, place, district, date, time, Direction on the right.
class MahfilCard extends StatelessWidget {
  final Mahfil mahfil;
  final VoidCallback onTap;
  final Widget? trailing;

  const MahfilCard({
    super.key,
    required this.mahfil,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final m = mahfil;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 112,
              child: BannerImage(url: m.bannerUrl),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    _line(Icons.place_outlined, m.placeName, small),
                    _line(Icons.map_outlined, m.districtName, small),
                    if (m.isExpired)
                      _line(Icons.event_busy, S.expired,
                          small?.copyWith(
                              color: expiredRed, fontWeight: FontWeight.bold),
                          iconColor: expiredRed)
                    else
                      _line(Icons.event, formatDateLabel(m), small),
                    _line(Icons.schedule, formatTimeLabel(m), small),
                    Row(
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => openDirections(context, m),
                          icon: const Icon(Icons.directions, size: 18),
                          label: const Text(S.direction),
                        ),
                        const Spacer(),
                        if (trailing != null) trailing!,
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text, TextStyle? style,
      {Color? iconColor}) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: iconColor ?? Colors.black54),
          const SizedBox(width: 4),
          Expanded(
            child: Text(text,
                style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

/// Shown where a page needs login (e.g. "Amar mahfil" when logged out).
class LoginNeeded extends StatelessWidget {
  const LoginNeeded({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: brandGreen),
            const SizedBox(height: 12),
            const Text(S.loginRequired, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LoginScreen())),
              child: const Text(S.login),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loads a list of mahfils and reloads whenever data changes anywhere.
class MahfilListView extends StatefulWidget {
  final Future<List<Mahfil>> Function() load;
  final void Function(Mahfil) onTap;
  final Widget Function(Mahfil)? trailingBuilder;
  final Widget? header;

  /// Change this value (e.g. a string of the current filters) to reload.
  final Object? filterKey;

  const MahfilListView({
    super.key,
    required this.load,
    this.filterKey,
    required this.onTap,
    this.trailingBuilder,
    this.header,
  });

  @override
  State<MahfilListView> createState() => MahfilListViewState();
}

class MahfilListViewState extends State<MahfilListView> {
  late Future<List<Mahfil>> _future;
  final _repo = MahfilRepository.instance;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
    _repo.changes.addListener(reload);
  }

  @override
  void didUpdateWidget(covariant MahfilListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterKey != widget.filterKey) reload();
  }

  @override
  void dispose() {
    _repo.changes.removeListener(reload);
    super.dispose();
  }

  void reload() {
    if (!mounted) return;
    setState(() => _future = widget.load());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Mahfil>>(
      future: _future,
      builder: (context, snap) {
        final List<Widget> children;
        if (snap.connectionState != ConnectionState.done) {
          children = [
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
          ];
        } else if (snap.hasError) {
          children = [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Text(S.loadError, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: reload, child: const Text(S.retry)),
                ],
              ),
            ),
          ];
        } else if (snap.data!.isEmpty) {
          children = [
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: Text(S.noMahfil)),
            ),
          ];
        } else {
          children = [
            for (final m in snap.data!)
              MahfilCard(
                mahfil: m,
                onTap: () => widget.onTap(m),
                trailing: widget.trailingBuilder?.call(m),
              ),
            const SizedBox(height: 24),
          ];
        }
        return RefreshIndicator(
          onRefresh: () async {
            reload();
            await _future.catchError((_) => <Mahfil>[]);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (widget.header != null) widget.header!,
              ...children,
            ],
          ),
        );
      },
    );
  }
}

String formatDateLabel(Mahfil m) => formatDate(m.date, withWeekday: true);
String formatTimeLabel(Mahfil m) => formatTime(m.startTime);
