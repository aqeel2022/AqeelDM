import 'package:equatable/equatable.dart';

/// Base failure class following Clean Architecture
abstract class Failure extends Equatable {
  final String message;
  final String? code;

  const Failure({required this.message, this.code});

  @override
  List<Object?> get props => [message, code];

  @override
  String toString() => 'Failure($code): $message';
}

/// Network-related failures
class NetworkFailure extends Failure {
  const NetworkFailure({required super.message, super.code = 'NETWORK_ERROR'});
}

/// Connection timeout failure
class TimeoutFailure extends Failure {
  const TimeoutFailure({super.message = 'Connection timed out', super.code = 'TIMEOUT'});
}

/// URL-related failures
class InvalidUrlFailure extends Failure {
  const InvalidUrlFailure({required super.message, super.code = 'INVALID_URL'});
}

/// File system failures
class FileSystemFailure extends Failure {
  const FileSystemFailure({required super.message, super.code = 'FILE_SYSTEM_ERROR'});
}

/// Database failures
class DatabaseFailure extends Failure {
  const DatabaseFailure({required super.message, super.code = 'DATABASE_ERROR'});
}

/// Hash verification failure
class IntegrityFailure extends Failure {
  const IntegrityFailure({required super.message, super.code = 'INTEGRITY_ERROR'});
}

/// Download engine failure
class EngineFailure extends Failure {
  const EngineFailure({required super.message, super.code = 'ENGINE_ERROR'});
}

/// Authentication failure
class AuthFailure extends Failure {
  const AuthFailure({required super.message, super.code = 'AUTH_ERROR'});
}

/// Unknown failure
class UnknownFailure extends Failure {
  const UnknownFailure({super.message = 'An unknown error occurred', super.code = 'UNKNOWN'});
}
