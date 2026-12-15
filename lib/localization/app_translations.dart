
import 'package:arrow/localization/translations/ar_translations.dart';
import 'package:arrow/localization/translations/en_translations.dart';
import 'package:arrow/localization/translations/gu_translations.dart';
import 'package:arrow/localization/translations/hi_translations.dart';
import 'package:arrow/localization/translations/fil_translations.dart';
import 'package:arrow/localization/translations/id_translations.dart';
import 'package:arrow/localization/translations/ms_translations.dart';
import 'package:arrow/localization/translations/pt_translations.dart';
import 'package:arrow/localization/translations/es_translations.dart';
import 'package:arrow/localization/translations/th_translations.dart';
import 'package:arrow/localization/translations/vi_translations.dart';
import 'package:arrow/localization/translations/tr_translations.dart';
import 'package:get/get.dart';

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en_US': EnTranslations.values,
    'gu_IN': GuTranslations.values,
    'hi_IN': HiTranslations.values,
    'fil_PH': FilTranslations.values,
    'vi_VN': ViTranslations.values,
    'tr_TR': TrTranslations.values,
    'th_TH': ThTranslations.values,
    'ms_MY': MsTranslations.values,
    'id_ID': IdTranslations.values,
    'ar_EG': ArTranslations.values,
    'pt_BR': PtTranslations.values,
    'es_419': EsTranslations.values,
  };
}
