import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Branded fallback view shown when the device is offline or the page cannot be reached.
class OfflineView extends StatelessWidget {
  const OfflineView({
    super.key,
    required this.isOffline,
    required this.onRetry,
    this.errorMessage,
  });

  final bool isOffline;
  final VoidCallback onRetry;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppConfig.surfaceCanvas,
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppConfig.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppConfig.primaryNavy.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(14),
                child: Image.asset(
                  'assets/icon/icon.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 24),
              Icon(
                isOffline ? Icons.wifi_off_rounded : Icons.cloud_off_rounded,
                size: 40,
                color: AppConfig.primaryNavy,
              ),
              const SizedBox(height: 14),
              Text(
                isOffline ? 'No Internet Connection' : 'Unable to Load Page',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppConfig.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isOffline
                    ? 'Please check your mobile data or Wi-Fi connection and try again.'
                    : (errorMessage ??
                        'Something interrupted the connection to Jobs in Kolar. Please try again.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppConfig.textMuted,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppConfig.primaryNavy,
                    foregroundColor: AppConfig.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: const Text(
                    'Try Again',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

