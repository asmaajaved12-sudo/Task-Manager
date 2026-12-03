import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_note_storage.dart';

import 'task_workspace_screen.dart';

class TaskWorkspaceCenterScreen extends StatefulWidget {
  const TaskWorkspaceCenterScreen({super.key});

  @override
  State<TaskWorkspaceCenterScreen> createState() =>
      _TaskWorkspaceCenterScreenState();
}

class _TaskWorkspaceCenterScreenState extends State<TaskWorkspaceCenterScreen> {
  final TextEditingController searchController = TextEditingController();

  bool loading = true;

  String searchText = '';
  String selectedFilter = 'All';

  Map<int, String> notes = {};

  Map<int, List<TaskChecklistItem>> checklists = {};

  List<FocusSession> focusSessions = [];

  static const List<String> filters = [
    'All',
    'Active',
    'Notes',
    'Checklist',
    'Focus',
  ];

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
    final Map<int, String> loadedNotes = await TaskNoteStorage.getAllNotes();

    final Map<int, List<TaskChecklistItem>> loadedChecklists =
        await TaskChecklistStorage.getAllChecklists();

    final List<FocusSession> loadedFocus =
        await FocusSessionStorage.getSessions();

    if (!mounted) {
      return;
    }

    setState(() {
      notes = loadedNotes;
      checklists = loadedChecklists;
      focusSessions = loadedFocus;
      loading = false;
    });
  }

  // ============================================================
  // TASK FOCUS SESSIONS
  // ============================================================

  List<FocusSession> _taskFocusSessions(TaskModel task) {
    return focusSessions.where((session) {
      return session.taskId == task.notificationId;
    }).toList();
  }

  // ============================================================
  // TASK FOCUS MINUTES
  // ============================================================

  int _taskFocusMinutes(TaskModel task) {
    return _taskFocusSessions(task).fold<int>(0, (total, session) {
      return total + session.durationMinutes;
    });
  }

  // ============================================================
  // HAS DATA
  // ============================================================

  bool _hasNote(TaskModel task) {
    return (notes[task.notificationId] ?? '').trim().isNotEmpty;
  }

  bool _hasChecklist(TaskModel task) {
    return (checklists[task.notificationId] ?? const <TaskChecklistItem>[])
        .isNotEmpty;
  }

  bool _hasFocus(TaskModel task) {
    return _taskFocusSessions(task).isNotEmpty;
  }

  // ============================================================
  // WORKSPACE SCORE
  // ============================================================

  int _workspaceScore(TaskModel task) {
    int score = 0;

    if (_hasNote(task)) {
      score += 1;
    }

    if (_hasChecklist(task)) {
      score += 2;
    }

    if (_hasFocus(task)) {
      score += 3;
    }

    if (task.pinned) {
      score += 2;
    }

    return score;
  }

  // ============================================================
  // FILTERED TASKS
  // ============================================================

  List<TaskModel> get filteredTasks {
    final String search = searchText.trim().toLowerCase();

    final List<TaskModel> result = taskList.where((task) {
      if (selectedFilter == 'Active' && task.completed) {
        return false;
      }

      if (selectedFilter == 'Notes' && !_hasNote(task)) {
        return false;
      }

      if (selectedFilter == 'Checklist' && !_hasChecklist(task)) {
        return false;
      }

      if (selectedFilter == 'Focus' && !_hasFocus(task)) {
        return false;
      }

      if (search.isEmpty) {
        return true;
      }

      final String note = notes[task.notificationId] ?? '';

      final List<TaskChecklistItem> items =
          checklists[task.notificationId] ?? const [];

      final bool taskMatch =
          task.title.toLowerCase().contains(search) ||
          task.description.toLowerCase().contains(search) ||
          task.category.toLowerCase().contains(search) ||
          task.priority.toLowerCase().contains(search);

      final bool noteMatch = note.toLowerCase().contains(search);

      final bool checklistMatch = items.any((item) {
        return item.text.toLowerCase().contains(search);
      });

      return taskMatch || noteMatch || checklistMatch;
    }).toList();

    result.sort((first, second) {
      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      if (first.completed != second.completed) {
        return first.completed ? 1 : -1;
      }

      final int scoreCompare = _workspaceScore(
        second,
      ).compareTo(_workspaceScore(first));

      if (scoreCompare != 0) {
        return scoreCompare;
      }

      final int dateCompare = first.date.compareTo(second.date);

      if (dateCompare != 0) {
        return dateCompare;
      }

      return first.title.toLowerCase().compareTo(second.title.toLowerCase());
    });

    return result;
  }

  // ============================================================
  // SUMMARY COUNTS
  // ============================================================

  int get tasksWithNotes {
    return taskList.where(_hasNote).length;
  }

  int get tasksWithChecklists {
    return taskList.where(_hasChecklist).length;
  }

  int get tasksWithFocus {
    return taskList.where(_hasFocus).length;
  }

  // ============================================================
  // DATE
  // ============================================================

  String _dateText(DateTime date) {
    return '${date.day} '
        '${_months[date.month - 1]} '
        '${date.year}';
  }

  // ============================================================
  // OPEN WORKSPACE
  // ============================================================

  Future<void> _openWorkspace(TaskModel task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskWorkspaceScreen(task: task)),
    );

    await _load();
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _filterChip(String filter) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        label: Text(filter),

        selected: selectedFilter == filter,

        onSelected: (_) {
          setState(() {
            selectedFilter = filter;
          });
        },
      ),
    );
  }

  // ============================================================
  // SUMMARY ITEM
  // ============================================================

  Widget _summaryItem({required String value, required String title}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 2),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 9),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TASK CARD
  // ============================================================

  Widget _taskCard(TaskModel task) {
    final String note = notes[task.notificationId] ?? '';

    final List<TaskChecklistItem> items =
        checklists[task.notificationId] ?? const [];

    final int completedItems = items.where((item) {
      return item.completed;
    }).length;

    final List<FocusSession> sessions = _taskFocusSessions(task);

    final int focusMinutes = _taskFocusMinutes(task);

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _openWorkspace(task);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ================================================
              // TITLE
              // ================================================
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        decoration: task.completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),

                  if (task.pinned)
                    const Padding(
                      padding: EdgeInsets.only(left: 5),
                      child: Icon(Icons.push_pin, size: 16),
                    ),

                  const SizedBox(width: 4),

                  const Icon(Icons.chevron_right),
                ],
              ),

              const SizedBox(height: 4),

              Text(
                '${task.category} â€¢ '
                '${task.priority} â€¢ '
                '${_dateText(task.date)} â€¢ '
                '${task.time}',
                style: const TextStyle(color: Colors.grey, fontSize: 9),
              ),

              const SizedBox(height: 11),

              // ================================================
              // WORKSPACE STATUS
              // ================================================
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _statusChip(
                    icon: Icons.sticky_note_2_outlined,
                    text: note.trim().isEmpty ? 'No Note' : 'Note',
                    active: note.trim().isNotEmpty,
                  ),

                  _statusChip(
                    icon: Icons.checklist_outlined,
                    text: items.isEmpty
                        ? 'No Checklist'
                        : '$completedItems/${items.length}',
                    active: items.isNotEmpty,
                  ),

                  _statusChip(
                    icon: Icons.center_focus_strong_outlined,
                    text: sessions.isEmpty
                        ? 'No Focus'
                        : '${sessions.length} Focus',
                    active: sessions.isNotEmpty,
                  ),

                  if (focusMinutes > 0)
                    _statusChip(
                      icon: Icons.timer_outlined,
                      text: '$focusMinutes min',
                      active: true,
                    ),
                ],
              ),

              // ================================================
              // NOTE PREVIEW
              // ================================================
              if (note.trim().isNotEmpty) ...[
                const SizedBox(height: 10),

                Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, height: 1.35),
                ),
              ],

              // ================================================
              // CHECKLIST PROGRESS
              // ================================================
              if (items.isNotEmpty) ...[
                const SizedBox(height: 10),

                LinearProgressIndicator(
                  value: (completedItems / items.length)
                      .clamp(0.0, 1.0)
                      .toDouble(),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(20),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STATUS CHIP
  // ============================================================

  Widget _statusChip({
    required IconData icon,
    required String text,
    required bool active,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: active ? Theme.of(context).colorScheme.primary : Colors.grey,
          ),

          const SizedBox(width: 4),

          Text(
            text,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: active ? null : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<TaskModel> tasks = filteredTasks;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Workspace Center',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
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
                  // ========================================
                  // HEADER
                  // ========================================
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.dashboard_customize_outlined, size: 37),

                        SizedBox(width: 11),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Task Workspaces',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              SizedBox(height: 3),

                              Text(
                                'Notes, checklists and Focus activity for every active task.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 11),

                  // ========================================
                  // SUMMARY
                  // ========================================
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        _summaryItem(
                          value: '${taskList.length}',
                          title: 'Tasks',
                        ),

                        _summaryItem(value: '$tasksWithNotes', title: 'Notes'),

                        _summaryItem(
                          value: '$tasksWithChecklists',
                          title: 'Checklists',
                        ),

                        _summaryItem(
                          value: '$tasksWithFocus',
                          title: 'Focused',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ========================================
                  // SEARCH
                  // ========================================
                  TextField(
                    controller: searchController,

                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },

                    decoration: InputDecoration(
                      hintText: 'Search task workspace...',
                      prefixIcon: const Icon(Icons.search),

                      suffixIcon: searchText.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                searchController.clear();

                                setState(() {
                                  searchText = '';
                                });
                              },
                              icon: const Icon(Icons.close),
                            ),

                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: filters.map(_filterChip).toList()),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tasks',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      Text(
                        '${tasks.length}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),

                  const SizedBox(height: 9),

                  if (tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Column(
                        children: [
                          Icon(
                            Icons.dashboard_customize_outlined,
                            size: 65,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No Matching Workspaces',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...tasks.map(_taskCard),

                  const SizedBox(height: 10),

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
                            'Workspace Center only reads task support data. Opening this screen does not change task status, reminders or recurring-task relationships.',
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

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }
}
