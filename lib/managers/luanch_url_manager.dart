import 'package:oktoast/oktoast.dart';
import 'package:url_launcher/url_launcher.dart';

class LaunchUrlManager {
  static Future<void> _launchUri(Uri uri, {LaunchMode? mode}) async {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: mode ?? LaunchMode.platformDefault);
    } else {
      showToast('Could not launch $uri');
    }
  }

  static Future<void> launchPhoneDialer(String phoneNumber) async {
    await _launchUri(Uri(scheme: 'tel', path: phoneNumber));
  }

  static Future<void> launchEmail(String emailAddress) async {
    await _launchUri(Uri(scheme: 'mailto', path: emailAddress));
  }

  static Future<void> launchSms(String phoneNumber) async {
    await _launchUri(Uri(scheme: 'sms', path: phoneNumber));
  }

  static Future<void> launchWebUrl(String url) async {
    final uri = Uri.parse(url);
    await _launchUri(uri, mode: LaunchMode.externalApplication);
  }
}
