import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/services/firebase_sync_service.dart';
import '../../shared/models/spiritual_assistant_models.dart';

class FamilyGroupsScreen extends StatefulWidget {
  final String userId;

  const FamilyGroupsScreen({super.key, required this.userId});

  @override
  State<FamilyGroupsScreen> createState() => _FamilyGroupsScreenState();
}

class _FamilyGroupsScreenState extends State<FamilyGroupsScreen> {
  late Future<List<FamilyGroup>> _groupsFuture;
  final _groupNameController = TextEditingController();
  final _inviteCodeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _groupsFuture = FirebaseSyncService.getUserFamilyGroups(widget.userId);
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    if (_groupNameController.text.isEmpty) return;

    try {
      await FirebaseSyncService.createFamilyGroup(
        widget.userId,
        _groupNameController.text,
      );
      _groupNameController.clear();
      setState(() {
        _groupsFuture = FirebaseSyncService.getUserFamilyGroups(widget.userId);
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _joinGroup() async {
    if (_inviteCodeController.text.isEmpty) return;

    try {
      await FirebaseSyncService.joinFamilyGroup(
        widget.userId,
        _inviteCodeController.text.toUpperCase(),
      );
      _inviteCodeController.clear();
      setState(() {
        _groupsFuture = FirebaseSyncService.getUserFamilyGroups(widget.userId);
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('ختمة العيلة'),
        elevation: 0,
      ),
      body: FutureBuilder<List<FamilyGroup>>(
        future: _groupsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final groups = snapshot.data ?? [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Text('مجموعاتك', style: AppTextStyles.headline2),
                const SizedBox(height: 16),

                if (groups.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          const Text('👨‍👩‍👧‍👦', style: TextStyle(fontSize: 48)),
                          const SizedBox(height: 16),
                          Text('لا توجد مجموعات بعد', style: AppTextStyles.headline3),
                          const SizedBox(height: 8),
                          Text('أنشئ مجموعة أو انضم لمجموعة موجودة',
                            style: AppTextStyles.caption, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  )
                else
                  ...groups.map((group) => _GroupCard(
                    group: group,
                    userId: widget.userId,
                    onTap: () => _showGroupDetails(group),
                  )),

                const SizedBox(height: 32),

                // Action Buttons
                GoldBtn(
                  label: 'إنشاء مجموعة جديدة',
                  icon: '➕',
                  onTap: () => _showCreateGroupDialog(),
                ),

                const SizedBox(height: 12),

                OutlinedButton(
                  onPressed: () => _showJoinGroupDialog(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: AppColors.gold),
                  ),
                  child: const Text('الانضمام إلى مجموعة'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showCreateGroupDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('إنشاء مجموعة جديدة'),
        content: TextField(
          controller: _groupNameController,
          decoration: const InputDecoration(
            hintText: 'اسم المجموعة',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              _createGroup();
            },
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
  }

  void _showJoinGroupDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('الانضمام إلى مجموعة'),
        content: TextField(
          controller: _inviteCodeController,
          decoration: const InputDecoration(
            hintText: 'أدخل كود الدعوة',
            border: OutlineInputBorder(),
          ),
          textDirection: TextDirection.ltr,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              _joinGroup();
            },
            child: const Text('انضمام'),
          ),
        ],
      ),
    );
  }

  void _showGroupDetails(FamilyGroup group) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => _GroupDetailsSheet(
        group: group,
        userId: widget.userId,
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final FamilyGroup group;
  final String userId;
  final VoidCallback onTap;

  const _GroupCard({
    required this.group,
    required this.userId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAdmin = group.adminId == userId;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.gold.withOpacity(0.1), AppColors.surface.withOpacity(0.5)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name, style: AppTextStyles.headline3),
                      const SizedBox(height: 4),
                      Text(
                        '${group.memberIds.length} أعضاء',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                if (isAdmin)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('مسؤول', style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'كود الدعوة: ${group.inviteCode}',
                    style: AppTextStyles.caption,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 16),
                  onPressed: () {
                    // Copy invite code
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupDetailsSheet extends StatefulWidget {
  final FamilyGroup group;
  final String userId;

  const _GroupDetailsSheet({
    required this.group,
    required this.userId,
  });

  @override
  State<_GroupDetailsSheet> createState() => _GroupDetailsSheetState();
}

class _GroupDetailsSheetState extends State<_GroupDetailsSheet> {
  late Future<List<GroupMember>> _membersFuture;

  @override
  void initState() {
    super.initState();
    _membersFuture = FirebaseSyncService.getGroupMembers(widget.group.id);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<GroupMember>>(
      future: _membersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final members = snapshot.data ?? [];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.group.name, style: AppTextStyles.headline2),
              const SizedBox(height: 16),

              Text('الأعضاء', style: AppTextStyles.headline3),
              const SizedBox(height: 12),

              ...members.map((member) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.gold,
                      child: Text(member.name[0], style: const TextStyle(color: Colors.white)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.name, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
                          Text('${member.totalPages} صفحة • Streak: ${member.currentStreak}',
                            style: AppTextStyles.caption),
                        ],
                      ),
                    ),
                    Text('${member.todayPages}', style: AppTextStyles.body.copyWith(color: AppColors.gold)),
                  ],
                ),
              )),
            ],
          ),
        );
      },
    );
  }
}
