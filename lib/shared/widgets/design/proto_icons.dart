import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:medislashapk/core/theme/app_theme.dart';

/// Line icons of the approved prototype (24 x 24 stroke paths).
abstract final class AcIcons {
  static const clock = 'M12 4a8 8 0 100 16 8 8 0 000-16zM12 8v4.5l3 2';
  static const pill = 'M8 12l8-8a3.5 3.5 0 015 5l-8 8a3.5 3.5 0 01-5-5zM12 8l5 5';
  static const pulse = 'M3 12h4l2.5-6 4 12 2.5-6h5';
  static const file = 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5';
  static const flask = 'M9.5 3.5h5M10.5 3.5v6L5.5 18a1.8 1.8 0 001.6 2.7h9.8a1.8 1.8 0 001.6-2.7l-5-8.5v-6M8 14.5h8';
  static const down = 'M12 4v11M7.5 11L12 15.5 16.5 11M5 20h14';
  static const share = 'M12 14V4M8.5 7.5L12 4l3.5 3.5M6 12v8h12v-8';
  static const wallet = 'M4 7h14a2 2 0 012 2v9a2 2 0 01-2 2H4zM4 7V6a2 2 0 012-2h11M16 13.5h.01';
  static const user = 'M12 4.5a3.8 3.8 0 100 7.6 3.8 3.8 0 000-7.6zM5 20.5a7 7 0 0114 0';
  static const users = 'M9 5a3.5 3.5 0 100 7 3.5 3.5 0 000-7zM3 20a6 6 0 0112 0M16 5.5a3.5 3.5 0 010 6.5M18 15a5 5 0 013 5';
  static const steth = 'M6 4v5a4.5 4.5 0 009 0V4M10.5 13.5v2a4 4 0 008 0v-1.5M18.5 9.5a2.2 2.2 0 100 4.5 2.2 2.2 0 000-4.5z';
  static const moon = 'M20 14.5A8.5 8.5 0 019.5 4 8.5 8.5 0 1020 14.5z';
  static const calendar = 'M5 6h14v14H5zM5 10h14M9 3.5v4M15 3.5v4';
  static const help = 'M12 4a8 8 0 100 16 8 8 0 000-16zM9.5 9.5a2.5 2.5 0 115 .5c-.5 1.5-2.5 1.5-2.5 3.5M12 16.5h.01';
  static const info = 'M12 4a8 8 0 100 16 8 8 0 000-16zM12 11v5M12 8h.01';
  static const bell = 'M6 17V11a6 6 0 0112 0v6l1.5 1.5h-15zM10 21h4';
  static const camera = 'M4 8h4l2-3h4l2 3h4v11H4zM12 10.5a3 3 0 100 6 3 3 0 000-6z';
  static const search = 'M11 4a7 7 0 100 14 7 7 0 000-14zM16.2 16.2L20 20';
  static const alert = 'M12 4l9 16H3zM12 10v4M12 17h.01';
  static const card = 'M3 7h18v11H3zM3 11h18';
  static const phone = 'M6 4h3l1.5 4.5-2 1.5a11 11 0 005.5 5.5l1.5-2L20 15v3a2 2 0 01-2 2A14 14 0 014 6a2 2 0 012-2z';
  static const chevron = 'M9 5l7 7-7 7';
  static const back = 'M14.5 6L8.5 12l6 6';
  static const arrow = 'M5 12h14M13.5 6.5L19 12l-5.5 5.5';
  static const check = 'M5 12.5l4.5 4.5L19 7.5';
  static const house = 'M4 11l8-6.5 8 6.5M6 10v10h12V10M10 20v-5h4v5';
  static const building = 'M5 21V6a2 2 0 012-2h10a2 2 0 012 2v15M3 21h18M12 7.5v5M9.5 10h5M10 21v-4h4v4';
  static const directions = 'M12 3l9 9-9 9-9-9zM9 14v-3h6M13 9l2 2-2 2';
  static const lock = 'M7 11V8a5 5 0 0110 0v3M6 11h12v9H6z';
  static const logout = 'M10 5H5v14h5M15 8l4 4-4 4M19 12H9';
  static const mail = 'M4 6h16v12H4zM4 7l8 6 8-6';
  static const map = 'M9 4L4 6v14l5-2 6 2 5-2V4l-5 2zM9 4v14M15 6v14';
  static const pin = 'M12 21s6.5-5.6 6.5-11a6.5 6.5 0 10-13 0c0 5.4 6.5 11 6.5 11zM12 8a2.2 2.2 0 100 4.4A2.2 2.2 0 0012 8z';
  static const plus = 'M12 5v14M5 12h14';
  static const ambulance = 'M3 7h11v10H3zM14 10h4l3 3v4h-7M7 19.5a2 2 0 100-.01M17 19.5a2 2 0 100-.01M8.5 9.5v5M6 12h5';
  static const wifi = 'M4 9a12 12 0 0116 0M7 12.5a7.5 7.5 0 0110 0M10 16a3 3 0 014 0M12 19h.01';
  static const tool = 'M14 7a4 4 0 00-5 5l-5 5 3 3 5-5a4 4 0 005-5l-3 3-3-3z';
  static const cart = 'M4 5h2l2 11h9l2-8H7M9.5 20a1 1 0 100-.01M16.5 20a1 1 0 100-.01';
  static const send = 'M4 12l16-8-6 16-3-6z';
  static const ribbon = 'M12 4a5 5 0 100 10 5 5 0 000-10zM9 13l-1.5 7 4.5-2.5 4.5 2.5L15 13';
  static const bone = 'M7 14.5l7.5-7.5a2.5 2.5 0 114 2.5 2.5 2.5 0 11-2 4L9 21a2.5 2.5 0 11-4-2.5 2.5 2.5 0 112-4z';
  static const drop = 'M12 4s6 6.5 6 10.5a6 6 0 01-12 0C6 10.5 12 4 12 4z';
  static const ear = 'M8 10a5 5 0 0110 0c0 3-3 3.5-3 6.5a2.5 2.5 0 01-5 .5M11 10a2 2 0 014 0';
  static const heart = 'M12 20s-7-4.4-7-10a4 4 0 017-2.6A4 4 0 0119 10c0 5.6-7 10-7 10z';
  static const sliders = 'M4 8h9M17 8h3M4 16h3M11 16h9M15 6v4M9 14v4';
}

final class AcIcon extends StatelessWidget {
  const AcIcon(this.path, {super.key, this.size = 19, this.color, this.stroke = 2});

  final String path;
  final double size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" '
        'stroke-linecap="round" stroke-linejoin="round"><path d="$path"/></svg>',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color ?? AppColors.textPrimary, BlendMode.srcIn),
        excludeFromSemantics: true,
      );
}

/// Prototype drawing for the Material icons the screens ask for.
final Map<IconData, String> _drawings = {
  Icons.person_outline_rounded: AcIcons.user,
  Icons.person_outline: AcIcons.user,
  Icons.people_outline_rounded: AcIcons.users,
  Icons.home_outlined: AcIcons.house,
  Icons.local_hospital_outlined: AcIcons.building,
  Icons.apartment_outlined: AcIcons.building,
  Icons.science_outlined: AcIcons.flask,
  Icons.add_rounded: AcIcons.plus,
  Icons.call_outlined: AcIcons.phone,
  Icons.phone_outlined: AcIcons.phone,
  Icons.help_outline_rounded: AcIcons.help,
  Icons.info_outline_rounded: AcIcons.info,
  Icons.lock_outline_rounded: AcIcons.lock,
  Icons.description_outlined: AcIcons.file,
  Icons.receipt_long_outlined: AcIcons.file,
  Icons.insert_drive_file_outlined: AcIcons.file,
  Icons.credit_card_rounded: AcIcons.card,
  Icons.credit_card_outlined: AcIcons.card,
  Icons.account_balance_wallet_outlined: AcIcons.wallet,
  Icons.logout_rounded: AcIcons.logout,
  Icons.directions_outlined: AcIcons.directions,
  Icons.location_on_outlined: AcIcons.pin,
  Icons.calendar_today_outlined: AcIcons.calendar,
  Icons.access_time_rounded: AcIcons.clock,
  Icons.schedule_rounded: AcIcons.clock,
  Icons.file_download_outlined: AcIcons.down,
  Icons.mail_outline_rounded: AcIcons.mail,
  Icons.health_and_safety_outlined: AcIcons.steth,
  Icons.medical_services_outlined: AcIcons.steth,
  Icons.medication_outlined: AcIcons.pill,
  Icons.airport_shuttle_outlined: AcIcons.ambulance,
  Icons.timeline_rounded: AcIcons.pulse,
  Icons.map_outlined: AcIcons.map,
  Icons.warning_amber_rounded: AcIcons.alert,
  Icons.wifi_rounded: AcIcons.wifi,
  Icons.build_outlined: AcIcons.tool,
  Icons.check_rounded: AcIcons.check,
  Icons.workspace_premium_outlined: AcIcons.ribbon,
  Icons.accessibility_new_rounded: AcIcons.bone,
  Icons.water_drop_outlined: AcIcons.drop,
  Icons.hearing_outlined: AcIcons.ear,
  Icons.favorite_border_rounded: AcIcons.heart,
  Icons.tune_rounded: AcIcons.sliders,
  Icons.ios_share_rounded: AcIcons.share,
  Icons.chevron_left_rounded: AcIcons.back,
  Icons.search_rounded: AcIcons.search,
  Icons.shopping_cart_outlined: AcIcons.cart,
  Icons.near_me_outlined: AcIcons.send,
};

/// [icon] drawn the prototype's way when it has a drawing for it.
Widget dsGlyph(IconData icon, {required double size, required Color color, double stroke = 2}) {
  final path = _drawings[icon];
  return path == null ? Icon(icon, size: size, color: color) : AcIcon(path, size: size, color: color, stroke: stroke);
}
