import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'package:medislashapk/core/storage/secure_storage.dart';

final class SessionUser extends Equatable {
  const SessionUser({
    required this.id,
    required this.token,
    this.fName,
    this.lName,
    this.phone,
    this.email,
    this.username,
    this.isdCode,
    this.raw = const {},
  });

  final int id;
  final String token;
  final String? fName;
  final String? lName;
  final String? phone;
  final String? email;
  final String? username;
  final String? isdCode;
  final Map<String, dynamic> raw;

  String get displayName {
    final name = [fName, lName].where((e) => (e ?? '').trim().isNotEmpty).join(' ');
    if (name.isNotEmpty) return name;
    if ((username ?? '').isNotEmpty) return username!;
    return 'Medislash User';
  }

  bool get needsProfileCompletion {
    final fn = (fName ?? '').trim();
    final ln = (lName ?? '').trim();
    return (fn.isEmpty && ln.isEmpty) || (fn == 'Medislash' && ln == 'User');
  }

  factory SessionUser.fromJson(Map<String, dynamic> json) {
    final token = (json['token'] ?? '').toString();
    return SessionUser(
      id: int.tryParse('${json['id']}') ?? 0,
      token: token.startsWith('Bearer ') ? token.substring(7).trim() : token,
      fName: json['f_name']?.toString(),
      lName: json['l_name']?.toString(),
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      username: json['username']?.toString(),
      isdCode: json['isd_code']?.toString(),
      raw: Map<String, dynamic>.from(json),
    );
  }

  Map<String, dynamic> toJson() => {...raw, 'token': token};

  static Future<SessionUser?> loadPersisted() async {
    final jsonStr = await SecureStorage.readUserJson();
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return SessionUser.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> persist() async {
    await SecureStorage.writeToken(token);
    await SecureStorage.writeUserJson(jsonEncode(toJson()));
  }

  @override
  List<Object?> get props => [id, token, fName, lName, phone];
}
