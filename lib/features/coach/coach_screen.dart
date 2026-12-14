import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'coach_repository.dart';

/// Screen 14 · AI meal coach: knows your plan, place, mood and cravings.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  final _repo = CoachRepository();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  Map<String, Object?> _today = {};
  bool _thinking = false;

  // "Right now" choices (optional)
  String? _where;
  String? _mood;
  String? _craving;

  static const _quickAsks = [
    'what should I eat now?',
    'craving something sweet',
    'eating out tonight, what to order?',
    'high-protein snack under my budget',
  ];

  @override
  void initState() {
    super.initState();
    _repo.todayContext().then((t) {
      if (mounted) setState(() => _today = t);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Map<String, Object?> _nowContext() {
    final t = TimeOfDay.now();
    return {
      'time': '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
      if (_where != null) 'where': _where,
      if (_mood != null) 'mood': _mood,
      if (_craving != null) 'craving': _craving,
    };
  }

  Future<void> _send(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _messages.add(ChatMessage(fromCoach: false, text: clean));
      _thinking = true;
    });
    _scrollDown();
    try {
      final reply = await _repo.ask(
        history: _messages.where((m) => !m.text.startsWith('⚠️')).toList(),
        today: _today,
        now: _nowContext(),
      );
      if (mounted) setState(() => _messages.add(ChatMessage(fromCoach: true, text: reply)));
    } catch (e) {
      if (mounted) {
        setState(() => _messages.add(ChatMessage(fromCoach: true, text: '⚠️ $e')));
      }
    } finally {
      if (mounted) setState(() => _thinking = false);
      _scrollDown();
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Widget _contextRow(String label, List<String> options, String? value, ValueChanged<String?> onPick) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(
            child: Text('$label  ',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: LyfeColors.muted)),
          ),
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(o),
                selected: value == o,
                onSelected: (on) => setState(() => onPick(on ? o : null)),
                showCheckmark: false,
                selectedColor: LyfeColors.violet,
                backgroundColor: LyfeColors.field,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                    fontSize: 12,
                    color: value == o ? LyfeColors.bgDeep : LyfeColors.soft,
                    fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LyfeColors.violet,
                    boxShadow: [BoxShadow(color: LyfeColors.violet.withValues(alpha: 0.6), blurRadius: 18)],
                  ),
                  child: const Icon(Icons.auto_awesome, color: LyfeColors.bgDeep, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('lyfe coach', style: lyfeDisplay(22)),
                      Text(
                        _today['calories_left'] == null
                            ? 'plans around your day, wallet and mood'
                            : '${_today['calories_left']} kcal left · knows your plan',
                        style: const TextStyle(fontSize: 12, color: LyfeColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Right now
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                _contextRow('where', const ['home', 'hostel', 'office', 'outside'], _where, (v) => _where = v),
                const SizedBox(height: 4),
                _contextRow('mood', const ['happy', 'stressed', 'tired', 'bored'], _mood, (v) => _mood = v),
                const SizedBox(height: 4),
                _contextRow('craving', const ['sweet', 'salty', 'spicy', 'nothing'], _craving, (v) => _craving = v),
              ],
            ),
          ),
          const Divider(height: 18, color: Color(0xFF241E30)),
          // Messages
          Expanded(
            child: _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      const Text('Ask me anything about food: what to eat now, cravings, eating out, budget meals. Urdu works too.',
                          style: TextStyle(color: LyfeColors.soft, height: 1.5)),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final q in _quickAsks)
                            ActionChip(
                              label: Text(q),
                              onPressed: () => _send(q),
                              backgroundColor: LyfeColors.field,
                              side: const BorderSide(color: LyfeColors.border),
                              shape: const StadiumBorder(),
                            ),
                        ],
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                    itemCount: _messages.length + (_thinking ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == _messages.length) return const _Bubble(fromCoach: true, text: 'thinking…');
                      final m = _messages[i];
                      return _Bubble(fromCoach: m.fromCoach, text: m.text);
                    },
                  ),
          ),
          // Input
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: const InputDecoration(hintText: 'ask anything… urdu works too'),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 52,
                  height: 52,
                  child: IconButton.filled(
                    tooltip: 'Send',
                    onPressed: _thinking ? null : () => _send(_input.text),
                    style: IconButton.styleFrom(
                      backgroundColor: LyfeColors.violet,
                      foregroundColor: LyfeColors.bgDeep,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.fromCoach, required this.text});

  final bool fromCoach;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: fromCoach ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: fromCoach ? LyfeColors.surface : LyfeColors.pink,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(fromCoach ? 6 : 20),
            bottomRight: Radius.circular(fromCoach ? 20 : 6),
          ),
        ),
        child: SelectableText(
          text,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: fromCoach ? const Color(0xFFE8DFF5) : LyfeColors.bgDeep,
            fontWeight: fromCoach ? FontWeight.w400 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
