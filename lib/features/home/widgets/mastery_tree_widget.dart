import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/app_models.dart';

class MasteryTreeWidget extends StatelessWidget {
  final Map<String, double> masteryData;
  final List<Subject> subjects;

  const MasteryTreeWidget({
    super.key,
    required this.masteryData,
    required this.subjects,
  });

  @override
  Widget build(BuildContext context) {
    if (subjects.isEmpty) return const SizedBox();

    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Visual Mastery Tree',
                  style: GoogleFonts.outfit(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const Icon(Icons.psychology_rounded, color: AppColors.primary, size: 20),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: RadarChart(
              RadarChartData(
                radarShape: RadarShape.circle,
                dataSets: [
                  RadarDataSet(
                    fillColor: AppColors.primary.withValues(alpha: 0.2),
                    borderColor: AppColors.primary,
                    entryRadius: 3,
                    dataEntries: subjects.map((sub) {
                      final val = masteryData[sub.id] ?? 0.0;
                      return RadarEntry(value: val * 100);
                    }).toList(),
                  ),
                ],
                tickCount: 5,
                ticksTextStyle: const TextStyle(color: Colors.transparent),
                gridBorderData: const BorderSide(color: AppColors.divider, width: 1),
                radarBorderData: const BorderSide(color: Colors.transparent),
                getTitle: (index, angle) {
                  if (index >= subjects.length) return const RadarChartTitle(text: '');
                  return RadarChartTitle(
                    text: subjects[index].name,
                    angle: angle,
                  );
                },
                titlePositionPercentageOffset: 0.15,
                titleTextStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
