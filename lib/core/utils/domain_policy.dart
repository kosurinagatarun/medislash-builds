import "package:medislashapk/core/constants/app_urls.dart";

bool isMedislashHost(Uri uri) {
  return AppUrls.hostPattern.hasMatch(uri.host);
}

bool shouldOpenExternally(Uri uri) {
  if (!uri.hasScheme) return false;
  if (uri.scheme == 'tel' || uri.scheme == 'mailto' || uri.scheme == 'sms') {
    return true;
  }
  if (!['http', 'https'].contains(uri.scheme)) return true;
  return !isMedislashHost(uri);
}
