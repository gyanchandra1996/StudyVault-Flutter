import 'package:flutter/widgets.dart';
import 'app_localizations.dart';
import 'app_localizations_en.dart';

export 'app_localizations.dart';

extension SmartDeskL10nX on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? AppLocalizationsEn();
  bool get isHindi =>
      (AppLocalizations.of(this)?.localeName ?? 'en').startsWith('hi');
}
