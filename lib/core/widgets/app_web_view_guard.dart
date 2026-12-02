import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:synapse/core/widgets/app_web_view_files.dart';

/// The safety net in every web view of the app: a script at document start that never lets an
/// `<input type=file>` open the web view's own chooser (clicks, `input.click()`, `showPicker()`, labels, keyboard).
/// The input's files come from the app's picker instead (the [handler] bridge; they are set on the input and its
/// `input` / `change` events fire, so ordinary pages keep working). A file dropped where the page takes no drop is
/// refused instead of making the web view open it.
abstract final class WebFileGuard {
  /// The JS handler the script calls: `{v: 1, type: "pick", id, accept, multiple}`.
  static const String handler = 'synapseFiles';

  /// The page function the answers go to.
  static const String receiver = '__synapseHostFiles';

  /// The script (ES5, no dependencies; does nothing a second time in the same page).
  static const String script = r'''
(function () {
  if (window.__synapseFileGuard) { return; }
  window.__synapseFileGuard = true;
  var pending = {};
  function bridge() {
    var f = window.flutter_inappwebview;
    return f && typeof f.callHandler === 'function' ? f : null;
  }
  function isFile(el) {
    return !!el && el.tagName === 'INPUT' && String(el.type).toLowerCase() === 'file';
  }
  function route(input) {
    if (input.disabled) { return; }
    var f = bridge();
    if (!f) { return; }
    var id = 'g' + Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
    var accept = String(input.accept || '').split(',').map(function (s) { return s.trim(); })
      .filter(function (s) { return s.length > 0; });
    pending[id] = { input: input, parts: [], files: [], total: -1 };
    f.callHandler('synapseFiles', { v: 1, type: 'pick', id: id, accept: accept, multiple: !!input.multiple })
      .then(function (r) { if (!r || r.accepted !== true) { delete pending[id]; } })
      ['catch'](function () { delete pending[id]; });
  }
  function bytes(b64) {
    var s = atob(b64 || '');
    var out = new Uint8Array(s.length);
    for (var i = 0; i < s.length; i++) { out[i] = s.charCodeAt(i); }
    return out;
  }
  window.__synapseHostFiles = function (m) {
    if (!m || typeof m !== 'object' || typeof m.id !== 'string') { return; }
    var p = pending[m.id];
    if (!p) { return; }
    if (m.type !== 'picked') {
      delete pending[m.id];
      if (m.type === 'pick_cancelled') {
        try { p.input.dispatchEvent(new Event('cancel', { bubbles: false })); } catch (e) {}
      }
      return;
    }
    p.total = m.total;
    (p.parts[m.index] = p.parts[m.index] || []).push(bytes(m.chunk));
    if (m.last) {
      p.files[m.index] = new File(p.parts[m.index], String(m.name || 'file'), { type: String(m.mime || '') });
      p.parts[m.index] = [];
    }
    var done = 0;
    for (var i = 0; i < p.files.length; i++) { if (p.files[i]) { done++; } }
    if (done !== p.total) { return; }
    delete pending[m.id];
    try {
      var dt = new DataTransfer();
      for (var j = 0; j < p.files.length; j++) { dt.items.add(p.files[j]); }
      p.input.files = dt.files;
    } catch (e) { return; }
    p.input.dispatchEvent(new Event('input', { bubbles: true }));
    p.input.dispatchEvent(new Event('change', { bubbles: true }));
  };
  // Every way a file input opens its chooser ends in a click on the input (labels and the keyboard included).
  document.addEventListener('click', function (e) {
    var t = e.composedPath ? e.composedPath()[0] : e.target;
    if (isFile(t)) { e.preventDefault(); route(t); }
  }, true);
  var click = HTMLInputElement.prototype.click;
  HTMLInputElement.prototype.click = function () {
    if (isFile(this)) { route(this); return; }
    return click.apply(this, arguments);
  };
  if (HTMLInputElement.prototype.showPicker) {
    var show = HTMLInputElement.prototype.showPicker;
    HTMLInputElement.prototype.showPicker = function () {
      if (isFile(this)) { route(this); return; }
      return show.apply(this, arguments);
    };
  }
  // A file dropped where the page takes no drop: refused, so the web view does not open it in place of the page.
  window.addEventListener('dragover', function (e) {
    if (e.defaultPrevented || !e.dataTransfer) { return; }
    if (Array.prototype.indexOf.call(e.dataTransfer.types || [], 'Files') < 0) { return; }
    e.preventDefault();
    e.dataTransfer.dropEffect = 'none';
  });
  window.addEventListener('drop', function (e) {
    if (e.defaultPrevented || !e.dataTransfer) { return; }
    if (Array.prototype.indexOf.call(e.dataTransfer.types || [], 'Files') >= 0) { e.preventDefault(); }
  });
})();
''';

  /// The script as a user script at document start, in every frame.
  static UserScript userScript() => UserScript(
    groupName: 'synapse_file_guard',
    source: script,
    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    forMainFrameOnly: false,
  );

  /// Lets [controller]'s pages pick through the app (the guard's [handler]). [allowed] decides per page address
  /// (null: any page); [onProblem] gets failure codes for a toast.
  static void register(
    InAppWebViewController controller, {
    bool Function(Uri? url)? allowed,
    void Function(String code)? onProblem,
    NativeFilePicker? native,
  }) {
    controller.addJavaScriptHandler(
      handlerName: handler,
      callback: (List<dynamic> args) async {
        final WebPickRequest? r = WebPickRequest.parse(args.isEmpty ? null : args.first);
        if (r == null) {
          return <String, Object?>{'accepted': false, 'code': 'bad_request'};
        }
        if (allowed != null && !allowed((await controller.getUrl())?.uriValue)) {
          return <String, Object?>{'accepted': false, 'code': 'not_allowed'};
        }
        return WebFilePicker.take(
          r,
          eval: (String js) async {
            await controller.evaluateJavascript(source: js);
          },
          fn: receiver,
          native: native,
          onProblem: onProblem,
        );
      },
    );
  }
}
