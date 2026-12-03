import 'package:flutter/material.dart';

import 'custom_review_screen.dart';
import 'focus_goal_progress_screen.dart';
import 'monthly_review_screen.dart';
import 'productivity_personal_bests_screen.dart';
import 'weekly_review_screen.dart';
import 'yearly_review_screen.dart';

class ReportsCenterScreen extends StatelessWidget {
  const ReportsCenterScreen({super.key});

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  // ============================================================
  // NAVIGATION
  // ============================================================

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  // ============================================================
  // WEEK RANGE
  // ============================================================

  DateTime _weekStart(DateTime value) {
    final DateTime day = DateTime(value.year, value.month, value.day);

    return day.subtract(Duration(days: day.weekday - 1));
  }

  String _shortDate(DateTime date) {
    return '${date.day} '
        '${_months[date.month - 1].substring(0, 3)}';
  }

  String _weekLabel() {
    final DateTime now = DateTime.now();

    final DateTime start = _weekStart(now);

    final DateTime end = start.add(const Duration(days: 6));

    if (start.year != end.year) {
      return '${_shortDate(start)} ${start.year} - '
          '${_shortDate(end)} ${end.year}';
    }

    return '${_shortDate(start)} - '
        '${_shortDate(end)} ${end.year}';
  }

  // ============================================================
  // REPORT CARD
  // ============================================================

  Widget _reportCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(radius: 24, child: Icon(icon, size: 24)),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 5),

              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Icon(Icons.chevron_right),
              ),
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
    final DateTime now = DateTime.now();

    final String month = _months[now.month - 1];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Reports Center',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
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
                Icon(Icons.analytics_outlined, size: 38),

                SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Productivity Reports',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 3),

                      Text(
                        'Review tasks, Focus activity, trends, goals and personal records.',
                        style: TextStyle(color: Colors.grey, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 17),

          // ====================================================
          // CURRENT PERIOD
          // ====================================================
          const Text(
            'Current Period',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 9),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Column(
              children: [
                _periodRow(
                  icon: Icons.date_range_outlined,
                  title: 'Week',
                  value: _weekLabel(),
                ),

                const Divider(height: 1),

                _periodRow(
                  icon: Icons.calendar_month_outlined,
                  title: 'Month',
                  value: '$month ${now.year}',
                ),

                const Divider(height: 1),

                _periodRow(
                  icon: Icons.calendar_today_outlined,
                  title: 'Year',
                  value: '${now.year}',
                ),
              ],
            ),
          ),

          const SizedBox(height: 23),

          // ====================================================
          // REVIEWS
          // ====================================================
          const Text(
            'Reviews',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 9),

          _reportCard(
            context: context,
            icon: Icons.view_week_outlined,
            title: 'Weekly Review',
            subtitle:
                'Compare this week with last week. See completed tasks, Focus sessions, active days and daily breakdown.',
            badge: '7 DAYS',
            onTap: () {
              _open(context, const WeeklyReviewScreen());
            },
          ),

          _reportCard(
            context: context,
            icon: Icons.calendar_month_outlined,
            title: 'Monthly Review',
            subtitle:
                'Review this month against the previous month, including productivity, Focus time and strongest weeks.',
            badge: 'MONTH',
            onTap: () {
              _open(context, const MonthlyReviewScreen());
            },
          ),

          _reportCard(
            context: context,
            icon: Icons.calendar_today_outlined,
            title: 'Yearly Review',
            subtitle:
                'See annual task and Focus totals, strongest months, active days and January-to-December performance.',
            badge: 'YEAR',
            onTap: () {
              _open(context, const YearlyReviewScreen());
            },
          ),

          _reportCard(
            context: context,
            icon: Icons.date_range_outlined,
            title: 'Custom Date Review',
            subtitle:
                'Choose any date range up to one year and analyze tasks, Focus minutes, active days and best days.',
            badge: 'CUSTOM',
            onTap: () {
              _open(context, const CustomReviewScreen());
            },
          ),

          const SizedBox(height: 13),

          // ====================================================
          // PERFORMANCE
          // ====================================================
          const Text(
            'Performance',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 9),

          _reportCard(
            context: context,
            icon: Icons.track_changes_outlined,
            title: 'Focus Goal Progress',
            subtitle:
                'Track daily, weekly and monthly Focus goals, remaining targets, streak and monthly projection.',
            badge: 'GOALS',
            onTap: () {
              _open(context, const FocusGoalProgressScreen());
            },
          ),

          _reportCard(
            context: context,
            icon: Icons.emoji_events_outlined,
            title: 'Personal Bests',
            subtitle:
                'View all-time productivity records including best day, best week, best month, streaks and Focus records.',
            badge: 'ALL TIME',
            onTap: () {
              _open(context, const ProductivityPersonalBestsScreen());
            },
          ),

          const SizedBox(height: 8),

          // ====================================================
          // INFO
          // ====================================================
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
                    'Reports Center is read-only. Opening reports does not modify tasks, Focus history, reminders, checklists, notes or recurring-task data.',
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
  // PERIOD ROW
  // ============================================================

  Widget _periodRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 18),

          const SizedBox(width: 9),

          Expanded(child: Text(title)),

          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
