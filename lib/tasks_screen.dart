import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'ui.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  late DateTime selected = _today();
  late DateTime month = DateTime(selected.year, selected.month);

  final input = TextEditingController();
  final focus = FocusNode();

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  void _add(AppStore s) {
    final text = input.text.trim();
    if (text.isEmpty) return;
    s.addTask(text, selected);
    input.clear();
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppStore>();

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 760;
      final calendar = _calendar(s);
      final panel = _taskPanel(s);

      if (wide) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: calendar),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: panel),
            ],
          ),
        );
      }

      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
        children: [calendar, const SizedBox(height: 16), panel],
      );
    });
  }

  // ------------------------------------------------------------ calendar
  Widget _calendar(AppStore s) {
    final c = Theme.of(context).colorScheme;
    final today = _today();
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday - 1; // week starts on Monday
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((leading + days) / 7).ceil();

    return Panel(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(month),
                  style: numStyle(context, 20, weight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  selected = today;
                  month = DateTime(today.year, today.month);
                }),
                child: const Text('Today'),
              ),
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => setState(
                    () => month = DateTime(month.year, month.month - 1)),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => setState(
                    () => month = DateTime(month.year, month.month + 1)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final d in const [
                'Mon',
                'Tue',
                'Wed',
                'Thu',
                'Fri',
                'Sat',
                'Sun'
              ])
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _cell(s, c, r * 7 + col - leading + 1, days, today),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(
      AppStore s, ColorScheme c, int dayNum, int days, DateTime today) {
    if (dayNum < 1 || dayNum > days) return const SizedBox(height: 52);

    final date = DateTime(month.year, month.month, dayNum);
    final isSelected = date == selected;
    final isToday = date == today;
    final list = s.tasksOn(date);
    final pending = list.where((t) => !t.done).length;

    Color dot;
    if (list.isEmpty) {
      dot = Colors.transparent;
    } else if (pending > 0) {
      dot = isSelected ? c.onPrimary : c.primary; // something left to do
    } else {
      dot = isSelected
          ? c.onPrimary.withValues(alpha: 0.45)
          : c.onSurfaceVariant; // all done
    }

    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => selected = date),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: isSelected ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday && !isSelected ? c.primary : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$dayNum',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight:
                      isSelected || isToday ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? c.onPrimary : c.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- task list
  Widget _taskPanel(AppStore s) {
    final c = Theme.of(context).colorScheme;
    final all = s.tasksOn(selected);
    final doneCount = all.where((t) => t.done).length;
    final visible = s.hideDone ? all.where((t) => !t.done).toList() : all;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(dayLabel(selected)),
                    const SizedBox(height: 8),
                    Text(
                      DateFormat('EEEE, d MMMM').format(selected),
                      style: numStyle(context, 20, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (all.isNotEmpty)
                Text(
                  '$doneCount / ${all.length}',
                  style: numStyle(context, 16,
                      color: c.onSurfaceVariant, weight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  focusNode: focus,
                  onSubmitted: (_) => _add(s),
                  decoration: const InputDecoration(
                    hintText: 'Add a task for this day',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () => _add(s),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(52, 50),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          if (all.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => s.setHideDone(!s.hideDone),
                icon: Icon(
                  s.hideDone
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
                label: Text(
                    s.hideDone ? 'Show completed' : 'Hide completed'),
              ),
            ),
          const SizedBox(height: 4),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No tasks for this day yet.',
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
              ),
            )
          else if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'All done for this day.',
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
              ),
            )
          else
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) Divider(height: 1, color: c.outline),
              _TaskRow(task: visible[i]),
            ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppStore>();
    final c = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () => s.toggleTask(task), // tap = done (or hidden if "Hide completed")
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                task.done
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                color: task.done ? c.primary : c.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                task.title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: task.done ? c.onSurfaceVariant : c.onSurface,
                  decoration: task.done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: Icon(Icons.close_rounded,
                  size: 20, color: c.onSurfaceVariant),
              onPressed: () => s.deleteTask(task),
            ),
          ],
        ),
      ),
    );
  }
}