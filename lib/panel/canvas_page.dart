import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../beacon/agent_smith.dart';
import '../beacon/insight.dart';
import '../beacon/pulse_probe.dart';
import '../beacon/registry.dart';
import '../beacon/signal_hub.dart';
import 'no_signal_page.dart';

// ╔═══════════════════════════════════════════════════════════════╗
// ║  canvas_page — immersive full-screen WebView (gray content)   ║
// ╚═══════════════════════════════════════════════════════════════╝
// Contract:
//   • Forged device UA on every request (see agent_smith).
//   • Both orientations, immersiveSticky system UI, safe-area kept
//     on top / sides so a landscape camera cutout never clips the
//     content, no bottom inset (keyboard is handled in JS).
//   • External schemes hand off to the OS. Anything http(s)/data/
//     blob/about stays inside the WebView.
//   • Redirect-loop recovery: up to 3 reloads to the last main
//     frame before giving up.
//   • Live connectivity guard: a `ConnectivityResult.none` burst
//     jumps to [NoSignalPage] instantly (no DNS probe, which can
//     hang while offline).
//   • Warm push URLs (delivered via [signalHub]) load into the
//     current WebView without a page reload wrapper.
//   • Media autoplay, third-party cookies, protected media grants
//     and the native file chooser (via MethodChannel) are wired
//     for partner sites that need them.
//   • JS injections neutralise site-defined safe-area insets and
//     keep focused inputs above the soft keyboard.

class CanvasPage extends StatefulWidget {
  const CanvasPage({
    super.key,
    required this.url,
    required this.registry,
    required this.signalHub,
    required this.pulse,
  });

  final String url;
  final Registry registry;
  final SignalHub signalHub;
  final PulseProbe pulse;

  @override
  State<CanvasPage> createState() => _CanvasPageState();
}

class _CanvasPageState extends State<CanvasPage> with WidgetsBindingObserver {
  late final WebViewController _view;
  bool _busy = true;
  bool _offlineOnce = false;
  String? _lastMain;
  int _loopRetries = 0;
  StreamSubscription<List<ConnectivityResult>>? _pulseSub;

  // Insight funnel state
  bool _offerReached = false;
  bool _pageHadError = false;

  // Regex patterns for funnel page detection
  static final RegExp _depositRx = RegExp(
    r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
    caseSensitive: false,
  );
  static final RegExp _registerRx = RegExp(
    r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
    caseSensitive: false,
  );
  static final RegExp _loginRx = RegExp(
    r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
    caseSensitive: false,
  );

  // Matches the Kotlin side (`channelName` in MainActivity.kt).
  static const MethodChannel _uploadBridge = MethodChannel('dd_canvas/file_pick');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    Insight.screen('web');
    Insight.event('web_open');
    _goImmersive();
    _spinUpController();

    widget.signalHub.onDropUrl = (String url) {
      if (mounted) _view.loadRequest(Uri.parse(url));
    };

    _pulseSub = widget.pulse.pulse.listen((List<ConnectivityResult> r) {
      final bool allNone = r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none);
      if (allNone) _bounceOffline();
    });
  }

  void _goImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _goImmersive();
      Insight.event('web_foreground');
    } else if (state == AppLifecycleState.paused) {
      Insight.event('web_background');
    }
  }

  void _spinUpController() {
    _view = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(agentClient.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'AegisInsight',
        onMessageReceived: (JavaScriptMessage msg) =>
            _onWebSignal(msg.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _busy = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _busy = false);
          _loopRetries = 0;
          _neutraliseSiteInsets();
          _keyboardScrollGuard();
          _installInsightProbe();
          _trackWebPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;
          final String reason = _classifyWebError(err);
          final String failed = _lastMain ?? widget.url;
          final String host = Uri.tryParse(failed)?.host ?? '';
          Insight.event('web_error');
          Insight.tag('web_error_reason', reason);
          Insight.tag('web_last_error',
              '${err.errorCode}:${err.description}');
          if (host.isNotEmpty) Insight.tag('web_error_host', host);
          if (!_offerReached) {
            Insight.event('web_offer_unreachable');
            Insight.tag('offer_reached', 'false');
            Insight.tag('offer_unreachable_reason', reason);
          } else {
            Insight.event('web_error_after_load');
          }

          final String desc = err.description.toLowerCase();
          final bool redirectLoop = desc.contains('too_many_redirects') ||
              desc.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (redirectLoop && _lastMain != null && _loopRetries < 3) {
            _loopRetries++;
            _view.loadRequest(Uri.parse(_lastMain!));
            return;
          }

          // Cover the WebView's native error page immediately so it
          // is never visible to the user (see pitfalls §4).
          if (mounted) setState(() => _busy = true);

          final bool dnsFail = desc.contains('name_not_resolved') ||
              desc.contains('err_name_not_resolved') ||
              desc.contains('internet_disconnected') ||
              desc.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21;
          if (dnsFail) {
            _bounceOffline();
          } else {
            _softOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> stayInside = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (stayInside.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMain = req.url;
            return NavigationDecision.navigate;
          }
          Insight.event('web_external');
          Insight.tag('web_external_scheme', uri.scheme);
          _handOffToOs(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _view.loadRequest(Uri.parse(widget.url));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_view.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _view.platform as AndroidWebViewController;

    a.setMediaPlaybackRequiresUserGesture(false);
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );
    a.setOnShowFileSelector(_chooseFiles);

    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _chooseFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked =
          await _uploadBridge.invokeMethod<List<Object?>>(
        'pick',
        <String, Object>{
          'multiple': params.mode == FileSelectorMode.openMultiple,
          'mimeTypes': params.acceptTypes
              .where((String t) => t.trim().isNotEmpty)
              .toList(),
        },
      );
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _handOffToOs(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // Probe-then-show: used for WebView errors that may be transient.
  Future<void> _softOffline() async {
    if (_offlineOnce) return;
    final bool online = await widget.pulse.hasReach();
    if (online) return;
    _bounceOffline();
  }

  // Synchronous swap to the offline screen. Retry restarts the
  // WebView at the last known main-frame URL.
  void _bounceOffline() {
    if (_offlineOnce || !mounted) return;
    _offlineOnce = true;
    final String current = _lastMain ?? widget.url;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalPage(
          rebuildOnRetry: (_) => CanvasPage(
            url: current,
            registry: widget.registry,
            signalHub: widget.signalHub,
            pulse: widget.pulse,
          ),
        ),
      ),
    );
  }

  // ── JS payloads ──

  // Bring the focused text field above the keyboard using
  // visualViewport. Single delayed pass, `behavior: 'auto'` (see
  // pitfalls §3 — smooth causes compositor jitter on Android WV).
  void _keyboardScrollGuard() {
    _view.runJavaScript(r'''
(function(){
  if (window.__ddKb) return; window.__ddKb = true;
  function isEditable(el){
    return el && (el.tagName==='INPUT' || el.tagName==='TEXTAREA' || el.isContentEditable);
  }
  function pullUp(){
    var el = document.activeElement;
    if(!isEditable(el)) return;
    var vp = window.visualViewport;
    if(vp){
      var rect = el.getBoundingClientRect();
      var floor = vp.offsetTop + vp.height;
      if(rect.bottom > floor - 20 || rect.top < vp.offsetTop){
        el.scrollIntoView({behavior:'auto', block:'nearest'});
      }
    } else {
      el.scrollIntoView({behavior:'auto', block:'nearest'});
    }
  }
  document.addEventListener('focusin', function(e){
    if(isEditable(e.target)) setTimeout(pullUp, 340);
  });
  if(window.visualViewport){
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if(h < prev) setTimeout(pullUp, 120);
      prev = h;
    });
  }
})();
''');
  }

  // Neutralise the site's own safe-area CSS custom properties so
  // notched phones don't show blank strips. IMPORTANT: never zero
  // out padding-left/right on html/body/#app/#root — that would
  // erase the site's own horizontal gutters. See the
  // `webview_safe_area_injection.mdc` rule.
  void _neutraliseSiteInsets() {
    _view.runJavaScript(r'''
(function(){
  if(window.__ddSa) return; window.__ddSa = true;
  var TAG = '__dd_sa_style';
  var CSS =
    ':root{'
    +'--safe-area-inset-top:0px!important;'
    +'--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;'
    +'--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;'
    +'--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;'
    +'}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{'
    +'padding-top:0!important;margin-top:0!important;'
    +'}';
  function kbOpen(){
    if(!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if(kbOpen()) return;
    var head = document.head || document.documentElement;
    if(!head) return;
    var meta = document.querySelector('meta[name="viewport"]');
    if(meta){
      var content = (meta.getAttribute('content') || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      meta.setAttribute('content', content + (content ? ', ' : '') + 'viewport-fit=contain');
    }
    var node = document.getElementById(TAG);
    if(!node){
      node = document.createElement('style');
      node.id = TAG;
      head.appendChild(node);
    }
    if(node.textContent !== CSS) node.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var orig = history[fn];
    history[fn] = function(){
      var res = orig.apply(this, arguments);
      setTimeout(apply, 80);
      setTimeout(apply, 400);
      return res;
    };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  // ── Insight web funnel tracking ──

  void _trackWebPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    Insight.screenName(
        'web:${uri == null ? url : '${uri.host}${uri.path}'}');
    Insight.event('web_page');
    Insight.tag('web_last_url', url);
    if (!_offerReached && !_pageHadError) {
      _offerReached = true;
      Insight.event('web_offer_reached');
      Insight.tag('offer_reached', 'true');
      if (uri?.host != null) Insight.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Insight.event('web_cashier_page');
      Insight.tag('reached_cashier', 'true');
    }
    _trackAuthPage(url);
  }

  void _trackAuthPage(String url) {
    if (_registerRx.hasMatch(url)) {
      Insight.event('web_register_page');
      Insight.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Insight.event('web_login_page');
      Insight.tag('reached_login', 'true');
    }
  }

  static String _classifyWebError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') || d.contains('connection refused')) {
      return 'connection_refused';
    }
    if (d.contains('too_many_redirects') || d.contains('too many redirects')) {
      return 'redirect_loop';
    }
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) {
      return 'dns_unresolved';
    }
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) {
      return 'no_network';
    }
    if (d.contains('connection_reset')) {
      return 'connection_reset';
    }
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) {
      return 'blocked';
    }
    return 'other';
  }

  // Inject the in-page SPA probe. Idempotent — re-injecting on every
  // navigation is safe (guarded by `window.__aegisInsight`).
  void _installInsightProbe() {
    _view.runJavaScript(r'''
(function(){
  if (window.__aegisInsight) return; window.__aegisInsight = true;
  function send(t){ try { AegisInsight.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Insight.event('web_spa_route');
        Insight.tag('web_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Insight.event('web_cashier_page');
          Insight.tag('reached_cashier', 'true');
        }
        _trackAuthPage(data);
        break;
      case 'deposit_click':
        Insight.event('web_deposit_click');
        Insight.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Insight.tag('deposit_label', data);
        break;
      case 'register_click':
        Insight.event('web_register_click');
        Insight.tag('register_intent', 'true');
        break;
      case 'login_click':
        Insight.event('web_login_click');
        Insight.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Insight.event('web_register_submit');
          Insight.tag('attempted_register', 'true');
        } else {
          Insight.event('web_login_submit');
          Insight.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Insight.event('web_form_submit');
        break;
    }
  }

  Future<void> _stepBack() async {
    if (await _view.canGoBack()) {
      await _view.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseSub?.cancel();
    widget.signalHub.onDropUrl = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _stepBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // SafeArea(bottom: false) keeps a gutter around the
            // camera cutout in BOTH orientations (top in portrait,
            // side in landscape) without clipping content at the
            // bottom — the keyboard is JS-managed.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _view),
            ),
            if (_busy && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFFFFC94A),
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
