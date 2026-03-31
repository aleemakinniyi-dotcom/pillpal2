import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/error_helper.dart';
import '../models/medication_log.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';

class AdherenceTrackingScreen extends StatefulWidget {
  const AdherenceTrackingScreen({super.key});

  @override
  State<AdherenceTrackingScreen> createState() =>
      _AdherenceTrackingScreenState();
}

class _AdherenceTrackingScreenState
    extends State<AdherenceTrackingScreen> {
  final _authService = AuthService();
  final _dbService = DatabaseService.instance;

  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  List<MedicationLog> _logs = [];
  final Map<DateTime, List<MedicationLog>> _logsByDate = {};
  bool _isLoading = true;
  int _currentStreak = 0;
  double _weeklyAdherence = 0.0;
  double _monthlyAdherence = 0.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final userId = _authService.currentUserId!;
      final now = DateTime.now();
      final thirtyDaysAgo = now.subtract(const Duration(days: 30));

      final logs = await _dbService.getMedicationLogs(
        userId,
        startDate: thirtyDaysAgo,
        endDate: now,
      );

      _groupLogsByDate(logs);
      // Pass fresh logs directly — _logs field hasn’t been updated yet via setState
      _currentStreak = _computeStreak(logs);
      _weeklyAdherence = _calculateAdherenceForPeriod(logs, 7);
      _monthlyAdherence = _calculateAdherenceForPeriod(logs, 30);

      setState(() {
        _logs = logs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHelper.friendly(e)),
            backgroundColor: AppTheme.accentCoral,
          ),
        );
      }
    }
  }

  void _groupLogsByDate(List<MedicationLog> logs) {
    _logsByDate.clear();
    for (var log in logs) {
      final date = DateTime(log.scheduledTime.year, log.scheduledTime.month,
          log.scheduledTime.day);
      _logsByDate.putIfAbsent(date, () => []).add(log);
    }
  }

  int _computeStreak(List<MedicationLog> logs) {
    final takenDays = <String>{};
    for (final log in logs) {
      if (log.status == 'taken') {
        final d = log.scheduledTime;
        takenDays.add('${d.year}-${d.month}-${d.day}');
      }
    }
    final now = DateTime.now();
    // Start from yesterday so an incomplete today does not reset the streak.
    int streak = 0;
    final todayKey = '${now.year}-${now.month}-${now.day}';
    if (takenDays.contains(todayKey)) streak = 1;
    for (int i = 1; i < 30; i++) {
      final date = now.subtract(Duration(days: i));
      final key = '${date.year}-${date.month}-${date.day}';
      if (takenDays.contains(key)) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  double _calculateAdherenceForPeriod(
      List<MedicationLog> logs, int days) {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days));
    final relevant =
        logs.where((l) => l.scheduledTime.isAfter(start)).toList();
    if (relevant.isEmpty) return 0.0;
    final taken = relevant.where((l) => l.status == 'taken').length;
    return (taken / relevant.length) * 100;
  }

  List<FlSpot> _getWeeklyChartData() {
    final spots = <FlSpot>[];
    final now = DateTime.now();
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final start = DateTime(date.year, date.month, date.day);
      final end = start.add(const Duration(days: 1));
      final dayLogs = _logs
          .where((l) =>
              l.scheduledTime.isAfter(start) &&
              l.scheduledTime.isBefore(end))
          .toList();
      double adherence = 0.0;
      if (dayLogs.isNotEmpty) {
        final taken = dayLogs.where((l) => l.status == 'taken').length;
        adherence = (taken / dayLogs.length) * 100;
      }
      spots.add(FlSpot((6 - i).toDouble(), adherence));
    }
    return spots;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Adherence Tracking')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatsCards(),
                    const SizedBox(height: 24),
                    _buildWeeklyChart(),
                    const SizedBox(height: 24),
                    _buildCalendar(),
                    const SizedBox(height: 24),
                    _buildDayDetails(),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatsCards() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard('Streak', '$_currentStreak days',
              Icons.local_fire_department, AppTheme.accentCoral),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
              'Weekly',
              '${_weeklyAdherence.toStringAsFixed(0)}%',
              Icons.calendar_view_week,
              AppTheme.primaryBlue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
              'Monthly',
              '${_monthlyAdherence.toStringAsFixed(0)}%',
              Icons.calendar_month,
              AppTheme.secondaryMint),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: color, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(title, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyChart() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final axisColor = isDark ? Colors.white54 : AppTheme.subtleGrey;

    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weekly Adherence',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i >= 0 && i <= 6) {
                            // index 0 = 6 days ago, index 6 = today
                            final date = DateTime.now()
                                .subtract(Duration(days: 6 - i));
                            final label = DateFormat('E').format(date);
                            return Text(label,
                                style: TextStyle(
                                    fontSize: 11, color: axisColor));
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) => Text(
                          '${value.toInt()}%',
                          style:
                              TextStyle(fontSize: 10, color: axisColor),
                        ),
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  minY: 0,
                  maxY: 100,
                  lineBarsData: [
                    LineChartBarData(
                      spots: _getWeeklyChartData(),
                      isCurved: true,
                      color: AppTheme.primaryBlue,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppTheme.primaryBlue.withValues(alpha: 0.1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar() {
    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: TableCalendar(
          firstDay:
              DateTime.now().subtract(const Duration(days: 365)),
          lastDay: DateTime.now(),
          focusedDay: _focusedDay,
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          calendarFormat: CalendarFormat.month,
          onDaySelected: (selectedDay, focusedDay) {
            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          calendarStyle: CalendarStyle(
            selectedDecoration: const BoxDecoration(
                color: AppTheme.primaryBlue, shape: BoxShape.circle),
            todayDecoration: const BoxDecoration(
                color: AppTheme.secondaryMint, shape: BoxShape.circle),
            markerDecoration: const BoxDecoration(
                color: AppTheme.successGreen, shape: BoxShape.circle),
          ),
          eventLoader: (day) {
            final normalizedDay =
                DateTime(day.year, day.month, day.day);
            return _logsByDate[normalizedDay] ?? [];
          },
        ),
      ),
    );
  }

  Widget _buildDayDetails() {
    final normalizedDay = DateTime(
        _selectedDay.year, _selectedDay.month, _selectedDay.day);
    final dayLogs = _logsByDate[normalizedDay] ?? [];

    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(DateFormat('EEEE, MMMM d, y').format(_selectedDay),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            if (dayLogs.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('No medications logged for this day'),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: dayLogs.length,
                itemBuilder: (context, index) {
                  final log = dayLogs[index];
                  final isTaken = log.status == 'taken';
                  return ListTile(
                    leading: Icon(
                      isTaken
                          ? Icons.check_circle
                          : Icons.cancel,
                      color: isTaken
                          ? AppTheme.successGreen
                          : AppTheme.accentCoral,
                    ),
                    title: Text(log.medicationName),
                    subtitle: Text(
                      '${DateFormat('HH:mm').format(log.scheduledTime)} · ${log.status}',
                    ),
                    trailing: log.takenTime != null
                        ? Text(
                            'Taken: ${DateFormat('HH:mm').format(log.takenTime!)}',
                            style:
                                Theme.of(context).textTheme.bodySmall,
                          )
                        : null,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
