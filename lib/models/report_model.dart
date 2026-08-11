import 'package:flutter/material.dart';

class ReportModel {
  final String title;
  final String subtitle;
  final String size;
  final IconData icon;
  final Color color;

  ReportModel({
    required this.title,
    required this.subtitle,
    required this.size,
    required this.icon,
    required this.color,
  });
}