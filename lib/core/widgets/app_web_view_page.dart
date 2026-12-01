import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/web_view_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_web_view.dart';

/// How wide the page is shown, to see how a website looks on a tablet or a phone.
enum WebViewWidth {
  desktop(null),
  tablet(820),
  phone(390);

  const WebViewWidth(this.pixels);

  /// null: the full width of the window.
  final double? pixels;
}

/// A full-screen page that shows one web address: a top bar (back, title, width presets, reload,
/// open in browser) over an [AppWebView]. Use [AppWebViewPage.open] to show an address; it falls back
/// to the system browser on a PC that cannot show web pages inside the app.
class AppWebViewPage extends StatefulWidget {
  const AppWebViewPage({required this.url, required this.title, super.key});

  final Uri url;
  final String title;

  /// Shows [url] in the app. Returns false only when the page could not be opened at all
  /// (no web view here, and the browser would not open either).
  static Future<bool> open(BuildContext context, {required Uri url, required String title}) async {
    if (!AppWebView.isSupported) {
      return AppWebView.openExternal(url);
    }
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AppWebViewPage(url: url, title: title),
      ),
    );
    return true;
  }

  @override
  State<AppWebViewPage> createState() => _AppWebViewPageState();
}

class _AppWebViewPageState extends State<AppWebViewPage> {
  final AppWebViewController _controller = AppWebViewController();
  WebViewWidth _width = WebViewWidth.desktop;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final double? width = _width.pixels;
    final String title = widget.title;
    return Scaffold(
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
                    key: const ValueKey<String>('web_back'),
                    icon: AppIcons.back(context),
                    tooltip: CommonStrings.back.tr(),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.title.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (AppWebView.isSupported)
                    AppSegmented<WebViewWidth>(
                      key: const ValueKey<String>('web_width'),
                      value: _width,
                      onChanged: (WebViewWidth w) => setState(() => _width = w),
                      segments: <AppSegment<WebViewWidth>>[
                        AppSegment<WebViewWidth>(
                          value: WebViewWidth.desktop,
                          label: WebViewStrings.widthDesktop.tr(),
                        ),
                        AppSegment<WebViewWidth>(
                          value: WebViewWidth.tablet,
                          label: WebViewStrings.widthTablet.tr(),
                        ),
                        AppSegment<WebViewWidth>(
                          value: WebViewWidth.phone,
                          label: WebViewStrings.widthPhone.tr(),
                        ),
                      ],
                    ),
                  if (AppWebView.isSupported)
                    AppIconButton(
                      key: const ValueKey<String>('web_reload'),
                      icon: AppIcons.reload,
                      tooltip: WebViewStrings.reload.tr(),
                      onPressed: _controller.reload,
                    ),
                  AppIconButton(
                    key: const ValueKey<String>('web_open_external'),
                    icon: AppIcons.openExternal,
                    tooltip: WebViewStrings.openInBrowser.tr(),
                    onPressed: () => AppWebView.openExternal(widget.url),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: c.surfaceSunken,
                // One tree for every preset, so changing the width keeps the page that is open.
                child: Align(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width ?? double.infinity),
                    child: SizedBox.expand(
                      child: AppWebView(url: widget.url, controller: _controller),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
