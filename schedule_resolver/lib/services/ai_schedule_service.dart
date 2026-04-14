import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:uuid/uuid.dart'; // Added to fix Uuid error
import '../models/task_model.dart';
import '../models/schedule_analysis.dart';
import 'dart:convert'; // Required for jsonEncode

class AiScheduleService extends ChangeNotifier {
  ScheduleAnalysis? _currentAnalysis;
  bool _isLoading = false;
  String? _errorMessage;

  // FIX: Added Getters to solve errors in Dashboard (15, 35, 68) and Recommendation (38)
  ScheduleAnalysis? get currentAnalysis => _currentAnalysis;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  final String _apiKey = 'YOUR_API_KEY'; // Ensure you put your key here

  Future<void> analyzeSchedule(List<TaskModel> task) async {
    if (_apiKey.isEmpty || task.isEmpty) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // FIX: Changed 'gemini-2.5-flash' to 'gemini-1.5-flash' (2.5 does not exist)
      final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: _apiKey);
      final taskJson = jsonEncode(task.map((t) => t.toJson()).toList());

      try {
        final prompt = '''
          YOU ARE AN EXPERT STUDENT SCHEDULING ASSISTANT. THE USER HAS PROVIDED THE FOLLOWING TASK FOR THEIR DAY IN JSON FORMAT: $taskJson
          
          YOUR JOB IS TO ANALYZE THESE TASK, IDENTIFY ANY OVERLAPS OR CONFLICTS IN THEIR START AND END TIME AND SUGGEST A BETTER BALANCED SCHEDULE
          CONSIDER THEIR URGENCY , IMPORTANCE , AND REQUIRED ENERGY LEVEL.
          
          PLEASE PROVIDE EXACTLY 4 SECTIONS OF MARKDOWN TEXT:
          
          1. ### DETECTED CONFLICTS
          LIST ANY SCHEDULING CONFLICTS 
          2. ### RANKED TASK
          RANK WHICH TASK NEED ATTENTION FIRST BASED ON THE URGENCY, IMPORTANCE AND ENERGY. PROVIDE A BRIEF REASON ON EACH.
          3. ### RECOMMEND SCHEDULE
          PROVIDE A REVISED DAILY TIMELINE VIEW ADJUSTING THE TASK TIME.
          4. ### EXPLANATION
          EXPLAIN WHY THIS RECOMMENDATION WAS MADE.
      ''';

        final content = [Content.text(prompt)];
        final response = await model.generateContent(content);

        _currentAnalysis = _parseResponse(response.text ?? '');
      } catch (e) {
        _errorMessage = 'Failed: $e';
      } finally {
        _isLoading = false;
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Initialization Error: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  ScheduleAnalysis _parseResponse(String fullText) {
    String conflicts = "",
        rankedTask = "",
        recommendedSchedule = "",
        explanation = "";

    final sections = fullText.split('###');

    for (var section in sections) {
      if (section.contains('DETECTED CONFLICTS')) {
        conflicts = section.replaceFirst('1. DETECTED CONFLICTS', '').trim();
      } else if (section.contains('RANKED TASK')) {
        rankedTask = section.replaceFirst('2. RANKED TASK', '').trim();
      } else if (section.contains('RECOMMEND SCHEDULE')) {
        recommendedSchedule = section.replaceFirst('3. RECOMMEND SCHEDULE', '').trim();
      } else if (section.contains('EXPLANATION')) {
        explanation = section.replaceFirst('4. EXPLANATION', '').trim();
      }
    }

    return ScheduleAnalysis(
      conflicts: conflicts,
      rankedTask: rankedTask,
      recommendedSchedule: recommendedSchedule,
      explanation: explanation,
    );
  }
}