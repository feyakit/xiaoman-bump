import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../core/services/app_state.dart';
import '../../core/services/media_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';

class ChecklistAndDiaryScreen extends ConsumerStatefulWidget {
  final int initialTab;
  const ChecklistAndDiaryScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<ChecklistAndDiaryScreen> createState() =>
      _ChecklistAndDiaryScreenState();
}

class _ChecklistAndDiaryScreenState
    extends ConsumerState<ChecklistAndDiaryScreen> {
  late int _tabIndex;
  String _selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
  }

  static const _categories = {
    'all': '全部',
    'docs': '入院证件',
    'mom': '妈妈用品',
    'baby': '宝宝用品',
    'dad': '爸爸必备',
  };

  Future<void> _showAddChecklistDialog() async {
    final titleCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String cat = _selectedCategory == 'all' ? 'mom' : _selectedCategory;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('添加待产包物品',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ['docs', 'mom', 'baby', 'dad']
                    .map((k) => ChoiceChip(
                          label: Text(_categories[k]!,
                              style: const TextStyle(fontSize: 12)),
                          selected: cat == k,
                          onSelected: (_) => setModalState(() => cat = k),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: '物品名称'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '数量'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    await ref.read(bumpAppProvider.notifier).addChecklistItem(
                          category: cat,
                          title: titleCtrl.text.trim(),
                          quantity: int.tryParse(qtyCtrl.text.trim()) ?? 1,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('添加到清单'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddDiaryDialog() async {
    final contentCtrl = TextEditingController();
    final picker = ImagePicker();
    final images = <String>[];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('写一篇孕期日记',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(
                controller: contentCtrl,
                maxLines: 4,
                autofocus: true,
                decoration:
                    const InputDecoration(hintText: '记录今天的心情、胎动瞬间或孕肚变化...'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final file = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (file == null) return;
                    final path = await MediaService.persist(file.path);
                    if (ctx.mounted) setModalState(() => images.add(path));
                  } catch (_) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('无法保存日记照片，请重试')),
                      );
                    }
                  }
                },
                icon: const Icon(CupertinoIcons.photo, size: 16),
                label: Text(images.isEmpty ? '添加照片' : '已选 ${images.length} 张'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (contentCtrl.text.trim().isEmpty && images.isEmpty) {
                      return;
                    }
                    await ref.read(bumpAppProvider.notifier).addDiaryEntry(
                          content: contentCtrl.text.trim(),
                          imagePaths: images,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('保存日记'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(bumpAppProvider);
    final allItems = appState.checklist;
    final checkedCount = allItems.where((e) => e.isChecked).length;
    final visibleItems = _selectedCategory == 'all'
        ? allItems
        : allItems.where((e) => e.category == _selectedCategory).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientMeshBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(CupertinoIcons.back, size: 22),
                      onPressed: () => context.pop(),
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('待产包与日记',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                          SizedBox(height: 1),
                          Text('共享待产包与孕期时光',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: _tabIndex == 0 ? '添加物品' : '写日记',
                      icon: const Icon(CupertinoIcons.add_circled,
                          size: 23, color: AppColors.primaryCoral),
                      onPressed: _tabIndex == 0
                          ? _showAddChecklistDialog
                          : _showAddDiaryDialog,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: SoftSegmentedSwitch<int>(
                  items: const [(0, '待产包清单'), (1, '孕期日记')],
                  selected: _tabIndex,
                  onChanged: (v) => setState(() => _tabIndex = v),
                ),
              ),
              Expanded(
                child: _tabIndex == 0
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                        children: [
                          GlassCard(
                            padding: const EdgeInsets.all(14),
                            radius: 20,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('待产包准备进度',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600)),
                                    Text(
                                      '$checkedCount / ${allItems.length}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.sageGreen,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: allItems.isEmpty
                                        ? 0
                                        : checkedCount / allItems.length,
                                    minHeight: 6,
                                    backgroundColor: AppColors.sageSoft,
                                    valueColor: const AlwaysStoppedAnimation(
                                        AppColors.sageGreen),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _categories.entries.map((e) {
                                final selected = _selectedCategory == e.key;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: GestureDetector(
                                    onTap: () => setState(
                                        () => _selectedCategory = e.key),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 13, vertical: 6.5),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppColors.primaryCoral
                                            : (isDark
                                                ? AppColors.darkCard
                                                    .withAlpha(180)
                                                : Colors.white.withAlpha(185)),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: selected
                                            ? null
                                            : Border.all(
                                                color:
                                                    Colors.white.withAlpha(220),
                                              ),
                                      ),
                                      child: Text(
                                        e.value,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selected
                                              ? Colors.white
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          GlassCard(
                            padding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 12),
                            radius: 22,
                            child: Column(
                              children: [
                                for (int i = 0;
                                    i < visibleItems.length;
                                    i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  Builder(builder: (_) {
                                    final item = visibleItems[i];
                                    return InkWell(
                                      onTap: () => ref
                                          .read(bumpAppProvider.notifier)
                                          .toggleChecklistItem(item.id),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10),
                                        child: Row(
                                          children: [
                                            Icon(
                                              item.isChecked
                                                  ? CupertinoIcons
                                                      .checkmark_circle_fill
                                                  : CupertinoIcons.circle,
                                              size: 20,
                                              color: item.isChecked
                                                  ? AppColors.sageGreen
                                                  : AppColors.textMuted,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.title,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      decoration: item.isChecked
                                                          ? TextDecoration
                                                              .lineThrough
                                                          : null,
                                                      color: item.isChecked
                                                          ? AppColors.textMuted
                                                          : null,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${_categories[item.category] ?? ''} · 数量 ${item.quantity}',
                                                    style: const TextStyle(
                                                        fontSize: 11,
                                                        color: AppColors
                                                            .textSecondary),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  CupertinoIcons.xmark,
                                                  size: 15),
                                              color: AppColors.textMuted,
                                              onPressed: () => ref
                                                  .read(
                                                      bumpAppProvider.notifier)
                                                  .deleteChecklistItem(item.id),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ],
                            ),
                          ),
                        ],
                      )
                    : appState.diaryEntries.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
                              child: GlassCard(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(CupertinoIcons.book,
                                        size: 30, color: AppColors.textMuted),
                                    SizedBox(height: 8),
                                    Text(
                                      '还没有孕期日记，点右上角「+」记录第一篇吧',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                            itemCount: appState.diaryEntries.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, idx) {
                              final entry = appState.diaryEntries[idx];
                              return GlassCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        StatusPill(
                                          text:
                                              '孕 ${entry.weekNumber} 周 · ${entry.authorRole == 'dad' ? '准爸爸' : '准妈妈'}',
                                          textColor: AppColors.primaryCoral,
                                          bgColor: AppColors.primarySoft,
                                        ),
                                        Text(
                                          DateFormat('MM.dd HH:mm')
                                              .format(entry.createdAt),
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                    if (entry.content.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(entry.content,
                                          style: const TextStyle(
                                              fontSize: 13.5, height: 1.5)),
                                    ],
                                    if (entry.imagePaths.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: entry.imagePaths.map((p) {
                                          final exists = File(p).existsSync();
                                          return ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: exists
                                                ? MediaService.thumbnail(p,
                                                    width: 92,
                                                    height: 92,
                                                    fit: BoxFit.cover)
                                                : Container(
                                                    width: 92,
                                                    height: 92,
                                                    color:
                                                        AppColors.surfaceTint,
                                                    alignment: Alignment.center,
                                                    child: const Icon(
                                                        CupertinoIcons.photo),
                                                  ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
