import 'package:flutter/material.dart';

import '../services/focus_goal_storage.dart';
import '../services/focus_timer_settings.dart';

import 'focus_goal_progress_screen.dart';

class FocusTimerSettingsScreen extends StatefulWidget {
  const FocusTimerSettingsScreen({super.key});

  @override
  State<FocusTimerSettingsScreen> createState() =>
      _FocusTimerSettingsScreenState();
}

class _FocusTimerSettingsScreenState extends State<FocusTimerSettingsScreen> {
  bool loading = true;
  bool saving = false;

  int focusMinutes = 25;
  int shortBreakMinutes = 5;
  int longBreakMinutes = 15;
  int sessionsBeforeLongBreak = 4;
  int dailyGoal = 4;

  bool autoStartBreaks = false;
  bool autoStartFocus = false;

  int weeklySessionsGoal = 28;
  int monthlyMinutesGoal = 3000;

  static const List<int> focusOptions = [15, 20, 25, 30, 45, 60];

  static const List<int> shortBreakOptions = [5, 10, 15];

  static const List<int> longBreakOptions = [10, 15, 20, 30];

  static const List<int> cycleOptions = [2, 3, 4, 5, 6];

  static const List<int> dailyGoalOptions = [1, 2, 3, 4, 5, 6, 8, 10, 12];

  static const List<int> weeklyGoalOptions = [
    5,
    7,
    10,
    14,
    20,
    21,
    28,
    35,
    42,
    50,
  ];

  static const List<int> monthlyMinutesOptions = [
    300,
    600,
    900,
    1200,
    1500,
    2000,
    2500,
    3000,
    4000,
    5000,
  ];

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _load();
  }

  // ============================================================
  // LOAD
  // ============================================================

  Future<void> _load() async {
    final FocusTimerSettings timerSettings =
        await FocusTimerSettingsStorage.load();

    final FocusGoalSettings goalSettings = await FocusGoalStorage.load();

    if (!mounted) {
      return;
    }

    setState(() {
      focusMinutes = timerSettings.focusMinutes;

      shortBreakMinutes = timerSettings.shortBreakMinutes;

      longBreakMinutes = timerSettings.longBreakMinutes;

      sessionsBeforeLongBreak = timerSettings.sessionsBeforeLongBreak;

      dailyGoal = timerSettings.dailyGoal;

      autoStartBreaks = timerSettings.autoStartBreaks;

      autoStartFocus = timerSettings.autoStartFocus;

      weeklySessionsGoal = goalSettings.weeklySessionsGoal;

      monthlyMinutesGoal = goalSettings.monthlyMinutesGoal;

      loading = false;
    });
  }

  // ============================================================
  // OPEN GOAL PROGRESS
  // ============================================================

  Future<void> _openGoalProgress() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FocusGoalProgressScreen()),
    );

    await _load();
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<void> _save({bool closeAfterSave = true}) async {
    if (saving) {
      return;
    }

    setState(() {
      saving = true;
    });

    try {
      final FocusTimerSettings timerSettings = FocusTimerSettings(
        focusMinutes: focusMinutes,
        shortBreakMinutes: shortBreakMinutes,
        longBreakMinutes: longBreakMinutes,
        sessionsBeforeLongBreak: sessionsBeforeLongBreak,
        dailyGoal: dailyGoal,
        autoStartBreaks: autoStartBreaks,
        autoStartFocus: autoStartFocus,
      );

      final FocusGoalSettings goalSettings = FocusGoalSettings(
        weeklySessionsGoal: weeklySessionsGoal,
        monthlyMinutesGoal: monthlyMinutesGoal,
      );

      await FocusTimerSettingsStorage.save(timerSettings);

      await FocusGoalStorage.save(goalSettings);

      if (!mounted) {
        return;
      }

      _message('Focus settings saved.');

      if (closeAfterSave) {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        _message('Focus settings could not be saved.');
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
  // SAVE AND OPEN PROGRESS
  // ============================================================

  Future<void> _saveAndOpenProgress() async {
    await _save(closeAfterSave: false);

    if (!mounted) {
      return;
    }

    await _openGoalProgress();
  }

  // ============================================================
  // RESET
  // ============================================================

  Future<void> _reset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.restart_alt),

          title: const Text('Reset Focus Settings?'),

          content: const Text(
            'Timer durations, auto-start options and Focus goals will return to their default values. An in-progress timer is not modified by this screen.',
          ),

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
              child: const Text('Reset'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      saving = true;
    });

    try {
      await FocusTimerSettingsStorage.reset();

      await FocusGoalStorage.reset();

      final FocusTimerSettings timerDefaults =
          FocusTimerSettingsStorage.defaults;

      final FocusGoalSettings goalDefaults = FocusGoalStorage.defaults;

      if (!mounted) {
        return;
      }

      setState(() {
        focusMinutes = timerDefaults.focusMinutes;

        shortBreakMinutes = timerDefaults.shortBreakMinutes;

        longBreakMinutes = timerDefaults.longBreakMinutes;

        sessionsBeforeLongBreak = timerDefaults.sessionsBeforeLongBreak;

        dailyGoal = timerDefaults.dailyGoal;

        autoStartBreaks = timerDefaults.autoStartBreaks;

        autoStartFocus = timerDefaults.autoStartFocus;

        weeklySessionsGoal = goalDefaults.weeklySessionsGoal;

        monthlyMinutesGoal = goalDefaults.monthlyMinutesGoal;
      });

      _message('Focus settings reset to defaults.');
    } catch (_) {
      if (mounted) {
        _message('Settings could not be reset.');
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
  // SECTION
  // ============================================================

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 21),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          if (subtitle != null) ...[
            const SizedBox(height: 4),

            Text(
              subtitle,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 10,
                height: 1.35,
              ),
            ),
          ],

          const SizedBox(height: 14),

          ...children,
        ],
      ),
    );
  }

  // ============================================================
  // CHOICE TITLE
  // ============================================================

  Widget _choiceTitle(String title, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),

        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CHIPS
  // ============================================================

  Widget _chips({
    required List<int> values,
    required int selected,
    required ValueChanged<int> onChanged,
    String Function(int value)? labelBuilder,
  }) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: values.map((value) {
        return ChoiceChip(
          label: Text(labelBuilder?.call(value) ?? '$value'),

          selected: selected == value,

          onSelected: saving
              ? null
              : (isSelected) {
                  if (!isSelected) {
                    return;
                  }

                  onChanged(value);
                },
        );
      }).toList(),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final int estimatedDailyMinutes = dailyGoal * focusMinutes;

    final int estimatedWeeklyMinutes = weeklySessionsGoal * focusMinutes;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        actions: [
          IconButton(
            tooltip: 'Goal Progress',
            onPressed: loading || saving ? null : _saveAndOpenProgress,
            icon: const Icon(Icons.track_changes_outlined),
          ),

          IconButton(
            tooltip: 'Reset Defaults',
            onPressed: loading || saving ? null : _reset,
            icon: const Icon(Icons.restart_alt),
          ),

          IconButton(
            tooltip: 'Save',
            onPressed: loading || saving
                ? null
                : () {
                    _save();
                  },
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
                // ==========================================
                // HEADER
                // ==========================================
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.center_focus_strong_outlined, size: 34),

                          SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              'Focus System',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 11),

                      Text(
                        '$focusMinutes min Focus â€¢ '
                        '$shortBreakMinutes min short break â€¢ '
                        '$longBreakMinutes min long break',
                        style: const TextStyle(fontSize: 11),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        '$dailyGoal daily â€¢ '
                        '$weeklySessionsGoal weekly â€¢ '
                        '$monthlyMinutesGoal monthly minutes goal',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 11),

                // ==========================================
                // GOAL PROGRESS BUTTON
                // ==========================================
                SizedBox(
                  height: 52,
                  child: FilledButton.tonalIcon(
                    onPressed: saving ? null : _saveAndOpenProgress,
                    icon: const Icon(Icons.track_changes_outlined),
                    label: const Text('View Goal Progress'),
                  ),
                ),

                const SizedBox(height: 14),

                // ==========================================
                // FOCUS DURATION
                // ==========================================
                _section(
                  title: 'Focus Duration',
                  icon: Icons.timer_outlined,
                  subtitle: 'Length of one completed Focus session.',
                  children: [
                    _choiceTitle('Focus session', '$focusMinutes min'),

                    const SizedBox(height: 9),

                    _chips(
                      values: focusOptions,
                      selected: focusMinutes,
                      onChanged: (value) {
                        setState(() {
                          focusMinutes = value;
                        });
                      },
                      labelBuilder: (value) => '$value min',
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // BREAKS
                // ==========================================
                _section(
                  title: 'Break Durations',
                  icon: Icons.coffee_outlined,
                  children: [
                    _choiceTitle('Short break', '$shortBreakMinutes min'),

                    const SizedBox(height: 9),

                    _chips(
                      values: shortBreakOptions,
                      selected: shortBreakMinutes,
                      onChanged: (value) {
                        setState(() {
                          shortBreakMinutes = value;
                        });
                      },
                      labelBuilder: (value) => '$value min',
                    ),

                    const SizedBox(height: 18),

                    _choiceTitle('Long break', '$longBreakMinutes min'),

                    const SizedBox(height: 9),

                    _chips(
                      values: longBreakOptions,
                      selected: longBreakMinutes,
                      onChanged: (value) {
                        setState(() {
                          longBreakMinutes = value;
                        });
                      },
                      labelBuilder: (value) => '$value min',
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // CYCLE
                // ==========================================
                _section(
                  title: 'Pomodoro Cycle',
                  icon: Icons.repeat,
                  subtitle:
                      'A long break starts after this many completed Focus sessions.',
                  children: [
                    _choiceTitle(
                      'Sessions before long break',
                      '$sessionsBeforeLongBreak',
                    ),

                    const SizedBox(height: 9),

                    _chips(
                      values: cycleOptions,
                      selected: sessionsBeforeLongBreak,
                      onChanged: (value) {
                        setState(() {
                          sessionsBeforeLongBreak = value;
                        });
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // DAILY GOAL
                // ==========================================
                _section(
                  title: 'Daily Goal',
                  icon: Icons.today_outlined,
                  subtitle: 'Target completed Focus sessions per day.',
                  children: [
                    _choiceTitle('Focus sessions per day', '$dailyGoal'),

                    const SizedBox(height: 9),

                    _chips(
                      values: dailyGoalOptions,
                      selected: dailyGoal,
                      onChanged: (value) {
                        setState(() {
                          dailyGoal = value;
                        });
                      },
                    ),

                    const SizedBox(height: 9),

                    Text(
                      'â‰ˆ $estimatedDailyMinutes focus minutes per day',
                      style: const TextStyle(color: Colors.grey, fontSize: 10),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // WEEKLY GOAL
                // ==========================================
                _section(
                  title: 'Weekly Goal',
                  icon: Icons.date_range_outlined,
                  subtitle:
                      'Target number of completed Focus sessions during the calendar week.',
                  children: [
                    _choiceTitle('Sessions per week', '$weeklySessionsGoal'),

                    const SizedBox(height: 9),

                    _chips(
                      values: weeklyGoalOptions,
                      selected: weeklySessionsGoal,
                      onChanged: (value) {
                        setState(() {
                          weeklySessionsGoal = value;
                        });
                      },
                    ),

                    const SizedBox(height: 9),

                    Text(
                      'â‰ˆ $estimatedWeeklyMinutes focus minutes per week at $focusMinutes minutes per session',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // MONTHLY GOAL
                // ==========================================
                _section(
                  title: 'Monthly Goal',
                  icon: Icons.calendar_month_outlined,
                  subtitle:
                      'Target total Focus minutes for the current calendar month.',
                  children: [
                    _choiceTitle(
                      'Focus minutes per month',
                      '$monthlyMinutesGoal min',
                    ),

                    const SizedBox(height: 9),

                    _chips(
                      values: monthlyMinutesOptions,
                      selected: monthlyMinutesGoal,
                      onChanged: (value) {
                        setState(() {
                          monthlyMinutesGoal = value;
                        });
                      },
                      labelBuilder: (value) {
                        final double hours = value / 60;

                        if (hours == hours.roundToDouble()) {
                          return '${hours.round()}h';
                        }

                        return '${hours.toStringAsFixed(1)}h';
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ==========================================
                // AUTOMATION
                // ==========================================
                _section(
                  title: 'Automation',
                  icon: Icons.auto_mode_outlined,
                  subtitle:
                      'Controls what happens when a timer phase completes.',
                  children: [
                    SwitchListTile(
                      value: autoStartBreaks,
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.coffee_outlined),
                      title: const Text('Auto-start breaks'),
                      subtitle: const Text(
                        'Automatically start the next break after Focus completes.',
                      ),
                      onChanged: saving
                          ? null
                          : (value) {
                              setState(() {
                                autoStartBreaks = value;
                              });
                            },
                    ),

                    const Divider(),

                    SwitchListTile(
                      value: autoStartFocus,
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.play_circle_outline),
                      title: const Text('Auto-start Focus'),
                      subtitle: const Text(
                        'Automatically start Focus when a break finishes.',
                      ),
                      onChanged: saving
                          ? null
                          : (value) {
                              setState(() {
                                autoStartFocus = value;
                              });
                            },
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                // ==========================================
                // SAVE
                // ==========================================
                SizedBox(
                  height: 55,
                  child: FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () {
                            _save();
                          },
                    icon: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('Save Focus Settings'),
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
                          'Changing timer settings does not rewrite an in-progress Focus session. Goal Progress uses completed Focus sessions from your Focus history. Weekly and monthly goals are included in Full Backup v6.',
                          style: TextStyle(fontSize: 10, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
