import 'package:flutter/material.dart';

import '../services/task_archive_storage.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final TextEditingController searchController = TextEditingController();

  bool loading = true;

  String searchText = '';

  List<ArchivedTaskEntry> archivedTasks = [];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _load();
  }

  Future<void> _load() async {
    final List<ArchivedTaskEntry> entries =
        await TaskArchiveStorage.getArchivedTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      archivedTasks = entries;
      loading = false;
    });
  }

  // ============================================================
  // SEARCH
  // ============================================================

  List<ArchivedTaskEntry> _filtered() {
    final String query = searchText.trim().toLowerCase();

    if (query.isEmpty) {
      return archivedTasks;
    }

    return archivedTasks.where((entry) {
      final task = entry.task;

      return task.title.toLowerCase().contains(query) ||
          task.description.toLowerCase().contains(query) ||
          task.category.toLowerCase().contains(query) ||
          task.priority.toLowerCase().contains(query);
    }).toList();
  }

  // ============================================================
  // RESTORE
  // ============================================================

  Future<void> _restore(ArchivedTaskEntry entry) async {
    final bool restored = await TaskArchiveStorage.restoreTask(entry);

    if (!mounted) {
      return;
    }

    if (!restored) {
      _message('Task could not be restored because its ID is already in use.');

      return;
    }

    await _load();

    if (!mounted) {
      return;
    }

    _message('"${entry.task.title}" restored.');
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _delete(ArchivedTaskEntry entry) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
          title: const Text('Delete Permanently?'),
          content: Text(
            '"${entry.task.title}" will be permanently removed from the archive.',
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

    await TaskArchiveStorage.deleteArchivedTask(entry.archiveId);

    await _load();

    if (!mounted) {
      return;
    }

    _message('Archived task permanently deleted.');
  }

  // ============================================================
  // CLEAR ALL
  // ============================================================

  Future<void> _clearArchive() async {
    if (archivedTasks.isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
          title: const Text('Clear Archive?'),
          content: Text(
            'Permanently delete all ${archivedTasks.length} archived ${archivedTasks.length == 1 ? 'task' : 'tasks'}?',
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
              child: const Text('Clear Archive'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await TaskArchiveStorage.clearArchive();

    await _load();

    if (!mounted) {
      return;
    }

    _message('Archive cleared.');
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _message(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // COLOR
  // ============================================================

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
  // DATE
  // ============================================================

  String _dateText(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  // ============================================================
  // CARD
  // ============================================================

  Widget _archiveCard(ArchivedTaskEntry entry) {
    final task = entry.task;

    final int checklistTotal = entry.checklist.length;

    final int checklistCompleted = entry.checklist
        .where((item) => item.completed)
        .length;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.archive_outlined,
                    color: Colors.blueGrey,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      if (task.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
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
                    ],
                  ),
                ),

                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'restore') {
                      _restore(entry);
                    }

                    if (value == 'delete') {
                      _delete(entry);
                    }
                  },
                  itemBuilder: (context) {
                    return const [
                      PopupMenuItem<String>(
                        value: 'restore',
                        child: Row(
                          children: [
                            Icon(Icons.restore),
                            SizedBox(width: 10),
                            Text('Restore'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_forever_outlined,
                              color: Colors.red,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Delete Permanently',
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

            const SizedBox(height: 10),

            Wrap(
              spacing: 6,
              runSpacing: 6,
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

            if (checklistTotal > 0) ...[
              const SizedBox(height: 10),

              Row(
                children: [
                  const Icon(
                    Icons.checklist_outlined,
                    size: 15,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$checklistCompleted of $checklistTotal checklist items completed',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(Icons.history, size: 14, color: Colors.grey),

                const SizedBox(width: 5),

                Expanded(
                  child: Text(
                    'Archived ${_dateText(entry.archivedAt)}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ),

                OutlinedButton.icon(
                  onPressed: () {
                    _restore(entry);
                  },
                  icon: const Icon(Icons.restore, size: 17),
                  label: const Text('Restore'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<ArchivedTaskEntry> filtered = _filtered();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Archive',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Clear Archive',
            onPressed: archivedTasks.isEmpty ? null : _clearArchive,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 35),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.40),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.archive_outlined),

                        const SizedBox(width: 9),

                        Expanded(
                          child: Text(
                            '${archivedTasks.length} archived ${archivedTasks.length == 1 ? 'task' : 'tasks'}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextField(
                    controller: searchController,
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search archive...',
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

                  const SizedBox(height: 15),

                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 60),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 65,
                            color: Colors.grey,
                          ),

                          const SizedBox(height: 12),

                          Text(
                            searchText.isEmpty
                                ? 'Archive is empty'
                                : 'No matching archived tasks',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            searchText.isEmpty
                                ? 'Archive completed tasks from History instead of deleting them.'
                                : 'Try another search.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map(_archiveCard),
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
