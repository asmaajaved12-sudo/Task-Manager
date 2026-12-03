import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_note_storage.dart';

import 'focus_timer_screen.dart';
import 'task_checklists_screen.dart';
import 'task_focus_report_screen.dart';
import 'task_notes_screen.dart';

class TaskWorkspaceScreen extends StatefulWidget {
  final TaskModel task;

  const TaskWorkspaceScreen({super.key, required this.task});

  @override
  State<TaskWorkspaceScreen> createState() => _TaskWorkspaceScreenState();
}

class _TaskWorkspaceScreenState extends State<TaskWorkspaceScreen> {
  bool loading = true;

  String note = '';

  List<TaskChecklistItem> checklist = [];
  List<FocusSession> focusSessions = [];

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final String loadedNote = await TaskNoteStorage.getNote(
      widget.task.notificationId,
    );

    final List<TaskChecklistItem> loadedChecklist =
        await TaskChecklistStorage.getChecklist(widget.task.notificationId);

    final List<FocusSession> allSessions =
        await FocusSessionStorage.getSessions();

    final List<FocusSession> taskSessions = allSessions.where((session) {
      return session.taskId == widget.task.notificationId;
    }).toList();

    taskSessions.sort((first, second) {
      return second.completedAt.compareTo(first.completedAt);
    });

    if (!mounted) {
      return;
    }

    setState(() {
      note = loadedNote;
      checklist = loadedChecklist;
      focusSessions = taskSessions;
      loading = false;
    });
  }

  // ============================================================
  // METRICS
  // ============================================================

  int get completedChecklistItems {
    return checklist.where((item) {
      return item.completed;
    }).length;
  }

  double get checklistProgress {
    if (checklist.isEmpty) {
      return 0;
    }

    return completedChecklistItems / checklist.length;
  }

  int get totalFocusMinutes {
    return focusSessions.fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  String get totalFocusText {
    final int hours = totalFocusMinutes ~/ 60;

    final int minutes = totalFocusMinutes % 60;

    if (hours <= 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '${hours}h';
    }

    return '${hours}h ${minutes}m';
  }

  double get averageFocusMinutes {
    if (focusSessions.isEmpty) {
      return 0;
    }

    return totalFocusMinutes / focusSessions.length;
  }

  // ============================================================
  // DATE
  // ============================================================

  String _dateText(DateTime date) {
    return '${date.day} '
        '${_months[date.month - 1]} '
        '${date.year}';
  }

  String _dateTimeText(DateTime date) {
    final int hour12 = date.hour == 0
        ? 12
        : date.hour > 12
        ? date.hour - 12
        : date.hour;

    final String minute = date.minute.toString().padLeft(2, '0');

    final String period = date.hour >= 12 ? 'PM' : 'AM';

    return '${_dateText(date)} â€¢ '
        '$hour12:$minute $period';
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _openNote() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskNoteEditorScreen(task: widget.task),
      ),
    );

    await _load();
  }

  Future<void> _openChecklist() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskChecklistEditorScreen(task: widget.task),
      ),
    );

    await _load();
  }

  Future<void> _startFocus() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FocusTimerScreen(initialTask: widget.task),
      ),
    );

    await _load();
  }

  Future<void> _openFocusReport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFocusReportScreen(task: widget.task),
      ),
    );

    await _load();
  }

  Future<void> _openOriginalDetails() async {
    await Navigator.pushNamed(context, '/task-details', arguments: widget.task);

    await _load();
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18),

          const SizedBox(width: 9),

          Expanded(child: Text(title)),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ACTION CARD
  // ============================================================

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(child: Icon(icon)),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // FOCUS SESSION
  // ============================================================

  Widget _focusSessionCard(FocusSession session) {
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.timer_outlined)),

        title: Text(
          '${session.durationMinutes} min Focus',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        subtitle: Text(
          _dateTimeText(session.completedAt),
          style: const TextStyle(fontSize: 10),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final TaskModel task = widget.task;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Task Workspace',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Task Details',
            onPressed: _openOriginalDetails,
            icon: const Icon(Icons.open_in_new_outlined),
          ),

          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  // ============================================
                  // HEADER
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                task.title,
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  decoration: task.completed
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),

                            if (task.pinned)
                              const Icon(Icons.push_pin, size: 19),
                          ],
                        ),

                        if (task.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),

                          Text(
                            task.description,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              height: 1.4,
                            ),
                          ),
                        ],

                        const SizedBox(height: 13),

                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            Chip(
                              avatar: const Icon(
                                Icons.category_outlined,
                                size: 15,
                              ),
                              label: Text(task.category),
                            ),

                            Chip(
                              avatar: const Icon(Icons.flag_outlined, size: 15),
                              label: Text(task.priority),
                            ),

                            Chip(
                              avatar: Icon(
                                task.completed
                                    ? Icons.check_circle_outline
                                    : Icons.pending_outlined,
                                size: 15,
                              ),
                              label: Text(
                                task.completed ? 'Completed' : 'Pending',
                              ),
                            ),

                            if (task.repeat != 'None')
                              Chip(
                                avatar: const Icon(Icons.repeat, size: 15),
                                label: Text(task.repeat),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ============================================
                  // INFO
                  // ============================================
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      children: [
                        _infoRow(
                          icon: Icons.calendar_today_outlined,
                          title: 'Due Date',
                          value: _dateText(task.date),
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.schedule_outlined,
                          title: 'Due Time',
                          value: task.time,
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.checklist_outlined,
                          title: 'Checklist',
                          value: checklist.isEmpty
                              ? 'None'
                              : '$completedChecklistItems/${checklist.length}',
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.sticky_note_2_outlined,
                          title: 'Task Note',
                          value: note.trim().isEmpty
                              ? 'None'
                              : '${note.length} chars',
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.center_focus_strong_outlined,
                          title: 'Focus Sessions',
                          value: '${focusSessions.length}',
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.timer_outlined,
                          title: 'Total Focus',
                          value: totalFocusText,
                        ),

                        const Divider(height: 1),

                        _infoRow(
                          icon: Icons.analytics_outlined,
                          title: 'Average Focus',
                          value:
                              '${averageFocusMinutes.toStringAsFixed(1)} min',
                        ),
                      ],
                    ),
                  ),

                  if (checklist.isNotEmpty) ...[
                    const SizedBox(height: 12),

                    LinearProgressIndicator(
                      value: checklistProgress.clamp(0.0, 1.0).toDouble(),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // ============================================
                  // WORKSPACE
                  // ============================================
                  const Text(
                    'Workspace',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  _actionCard(
                    icon: Icons.sticky_note_2_outlined,
                    title: 'Task Note',
                    subtitle: note.trim().isEmpty
                        ? 'Add notes, ideas or progress updates.'
                        : note,
                    onTap: _openNote,
                  ),

                  _actionCard(
                    icon: Icons.checklist_outlined,
                    title: 'Checklist',
                    subtitle: checklist.isEmpty
                        ? 'Break this task into smaller steps.'
                        : '$completedChecklistItems of ${checklist.length} items completed.',
                    onTap: _openChecklist,
                  ),

                  _actionCard(
                    icon: Icons.center_focus_strong_outlined,
                    title: 'Start Focus',
                    subtitle:
                        'Open the Pomodoro timer with this task already selected.',
                    onTap: _startFocus,
                  ),

                  _actionCard(
                    icon: Icons.query_stats_outlined,
                    title: 'Task Focus Report',
                    subtitle: focusSessions.isEmpty
                        ? 'No Focus history yet. Open detailed task Focus analytics.'
                        : '${focusSessions.length} sessions â€¢ $totalFocusText total â€¢ ${averageFocusMinutes.toStringAsFixed(1)} min average',
                    onTap: _openFocusReport,
                  ),

                  _actionCard(
                    icon: Icons.assignment_outlined,
                    title: 'Original Task Details',
                    subtitle:
                        'Open existing task actions, editing and status controls.',
                    onTap: _openOriginalDetails,
                  ),

                  const SizedBox(height: 18),

                  // ============================================
                  // FOCUS HISTORY
                  // ============================================
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent Focus',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      if (focusSessions.isNotEmpty)
                        TextButton(
                          onPressed: _openFocusReport,
                          child: const Text('Full Report'),
                        ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  if (focusSessions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.hourglass_empty_outlined,
                            size: 42,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 8),

                          Text(
                            'No Focus Sessions Yet',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),

                          SizedBox(height: 3),

                          Text(
                            'Start a Focus session from this workspace.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 10),
                          ),
                        ],
                      ),
                    )
                  else
                    ...focusSessions.take(5).map(_focusSessionCard),

                  if (focusSessions.length > 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Center(
                        child: TextButton(
                          onPressed: _openFocusReport,
                          child: Text(
                            'View ${focusSessions.length - 5} more sessions',
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 15),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: Colors.blue,
                        ),

                        SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            'Task Workspace and Task Focus Report do not modify recurring links or reminder data. Core task actions remain inside Original Task Details.',
                            style: TextStyle(fontSize: 10, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
