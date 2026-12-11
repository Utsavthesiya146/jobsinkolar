import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../config/app_config.dart';
import '../widgets/offline_view.dart';

/// Main WebView shell hosting https://www.jobsinkolar.com/?source=app
/// with persistent cookies/DOM storage, native file upload picker,
/// download/share support, deep-link routing, and offline recovery.
class JobsWebShell extends StatefulWidget {
  const JobsWebShell({super.key});

  @override
  State<JobsWebShell> createState() => _JobsWebShellState();
}

class _JobsWebShellState extends State<JobsWebShell>
    with WidgetsBindingObserver {
  static const MethodChannel _sessionChannel =
      MethodChannel('com.jobsinkolar.app/session');

  static const Set<String> _downloadExtensions = {
    '.pdf',
    '.doc',
    '.docx',
    '.xls',
    '.xlsx',
    '.csv',
    '.zip',
  };

  late final WebViewController _controller;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<Uri>? _deepLinkSub;
  Timer? _initialOverlayTimer;

  double _progress = 0.0;
  bool _showInitialSplashOverlay = true;
  bool _isOffline = false;
  bool _hasLoadError = false;
  String? _loadErrorMessage;
  DateTime? _lastBackPressTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _controller = _createWebViewController();

    // Safety ceiling so the initial branded splash overlay never blocks the UI.
    _initialOverlayTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _showInitialSplashOverlay) {
        setState(() => _showInitialSplashOverlay = false);
      }
    });

    _initConnectivity();
    _initDeepLinks();
  }

  WebViewController _createWebViewController() {
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params);

    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppConfig.white)
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() => _progress = progress / 100.0);
            if (progress >= 30) {
              _injectAppOverrides();
            }
          },
          onPageStarted: (String url) {
            if (!mounted) return;
            if (_hasLoadError) {
              setState(() {
                _hasLoadError = false;
                _loadErrorMessage = null;
              });
            }
          },
          onPageFinished: (String url) async {
            await _injectAppOverrides();
            await _flushCookiesSafely();
            if (mounted && _showInitialSplashOverlay) {
              setState(() => _showInitialSplashOverlay = false);
            }
          },
          onUrlChange: (UrlChange change) {
            _injectAppOverrides();
            _flushCookiesSafely();
          },
          onWebResourceError: (WebResourceError error) {
            if (!(error.isForMainFrame ?? false)) return;
            if (_isCancelledError(error)) return;
            if (!mounted) return;
            setState(() {
              _showInitialSplashOverlay = false;
              _hasLoadError = true;
              _loadErrorMessage = error.description;
            });
          },
          onNavigationRequest: (NavigationRequest request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.navigate;
            return _handleNavigation(uri);
          },
        ),
      );

    final platformController = controller.platform;
    if (platformController is AndroidWebViewController) {
      platformController
        ..setMediaPlaybackRequiresUserGesture(false)
        ..setAllowContentAccess(true)
        ..setAllowFileAccess(true)
        ..setOnShowFileSelector(_handleAndroidFileUpload)
        ..setOnPlatformPermissionRequest((request) async {
          await request.grant();
        });

      final cookieManager = AndroidWebViewCookieManager(
        const PlatformWebViewCookieManagerCreationParams(),
      );
      cookieManager.setAcceptThirdPartyCookies(platformController, true);
    } else if (platformController is WebKitWebViewController) {
      platformController.setAllowsBackForwardNavigationGestures(true);
    }

    controller.loadRequest(Uri.parse(AppConfig.baseUrl));
    return controller;
  }

  Future<List<String>> _handleAndroidFileUpload(
    FileSelectorParams params,
  ) async {
    try {
      final accept = params.acceptTypes.join(',').toLowerCase();
      final FileType fileType;
      if (accept.contains('image/') && !accept.contains('pdf')) {
        fileType = FileType.image;
      } else {
        fileType = FileType.any;
      }

      final files = await FilePicker.pickFiles(type: fileType);
      return files
          .map((file) => file.path)
          .whereType<String>()
          .map((path) => Uri.file(path).toString())
          .toList();
    } catch (_) {
      return const <String>[];
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    _deepLinkSub?.cancel();
    _initialOverlayTimer?.cancel();
    _flushCookiesSafely();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Persist auth cookies to disk immediately whenever app goes to background or closes.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _flushCookiesSafely();
    }
  }

  static const String _appOverridesScript = r'''
(function() {
  function ensureStyle() {
    var styleId = 'jik-app-overrides';
    if (!document.getElementById(styleId)) {
      var style = document.createElement('style');
      style.id = styleId;
      style.textContent = [
        'footer > div:not(:last-child) { display: none !important; }',
        'div:has(> div > img[src*="/icons/icon-192.png"]) { display: none !important; }'
      ].join('\n');
      (document.head || document.documentElement).appendChild(style);
    }
  }

  function applyDomOverrides() {
    ensureStyle();

    // 1. Keep only the bottom black "Designed & Developed" section inside <footer>.
    var footers = document.querySelectorAll('footer');
    for (var i = 0; i < footers.length; i++) {
      var children = footers[i].children;
      for (var j = 0; j < children.length; j++) {
        var child = children[j];
        var isBlackSection = !!(
          child.querySelector('a.madeby, a[href*="webhostingbaba"]') ||
          (child.className && String(child.className).indexOf('#07070b') !== -1)
        );
        if (!isBlackSection) {
          child.style.setProperty('display', 'none', 'important');
        }
      }
    }

    // 2. Remove "Download the app" card from the side menu drawer (and any install prompt card).
    var imgs = document.querySelectorAll('img[src*="/icons/icon-192.png"]');
    for (var k = 0; k < imgs.length; k++) {
      var card = imgs[k].closest('div[class*="rounded-"][class*="border"]');
      if (card && !card.closest('header')) {
        var txt = (card.textContent || '');
        if (
          txt.indexOf('Download') !== -1 ||
          txt.indexOf('Play Store') !== -1 ||
          card.querySelector('button')
        ) {
          card.style.setProperty('display', 'none', 'important');
        }
      }
    }
  }

  applyDomOverrides();

  if (!window.__jikDomObserver && document.documentElement) {
    window.__jikDomObserver = new MutationObserver(function() {
      applyDomOverrides();
    });
    window.__jikDomObserver.observe(document.documentElement, {
      childList: true,
      subtree: true
    });
  }
})();
''';

  Future<void> _injectAppOverrides() async {
    try {
      await _controller.runJavaScript(_appOverridesScript);
    } catch (_) {
      // Safe no-op if document is not ready yet.
    }
  }

  Future<void> _flushCookiesSafely() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _sessionChannel.invokeMethod<void>('flushCookies');
    } catch (_) {
      // Safe no-op if platform channel is unavailable (e.g. unit tests).
    }
  }

  Future<void> _initConnectivity() async {
    try {
      final initial = await Connectivity().checkConnectivity();
      final offline = _isResultOffline(initial);
      if (mounted && offline != _isOffline) {
        setState(() => _isOffline = offline);
      }

      _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
        final nowOffline = _isResultOffline(results);
        if (!mounted) return;

        final wasErrorOrOffline = _isOffline || _hasLoadError;
        setState(() => _isOffline = nowOffline);

        if (!nowOffline && wasErrorOrOffline) {
          _retryLoad();
        }
      });
    } catch (_) {
      // Ignore connectivity plugin errors and rely on WebView error callbacks.
    }
  }

  bool _isResultOffline(List<ConnectivityResult> results) {
    return results.isEmpty ||
        results.every((result) => result == ConnectivityResult.none);
  }

  Future<void> _initDeepLinks() async {
    try {
      final appLinks = AppLinks();
      final initialUri = await appLinks.getInitialLink();
      if (initialUri != null) {
        _openDeepLink(initialUri);
      }
      _deepLinkSub = appLinks.uriLinkStream.listen(_openDeepLink);
    } catch (_) {
      // Deep linking is best-effort.
    }
  }

  void _openDeepLink(Uri uri) {
    if (!AppConfig.isInternalWebUri(uri)) return;
    final normalized = AppConfig.normalizeInternalUri(uri);
    _controller.loadRequest(normalized);
  }

  Future<void> _retryLoad() async {
    if (!mounted) return;
    setState(() {
      _hasLoadError = false;
      _loadErrorMessage = null;
    });

    final currentUrl = await _controller.currentUrl();
    if (currentUrl == null || currentUrl == 'about:blank') {
      await _controller.loadRequest(Uri.parse(AppConfig.baseUrl));
    } else {
      await _controller.reload();
    }
  }

  Future<NavigationDecision> _handleNavigation(Uri uri) async {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'about' || scheme == 'blob' || scheme == 'data') {
      return NavigationDecision.navigate;
    }

    if (AppConfig.shouldOpenExternalApp(uri)) {
      await _launchExternal(uri, mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    }

    if (_looksLikeDownload(uri)) {
      unawaited(_downloadAndShareFile(uri));
      return NavigationDecision.prevent;
    }

    if (AppConfig.isInternalWebUri(uri)) {
      if (uri.host.toLowerCase() == 'jobsinkolar.com') {
        final canonical = AppConfig.normalizeInternalUri(uri);
        await _controller.loadRequest(canonical);
        return NavigationDecision.prevent;
      }
      return NavigationDecision.navigate;
    }

    if (scheme == 'http' || scheme == 'https') {
      await _launchExternal(uri, mode: LaunchMode.inAppBrowserView);
      return NavigationDecision.prevent;
    }

    await _launchExternal(uri, mode: LaunchMode.externalApplication);
    return NavigationDecision.prevent;
  }

  bool _looksLikeDownload(Uri uri) {
    final path = uri.path.toLowerCase();
    return _downloadExtensions.any(path.endsWith);
  }

  Future<void> _downloadAndShareFile(Uri uri) async {
    _showSnackBar('Downloading file...');
    try {
      final response = await http.get(uri);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await _launchExternal(uri, mode: LaunchMode.externalApplication);
        return;
      }

      final rawName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'jobs_in_kolar_document.pdf';
      final filename = rawName.replaceAll(RegExp(r'[^\w.\-]+'), '_');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(response.bodyBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: filename),
      );
    } catch (_) {
      await _launchExternal(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchExternal(Uri uri, {required LaunchMode mode}) async {
    try {
      final launched = await launchUrl(uri, mode: mode);
      if (!launched && mode != LaunchMode.externalApplication) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      _showSnackBar('Could not open link');
    }
  }

  Future<void> _handleBackNavigation() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      _showSnackBar('Press back again to exit Jobs in Kolar');
      return;
    }

    if (mounted) {
      await SystemNavigator.pop();
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  bool _isCancelledError(WebResourceError error) {
    final desc = error.description.toUpperCase();
    return error.errorCode == -999 ||
        desc.contains('ERR_ABORTED') ||
        desc.contains('CANCELLED');
  }

  @override
  Widget build(BuildContext context) {
    final showOffline = _isOffline || _hasLoadError;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) {
          await _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: AppConfig.white,
        body: SafeArea(
          child: Stack(
            children: [
              WebViewWidget(controller: _controller),
              if (_progress > 0 && _progress < 1 && !showOffline)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 2.5,
                    backgroundColor: Colors.transparent,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppConfig.primaryNavy,
                    ),
                  ),
                ),
              if (showOffline)
                OfflineView(
                  isOffline: _isOffline,
                  errorMessage: _loadErrorMessage,
                  onRetry: _retryLoad,
                ),
              IgnorePointer(
                ignoring: !_showInitialSplashOverlay,
                child: AnimatedOpacity(
                  opacity: _showInitialSplashOverlay ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 280),
                  child: Container(
                    color: AppConfig.white,
                    width: double.infinity,
                    height: double.infinity,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/icon/icon.png',
                          width: 112,
                          height: 112,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          AppConfig.appName,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppConfig.primaryNavy,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 20),
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppConfig.primaryNavy,
                            ),
                          ),
                        ),
                      ],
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
