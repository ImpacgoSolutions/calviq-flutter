// health_models.dart
import 'package:flutter/material.dart';

class Task {
  final String title;
  final String time;
  final String location;
  final String priority;
  final Color priorityColor;
  final IconData icon;
  final String description;

  const Task({
    required this.title,
    required this.time,
    required this.location,
    required this.priority,
    required this.priorityColor,
    required this.icon,
    required this.description,
  });
}

class Activity {
  final String title;
  final String details;
  final String time;
  final String status;
  final Color statusColor;
  final IconData icon;
  final Color iconColor;

  const Activity({
    required this.title,
    required this.details,
    required this.time,
    required this.status,
    required this.statusColor,
    required this.icon,
    required this.iconColor,
  });
}

// // Predefine constant icons if needed – this ensures they are compile-time constants
// const _iconVaccines = Icons.vaccines;
// const _iconMedicalServices = Icons.medical_services;
// const _iconWarning = Icons.warning;
// const _iconCheck = Icons.check_circle;
// // ... add others as needed