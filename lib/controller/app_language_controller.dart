import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class AppLanguageController extends GetxController {
  static const String _languageKey = 'app_language';

  final Rx<Locale> locale = const Locale('en', 'US').obs;

  final GetStorage _storage = GetStorage();

  Future<void> loadLanguage() async {
    final savedLanguage = _storage.read<String>(_languageKey) ?? 'en';

    locale.value = _localeFromCode(savedLanguage);
  }

  Future<void> changeLanguage(String languageCode) async {
    final newLocale = _localeFromCode(languageCode);

    await _storage.write(_languageKey, languageCode);

    locale.value = newLocale;

    Get.updateLocale(newLocale);
  }

  Locale _localeFromCode(String code) {
    switch (code) {
      case 'gu':
        return const Locale('gu', 'IN');

      case 'hi':
        return const Locale('hi', 'IN');

      case 'fil':
        return const Locale('fil', 'PH');

      case 'vi':
        return const Locale('vi', 'VN');

      case 'tr':
        return const Locale('tr', 'TR');

      case 'th':
        return const Locale('th', 'TH');

      case 'ms':
        return const Locale('ms', 'MY');

      case 'id':
        return const Locale('id', 'ID');

      case 'ar':
        return const Locale('ar', 'EG');

      case 'pt':
        return const Locale('pt', 'BR');

      case 'es':
        return const Locale.fromSubtags(
          languageCode: 'es',
          scriptCode: 'Latn',
          countryCode: '419',
        );

      case 'en':
      default:
        return const Locale('en', 'US');
    }
  }

  String get selectedLanguageName {
    switch (locale.value.languageCode) {
      case 'gu':
        return 'ગુજરાતી';

      case 'hi':
        return 'हिन्दी';

      case 'fil':
        return 'Filipino';

      case 'vi':
        return 'Tiếng Việt';

      case 'tr':
        return 'Türkçe';

      case 'th':
        return 'ไทย';

      case 'ms':
        return 'Bahasa Melayu';

      case 'id':
        return 'Bahasa Indonesia';

      case 'ar':
        return 'العربية';

      case 'pt':
        return 'Português';

      case 'es':
        return 'Español';

      default:
        return 'English';
    }
  }
}
