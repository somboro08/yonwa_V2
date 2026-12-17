import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Toutes les icônes de l'app mobile passent par ici (style Iconsax « linear »,
/// traits fins, comme dans l'app Garde).
///
/// Si un nom Iconsax diffère dans la version du paquet installée, il suffit de
/// corriger la ligne correspondante : aucun autre fichier n'est à toucher.
/// Les icônes Material « outlined/rounded » servent de valeurs sûres pour les
/// cas où Iconsax n'a pas d'équivalent évident.
abstract final class AppIcons {
  // Navigation
  static const IconData home = Iconsax.home;
  static const IconData menu = Iconsax.menu;
  static const IconData discover = Iconsax.discover;
  static const IconData calendar = Iconsax.calendar;
  static const IconData book = Icons.menu_book_outlined;
  static const IconData assistant = Iconsax.magicpen;
  static const IconData back = Iconsax.arrow_left;
  static const IconData chevronRight = Iconsax.arrow_right_3;
  static const IconData close = Iconsax.close_circle;

  // Personnes & messages
  static const IconData user = Iconsax.user;
  static const IconData users = Iconsax.profile_2user;
  static const IconData message = Iconsax.message;
  static const IconData comment = Iconsax.message_text;
  static const IconData chat = Iconsax.message;
  static const IconData bell = Iconsax.notification;
  static const IconData send = Iconsax.send_2;

  // Actions
  static const IconData search = Iconsax.search_normal_1;
  static const IconData add = Iconsax.add;
  static const IconData addCircle = Iconsax.add_circle;
  static const IconData minus = Iconsax.minus;
  static const IconData edit = Iconsax.edit;
  static const IconData check = Iconsax.tick_circle;
  static const IconData settings = Iconsax.setting_2;
  static const IconData logout = Icons.logout_rounded;
  static const IconData help = Icons.help_outline_rounded;

  // Contenu
  static const IconData heart = Iconsax.heart;
  static const IconData star = Iconsax.star_1;
  static const IconData location = Iconsax.location;
  static const IconData clock = Iconsax.clock;
  static const IconData camera = Iconsax.camera;
  static const IconData image = Iconsax.gallery;
  static const IconData play = Iconsax.play;
  static const IconData layers = Iconsax.layer;
  static const IconData ticket = Iconsax.ticket;
  static const IconData wallet = Iconsax.wallet_2;

  // Voix
  static const IconData mic = Iconsax.microphone;
  static const IconData mic2 = Iconsax.microphone_2;

  // États
  static const IconData warning = Iconsax.warning_2;
  static const IconData info = Iconsax.info_circle;

  // Thème
  static const IconData sun = Iconsax.sun_1;
  static const IconData moon = Iconsax.moon;

  // Valeurs sûres (Material)
  static const IconData replay = Icons.replay_rounded;
  static const IconData swipeUp = Icons.keyboard_double_arrow_up_rounded;
  static const IconData navigation = Icons.navigation_outlined;
  static const IconData mailCheck = Icons.mark_email_read_outlined;
}

/// Icône à traits, un peu plus grosse sur mobile.
///
/// Un seul réglage pour agrandir toutes les icônes de l'app : [mobileScale].
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.icon, this.color, this.size = 24});

  final IconData icon;
  final Color? color;
  final double size;

  /// Facteur d'agrandissement appliqué sous 768 px de large (mobile).
  static const double mobileScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 768;
    return Icon(icon, color: color, size: mobile ? size * mobileScale : size);
  }
}
