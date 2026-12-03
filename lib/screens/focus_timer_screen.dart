import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_model.dart';
import '../services/focus_session_storage.dart';

import 'focus_history_screen.dart';

class FocusTimerScreen extends StatefulWidget {
  final TaskModel? initialTask;

  const FocusTimerScreen({super.key, this.initialTask});

  @override
  State<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends State<FocusTimerScreen>
    with WidgetsBindingObserver {
  static const String _phaseKey = 'focusTimerPhase';

  static const String _remainingKey = 'focusTimerRemainingSeconds';

  static const String _runningKey = 'focusTimerRunning';

  static const String _targetEndKey = 'focusTimerTargetEnd';

  static const String _cycleKey = 'focusTimerCycleCount';

  static const String _selectedTaskKey = 'focusTimerSelectedTaskId';

  static const String _todayDateKey = 'focusTimerTodayDate';

  static const String _todaySessionsKey = 'focusTimerTodaySessions';

  static const String focusPhase = 'Focus';

  static const String shortBreakPhase = 'Short Break';

  static const String longBreakPhase = 'Long Break';

  static const List<String> phases = [
    focusPhase,
    shortBreakPhase,
    longBreakPhase,
  ];

  Timer? _ticker;

  bool loading = true;
  bool running = false;

  String phase = focusPhase;

  int remainingSeconds = 25 * 60;

  int cycleCount = 0;

  int todaySessions = 0;

  int? selectedTaskId;

  DateTime? targetEnd;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    selectedTaskId = widget.initialTask?.notificationId;

    _restoreState();
  }

  // ============================================================
  // LIFECYCLE
  // ============================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && running) {
      _syncFromClock();
    }
  }

  // ============================================================
  // HISTORY
  // ============================================================

  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FocusHistoryScreen()),
    );

    final int savedToday = await FocusSessionStorage.getTodaySessionCount();

    if (!mounted) {
      return;
    }

    setState(() {
      todaySessions = savedToday;
    });
  }

  // ============================================================
  // DURATION
  // ============================================================

  int _phaseDuration(String value) {
    switch (value) {
      case shortBreakPhase:
        return 5 * 60;

      case longBreakPhase:
        return 15 * 60;

      default:
        return 25 * 60;
    }
  }

  // ============================================================
  // TODAY
  // ============================================================

  String _todayKey() {
    final DateTime now = DateTime.now();

    return '${now.year}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // RESTORE STATE
  // ============================================================

  Future<void> _restoreState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    String savedPhase = prefs.getString(_phaseKey) ?? focusPhase;

    if (!phases.contains(savedPhase)) {
      savedPhase = focusPhase;
    }

    int restoredRemaining =
        prefs.getInt(_remainingKey) ?? _phaseDuration(savedPhase);

    bool restoredRunning = prefs.getBool(_runningKey) ?? false;

    final int restoredCycles = prefs.getInt(_cycleKey) ?? 0;

    int? restoredTaskId = prefs.getInt(_selectedTaskKey);

    if (widget.initialTask != null) {
      restoredTaskId = widget.initialTask!.notificationId;
    }

    DateTime? restoredTarget;

    final String? targetText = prefs.getString(_targetEndKey);

    if (targetText != null) {
      restoredTarget = DateTime.tryParse(targetText);
    }

    if (restoredRunning && restoredTarget != null) {
      restoredRemaining = restoredTarget.difference(DateTime.now()).inSeconds;

      if (restoredRemaining <= 0) {
        restoredRemaining = 0;
      }
    } else {
      restoredRunning = false;
      restoredTarget = null;
    }

    final int sessionHistoryToday =
        await FocusSessionStorage.getTodaySessionCount();

    final String? oldDate = prefs.getString(_todayDateKey);

    final int oldTodayCount = oldDate == _todayKey()
        ? prefs.getInt(_todaySessionsKey) ?? 0
        : 0;

    final int finalTodayCount = sessionHistoryToday > oldTodayCount
        ? sessionHistoryToday
        : oldTodayCount;

    if (!mounted) {
      return;
    }

    setState(() {
      phase = savedPhase;

      remainingSeconds = restoredRemaining;

      running = restoredRunning;

      targetEnd = restoredTarget;

      cycleCount = restoredCycles;

      selectedTaskId = restoredTaskId;

      todaySessions = finalTodayCount;

      loading = false;
    });

    _normalizeSelectedTask();

    if (running && remainingSeconds <= 0) {
      await _finishPhase(showMessage: false);

      return;
    }

    if (running) {
      _startTicker();
    }
  }

  // ============================================================
  // SAVE STATE
  // ============================================================

  Future<void> _saveState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setString(_phaseKey, phase);

    await prefs.setInt(_remainingKey, remainingSeconds);

    await prefs.setBool(_runningKey, running);

    await prefs.setInt(_cycleKey, cycleCount);

    await prefs.setString(_todayDateKey, _todayKey());

    await prefs.setInt(_todaySessionsKey, todaySessions);

    if (selectedTaskId != null) {
      await prefs.setInt(_selectedTaskKey, selectedTaskId!);
    } else {
      await prefs.remove(_selectedTaskKey);
    }

    if (targetEnd != null) {
      await prefs.setString(_targetEndKey, targetEnd!.toIso8601String());
    } else {
      await prefs.remove(_targetEndKey);
    }
  }

  // ============================================================
  // SELECTED TASK
  // ============================================================

  TaskModel? get selectedTask {
    if (selectedTaskId == null) {
      return null;
    }

    for (final TaskModel task in taskList) {
      if (task.notificationId == selectedTaskId) {
        return task;
      }
    }

    return null;
  }

  void _normalizeSelectedTask() {
    if (selectedTaskId == null) {
      return;
    }

    final bool exists = taskList.any(
      (task) => task.notificationId == selectedTaskId && !task.completed,
    );

    if (!exists) {
      setState(() {
        selectedTaskId = null;
      });

      _saveState();
    }
  }

  // ============================================================
  // TIMER
  // ============================================================

  void _startTicker() {
    _ticker?.cancel();

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncFromClock();
    });
  }

  Future<void> _syncFromClock() async {
    if (!running || targetEnd == null) {
      return;
    }

    final int seconds = targetEnd!.difference(DateTime.now()).inSeconds;

    if (seconds <= 0) {
      await _finishPhase();

      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      remainingSeconds = seconds;
    });
  }

  // ============================================================
  // START
  // ============================================================

  Future<void> _start() async {
    if (running) {
      return;
    }

    if (remainingSeconds <= 0) {
      remainingSeconds = _phaseDuration(phase);
    }

    targetEnd = DateTime.now().add(Duration(seconds: remainingSeconds));

    setState(() {
      running = true;
    });

    await _saveState();

    _startTicker();
  }

  // ============================================================
  // PAUSE
  // ============================================================

  Future<void> _pause() async {
    if (!running) {
      return;
    }

    if (targetEnd != null) {
      final int seconds = targetEnd!.difference(DateTime.now()).inSeconds;

      remainingSeconds = seconds > 0 ? seconds : 0;
    }

    _ticker?.cancel();

    setState(() {
      running = false;

      targetEnd = null;
    });

    await _saveState();
  }

  // ============================================================
  // RESET
  // ============================================================

  Future<void> _reset() async {
    _ticker?.cancel();

    setState(() {
      running = false;

      targetEnd = null;

      remainingSeconds = _phaseDuration(phase);
    });

    await _saveState();
  }

  // ============================================================
  // CHANGE PHASE
  // ============================================================

  Future<void> _changePhase(String newPhase) async {
    if (running) {
      return;
    }

    setState(() {
      phase = newPhase;

      remainingSeconds = _phaseDuration(newPhase);

      targetEnd = null;
    });

    await _saveState();
  }

  // ============================================================
  // FINISH
  // ============================================================

  Future<void> _finishPhase({bool showMessage = true}) async {
    _ticker?.cancel();

    final String finishedPhase = phase;

    final TaskModel? linkedTask = selectedTask;

    if (finishedPhase == focusPhase) {
      // NEW: save the completed focus session.
      await FocusSessionStorage.recordSession(
        durationMinutes: 25,
        taskId: linkedTask?.notificationId,
        taskTitle: linkedTask?.title,
      );

      cycleCount++;

      todaySessions = await FocusSessionStorage.getTodaySessionCount();

      if (cycleCount % 4 == 0) {
        phase = longBreakPhase;
      } else {
        phase = shortBreakPhase;
      }
    } else {
      phase = focusPhase;
    }

    running = false;

    targetEnd = null;

    remainingSeconds = _phaseDuration(phase);

    if (mounted) {
      setState(() {});
    }

    await _saveState();

    if (!mounted || !showMessage) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          finishedPhase == focusPhase
              ? 'Focus session complete. Session saved.'
              : 'Break complete. Ready to focus again.',
        ),
        action: finishedPhase == focusPhase
            ? SnackBarAction(label: 'HISTORY', onPressed: _openHistory)
            : null,
      ),
    );
  }

  // ============================================================
  // TASK PICKER
  // ============================================================

  Future<void> _pickTask() async {
    final List<TaskModel> pending = taskList
        .where((task) => !task.completed)
        .toList();

    pending.sort((first, second) {
      return first.date.compareTo(second.date);
    });

    final int? result = await showModalBottomSheet<int?>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Choose Focus Task',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                ListTile(
                  leading: const Icon(Icons.remove_circle_outline),
                  title: const Text('No task selected'),
                  onTap: () {
                    Navigator.pop(sheetContext, -1);
                  },
                ),

                const Divider(),

                Expanded(
                  child: pending.isEmpty
                      ? const Center(child: Text('No pending tasks available.'))
                      : RadioGroup<int>(
                          groupValue: selectedTaskId,
                          onChanged: (int? value) {
                            if (value == null) {
                              return;
                            }

                            Navigator.pop(sheetContext, value);
                          },
                          child: ListView.builder(
                            itemCount: pending.length,
                            itemBuilder: (context, index) {
                              final TaskModel task = pending[index];

                              return ListTile(
                                leading: Radio<int>(value: task.notificationId),

                                title: Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),

                                subtitle: Text(
                                  '${task.category} • ${task.priority} • ${task.time}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),

                                onTap: () {
                                  Navigator.pop(
                                    sheetContext,
                                    task.notificationId,
                                  );
                                },
                              );
                            },
                          ),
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

    setState(() {
      selectedTaskId = result == -1 ? null : result;
    });

    await _saveState();
  }

  // ============================================================
  // TASK DETAILS
  // ============================================================

  Future<void> _openSelectedTask() async {
    final TaskModel? task = selectedTask;

    if (task == null) {
      return;
    }

    await Navigator.pushNamed(context, '/task-details', arguments: task);

    _normalizeSelectedTask();

    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // FORMAT
  // ============================================================

  String _formatTime() {
    final int minutes = remainingSeconds ~/ 60;

    final int seconds = remainingSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  double get progress {
    final int duration = _phaseDuration(phase);

    if (duration <= 0) {
      return 0;
    }

    return (1 - (remainingSeconds / duration)).clamp(0.0, 1.0);
  }

  Color _phaseColor() {
    switch (phase) {
      case shortBreakPhase:
        return Colors.green;

      case longBreakPhase:
        return Colors.teal;

      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  IconData _phaseIcon() {
    switch (phase) {
      case shortBreakPhase:
        return Icons.coffee_outlined;

      case longBreakPhase:
        return Icons.self_improvement_outlined;

      default:
        return Icons.center_focus_strong_outlined;
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Color phaseColor = _phaseColor();

    final TaskModel? task = selectedTask;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus Timer',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Focus Analytics',
            onPressed: _openHistory,
            icon: const Icon(Icons.insights_outlined),
          ),

          IconButton(
            tooltip: 'Reset Timer',
            onPressed: _reset,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
              children: [
                // ==============================================
                // TODAY
                // ==============================================
                InkWell(
                  onTap: _openHistory,
                  borderRadius: BorderRadius.circular(17),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_fire_department_outlined),

                        const SizedBox(width: 10),

                        const Expanded(
                          child: Text(
                            'Focus sessions today',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),

                        Text(
                          '$todaySessions',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(width: 5),

                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ==============================================
                // PHASE
                // ==============================================
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: phases.map((item) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(item),
                          selected: phase == item,
                          onSelected: running
                              ? null
                              : (_) {
                                  _changePhase(item);
                                },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 30),

                // ==============================================
                // TIMER
                // ==============================================
                Center(
                  child: SizedBox(
                    width: 250,
                    height: 250,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 250,
                          height: 250,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 12,
                            color: phaseColor,
                            backgroundColor: phaseColor.withValues(alpha: 0.12),
                          ),
                        ),

                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_phaseIcon(), color: phaseColor, size: 34),

                            const SizedBox(height: 8),

                            Text(
                              _formatTime(),
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            Text(
                              phase,
                              style: TextStyle(
                                color: phaseColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ==============================================
                // CONTROLS
                // ==============================================
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: running ? _pause : _start,
                        icon: Icon(running ? Icons.pause : Icons.play_arrow),
                        label: Text(
                          running
                              ? 'Pause'
                              : remainingSeconds == _phaseDuration(phase)
                              ? 'Start'
                              : 'Resume',
                        ),
                      ),
                    ),

                    const SizedBox(width: 9),

                    OutlinedButton.icon(
                      onPressed: _reset,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset'),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // ==============================================
                // FOCUS TASK
                // ==============================================
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Focus Task',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    TextButton.icon(
                      onPressed: _pickTask,
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: Text(task == null ? 'Choose' : 'Change'),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                if (task == null)
                  InkWell(
                    onTap: _pickTask,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.add_task_outlined,
                            size: 40,
                            color: Colors.grey,
                          ),

                          SizedBox(height: 9),

                          Text(
                            'Choose a task to focus on',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),

                          SizedBox(height: 4),

                          Text(
                            'Optional. Timer also works without a selected task.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Card(
                    child: ListTile(
                      onTap: _openSelectedTask,
                      leading: CircleAvatar(
                        child: Icon(
                          task.pinned
                              ? Icons.push_pin
                              : Icons.assignment_outlined,
                        ),
                      ),
                      title: Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${task.category} • ${task.priority} • ${task.time}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),

                const SizedBox(height: 24),

                // ==============================================
                // ANALYTICS BUTTON
                // ==============================================
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _openHistory,
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('View Focus Analytics'),
                  ),
                ),

                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: phaseColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: phaseColor, size: 20),

                      const SizedBox(width: 9),

                      const Expanded(
                        child: Text(
                          '25 minutes Focus → 5 minutes Short Break. After every 4 completed focus sessions you get a 15-minute Long Break. Completed Focus sessions are saved automatically.',
                          style: TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _ticker?.cancel();

    super.dispose();
  }
}
