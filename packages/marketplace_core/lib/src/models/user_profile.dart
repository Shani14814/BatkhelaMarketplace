enum UserRole {
  customer,
  vendor,
  rider,
  admin,
  superAdmin;

  static UserRole fromString(String role) {
    switch (role.toLowerCase()) {
      case 'vendor':
        return UserRole.vendor;
      case 'rider':
        return UserRole.rider;
      case 'admin':
        return UserRole.admin;
      case 'super_admin':
      case 'superadmin':
        return UserRole.superAdmin;
      case 'customer':
      default:
        return UserRole.customer;
    }
  }

  String toDbString() {
    switch (this) {
      case UserRole.vendor:
        return 'vendor';
      case UserRole.rider:
        return 'rider';
      case UserRole.admin:
        return 'admin';
      case UserRole.superAdmin:
        return 'super_admin';
      case UserRole.customer:
        return 'customer';
    }
  }
}

class UserProfile {
  final String id;
  final String phone;
  final String fullName;
  final String? email;
  final String? username;
  final String? avatarUrl;
  final UserRole role;
  final String? storeId;
  final String? storeName;
  final String? status;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.phone,
    required this.fullName,
    this.email,
    this.username,
    this.avatarUrl,
    required this.role,
    this.storeId,
    this.storeName,
    this.status,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  UserProfile copyWith({
    String? id,
    String? phone,
    String? fullName,
    String? email,
    String? username,
    String? avatarUrl,
    UserRole? role,
    String? storeId,
    String? storeName,
    String? status,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      role: role ?? this.role,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      status: status ?? this.status,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status']?.toString();
    final rawIsActive = json['is_active'];
    bool isActiveParsed;
    if (rawIsActive is bool) {
      isActiveParsed = rawIsActive;
    } else if (rawIsActive is num) {
      isActiveParsed = rawIsActive != 0;
    } else if (rawIsActive is String && rawIsActive.trim().isNotEmpty) {
      final norm = rawIsActive.trim().toLowerCase();
      isActiveParsed = norm == 'true' || norm == '1' || norm == 'yes';
    } else {
      isActiveParsed = statusStr == null
          ? true
          : (statusStr.toLowerCase() == 'active' || statusStr.toLowerCase() == 'approved');
    }
    final rawEmail = json['email']?.toString().trim();
    final rawUsername = json['username']?.toString().trim();
    final rawStoreName = (json['store_name'] ?? json['business_name'])?.toString().trim();
    return UserProfile(
      id: (json['id'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'User').toString(),
      email: (rawEmail != null && rawEmail.isNotEmpty) ? rawEmail : null,
      username: (rawUsername != null && rawUsername.isNotEmpty) ? rawUsername : null,
      avatarUrl: json['avatar_url']?.toString(),
      role: UserRole.fromString((json['role'] ?? 'customer').toString()),
      storeId: json['store_id']?.toString(),
      storeName: (rawStoreName != null && rawStoreName.isNotEmpty) ? rawStoreName : null,
      status: statusStr,
      isActive: isActiveParsed,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'phone': phone,
      'full_name': fullName,
      if (email != null && email!.isNotEmpty) 'email': email,
      if (username != null && username!.isNotEmpty) 'username': username,
      'avatar_url': avatarUrl,
      'role': role.toDbString(),
      if (storeId != null) 'store_id': storeId,
      if (storeName != null && storeName!.isNotEmpty) 'store_name': storeName,
      if (status != null) 'status': status,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
