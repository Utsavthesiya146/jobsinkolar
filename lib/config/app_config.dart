import 'package:flutter/material.dart';

/// Central configuration and URL routing helpers for Jobs in Kolar.
class AppConfig {
  AppConfig._();

  static const String appName = 'Jobs in Kolar';
  static const String baseUrl = 'https://www.jobsinkolar.com/?source=app';
  static const String canonicalHost = 'www.jobsinkolar.com';

  static const Set<String> internalHosts = {
    'www.jobsinkolar.com',
    'jobsinkolar.com',
  };

  static const Set<String> externalAppHosts = {
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
    'maps.google.com',
    'maps.app.goo.gl',
    'goo.gl',
    'play.google.com',
    'apps.apple.com',
  };

  static const Set<String> externalSchemes = {
    'tel',
    'mailto',
    'sms',
    'whatsapp',
    'geo',
    'intent',
  };

  // Brand palette aligned with jobsinkolar.com manifest.webmanifest
  static const Color primaryNavy = Color(0xFF1B3C88);
  static const Color accentSky = Color(0xFF0EA5E9);
  static const Color surfaceCanvas = Color(0xFFF3F5FB);
  static const Color white = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF475569);

  /// Normalizes non-www jobsinkolar.com links to www.jobsinkolar.com.
  static Uri normalizeInternalUri(Uri uri) {
    if (uri.host.toLowerCase() == 'jobsinkolar.com') {
      return uri.replace(host: canonicalHost);
    }
    return uri;
  }

  /// Returns true if the URI belongs to Jobs in Kolar and should load inside the WebView.
  static bool isInternalWebUri(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return false;
    }
    final host = uri.host.toLowerCase();
    return internalHosts.contains(host) || host.endsWith('.jobsinkolar.com');
  }

  /// Returns true if the URI should be handed directly to an external app (dialer, WhatsApp, Maps, etc.).
  static bool shouldOpenExternalApp(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (externalSchemes.contains(scheme)) {
      return true;
    }
    final host = uri.host.toLowerCase();
    return externalAppHosts.contains(host);
  }
}

