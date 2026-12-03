import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/notification_service.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_storage.dart';

import 'focus_timer_screen.dart';
import 'task_checklists_screen.dart';

class FocusModeScreen extends StatefulWidget {
  const FocusModeScreen({super.key});

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  Timer? refreshTimer;

  bool loading = true;

  Map<int, List<TaskChecklistItem>> checklists = {};

  int currentIndex = 0;

  static const Duration dueSoonDuration = Duration(minutes: 60);

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadChecklists();

    refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _normalizeIndex();
      });
    });
  }

  // ============================================================
  // LOAD CHECKLISTS
  // ============================================================

  Future<void> _loadChecklists() async {
    final Map<int, List<TaskChecklistItem>> loaded =
        await TaskChecklistStorage.getAllChecklists();

    if (!mounted) {
      return;
    }

    setState(() {
      checklists = loaded;
      loading = false;

      _normalizeIndex();
    });
  }

  // ============================================================
  // DATE HELPERS
  // ============================================================

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  TimeOfDay _parseTime(String value) {
    try {
      final String trimmed = value.trim();

      if (trimmed.toUpperCase().contains('AM') ||
          trimmed.toUpperCase().contains('PM')) {
        final List<String> parts = trimmed.split(' ');

        if (parts.length < 2) {
          return TimeOfDay.now();
        }

        final List<String> timeParts = parts.first.split(':');

        if (timeParts.length < 2) {
          return TimeOfDay.now();
        }

        int hour = int.parse(timeParts[0]);

        final int minute = int.parse(timeParts[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> parts = trimmed.split(':');

      if (parts.length < 2) {
        return TimeOfDay.now();
      }

      return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  DateTime _dueDateTime(TaskModel task) {
    final TimeOfDay time = _parseTime(task.time);

    return DateTime(
      task.date.year,
      task.date.month,
      task.date.day,
      time.hour,
      time.minute,
    );
  }

  bool _isOverdue(TaskModel task) {
    if (task.completed) {
      return false;
    }

    return _dueDateTime(task).isBefore(DateTime.now());
  }

  bool _isDueSoon(TaskModel task) {
    if (task.completed) {
      return false;
    }

    final DateTime now = DateTime.now();

    final DateTime due = _dueDateTime(task);

    return due.isAfter(now) && !due.isAfter(now.add(dueSoonDuration));
  }

  // ============================================================
  // MY DAY TASKS
  // ============================================================

  List<TaskModel> get focusTasks {
    final DateTime now = DateTime.now();

    final List<TaskModel> tasks = taskList.where((task) {
      if (task.completed) {
        return false;
      }

      return task.pinned ||
          _isOverdue(task) ||
          _isDueSoon(task) ||
          _sameDay(task.date, now);
    }).toList();

    tasks.sort((first, second) {
      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      final bool firstOverdue = _isOverdue(first);

      final bool secondOverdue = _isOverdue(second);

      if (firstOverdue != secondOverdue) {
        return firstOverdue ? -1 : 1;
      }

      final bool firstDueSoon = _isDueSoon(first);

      final bool secondDueSoon = _isDueSoon(second);

      if (firstDueSoon != secondDueSoon) {
        return firstDueSoon ? -1 : 1;
      }

      return _dueDateTime(first).compareTo(_dueDateTime(second));
    });

    return tasks;
  }

  void _normalizeIndex() {
    final int length = focusTasks.length;

    if (length <= 0) {
      currentIndex = 0;
      return;
    }

    if (currentIndex >= length) {
      currentIndex = length - 1;
    }

    if (currentIndex < 0) {
      currentIndex = 0;
    }
  }

  // ============================================================
  // STATUS
  // ============================================================

  String _statusText(TaskModel task) {
    if (_isOverdue(task)) {
      return 'Overdue';
    }

    if (_isDueSoon(task)) {
      final int minutes = _dueDateTime(
        task,
      ).difference(DateTime.now()).inMinutes;

      if (minutes <= 1) {
        return 'Due in 1 min';
      }

      return 'Due in $minutes mins';
    }

    if (_sameDay(task.date, DateTime.now())) {
      return 'Today';
    }

    if (task.pinned) {
      return 'Pinned';
    }

    return 'Focus';
  }

  Color _statusColor(TaskModel task) {
    if (_isOverdue(task)) {
      return Colors.red;
    }

    if (_isDueSoon(task)) {
      return Colors.orange;
    }

    return Theme.of(context).colorScheme.primary;
  }

  // ============================================================
  // CHECKLIST PROGRESS
  // ============================================================

  List<TaskChecklistItem> _itemsFor(TaskModel task) {
    return checklists[task.notificationId] ?? [];
  }

  int _completedChecklistCount(TaskModel task) {
    return _itemsFor(task).where((item) {
      return item.completed;
    }).length;
  }

  double _checklistProgress(TaskModel task) {
    final List<TaskChecklistItem> items = _itemsFor(task);

    if (items.isEmpty) {
      return 0;
    }

    return _completedChecklistCount(task) / items.length;
  }

  // ============================================================
  // REMINDER HELPER
  // ============================================================

  Future<void> _scheduleTaskIfNeeded(TaskModel task) async {
    final DateTime due = _dueDateTime(task);

    if (!due.isAfter(DateTime.now())) {
      return;
    }

    final bool enabled = await NotificationService.areNotificationsEnabled();

    if (!enabled) {
      return;
    }

    await NotificationService.scheduleTaskReminder(
      id: task.notificationId,
      title: task.title,
      description: task.description,
      scheduledDateTime: due,
    );
  }

  // ============================================================
  // COMPLETE
  // ============================================================

  Future<void> _completeTask(TaskModel task) async {
    if (task.completed) {
      return;
    }

    final DateTime? oldCompletedAt = task.completedAt;

    task.completed = true;
    task.completedAt = DateTime.now();

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      _normalizeIndex();
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          task.repeat == 'None'
              ? '"${task.title}" completed.'
              : '"${task.title}" completed. Next occurrence created.',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoCompletion(task, oldCompletedAt);
          },
        ),
      ),
    );
  }

  // ============================================================
  // UNDO COMPLETION
  // ============================================================

  Future<void> _undoCompletion(TaskModel task, DateTime? oldCompletedAt) async {
    task.completed = false;
    task.completedAt = oldCompletedAt;

    await TaskStorage.saveTasks();

    await _scheduleTaskIfNeeded(task);

    if (!mounted) {
      return;
    }

    setState(() {
      _normalizeIndex();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${task.title}" restored to Pending.')),
    );
  }

  // ============================================================
  // SNOOZE
  // ============================================================

  Future<void> _showSnoozeOptions(TaskModel task) async {
    final Duration? duration = await showModalBottomSheet<Duration>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Snooze Task',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),

              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('10 minutes'),
                onTap: () {
                  Navigator.pop(sheetContext, const Duration(minutes: 10));
                },
              ),

              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('30 minutes'),
                onTap: () {
                  Navigator.pop(sheetContext, const Duration(minutes: 30));
                },
              ),

              ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('1 hour'),
                onTap: () {
                  Navigator.pop(sheetContext, const Duration(hours: 1));
                },
              ),

              ListTile(
                leading: const Icon(Icons.wb_sunny_outlined),
                title: const Text('Tomorrow at 9:00 AM'),
                onTap: () {
                  final DateTime now = DateTime.now();

                  final DateTime tomorrowNine = DateTime(
                    now.year,
                    now.month,
                    now.day + 1,
                    9,
                  );

                  Navigator.pop(sheetContext, tomorrowNine.difference(now));
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (duration == null) {
      return;
    }

    await _snoozeTask(task, duration);
  }

  Future<void> _snoozeTask(TaskModel task, Duration duration) async {
    final DateTime oldDate = task.date;

    final String oldTime = task.time;

    final DateTime newDue = DateTime.now().add(duration);

    task.date = DateTime(newDue.year, newDue.month, newDue.day);

    task.time = TimeOfDay.fromDateTime(newDue).format(context);

    await NotificationService.cancelNotification(task.notificationId);

    await TaskStorage.saveTasks();

    await _scheduleTaskIfNeeded(task);

    if (!mounted) {
      return;
    }

    setState(() {
      _normalizeIndex();
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" snoozed.'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            task.date = oldDate;

            task.time = oldTime;

            await NotificationService.cancelNotification(task.notificationId);

            await TaskStorage.saveTasks();

            await _scheduleTaskIfNeeded(task);

            if (!mounted) {
              return;
            }

            setState(() {
              _normalizeIndex();
            });
          },
        ),
      ),
    );
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _openDetails(TaskModel task) async {
    await Navigator.pushNamed(context, '/task-details', arguments: task);

    await _loadChecklists();
  }

  Future<void> _openChecklist(TaskModel task) async {
    // Safety fix:
    // Open the verified checklist dashboard instead of relying
    // on a specific direct-editor implementation.
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TaskChecklistsScreen()),
    );

    await _loadChecklists();
  }

  Future<void> _openTimer([TaskModel? task]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FocusTimerScreen(initialTask: task)),
    );

    await _loadChecklists();
  }

  // ============================================================
  // PREVIOUS / NEXT
  // ============================================================

  void _previous() {
    if (focusTasks.isEmpty || currentIndex <= 0) {
      return;
    }

    setState(() {
      currentIndex--;
    });
  }

  void _next() {
    if (focusTasks.isEmpty || currentIndex >= focusTasks.length - 1) {
      return;
    }

    setState(() {
      currentIndex++;
    });
  }

  // ============================================================
  // BADGE
  // ============================================================

  Widget _badge({required String text, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13),

          const SizedBox(width: 4),

          Text(
            text,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FOCUS CARD
  // ============================================================

  Widget _focusCard(TaskModel task) {
    final List<TaskChecklistItem> items = _itemsFor(task);

    final Color statusColor = _statusColor(task);

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusText(task),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                const Spacer(),

                if (task.pinned) const Icon(Icons.push_pin, size: 18),
              ],
            ),

            const SizedBox(height: 15),

            Text(
              task.title,
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),

            if (task.description.trim().isNotEmpty) ...[
              const SizedBox(height: 8),

              Text(
                task.description,
                style: const TextStyle(color: Colors.grey, height: 1.4),
              ),
            ],

            const SizedBox(height: 16),

            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _badge(text: task.category, icon: Icons.category_outlined),

                _badge(text: task.priority, icon: Icons.flag_outlined),

                _badge(text: task.time, icon: Icons.schedule_outlined),

                if (task.repeat != 'None')
                  _badge(text: task.repeat, icon: Icons.repeat_outlined),
              ],
            ),

            if (items.isNotEmpty) ...[
              const SizedBox(height: 18),

              Row(
                children: [
                  const Icon(Icons.checklist_outlined, size: 17),

                  const SizedBox(width: 6),

                  Expanded(
                    child: LinearProgressIndicator(
                      value: _checklistProgress(task),
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),

                  const SizedBox(width: 8),

                  Text(
                    '${_completedChecklistCount(task)} / ${items.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: () {
                  _openTimer(task);
                },
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Start Focus Timer'),
              ),
            ),

            const SizedBox(height: 9),

            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      _completeTask(task);
                    },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Complete'),
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _showSnoozeOptions(task);
                    },
                    icon: const Icon(Icons.snooze),
                    label: const Text('Snooze'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _openChecklist(task);
                    },
                    icon: const Icon(Icons.checklist_outlined),
                    label: const Text('Checklist'),
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _openDetails(task);
                    },
                    icon: const Icon(Icons.open_in_new_outlined),
                    label: const Text('Details'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // QUEUE
  // ============================================================

  Widget _queue(List<TaskModel> tasks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Focus Queue',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),

            Text('${tasks.length}', style: const TextStyle(color: Colors.grey)),
          ],
        ),

        const SizedBox(height: 8),

        ...List.generate(tasks.length, (index) {
          final TaskModel task = tasks[index];

          final bool active = index == currentIndex;

          return Card(
            color: active
                ? Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.45)
                : null,
            child: ListTile(
              onTap: () {
                setState(() {
                  currentIndex = index;
                });
              },
              leading: CircleAvatar(child: Text('${index + 1}')),
              title: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: active ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              subtitle: Text(
                '${_statusText(task)} â€¢ ${task.time}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: active
                  ? const Icon(Icons.radio_button_checked)
                  : const Icon(Icons.chevron_right),
            ),
          );
        }),
      ],
    );
  }

  // ============================================================
  // EMPTY
  // ============================================================

  Widget _empty() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(25),
      children: [
        const SizedBox(height: 80),

        const Icon(Icons.check_circle_outline, size: 80, color: Colors.green),

        const SizedBox(height: 16),

        const Text(
          'You are clear for today',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 7),

        const Text(
          'No overdue, due-soon, pinned or remaining tasks for today.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),

        const SizedBox(height: 25),

        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: () {
              _openTimer();
            },
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Open Focus Timer'),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<TaskModel> tasks = focusTasks;

    _normalizeIndex();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus Mode',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Focus Timer',
            onPressed: () {
              _openTimer(tasks.isEmpty ? null : tasks[currentIndex]);
            },
            icon: const Icon(Icons.timer_outlined),
          ),

          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadChecklists,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadChecklists,
              child: tasks.isEmpty
                  ? _empty()
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.center_focus_strong_outlined),

                              const SizedBox(width: 9),

                              Expanded(
                                child: Text(
                                  '${tasks.length} ${tasks.length == 1 ? 'task needs' : 'tasks need'} your attention',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),

                              IconButton(
                                tooltip: 'Focus Timer',
                                onPressed: () {
                                  _openTimer(tasks[currentIndex]);
                                },
                                icon: const Icon(Icons.timer_outlined),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        _focusCard(tasks[currentIndex]),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: currentIndex > 0 ? _previous : null,
                                icon: const Icon(Icons.chevron_left),
                                label: const Text('Previous'),
                              ),
                            ),

                            const SizedBox(width: 8),

                            Text(
                              '${currentIndex + 1} / ${tasks.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),

                            const SizedBox(width: 8),

                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: currentIndex < tasks.length - 1
                                    ? _next
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                                label: const Text('Next'),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 25),

                        _queue(tasks),
                      ],
                    ),
            ),
    );
  }

  @override
  void dispose() {
    refreshTimer?.cancel();

    super.dispose();
  }
}
