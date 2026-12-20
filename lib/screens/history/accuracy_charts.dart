import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/player_stats.dart';
import '../../theme/app_spacing.dart';

String _percent(double value) => '${(value * 100).round()}%';

/// Donut chart of correct vs wrong answers, with the accuracy in the middle.
class AccuracyDonut extends StatelessWidget {
  final PlayerStats stats;

  const AccuracyDonut({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    TextTheme textTheme = Theme.of(context).textTheme;
    bool hasAnswers = stats.questions > 0;

    return SizedBox(
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              centerSpaceRadius: 60,
              sectionsSpace: 2,
              startDegreeOffset: -90,
              sections: [
                PieChartSectionData(
                  value: hasAnswers ? stats.correct.toDouble() : 0,
                  color: colors.primary,
                  radius: 22,
                  showTitle: false,
                ),
                PieChartSectionData(
                  value: hasAnswers ? stats.wrong.toDouble() : 1,
                  color: colors.surfaceContainerHighest,
                  radius: 22,
                  showTitle: false,
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_percent(stats.accuracy), style: textTheme.headlineMedium),
              Text('accuracy', style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

/// Line chart of the accuracy in each of the last few games.
class RecentAccuracyChart extends StatelessWidget {
  final List<double> accuracy;

  const RecentAccuracyChart({super.key, required this.accuracy});

  @override
  Widget build(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    TextTheme textTheme = Theme.of(context).textTheme;

    if (accuracy.length < 2) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: context.spacing.xl),
        child: Text(
          'Play at least 2 games to see your accuracy over time.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium,
        ),
      );
    }

    List<FlSpot> spots = [
      for (int i = 0; i < accuracy.length; i++)
        FlSpot(i.toDouble(), accuracy[i] * 100),
    ];

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (accuracy.length - 1).toDouble(),
          minY: 0,
          maxY: 100,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: 25,
            getDrawingHorizontalLine: (value) =>
                FlLine(color: colors.outlineVariant, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: 25,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt()}%',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                getTitlesWidget: (value, meta) => Text(
                  '${value.toInt() + 1}',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              color: colors.primary,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: colors.primary.withValues(alpha: 0.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One horizontal bar per category, best accuracy first.
class CategoryAccuracyBars extends StatelessWidget {
  final PlayerStats stats;

  const CategoryAccuracyBars({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (String name in stats.categoriesByAccuracy)
          Padding(
            padding: EdgeInsets.symmetric(vertical: context.spacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      _percent(stats.categories[name]!.accuracy),
                      style: textTheme.titleSmall,
                    ),
                  ],
                ),
                SizedBox(height: context.spacing.sm),
                LinearProgressIndicator(
                  value: stats.categories[name]!.accuracy,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(context.spacing.xs),
                  color: colors.primary,
                  backgroundColor: colors.surfaceContainerHighest,
                ),
                SizedBox(height: context.spacing.xs),
                Text(
                  '${stats.categories[name]!.games} games · '
                  '${stats.categories[name]!.correct}/'
                  '${stats.categories[name]!.questions} correct',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
