import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/strings/web_view_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_web_view.dart';
import 'package:synapse/core/widgets/app_web_view_files.dart';
import 'package:synapse/core/widgets/app_web_view_guard.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';

/// The website editor full-screen (specs/024 US5, T039): the one-time address of the Worker's editor in a web view
/// that stays on `https://<sub>.bondxtech.com/_editor/…` (anything else opens in the system browser), and the
/// `synapseEditor` bridge: the editor says ready / saved / publish / close; "publish" is done here with the member's
/// own session and answered through `window.synapseEditorHost`. The editor's cookie lives as long as the web view's
/// own storage (it is host-only and expires after 4 hours). Where the app has no web view [open] hands the address to
/// the system browser instead, and publishing stays in the app.
///
/// Files: the editor never opens an `<input type=file>` here (macOS crashed on the web view's open panel). After
/// "ready" the app announces `{type: "host", caps: {pick: true…}}`; the editor's uploads ask `{type: "pick"}` and the
/// app opens the device's own picker and sends the files back in pieces ([WebFilePicker]). The file guard script runs
/// in every frame as well, so a stray file input is filled by the same picker; permission prompts are refused and
/// downloads go to the system browser.
class EditorHostPage extends StatefulWidget {
  const EditorHostPage({
    required this.url,
    required this.subdomain,
    required this.publish,
    required this.rollback,
    super.key,
  });

  final Uri url;
  final String subdomain;
  final EditorPublisher publish;
  final EditorRoller rollback;

  /// Shows the editor until it is closed; the system browser where the PC has no web view.
  static Future<EditorOpened> open(
    BuildContext context, {
    required Uri url,
    required String subdomain,
    required EditorPublisher publish,
    required EditorRoller rollback,
  }) async {
    if (!AppWebView.isSupported) {
      return await AppWebView.openExternal(url) ? EditorOpened.browser : EditorOpened.failed;
    }
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) =>
            EditorHostPage(url: url, subdomain: subdomain, publish: publish, rollback: rollback),
      ),
    );
    return EditorOpened.inApp;
  }

  @override
  State<EditorHostPage> createState() => _EditorHostPageState();
}

class _EditorHostPageState extends State<EditorHostPage> {
  InAppWebViewController? _web;
  Future<WebViewEnvironment?>? _env;
  double _progress = 0;
  bool _failed = false;
  bool _publishing = false;
  bool _rollingBack = false;

  /// What the last message said about saving: true after "saved", the value of "close"; null before any.
  bool? _saved;

  @override
  void initState() {
    super.initState();
    if (AppWebView.needsEnvironment) {
      _env = AppWebView.environment();
    }
  }

  /// Leaves the editor; asks first when the editor said its last change is not saved.
  Future<void> _leave() async {
    if (_saved == false) {
      final bool ok = await showAppConfirm(
        context,
        title: SitesStrings.editorLeaveTitle.tr(),
        body: SitesStrings.editorLeaveBody.tr(),
        confirmLabel: SitesStrings.editorLeave.tr(),
        cancelLabel: SitesStrings.editorStay.tr(),
        danger: true,
      );
      if (!ok || !mounted) {
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  /// Handles one editor message; the value returned goes back to the page as the answer of `callHandler`.
  Future<Object?> _onMessage(List<dynamic> args) async {
    // Only the editor's own page may talk to the app.
    final Uri? at = (await _web?.getUrl())?.uriValue;
    if (at == null || !EditorBridge.allows(at, widget.subdomain)) {
      return null;
    }
    final EditorMessage? m = EditorBridge.parse(args);
    switch (m) {
      case null:
        break;
      case EditorReady():
        // The page is listening now: tell it what this app can do (an older editor ignores the message).
        await _web?.evaluateJavascript(source: EditorBridge.host());
      case EditorCaps():
        return EditorBridge.hostMessage();
      case EditorPick(:final WebPickRequest request):
        return _pick(request);
      case EditorSaved():
        _saved = true;
      case EditorClose(:final bool saved):
        _saved = saved;
        await _leave();
      case EditorPublish():
        await _publish();
      case EditorRollback(:final int number):
        await _rollback(number);
    }
    return null;
  }

  /// Opens the device's picker for the editor and sends the files back to `window.synapseEditorHost` in pieces; the
  /// editor shows its own messages (size, type), so nothing is shown here.
  Map<String, Object?> _pick(WebPickRequest request) => WebFilePicker.take(
    request,
    eval: (String js) async {
      if (mounted) {
        await _web?.evaluateJavascript(source: js);
      }
    },
    fn: EditorBridge.receiver,
  );

  Future<void> _publish() async {
    if (_publishing) {
      return;
    }
    _publishing = true;
    try {
      final EditorPublishAnswer a = await widget.publish();
      final SitePublished? published = a.published;
      final String js = published != null
          ? EditorBridge.published(number: published.number, url: published.url)
          : EditorBridge.publishFailed(a.code ?? 'server_error');
      if (mounted) {
        await _web?.evaluateJavascript(source: js);
      }
    } finally {
      _publishing = false;
    }
  }

  /// "Roll back" in the version history: the member confirms that the live website goes back to version [number],
  /// then it is done with their own session and the page is told how it went.
  Future<void> _rollback(int number) async {
    if (_rollingBack) {
      return;
    }
    _rollingBack = true;
    try {
      final bool ok = await showAppConfirm(
        context,
        title: SitesStrings.editorRollbackTitle.tr(args: <String>['$number']),
        body: SitesStrings.editorRollbackBody.tr(args: <String>['$number']),
        confirmLabel: SitesStrings.editorRollbackConfirm.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
        danger: true,
      );
      if (!mounted) {
        return;
      }
      if (!ok) {
        // The page waits for an answer: tell it the member changed their mind.
        await _web?.evaluateJavascript(source: EditorBridge.rollbackFailed('cancelled'));
        return;
      }
      final EditorRollbackAnswer a = await widget.rollback(number);
      final SitePublished? done = a.published;
      final String js = done != null
          ? EditorBridge.rolledBack(number: done.number, url: done.url)
          : EditorBridge.rollbackFailed(a.code ?? 'server_error');
      if (mounted) {
        await _web?.evaluateJavascript(source: js);
      }
    } finally {
      _rollingBack = false;
    }
  }

  Future<NavigationActionPolicy> _navigate(NavigationAction action) async {
    final Uri? uri = action.request.url?.uriValue;
    if (uri == null) {
      return NavigationActionPolicy.CANCEL;
    }
    if (EditorBridge.allows(uri, widget.subdomain, mainFrame: action.isForMainFrame)) {
      return NavigationActionPolicy.ALLOW;
    }
    if (action.isForMainFrame && <String>{'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) {
      await AppWebView.openExternal(uri);
    }
    return NavigationActionPolicy.CANCEL;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          unawaited(_leave());
        }
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSizes.s16,
                  vertical: AppSizes.s8,
                ),
                child: Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppIconButton(
                      key: const ValueKey<String>('editor_back'),
                      icon: AppIcons.back(context),
                      tooltip: CommonStrings.back.tr(),
                      onPressed: _leave,
                    ),
                    Expanded(
                      child: Text(
                        SitesStrings.editorTitle.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.title.copyWith(color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final Future<WebViewEnvironment?>? env = _env;
    if (env == null) {
      return _view(null);
    }
    return FutureBuilder<WebViewEnvironment?>(
      future: env,
      builder: (BuildContext context, AsyncSnapshot<WebViewEnvironment?> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        return snap.data == null ? _noView(context) : _view(snap.data);
      },
    );
  }

  /// No web view can start here: the one-time address goes to the browser, publishing stays in the app.
  Widget _noView(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: AppEmptyState(
        key: const ValueKey<String>('editor_no_view'),
        icon: AppIcons.openExternal,
        title: WebViewStrings.unavailableTitle.tr(),
        body: SitesStrings.editorNoView.tr(),
        action: AppButton(
          key: const ValueKey<String>('editor_open_browser'),
          label: WebViewStrings.openInBrowser.tr(),
          icon: AppIcons.openExternal,
          onPressed: () => AppWebView.openExternal(widget.url),
        ),
      ),
    );
  }

  Widget _view(WebViewEnvironment? env) {
    final AppColors c = context.colors;
    return Stack(
      children: <Widget>[
        InAppWebView(
          key: const ValueKey<String>('editor_web_view'),
          webViewEnvironment: env,
          initialUrlRequest: URLRequest(url: WebUri.uri(widget.url)),
          initialSettings: InAppWebViewSettings(
            useShouldOverrideUrlLoading: true,
            transparentBackground: false,
            // The editor's HttpOnly cookie must outlive page loads: never a private session.
            incognito: false,
            supportMultipleWindows: false,
            javaScriptCanOpenWindowsAutomatically: false,
            useOnDownloadStart: true,
          ),
          // Always: a stray file input of the editor (or of a frame in it) is routed to the app's picker.
          initialUserScripts: AppWebView.guardScripts(),
          onWebViewCreated: (InAppWebViewController ctl) {
            _web = ctl;
            ctl.addJavaScriptHandler(handlerName: EditorBridge.handler, callback: _onMessage);
            WebFileGuard.register(
              ctl,
              allowed: (Uri? url) => url != null && EditorBridge.allows(url, widget.subdomain),
              onProblem: (String code) => AppWebView.showPickProblem(context, code),
            );
          },
          onPermissionRequest: (_, PermissionRequest r) => AppWebView.denyPermission(r),
          onDownloadStartRequest: (_, DownloadStartRequest r) => AppWebView.openDownload(r),
          onLoadStart: (_, _) => setState(() => _failed = false),
          onProgressChanged: (_, int percent) => setState(() => _progress = percent / 100),
          onReceivedError: (_, WebResourceRequest request, _) {
            if (request.isForMainFrame ?? true) {
              setState(() => _failed = true);
            }
          },
          shouldOverrideUrlLoading: (_, NavigationAction action) => _navigate(action),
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
                key: const ValueKey<String>('editor_failed'),
                icon: AppIcons.syncOffline,
                title: WebViewStrings.loadFailedTitle.tr(),
                body: WebViewStrings.loadFailedBody.tr(),
                action: AppButton(
                  label: WebViewStrings.reload.tr(),
                  icon: AppIcons.reload,
                  onPressed: () {
                    setState(() => _failed = false);
                    unawaited(_web?.reload());
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}
