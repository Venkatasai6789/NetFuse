import 'package:flutter/widgets.dart';

/// 4 dp grid spacing and semantic radius tokens (DS §§3.1–3.2).
class NfSpace {
  const NfSpace._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;
  static const double s64 = 64;

  static const double screenPad = 16;
  static const double heroPad = 20;
  static const double cardPad = 16;
  static const double sheetOverlap = 24;
  static const double tabBarHeight = 68;
  static const double tabBarSideMargin = 20;
  static const double tabBarBottomMargin = 16;
  static const double scrollBottomClearance = 120;
  static const double minTapTarget = 48;
  static const double maxContentWidth = 560;
  static const double railBreakpoint = 600;
  static const double twoPaneBreakpoint = 840;

  static const EdgeInsets screenHorizontal =
      EdgeInsets.symmetric(horizontal: screenPad);
}

class NfRadius {
  const NfRadius._();

  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 40;
  static const double pill = 999;

  static const BorderRadius brXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius brXxl = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius brSheetTop = BorderRadius.vertical(
    top: Radius.circular(xxl),
  );
}
