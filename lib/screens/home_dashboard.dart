import 'package:flutter/material.dart';

class HomeDashboard extends StatelessWidget {
  final int totalTasks;
  final int pendingTasks;
  final int overdueTasks;
  final int dueSoonTasks;
  final int completedToday;
  final int completedTasks;

  final VoidCallback onAllTasksTap;
  final VoidCallback onPendingTap;
  final VoidCallback onOverdueTap;
  final VoidCallback onDueSoonTap;
  final VoidCallback onCompletedTodayTap;

  const HomeDashboard({
    super.key,
    required this.totalTasks,
    required this.pendingTasks,
    required this.overdueTasks,
    required this.dueSoonTasks,
    required this.completedToday,
    required this.completedTasks,
    required this.onAllTasksTap,
    required this.onPendingTap,
    required this.onOverdueTap,
    required this.onDueSoonTap,
    required this.onCompletedTodayTap,
  });

  // ============================================================
  // STAT CARD
  // ============================================================

  Widget _statCard({
    required BuildContext context,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.20)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),

              const SizedBox(height: 12),

              Text(
                '$count',
                style: TextStyle(
                  color: color,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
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
    final double progress = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;

    final int progressPercent = (progress * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ======================================================
        // TITLE
        // ======================================================
        Row(
          children: [
            const Expanded(
              child: Text(
                'Overview',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),

            TextButton(onPressed: onAllTasksTap, child: const Text('View All')),
          ],
        ),

        const SizedBox(height: 8),

        // ======================================================
        // FIRST ROW
        // ======================================================
        Row(
          children: [
            _statCard(
              context: context,
              title: 'Total Tasks',
              count: totalTasks,
              icon: Icons.assignment_outlined,
              color: const Color(0xFF2456DF),
              onTap: onAllTasksTap,
            ),

            const SizedBox(width: 10),

            _statCard(
              context: context,
              title: 'Pending',
              count: pendingTasks,
              icon: Icons.pending_actions_outlined,
              color: const Color(0xFFB06A00),
              onTap: onPendingTap,
            ),
          ],
        ),

        const SizedBox(height: 10),

        // ======================================================
        // SECOND ROW
        // ======================================================
        Row(
          children: [
            _statCard(
              context: context,
              title: 'Overdue',
              count: overdueTasks,
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFD00000),
              onTap: onOverdueTap,
            ),

            const SizedBox(width: 10),

            _statCard(
              context: context,
              title: 'Due Soon',
              count: dueSoonTasks,
              icon: Icons.timer_outlined,
              color: const Color(0xFFE65100),
              onTap: onDueSoonTap,
            ),
          ],
        ),

        const SizedBox(height: 10),

        // ======================================================
        // COMPLETED TODAY
        // ======================================================
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onCompletedTodayTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF087A55).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFF087A55).withValues(alpha: 0.20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF087A55).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.task_alt, color: Color(0xFF087A55)),
                ),

                const SizedBox(width: 12),

                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Completed Today',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Tasks finished today',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),

                Text(
                  '$completedToday',
                  style: const TextStyle(
                    color: Color(0xFF087A55),
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // ======================================================
        // PROGRESS
        // ======================================================
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(Icons.insights_outlined, color: Color(0xFF2456DF)),

                  const SizedBox(width: 8),

                  const Expanded(
                    child: Text(
                      'Overall Progress',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),

                  Text(
                    '$progressPercent%',
                    style: const TextStyle(
                      color: Color(0xFF2456DF),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(20),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$completedTasks completed',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),

                  Text(
                    '$pendingTasks pending',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
