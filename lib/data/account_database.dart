import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../services/auth_service.dart';

String accountDatabaseName(AuthAccount account) {
  if (account.projectId.isEmpty || account.uid.isEmpty) {
    throw ArgumentError('Wymagany identyfikator projektu i konta.');
  }
  final identity = jsonEncode([account.projectId, account.uid]);
  final hash = sha256.convert(utf8.encode(identity));
  return 'fueltrack_account_$hash.db';
}
