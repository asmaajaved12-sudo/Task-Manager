import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/category_storage.dart';
import '../services/focus_goal_storage.dart';
import '../services/focus_session_storage.dart';
import '../services/focus_timer_settings.dart';
import '../services/full_backup_service.dart';
import '../services/task_archive_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_note_storage.dart';
import '../services/task_template_storage.dart';

import 'data_integrity_screen.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool loading = true;
  bool working = false;

  int taskCount = 0;
  int templateCount = 0;
  int checklistCount = 0;
  int archiveCount = 0;
  int categoryCount = 0;
  int focusSessionCount = 0;
  int noteCount = 0;

  FocusTimerSettings focusSettings = FocusTimerSettingsStorage.defaults;

  FocusGoalSettings focusGoals = FocusGoalStorage.defaults;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _loadSummary();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _loadSummary() async {
    final templates = await TaskTemplateStorage.getTemplates();

    final checklists = await TaskChecklistStorage.getAllChecklists();

    final archive = await TaskArchiveStorage.getArchivedTasks();

    final categories = await CategoryStorage.getCustomCategories();

    final focusSessions = await FocusSessionStorage.getSessions();

    final notes = await TaskNoteStorage.getAllNotes();

    final FocusTimerSettings loadedFocusSettings =
        await FocusTimerSettingsStorage.load();

    final FocusGoalSettings loadedFocusGoals = await FocusGoalStorage.load();

    if (!mounted) {
      return;
    }

    setState(() {
      taskCount = taskList.length;

      templateCount = templates.length;

      checklistCount = checklists.length;

      archiveCount = archive.length;

      categoryCount = categories.length;

      focusSessionCount = focusSessions.length;

      noteCount = notes.length;

      focusSettings = loadedFocusSettings;

      focusGoals = loadedFocusGoals;

      loading = false;
    });
  }

  // ============================================================
  // HEALTH CHECK
  // ============================================================

  Future<void> _openHealthCheck() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DataIntegrityScreen()),
    );

    await _loadSummary();
  }

  // ============================================================
  // EXPORT
  // ============================================================

  Future<void> _export() async {
    if (working) {
      return;
    }

    setState(() {
      working = true;
    });

    try {
      final String json = await FullBackupService.createBackupJson();

      await Clipboard.setData(ClipboardData(text: json));

      if (!mounted) {
        return;
      }

      _message('Full Backup v6 copied to clipboard.');
    } catch (_) {
      if (mounted) {
        _message('Backup could not be created.');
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
  // IMPORT
  // ============================================================

  Future<void> _import() async {
    if (working) {
      return;
    }

    final ClipboardData? clipboard = await Clipboard.getData(
      Clipboard.kTextPlain,
    );

    final String raw = clipboard?.text?.trim() ?? '';

    if (raw.isEmpty) {
      _message('Clipboard is empty.');

      return;
    }

    late FullBackupPreview preview;

    try {
      preview = FullBackupService.preview(raw);
    } catch (_) {
      _message('Clipboard does not contain a supported Task Manager backup.');

      return;
    }

    if (!mounted) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        String description;

        if (preview.legacy) {
          description =
              'Legacy v1 backup detected.\n\n'
              '${preview.tasks} active tasks\n\n'
              'Newer Focus, Templates, Archive and Task Notes data will remain unchanged.';
        } else if (preview.version == 2) {
          description =
              'Full Backup v2 detected.\n\n'
              '${preview.tasks} active tasks\n'
              '${preview.templates} templates\n'
              '${preview.checklistTasks} task checklists\n'
              '${preview.archivedTasks} archived tasks\n\n'
              'Existing Focus data and Task Notes will remain unchanged.';
        } else if (preview.version == 3) {
          description =
              'Full Backup v3 detected.\n\n'
              '${preview.tasks} active tasks\n'
              '${preview.templates} templates\n'
              '${preview.checklistTasks} task checklists\n'
              '${preview.archivedTasks} archived tasks\n'
              '${preview.focusSessions} focus sessions\n\n'
              'Current Focus Settings, Focus Goals and Task Notes will remain unchanged.';
        } else if (preview.version == 4) {
          description =
              'Full Backup v4 detected.\n\n'
              '${preview.tasks} active tasks\n'
              '${preview.templates} templates\n'
              '${preview.checklistTasks} task checklists\n'
              '${preview.archivedTasks} archived tasks\n'
              '${preview.focusSessions} focus sessions\n'
              'Custom Focus Timer settings included\n\n'
              'Current Focus Goals and Task Notes will remain unchanged.';
        } else if (preview.version == 5) {
          description =
              'Full Backup v5 detected.\n\n'
              '${preview.tasks} active tasks\n'
              '${preview.templates} templates\n'
              '${preview.checklistTasks} task checklists\n'
              '${preview.archivedTasks} archived tasks\n'
              '${preview.focusSessions} focus sessions\n'
              'Focus Timer settings included\n'
              'Focus Goals included\n\n'
              'Current Task Notes will remain unchanged because v5 did not contain them.';
        } else {
          description =
              'Full Backup v6 detected.\n\n'
              '${preview.tasks} active tasks\n'
              '${preview.templates} templates\n'
              '${preview.checklistTasks} task checklists\n'
              '${preview.archivedTasks} archived tasks\n'
              '${preview.focusSessions} focus sessions\n'
              '${preview.taskNotes} task notes\n'
              'Focus Timer settings included\n'
              'Focus Goals included\n\n'
              'Stored data including Task Notes will be replaced by this backup. A running Focus Timer restores paused.';
        }

        return AlertDialog(
          icon: Icon(
            preview.legacy ? Icons.history : Icons.cloud_download_outlined,
          ),
          title: Text(
            preview.legacy
                ? 'Restore Legacy Backup?'
                : 'Restore Backup v${preview.version}?',
          ),
          content: Text(description),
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
              label: const Text('Restore'),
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
      final FullBackupRestoreResult result =
          await FullBackupService.restoreFromJson(raw);

      await _loadSummary();

      if (!mounted) {
        return;
      }

      if (result.version >= 6) {
        _message(
          'Backup v6 restored successfully. ${result.taskNotes} task notes restored.',
        );
      } else if (result.version == 5) {
        _message('Backup v5 restored. Existing Task Notes were preserved.');
      } else if (result.version == 4) {
        _message(
          'Backup v4 restored. Existing Focus Goals and Task Notes were preserved.',
        );
      } else if (result.version == 3) {
        _message(
          'Backup v3 restored. Current Focus Settings, Goals and Task Notes were preserved.',
        );
      } else if (result.version == 2) {
        _message(
          'Backup v2 restored. Existing Focus data and Task Notes were preserved.',
        );
      } else {
        _message('Legacy backup restored. Existing Task Notes were preserved.');
      }
    } catch (_) {
      if (mounted) {
        _message('Backup restore failed. Check the backup JSON.');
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
  // DATA ROW
  // ============================================================

  Widget _dataRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 20),

          const SizedBox(width: 10),

          Expanded(child: Text(title)),

          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Backup & Restore',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Data Health Check',
            onPressed: loading ? null : _openHealthCheck,
            icon: const Icon(Icons.health_and_safety_outlined),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ==========================================
                // HEADER
                // ==========================================
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cloud_done_outlined, size: 38),

                      SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Full Backup v6',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            SizedBox(height: 3),

                            Text(
                              'Tasks, notes, productivity history, Focus settings and goals.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                SizedBox(
                  height: 54,
                  child: FilledButton.tonalIcon(
                    onPressed: _openHealthCheck,
                    icon: const Icon(Icons.health_and_safety_outlined),
                    label: const Text('Run Data Health Check'),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Included Data',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 9),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Column(
                    children: [
                      _dataRow(
                        icon: Icons.list_alt,
                        title: 'Active Tasks',
                        value: '$taskCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.sticky_note_2_outlined,
                        title: 'Task Notes',
                        value: '$noteCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.category_outlined,
                        title: 'Custom Categories',
                        value: '$categoryCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.description_outlined,
                        title: 'Templates',
                        value: '$templateCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.checklist_outlined,
                        title: 'Tasks With Checklists',
                        value: '$checklistCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.archive_outlined,
                        title: 'Archived Tasks',
                        value: '$archiveCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.center_focus_strong_outlined,
                        title: 'Focus Sessions',
                        value: '$focusSessionCount',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.tune,
                        title: 'Focus Timer',
                        value:
                            '${focusSettings.focusMinutes}/${focusSettings.shortBreakMinutes}/${focusSettings.longBreakMinutes} min',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.today_outlined,
                        title: 'Daily Focus Goal',
                        value: '${focusSettings.dailyGoal} sessions',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.date_range_outlined,
                        title: 'Weekly Focus Goal',
                        value: '${focusGoals.weeklySessionsGoal} sessions',
                      ),

                      const Divider(height: 1),

                      _dataRow(
                        icon: Icons.hourglass_bottom_outlined,
                        title: 'Monthly Focus Goal',
                        value: '${focusGoals.monthlyMinutesGoal} min',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // EXPORT
                // ==========================================
                SizedBox(
                  height: 55,
                  child: FilledButton.icon(
                    onPressed: working ? null : _export,
                    icon: working
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.content_copy_outlined),
                    label: const Text('Export Full Backup'),
                  ),
                ),

                const SizedBox(height: 10),

                // ==========================================
                // IMPORT
                // ==========================================
                SizedBox(
                  height: 55,
                  child: OutlinedButton.icon(
                    onPressed: working ? null : _import,
                    icon: const Icon(Icons.restore),
                    label: const Text('Import From Clipboard'),
                  ),
                ),

                const SizedBox(height: 18),

                // ==========================================
                // SAFETY INFO
                // ==========================================
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.security_outlined,
                        size: 19,
                        color: Colors.orange,
                      ),

                      SizedBox(width: 9),

                      Expanded(
                        child: Text(
                          'Keep backup JSON private because v6 can contain the full text of your Task Notes. Imported running Focus Timers restore paused.',
                          style: TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'v6 includes tasks, Task Notes, categories, templates, checklists, archive, saved views, filters, grouping state, reminders, Focus history, Focus Timer settings, timer state, daily goal, weekly goal and monthly focus-minutes goal.',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
    );
  }
}
