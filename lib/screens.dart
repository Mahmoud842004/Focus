import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'sound.dart';
import 'store.dart';
import 'ui.dart';

// =====================================================================
// TIMER
// =====================================================================

class RingPainter extends CustomPainter {
  RingPainter(this.progress, this.track, this.fg);

  final double progress;
  final Color track;
  final Color fg;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 6;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = track,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = fg,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress || old.track != track || old.fg != fg;
}

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  final _pickerKey = GlobalKey<PopupMenuButtonState<String>>();

  /// A focus session can only start when a topic is selected.
  void _tryStart(AppStore s) {
    if (s.canStart) {
      s.start();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (s.topics.isEmpty) {
      messenger.showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Add a topic first, then start your session.'),
      ));
      const PathScreen()._add(context); // opens the "New topic" dialog
    } else {
      messenger.showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Choose a topic to start your session.'),
      ));
      _pickerKey.currentState?.showButtonMenu(); // opens the topic list
    }
  }

  Widget _presets(AppStore s) {
    const presets = [(25, 5), (50, 10), (90, 20)];
    final isPreset = presets
        .any((p) => p.$1 == s.focusMinutes && p.$2 == s.breakMinutes);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in presets) ...[
          PillChip(
            label: '${p.$1} / ${p.$2}',
            selected: s.focusMinutes == p.$1 && s.breakMinutes == p.$2,
            onTap: s.running ? null : () => s.setPreset(p.$1, p.$2),
          ),
          const SizedBox(width: 8),
        ],
        PillChip(
          label: isPreset
              ? 'Custom'
              : 'Custom · ${s.focusMinutes} / ${s.breakMinutes}',
          selected: !isPreset,
          onTap: s.running ? null : () => showTimerSettings(context),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: s.soundOn ? 'Sound on' : 'Sound off',
          onPressed: () => s.setSound(!s.soundOn),
          icon: Icon(
            s.soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            size: 22,
          ),
        ),
      ],
    );
  }

  Widget _picker(
      AppStore s, ColorScheme c, String topicLabel, bool needTopic) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: PopupMenuButton<String>(
        key: _pickerKey,
        enabled: !s.running,
        tooltip: '',
        offset: const Offset(0, 52),
        onSelected: s.setActive,
        itemBuilder: (_) => s.topics.isEmpty
            ? [
                const PopupMenuItem<String>(
                  enabled: false,
                  child: Text('Add topics in Learning Path first'),
                ),
              ]
            : [
                for (final t in s.topics)
                  PopupMenuItem<String>(value: t.id, child: Text(t.title)),
              ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: needTopic ? c.primary : c.outline,
              width: needTopic ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded,
                  size: 18, color: c.onSurfaceVariant),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  topicLabel,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.expand_more_rounded,
                  size: 20, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(AppStore s, ColorScheme c, bool needTopic) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (s.running) ...[
          OutlinedButton(
            onPressed: s.paused ? s.resume : s.pause,
            style: OutlinedButton.styleFrom(
              shape: const CircleBorder(),
              fixedSize: const Size(64, 64),
              padding: EdgeInsets.zero,
              side: BorderSide(color: c.outline, width: 1.5),
            ),
            child: Tooltip(
              message: s.paused ? 'Resume' : 'Pause',
              child: Icon(
                s.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 20),
        ],
        if (!s.running && s.isBreak) ...[
          OutlinedButton.icon(
            onPressed: s.skipBreak,
            icon: const Icon(Icons.skip_next_rounded, size: 20),
            label: const Text('Skip break'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              side: BorderSide(color: c.outline, width: 1.5),
            ),
          ),
          const SizedBox(width: 16),
        ],
        Opacity(
          opacity: needTopic ? 0.35 : 1,
          child: FilledButton(
            onPressed: s.running ? s.stop : () => _tryStart(s),
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              fixedSize: const Size(80, 80),
              padding: EdgeInsets.zero,
            ),
            child: Icon(
              s.running ? Icons.stop_rounded : Icons.play_arrow_rounded,
              size: 38,
            ),
          ),
        ),
      ],
    );
  }

  Widget _stats(AppStore s, int todayCount) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _MiniStat('Today', fmtDur(s.totalOn(DateTime.now()))),
            _MiniStat('Sessions', '$todayCount'),
            _MiniStat('Streak', '${s.streak}d'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final c = Theme.of(context).colorScheme;
    final showCredit = MediaQuery.sizeOf(context).width < 880;

    final total =
        Duration(minutes: s.isBreak ? s.breakMinutes : s.focusMinutes);
    var shown = s.running ? s.remaining : total;
    if (shown.isNegative) shown = Duration.zero;
    final progress = s.running
        ? (1 - shown.inMilliseconds / total.inMilliseconds)
            .clamp(0.0, 1.0)
            .toDouble()
        : 0.0;

    final active = s.topics.where((t) => t.id == s.activeTopicId).toList();
    final topicLabel = active.isEmpty ? 'Select a topic' : active.first.title;
    final todayCount = s.sessionsOn(DateTime.now()).length;
    final needTopic = !s.running && !s.isBreak && !s.hasTopic;

    Widget modeLabel() => Text(
          s.paused ? 'PAUSED' : (s.isBreak ? 'BREAK' : 'FOCUS'),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 6,
            color: c.onSurfaceVariant,
          ),
        );

    Widget ring(double size) => SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: RingPainter(progress, c.outline, c.primary),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: size * 0.74,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${two(shown.inMinutes)}:${two(shown.inSeconds % 60)}',
                        style: numStyle(
                          context,
                          size * 0.27,
                          weight: FontWeight.w300,
                          spacing: -2,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: size * 0.04),
                  SizedBox(
                    width: size * 0.6,
                    child: Text(
                      s.isBreak ? 'Rest your mind' : topicLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

    Widget controls() => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: _presets(s)),
            const SizedBox(height: 12),
            _picker(s, c, topicLabel, needTopic),
            SizedBox(
              height: 18,
              child: Center(
                child: needTopic
                    ? Text(
                        'Choose a topic to start',
                        style:
                            TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 18),
            _buttons(s, c, needTopic),
            const SizedBox(height: 20),
            _stats(s, todayCount),
            if (showCredit) ...[
              const SizedBox(height: 20),
              const Credit(align: CrossAxisAlignment.center),
            ],
          ],
        );

    // Static layout: nothing scrolls. The ring shrinks first, and if the
    // screen is still too small the whole block scales down to fit.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight.isFinite ? box.maxHeight : 700.0;
        final landscape = w >= 640 && w > h * 1.15;

        if (landscape) {
          // Wide + short: ring on the left, controls on the right
          return Row(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 340,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          modeLabel(),
                          const SizedBox(height: 16),
                          ring(320),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(width: 380, child: controls()),
                  ),
                ),
              ),
            ],
          );
        }

        // Portrait: single column
        final designW = min(420.0, max(260.0, w));
        final fixed = showCredit ? 430.0 : 370.0; // height of everything but the ring
        final ringSize =
            (h - fixed).clamp(150.0, min(340.0, designW)).toDouble();

        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: designW,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  modeLabel(),
                  const SizedBox(height: 16),
                  ring(ringSize),
                  const SizedBox(height: 20),
                  controls(),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Dialog to set custom focus / break lengths and toggle the sound alert.
void showTimerSettings(BuildContext context) {
  final store = context.read<AppStore>();
  final focus = TextEditingController(text: '${store.focusMinutes}');
  final brk = TextEditingController(text: '${store.breakMinutes}');
  var sound = store.soundOn;
  String? error;

  showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        void save() {
          final f = int.tryParse(focus.text.trim());
          final b = int.tryParse(brk.text.trim());
          if (f == null || b == null || f < 1 || f > 240 || b < 1 || b > 60) {
            setState(() => error = 'Focus: 1-240 min   ·   Break: 1-60 min');
            return;
          }
          store.setPreset(f, b);
          store.setSound(sound);
          Navigator.pop(dialogContext);
        }

        return AlertDialog(
          title: const Text('Timer settings'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration:
                            const InputDecoration(labelText: 'Focus (min)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: brk,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onSubmitted: (_) => save(),
                        decoration:
                            const InputDecoration(labelText: 'Break (min)'),
                      ),
                    ),
                  ],
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      error!,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sound alerts'),
                  subtitle: const Text('Chime when a session or break ends'),
                  value: sound,
                  onChanged: (v) => setState(() => sound = v),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => playChime(sessionEnd: true),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Preview sound'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: save, child: const Text('Save')),
          ],
        );
      },
    ),
  );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionLabel(label),
        const SizedBox(height: 10),
        Text(value, style: numStyle(context, 22, weight: FontWeight.w600)),
      ],
    );
  }
}

// =====================================================================
// LEARNING PATH
// =====================================================================

class PathScreen extends StatelessWidget {
  const PathScreen({super.key});

  static const labels = ['Not started', 'In progress', 'Done'];
  static const icons = [
    Icons.circle_outlined,
    Icons.timelapse_rounded,
    Icons.check_circle_rounded,
  ];

  void _add(BuildContext context) {
    final title = TextEditingController();
    final phase = TextEditingController();
    final store = context.read<AppStore>();

    void submit(BuildContext dialogContext) {
      if (title.text.trim().isNotEmpty) {
        store.addTopic(title.text.trim(), phase.text.trim());
        if (!store.hasTopic) store.setActive(store.topics.last.id);
      }
      Navigator.pop(dialogContext);
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New topic'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: phase,
                onSubmitted: (_) => submit(dialogContext),
                decoration: const InputDecoration(
                  labelText: 'Phase (optional)',
                  hintText: 'e.g. Phase 1 - Networking',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => submit(dialogContext),
            child: const Text('Add topic'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final c = Theme.of(context).colorScheme;

    final groups = <String, List<Topic>>{};
    for (final t in s.topics) {
      groups.putIfAbsent(t.phase.isEmpty ? 'General' : t.phase, () => []).add(t);
    }
    final done = s.topics.where((t) => t.status == 2).length;
    final ratio = s.topics.isEmpty ? 0.0 : done / s.topics.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionLabel('Overall progress'),
                        const SizedBox(height: 12),
                        Text(
                          '$done of ${s.topics.length} completed',
                          style:
                              numStyle(context, 24, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _add(context),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Add topic'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: c.outline,
                  color: c.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        if (s.topics.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
              icon: Icons.route_rounded,
              title: 'Your path is empty',
              subtitle: 'Add your first topic to start tracking your journey.',
            ),
          ),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: SectionLabel(entry.key),
          ),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < entry.value.length; i++) ...[
                  _TopicRow(topic: entry.value[i]),
                  if (i != entry.value.length - 1)
                    Divider(height: 1, color: c.outline),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final c = Theme.of(context).colorScheme;
    final studied = s.totalForTopic(topic.id);
    final done = topic.status == 2;

    return InkWell(
      onTap: () => s.cycleStatus(topic),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(
              PathScreen.icons[topic.status],
              color: topic.status == 0 ? c.onSurfaceVariant : c.primary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: done ? c.onSurfaceVariant : c.onSurface,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    PathScreen.labels[topic.status] +
                        (studied > Duration.zero
                            ? '  ·  ${fmtDur(studied)} studied'
                            : ''),
                    style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: Icon(Icons.close_rounded,
                  size: 20, color: c.onSurfaceVariant),
              onPressed: () => s.deleteTopic(topic),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// DASHBOARD
// =====================================================================

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  late DateTime day = _today();
  bool get isToday => day == _today();

  double _frac(DateTime t) =>
      ((t.hour * 60 + t.minute + t.second / 60) / 1440).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final c = Theme.of(context).colorScheme;

    final stats = <(String, String)>[
      ('Today', fmtDur(s.totalOn(DateTime.now()))),
      ('Last 7 days', fmtDur(s.weekTotal)),
      ('Streak', '${s.streak} ${s.streak == 1 ? 'day' : 'days'}'),
      ('All time', fmtDur(s.allTime)),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
      children: [
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 720 ? 4 : 2;
          const gap = 12.0;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final e in stats)
                SizedBox(
                  width: w,
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionLabel(e.$1),
                        const SizedBox(height: 14),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            e.$2,
                            style:
                                numStyle(context, 28, weight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Hours studied - last 7 days'),
              const SizedBox(height: 24),
              SizedBox(height: 220, child: _weeklyChart(s, c)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: SectionLabel('Consistency')),
                  Text('Less ',
                      style: TextStyle(
                          fontSize: 11, color: c.onSurfaceVariant)),
                  for (final a in const [0.06, 0.25, 0.45, 0.7, 1.0])
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(left: 3),
                      decoration: BoxDecoration(
                        color: c.onSurface.withValues(alpha: a),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Text(' More',
                      style: TextStyle(
                          fontSize: 11, color: c.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 18),
              _heatmap(s, c),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _timelinePanel(s, c),
      ],
    );
  }

  // ------------------------------------------------------- weekly chart
  Widget _weeklyChart(AppStore s, ColorScheme c) {
    final days =
        List.generate(7, (i) => DateTime.now().subtract(Duration(days: 6 - i)));
    final hours = [for (final d in days) s.totalOn(d).inMinutes / 60];

    var maxY = hours.reduce(max).ceilToDouble();
    if (maxY < 2) maxY = 2;
    final interval = maxY <= 4 ? 1.0 : (maxY / 4).ceilToDouble();
    maxY = (maxY / interval).ceilToDouble() * interval;

    final muted = TextStyle(fontSize: 11, color: c.onSurfaceVariant);

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: c.outline, strokeWidth: 1),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => c.primary,
            getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
              fmtDur(Duration(minutes: (rod.toY * 60).round())),
              TextStyle(
                color: c.onPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: interval,
              getTitlesWidget: (v, meta) => v == 0
                  ? const SizedBox.shrink()
                  : Text('${v.toInt()}h', style: muted),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, meta) => Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  DateFormat('E').format(days[v.toInt()]),
                  style: muted,
                ),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < 7; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: hours[i],
                width: 20,
                color: i == 6 ? c.primary : c.onSurface.withValues(alpha: 0.35),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ]),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ heatmap
  Widget _heatmap(AppStore s, ColorScheme c) {
    const weeks = 18;
    const gap = 4.0;
    final today = _today();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final first = monday.subtract(const Duration(days: (weeks - 1) * 7));

    return LayoutBuilder(builder: (context, box) {
      final cell = min(22.0, (box.maxWidth - (weeks - 1) * gap) / weeks);

      Widget buildCell(DateTime date) {
        if (date.isAfter(today)) {
          return SizedBox(width: cell, height: cell + gap);
        }
        final mins = s.totalOn(date).inMinutes;
        final alpha = mins == 0
            ? 0.06
            : mins < 30
                ? 0.25
                : mins < 60
                    ? 0.45
                    : mins < 120
                        ? 0.7
                        : 1.0;
        return Tooltip(
          message:
              '${DateFormat('d MMM').format(date)}: ${fmtDur(Duration(minutes: mins))}',
          child: Container(
            width: cell,
            height: cell,
            margin: const EdgeInsets.only(bottom: gap),
            decoration: BoxDecoration(
              color: c.onSurface.withValues(alpha: alpha),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }

      return Row(
        children: [
          for (var w = 0; w < weeks; w++)
            Padding(
              padding: EdgeInsets.only(right: w == weeks - 1 ? 0 : gap),
              child: Column(
                children: [
                  for (var d = 0; d < 7; d++)
                    buildCell(first.add(Duration(days: w * 7 + d))),
                ],
              ),
            ),
        ],
      );
    });
  }

  // ----------------------------------------------------------- timeline
  Widget _timelinePanel(AppStore s, ColorScheme c) {
    final list = s.sessionsOn(day);

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionLabel('Day timeline')),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () =>
                    setState(() => day = day.subtract(const Duration(days: 1))),
              ),
              SizedBox(
                width: 110,
                child: Text(
                  dayLabel(day),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: isToday
                    ? null
                    : () => setState(
                        () => day = day.add(const Duration(days: 1))),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 44,
                    width: w,
                    color: c.onSurface.withValues(alpha: 0.06),
                    child: Stack(
                      children: [
                        for (final h in const [6, 12, 18])
                          Positioned(
                            left: w * h / 24,
                            top: 0,
                            bottom: 0,
                            child: Container(width: 1, color: c.outline),
                          ),
                        for (final x in list)
                          Positioned(
                            left: w * _frac(x.start),
                            width: max(
                                4.0, w * (_frac(x.end) - _frac(x.start))),
                            top: 6,
                            bottom: 6,
                            child: Container(
                              decoration: BoxDecoration(
                                color: c.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final t in const ['00', '06', '12', '18', '24'])
                      Text(t,
                          style: TextStyle(
                              fontSize: 11, color: c.onSurfaceVariant)),
                  ],
                ),
              ],
            );
          }),
          const SizedBox(height: 20),
          if (list.isEmpty)
            Text('No sessions on this day.',
                style: TextStyle(color: c.onSurfaceVariant))
          else
            for (final x in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.topicName(x.topicId),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${hm.format(x.start)} - ${hm.format(x.end)}',
                      style: numStyle(context, 14,
                          color: c.onSurfaceVariant, weight: FontWeight.w400),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 64,
                      child: Text(
                        fmtDur(x.duration),
                        textAlign: TextAlign.right,
                        style: numStyle(context, 14, weight: FontWeight.w600),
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

// =====================================================================
// HISTORY
// =====================================================================

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();
    final c = Theme.of(context).colorScheme;

    if (s.sessions.isEmpty) {
      return const EmptyState(
        icon: Icons.history_rounded,
        title: 'No sessions yet',
        subtitle: 'Finish your first focus session and it will appear here.',
      );
    }

    DateTime key(DateTime d) => DateTime(d.year, d.month, d.day);
    final byDay = <DateTime, List<StudySession>>{};
    for (final x in s.sessions) {
      byDay.putIfAbsent(key(x.start), () => []).add(x);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
      children: [
        for (final d in days) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
            child: Row(
              children: [
                Expanded(child: SectionLabel(dayLabel(d))),
                Text(
                  fmtDur(s.totalOn(d)),
                  style: numStyle(context, 14,
                      color: c.onSurfaceVariant, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final entry in (byDay[d]!
                      ..sort((a, b) => b.start.compareTo(a.start)))
                    .asMap()
                    .entries) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.topicName(entry.value.topicId),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${hm.format(entry.value.start)} - ${hm.format(entry.value.end)}',
                                style: numStyle(context, 13,
                                    color: c.onSurfaceVariant,
                                    weight: FontWeight.w400),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          fmtDur(entry.value.duration),
                          style: numStyle(context, 16,
                              weight: FontWeight.w600),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: Icon(Icons.close_rounded,
                              size: 20, color: c.onSurfaceVariant),
                          onPressed: () => s.deleteSession(entry.value),
                        ),
                      ],
                    ),
                  ),
                  if (entry.key != byDay[d]!.length - 1)
                    Divider(height: 1, color: c.outline),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}