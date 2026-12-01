import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/official_visit_provider.dart';
import '../../utils/app_colors.dart';

class OfficialVisitHistoryScreen extends StatelessWidget {
  const OfficialVisitHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final token = context.read<AuthProvider>().authToken;
    return ChangeNotifierProvider(
      create: (_) => OfficialVisitProvider(authToken: token)..loadHistory(),
      child: const _OfficialVisitHistoryView(),
    );
  }
}

class _OfficialVisitHistoryView extends StatelessWidget {
  const _OfficialVisitHistoryView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfficialVisitProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF4F5F7),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Visit history', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            SizedBox(height: 2),
            Text('Your official visit applications', style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: IconButton.filledTonal(
              tooltip: 'Refresh history',
              onPressed: provider.isLoading ? null : provider.loadHistory,
              style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ],
      ),
      body: _body(context, provider),
    );
  }

  Widget _body(BuildContext context, OfficialVisitProvider provider) {
    if (provider.isLoading && provider.history.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (provider.error != null && provider.history.isEmpty) {
      return _MessageState(icon: Icons.cloud_off_rounded, title: 'Couldn’t load history', message: provider.error!, action: 'Try again', onPressed: provider.loadHistory);
    }
    if (provider.history.isEmpty) {
      return _MessageState(icon: Icons.event_note_rounded, title: 'No visits yet', message: 'Your official visit applications will appear here.', action: 'Refresh', onPressed: provider.loadHistory);
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: provider.loadHistory,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _HistorySummary(count: provider.history.length),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Text('RECENT VISITS', style: TextStyle(fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                    const Spacer(),
                    if (provider.isLoading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  ],
                ),
                const SizedBox(height: 12),
                ...provider.history.map((record) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _VisitCard(record: record, onTap: () => _showDetails(context, provider, record)),
                )),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showDetails(BuildContext context, OfficialVisitProvider provider, Map<String, dynamic> record) async {
    final future = provider.loadDetails(_text(record, 'id'));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.84,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(color: Color(0xFFF7F7F8), borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          child: FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _MessageState(icon: Icons.error_outline_rounded, title: 'Details unavailable', message: snapshot.error.toString(), action: 'Close', onPressed: () => Navigator.pop(sheetContext));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator(color: AppColors.primary));
              }
              final data = snapshot.data!['data'];
              final details = data is List && data.isNotEmpty && data.first is Map
                  ? Map<String, dynamic>.from(data.first as Map)
                  : Map<String, dynamic>.from(record);
              return _VisitDetails(record: details, scrollController: scrollController);
            },
          ),
        ),
      ),
    );
  }

  static String _text(Map<String, dynamic> record, String key, {String fallback = ''}) {
    final value = record[key]?.toString().trim() ?? '';
    return value.isEmpty || value.toLowerCase() == 'null' ? fallback : value;
  }
}

class _HistorySummary extends StatelessWidget {
  const _HistorySummary({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(colors: [Color(0xFF861B20), Color(0xFFC62828), Color(0xFFE34C45)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: .22), blurRadius: 24, offset: const Offset(0, 11))],
    ),
    child: Stack(
      children: [
        Positioned(right: -45, top: -58, child: Container(width: 160, height: 160, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .09), width: 25)))),
        Row(
          children: [
            Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(17)), child: const Icon(Icons.business_center_rounded, color: Colors.white, size: 25)),
            const SizedBox(width: 15),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$count ${count == 1 ? 'visit' : 'visits'} submitted', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)), const SizedBox(height: 4), Text('Official visit applications', style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 12))])),
            const Icon(Icons.arrow_outward_rounded, color: Colors.white70, size: 19),
          ],
        ),
      ],
    ),
  );
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.record, required this.onTap});
  final Map<String, dynamic> record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reason = _text('reason', fallback: 'Official visit');
    final status = _text('status', fallback: 'Pending');
    final date = _text('date', fallback: 'Date unavailable');
    final detail = _text('visit_detail', fallback: 'No visit detail provided');
    final checkIn = _text('check_in_time');
    final checkOut = _text('checkout_time');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFE9EAED)), boxShadow: [BoxShadow(color: const Color(0xFF17212D).withValues(alpha: .035), blurRadius: 16, offset: const Offset(0, 5))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFFFF0EE), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.route_rounded, color: AppColors.primary, size: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            date,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _StatusPill(status: status),
            ]),
            const SizedBox(height: 15),
            Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.45, fontSize: 12, color: Color(0xFF65717C))),
            if (checkIn.isNotEmpty || checkOut.isNotEmpty) ...[
              const SizedBox(height: 15),
              Container(height: 1, color: const Color(0xFFF0F1F2)),
              const SizedBox(height: 12),
              Row(children: [if (checkIn.isNotEmpty) _TimeLabel(icon: Icons.login_rounded, label: 'IN', time: checkIn), if (checkIn.isNotEmpty && checkOut.isNotEmpty) const SizedBox(width: 20), if (checkOut.isNotEmpty) _TimeLabel(icon: Icons.logout_rounded, label: 'OUT', time: checkOut), const Spacer(), const Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 17)]),
            ] else ...[
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerRight, child: Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 17)),
            ],
          ]),
        ),
      ),
    );
  }

  String _text(String key, {String fallback = ''}) {
    final value = record[key]?.toString().trim() ?? '';
    return value.isEmpty || value.toLowerCase() == 'null' ? fallback : value;
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({required this.icon, required this.label, required this.time});
  final IconData icon;
  final String label;
  final String time;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: AppColors.textSecondary), const SizedBox(width: 5), Text('$label  $time', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w700))]);
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final value = status.toLowerCase();
    final Color color = value.contains('approv') || value.contains('accept')
        ? AppColors.success
        : value.contains('reject') || value.contains('declin')
            ? AppColors.danger
            : const Color(0xFFB17A19);
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(30)), child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 6), Text(status, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800))]));
  }
}

class _VisitDetails extends StatelessWidget {
  const _VisitDetails({required this.record, required this.scrollController});
  final Map<String, dynamic> record;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final attachment = _text('attachment');
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
          sliver: SliverList(delegate: SliverChildListDelegate([
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFD5D7DA), borderRadius: BorderRadius.circular(5)))),
            const SizedBox(height: 22),
            Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('VISIT APPLICATION', style: TextStyle(fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: AppColors.textSecondary)), const SizedBox(height: 6), Text(_text('reason', fallback: 'Official visit'), style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.textPrimary))])), _StatusPill(status: _text('status', fallback: 'Pending'))]),
            const SizedBox(height: 20),
            _DetailPanel(children: [
              _DetailRow(icon: Icons.calendar_month_rounded, label: 'Visit date', value: _text('date', fallback: '—')),
              _DetailRow(icon: Icons.login_rounded, label: 'Check in', value: _text('check_in_time', fallback: '—')),
              _DetailRow(icon: Icons.logout_rounded, label: 'Check out', value: _text('checkout_time', fallback: '—'), isLast: true),
            ]),
            const SizedBox(height: 14),
            _DetailPanel(children: [
              const Padding(padding: EdgeInsets.fromLTRB(15, 14, 15, 5), child: Text('VISIT DETAILS', style: TextStyle(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: AppColors.textSecondary))),
              Padding(padding: const EdgeInsets.fromLTRB(15, 3, 15, 15), child: Text(_text('visit_detail', fallback: 'No additional details'), style: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.textPrimary))),
            ]),
            const SizedBox(height: 14),
            _DetailPanel(children: [
              _DetailRow(icon: Icons.place_outlined, label: 'Address', value: _text('address', fallback: '—')),
              _DetailRow(icon: Icons.my_location_rounded, label: 'Coordinates', value: _coordinates, isLast: true),
            ]),
            if (attachment.isNotEmpty) ...[
              const SizedBox(height: 18),
              SizedBox(height: 54, child: FilledButton.icon(onPressed: () => _showAttachment(context, attachment), style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), icon: const Icon(Icons.attach_file_rounded), label: const Text('View supporting document', style: TextStyle(fontWeight: FontWeight.w700)))),
            ],
          ])),
        ),
      ],
    );
  }

  String get _coordinates {
    final latitude = _text('latitude');
    final longitude = _text('longitude');
    if (latitude.isEmpty && longitude.isEmpty) return '—';
    return '$latitude, $longitude';
  }

  String _text(String key, {String fallback = ''}) {
    final value = record[key]?.toString().trim() ?? '';
    return value.isEmpty || value.toLowerCase() == 'null' ? fallback : value;
  }

  Future<void> _showAttachment(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme)) return;
    await showDialog<void>(context: context, builder: (context) => Dialog(backgroundColor: Colors.transparent, insetPadding: const EdgeInsets.all(18), child: ClipRRect(borderRadius: BorderRadius.circular(22), child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Container(color: Colors.white, padding: const EdgeInsets.all(24), child: const Text('Could not load the attachment.')))))));
  }
}

class _DetailPanel extends StatelessWidget {
  const _DetailPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE9EAED))), child: Column(children: children));
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.label, required this.value, this.isLast = false});
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
    child: Column(children: [Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: const Color(0xFFFFF0EE), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: AppColors.primary, size: 17)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600)), const SizedBox(height: 4), Text(value, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w700, height: 1.35))]))]), if (!isLast) const Padding(padding: EdgeInsets.only(top: 12), child: Divider(height: 1, color: Color(0xFFF0F1F2)))]),
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.icon, required this.title, required this.message, required this.action, required this.onPressed});
  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Container(width: 70, height: 70, decoration: BoxDecoration(color: const Color(0xFFFFEFED), borderRadius: BorderRadius.circular(23)), child: Icon(icon, color: AppColors.primary, size: 32)), const SizedBox(height: 18), Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary)), const SizedBox(height: 7), Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.45, color: AppColors.textSecondary)), const SizedBox(height: 18), FilledButton(onPressed: onPressed, style: FilledButton.styleFrom(backgroundColor: AppColors.primary), child: Text(action))])));
}
