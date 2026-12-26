import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/app_state.dart';
import 'share_card.dart';
import 'share_service.dart';

class ShareSheet extends StatefulWidget {
  const ShareSheet({super.key});

  /// Show the share bottom sheet
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: const ShareSheet(),
    ),
  );

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  final _repaintKey = GlobalKey();
  bool _sharing = false;

  Future<void> _shareAsImage() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final state = context.read<AppState>();
      await ShareService.shareImage(
        context: context,
        state: state,
        repaintKey: _repaintKey,
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _shareAsText() async {
    Navigator.pop(context);
    await ShareService.shareText(context.read<AppState>());
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bg2,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(
        16, 12, 16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [

          // Handle bar
          Container(
            width: 44, height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2)),
          ),

          // Title
          const Row(children: [
            Text('📤', style: TextStyle(fontSize: 22)),
            SizedBox(width: 10),
            Text('مشاركة إحصائياتك',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold,
                color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: 16),

          // Preview card — also captured as screenshot
          RepaintBoundary(
            key: _repaintKey,
            child: ShareCard(state: state),
          ),
          const SizedBox(height: 20),

          // Action buttons
          Row(children: [
            Expanded(child: _ActionBtn(
              icon: '🖼️',
              label: 'مشاركة كصورة',
              primary: true,
              loading: _sharing,
              onTap: _shareAsImage,
            )),
            const SizedBox(width: 10),
            Expanded(child: _ActionBtn(
              icon: '📝',
              label: 'مشاركة كنص',
              primary: false,
              loading: false,
              onTap: _shareAsText,
            )),
          ]),
        ]),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String icon, label;
  final bool primary, loading;
  final VoidCallback onTap;
  const _ActionBtn({
    required this.icon, required this.label,
    required this.primary, required this.loading, required this.onTap,
  });
  @override
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: loading ? null : onTap,
    style: ElevatedButton.styleFrom(
      backgroundColor: primary ? AppColors.gold : AppColors.surface,
      foregroundColor: primary ? AppColors.bg  : AppColors.textPrimary,
      side: primary ? null : const BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.symmetric(vertical: 14),
      elevation: 0,
    ),
    child: loading
        ? const SizedBox(width: 20, height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.bg))
        : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(icon, style: const TextStyle(fontSize: 17)),
            const SizedBox(width: 7),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
  );
}
