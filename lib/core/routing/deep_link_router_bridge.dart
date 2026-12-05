import 'package:medislashapk/core/routing/deep_link_mapper.dart';

/// Global bridge so notification handlers can navigate without BuildContext.
abstract final class DeepLinkRouterBridge {
  static void Function(String path)? onNavigate;

  static void navigate(String? payloadOrPath) {
    final path = payloadOrPath == null ? null : DeepLinkMapper.mapPayload(payloadOrPath);
    if (path != null) onNavigate?.call(path);
  }
}
