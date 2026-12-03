import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/task_archive_storage.dart';
import '../services/task_note_storage.dart';

class OrphanNoteRecoveryScreen extends StatefulWidget {
  const OrphanNoteRecoveryScreen({super.key});

  @override
  State<OrphanNoteRecoveryScreen> createState() =>
      _OrphanNoteRecoveryScreenState();
}

class _OrphanNoteRecoveryScreenState extends State<OrphanNoteRecoveryScreen> {
  bool loading = true;
  bool working = false;

  Map<int, String> allNotes = {};
  List<ArchivedTaskEntry> archive = [];

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final Map<int, String> notes = await TaskNoteStorage.getAllNotes();

    final List<ArchivedTaskEntry> archived =
        await TaskArchiveStorage.getArchivedTasks();

    if (!mounted) {
      return;
    }

    setState(() {
      allNotes = notes;
      archive = archived;
      loading = false;
    });
  }

  // ============================================================
  // ACTIVE IDS
  // ============================================================

  Set<int> get activeTaskIds {
    return taskList.map((task) => task.notificationId).toSet();
  }

  // ============================================================
  // ORPHAN NOTES
  // ============================================================

  List<MapEntry<int, String>> get orphanNotes {
    final Set<int> activeIds = activeTaskIds;

    final List<MapEntry<int, String>> result = allNotes.entries.where((entry) {
      return !activeIds.contains(entry.key);
    }).toList();

    result.sort((first, second) {
      return first.key.compareTo(second.key);
    });

    return result;
  }

  // ============================================================
  // ARCHIVE MATCH
  // ============================================================

  ArchivedTaskEntry? _archiveMatch(int taskId) {
    for (final ArchivedTaskEntry entry in archive) {
      if (entry.task.notificationId == taskId) {
        return entry;
      }
    }

    return null;
  }

  // ============================================================
  // SELECT TARGET
  // ============================================================

  Future<TaskModel?> _selectTargetTask(int orphanId) async {
    if (taskList.isEmpty) {
      _message('No active tasks are available.');

      return null;
    }

    final List<TaskModel> tasks = List<TaskModel>.from(taskList);

    tasks.sort((first, second) {
      if (first.completed != second.completed) {
        return first.completed ? 1 : -1;
      }

      return first.title.toLowerCase().compareTo(second.title.toLowerCase());
    });

    return showModalBottomSheet<TaskModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose Recovery Task',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'The note stored under orphan task ID $orphanId will be attached to the task you select.',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(),

                Expanded(
                  child: ListView.builder(
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final TaskModel task = tasks[index];

                      final bool hasNote = (allNotes[task.notificationId] ?? '')
                          .trim()
                          .isNotEmpty;

                      return ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            hasNote
                                ? Icons.sticky_note_2_outlined
                                : Icons.note_add_outlined,
                          ),
                        ),
                        title: Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          hasNote
                              ? '${task.category} • Existing note'
                              : '${task.category} • No note',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.pop(sheetContext, task);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // RECOVERY MODE
  // ============================================================

  Future<_NoteRecoveryMode?> _selectRecoveryMode({
    required TaskModel target,
    required String existingNote,
  }) async {
    if (existingNote.trim().isEmpty) {
      return _NoteRecoveryMode.replace;
    }

    return showModalBottomSheet<_NoteRecoveryMode>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Target Already Has a Note',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                subtitle: Text('"${target.title}" already contains note text.'),
              ),

              ListTile(
                leading: const Icon(Icons.playlist_add_outlined),
                title: const Text('Append Recovered Note'),
                subtitle: const Text(
                  'Keep the existing note and add the recovered text below it.',
                ),
                onTap: () {
                  Navigator.pop(sheetContext, _NoteRecoveryMode.append);
                },
              ),

              ListTile(
                leading: const Icon(Icons.find_replace_outlined),
                title: const Text('Replace Existing Note'),
                subtitle: const Text(
                  'The existing note will be replaced by the recovered note.',
                ),
                onTap: () {
                  Navigator.pop(sheetContext, _NoteRecoveryMode.replace);
                },
              ),

              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // RECOVER
  // ============================================================

  Future<void> _recover(int orphanId, String orphanNote) async {
    if (working) {
      return;
    }

    final TaskModel? target = await _selectTargetTask(orphanId);

    if (target == null) {
      return;
    }

    final String existingNote = allNotes[target.notificationId] ?? '';

    final _NoteRecoveryMode? mode = await _selectRecoveryMode(
      target: target,
      existingNote: existingNote,
    );

    if (mode == null) {
      return;
    }

    if (!mounted) {
      return;
    }

    final bool replacing =
        mode == _NoteRecoveryMode.replace && existingNote.trim().isNotEmpty;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.settings_backup_restore_outlined),
          title: const Text('Recover Note?'),
          content: Text(
            replacing
                ? 'The existing note on "${target.title}" will be replaced with the recovered note.\n\n'
                      'The orphan record will only be removed after the new note saves successfully.'
                : existingNote.trim().isNotEmpty
                ? 'The recovered note will be appended to the existing note on "${target.title}".\n\n'
                      'The orphan record will only be removed after the new note saves successfully.'
                : 'The recovered note will be attached to "${target.title}".\n\n'
                      'The orphan record will only be removed after the new note saves successfully.',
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
              icon: const Icon(Icons.restore),
              label: const Text('Recover'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      working = true;
    });

    bool targetSaved = false;
    bool orphanDeleted = false;

    try {
      String finalNote;

      if (mode == _NoteRecoveryMode.append && existingNote.trim().isNotEmpty) {
        finalNote =
            '${existingNote.trimRight()}\n\n'
            '--- Recovered Note ---\n\n'
            '${orphanNote.trim()}';
      } else {
        finalNote = orphanNote;
      }

      // Save destination FIRST.
      await TaskNoteStorage.saveNote(target.notificationId, finalNote);

      targetSaved = true;

      // Delete orphan ONLY after destination succeeds.
      if (target.notificationId != orphanId) {
        await TaskNoteStorage.deleteNote(orphanId);

        orphanDeleted = true;
      }

      await _load();

      if (!mounted) {
        return;
      }

      _message('Note recovered to "${target.title}".');
    } catch (_) {
      if (!mounted) {
        return;
      }

      if (targetSaved && !orphanDeleted) {
        _message(
          'Recovered note was saved to the target task, but the old orphan record could not be removed. No note text was lost.',
        );
      } else {
        _message('Recovery failed. Original orphan note was kept unchanged.');
      }

      await _load();
    } finally {
      if (mounted) {
        setState(() {
          working = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE ORPHAN
  // ============================================================

  Future<void> _deleteOrphan(int orphanId) async {
    if (working) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
          title: const Text('Delete Orphan Note?'),
          content: Text(
            'Permanently delete the note stored under orphan task ID $orphanId?\n\n'
            'This cannot be undone.',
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
              child: const Text('Delete Permanently'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      working = true;
    });

    try {
      await TaskNoteStorage.deleteNote(orphanId);

      await _load();

      if (!mounted) {
        return;
      }

      _message('Orphan note deleted.');
    } catch (_) {
      if (mounted) {
        _message('Orphan note could not be deleted.');
      }
    } finally {
      if (mounted) {
        setState(() {
          working = false;
        });
      }
    }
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
  // NOTE CARD
  // ============================================================

  Widget _noteCard(int taskId, String note) {
    final ArchivedTaskEntry? archived = _archiveMatch(taskId);

    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(child: Icon(Icons.link_off_outlined)),

                const SizedBox(width: 11),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Orphan Task ID $taskId',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),

                      const SizedBox(height: 2),

                      Text(
                        '${note.length} characters',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (archived != null) ...[
              const SizedBox(height: 11),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.archive_outlined,
                      size: 17,
                      color: Colors.orange,
                    ),

                    const SizedBox(width: 7),

                    Expanded(
                      child: Text(
                        'This ID also exists in Archive: "${archived.task.title}"',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                note.trim().isEmpty ? '(Empty note)' : note,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, height: 1.4),
              ),
            ),

            const SizedBox(height: 13),

            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: working
                        ? null
                        : () {
                            _recover(taskId, note);
                          },
                    icon: const Icon(Icons.restore),
                    label: const Text('Recover'),
                  ),
                ),

                const SizedBox(width: 8),

                IconButton.outlined(
                  tooltip: 'Delete Permanently',
                  onPressed: working
                      ? null
                      : () {
                          _deleteOrphan(taskId);
                        },
                  icon: const Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.red,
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
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<int, String>> orphans = orphanNotes;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Note Recovery',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: working ? null : _load,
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
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.settings_backup_restore_outlined, size: 28),

                        SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            'Nothing is changed automatically. Recover lets you choose an active task and decide whether an existing note should be appended to or replaced.',
                            style: TextStyle(fontSize: 11, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Orphan Notes',
                          style: TextStyle(
                            fontSize: 20,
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
                          ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${orphans.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 9),

                  if (orphans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Column(
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 70,
                            color: Colors.green,
                          ),

                          SizedBox(height: 12),

                          Text(
                            'No Orphan Notes',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          SizedBox(height: 5),

                          Text(
                            'Every stored Task Note currently belongs to an active task.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ...orphans.map((entry) {
                      return _noteCard(entry.key, entry.value);
                    }),
                ],
              ),
            ),
    );
  }
}

enum _NoteRecoveryMode { append, replace }
