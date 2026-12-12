import 'package:url_launcher/url_launcher.dart';

/// Public privacy policy for eQOURSE Work, linked from sign-in and account settings.
const String kPrivacyPolicyUrl = 'https://work.eqourse.com/privacy';

/// Opens [kPrivacyPolicyUrl] in the platform browser. Returns false if no handler
/// can open it or the platform call fails.
Future<bool> openPrivacyPolicy() async {
  try {
    return await launchUrl(
      Uri.parse(kPrivacyPolicyUrl),
      mode: LaunchMode.externalApplication,
    );
  } on Exception {
    return false;
  }
}
