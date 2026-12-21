import 'package:flutter/widgets.dart';

/// Where the share sheet points. iPad refuses to open it without this.
Rect shareOrigin(BuildContext context) =>
    Rect.fromCenter(center: MediaQuery.sizeOf(context).center(Offset.zero), width: 1, height: 1);
