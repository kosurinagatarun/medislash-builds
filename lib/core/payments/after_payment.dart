/// Steps that run after money has already left the patient's account.
library;

import 'package:medislashapk/core/api/api_response.dart';

/// Calls [call] until [done] accepts the answer. A dropped connection or a server error is a reason to try
/// again, not to give up. Returns the last answer; rethrows the last error if there was never an answer.
/// An expired session stops at once: trying again cannot help.
Future<T> retryAfterPayment<T>(
  Future<T> Function() call, {
  required bool Function(T answer) done,
  int attempts = 8,
  Duration Function(int attempt) wait = _wait,
}) async {
  T? last;
  Object? error;
  StackTrace? trace;
  for (var attempt = 1; attempt <= attempts; attempt++) {
    try {
      final answer = await call();
      if (done(answer)) return answer;
      last = answer;
    } on SessionExpiredException {
      rethrow;
    } catch (e, st) {
      error = e;
      trace = st;
    }
    if (attempt < attempts) await Future<void>.delayed(wait(attempt));
  }
  if (last != null) return last;
  Error.throwWithStackTrace(error!, trace!);
}

Duration _wait(int attempt) => Duration(milliseconds: attempt <= 4 ? 750 : 1200 * (attempt - 3));
