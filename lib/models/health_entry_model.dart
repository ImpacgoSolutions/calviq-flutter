class HealthEntryModel {

  final String cowTag;
  final String issue;
  final String treatment;
  final String notes;
  final String date;
  final bool isEmergency;
  final bool isFollowUp;

  HealthEntryModel({
    required this.cowTag,
    required this.issue,
    required this.treatment,
    required this.notes,
    required this.date,
    required this.isEmergency,
    required this.isFollowUp,
  });

  Map<String, dynamic> toJson() {
    return {
      "cow_tag": cowTag,
      "issue": issue,
      "treatment": treatment,
      "notes": notes,
      "date": date,
      "is_emergency": isEmergency,
      "is_follow_up": isFollowUp,
    };
  }
}