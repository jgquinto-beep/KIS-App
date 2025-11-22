import 'package:flutter/material.dart';

class ScoreData extends ChangeNotifier {
  final List<int> _scores = [];

  List<int> get scores => _scores;

  void addScore(int score) {
    _scores.add(score);
    notifyListeners();
  }
}
