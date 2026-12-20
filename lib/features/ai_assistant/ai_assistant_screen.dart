import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../core/models/models.dart';
import '../../core/services/ai_service.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bump_card.dart';
import '../../core/widgets/motion_widgets.dart';

class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _aiService = AiService();
  bool _loading = false;

  static const _quickPrompts = [
    '当前孕周有什么注意事项？',
    '孕妇可以喝咖啡或奶茶吗？',
    '最近晚上腿抽筋怎么缓解？',
    '推荐一份今天的孕期三餐食谱',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _loading) return;
    final history = List<ChatMessage>.of(ref.read(bumpAppProvider).chatMessages);
    _controller.clear();

    setState(() => _loading = true);
    await ref.read(bumpAppProvider.notifier).addChatMessage(ChatMessage(
          id: const Uuid().v4(),
          isUser: true,
          text: trimmed,
          timestamp: DateTime.now(),
        ));
    _scrollToBottom();

    final config = ref.read(bumpAppProvider).config;
    final reply = await _aiService.askPregnancyAssistant(
      config: config,
      history: history,
      question: trimmed,
    );

    if (!mounted) return;
    await ref.read(bumpAppProvider.notifier).addChatMessage(ChatMessage(
          id: const Uuid().v4(),
          isUser: false,
          text: reply,
          timestamp: DateTime.now(),
        ));
    if (mounted) setState(() => _loading = false);
    _scrollToBottom();
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空对话记录？'),
        content: const Text('将清空本机保存的 AI 聊天历史，不影响产检与健康记录。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('清空')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(bumpAppProvider.notifier).clearChatMessages();
    }
  }

  Future<void> _shareMetrics() async {
    final s = ref.read(bumpAppProvider);
    final records = s.healthMetrics.take(8);
    final summary = records.map((m) {
      final date = m.recordedAt.toLocal().toString().substring(0, 16);
      final value = switch (m.metricType) {
        'weight' => '体重 ${m.valuePrimary} kg',
        'blood_sugar' => '血糖 ${m.tag ?? ''} ${m.valuePrimary} mmol/L',
        _ => '血压 ${m.valuePrimary}/${m.valueSecondary ?? '—'} mmHg',
      };
      return '$date  $value';
    }).join('\\n');
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('整理最近体征'),
                content: SingleChildScrollView(
                    child: Text(summary.isEmpty
                        ? '请先在健康记录中添加体征。'
                        : '以下内容将发送至 ${Uri.tryParse(s.config.aiBaseUrl)?.host ?? ''}，并进入本次对话。不会附带备注、联系人或照片。\\n\\n$summary')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  if (summary.isNotEmpty)
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('确认发送'))
                ]));
    if (ok == true &&
        mounted &&
        identical(s.config, ref.read(bumpAppProvider).config)) {
      await _send('请按日期整理这些记录，指出可核对的变化并列出复诊问题。不要做诊断。\\n$summary');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(bumpAppProvider);
    final config = appState.config;
    final messages = appState.chatMessages;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Column(
          children: [
            const Text('AI 孕期助手', style: TextStyle(fontSize: 15.5)),
            Text(
              '孕 ${config.currentWeek} 周+${config.currentDayRemainder} 天 · ${config.aiModel}',
              style: TextStyle(fontSize: 10.5, color: context.inkSecondary),
            ),
          ],
        ),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              tooltip: '清空对话',
              icon: const Icon(CupertinoIcons.trash, size: 19),
              onPressed: _loading ? null : _confirmClear,
            ),
          IconButton(
              tooltip: '整理最近体征',
              icon: const Icon(Icons.insights_rounded),
              onPressed: _loading ? null : _shareMetrics),
          IconButton(
            tooltip: '自定义模型',
            icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 20),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: AmbientMeshBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: messages.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: FadeSlideIn(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GlassCard(
                                radius: 26,
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          CupertinoIcons.sparkles,
                                          size: 16,
                                          color: AppColors.ember,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          '小满助手',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ember,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      '你好，现在是孕 ${config.currentWeek} 周。有什么想聊的？',
                                      style: AppType.serif(
                                        21,
                                        color: context.inkPrimary,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '提问时会向配置的 AI 服务发送孕周、角色和最近对话。请勿输入姓名等身份信息。回复仅供参考。',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.inkSecondary,
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton.icon(
                                  onPressed: _shareMetrics,
                                  icon: const Icon(Icons.insights_rounded),
                                  label: const Text('预览并整理最近体征')),
                              const SizedBox(height: 14),
                              Text(
                                '试试这样问',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: context.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Column(
                                children: _quickPrompts
                                    .map((q) => Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 9),
                                          child: SpringTap(
                                            onTap: () => _send(q),
                                            child: GlassCard(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 12),
                                              radius: 16,
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      q,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color:
                                                            context.inkPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Icon(
                                                    CupertinoIcons
                                                        .arrow_up_right,
                                                    size: 14,
                                                    color: context.inkMuted,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ))
                                    .toList(),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                        itemCount: messages.length + (_loading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == messages.length) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '正在结合当前孕周思考中...',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          final msg = messages[index];
                          return Align(
                            alignment: msg.isUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.8,
                              ),
                              decoration: BoxDecoration(
                                gradient:
                                    msg.isUser ? AppColors.heroGradient : null,
                                color: msg.isUser
                                    ? null
                                    : (isDark
                                        ? AppColors.darkCard.withAlpha(200)
                                        : Colors.white.withAlpha(205)),
                                borderRadius: BorderRadius.circular(18),
                                border: msg.isUser
                                    ? null
                                    : Border.all(
                                        color: Colors.white
                                            .withAlpha(isDark ? 25 : 230),
                                      ),
                              ),
                              child: SelectableText(
                                msg.text,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: msg.isUser ? Colors.white : null,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkCard.withAlpha(200)
                            : Colors.white.withAlpha(205),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withAlpha(isDark ? 28 : 235),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              textInputAction: TextInputAction.send,
                              onSubmitted: _send,
                              decoration: const InputDecoration(
                                hintText: '输入问题（如：孕期能吃螃蟹吗？）',
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 8),
                              ),
                            ),
                          ),
                          IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primaryCoral,
                              foregroundColor: Colors.white,
                            ),
                            onPressed:
                                _loading ? null : () => _send(_controller.text),
                            icon: const Icon(CupertinoIcons.arrow_up, size: 18),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
