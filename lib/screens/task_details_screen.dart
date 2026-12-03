import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_storage.dart';
import '../services/notification_service.dart';

class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({super.key});

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  TaskModel? task;

  bool initialized = false;

  Timer? _refreshTimer;

  static const Duration _dueSoonDuration = Duration(minutes: 60);

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _startRefreshTimer();
  }

  // ============================================================
  // LOAD TASK
  // ============================================================

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (initialized) {
      return;
    }

    final Object? arguments = ModalRoute.of(context)?.settings.arguments;

    if (arguments is TaskModel) {
      task = arguments;
    }

    initialized = true;
  }

  // ============================================================
  // REFRESH
  // ============================================================

  void _startRefreshTimer() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      setState(() {});
    });
  }

  // ============================================================
  // TIME
  // ============================================================

  TimeOfDay _parseTime(String value) {
    try {
      final String time = value.trim();

      if (time.toUpperCase().contains('AM') ||
          time.toUpperCase().contains('PM')) {
        final List<String> parts = time.split(' ');

        if (parts.length < 2) {
          return TimeOfDay.now();
        }

        final List<String> pieces = parts[0].split(':');

        if (pieces.length < 2) {
          return TimeOfDay.now();
        }

        int hour = int.parse(pieces[0]);

        final int minute = int.parse(pieces[1]);

        final String period = parts[1].toUpperCase();

        if (period == 'PM' && hour != 12) {
          hour += 12;
        }

        if (period == 'AM' && hour == 12) {
          hour = 0;
        }

        return TimeOfDay(hour: hour, minute: minute);
      }

      final List<String> pieces = time.split(':');

      if (pieces.length < 2) {
        return TimeOfDay.now();
      }

      return TimeOfDay(
        hour: int.parse(pieces[0]),
        minute: int.parse(pieces[1]),
      );
    } catch (_) {
      return TimeOfDay.now();
    }
  }

  // ============================================================
  // DUE DATE TIME
  // ============================================================

  DateTime _dueDateTime(TaskModel current) {
    final TimeOfDay time = _parseTime(current.time);

    return DateTime(
      current.date.year,
      current.date.month,
      current.date.day,
      time.hour,
      time.minute,
    );
  }

  // ============================================================
  // STATUS
  // ============================================================

  bool _isOverdue(TaskModel current) {
    if (current.completed) {
      return false;
    }

    return _dueDateTime(current).isBefore(DateTime.now());
  }

  bool _isDueSoon(TaskModel current) {
    if (current.completed) {
      return false;
    }

    final DateTime now = DateTime.now();

    final DateTime due = _dueDateTime(current);

    if (!due.isAfter(now)) {
      return false;
    }

    return due.difference(now) <= _dueSoonDuration;
  }

  String _dueSoonText(TaskModel current) {
    final Duration remaining = _dueDateTime(current).difference(DateTime.now());

    final int minutes = remaining.inMinutes;

    if (minutes <= 0) {
      return 'Due now';
    }

    if (minutes == 1) {
      return 'Due in 1 minute';
    }

    if (minutes < 60) {
      return 'Due in $minutes minutes';
    }

    return 'Due in 1 hour';
  }

  // ============================================================
  // RECURRING
  // ============================================================

  bool _isRecurring(TaskModel current) {
    return current.repeat == 'Daily' ||
        current.repeat == 'Weekly' ||
        current.repeat == 'Monthly';
  }

  String _repeatText(TaskModel current) {
    switch (current.repeat) {
      case 'Daily':
        return 'Repeats every day';

      case 'Weekly':
        return 'Repeats every week';

      case 'Monthly':
        return 'Repeats every month';

      default:
        return 'One-time task';
    }
  }

  IconData _repeatIcon(TaskModel current) {
    switch (current.repeat) {
      case 'Daily':
        return Icons.today_outlined;

      case 'Weekly':
        return Icons.view_week_outlined;

      case 'Monthly':
        return Icons.calendar_month_outlined;

      default:
        return Icons.looks_one_outlined;
    }
  }

  // ============================================================
  // FIND TASK
  // ============================================================

  TaskModel? _findTaskByNotificationId(int notificationId) {
    for (final TaskModel item in taskList) {
      if (item.notificationId == notificationId) {
        return item;
      }
    }

    return null;
  }

  // ============================================================
  // CHAIN
  // ============================================================

  List<TaskModel> _currentAndFutureChain(TaskModel start) {
    final List<TaskModel> result = [];

    final Set<int> visited = {};

    TaskModel? current = start;

    while (current != null) {
      if (visited.contains(current.notificationId)) {
        break;
      }

      visited.add(current.notificationId);

      result.add(current);

      final int? nextId = current.generatedNextNotificationId;

      if (nextId == null) {
        break;
      }

      current = _findTaskByNotificationId(nextId);
    }

    return result;
  }

  // ============================================================
  // NEXT DATE
  // ============================================================

  DateTime _nextRecurringDate(TaskModel current) {
    final DateTime date = current.date;

    if (current.repeat == 'Daily') {
      return DateTime(date.year, date.month, date.day + 1);
    }

    if (current.repeat == 'Weekly') {
      return DateTime(date.year, date.month, date.day + 7);
    }

    if (current.repeat == 'Monthly') {
      return _nextMonthDate(date);
    }

    return date;
  }

  DateTime _nextMonthDate(DateTime currentDate) {
    int year = currentDate.year;

    int month = currentDate.month + 1;

    if (month > 12) {
      month = 1;
      year++;
    }

    final int lastDay = DateTime(year, month + 1, 0).day;

    final int day = currentDate.day > lastDay ? lastDay : currentDate.day;

    return DateTime(year, month, day);
  }

  // ============================================================
  // ENSURE NEXT
  // ============================================================

  Future<TaskModel?> _ensureNextOccurrence(TaskModel current) async {
    if (!_isRecurring(current)) {
      return null;
    }

    final int? existingId = current.generatedNextNotificationId;

    if (existingId != null) {
      final TaskModel? existing = _findTaskByNotificationId(existingId);

      if (existing != null) {
        return existing;
      }
    }

    final TaskModel next = TaskModel(
      title: current.title,
      description: current.description,
      category: current.category,
      date: _nextRecurringDate(current),
      time: current.time,
      priority: current.priority,
      repeat: current.repeat,
      completed: false,
    );

    taskList.add(next);

    current.generatedNextNotificationId = next.notificationId;

    return next;
  }

  // ============================================================
  // REMINDER
  // ============================================================

  Future<void> _restoreReminder(TaskModel current) async {
    final DateTime due = _dueDateTime(current);

    if (due.isAfter(DateTime.now())) {
      await NotificationService.scheduleTaskReminder(
        id: current.notificationId,
        title: current.title,
        description: current.description,
        scheduledDateTime: due,
      );
    }
  }

  // ============================================================
  // COMPLETE
  // ============================================================

  Future<void> _completeTask() async {
    if (task == null || task!.completed) {
      return;
    }

    final TaskModel current = task!;

    final bool recurring = _isRecurring(current);

    setState(() {
      current.completed = true;

      current.completedAt = DateTime.now();
    });

    await NotificationService.cancelNotification(current.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          recurring
              ? '"${current.title}" completed. Next ${current.repeat.toLowerCase()} occurrence created.'
              : '"${current.title}" completed',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoCompletedTask(current);
          },
        ),
      ),
    );
  }

  // ============================================================
  // UNDO COMPLETE
  // ============================================================

  Future<void> _undoCompletedTask(TaskModel current) async {
    current.completed = false;

    current.completedAt = null;

    await _restoreReminder(current);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${current.title}" restored to Pending')),
    );
  }

  // ============================================================
  // MARK PENDING
  // ============================================================

  Future<void> _markPending() async {
    if (task == null || !task!.completed) {
      return;
    }

    final TaskModel current = task!;

    final DateTime? previousCompletedAt = current.completedAt;

    setState(() {
      current.completed = false;

      current.completedAt = null;
    });

    await _restoreReminder(current);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${current.title}" marked as Pending'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoPendingChange(current, previousCompletedAt);
          },
        ),
      ),
    );
  }

  // ============================================================
  // UNDO PENDING
  // ============================================================

  Future<void> _undoPendingChange(
    TaskModel current,
    DateTime? previousCompletedAt,
  ) async {
    current.completed = true;

    current.completedAt = previousCompletedAt ?? DateTime.now();

    await NotificationService.cancelNotification(current.notificationId);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${current.title}" restored to Completed')),
    );
  }

  // ============================================================
  // TOGGLE
  // ============================================================

  Future<void> _toggleComplete() async {
    if (task == null) {
      return;
    }

    if (task!.completed) {
      await _markPending();
    } else {
      await _completeTask();
    }
  }

  // ============================================================
  // DUPLICATE
  // ============================================================

  Future<void> _duplicateTask() async {
    if (task == null) {
      return;
    }

    await Navigator.pushNamed(
      context,
      '/add-task',
      arguments: {'duplicateTask': task!},
    );

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // STOP REPEATING
  // ============================================================

  Future<void> _stopRepeating() async {
    if (task == null) {
      return;
    }

    final TaskModel current = task!;

    if (!_isRecurring(current)) {
      return;
    }

    if (current.completed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open the next pending occurrence to stop repeating.'),
        ),
      );

      return;
    }

    final String previousRepeat = current.repeat;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Stop Repeating?'),
          content: Text('"${current.title}" will become a one-time task.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Stop Repeating'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      current.repeat = 'None';

      current.generatedNextNotificationId = null;
    });

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${current.title}" is now a one-time task.'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            current.repeat = previousRepeat;

            await TaskStorage.saveTasks();

            if (!mounted) {
              return;
            }

            setState(() {});
          },
        ),
      ),
    );
  }

  // ============================================================
  // EDIT
  // ============================================================

  Future<void> _editTask() async {
    if (task == null) {
      return;
    }

    final TaskModel current = task!;

    // One-time task
    if (!_isRecurring(current)) {
      await Navigator.pushNamed(context, '/add-task', arguments: current);

      if (!mounted) {
        return;
      }

      setState(() {});

      return;
    }

    // Recurring edit scope
    final String? result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Edit Recurring Task',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 6),

                Text(
                  '"${current.title}" repeats ${current.repeat.toLowerCase()}.',
                  style: const TextStyle(color: Colors.grey),
                ),

                const SizedBox(height: 16),

                ListTile(
                  leading: const Icon(
                    Icons.edit_note_outlined,
                    color: Color(0xFF2456DF),
                  ),
                  title: const Text('This Occurrence'),
                  subtitle: const Text('Edit only this task occurrence.'),
                  onTap: () {
                    Navigator.pop(sheetContext, 'occurrence');
                  },
                ),

                ListTile(
                  leading: const Icon(Icons.repeat, color: Color(0xFF7B3FE4)),
                  title: const Text('This & Future'),
                  subtitle: const Text(
                    'Apply changes from this occurrence forward.',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext, 'future');
                  },
                ),

                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) {
      return;
    }

    if (result == 'occurrence') {
      await Navigator.pushNamed(context, '/add-task', arguments: current);
    } else if (result == 'future') {
      await Navigator.pushNamed(
        context,
        '/add-task',
        arguments: {'editingTask': current, 'editFuture': true},
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteTask() async {
    if (task == null) {
      return;
    }

    final TaskModel current = task!;

    if (!_isRecurring(current)) {
      await _deleteOneTime(current);

      return;
    }

    await _showRecurringDeleteOptions(current);
  }

  // ============================================================
  // DELETE ONE-TIME
  // ============================================================

  Future<void> _deleteOneTime(TaskModel current) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Task?'),
          content: Text('Delete "${current.title}" permanently?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await NotificationService.cancelNotification(current.notificationId);

    taskList.remove(current);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    Navigator.pop(context);
  }

  // ============================================================
  // RECURRING DELETE OPTIONS
  // ============================================================

  Future<void> _showRecurringDeleteOptions(TaskModel current) async {
    final String? result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delete Recurring Task',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 6),

                Text(
                  '"${current.title}" repeats ${current.repeat.toLowerCase()}.',
                ),

                const SizedBox(height: 16),

                ListTile(
                  leading: const Icon(Icons.event_busy_outlined),
                  title: const Text('This Occurrence'),
                  subtitle: const Text(
                    'Delete this occurrence and continue the series.',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext, 'occurrence');
                  },
                ),

                ListTile(
                  leading: const Icon(
                    Icons.delete_sweep_outlined,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'This & Future',
                    style: TextStyle(color: Colors.red),
                  ),
                  subtitle: const Text(
                    'Delete this and linked future occurrences.',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext, 'future');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result == 'occurrence') {
      await _deleteThisOccurrence(current);
    } else if (result == 'future') {
      await _deleteThisAndFuture(current);
    }
  }

  // ============================================================
  // DELETE THIS OCCURRENCE
  // ============================================================

  Future<void> _deleteThisOccurrence(TaskModel current) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete This Occurrence?'),
          content: const Text('The repeating series will continue.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final TaskModel? next = await _ensureNextOccurrence(current);

    await NotificationService.cancelNotification(current.notificationId);

    taskList.remove(current);

    await TaskStorage.saveTasks();

    if (next != null) {
      await _restoreReminder(next);
    }

    if (!mounted) {
      return;
    }

    Navigator.pop(context);
  }

  // ============================================================
  // DELETE THIS AND FUTURE
  // ============================================================

  Future<void> _deleteThisAndFuture(TaskModel current) async {
    final List<TaskModel> chain = _currentAndFutureChain(current);

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete This & Future?'),
          content: const Text(
            'This occurrence and linked future occurrences will be deleted. Past history will stay.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final Set<int> ids = chain.map((item) => item.notificationId).toSet();

    for (final TaskModel item in chain) {
      await NotificationService.cancelNotification(item.notificationId);
    }

    taskList.removeWhere((item) => ids.contains(item.notificationId));

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    Navigator.pop(context);
  }

  // ============================================================
  // DISPLAY
  // ============================================================

  String _completionText(DateTime date) {
    final TimeOfDay time = TimeOfDay.fromDateTime(date);

    return '${date.day}/${date.month}/${date.year} at ${time.format(context)}';
  }

  String _statusText(TaskModel current) {
    if (current.completed) {
      return 'Completed';
    }

    if (_isOverdue(current)) {
      return 'Overdue';
    }

    if (_isDueSoon(current)) {
      return _dueSoonText(current);
    }

    return 'Pending';
  }

  IconData _statusIcon(TaskModel current) {
    if (current.completed) {
      return Icons.task_alt;
    }

    if (_isOverdue(current)) {
      return Icons.warning_amber_rounded;
    }

    if (_isDueSoon(current)) {
      return Icons.timer_outlined;
    }

    return Icons.pending_actions;
  }

  Color _statusColor(TaskModel current) {
    if (current.completed) {
      return const Color(0xFF087A55);
    }

    if (_isOverdue(current)) {
      return Colors.red;
    }

    if (_isDueSoon(current)) {
      return const Color(0xFFE65100);
    }

    return const Color(0xFF2456DF);
  }

  Color _priorityColor(String value) {
    switch (value.toLowerCase()) {
      case 'high':
        return const Color(0xFFD00000);
      case 'medium':
        return const Color(0xFFB06A00);
      default:
        return const Color(0xFF087A55);
    }
  }

  Color _categoryColor(String value) {
    switch (value.toLowerCase()) {
      case 'work':
        return const Color(0xFF2456DF);
      case 'study':
        return const Color(0xFF7B3FE4);
      case 'personal':
        return const Color(0xFF00897B);
      default:
        return Colors.grey;
    }
  }

  // ============================================================
  // BADGE
  // ============================================================

  Widget _badge({required String text, required Color color, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INFO TILE
  // ============================================================

  Widget _infoTile({
    required IconData icon,
    required String title,
    required String value,
    Color? iconColor,
  }) {
    final Color color = iconColor ?? Theme.of(context).colorScheme.primary;

    return Card(
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(title),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(value),
        ),
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _refreshTimer?.cancel();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Task Details')),
        body: const Center(child: Text('Task not found.')),
      );
    }

    final TaskModel current = task!;

    final Color statusColor = _statusColor(current);

    final bool recurring = _isRecurring(current);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Details'),
        actions: [
          IconButton(
            tooltip: 'Duplicate Task',
            onPressed: _duplicateTask,
            icon: const Icon(Icons.copy_outlined),
          ),

          IconButton(
            tooltip: 'Edit Task',
            onPressed: _editTask,
            icon: const Icon(Icons.edit_outlined),
          ),

          IconButton(
            tooltip: 'Delete Task',
            onPressed: _deleteTask,
            icon: const Icon(Icons.delete_outline, color: Colors.red),
          ),
        ],
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 35),
        children: [
          // ====================================================
          // STATUS
          // ====================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: statusColor.withValues(alpha: 0.20)),
            ),
            child: Row(
              children: [
                Icon(_statusIcon(current), color: statusColor, size: 30),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Current Status',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),

                      Text(
                        _statusText(current),
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                if (recurring)
                  const Icon(Icons.repeat, color: Color(0xFF7B3FE4)),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ====================================================
          // TITLE
          // ====================================================
          Text(
            current.title,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              decoration: current.completed ? TextDecoration.lineThrough : null,
              color: current.completed ? Colors.grey : null,
            ),
          ),

          if (current.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),

            Text(
              current.description,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: Colors.grey,
              ),
            ),
          ],

          const SizedBox(height: 18),

          // ====================================================
          // BADGES
          // ====================================================
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _badge(
                text: current.category,
                color: _categoryColor(current.category),
              ),

              _badge(
                text: current.priority,
                color: _priorityColor(current.priority),
              ),

              _badge(text: _statusText(current), color: statusColor),

              if (recurring)
                _badge(
                  text: current.repeat,
                  color: const Color(0xFF7B3FE4),
                  icon: Icons.repeat,
                ),
            ],
          ),

          const SizedBox(height: 22),

          // ====================================================
          // INFO
          // ====================================================
          _infoTile(
            icon: Icons.category_outlined,
            title: 'Category',
            value: current.category,
            iconColor: _categoryColor(current.category),
          ),

          const SizedBox(height: 8),

          _infoTile(
            icon: Icons.flag_outlined,
            title: 'Priority',
            value: current.priority,
            iconColor: _priorityColor(current.priority),
          ),

          const SizedBox(height: 8),

          _infoTile(
            icon: Icons.calendar_month_outlined,
            title: 'Due Date',
            value:
                '${current.date.day}/${current.date.month}/${current.date.year}',
          ),

          const SizedBox(height: 8),

          _infoTile(
            icon: Icons.schedule_outlined,
            title: 'Due Time',
            value: current.time,
          ),

          const SizedBox(height: 8),

          _infoTile(
            icon: _repeatIcon(current),
            title: 'Repeat',
            value: _repeatText(current),
            iconColor: recurring ? const Color(0xFF7B3FE4) : Colors.grey,
          ),

          const SizedBox(height: 8),

          _infoTile(
            icon: _statusIcon(current),
            title: 'Status',
            value: _statusText(current),
            iconColor: statusColor,
          ),

          if (current.completed && current.completedAt != null) ...[
            const SizedBox(height: 8),

            _infoTile(
              icon: Icons.history,
              title: 'Completed At',
              value: _completionText(current.completedAt!),
              iconColor: const Color(0xFF087A55),
            ),
          ],

          const SizedBox(height: 25),

          // ====================================================
          // COMPLETE / PENDING
          // ====================================================
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: _toggleComplete,
              icon: Icon(
                current.completed ? Icons.undo : Icons.check_circle_outline,
              ),
              label: Text(
                current.completed ? 'Mark as Pending' : 'Mark as Completed',
              ),
            ),
          ),

          // ====================================================
          // STOP REPEAT
          // ====================================================
          if (recurring && !current.completed) ...[
            const SizedBox(height: 12),

            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _stopRepeating,
                icon: const Icon(Icons.repeat_on_outlined),
                label: const Text('Stop Repeating'),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // ====================================================
          // DUPLICATE
          // ====================================================
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _duplicateTask,
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Duplicate Task'),
            ),
          ),

          const SizedBox(height: 12),

          // ====================================================
          // EDIT
          // ====================================================
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _editTask,
              icon: const Icon(Icons.edit_outlined),
              label: Text(recurring ? 'Edit Recurring Task' : 'Edit Task'),
            ),
          ),

          const SizedBox(height: 12),

          // ====================================================
          // DELETE
          // ====================================================
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
              ),
              onPressed: _deleteTask,
              icon: const Icon(Icons.delete_outline),
              label: Text(recurring ? 'Delete Recurring Task' : 'Delete Task'),
            ),
          ),
        ],
      ),
    );
  }
}
