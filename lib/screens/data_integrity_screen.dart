import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';
import '../services/task_archive_storage.dart';
import '../services/task_checklist_storage.dart';
import '../services/task_note_storage.dart';

import 'orphan_checklist_recovery_screen.dart';
import 'orphan_note_recovery_screen.dart';

enum IntegritySeverity { critical, warning, info, passed }

class IntegrityIssue {
  final IntegritySeverity severity;
  final String title;
  final String description;

  const IntegrityIssue({
    required this.severity,
    required this.title,
    required this.description,
  });
}

class DataIntegrityScreen extends StatefulWidget {
  const DataIntegrityScreen({super.key});

  @override
  State<DataIntegrityScreen> createState() => _DataIntegrityScreenState();
}

class _DataIntegrityScreenState extends State<DataIntegrityScreen> {
  bool loading = true;

  List<IntegrityIssue> issues = [];

  int activeTaskCount = 0;
  int checklistTaskCount = 0;
  int archivedTaskCount = 0;
  int focusSessionCount = 0;
  int taskNoteCount = 0;

  int orphanChecklistCount = 0;
  int orphanNoteCount = 0;

  @override
  void initState() {
    super.initState();

    _runAudit();
  }

  // ============================================================
  // RECOVERY
  // ============================================================

  Future<void> _openChecklistRecovery() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrphanChecklistRecoveryScreen()),
    );

    await _runAudit();
  }

  Future<void> _openNoteRecovery() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrphanNoteRecoveryScreen()),
    );

    await _runAudit();
  }

  // ============================================================
  // AUDIT
  // ============================================================

  Future<void> _runAudit() async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }

    final Map<int, List<TaskChecklistItem>> checklists =
        await TaskChecklistStorage.getAllChecklists();

    final Map<int, String> notes = await TaskNoteStorage.getAllNotes();

    final List<ArchivedTaskEntry> archive =
        await TaskArchiveStorage.getArchivedTasks();

    final List<FocusSession> focusSessions =
        await FocusSessionStorage.getSessions();

    final List<IntegrityIssue> found = [];

    // ==========================================================
    // ACTIVE TASK IDS
    // ==========================================================

    final Set<int> activeTaskIds = taskList
        .map((task) => task.notificationId)
        .toSet();

    final Map<int, int> activeIdCounts = {};

    for (final TaskModel task in taskList) {
      activeIdCounts[task.notificationId] =
          (activeIdCounts[task.notificationId] ?? 0) + 1;
    }

    final List<int> duplicateActiveIds = activeIdCounts.entries
        .where((entry) => entry.value > 1)
        .map((entry) => entry.key)
        .toList();

    if (duplicateActiveIds.isNotEmpty) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.critical,
          title: 'Duplicate Active Task IDs',
          description:
              '${duplicateActiveIds.length} notification IDs are used by multiple active tasks. This can affect reminders, notes, checklists and recurring links.',
        ),
      );
    } else {
      found.add(
        const IntegrityIssue(
          severity: IntegritySeverity.passed,
          title: 'Active Task IDs',
          description: 'No duplicate active task IDs were detected.',
        ),
      );
    }

    // ==========================================================
    // EMPTY TITLES
    // ==========================================================

    final int emptyTitles = taskList.where((task) {
      return task.title.trim().isEmpty;
    }).length;

    if (emptyTitles > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Tasks With Empty Titles',
          description:
              '$emptyTitles active ${emptyTitles == 1 ? 'task has' : 'tasks have'} an empty title.',
        ),
      );
    }

    // ==========================================================
    // COMPLETION STATE
    // ==========================================================

    final int completedWithoutDate = taskList.where((task) {
      return task.completed && task.completedAt == null;
    }).length;

    if (completedWithoutDate > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Missing Completion Dates',
          description:
              '$completedWithoutDate completed ${completedWithoutDate == 1 ? 'task does' : 'tasks do'} not have completedAt data. Older tasks may legitimately have this state.',
        ),
      );
    }

    final int pendingWithCompletionDate = taskList.where((task) {
      return !task.completed && task.completedAt != null;
    }).length;

    if (pendingWithCompletionDate > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Pending Tasks With Completion Dates',
          description:
              '$pendingWithCompletionDate pending ${pendingWithCompletionDate == 1 ? 'task still has' : 'tasks still have'} completedAt data.',
        ),
      );
    }

    // ==========================================================
    // CHECKLISTS
    // ==========================================================

    final List<int> orphanChecklistIds = checklists.keys.where((taskId) {
      return !activeTaskIds.contains(taskId);
    }).toList();

    if (orphanChecklistIds.isNotEmpty) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Orphan Checklist Data',
          description:
              '${orphanChecklistIds.length} checklist ${orphanChecklistIds.length == 1 ? 'record belongs' : 'records belong'} to task IDs that are not currently active. No data has been deleted.',
        ),
      );
    } else {
      found.add(
        const IntegrityIssue(
          severity: IntegritySeverity.passed,
          title: 'Checklist References',
          description:
              'Every stored checklist currently maps to an active task.',
        ),
      );
    }

    int duplicateChecklistItemIds = 0;
    int emptyChecklistItems = 0;

    for (final List<TaskChecklistItem> items in checklists.values) {
      final Set<String> ids = {};

      for (final TaskChecklistItem item in items) {
        if (!ids.add(item.id)) {
          duplicateChecklistItemIds++;
        }

        if (item.text.trim().isEmpty) {
          emptyChecklistItems++;
        }
      }
    }

    if (duplicateChecklistItemIds > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Duplicate Checklist Item IDs',
          description:
              '$duplicateChecklistItemIds duplicate checklist item ${duplicateChecklistItemIds == 1 ? 'ID was' : 'IDs were'} detected.',
        ),
      );
    }

    if (emptyChecklistItems > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Empty Checklist Items',
          description:
              '$emptyChecklistItems checklist ${emptyChecklistItems == 1 ? 'item has' : 'items have'} empty text.',
        ),
      );
    }

    // ==========================================================
    // TASK NOTES
    // ==========================================================

    final List<int> orphanNoteIds = notes.keys.where((taskId) {
      return !activeTaskIds.contains(taskId);
    }).toList();

    if (orphanNoteIds.isNotEmpty) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Orphan Task Notes',
          description:
              '${orphanNoteIds.length} Task ${orphanNoteIds.length == 1 ? 'Note belongs' : 'Notes belong'} to task IDs that are not currently active. They can be reviewed and manually recovered.',
        ),
      );
    } else {
      found.add(
        const IntegrityIssue(
          severity: IntegritySeverity.passed,
          title: 'Task Note References',
          description:
              'Every stored Task Note currently maps to an active task.',
        ),
      );
    }

    final int emptyStoredNotes = notes.values.where((note) {
      return note.trim().isEmpty;
    }).length;

    if (emptyStoredNotes > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.info,
          title: 'Empty Stored Notes',
          description:
              '$emptyStoredNotes stored ${emptyStoredNotes == 1 ? 'note is' : 'notes are'} empty. Normal TaskNoteStorage saves usually remove empty notes.',
        ),
      );
    }

    // ==========================================================
    // ARCHIVE
    // ==========================================================

    final Set<int> archivedTaskIds = archive
        .map((entry) => entry.task.notificationId)
        .toSet();

    final Set<int> activeArchiveConflicts = activeTaskIds.intersection(
      archivedTaskIds,
    );

    if (activeArchiveConflicts.isNotEmpty) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.critical,
          title: 'Active / Archive ID Conflict',
          description:
              '${activeArchiveConflicts.length} task ${activeArchiveConflicts.length == 1 ? 'ID exists' : 'IDs exist'} in both active tasks and archive. Restore/delete behavior should be reviewed before modifying these records.',
        ),
      );
    } else {
      found.add(
        const IntegrityIssue(
          severity: IntegritySeverity.passed,
          title: 'Archive Separation',
          description: 'No active task IDs are duplicated inside the archive.',
        ),
      );
    }

    final Map<int, int> archiveIdCounts = {};

    for (final ArchivedTaskEntry entry in archive) {
      archiveIdCounts[entry.task.notificationId] =
          (archiveIdCounts[entry.task.notificationId] ?? 0) + 1;
    }

    final int duplicateArchivedTasks = archiveIdCounts.values.where((count) {
      return count > 1;
    }).length;

    if (duplicateArchivedTasks > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Duplicate Archived Task IDs',
          description:
              '$duplicateArchivedTasks archived task ${duplicateArchivedTasks == 1 ? 'ID appears' : 'IDs appear'} more than once.',
        ),
      );
    }

    // ==========================================================
    // RECURRING LINKS
    // ==========================================================

    int missingRecurringChildren = 0;
    int invalidSelfLinks = 0;

    final Map<int, int> recurringChildReferences = {};

    for (final TaskModel task in taskList) {
      final int? childId = task.generatedNextNotificationId;

      if (childId == null) {
        continue;
      }

      if (childId == task.notificationId) {
        invalidSelfLinks++;

        continue;
      }

      recurringChildReferences[childId] =
          (recurringChildReferences[childId] ?? 0) + 1;

      if (!activeTaskIds.contains(childId)) {
        missingRecurringChildren++;
      }
    }

    if (invalidSelfLinks > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.critical,
          title: 'Invalid Recurring Self-Link',
          description:
              '$invalidSelfLinks recurring ${invalidSelfLinks == 1 ? 'task points' : 'tasks point'} to its own notification ID.',
        ),
      );
    }

    if (missingRecurringChildren > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.info,
          title: 'Missing Recurring Child Links',
          description:
              '$missingRecurringChildren recurring parent ${missingRecurringChildren == 1 ? 'references' : 'tasks reference'} a generated child that is not currently active.',
        ),
      );
    }

    final int sharedRecurringChildren = recurringChildReferences.values.where((
      count,
    ) {
      return count > 1;
    }).length;

    if (sharedRecurringChildren > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.warning,
          title: 'Shared Recurring Child IDs',
          description:
              '$sharedRecurringChildren generated child ${sharedRecurringChildren == 1 ? 'ID is' : 'IDs are'} referenced by multiple parent tasks.',
        ),
      );
    }

    // ==========================================================
    // FOCUS LINKS
    // ==========================================================

    int historicFocusLinks = 0;

    for (final FocusSession session in focusSessions) {
      final int? taskId = session.taskId;

      if (taskId == null) {
        continue;
      }

      if (!activeTaskIds.contains(taskId) &&
          !archivedTaskIds.contains(taskId)) {
        historicFocusLinks++;
      }
    }

    if (historicFocusLinks > 0) {
      found.add(
        IntegrityIssue(
          severity: IntegritySeverity.info,
          title: 'Historical Focus Task Links',
          description:
              '$historicFocusLinks focus ${historicFocusLinks == 1 ? 'session references' : 'sessions reference'} task IDs that are no longer active or archived.',
        ),
      );
    }

    // ==========================================================
    // EMPTY TASK LIST SAFETY
    // ==========================================================

    if (taskList.isEmpty &&
        (checklists.isNotEmpty ||
            notes.isNotEmpty ||
            archive.isNotEmpty ||
            focusSessions.isNotEmpty)) {
      found.add(
        const IntegrityIssue(
          severity: IntegritySeverity.info,
          title: 'No Active Tasks Loaded',
          description:
              'The active task list is empty while other stored data exists. Health Check will not automatically clean anything because the task list could simply not be loaded yet.',
        ),
      );
    }

    // ==========================================================
    // SORT
    // ==========================================================

    found.sort((first, second) {
      return _severityOrder(
        first.severity,
      ).compareTo(_severityOrder(second.severity));
    });

    if (!mounted) {
      return;
    }

    setState(() {
      issues = found;

      activeTaskCount = taskList.length;

      checklistTaskCount = checklists.length;

      taskNoteCount = notes.length;

      archivedTaskCount = archive.length;

      focusSessionCount = focusSessions.length;

      orphanChecklistCount = orphanChecklistIds.length;

      orphanNoteCount = orphanNoteIds.length;

      loading = false;
    });
  }

  // ============================================================
  // SEVERITY
  // ============================================================

  static int _severityOrder(IntegritySeverity severity) {
    switch (severity) {
      case IntegritySeverity.critical:
        return 0;

      case IntegritySeverity.warning:
        return 1;

      case IntegritySeverity.info:
        return 2;

      case IntegritySeverity.passed:
        return 3;
    }
  }

  int _countSeverity(IntegritySeverity severity) {
    return issues.where((issue) {
      return issue.severity == severity;
    }).length;
  }

  // ============================================================
  // COPY REPORT
  // ============================================================

  Future<void> _copyReport() async {
    final StringBuffer buffer = StringBuffer();

    buffer.writeln('TASK MANAGER DATA INTEGRITY REPORT');

    buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');

    buffer.writeln();

    buffer.writeln('Active Tasks: $activeTaskCount');

    buffer.writeln('Checklist Records: $checklistTaskCount');

    buffer.writeln('Orphan Checklists: $orphanChecklistCount');

    buffer.writeln('Task Notes: $taskNoteCount');

    buffer.writeln('Orphan Notes: $orphanNoteCount');

    buffer.writeln('Archived Tasks: $archivedTaskCount');

    buffer.writeln('Focus Sessions: $focusSessionCount');

    buffer.writeln();

    for (final IntegrityIssue issue in issues) {
      buffer.writeln(
        '[${_severityName(issue.severity).toUpperCase()}] ${issue.title}',
      );

      buffer.writeln(issue.description);

      buffer.writeln();
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Data Integrity report copied to clipboard.'),
      ),
    );
  }

  String _severityName(IntegritySeverity severity) {
    switch (severity) {
      case IntegritySeverity.critical:
        return 'Critical';

      case IntegritySeverity.warning:
        return 'Warning';

      case IntegritySeverity.info:
        return 'Info';

      case IntegritySeverity.passed:
        return 'Passed';
    }
  }

  IconData _severityIcon(IntegritySeverity severity) {
    switch (severity) {
      case IntegritySeverity.critical:
        return Icons.error_outline;

      case IntegritySeverity.warning:
        return Icons.warning_amber_outlined;

      case IntegritySeverity.info:
        return Icons.info_outline;

      case IntegritySeverity.passed:
        return Icons.check_circle_outline;
    }
  }

  Color _severityColor(IntegritySeverity severity) {
    switch (severity) {
      case IntegritySeverity.critical:
        return Colors.red;

      case IntegritySeverity.warning:
        return Colors.orange;

      case IntegritySeverity.info:
        return Colors.blue;

      case IntegritySeverity.passed:
        return Colors.green;
    }
  }

  // ============================================================
  // SUMMARY
  // ============================================================

  Widget _summaryItem({
    required String title,
    required int count,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 7),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20),

            const SizedBox(height: 5),

            Text(
              '$count',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ISSUE CARD
  // ============================================================

  Widget _issueCard(IntegrityIssue issue) {
    final Color color = _severityColor(issue.severity);

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(_severityIcon(issue.severity), color: color),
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
                          issue.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),

                      const SizedBox(width: 7),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _severityName(issue.severity),
                          style: TextStyle(
                            color: color,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  Text(
                    issue.description,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                      height: 1.4,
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

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final int critical = _countSeverity(IntegritySeverity.critical);

    final int warnings = _countSeverity(IntegritySeverity.warning);

    final int passed = _countSeverity(IntegritySeverity.passed);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Data Health Check',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Copy Report',
            onPressed: loading ? null : _copyReport,
            icon: const Icon(Icons.copy_outlined),
          ),

          IconButton(
            tooltip: 'Run Again',
            onPressed: loading ? null : _runAudit,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _runAudit,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  // ============================================
                  // STATUS
                  // ============================================
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: critical > 0
                          ? Colors.red.withValues(alpha: 0.08)
                          : Theme.of(context).colorScheme.primaryContainer
                                .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          critical > 0
                              ? Icons.error_outline
                              : warnings > 0
                              ? Icons.health_and_safety_outlined
                              : Icons.verified_outlined,
                          size: 37,
                          color: critical > 0
                              ? Colors.red
                              : warnings > 0
                              ? Colors.orange
                              : Colors.green,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                critical > 0
                                    ? 'Data conflicts detected'
                                    : warnings > 0
                                    ? 'Data is usable with some warnings'
                                    : 'No major integrity issues detected',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 3),

                              const Text(
                                'Health Check is read-only. Nothing is automatically deleted or repaired.',
                                style: TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ============================================
                  // RECOVERY BUTTONS
                  // ============================================
                  if (orphanChecklistCount > 0) ...[
                    const SizedBox(height: 10),

                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _openChecklistRecovery,
                        icon: const Icon(Icons.playlist_add_check_outlined),
                        label: Text(
                          'Recover $orphanChecklistCount Orphan ${orphanChecklistCount == 1 ? 'Checklist' : 'Checklists'}',
                        ),
                      ),
                    ),
                  ],

                  if (orphanNoteCount > 0) ...[
                    const SizedBox(height: 10),

                    SizedBox(
                      height: 52,
                      child: FilledButton.tonalIcon(
                        onPressed: _openNoteRecovery,
                        icon: const Icon(Icons.sticky_note_2_outlined),
                        label: Text(
                          'Recover $orphanNoteCount Orphan ${orphanNoteCount == 1 ? 'Note' : 'Notes'}',
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 15),

                  // ============================================
                  // DATA COUNTS
                  // ============================================
                  Row(
                    children: [
                      _summaryItem(
                        title: 'Tasks',
                        count: activeTaskCount,
                        icon: Icons.assignment_outlined,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Checklists',
                        count: checklistTaskCount,
                        icon: Icons.checklist_outlined,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Notes',
                        count: taskNoteCount,
                        icon: Icons.sticky_note_2_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 7),

                  Row(
                    children: [
                      _summaryItem(
                        title: 'Archive',
                        count: archivedTaskCount,
                        icon: Icons.archive_outlined,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Focus',
                        count: focusSessionCount,
                        icon: Icons.center_focus_strong_outlined,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Orphans',
                        count: orphanChecklistCount + orphanNoteCount,
                        icon: Icons.link_off_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      _summaryItem(
                        title: 'Critical',
                        count: critical,
                        icon: Icons.error_outline,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Warnings',
                        count: warnings,
                        icon: Icons.warning_amber_outlined,
                      ),

                      const SizedBox(width: 7),

                      _summaryItem(
                        title: 'Passed',
                        count: passed,
                        icon: Icons.check_circle_outline,
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  const Text(
                    'Audit Results',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 9),

                  ...issues.map(_issueCard),

                  const SizedBox(height: 10),

                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 19,
                          color: Colors.blue,
                        ),

                        SizedBox(width: 9),

                        Expanded(
                          child: Text(
                            'Checklist and Note recovery are always manual. Destination data is saved first, and orphan records are removed only after a successful recovery.',
                            style: TextStyle(fontSize: 11, height: 1.4),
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
