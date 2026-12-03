import 'package:flutter/material.dart';

import 'focus_goal_progress_screen.dart';
import 'productivity_personal_bests_screen.dart';
import 'reports_center_screen.dart';

class FocusGoalsScreen extends StatelessWidget {
  const FocusGoalsScreen({super.key});

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus & Insights',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        children: [
          // ====================================================
          // HEADER
          // ====================================================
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
                Icon(Icons.center_focus_strong_outlined, size: 38),

                SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Focus Performance',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 3),

                      Text(
                        'Goals, personal records and productivity reports in one place.',
                        style: TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ====================================================
          // GOALS
          // ====================================================
          _menuCard(
            context: context,
            icon: Icons.track_changes_outlined,
            title: 'Goal Progress',
            description:
                'Daily, weekly and monthly Focus goals with remaining targets, weekly activity and month projection.',
            onTap: () {
              _open(context, const FocusGoalProgressScreen());
            },
          ),

          const SizedBox(height: 10),

          // ====================================================
          // PERSONAL BESTS
          // ====================================================
          _menuCard(
            context: context,
            icon: Icons.emoji_events_outlined,
            title: 'Personal Bests',
            description:
                'Best productivity day, strongest week and month, longest streaks, Focus records and task records.',
            onTap: () {
              _open(context, const ProductivityPersonalBestsScreen());
            },
          ),

          const SizedBox(height: 10),

          // ====================================================
          // REPORTS
          // ====================================================
          _menuCard(
            context: context,
            icon: Icons.analytics_outlined,
            title: 'Reports Center',
            description:
                'Open Weekly, Monthly, Yearly and Custom Reviews plus Focus Goals and all-time productivity records.',
            onTap: () {
              _open(context, const ReportsCenterScreen());
            },
          ),

          const SizedBox(height: 16),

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
                    'These analytics screens are read-only. They do not change task status, Focus history, reminders or recurring-task data.',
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

  // ============================================================
  // MENU CARD
  // ============================================================

  Widget _menuCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(radius: 25, child: Icon(icon, size: 26)),

              const SizedBox(width: 13),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      description,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
