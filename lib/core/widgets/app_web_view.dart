import 'dart:io' show Platform;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/strings/web_view_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:url_launcher/url_launcher.dart';

/// Lets the page around an [AppWebView] reload it and read its title.
class AppWebViewController extends ChangeNotifier {
  InAppWebViewController? _inner;
  String? _title;

  /// The page's own title once it is known.
  String? get title => _title;

  void _attach(InAppWebViewController c) => _inner = c;

  void _setTitle(String? t) {
    if (t != _title) {
      _title = t;
      notifyListeners();
    }
  }

  /// Loads the current page again. Does nothing while no page is showing.
  Future<void> reload() async => _inner?.reload();
}

/// A web page inside the app (`flutter_inappwebview`: Android, iOS, macOS, Windows/WebView2).
///
/// Where the plugin does not exist (Linux) or cannot start (Windows without the WebView2 runtime)
/// it shows an explanation and a button that opens the address in the system browser instead, so
/// the same widget works on every PC. It is generic: manuals, the website preview, WhatsApp Web.
class AppWebView extends StatefulWidget {
  const AppWebView({required this.url, this.controller, super.key});

  final Uri url;
  final AppWebViewController? controller;

  /// Tests set this to pick a platform without a real web view.
  @visibleForTesting
  static bool? debugSupported;

  /// Whether this PC can show pages inside the app.
  static bool get isSupported {
    final bool? forced = debugSupported;
    if (forced != null) {
      return forced;
    }
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid || Platform.isIOS || Platform.isMacOS || Platform.isWindows;
  }

  /// Opens [url] in the system browser; false when it could not.
  static Future<bool> openExternal(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }

  /// WebView2 needs one environment per process, with a folder this PC may write to.
  static Future<WebViewEnvironment?>? _windowsEnv;

  /// Whether this PC needs the WebView2 [environment] before a web view can start (Windows).
  static bool get needsEnvironment => !kIsWeb && Platform.isWindows && debugSupported == null;

  /// The WebView2 environment (Windows) that pages with their own web view share; null when the runtime is
  /// missing.
  static Future<WebViewEnvironment?> environment() => _environment();

  static Future<WebViewEnvironment?> _environment() {
    return _windowsEnv ??= () async {
      try {
        if (await WebViewEnvironment.getAvailableVersion() == null) {
          return null;
        }
        final String dir = p.join((await getApplicationSupportDirectory()).path, 'webview2');
        return await WebViewEnvironment.create(
          settings: WebViewEnvironmentSettings(userDataFolder: dir),
        );
      } on Object {
        return null;
      }
    }();
  }

  @override
  State<AppWebView> createState() => _AppWebViewState();
}

class _AppWebViewState extends State<AppWebView> {
  static const Set<String> _inApp = <String>{'http', 'https', 'about', 'data', 'blob'};

  Future<WebViewEnvironment?>? _env;
  double _progress = 0;
  bool _failed = false;

  bool get _needsEnvironment => !kIsWeb && Platform.isWindows && AppWebView.debugSupported == null;

  @override
  void initState() {
    super.initState();
    if (AppWebView.isSupported && _needsEnvironment) {
      _env = AppWebView._environment();
    }
  }

  Future<void> _reload() async {
    setState(() => _failed = false);
    await widget.controller?.reload();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppWebView.isSupported) {
      return _Fallback(url: widget.url, title: WebViewStrings.unavailableTitle.tr(), body: null);
    }
    if (_env == null) {
      return _view(null);
    }
    return FutureBuilder<WebViewEnvironment?>(
      future: _env,
      builder: (BuildContext context, AsyncSnapshot<WebViewEnvironment?> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (snap.data == null) {
          return _Fallback(
            url: widget.url,
            title: WebViewStrings.unavailableTitle.tr(),
            body: WebViewStrings.runtimeMissing.tr(),
          );
        }
        return _view(snap.data);
      },
    );
  }

  Widget _view(WebViewEnvironment? env) {
    final AppColors c = context.colors;
    return Stack(
      children: <Widget>[
        InAppWebView(
          key: const ValueKey<String>('app_web_view'),
          webViewEnvironment: env,
          initialUrlRequest: URLRequest(url: WebUri.uri(widget.url)),
          initialSettings: InAppWebViewSettings(
            useShouldOverrideUrlLoading: true,
            transparentBackground: false,
          ),
          onWebViewCreated: (InAppWebViewController ctl) => widget.controller?._attach(ctl),
          onLoadStart: (_, _) => setState(() => _failed = false),
          onProgressChanged: (_, int percent) => setState(() => _progress = percent / 100),
          onTitleChanged: (_, String? title) => widget.controller?._setTitle(title),
          onReceivedError: (_, WebResourceRequest request, _) {
            if (request.isForMainFrame ?? true) {
              setState(() => _failed = true);
            }
          },
          shouldOverrideUrlLoading: (_, NavigationAction action) async {
            final Uri? uri = action.request.url?.uriValue;
            if (uri == null || _inApp.contains(uri.scheme)) {
              return NavigationActionPolicy.ALLOW;
            }
            // tel:, mailto:, whatsapp: ... belong to another app.
            await AppWebView.openExternal(uri);
            return NavigationActionPolicy.CANCEL;
          },
        ),
        if (_progress > 0 && _progress < 1 && !_failed)
          PositionedDirectional(
            start: 0,
            end: 0,
            top: 0,
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 2,
              color: c.accent,
              backgroundColor: c.surfaceSunken,
            ),
          ),
        if (_failed)
          Positioned.fill(
            child: ColoredBox(
              color: c.surface,
              child: AppEmptyState(
                key: const ValueKey<String>('app_web_view_failed'),
                icon: AppIcons.syncOffline,
                title: WebViewStrings.loadFailedTitle.tr(),
                body: WebViewStrings.loadFailedBody.tr(),
                action: AppButton(
                  label: WebViewStrings.reload.tr(),
                  icon: AppIcons.reload,
                  onPressed: _reload,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shown where the web view cannot run: says so, and opens the address in the browser.
class _Fallback extends StatelessWidget {
  const _Fallback({required this.url, required this.title, required this.body});

  final Uri url;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: AppEmptyState(
        key: const ValueKey<String>('app_web_view_fallback'),
        icon: AppIcons.openExternal,
        title: title,
        body: body,
        action: AppButton(
          key: const ValueKey<String>('app_web_view_fallback_open'),
          label: WebViewStrings.openInBrowser.tr(),
          icon: AppIcons.openExternal,
          onPressed: () => AppWebView.openExternal(url),
        ),
      ),
    );
  }
}
