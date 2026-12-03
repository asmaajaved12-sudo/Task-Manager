import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_note_storage.dart';

import 'orphan_note_recovery_screen.dart';

class TaskNotesScreen extends StatefulWidget {
  const TaskNotesScreen({super.key});

  @override
  State<TaskNotesScreen> createState() => _TaskNotesScreenState();
}

class _TaskNotesScreenState extends State<TaskNotesScreen> {
  final TextEditingController searchController = TextEditingController();

  bool loading = true;
  bool onlyWithNotes = false;

  String searchText = '';

  Map<int, String> notes = {};

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final Map<int, String> loaded = await TaskNoteStorage.getAllNotes();

    if (!mounted) {
      return;
    }

    setState(() {
      notes = loaded;
      loading = false;
    });
  }

  // ============================================================
  // FILTER
  // ============================================================

  List<TaskModel> get filteredTasks {
    final String query = searchText.trim().toLowerCase();

    final List<TaskModel> result = taskList.where((task) {
      final String note = notes[task.notificationId] ?? '';

      if (onlyWithNotes && note.trim().isEmpty) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return task.title.toLowerCase().contains(query) ||
          task.description.toLowerCase().contains(query) ||
          task.category.toLowerCase().contains(query) ||
          task.priority.toLowerCase().contains(query) ||
          note.toLowerCase().contains(query);
    }).toList();

    result.sort((first, second) {
      final bool firstHasNote = (notes[first.notificationId] ?? '')
          .trim()
          .isNotEmpty;

      final bool secondHasNote = (notes[second.notificationId] ?? '')
          .trim()
          .isNotEmpty;

      if (firstHasNote != secondHasNote) {
        return firstHasNote ? -1 : 1;
      }

      if (first.completed != second.completed) {
        return first.completed ? 1 : -1;
      }

      if (first.pinned != second.pinned) {
        return first.pinned ? -1 : 1;
      }

      return first.title.toLowerCase().compareTo(second.title.toLowerCase());
    });

    return result;
  }

  // ============================================================
  // ORPHAN COUNT
  // ============================================================

  int get orphanNoteCount {
    final Set<int> activeIds = taskList
        .map((task) => task.notificationId)
        .toSet();

    return notes.keys.where((id) {
      return !activeIds.contains(id);
    }).length;
  }

  // ============================================================
  // NOTE COUNT
  // ============================================================

  int get activeNoteCount {
    return taskList.where((task) {
      return (notes[task.notificationId] ?? '').trim().isNotEmpty;
    }).length;
  }

  // ============================================================
  // OPEN EDITOR
  // ============================================================

  Future<void> _openEditor(TaskModel task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskNoteEditorScreen(task: task)),
    );

    await _load();
  }

  // ============================================================
  // RECOVERY
  // ============================================================

  Future<void> _openRecovery() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrphanNoteRecoveryScreen()),
    );

    await _load();
  }

  // ============================================================
  // TASK CARD
  // ============================================================

  Widget _taskCard(TaskModel task) {
    final String note = notes[task.notificationId] ?? '';

    final bool hasNote = note.trim().isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _openEditor(task);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                child: Icon(
                  hasNote
                      ? Icons.sticky_note_2_outlined
                      : Icons.note_add_outlined,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: task.completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),

                        if (task.pinned)
                          const Padding(
                            padding: EdgeInsets.only(left: 5),
                            child: Icon(Icons.push_pin, size: 14),
                          ),
                      ],
                    ),

                    const SizedBox(height: 3),

                    Text(
                      '${task.category} • ${task.priority}',
                      style: const TextStyle(color: Colors.grey, fontSize: 10),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      hasNote ? note : 'No note yet. Tap to add one.',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasNote ? null : Colors.grey,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),

                    if (hasNote) ...[
                      const SizedBox(height: 6),

                      Text(
                        '${note.length} characters',
                        style: const TextStyle(color: Colors.grey, fontSize: 9),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 5),

              const Icon(Icons.chevron_right),
            ],
          ),
        ),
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
          'Task Notes',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (orphanNoteCount > 0)
            IconButton(
              tooltip: 'Recover Orphan Notes',
              onPressed: _openRecovery,
              icon: Badge(
                label: Text('$orphanNoteCount'),
                child: const Icon(Icons.settings_backup_restore_outlined),
              ),
            ),

          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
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
                  // SUMMARY
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 32),

                        const SizedBox(width: 11),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$activeNoteCount ${activeNoteCount == 1 ? 'task has' : 'tasks have'} notes',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              const Text(
                                'Notes are stored separately from task and reminder data.',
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

                  // ============================================
                  // ORPHAN RECOVERY
                  // ============================================
                  if (orphanNoteCount > 0) ...[
                    const SizedBox(height: 9),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_outlined,
                                size: 18,
                                color: Colors.orange,
                              ),

                              const SizedBox(width: 8),

                              Expanded(
                                child: Text(
                                  '$orphanNoteCount orphan ${orphanNoteCount == 1 ? 'note exists' : 'notes exist'}. Nothing will be deleted automatically.',
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 9),

                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _openRecovery,
                              icon: const Icon(
                                Icons.settings_backup_restore_outlined,
                              ),
                              label: const Text('Review & Recover Notes'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // ============================================
                  // SEARCH
                  // ============================================
                  TextField(
                    controller: searchController,
                    onChanged: (value) {
                      setState(() {
                        searchText = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search tasks or notes...',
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

                  const SizedBox(height: 9),

                  SwitchListTile(
                    value: onlyWithNotes,
                    title: const Text('Only tasks with notes'),
                    secondary: const Icon(Icons.filter_alt_outlined),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    tileColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    onChanged: (value) {
                      setState(() {
                        onlyWithNotes = value;
                      });
                    },
                  ),

                  const SizedBox(height: 18),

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
                      padding: EdgeInsets.symmetric(vertical: 55),
                      child: Column(
                        children: [
                          Icon(
                            Icons.note_alt_outlined,
                            size: 65,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 10),

                          Text(
                            'No Matching Tasks',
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

// ============================================================
// TASK NOTE EDITOR
// ============================================================

class TaskNoteEditorScreen extends StatefulWidget {
  final TaskModel task;

  const TaskNoteEditorScreen({super.key, required this.task});

  @override
  State<TaskNoteEditorScreen> createState() => _TaskNoteEditorScreenState();
}

class _TaskNoteEditorScreenState extends State<TaskNoteEditorScreen> {
  final TextEditingController controller = TextEditingController();

  final FocusNode focusNode = FocusNode();

  bool loading = true;
  bool saving = false;

  String savedNote = '';

  static const int maxLength = 5000;

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final String note = await TaskNoteStorage.getNote(
      widget.task.notificationId,
    );

    if (!mounted) {
      return;
    }

    controller.text = note;

    setState(() {
      savedNote = note;
      loading = false;
    });
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<void> _save() async {
    if (saving) {
      return;
    }

    final String note = controller.text;

    if (note.length > maxLength) {
      _message('Note is too long.');

      return;
    }

    setState(() {
      saving = true;
    });

    try {
      await TaskNoteStorage.saveNote(widget.task.notificationId, note);

      savedNote = note;

      if (!mounted) {
        return;
      }

      setState(() {});

      _message(note.trim().isEmpty ? 'Note removed.' : 'Note saved.');
    } catch (_) {
      if (mounted) {
        _message('Note could not be saved.');
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _delete() async {
    if (controller.text.trim().isEmpty && savedNote.trim().isEmpty) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          title: const Text('Delete Note?'),
          content: const Text(
            'This note will be permanently removed from this task.',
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

    await TaskNoteStorage.deleteNote(widget.task.notificationId);

    controller.clear();
    savedNote = '';

    if (!mounted) {
      return;
    }

    setState(() {});

    _message('Note deleted.');
  }

  // ============================================================
  // UNSAVED
  // ============================================================

  bool get hasUnsavedChanges {
    return controller.text != savedNote;
  }

  Future<bool> _confirmLeave() async {
    if (!hasUnsavedChanges) {
      return true;
    }

    final String? result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text(
            'You changed this note. What would you like to do?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, 'cancel');
              },
              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, 'discard');
              },
              child: const Text('Discard'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, 'save');
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result == 'discard') {
      return true;
    }

    if (result == 'save') {
      await _save();

      return controller.text == savedNote;
    }

    return false;
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _message(String text) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }

        final bool leave = await _confirmLeave();

        if (!leave || !mounted) {
          return;
        }

        Navigator.of(this.context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Task Note',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'Delete Note',
              onPressed: loading ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),

            IconButton(
              tooltip: 'Save Note',
              onPressed: loading || saving || !hasUnsavedChanges ? null : _save,
              icon: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
            ),
          ],
        ),

        body: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.task.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          '${widget.task.category} • ${widget.task.priority}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                          ),
                        ),

                        if (widget.task.completed) ...[
                          const SizedBox(height: 7),

                          const Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 15,
                                color: Colors.green,
                              ),

                              SizedBox(width: 5),

                              Text(
                                'Task completed',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 12,
                    maxLines: null,
                    maxLength: maxLength,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      setState(() {});
                    },
                    decoration: InputDecoration(
                      hintText:
                          'Write notes, ideas, meeting details, links, progress updates or anything related to this task...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),

                  const SizedBox(height: 9),

                  SizedBox(
                    height: 53,
                    child: FilledButton.icon(
                      onPressed: saving || !hasUnsavedChanges ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(hasUnsavedChanges ? 'Save Note' : 'Saved'),
                    ),
                  ),

                  const SizedBox(height: 13),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 18, color: Colors.blue),

                        SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            'Task Notes are independent from completion and recurring-task generation. Notes are also included in Full Backup v6.',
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
    controller.dispose();
    focusNode.dispose();

    super.dispose();
  }
}
