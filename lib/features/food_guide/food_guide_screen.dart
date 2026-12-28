import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/food_safety_data.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

class FoodGuideScreen extends StatefulWidget {
  const FoodGuideScreen({super.key});

  @override
  State<FoodGuideScreen> createState() => _FoodGuideScreenState();
}

class _FoodGuideScreenState extends State<FoodGuideScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCat = '全部';

  static const _categories = ['全部', '水果', '饮品', '海鲜肉类', '蔬菜谷物', '零食调料'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = FoodSafetyData.items.where((item) {
      final matchCat = _selectedCat == '全部' || item.category == _selectedCat;
      final matchQuery = _query.isEmpty ||
          item.name.contains(_query) ||
          item.tip.contains(_query) ||
          item.category.contains(_query);
      return matchCat && matchQuery;
    }).toList();

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('能不能吃 · 孕期速查')),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  radius: 16,
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.search, size: 17, color: context.inkMuted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _query = v.trim()),
                          decoration: const InputDecoration(
                            hintText: '搜食物名，如：螃蟹、咖啡、西瓜、火锅...',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          child: Icon(CupertinoIcons.clear_circled_solid,
                              size: 17, color: context.inkMuted),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: 24 + MediaQuery.textScalerOf(context).scale(16) * 1.4,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final cat = _categories[idx];
                    final selected = _selectedCat == cat;
                    return SpringTap(
                      onTap: () => setState(() => _selectedCat = cat),
                      child: AnimatedContainer(
                        alignment: Alignment.center,
                        duration: motion(context, 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected
                              ? context.inkPillBg
                              : context.inkCard,
                          borderRadius: BorderRadius.circular(999),
                          border: selected
                              ? null
                              : Border.all(
                                  color: context.inkHairline,
                                  width: 0.7,
                                ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected ? context.inkPillFg : context.inkSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 4),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 4,
                  children: [
                    Text(
                      '共 ${filtered.length} 种常见食物',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: context.inkSecondary,
                      ),
                    ),
                    Text(
                      '绿灯放心 · 黄灯适量 · 红灯避免',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: FadeSlideIn(
                            child: GlassCard(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(CupertinoIcons.sparkles,
                                      size: 28, color: context.inkAccent),
                                  const SizedBox(height: 8),
                                  Text(
                                    '本地库暂未收录「$_query」',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: context.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '可以直接问 AI 孕期助手，结合你的孕周给出更详细参考',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: () => context.push('/ai-assistant'),
                                    icon: const Icon(CupertinoIcons.sparkles, size: 15),
                                    label: const Text('去问 AI 助手'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 9),
                        itemBuilder: (_, idx) {
                          final item = filtered[idx];
                          final (label, color, bg) = switch (item.level) {
                            'safe' => (
                                '放心吃',
                                context.inkSuccess,
                                isDark
                                    ? context.inkSuccess.withAlpha(42)
                                    : context.inkChip,
                              ),
                            'caution' => (
                                '适量吃',
                                context.inkWarning,
                                isDark
                                    ? context.inkWarning.withAlpha(42)
                                    : AppColors.wheatSoft,
                              ),
                            _ => (
                                '建议避免',
                                context.inkDanger,
                                isDark
                                    ? context.inkDanger.withAlpha(42)
                                    : context.inkPeachSoft,
                              ),
                          };
                          return GlassCard(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 13),
                            radius: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: context.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    StatusPill(
                                        text: label, textColor: color, bgColor: bg),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.tip,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.inkSecondary,
                                    height: 1.45,
                                  ),
                                ),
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
