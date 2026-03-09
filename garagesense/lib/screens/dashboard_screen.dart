import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';

class DashboardScreen extends StatefulWidget {
  final DatabaseReference dbRef;
  const DashboardScreen({super.key, required this.dbRef});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  String serviceStatus = "Analyzing...";
  int daysToService = 0;
  bool isHealthy = true;

  late final TabController _tabCtrl;
  late final TabController _tempTabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _tempTabCtrl = TabController(length: 3, vsync: this);
    _runPredictiveAnalysis();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _tempTabCtrl.dispose();
    super.dispose();
  }

  Future<void> _runPredictiveAnalysis() async {
    // ── Fetch last 168 hourly entries (≈ 1 week) ─────────────────────────
    final weekSnap = await widget.dbRef
        .child("history/hourly")
        .limitToLast(168)
        .get();

    if (!weekSnap.exists) {
      setState(() => serviceStatus = "Insufficient Data");
      return;
    }

    final weekData = weekSnap.value as Map;
    final entries = weekData.values.toList()
      ..sort((a, b) {
        final ta = int.tryParse(a['ts']?.toString() ?? '0') ?? 0;
        final tb = int.tryParse(b['ts']?.toString() ?? '0') ?? 0;
        return ta.compareTo(tb);
      });

    // ── Use pre-computed slopes (each = OLS from 60 readings/min per hour) ─
    final slopes = entries
        .map((e) => double.tryParse(e['slope']?.toString() ?? '0') ?? 0.0)
        .toList();

    // Weekly average slope (m/s² per minute), converted to per hour
    final double avgSlopePerMin = slopes.isEmpty
        ? 0.0
        : slopes.reduce((a, b) => a + b) / slopes.length;
    final double weeklySlope = avgSlopePerMin * 60; // → m/s² per hour

    // Current vibration = latest hourly avg_vib
    final double currentAvg = entries.isNotEmpty
        ? double.tryParse(entries.last['avg_vib']?.toString() ?? '0') ?? 0.0
        : 0.0;

    // ── RUL: hours until vibration reaches 15.0 m/s² ─────────────────────
    const double failureThreshold = 15.0;

    if (weeklySlope <= 0 || currentAvg >= failureThreshold) {
      setState(() {
        serviceStatus = weeklySlope <= 0
            ? "System Healthy"
            : "Critical — Service Now";
        daysToService = weeklySlope <= 0 ? 90 : 0;
        isHealthy = weeklySlope <= 0;
      });
      return;
    }

    final double hoursLeft = (failureThreshold - currentAvg) / weeklySlope;
    final int days = (hoursLeft / 24).round().clamp(0, 90);

    setState(() {
      daysToService = days;
      if (weeklySlope > 0.05) {
        serviceStatus = days <= 7
            ? "Service Required Soon"
            : "Accelerating Wear";
        isHealthy = days > 7;
      } else if (weeklySlope > 0.005) {
        serviceStatus = days <= 14 ? "Service Required Soon" : "Gradual Wear";
        isHealthy = days > 14;
      } else {
        serviceStatus = "System Healthy";
        isHealthy = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Predictive card
          _buildPredictiveCard(context),
          const SizedBox(height: 16),

          // 2. Live Telemetry
          Text(
            "Live Telemetry",
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          StreamBuilder(
            stream: widget.dbRef.child("live").onValue,
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final live = snapshot.data!.snapshot.value as Map;
              return Row(
                children: [
                  Expanded(
                    child: _buildLiveMetric(
                      context,
                      "Vibration",
                      "${live['vib']}",
                      "m/s²",
                      const Color(0xFFEA580C),
                      Icons.vibration_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildLiveMetric(
                      context,
                      "Temperature",
                      "${live['temp']}",
                      "°C",
                      cs.primary,
                      Icons.thermostat_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),

          // 3. Vibration History (tabbed)
          Text(
            "Vibration History",
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          _buildTabbedCharts(context),
          const SizedBox(height: 20),

          // 4. Temperature History (tabbed)
          Text(
            "Temperature History",
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          _buildTemperatureCharts(context),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ── Tabbed chart section ──────────────────────────────────────────────────

  Widget _buildTabbedCharts(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cardColor = Theme.of(context).cardColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tab bar
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: TabBar(
              controller: _tabCtrl,
              labelColor: cs.primary,
              unselectedLabelColor: cs.onSurfaceVariant,
              indicatorColor: cs.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              tabs: const [
                Tab(text: "Hourly"),
                Tab(text: "Daily"),
                Tab(text: "Weekly"),
              ],
            ),
          ),
          const Divider(height: 1),

          // Tab views (fixed height)
          SizedBox(
            height: 240,
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                // Hourly: last 60 raw readings from logs (~1 hour)
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "logs",
                  valueField: "vib",
                  limit: 60,
                  xLabel: "reading",
                  groupByDay: false,
                ),
                // Daily: last 24 hourly entries — one dot per hour
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "history/hourly",
                  valueField: "avg_vib",
                  limit: 24,
                  xLabel: "hour",
                  groupByDay: false,
                ),
                // Weekly: last 168 hourly entries grouped by calendar day
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "history/hourly",
                  valueField: "avg_vib",
                  limit: 168,
                  xLabel: "day",
                  groupByDay: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Temperature chart section ────────────────────────────────────────────

  Widget _buildTemperatureCharts(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cardColor = Theme.of(context).cardColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const tempColor = Color(0xFFEA580C); // orange for temperature

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: TabBar(
              controller: _tempTabCtrl,
              labelColor: tempColor,
              unselectedLabelColor: cs.onSurfaceVariant,
              indicatorColor: tempColor,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              tabs: const [
                Tab(text: "Hourly"),
                Tab(text: "Daily"),
                Tab(text: "Weekly"),
              ],
            ),
          ),
          const Divider(height: 1),
          SizedBox(
            height: 240,
            child: TabBarView(
              controller: _tempTabCtrl,
              children: [
                // Hourly: last 60 raw log readings (temp field)
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "logs",
                  valueField: "temp",
                  limit: 60,
                  xLabel: "reading",
                  groupByDay: false,
                  yLabel: "°C",
                  lineColor: tempColor,
                ),
                // Daily: last 24 hourly entries (avg_temp field)
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "history/hourly",
                  valueField: "avg_temp",
                  limit: 24,
                  xLabel: "hour",
                  groupByDay: false,
                  yLabel: "°C",
                  lineColor: tempColor,
                ),
                // Weekly: last 90 days (2160 h) of hourly entries, averaged per day
                _HistoryChart(
                  dbRef: widget.dbRef,
                  dbPath: "history/hourly",
                  valueField: "avg_temp",
                  limit: 2160,
                  xLabel: "day",
                  groupByDay: true,
                  yLabel: "°C",
                  lineColor: tempColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Predictive card ───────────────────────────────────────────────────────

  Widget _buildPredictiveCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final statusColor = isHealthy
        ? const Color(0xFF16A34A)
        : const Color(0xFFDC2626);
    final bgColor = isHealthy
        ? (isDark
              ? const Color(0xFF14532D).withOpacity(0.4)
              : const Color(0xFFF0FDF4))
        : (isDark
              ? const Color(0xFF7F1D1D).withOpacity(0.4)
              : const Color(0xFFFEF2F2));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(isDark ? 0.15 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            "Estimated service in",
            style: textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "$daysToService",
                style: textTheme.displayLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                  height: 1,
                  fontSize: 72,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  "days",
                  style: textTheme.titleMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              serviceStatus,
              style: textTheme.bodySmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Live metric card ──────────────────────────────────────────────────────

  Widget _buildLiveMetric(
    BuildContext context,
    String label,
    String value,
    String unit,
    Color color,
    IconData icon,
  ) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final cardColor = Theme.of(context).cardColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color.withOpacity(0.8)),
              const SizedBox(width: 5),
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
              const SizedBox(width: 3),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  unit,
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Reusable history chart widget ─────────────────────────────────────────────

class _HistoryChart extends StatelessWidget {
  final DatabaseReference dbRef;
  final String dbPath; // "logs" or "history/hourly"
  final String valueField; // "vib", "avg", "temp", "avg_temp"
  final int limit;
  final String xLabel;
  final bool groupByDay;
  final String yLabel; // axis unit label
  final Color? lineColor; // chart line colour (defaults to primary)

  const _HistoryChart({
    required this.dbRef,
    required this.dbPath,
    required this.valueField,
    required this.limit,
    required this.xLabel,
    required this.groupByDay,
    this.yLabel = "m/s²",
    this.lineColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dividerColor = Theme.of(context).dividerColor;

    final labelStyle = TextStyle(
      color: cs.onSurfaceVariant,
      fontSize: 10,
      fontWeight: FontWeight.w500,
    );
    final axisStyle = TextStyle(color: cs.onSurfaceVariant, fontSize: 9);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 16, 8),
      child: StreamBuilder(
        stream: dbRef.child(dbPath).limitToLast(limit).onValue,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }

          final raw = snapshot.data!.snapshot.value as Map;
          var sorted = raw.values.toList()
            ..sort((a, b) {
              final ta = int.tryParse(a['ts']?.toString() ?? '0') ?? 0;
              final tb = int.tryParse(b['ts']?.toString() ?? '0') ?? 0;
              return ta.compareTo(tb);
            });

          List<FlSpot> spots;

          if (!groupByDay) {
            // Raw readings — plot directly (e.g. from logs)
            spots = List.generate(sorted.length, (i) {
              final v =
                  double.tryParse(sorted[i][valueField]?.toString() ?? '0') ??
                  0;
              return FlSpot(i.toDouble(), v);
            });
          } else {
            // Group by calendar day, average the valueField per day
            final Map<int, List<double>> byDay = {};
            for (final e in sorted) {
              final ts = int.tryParse(e['ts']?.toString() ?? '0') ?? 0;
              final day = DateTime.fromMillisecondsSinceEpoch(ts).toLocal();
              final dayKey = DateTime(
                day.year,
                day.month,
                day.day,
              ).millisecondsSinceEpoch;
              byDay.putIfAbsent(dayKey, () => []);
              byDay[dayKey]!.add(
                double.tryParse(e[valueField]?.toString() ?? '0') ?? 0,
              );
            }
            final dayKeys = byDay.keys.toList()..sort();
            spots = List.generate(dayKeys.length, (i) {
              final vals = byDay[dayKeys[i]]!;
              final avg = vals.reduce((a, b) => a + b) / vals.length;
              return FlSpot(i.toDouble(), avg);
            });
          }

          if (spots.isEmpty) {
            return Center(
              child: Text(
                "No data",
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            );
          }

          final yValues = spots.map((s) => s.y).toList();
          final yMin = (yValues.reduce(min) - 0.5).clamp(0.0, double.infinity);
          final yMax = yValues.reduce(max) + 0.5;
          final xMax = spots.last.x;

          return LineChart(
            LineChartData(
              minY: yMin,
              maxY: yMax,
              minX: 0,
              maxX: xMax,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: dividerColor, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                show: true,
                topTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  axisNameWidget: Text(yLabel, style: axisStyle),
                  axisNameSize: 16,
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: ((yMax - yMin) / 4).clamp(0.5, double.infinity),
                    getTitlesWidget: (v, _) =>
                        Text(v.toStringAsFixed(1), style: labelStyle),
                  ),
                ),
                bottomTitles: AxisTitles(
                  axisNameWidget: Text(xLabel, style: axisStyle),
                  axisNameSize: 16,
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: (xMax / 5).clamp(1, double.infinity),
                    getTitlesWidget: (v, _) =>
                        Text("${v.toInt()}", style: labelStyle),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: lineColor ?? cs.primary,
                  barWidth: 2,
                  dotData: FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: (lineColor ?? cs.primary).withOpacity(0.07),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
