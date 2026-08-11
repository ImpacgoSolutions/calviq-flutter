class StaffMember {
  final String id;
  final String email;
  final String username;
  final String role;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  StaffMember({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.isActive,
    required this.createdAt,
    this.updatedAt,
  });

  // Computed property for initials
  String get initials {
    if (username.isEmpty) return '?';
    final parts = username.split(' ');
    if (parts.length == 1) {
      return username.substring(0, 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    return StaffMember(
      id: json['id'].toString(),
      email: json['email'] ?? '',
      username: json['username'] ?? '',
      role: json['role'] ?? 'staff',
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
      updatedAt: json['updated_at'] != null 
          ? DateTime.parse(json['updated_at']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'username': username,
      'role': role,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }
}