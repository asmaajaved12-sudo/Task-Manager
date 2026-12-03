import 'dart:async';

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/notification_service.dart';
import '../services/task_archive_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_storage.dart';
import 'archive_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController searchController = TextEditingController();

  Timer? _refreshTimer;

  String searchText = '';
  String selectedCategory = 'All';
  String selectedPriority = 'All';

  bool loading = true;

  int archiveCount = 0;

  final Set<int> selectedTaskIds = {};

  List<String> availableCategories = List<String>.from(
    CategoryStorage.defaultCategories,
  );

  static const List<String> priorities = ['All', 'High', 'Medium', 'Low'];

  // ============================================================
  // SELECTION
  // ============================================================

  bool get selectionMode => selectedTaskIds.isNotEmpty;

  int get selectedCount => selectedTaskIds.length;

  bool _isSelected(TaskModel task) {
    return selectedTaskIds.contains(task.notificationId);
  }

  void _toggleSelection(TaskModel task) {
    setState(() {
      if (selectedTaskIds.contains(task.notificationId)) {
        selectedTaskIds.remove(task.notificationId);
      } else {
        selectedTaskIds.add(task.notificationId);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      selectedTaskIds.clear();
    });
  }

  List<TaskModel> _selectedTasks() {
    return taskList
        .where(
          (task) =>
              task.completed && selectedTaskIds.contains(task.notificationId),
        )
        .toList();
  }

  void _selectAllVisible(List<TaskModel> visibleTasks) {
    if (visibleTasks.isEmpty) {
      return;
    }

    final bool allSelected = visibleTasks.every(
      (task) => selectedTaskIds.contains(task.notificationId),
    );

    setState(() {
      if (allSelected) {
        for (final TaskModel task in visibleTasks) {
          selectedTaskIds.remove(task.notificationId);
        }
      } else {
        for (final TaskModel task in visibleTasks) {
          selectedTaskIds.add(task.notificationId);
        }
      }
    });
  }

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadData();

    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) {
        return;
      }

      setState(() {});
    });
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _loadData() async {
    await _refreshCategories();

    final int count = await TaskArchiveStorage.getArchiveCount();

    if (!mounted) {
      return;
    }

    setState(() {
      archiveCount = count;
      loading = false;

      final Set<int> currentIds = taskList
          .where((task) => task.completed)
          .map((task) => task.notificationId)
          .toSet();

      selectedTaskIds.removeWhere((id) => !currentIds.contains(id));
    });
  }

  Future<void> _refreshCategories() async {
    final List<String> categories = await CategoryStorage.getAllCategories();

    for (final TaskModel task in taskList) {
      final String category = task.category.trim();

      if (category.isEmpty) {
        continue;
      }

      final bool exists = categories.any(
        (item) => item.toLowerCase() == category.toLowerCase(),
      );

      if (!exists) {
        categories.add(category);
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      availableCategories = categories;

      if (selectedCategory != 'All') {
        final bool exists = availableCategories.any(
          (item) => item.toLowerCase() == selectedCategory.toLowerCase(),
        );

        if (!exists) {
          selectedCategory = 'All';
        }
      }
    });
  }

  Future<void> _pullRefresh() async {
    await _loadData();

    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ============================================================
  // DATE
  // ============================================================

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  bool _isYesterday(DateTime date) {
    final DateTime yesterday = _dateOnly(
      DateTime.now(),
    ).subtract(const Duration(days: 1));

    return _sameDay(date, yesterday);
  }

  bool _isWithinThisWeek(DateTime date) {
    final DateTime now = DateTime.now();

    final DateTime today = _dateOnly(now);

    final DateTime start = today.subtract(Duration(days: now.weekday - 1));

    final DateTime end = start.add(const Duration(days: 7));

    final DateTime target = _dateOnly(date);

    return !target.isBefore(start) && target.isBefore(end);
  }

  String _groupForTask(TaskModel task) {
    final DateTime completedAt = task.completedAt ?? task.date;

    if (_sameDay(completedAt, DateTime.now())) {
      return 'Today';
    }

    if (_isYesterday(completedAt)) {
      return 'Yesterday';
    }

    if (_isWithinThisWeek(completedAt)) {
      return 'This Week';
    }

    return 'Older';
  }

  // ============================================================
  // FILTER
  // ============================================================

  List<TaskModel> _completedTasks() {
    final String query = searchText.trim().toLowerCase();

    final List<TaskModel> result = taskList.where((task) {
      if (!task.completed) {
        return false;
      }

      if (query.isNotEmpty) {
        final bool match =
            task.title.toLowerCase().contains(query) ||
            task.description.toLowerCase().contains(query) ||
            task.category.toLowerCase().contains(query) ||
            task.priority.toLowerCase().contains(query);

        if (!match) {
          return false;
        }
      }

      if (selectedCategory != 'All' &&
          task.category.toLowerCase() != selectedCategory.toLowerCase()) {
        return false;
      }

      if (selectedPriority != 'All' &&
          task.priority.toLowerCase() != selectedPriority.toLowerCase()) {
        return false;
      }

      return true;
    }).toList();

    result.sort((first, second) {
      final DateTime firstDate = first.completedAt ?? first.date;

      final DateTime secondDate = second.completedAt ?? second.date;

      return secondDate.compareTo(firstDate);
    });

    return result;
  }

  Map<String, List<TaskModel>> _groupedCompletedTasks(List<TaskModel> tasks) {
    final Map<String, List<TaskModel>> groups = {
      'Today': [],
      'Yesterday': [],
      'This Week': [],
      'Older': [],
    };

    for (final TaskModel task in tasks) {
      groups[_groupForTask(task)]!.add(task);
    }

    return groups;
  }

  // ============================================================
  // SINGLE ARCHIVE
  // ============================================================

  Future<void> _archiveTask(TaskModel task) async {
    if (!task.completed) {
      _showMessage('Only completed tasks can be archived.');

      return;
    }

    final ArchivedTaskEntry? entry = await TaskArchiveStorage.archiveTask(task);

    if (entry == null || !mounted) {
      return;
    }

    await _loadData();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('"${task.title}" archived'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            final bool restored = await TaskArchiveStorage.restoreTask(entry);

            await _loadData();

            if (!mounted) {
              return;
            }

            if (!restored) {
              _showMessage('Task could not be restored.');
            }
          },
        ),
      ),
    );
  }

  // ============================================================
  // BULK ARCHIVE
  // ============================================================

  Future<void> _bulkArchive() async {
    final List<TaskModel> selected = _selectedTasks();

    if (selected.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.archive_outlined),
          title: Text(
            'Archive ${selected.length} ${selected.length == 1 ? 'Task' : 'Tasks'}?',
          ),
          content: const Text(
            'Selected completed tasks will move to Archive. You can restore them later.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.archive_outlined),
              label: const Text('Archive'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final List<ArchivedTaskEntry> archivedEntries = [];

    for (final TaskModel task in selected) {
      final ArchivedTaskEntry? entry = await TaskArchiveStorage.archiveTask(
        task,
      );

      if (entry != null) {
        archivedEntries.add(entry);
      }
    }

    if (!mounted) {
      return;
    }

    setState(() {
      selectedTaskIds.clear();
    });

    await _loadData();

    if (!mounted || archivedEntries.isEmpty) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          '${archivedEntries.length} ${archivedEntries.length == 1 ? 'task' : 'tasks'} archived',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoBulkArchive(archivedEntries);
          },
        ),
      ),
    );
  }

  Future<void> _undoBulkArchive(List<ArchivedTaskEntry> entries) async {
    int restoredCount = 0;

    for (final ArchivedTaskEntry entry in entries) {
      final bool restored = await TaskArchiveStorage.restoreTask(entry);

      if (restored) {
        restoredCount++;
      }
    }

    await _loadData();

    if (!mounted) {
      return;
    }

    _showMessage(
      '$restoredCount ${restoredCount == 1 ? 'task' : 'tasks'} restored.',
    );
  }

  // ============================================================
  // ARCHIVE ALL VISIBLE
  // ============================================================

  Future<void> _archiveAllVisible(List<TaskModel> visibleTasks) async {
    if (visibleTasks.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.archive_outlined),
          title: Text(
            'Archive ${visibleTasks.length} Visible ${visibleTasks.length == 1 ? 'Task' : 'Tasks'}?',
          ),
          content: const Text(
            'Only the tasks currently matching your History filters will be archived.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.archive_outlined),
              label: const Text('Archive Visible'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final List<ArchivedTaskEntry> entries = [];

    for (final TaskModel task in List<TaskModel>.from(visibleTasks)) {
      final ArchivedTaskEntry? entry = await TaskArchiveStorage.archiveTask(
        task,
      );

      if (entry != null) {
        entries.add(entry);
      }
    }

    await _loadData();

    if (!mounted || entries.isEmpty) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          '${entries.length} ${entries.length == 1 ? 'task' : 'tasks'} archived',
        ),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            _undoBulkArchive(entries);
          },
        ),
      ),
    );
  }

  // ============================================================
  // OPEN ARCHIVE
  // ============================================================

  Future<void> _openArchive() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ArchiveScreen()),
    );

    await _loadData();
  }

  // ============================================================
  // FILTER RESET
  // ============================================================

  void _clearFilters() {
    searchController.clear();

    setState(() {
      searchText = '';
      selectedCategory = 'All';
      selectedPriority = 'All';
    });
  }

  bool get _hasActiveFilters {
    return searchText.trim().isNotEmpty ||
        selectedCategory != 'All' ||
        selectedPriority != 'All';
  }

  // ============================================================
  // CLEAR COMPLETED
  // ============================================================

  Future<void> _clearCompletedHistory() async {
    final List<TaskModel> completed = taskList
        .where((task) => task.completed)
        .toList();

    if (completed.isEmpty) {
      _showMessage('No completed tasks to clear.');

      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
          title: const Text('Clear Completed History?'),
          content: Text(
            'This permanently deletes ${completed.length} completed ${completed.length == 1 ? 'task' : 'tasks'}.\n\nUse Archive instead if you may need them later.',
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

    for (final TaskModel task in completed) {
      await NotificationService.cancelNotification(task.notificationId);

      await TaskChecklistStorage.deleteChecklist(task.notificationId);
    }

    taskList.removeWhere((task) => task.completed);

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      selectedTaskIds.clear();
    });

    _showMessage('Completed history cleared.');
  }

  // ============================================================
  // DETAILS
  // ============================================================

  Future<void> _openTaskDetails(TaskModel task) async {
    await Navigator.pushNamed(context, '/task-details', arguments: task);

    await _loadData();
  }

  // ============================================================
  // RESTORE TO PENDING
  // ============================================================

  Future<void> _restoreToPending(TaskModel task) async {
    final DateTime? previousCompletedAt = task.completedAt;

    task.completed = false;
    task.completedAt = null;

    await TaskStorage.saveTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      selectedTaskIds.remove(task.notificationId);
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${task.title}" restored to Pending'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            task.completed = true;

            task.completedAt = previousCompletedAt ?? DateTime.now();

            await TaskStorage.saveTasks();

            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    );
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // COLORS
  // ============================================================

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'work':
        return const Color(0xFF2456DF);

      case 'study':
        return const Color(0xFF7B3FE4);

      case 'personal':
        return const Color(0xFF00897B);

      default:
        return Colors.blueGrey;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;

      case 'medium':
        return const Color(0xFFB06A00);

      default:
        return const Color(0xFF087A55);
    }
  }

  // ============================================================
  // BADGE
  // ============================================================

  Widget _badge({required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ============================================================
  // HISTORY CARD
  // ============================================================

  Widget _historyCard(TaskModel task) {
    final bool selected = _isSelected(task);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: () {
          if (selectionMode) {
            _toggleSelection(task);
          } else {
            _openTaskDetails(task);
          }
        },
        onLongPress: () {
          _toggleSelection(task);
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 12, 5, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectionMode)
                Checkbox(
                  value: selected,
                  onChanged: (_) {
                    _toggleSelection(task);
                  },
                )
              else
                const Padding(
                  padding: EdgeInsets.all(6),
                  child: CircleAvatar(radius: 20, child: Icon(Icons.check)),
                ),

              const SizedBox(width: 7),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (task.pinned) ...[
                          const Icon(
                            Icons.push_pin,
                            size: 14,
                            color: Colors.orange,
                          ),

                          const SizedBox(width: 4),
                        ],

                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (task.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),

                      Text(
                        task.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _badge(
                          text: task.category,
                          color: _categoryColor(task.category),
                        ),

                        _badge(
                          text: task.priority,
                          color: _priorityColor(task.priority),
                        ),

                        if (task.repeat != 'None')
                          _badge(text: task.repeat, color: Colors.purple),

                        _badge(text: 'Completed', color: Colors.green),
                      ],
                    ),

                    const SizedBox(height: 7),

                    Text(
                      task.completedAt != null
                          ? 'Completed ${task.completedAt!.day}/${task.completedAt!.month}/${task.completedAt!.year}'
                          : 'Completed',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),

              if (!selectionMode)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'archive':
                        _archiveTask(task);
                        break;

                      case 'pending':
                        _restoreToPending(task);
                        break;

                      case 'details':
                        _openTaskDetails(task);
                        break;
                    }
                  },
                  itemBuilder: (context) {
                    return const [
                      PopupMenuItem<String>(
                        value: 'archive',
                        child: Row(
                          children: [
                            Icon(Icons.archive_outlined),
                            SizedBox(width: 10),
                            Text('Archive'),
                          ],
                        ),
                      ),

                      PopupMenuItem<String>(
                        value: 'pending',
                        child: Row(
                          children: [
                            Icon(Icons.pending_actions),
                            SizedBox(width: 10),
                            Text('Restore to Pending'),
                          ],
                        ),
                      ),

                      PopupMenuItem<String>(
                        value: 'details',
                        child: Row(
                          children: [
                            Icon(Icons.open_in_new),
                            SizedBox(width: 10),
                            Text('Task Details'),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // FILTER
  // ============================================================

  Widget _filterDropdown({
    required String value,
    required List<String> items,
    required String label,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(item, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final List<TaskModel> completedTasks = _completedTasks();

    final Map<String, List<TaskModel>> groups = _groupedCompletedTasks(
      completedTasks,
    );

    final int totalCompleted = taskList.where((task) => task.completed).length;

    final bool allVisibleSelected =
        completedTasks.isNotEmpty &&
        completedTasks.every(
          (task) => selectedTaskIds.contains(task.notificationId),
        );

    const List<String> groupOrder = [
      'Today',
      'Yesterday',
      'This Week',
      'Older',
    ];

    return Scaffold(
      // ========================================================
      // APP BAR
      // ========================================================
      appBar: selectionMode
          ? AppBar(
              leading: IconButton(
                tooltip: 'Cancel Selection',
                onPressed: _clearSelection,
                icon: const Icon(Icons.close),
              ),
              title: Text(
                '$selectedCount selected',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              actions: [
                IconButton(
                  tooltip: allVisibleSelected
                      ? 'Unselect Visible'
                      : 'Select All Visible',
                  onPressed: () {
                    _selectAllVisible(completedTasks);
                  },
                  icon: Icon(
                    allVisibleSelected
                        ? Icons.deselect_outlined
                        : Icons.select_all_outlined,
                  ),
                ),

                IconButton(
                  tooltip: 'Archive Selected',
                  onPressed: _bulkArchive,
                  icon: const Icon(Icons.archive_outlined),
                ),
              ],
            )
          : AppBar(
              title: const Text(
                'History',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              actions: [
                IconButton(
                  tooltip: 'Archive',
                  onPressed: _openArchive,
                  icon: Badge(
                    isLabelVisible: archiveCount > 0,
                    label: Text(archiveCount > 99 ? '99+' : '$archiveCount'),
                    child: const Icon(Icons.archive_outlined),
                  ),
                ),

                PopupMenuButton<String>(
                  tooltip: 'History Actions',
                  onSelected: (value) {
                    if (value == 'archiveVisible') {
                      _archiveAllVisible(completedTasks);
                    }

                    if (value == 'clear') {
                      _clearCompletedHistory();
                    }
                  },
                  itemBuilder: (context) {
                    return [
                      PopupMenuItem<String>(
                        value: 'archiveVisible',
                        enabled: completedTasks.isNotEmpty,
                        child: const Row(
                          children: [
                            Icon(Icons.archive_outlined),
                            SizedBox(width: 10),
                            Text('Archive Visible'),
                          ],
                        ),
                      ),

                      const PopupMenuDivider(),

                      PopupMenuItem<String>(
                        value: 'clear',
                        enabled: totalCompleted > 0,
                        child: const Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_outlined,
                              color: Colors.red,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Clear Completed',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ],
            ),

      // ========================================================
      // BODY
      // ========================================================
      body: RefreshIndicator(
        onRefresh: _pullRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 35),
          children: [
            // ==================================================
            // SUMMARY
            // ==================================================
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.40),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.history, size: 34),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Completed Tasks',
                          style: TextStyle(color: Colors.grey),
                        ),

                        Text(
                          '$totalCompleted',
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  OutlinedButton.icon(
                    onPressed: _openArchive,
                    icon: const Icon(Icons.archive_outlined, size: 18),
                    label: Text('Archive ($archiveCount)'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Row(
                children: [
                  Icon(Icons.touch_app_outlined, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Long press a completed task to start multi-select.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ==================================================
            // SEARCH
            // ==================================================
            TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchText = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search completed tasks...',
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
              ),
            ),

            const SizedBox(height: 12),

            // ==================================================
            // FILTERS
            // ==================================================
            Row(
              children: [
                Expanded(
                  child: _filterDropdown(
                    value: selectedCategory,
                    label: 'Category',
                    items: ['All', ...availableCategories],
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setState(() {
                        selectedCategory = value;
                      });
                    },
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: _filterDropdown(
                    value: selectedPriority,
                    label: 'Priority',
                    items: priorities,
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }

                      setState(() {
                        selectedPriority = value;
                      });
                    },
                  ),
                ),
              ],
            ),

            if (_hasActiveFilters)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearFilters,
                  icon: const Icon(Icons.filter_alt_off),
                  label: const Text('Clear Filters'),
                ),
              ),

            const SizedBox(height: 8),

            // ==================================================
            // EMPTY
            // ==================================================
            if (completedTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 60),
                child: Column(
                  children: [
                    Icon(
                      _hasActiveFilters
                          ? Icons.search_off_outlined
                          : Icons.history_toggle_off,
                      size: 65,
                      color: Colors.grey,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      _hasActiveFilters
                          ? 'No matching completed tasks'
                          : 'No completed history',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _hasActiveFilters
                          ? 'Try changing your filters.'
                          : 'Completed tasks will appear here.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              )
            // ==================================================
            // GROUPS
            // ==================================================
            else
              ...groupOrder.expand((group) {
                final List<TaskModel> groupTasks = groups[group] ?? [];

                if (groupTasks.isEmpty) {
                  return <Widget>[];
                }

                return <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 13, 2, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            group,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${groupTasks.length}',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  ...groupTasks.map(_historyCard),
                ];
              }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    searchController.dispose();

    super.dispose();
  }
}
