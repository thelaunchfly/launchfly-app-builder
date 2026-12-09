// Native screens built in the Launch Fly App Maker.
// The dashboard sends them inside /api/app-config as `screens`; when `screens.enabled` is true
// the app shows these screens instead of the website wrapper. Content updates need no new build.
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

Color _hex(dynamic v, Color fb) {
  if (v is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)) return fb;
  return Color(int.parse('FF${v.substring(1)}', radix: 16));
}

const _icons = <String, IconData>{
  'home': LucideIcons.home, 'cart': LucideIcons.shoppingCart, 'user': LucideIcons.user, 'heart': LucideIcons.heart,
  'search': LucideIcons.search, 'bell': LucideIcons.bell, 'clock': LucideIcons.clock, 'tag': LucideIcons.tag,
  'chat': LucideIcons.messageCircle, 'star': LucideIcons.star, 'settings': LucideIcons.settings, 'phone': LucideIcons.phone,
  'mail': LucideIcons.mail, 'globe': LucideIcons.globe,
};

class MakerScreen {
  MakerScreen(Map j)
      : id = '${j['id'] ?? ''}',
        title = '${j['title'] ?? ''}',
        icon = '${j['icon'] ?? 'home'}',
        url = '${j['url'] ?? ''}',
        v = '${j['v'] ?? ''}',
        blocks = ((j['blocks'] as List?) ?? []).whereType<Map>().toList();
  final String id, title, icon, url, v;
  final List<Map> blocks;
}

bool makerEnabled(Map raw) => (raw['screens'] is Map) && (raw['screens'] as Map)['enabled'] == true && ((raw['screens'] as Map)['screens'] as List?)?.isNotEmpty == true;

/// The whole app when App Maker screens are switched on.
class MakerShell extends StatefulWidget {
  const MakerShell({super.key, required this.raw, required this.primary, required this.siteUrl, required this.name});
  final Map raw;
  final Color primary;
  final String siteUrl, name;
  @override
  State<MakerShell> createState() => _MakerShellState();
}

class _MakerShellState extends State<MakerShell> {
  int tab = 0;
  List<MakerScreen> get screens => (((widget.raw['screens'] as Map)['screens'] as List?) ?? []).whereType<Map>().map(MakerScreen.new).toList();

  void go(BuildContext ctx, String link) {
    if (link.isEmpty) return;
    final all = screens;
    if (link.startsWith('screen:')) {
      final id = link.substring(7);
      final i = all.indexWhere((s) => s.id == id);
      if (i < 0) return;
      if (i < 5 && all.length >= 2) {
        setState(() => tab = i);
      } else {
        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => Scaffold(
              appBar: AppBar(title: Text(all[i].title), backgroundColor: widget.primary, foregroundColor: Colors.white),
              body: _view(all[i], ctx),
            )));
      }
      return;
    }
    if (link.startsWith('tel:') || link.startsWith('mailto:')) {
      launchUrl(Uri.parse(link));
      return;
    }
    final url = link.startsWith('/') ? _join(widget.siteUrl, link) : link;
    Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => WebPage(url: url, color: widget.primary)));
  }

  Widget _view(MakerScreen s, BuildContext ctx) => s.url.isNotEmpty
      ? HtmlScreen(key: ValueKey('${s.id}-${s.v}'), screen: s, primary: widget.primary, onLink: (l) => go(ctx, l))
      : ScreenView(screen: s, primary: widget.primary, onLink: (l) => go(ctx, l));

  static String _join(String base, String path) => base.replaceFirst(RegExp(r'/+$'), '') + path;

  @override
  Widget build(BuildContext context) {
    final all = screens;
    final tabs = all.take(5).toList();
    final i = tab.clamp(0, tabs.length - 1);
    final on = widget.primary.computeLuminance() > .5 ? Colors.black : Colors.white;
    final html = tabs[i].url.isNotEmpty;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      extendBody: true,
      // Builder screens draw their own header; block screens keep a simple title bar.
      appBar: html ? null : AppBar(title: Text(tabs[i].title, style: const TextStyle(fontWeight: FontWeight.w700)), backgroundColor: widget.primary, foregroundColor: on),
      body: SafeArea(top: html, bottom: false, child: IndexedStack(index: i, children: [for (final s in tabs) _view(s, context)])),
      bottomNavigationBar: tabs.length < 2 ? null : _PillBar(tabs: tabs, index: i, color: widget.primary, onTap: (n) => setState(() => tab = n)),
    );
  }
}

/// Floating pill tab bar: the active tab shows its name in the brand colour.
class _PillBar extends StatelessWidget {
  const _PillBar({required this.tabs, required this.index, required this.color, required this.onTap});
  final List<MakerScreen> tabs;
  final int index;
  final Color color;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final on = color.computeLuminance() > .5 ? Colors.black : Colors.white;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Container(
        height: 66,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(40),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Row(children: [
          for (var n = 0; n < tabs.length; n++)
            Expanded(
              flex: n == index ? 2 : 1,
              child: Semantics(
                button: true,
                selected: n == index,
                label: tabs[n].title,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(n),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(color: n == index ? color : Colors.transparent, borderRadius: BorderRadius.circular(30)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(_icons[tabs[n].icon] ?? LucideIcons.circle, size: 20, color: n == index ? on : Colors.white70),
                      if (n == index) ...[
                        const SizedBox(width: 6),
                        Flexible(child: Text(tabs[n].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on, fontWeight: FontWeight.w700, fontSize: 13))),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// One screen: its blocks, top to bottom.
class ScreenView extends StatelessWidget {
  const ScreenView({super.key, required this.screen, required this.primary, required this.onLink});
  final MakerScreen screen;
  final Color primary;
  final void Function(String) onLink;

  @override
  Widget build(BuildContext context) {
    if (screen.blocks.isEmpty) {
      return const Center(child: Text('This screen is empty', style: TextStyle(color: Colors.black45)));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [for (final b in screen.blocks) _styled(b, _block(context, b))],
    );
  }

  Map _p(Map b) => (b['props'] as Map?) ?? {};
  String _s(Map p, String k) => '${p[k] ?? ''}';

  /// Per-block style from the editor: background, text colour, alignment, padding and corner radius.
  Widget _styled(Map b, Widget child) {
    final st = (b['style'] as Map?) ?? {};
    if (st.isEmpty) return child;
    final pad = ((st['pad'] as num?) ?? 0).toDouble();
    final rad = ((st['radius'] as num?) ?? 0).toDouble();
    final bg = st['bg'] is String && '${st['bg']}'.isNotEmpty ? _hex(st['bg'], Colors.transparent) : null;
    final fg = st['color'] is String && '${st['color']}'.isNotEmpty ? _hex(st['color'], Colors.black) : null;
    Widget w = child;
    if (fg != null) w = DefaultTextStyle.merge(style: TextStyle(color: fg), child: IconTheme.merge(data: IconThemeData(color: fg), child: w));
    final al = {'center': Alignment.topCenter, 'right': Alignment.topRight}['${st['align']}'];
    if (al != null) w = Align(alignment: al, child: w);
    return Container(
      margin: rad > 0 ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6) : EdgeInsets.zero,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(rad)),
      clipBehavior: rad > 0 ? Clip.antiAlias : Clip.none,
      child: w,
    );
  }

  Widget _title(String t) => t.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)));

  Widget _btn(String label, String link, {bool outline = false, bool wide = false}) {
    final style = outline
        ? OutlinedButton.styleFrom(foregroundColor: primary, side: BorderSide(color: primary, width: 1.5), minimumSize: Size(wide ? double.infinity : 0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))
        : FilledButton.styleFrom(backgroundColor: primary, minimumSize: Size(wide ? double.infinity : 0, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)));
    final t = Text(label, style: const TextStyle(fontWeight: FontWeight.w600));
    return outline ? OutlinedButton(style: style, onPressed: () => onLink(link), child: t) : FilledButton(style: style, onPressed: () => onLink(link), child: t);
  }

  Widget _img(String url, {double? h, BoxFit fit = BoxFit.cover}) => Image.network(url, height: h, width: double.infinity, fit: fit,
      errorBuilder: (_, __, ___) => Container(height: h ?? 160, color: const Color(0xFFE5E7EB), child: const Icon(LucideIcons.image, color: Colors.black26)));

  Widget _block(BuildContext context, Map b) {
    final p = _p(b);
    switch ('${b['type']}') {
      case 'hero':
        final img = _s(p, 'image');
        return Container(
          constraints: const BoxConstraints(minHeight: 200),
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 28),
          decoration: BoxDecoration(
            color: const Color(0xFF1F2937),
            image: img.isEmpty ? null : DecorationImage(image: NetworkImage(img), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Colors.black45, BlendMode.darken)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_s(p, 'title'), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15)),
            if (_s(p, 'text').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_s(p, 'text'), style: const TextStyle(color: Colors.white70, fontSize: 15))),
            if (_s(p, 'button').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 18), child: _btn(_s(p, 'button'), _s(p, 'link'))),
          ]),
        );
      case 'text':
        return Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title(_s(p, 'title')),
          Text(_s(p, 'text'), style: const TextStyle(fontSize: 15, height: 1.5, color: Color(0xFF4B5563))),
        ]));
      case 'image':
        if (_s(p, 'image').isEmpty) return const SizedBox.shrink();
        return InkWell(
          onTap: _s(p, 'link').isEmpty ? null : () => onLink(_s(p, 'link')),
          child: Column(children: [
            _img(_s(p, 'image'), fit: BoxFit.fitWidth),
            if (_s(p, 'caption').isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(_s(p, 'caption'), style: const TextStyle(fontSize: 13, color: Colors.black54))),
          ]),
        );
      case 'button':
        return Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: _btn(_s(p, 'label'), _s(p, 'link'), outline: p['style'] == 'outline', wide: true));
      case 'products':
        // Live product data arrives in phase 3; until then the block opens the website's shop.
        return Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title(_s(p, 'title')),
          _btn('Browse products', '/shop', wide: true),
        ]));
      case 'gallery':
        final imgs = ((p['images'] as List?) ?? []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
        if (imgs.isEmpty) return const SizedBox.shrink();
        return Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title(_s(p, 'title')),
          GridView.count(crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              children: [for (final u in imgs) ClipRRect(borderRadius: BorderRadius.circular(8), child: _img(u))]),
        ]));
      case 'list':
        final items = ((p['items'] as List?) ?? []).whereType<Map>().toList();
        return Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title(_s(p, 'title')),
          Card(margin: EdgeInsets.zero, elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), child: Column(children: [
            for (final it in items)
              ListTile(
                title: Text('${it['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: '${it['text'] ?? ''}'.isEmpty ? null : Text('${it['text']}'),
                trailing: '${it['link'] ?? ''}'.isEmpty ? null : const Icon(LucideIcons.chevronRight, size: 18),
                onTap: '${it['link'] ?? ''}'.isEmpty ? null : () => onLink('${it['link']}'),
              ),
          ])),
        ]));
      case 'video':
        final u = _s(p, 'url');
        return Padding(padding: const EdgeInsets.all(16), child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: u.isEmpty ? null : () => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication),
          child: Container(height: 180, decoration: BoxDecoration(color: const Color(0xFF111827), borderRadius: BorderRadius.circular(14)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(LucideIcons.playCircle, color: Colors.white, size: 48),
                if (_s(p, 'caption').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_s(p, 'caption'), style: const TextStyle(color: Colors.white70))),
              ])),
        ));
      case 'contact':
        final rows = <(IconData, String, String)>[
          if (_s(p, 'phone').isNotEmpty) (LucideIcons.phone, 'Call', 'tel:${_s(p, 'phone').replaceAll(' ', '')}'),
          if (_s(p, 'whatsapp').isNotEmpty) (LucideIcons.messageCircle, 'WhatsApp', 'https://wa.me/${_s(p, 'whatsapp').replaceAll(RegExp(r'\D'), '')}'),
          if (_s(p, 'email').isNotEmpty) (LucideIcons.mail, 'Email', 'mailto:${_s(p, 'email')}'),
          if (_s(p, 'address').isNotEmpty) (LucideIcons.mapPin, 'Visit', 'https://maps.google.com/?q=${Uri.encodeComponent(_s(p, 'address'))}'),
        ];
        if (rows.isEmpty) return const SizedBox.shrink();
        return Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title(_s(p, 'title')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in rows)
              ActionChip(
                avatar: Icon(r.$1, size: 18, color: primary),
                label: Text(r.$2),
                backgroundColor: Colors.white,
                onPressed: () => r.$3.startsWith('https://') ? launchUrl(Uri.parse(r.$3), mode: LaunchMode.externalApplication) : launchUrl(Uri.parse(r.$3)),
              ),
          ]),
        ]));
      case 'web':
        final u = _s(p, 'url');
        if (u.isEmpty) return const SizedBox.shrink();
        return SizedBox(height: MediaQuery.of(context).size.height * .7, child: WebPage(url: u, color: primary, embedded: true));
      case 'spacer':
        return SizedBox(height: ((p['size'] as num?) ?? 24).toDouble());
    }
    return const SizedBox.shrink();
  }
}

/// A web page inside the app (links to the website, or a Web page block).
class WebPage extends StatefulWidget {
  const WebPage({super.key, required this.url, required this.color, this.embedded = false});
  final String url;
  final Color color;
  final bool embedded;
  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {
  late final WebViewController _c;
  int _p = 0;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onProgress: (v) => mounted ? setState(() => _p = v) : null))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final body = Stack(children: [
      WebViewWidget(controller: _c),
      if (_p < 100) LinearProgressIndicator(value: _p / 100, color: widget.color, backgroundColor: Colors.transparent, minHeight: 3),
    ]);
    if (widget.embedded) return body;
    final on = widget.color.computeLuminance() > .5 ? Colors.black : Colors.white;
    return Scaffold(appBar: AppBar(backgroundColor: widget.color, foregroundColor: on, toolbarHeight: 48), body: body);
  }
}

/// A screen designed in the website builder: HTML kept on the phone, so it opens instantly and offline.
class HtmlScreen extends StatefulWidget {
  const HtmlScreen({super.key, required this.screen, required this.primary, required this.onLink});
  final MakerScreen screen;
  final Color primary;
  final void Function(String) onLink;
  @override
  State<HtmlScreen> createState() => _HtmlScreenState();
}

class _HtmlScreenState extends State<HtmlScreen> {
  late final WebViewController _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) => mounted ? setState(() => _ready = true) : null,
        onNavigationRequest: (r) {
          final u = r.url;
          if (u.startsWith('data:') || u.startsWith('about:') || u == widget.screen.url) return NavigationDecision.navigate;
          final hash = u.indexOf('#screen-');
          if (hash >= 0) {
            widget.onLink('screen:${u.substring(hash + 8)}');
          } else if (u.startsWith('http') || u.startsWith('tel:') || u.startsWith('mailto:')) {
            widget.onLink(u);
          }
          return NavigationDecision.prevent;
        },
      ));
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'lfscr_${widget.screen.url}';
    final cached = prefs.getString(key);
    final base = widget.screen.url;
    if (cached != null && cached.startsWith('${widget.screen.v}|')) {
      _c.loadHtmlString(cached.substring(widget.screen.v.length + 1), baseUrl: base);
      return;
    }
    try {
      final res = await http.get(Uri.parse(base)).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        await prefs.setString(key, '${widget.screen.v}|${res.body}');
        _c.loadHtmlString(res.body, baseUrl: base);
        return;
      }
    } catch (_) {}
    // Offline with an older copy: show it rather than nothing.
    if (cached != null) {
      final nl = cached.indexOf('|');
      _c.loadHtmlString(cached.substring(nl + 1), baseUrl: base);
    } else {
      _c.loadRequest(Uri.parse(base));
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        WebViewWidget(controller: _c),
        if (!_ready) Center(child: CircularProgressIndicator(color: widget.primary, strokeWidth: 2.5)),
      ]);
}
