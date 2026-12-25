import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart' as sp;
import 'package:speech_to_text/speech_to_text.dart' as stt;

final ValueNotifier<ThemeMode> gThemeMode = ValueNotifier(ThemeMode.light);

void main() => runApp(const DaftariApp());

const kSYP = 'SYP';
const kUSD = 'USD';
const kTeal = Color(0xFF0F6E6E);
const kBrand = 'by samer kamel';

const kUsdWords = {'usd', 'us', 'dollar', 'dollars', 'دولار', 'دولارات', 'دولر', 'دولارز', 'امريكي', 'اميركي', 'امريكيه', 'اميركيه', 'اخضر', 'يواسدي', 'اسدي', 'يوزدي'};
const kUsdPhrases = ['يو اس دي', 'يواس دي', 'يو اسدي', 'يواسدي', 'يو اس تي', 'يو اس بي', 'يو از دي', 'يوز دي', 'اس دي', 'u s d', 'usd'];
const kSypWords = {'syp', 'syrian', 'lira', 'ليره', 'ليرا', 'ليرات', 'لير', 'سوري', 'سوريه', 'سوريا'};
const kSypPhrases = ['اس واي بي', 'ل س', 'syp', 'ليره سوريه', 'ليرا سوريه'];

const kIncWords = {
  'دخل', 'داخل', 'مدخول', 'مداخيل', 'ادخال', 'ادخلت',
  'قبض', 'قبضت', 'مقبوض', 'مقبوضات', 'قابض', 'اقبض',
  'دفعه', 'دفعات', 'دفعتين',
  'ايراد', 'ايرادات', 'وارد', 'واردات', 'توريد', 'ورد', 'وردني',
  'مبيع', 'مبيعات', 'بيع', 'بعت', 'بعته', 'مباع',
  'ربح', 'ربحت', 'ارباح', 'فايده', 'عموله', 'مكسب', 'مكاسب', 'كسبت',
  'استلمت', 'استلم', 'استلام', 'مستلم', 'مستلمات', 'تسلمت', 'تسلم',
  'وصل', 'وصلني', 'وصلت', 'وصلتني', 'اجاني', 'اجا', 'اجتني', 'جاني', 'جاء', 'جاءني', 'جبت', 'جاب', 'جابلي', 'اعطاني', 'عطاني', 'سلمني', 'سلموني',
  'ايداع', 'اودعت', 'مودع', 'اضافه', 'اضفت', 'اضيف', 'زودت', 'زياده', 'زايد', 'موجب', 'داين',
  'تحصيل', 'حصلت', 'محصل', 'جبايه', 'حواله', 'حوالات',
  'له', 'لنا', 'النا', 'استرداد', 'مرتجع', 'رجع', 'رجعلي', 'راجع', 'ردلي',
};

const kExpWords = {
  'مصروف', 'مصاريف', 'صرف', 'صرفت', 'منصرف', 'منصرفات', 'اصرف',
  'مدفوع', 'مدفوعات', 'دفع', 'دفعت', 'ادفع', 'دافع',
  'خرج', 'خارج', 'مخرج', 'اخراج', 'اخرجت', 'طلع', 'طلعت', 'صادر', 'صادرات',
  'شراء', 'شرا', 'شريت', 'اشتريت', 'مشتريات', 'مشتري',
  'سحب', 'سحبت', 'مسحوب', 'مسحوبات',
  'فاتوره', 'فواتير', 'اجار', 'ايجار', 'اجور', 'اجره', 'راتب', 'رواتب', 'معاش', 'معاشات', 'يوميه',
  'تسديد', 'سددت', 'سداد', 'وفيت', 'قسط', 'اقساط',
  'خصم', 'خصمت', 'مخصوم', 'نقص', 'نقصت', 'ناقص', 'تنزيل', 'نزلت', 'سالب', 'مدين', 'خساره', 'خساير',
  'عليه', 'علينا', 'مني', 'منا', 'تكلفه', 'تكاليف', 'كلف', 'كلفني', 'ثمن', 'حق',
  'ضريبه', 'ضرايب', 'صيانه', 'مواصلات', 'بنزين', 'مازوت', 'كهربا', 'كهرباء', 'مياه', 'انترنت', 'توصيل',
  'اعطيت', 'عطيت', 'سلمت', 'انفقت', 'انفاق', 'نفقه', 'نفقات',
};

const kWeakExpWords = {'بضاعه', 'شحن', 'نقل', 'غراض', 'اغراض', 'غرض', 'خبز', 'اكل', 'غداء', 'عشاء', 'فطور', 'قهوه', 'دخان'};

const kIncPhrases = [
  'سند قبض', 'دفعه من', 'دفعه وصلت', 'وصلت دفعه', 'اجتني دفعه',
  'قبض دفعه', 'استلام دفعه', 'استلمت دفعه', 'حواله وارده', 'تحويل وارد', 'راس مال', 'رصيد افتتاحي',
];

const kExpPhrases = [
  'سند صرف', 'دفعت له', 'دفع له', 'مدفوع ل', 'صرف ل',
  'تسديد دفعه', 'دفع دفعه', 'دفعت دفعه', 'سحب شخصي', 'مصاريف شخصيه', 'مصروف شخصي', 'شراء بضاعه', 'اجار محل', 'ايجار محل',
];

const kBaseStopWords = {
  'حساب', 'صندوق', 'شركه', 'مكتب', 'محل', 'فرع', 'افتح', 'انتقل', 'انتقال', 'حولني', 'انقلني', 'روح', 'فوت', 'ادخل',
  'سجل', 'اضف', 'حط', 'قيد', 'اكتب', 'علي', 'الي', 'في', 'من', 'عن', 'حولت', 'تحويل', 'تصريف', 'مبلغ', 'بقيمه', 'قيمه',
  'الف', 'الاف', 'الفين', 'مليون', 'مليونين', 'ملايين',
};

bool isStopWord(String w) {
  final st = stemAr(w);
  return kBaseStopWords.contains(w) ||
      kBaseStopWords.contains(st) ||
      kIncWords.contains(w) ||
      kIncWords.contains(st) ||
      kExpWords.contains(w) ||
      kExpWords.contains(st) ||
      kWeakExpWords.contains(w) ||
      kWeakExpWords.contains(st);
}

String cLabel(String c) => c == kUSD ? 'دولار (USD)' : 'ليرة سورية (SYP)';

double conv(double a, String from, String to, double rate) {
  if (from == to) return a;
  final r = rate > 0 ? rate : 150.0;
  return from == kUSD ? a * r : a / r;
}

String fmtN(double v) {
  final neg = v < 0;
  final rd = (v.abs() * 100).roundToDouble() / 100;
  final whole = (rd - rd.truncateToDouble()).abs() < 0.001;
  final parts = (whole ? rd.toStringAsFixed(0) : rd.toStringAsFixed(2)).split('.');
  final ip = parts[0].replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  final res = parts.length > 1 ? '$ip.${parts[1]}' : ip;
  return neg ? '-$res' : res;
}

String fmtS(double v, [String? c]) {
  final s = '${v > 0 ? '+' : ''}${fmtN(v)}';
  return (c == null || c.isEmpty) ? s : '$s $c';
}

String fmtD(DateTime d) => '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
String fmtDT(DateTime d) => '${fmtD(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll('\n', '<br/>');
String csvCell(String s) {
  final c = s.replaceAll('"', '""').replaceAll('\r', ' ').replaceAll('\n', ' ');
  return '"$c"';
}
String csvRow(List<String> cols) => cols.map(csvCell).join(',');

String normNum(String s) {
  const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  for (int i = 0; i < 10; i++) {
    s = s.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');
  }
  return s;
}

String normTxt(String s) => normNum(s)
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640\u200E\u200F\u061C\uFEFF]'), '')
    .replaceAll('\u00A0', ' ')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ٱ', 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ۀ', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll('ی', 'ي')
    .replaceAll('ئ', 'ي')
    .replaceAll('ک', 'ك')
    .replaceAll('ؤ', 'و')
    .toLowerCase();

String cleanMatch(String nt) => nt
    .replaceAll(r'$', ' usd ')
    .replaceAll('ل.س', ' ليره ')
    .replaceAllMapped(RegExp(r'([\u0600-\u06FF])([a-z0-9])'), (m) => '${m[1]} ${m[2]}')
    .replaceAllMapped(RegExp(r'([a-z0-9])([\u0600-\u06FF])'), (m) => '${m[1]} ${m[2]}')
    .replaceAllMapped(RegExp(r'([a-z])([0-9])'), (m) => '${m[1]} ${m[2]}')
    .replaceAllMapped(RegExp(r'([0-9])([a-z])'), (m) => '${m[1]} ${m[2]}')
    .replaceAll(RegExp(r'[،,:;.\-_!?؟/\\()\[\]{}"\x27+*=]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String stemAr(String w) {
  if (w.length <= 2) return w;
  for (final p in const ['وبال', 'ولل', 'بال', 'وال', 'فال', 'كال', 'لل', 'ال']) {
    if (w.startsWith(p) && w.length - p.length >= 2) return w.substring(p.length);
  }
  if ('بلوفك'.contains(w[0]) && w.length >= 4) return w.substring(1);
  return w;
}

int editDist(String a, String b) {
  if (a == b) return 0;
  final la = a.length, lb = b.length;
  if ((la - lb).abs() > 2) return 99;
  var prev = List<int>.generate(lb + 1, (j) => j);
  for (int i = 1; i <= la; i++) {
    final curr = List<int>.filled(lb + 1, 0);
    curr[0] = i;
    final ca = a.codeUnitAt(i - 1);
    for (int j = 1; j <= lb; j++) {
      final cost = ca == b.codeUnitAt(j - 1) ? 0 : 1;
      int m = prev[j] + 1;
      if (curr[j - 1] + 1 < m) m = curr[j - 1] + 1;
      if (prev[j - 1] + cost < m) m = prev[j - 1] + cost;
      curr[j] = m;
    }
    prev = curr;
  }
  return prev[lb];
}

int wordScore(String bw, String sw) {
  if (bw == sw) return 1200;
  final sb = stemAr(bw), ss = stemAr(sw);
  if (sb == ss && sb.length >= 2) return 1150;
  if (sb.length >= 4 && ss.length >= 4) {
    final d = editDist(sb, ss);
    if (d == 1) return 900;
    if (sb.length >= 6 && ss.length >= 6 && d == 2) return 750;
    if ((sb.startsWith(ss) || ss.startsWith(sb)) && (sb.length < ss.length ? sb.length : ss.length) >= 4) {
      return 800;
    }
  }
  return 0;
}

bool isCurrToken(String t) {
  final st = stemAr(t);
  return kUsdWords.contains(t) ||
      kUsdWords.contains(st) ||
      kSypWords.contains(t) ||
      kSypWords.contains(st) ||
      const {'يو', 'اس', 'دي', 'واي', 'بي', 'تي', 'ل', 'س', 'u', 's', 'd'}.contains(t);
}

(String?, int) detectCurrPos(String clean, List<String> tokens) {
  int bestPos = 999999;
  String? bestCurr;
  final padded = ' $clean ';
  for (final p in kUsdPhrases) {
    final idx = padded.indexOf(' $p ');
    if (idx != -1 && idx < bestPos) {
      bestPos = idx;
      bestCurr = kUSD;
    }
  }
  for (final p in kSypPhrases) {
    final idx = padded.indexOf(' $p ');
    if (idx != -1 && idx < bestPos) {
      bestPos = idx;
      bestCurr = kSYP;
    }
  }
  for (final t in tokens) {
    final st = stemAr(t);
    final pos = clean.indexOf(t);
    if (kUsdWords.contains(t) || kUsdWords.contains(st)) {
      if (pos != -1 && pos < bestPos) {
        bestPos = pos;
        bestCurr = kUSD;
      }
    } else if (kSypWords.contains(t) || kSypWords.contains(st)) {
      if (pos != -1 && pos < bestPos) {
        bestPos = pos;
        bestCurr = kSYP;
      }
    }
  }
  return (bestCurr, bestPos);
}

bool hasAccountPrefixNearCurr(List<String> tokens, String curr) {
  final words = curr == kUSD ? kUsdWords : kSypWords;
  final phrases = curr == kUSD ? kUsdPhrases : kSypPhrases;
  for (int i = 0; i < tokens.length; i++) {
    final t = tokens[i], st = stemAr(t);
    if (t == 'حساب' || t == 'صندوق' || st == 'حساب' || st == 'صندوق') {
      final end = (i + 4) < tokens.length ? (i + 4) : tokens.length;
      final win = tokens.sublist(i + 1, end);
      final joined = win.join(' ');
      if (win.any((w) => words.contains(w) || words.contains(stemAr(w)))) return true;
      if (phrases.any((p) => joined.contains(p))) return true;
    }
  }
  return false;
}

double? extractAmount(String raw) {
  var t = normNum(raw.trim());
  while (true) {
    final nt = t.replaceAllMapped(RegExp(r'(\d)[,،](\d{3})(?!\d)'), (m) => '${m[1]}${m[2]}');
    if (nt == t) break;
    t = nt;
  }
  final m = RegExp(r'\d+(\.\d+)?').firstMatch(t);
  if (m != null) {
    var val = double.tryParse(m.group(0)!) ?? 0;
    if (val <= 0) return null;
    final after = normTxt(t.substring(m.end)).trim();
    if (RegExp(r'^(الف|الاف)(\s|$)').hasMatch(after)) {
      val *= 1000;
    } else if (RegExp(r'^(مليون|ملايين)(\s|$)').hasMatch(after)) {
      val *= 1000000;
    }
    return val;
  }
  final toks = cleanMatch(normTxt(t)).split(' ');
  if (toks.contains('الفين')) return 2000.0;
  if (toks.contains('مليونين')) return 2000000.0;
  if (toks.contains('الف')) return 1000.0;
  if (toks.contains('مليون')) return 1000000.0;
  return null;
}

class BoxMatch {
  final int index;
  final Set<int> tokens;
  BoxMatch(this.index, this.tokens);
}

class TxClass {
  final bool isIncome;
  final int incScore, expScore;
  TxClass(this.isIncome, this.incScore, this.expScore);
}

TxClass classifyTx(String clean, List<String> tokens, Set<int> boxTokens) {
  int inc = 0, exp = 0;
  final padded = ' $clean ';
  for (final p in kIncPhrases) {
    if (padded.contains(' $p ')) inc += 4;
  }
  for (final p in kExpPhrases) {
    if (padded.contains(' $p ')) exp += 4;
  }
  for (int ti = 0; ti < tokens.length; ti++) {
    if (boxTokens.contains(ti)) continue;
    final w = tokens[ti], st = stemAr(w);
    if (kExpWords.contains(w) || kExpWords.contains(st)) {
      exp += 2;
    } else if (kIncWords.contains(w) || kIncWords.contains(st)) {
      inc += 2;
    } else if (kWeakExpWords.contains(w) || kWeakExpWords.contains(st)) {
      exp += 1;
    }
  }
  return TxClass(inc > exp, inc, exp);
}

InputDecoration fieldDec(String label, {String? hint, String? pre, String? suf}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: pre,
      suffixText: suf,
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );

class PulsingMicButton extends StatefulWidget {
  final bool listening;
  final VoidCallback onPressed;
  const PulsingMicButton({super.key, required this.listening, required this.onPressed});
  @override
  State<PulsingMicButton> createState() => _PulsingMicButtonState();
}

class _PulsingMicButtonState extends State<PulsingMicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _ac;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    if (widget.listening) _ac.repeat();
  }

  @override
  void didUpdateWidget(covariant PulsingMicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.listening && !oldWidget.listening) {
      _ac.repeat();
    } else if (!widget.listening && oldWidget.listening) {
      _ac.stop();
      _ac.reset();
    }
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  Widget _ring(double phase) {
    final t = (_ac.value + phase) % 1.0;
    final size = 42.0 + (t * 28.0);
    final opacity = (1.0 - t) * 0.6;
    final fillA = (opacity * 0.35 * 255).round().clamp(0, 255);
    final borderA = (opacity * 255).round().clamp(0, 255);
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.fromARGB(fillA, 229, 57, 53),
          border: Border.all(color: Color.fromARGB(borderA, 229, 57, 53), width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      height: 50,
      child: AnimatedBuilder(
        animation: _ac,
        builder: (_, child) {
          final pulse = widget.listening ? 1.0 + 0.08 * (1.0 - ((_ac.value * 2 - 1.0).abs())) : 1.0;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (widget.listening) ...[
                _ring(0.0),
                _ring(0.5),
              ],
              Transform.scale(scale: pulse, child: child),
            ],
          );
        },
        child: IconButton.filled(
          style: IconButton.styleFrom(
            backgroundColor: widget.listening ? const Color(0xFFD64545) : kTeal,
            foregroundColor: Colors.white,
          ),
          onPressed: widget.onPressed,
          icon: Icon(widget.listening ? Icons.stop : Icons.mic),
        ),
      ),
    );
  }
}

class AnimatedPulseNumber extends StatefulWidget {
  final double value;
  final String Function(double) formatter;
  final TextStyle style;
  final bool pulseOnChange;
  const AnimatedPulseNumber({
    super.key,
    required this.value,
    required this.formatter,
    required this.style,
    this.pulseOnChange = true,
  });
  @override
  State<AnimatedPulseNumber> createState() => _AnimatedPulseNumberState();
}

class _AnimatedPulseNumberState extends State<AnimatedPulseNumber> with SingleTickerProviderStateMixin {
  late double _oldVal;
  late final AnimationController _pulseAc;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _oldVal = widget.value;
    _pulseAc = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.07).chain(CurveTween(curve: Curves.easeOut)), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.07, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 60),
    ]).animate(_pulseAc);
  }

  @override
  void didUpdateWidget(covariant AnimatedPulseNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.value - widget.value).abs() > 0.0001) {
      _oldVal = oldWidget.value;
      if (widget.pulseOnChange) _pulseAc.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _pulseAc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabStyle = widget.style.copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);
    return ScaleTransition(
      scale: _scaleAnim,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: _oldVal, end: widget.value),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text(widget.formatter(v), style: tabStyle),
      ),
    );
  }
}

class DaftariApp extends StatelessWidget {
  const DaftariApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: gThemeMode,
        builder: (_, mode, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'دفتري للمحاسبة',
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFF4F6F9),
            colorScheme: ColorScheme.fromSeed(seedColor: kTeal, brightness: Brightness.light),
            appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF4F6F9), surfaceTintColor: Colors.transparent, elevation: 0),
            inputDecorationTheme: const InputDecorationTheme(fillColor: Color(0xFFF4F6F9)),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF0E141B),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1AA69A),
              brightness: Brightness.dark,
              surface: const Color(0xFF18222D),
            ),
            appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF0E141B), surfaceTintColor: Colors.transparent, elevation: 0),
            cardColor: const Color(0xFF18222D),
            bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Color(0xFF18222D)),
            inputDecorationTheme: const InputDecorationTheme(fillColor: Color(0xFF233040)),
          ),
          builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const HomePage(),
        ),
      );
}

class TxItem {
  final String id, title;
  final double amount;
  final bool isIncome, isTransfer;
  final DateTime date;
  final String? transferGroupId, peerBoxName;
  String? note, receiptPath;

  TxItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.date,
    this.isTransfer = false,
    this.transferGroupId,
    this.peerBoxName,
    this.note,
    this.receiptPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'isIncome': isIncome,
        'date': date.toIso8601String(),
        'isTransfer': isTransfer,
        'transferGroupId': transferGroupId,
        'peerBoxName': peerBoxName,
        'note': note,
        'receiptPath': receiptPath,
      };

  factory TxItem.fromJson(Map<String, dynamic> j) => TxItem(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        title: (j['title'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0.0,
        isIncome: j['isIncome'] == true,
        date: DateTime.tryParse((j['date'] ?? '').toString()) ?? DateTime.now(),
        isTransfer: j['isTransfer'] == true,
        transferGroupId: j['transferGroupId']?.toString(),
        peerBoxName: j['peerBoxName']?.toString(),
        note: j['note']?.toString(),
        receiptPath: j['receiptPath']?.toString(),
      );
}

class CashBox {
  String name, currency;
  final List<TxItem> items;

  CashBox({required this.name, String currency = kSYP, List<TxItem>? items})
      : currency = currency == kUSD ? kUSD : kSYP,
        items = items ?? [];

  double get totalIncome => items.where((e) => e.isIncome && !e.isTransfer).fold(0.0, (s, e) => s + e.amount);
  double get totalExpense => items.where((e) => !e.isIncome && !e.isTransfer).fold(0.0, (s, e) => s + e.amount);
  double get balance => items.fold(0.0, (s, e) => s + (e.isIncome ? e.amount : -e.amount));

  Map<String, dynamic> toJson() => {'name': name, 'currency': currency, 'items': items.map((e) => e.toJson()).toList()};

  factory CashBox.fromJson(Map<String, dynamic> j) => CashBox(
        name: (j['name'] ?? 'حساب').toString(),
        currency: (j['currency'] ?? kSYP).toString().toUpperCase() == kUSD ? kUSD : kSYP,
        items: ((j['items'] as List?) ?? []).whereType().map((e) => TxItem.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
}

class Snap {
  final String id, label, baseCurrency;
  final DateTime date;
  final double usdToSypRate, totalBalance, totalIncome, totalExpense;

  Snap({
    required this.id,
    required this.date,
    required this.label,
    required this.baseCurrency,
    required this.usdToSypRate,
    required this.totalBalance,
    required this.totalIncome,
    required this.totalExpense,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'label': label,
        'baseCurrency': baseCurrency,
        'usdToSypRate': usdToSypRate,
        'totalBalance': totalBalance,
        'totalIncome': totalIncome,
        'totalExpense': totalExpense,
      };

  factory Snap.fromJson(Map<String, dynamic> j) {
    final r = (j['usdToSypRate'] as num?)?.toDouble() ?? 150.0;
    return Snap(
      id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
      date: DateTime.tryParse((j['date'] ?? '').toString()) ?? DateTime.now(),
      label: (j['label'] ?? '').toString(),
      baseCurrency: (j['baseCurrency'] ?? kSYP).toString().toUpperCase() == kUSD ? kUSD : kSYP,
      usdToSypRate: r > 0 ? r : 150.0,
      totalBalance: (j['totalBalance'] as num?)?.toDouble() ?? 0.0,
      totalIncome: (j['totalIncome'] as num?)?.toDouble() ?? 0.0,
      totalExpense: (j['totalExpense'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BoxEntry {
  final CashBox box;
  final TxItem item;
  BoxEntry(this.box, this.item);
}

String statementHtml({
  required bool isPool,
  required String title,
  required String period,
  required String curr,
  required double rate,
  required double inc,
  required double exp,
  required double net,
  required double actual,
  required List<CashBox> boxes,
  required List<BoxEntry> entries,
  required Set<String> internalIds,
  required bool withRecs,
}) {
  final bBuf = StringBuffer();
  if (isPool && boxes.isNotEmpty) {
    bBuf.writeln('<h3>ملخص الحسابات (${cLabel(curr)})</h3><table><thead><tr><th>الحساب</th><th>الدخل</th><th>المصاريف</th><th>الرصيد</th></tr></thead><tbody>');
    for (final b in boxes) {
      final col = b.balance < 0 ? '#C53030' : '#1B8A5A';
      bBuf.writeln('<tr><td><b>${esc(b.name)}</b></td><td><span dir="ltr">${fmtN(b.totalIncome)} ${b.currency}</span></td><td><span dir="ltr">${fmtN(b.totalExpense)} ${b.currency}</span></td><td style="color:$col;font-weight:bold;"><span dir="ltr">${fmtS(b.balance, b.currency)}</span></td></tr>');
    }
    bBuf.writeln('</tbody></table>');
  }
  final rBuf = StringBuffer();
  final recBuf = StringBuffer();
  int recN = 0;
  if (entries.isEmpty) {
    rBuf.writeln('<tr><td colspan="${isPool ? 7 : 6}" style="text-align:center;padding:16px;">لا توجد عمليات</td></tr>');
  } else {
    for (int i = 0; i < entries.length; i++) {
      final b = entries[i].box, it = entries[i].item;
      final isInternal = isPool && it.isTransfer && it.transferGroupId != null && internalIds.contains(it.transferGroupId);
      final type = isInternal ? 'تحويل داخلي' : (it.isTransfer ? (it.isIncome ? 'تحويل وارد' : 'تحويل صادر') : (it.isIncome ? 'دخل' : 'مصروف'));
      final col = it.isTransfer ? '#2B6CB0' : (it.isIncome ? '#1B8A5A' : '#C53030');
      final amtTxt = isInternal ? '${fmtN(it.amount)} ${b.currency}' : '${it.isIncome ? '+' : '-'}${fmtN(it.amount)} ${b.currency}';
      final desc = (isInternal && it.peerBoxName != null) ? 'تحويل: ${b.name} ← ${it.peerBoxName}' : it.title;
      final notes = <String>[];
      if ((it.note ?? '').trim().isNotEmpty) notes.add(esc(it.note!.trim()));
      final hasR = it.receiptPath != null && File(it.receiptPath!).existsSync();
      if (hasR) notes.add('✓ إيصال');
      if (withRecs && hasR && recN < 12) {
        try {
          final f = File(it.receiptPath!);
          if (f.lengthSync() <= 2500000) {
            final mime = it.receiptPath!.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
            recN++;
            recBuf.writeln('<div class="rec"><b>#${i + 1} ${esc(desc)}</b> (<span dir="ltr">$amtTxt</span>)<br/><img src="data:$mime;base64,${base64Encode(f.readAsBytesSync())}"/></div>');
          }
        } catch (_) {}
      }
      rBuf.writeln('<tr><td>${i + 1}</td><td><span dir="ltr">${fmtDT(it.date)}</span></td><td><b>${esc(desc)}</b></td>${isPool ? '<td>${esc(b.name)}</td>' : ''}<td style="color:$col;font-weight:bold;">$type</td><td style="color:$col;font-weight:bold;"><span dir="ltr">$amtTxt</span></td><td>${notes.isEmpty ? '—' : notes.join('<br/>')}</td></tr>');
    }
  }
  return '<!DOCTYPE html><html dir="rtl" lang="ar"><head><meta charset="UTF-8"/><style>@page{size:A4;margin:12mm;}*{box-sizing:border-box;-webkit-print-color-adjust:exact;print-color-adjust:exact;}body{font-family:Tahoma,Arial,sans-serif;direction:rtl;color:#1A2530;font-size:11.5px;margin:0;}.hdr{background:#0F6E6E;color:#fff;padding:14px 16px;border-radius:10px;margin-bottom:12px;display:flex;justify-content:space-between;}.kpis{display:flex;gap:8px;margin-bottom:12px;}.kpi{flex:1;background:#F8FAFC;border:1px solid #CBD5E1;border-radius:8px;padding:8px;}h3{color:#0B4F54;border-right:4px solid #0F6E6E;padding-right:8px;}table{width:100%;border-collapse:collapse;margin-bottom:12px;font-size:11px;}th{background:#0F6E6E;color:#fff;padding:6px;text-align:right;border:1px solid #0F6E6E;}td{padding:6px;border:1px solid #CBD5E1;vertical-align:top;}.rec{border:1px solid #CBD5E1;border-radius:8px;padding:8px;margin-bottom:8px;page-break-inside:avoid;}.rec img{max-width:100%;max-height:220px;margin-top:4px;}.ftr{margin-top:16px;text-align:center;color:#64748B;font-size:10.5px;border-top:1px solid #E2E8F0;padding-top:8px;}</style></head><body>'
      '<div class="hdr"><div><div style="font-size:18px;font-weight:bold;">دفتري — كشف حساب</div><div>${esc(title)}</div><div style="font-size:11px;">العملة: ${cLabel(curr)}</div></div><div style="text-align:left;font-size:11px;"><div>${fmtDT(DateTime.now())}</div><div>الفترة: ${esc(period)}</div><div>1 USD = ${fmtN(rate)} SYP</div></div></div>'
      '<div class="kpis"><div class="kpi"><small>الدخل</small><br/><b style="color:#1B8A5A;" dir="ltr">${fmtN(inc)} $curr</b></div><div class="kpi"><small>المصاريف</small><br/><b style="color:#C53030;" dir="ltr">${fmtN(exp)} $curr</b></div><div class="kpi"><small>صافي الفترة</small><br/><b dir="ltr">${fmtS(net, curr)}</b></div><div class="kpi"><small>الرصيد الحالي</small><br/><b dir="ltr">${fmtS(actual, curr)}</b></div></div>'
      '$bBuf<h3>العمليات (${entries.length})</h3><table><thead><tr><th>#</th><th>التاريخ</th><th>البيان</th>${isPool ? '<th>الحساب</th>' : ''}<th>النوع</th><th>المبلغ</th><th>ملاحظات</th></tr></thead><tbody>$rBuf</tbody></table>${recN > 0 ? '<h3>الإيصالات ($recN)</h3>$recBuf' : ''}<div class="ftr">دفتري للمحاسبة • <span dir="ltr">$kBrand</span></div></body></html>';
}

String statementCsv({
  required bool isPool,
  required String title,
  required String period,
  required String curr,
  required double rate,
  required double inc,
  required double exp,
  required double net,
  required double actual,
  required List<CashBox> boxes,
  required List<BoxEntry> entries,
  required Set<String> internalIds,
}) {
  final sb = StringBuffer();
  sb.writeln(csvRow(['دفتري للمحاسبة ($kBrand)', title]));
  sb.writeln(csvRow(['الفترة', period, 'العملة', curr, 'سعر الصرف', '1 USD = ${fmtN(rate)} SYP', 'تاريخ التصدير', fmtDT(DateTime.now())]));
  sb.writeln('');
  sb.writeln(csvRow(['ملخص الفترة', 'الدخل', 'المصاريف', 'صافي الفترة', 'الرصيد الحالي']));
  sb.writeln(csvRow([curr, inc.toStringAsFixed(2), exp.toStringAsFixed(2), net.toStringAsFixed(2), actual.toStringAsFixed(2)]));
  if (isPool && boxes.isNotEmpty) {
    sb.writeln('');
    sb.writeln(csvRow(['ملخص الحسابات', 'العملة', 'الدخل', 'المصاريف', 'الرصيد']));
    for (final b in boxes) {
      sb.writeln(csvRow([b.name, b.currency, b.totalIncome.toStringAsFixed(2), b.totalExpense.toStringAsFixed(2), b.balance.toStringAsFixed(2)]));
    }
  }
  sb.writeln('');
  sb.writeln(csvRow(['#', 'التاريخ والوقت', 'الحساب', 'العملة', 'النوع', 'البيان', 'الدخل', 'المصروف', 'التحويل', 'الملاحظات']));
  for (int i = 0; i < entries.length; i++) {
    final b = entries[i].box, it = entries[i].item;
    final isInternal = isPool && it.isTransfer && it.transferGroupId != null && internalIds.contains(it.transferGroupId);
    final type = isInternal ? 'تحويل داخلي' : (it.isTransfer ? (it.isIncome ? 'تحويل وارد' : 'تحويل صادر') : (it.isIncome ? 'دخل' : 'مصروف'));
    final desc = (isInternal && it.peerBoxName != null) ? 'تحويل: ${b.name} ← ${it.peerBoxName}' : it.title;
    final incCol = (!it.isTransfer && it.isIncome) ? it.amount.toStringAsFixed(2) : '';
    final expCol = (!it.isTransfer && !it.isIncome) ? it.amount.toStringAsFixed(2) : '';
    final trCol = it.isTransfer ? '${it.isIncome ? '+' : '-'}${it.amount.toStringAsFixed(2)}' : '';
    sb.writeln(csvRow([
      '${i + 1}',
      fmtDT(it.date),
      b.name,
      b.currency,
      type,
      desc,
      incCol,
      expCol,
      trCol,
      (it.note ?? '').trim(),
    ]));
  }
  return sb.toString();
}

String compareHtml(List<Snap> snaps, String curr) {
  final rows = StringBuffer();
  for (int i = 0; i < snaps.length; i++) {
    final s = snaps[i], v = s.totalBalance;
    final prev = i + 1 < snaps.length ? snaps[i + 1].totalBalance : null;
    final diff = prev != null ? v - prev : null;
    final diffTxt = diff == null ? '—' : '<span dir="ltr">${fmtS(diff, curr)}</span>';
    rows.writeln('<tr><td>${i + 1}</td><td><span dir="ltr">${fmtD(s.date)}</span></td><td>${s.label.isEmpty ? '—' : esc(s.label)}</td><td><span dir="ltr">1\$ = ${fmtN(s.usdToSypRate)}</span></td><td style="font-weight:bold;color:${v < 0 ? '#C53030' : '#1B8A5A'};"><span dir="ltr">${fmtS(v, curr)}</span></td><td>$diffTxt</td></tr>');
  }
  return '<!DOCTYPE html><html dir="rtl" lang="ar"><head><meta charset="UTF-8"/><style>@page{size:A4;margin:12mm;}body{font-family:Tahoma,Arial,sans-serif;direction:rtl;font-size:11.5px;}table{width:100%;border-collapse:collapse;}th{background:#0F6E6E;color:#fff;padding:6px;text-align:right;}td{padding:6px;border:1px solid #CBD5E1;}</style></head><body><h2>دفتري — مقارنة الأرصدة (${cLabel(curr)})</h2><table><thead><tr><th>#</th><th>التاريخ</th><th>البيان</th><th>الصرف</th><th>المحصلة</th><th>الفرق</th></tr></thead><tbody>$rows</tbody></table><p style="text-align:center;color:#64748B;font-size:10.5px;">دفتري • <span dir="ltr">$kBrand</span></p></body></html>';
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _widgetCh = MethodChannel('daftari/widget');
  final _ctrl = TextEditingController();
  final _speech = stt.SpeechToText();
  final _picker = ImagePicker();
  final _auth = LocalAuthentication();
  final _chipKeys = <int, GlobalKey>{};

  double _rate = 150.0;
  final List<CashBox> _boxes = [CashBox(name: 'حساب الدولار', currency: kUSD), CashBox(name: 'حساب الليرة', currency: kSYP)];
  final List<Snap> _snaps = [];

  int _boxIdx = -1, _filter = 0;
  bool _listening = false, _handledSpeech = false, _pendingVoice = false, _loading = true, _useBio = true, _locked = false, _bioOk = false, _noAutoLock = false, _hasLocal = false, _isDark = false;
  String? _pin, _recWord, _lastBk;
  String _typedPin = '', _pinErr = '';
  DateTime? _pausedAt;

  bool get _isMasterUsd => _boxIdx == -1;
  bool get _isMasterSyp => _boxIdx == -2;
  bool get _isMaster => _boxIdx < 0 || _boxIdx >= _boxes.length;
  CashBox? get _curBox => (_boxIdx >= 0 && _boxIdx < _boxes.length) ? _boxes[_boxIdx] : null;
  String get _activeCurr => _curBox?.currency ?? (_isMasterSyp ? kSYP : kUSD);

  List<CashBox> _boxesByCurr(String c) => _boxes.where((b) => b.currency == c).toList();
  double _incByCurr(String c) => _boxesByCurr(c).fold(0.0, (s, b) => s + b.totalIncome);
  double _expByCurr(String c) => _boxesByCurr(c).fold(0.0, (s, b) => s + b.totalExpense);
  double _balByCurr(String c) => _boxesByCurr(c).fold(0.0, (s, b) => s + b.balance);

  GlobalKey _boxKey(int idx) => _chipKeys.putIfAbsent(idx, () => GlobalKey());

  void _toggleTheme() {
    setState(() => _isDark = !_isDark);
    gThemeMode.value = _isDark ? ThemeMode.dark : ThemeMode.light;
    _saveSec();
  }

  void _scrollToBox(int idx) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _chipKeys[idx]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          alignment: 0.5,
        );
      }
    });
  }

  Future<void> _syncHomeWidget() async {
    try {
      await _widgetCh.invokeMethod('updateWidget', {
        'balance': fmtS(_balByCurr(kUSD), kUSD),
        'equiv': fmtS(_balByCurr(kSYP), kSYP),
        'rate': '1\$ = ${fmtN(_rate)} ل.س',
        'isNeg': _balByCurr(kUSD) < 0,
      });
    } catch (_) {}
  }

  Future<void> _pinHomeWidget() async {
    await _syncHomeWidget();
    try {
      final ok = await _widgetCh.invokeMethod<bool>('pinWidget') ?? false;
      if (!ok) {
        _snack('اضغط مطولاً على الشاشة الرئيسية ← التطبيقات المصغرة (Widgets) ← دفتري صوتي');
      }
    } catch (_) {
      _snack('اضغط مطولاً على الشاشة الرئيسية ← التطبيقات المصغرة (Widgets) ← دفتري صوتي');
    }
  }

  void _startVoiceFromWidget() {
    Future.delayed(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      if (_locked) {
        _pendingVoice = true;
      } else if (!_listening) {
        _toggleMic();
      }
    });
  }

  void _checkPendingVoice() {
    if (_pendingVoice && !_locked) {
      _pendingVoice = false;
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted && !_locked && !_listening) _toggleMic();
      });
    }
  }

  Set<String> _internalTransferIds(List<CashBox> pool) {
    final outIds = <String>{};
    final inIds = <String>{};
    for (final b in pool) {
      for (final it in b.items) {
        if (it.isTransfer && it.transferGroupId != null) {
          if (it.isIncome) {
            inIds.add(it.transferGroupId!);
          } else {
            outIds.add(it.transferGroupId!);
          }
        }
      }
    }
    return outIds.intersection(inIds);
  }

  List<BoxEntry> _poolEntries(String curr) {
    final pool = _boxesByCurr(curr);
    final internalIds = _internalTransferIds(pool);
    final res = <BoxEntry>[];
    for (final b in pool) {
      for (final it in b.items) {
        if (it.isTransfer && it.isIncome && it.transferGroupId != null && internalIds.contains(it.transferGroupId!)) continue;
        res.add(BoxEntry(b, it));
      }
    }
    res.sort((a, b) => b.item.date.compareTo(a.item.date));
    return res;
  }

  List<BoxEntry> _currentEntries() {
    final box = _curBox;
    if (box != null) {
      return box.items.map((it) => BoxEntry(box, it)).toList();
    }
    return _poolEntries(_isMasterSyp ? kSYP : kUSD);
  }

  List<BoxEntry> get _filtered {
    final all = _currentEntries();
    if (_filter == 1) return all.where((e) => e.item.isIncome && !e.item.isTransfer).toList();
    if (_filter == 2) return all.where((e) => !e.item.isIncome && !e.item.isTransfer).toList();
    if (_filter == 3) return all.where((e) => e.item.isTransfer).toList();
    return all;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _widgetCh.setMethodCallHandler((call) async {
      if (call.method == 'triggerVoice') _startVoiceFromWidget();
    });
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if ((_pin ?? '').isEmpty) return;
    if (st == AppLifecycleState.paused && !_noAutoLock) _pausedAt = DateTime.now();
    if (st == AppLifecycleState.resumed) {
      if (!_noAutoLock && _pausedAt != null && DateTime.now().difference(_pausedAt!).inSeconds >= 90) {
        setState(() {
          _locked = true;
          _typedPin = '';
          _pinErr = '';
        });
      }
      _pausedAt = null;
    }
  }

  Future<File> _appFile(String name) async => File('${(await getApplicationDocumentsDirectory()).path}/$name');

  Future<void> _init() async {
    await _loadData();
    await _loadSec();
    try {
      final bio = await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      final loc = await (await _appFile('daftari_local_restore.json')).exists();
      if (mounted) {
        setState(() {
          _bioOk = bio;
          _hasLocal = loc;
          _loading = false;
        });
      }
      await _syncHomeWidget();
      final launchAct = await _widgetCh.invokeMethod<String>('consumeLaunchAction');
      if (launchAct == 'voice') {
        _startVoiceFromWidget();
      }
      if (_locked && _useBio && bio) {
        Future.delayed(const Duration(milliseconds: 300), _bioUnlock);
      } else {
        _scrollToBox(_boxIdx);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
      _syncHomeWidget();
    }
  }

  Future<void> _loadSec() async {
    try {
      final f = await _appFile('daftari_security.json');
      if (!await f.exists()) return;
      final d = jsonDecode(await f.readAsString());
      if (d is Map<String, dynamic>) {
        final p = d['pinCode']?.toString();
        _pin = (p != null && p.isNotEmpty) ? p : null;
        _recWord = d['recoveryWord']?.toString();
        _useBio = d['useBiometrics'] != false;
        _lastBk = d['lastBackupDate']?.toString();
        _isDark = d['darkMode'] == true;
        gThemeMode.value = _isDark ? ThemeMode.dark : ThemeMode.light;
        _locked = _pin != null;
      }
    } catch (_) {}
  }

  Future<void> _saveSec() async {
    try {
      final f = await _appFile('daftari_security.json');
      await f.writeAsString(jsonEncode({
        'pinCode': _pin,
        'recoveryWord': _recWord,
        'useBiometrics': _useBio,
        'lastBackupDate': _lastBk,
        'darkMode': _isDark,
      }));
    } catch (_) {}
  }

  Future<void> _loadData() async {
    try {
      final f = await _appFile('daftari_data.json');
      if (!await f.exists()) return;
      final d = jsonDecode(await f.readAsString());
      if (d is Map<String, dynamic>) {
        final ver = (d['dataVersion'] as num?)?.toInt() ?? 1;
        final r = (d['usdToSypRate'] as num?)?.toDouble() ?? 150.0;
        final hasBoxesKey = d.containsKey('boxes') && d['boxes'] is List;
        final lb = ((d['boxes'] as List?) ?? []).whereType().map((e) => CashBox.fromJson(Map<String, dynamic>.from(e))).toList();
        final ls = ((d['snapshots'] as List?) ?? []).whereType().map((e) => Snap.fromJson(Map<String, dynamic>.from(e))).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        int idx = (d['selectedBoxIndex'] as num?)?.toInt() ?? -1;
        if (mounted) {
          setState(() {
            _rate = (ver >= 6 && r > 0) ? r : 150.0;
            if (hasBoxesKey) {
              _boxes
                ..clear()
                ..addAll(lb);
            }
            _snaps
              ..clear()
              ..addAll(ls);
            if (idx < -2 || idx >= _boxes.length) idx = -1;
            _boxIdx = idx;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveData() async {
    try {
      final f = await _appFile('daftari_data.json');
      await f.writeAsString(jsonEncode({
        'dataVersion': 7,
        'baseCurrency': _isMasterSyp ? kSYP : kUSD,
        'usdToSypRate': _rate,
        'selectedBoxIndex': _boxIdx,
        'boxes': _boxes.map((b) => b.toJson()).toList(),
        'snapshots': _snaps.map((s) => s.toJson()).toList(),
      }));
    } catch (_) {}
    _syncHomeWidget();
  }

  void _snack(String msg, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, content: Text(msg), action: action));
  }

  void _showWait(String msg) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [const CircularProgressIndicator(), const SizedBox(height: 12), Text(msg)]),
          ),
        ),
      ),
    );
  }

  Future<void> _bioUnlock() async {
    if (!_locked) return;
    try {
      _noAutoLock = true;
      final ok = await _auth.authenticate(localizedReason: 'فتح تطبيق دفتري', options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true));
      _noAutoLock = false;
      if (ok && mounted) {
        setState(() {
          _locked = false;
          _typedPin = '';
          _pinErr = '';
        });
        _checkPendingVoice();
      }
    } catch (_) {
      _noAutoLock = false;
      if (mounted) setState(() => _pinErr = 'أدخل الرمز السري للفتح');
    }
  }

  void _pinTap(String d) {
    if (_typedPin.length >= 4) return;
    final nxt = _typedPin + d;
    setState(() {
      _typedPin = nxt;
      _pinErr = '';
    });
    if (nxt.length == 4) {
      if (nxt == _pin) {
        setState(() {
          _locked = false;
          _typedPin = '';
        });
        _checkPendingVoice();
      } else {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted) {
            setState(() {
              _typedPin = '';
              _pinErr = 'الرمز غير صحيح';
            });
          }
        });
      }
    }
  }

  Future<void> _forgotPin() async {
    if ((_recWord ?? '').trim().isEmpty) return;
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استرداد الدخول'),
        content: TextField(controller: c, autofocus: true, decoration: fieldDec('كلمة الاسترداد')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (c.text.trim().toLowerCase() == _recWord!.trim().toLowerCase()) {
                setState(() {
                  _pin = null;
                  _locked = false;
                  _typedPin = '';
                });
                _saveSec();
                Navigator.pop(ctx);
                _snack('تم إلغاء القفل بنجاح');
                _checkPendingVoice();
              } else {
                Navigator.pop(ctx);
                setState(() => _pinErr = 'كلمة الاسترداد غير مطابقة');
              }
            },
            child: const Text('تحقق'),
          ),
        ],
      ),
    );
  }

  Future _buildBackup() async {
    final recs = <String, String>{};
    for (final b in _boxes) {
      for (final it in b.items) {
        final p = it.receiptPath;
        if (p != null && p.isNotEmpty) {
          final f = File(p);
          final name = p.split('/').last;
          if (!recs.containsKey(name) && await f.exists()) {
            try {
              if (await f.length() <= 4000000) recs[name] = base64Encode(await f.readAsBytes());
            } catch (_) {}
          }
        }
      }
    }
    return {
      'app': 'daftari',
      'createdAt': DateTime.now().toIso8601String(),
      'dataVersion': 7,
      'baseCurrency': _isMasterSyp ? kSYP : kUSD,
      'usdToSypRate': _rate,
      'selectedBoxIndex': _boxIdx,
      'boxes': _boxes.map((b) => b.toJson()).toList(),
      'snapshots': _snaps.map((s) => s.toJson()).toList(),
      'receiptImages': recs,
    };
  }

  Future<void> _applyBackup(Map<String, dynamic> d) async {
    final rDir = Directory('${(await getApplicationDocumentsDirectory()).path}/receipts');
    if (!await rDir.exists()) await rDir.create(recursive: true);
    if (d['receiptImages'] is Map) {
      for (final e in (d['receiptImages'] as Map).entries) {
        try {
          await File('${rDir.path}/${e.key.toString().split('/').last}').writeAsBytes(base64Decode(e.value.toString()));
        } catch (_) {}
      }
    }
    final lb = ((d['boxes'] as List?) ?? []).whereType().map((e) => CashBox.fromJson(Map<String, dynamic>.from(e))).toList();
    for (final b in lb) {
      for (final it in b.items) {
        if ((it.receiptPath ?? '').isNotEmpty) {
          final c = '${rDir.path}/${it.receiptPath!.split('/').last}';
          if (File(c).existsSync()) it.receiptPath = c;
        }
      }
    }
    final ls = ((d['snapshots'] as List?) ?? []).whereType().map((e) => Snap.fromJson(Map<String, dynamic>.from(e))).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final r = (d['usdToSypRate'] as num?)?.toDouble() ?? 150.0;
    int idx = (d['selectedBoxIndex'] as num?)?.toInt() ?? -1;
    if (idx < -2 || idx >= lb.length) idx = -1;
    setState(() {
      _rate = r > 0 ? r : 150.0;
      _boxes
        ..clear()
        ..addAll(lb);
      _snaps
        ..clear()
        ..addAll(ls);
      _boxIdx = idx;
      _filter = 0;
    });
    await _saveData();
    _scrollToBox(_boxIdx);
  }

  Future<void> _exportBackup() async {
    _showWait('جاري حزم النسخة الاحتياطية...');
    bool open = true;
    try {
      final payload = await _buildBackup();
      final n = DateTime.now();
      final out = File('${(await getTemporaryDirectory()).path}/daftari_backup_${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}.json');
      await out.writeAsString(jsonEncode(payload));
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        open = false;
      }
      setState(() => _lastBk = fmtDT(n));
      await _saveSec();
      _noAutoLock = true;
      await sp.Share.shareXFiles([sp.XFile(out.path)], subject: 'نسخة احتياطية - دفتري');
      _noAutoLock = false;
    } catch (e) {
      _noAutoLock = false;
      if (open && mounted) Navigator.of(context, rootNavigator: true).pop();
      _snack('تعذّر التصدير: $e');
    }
  }

  Future<void> _saveLocal({bool silent = false}) async {
    try {
      final f = await _appFile('daftari_local_restore.json');
      await f.writeAsString(jsonEncode(await _buildBackup()));
      if (mounted) {
        setState(() {
          _hasLocal = true;
          _lastBk = fmtDT(DateTime.now());
        });
      }
      await _saveSec();
      if (!silent) _snack('تم حفظ نقطة استعادة محلية');
    } catch (_) {
      if (!silent) _snack('تعذّر الحفظ المحلي');
    }
  }

  Future<void> _confirmRestore(Map<String, dynamic> d, String src) async {
    final bl = (d['boxes'] as List?) ?? [];
    int tx = 0;
    for (final b in bl.whereType()) {
      tx += ((b['items'] as List?) ?? []).length;
    }
    final rc = d['receiptImages'] is Map ? (d['receiptImages'] as Map).length : 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الاستعادة'),
        content: Text('المصدر: $src\n• الحسابات: ${bl.length}\n• العمليات: $tx\n• الإيصالات: $rc\n\nسيتم حفظ بياناتك الحالية محلياً قبل الاستبدال.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('استعادة')),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _saveLocal(silent: true);
      await _applyBackup(d);
      _snack('تمت الاستعادة بنجاح');
    }
  }

  Future<void> _importBackup() async {
    try {
      _noAutoLock = true;
      final fs.XFile? picked = await fs.openFile();
      _noAutoLock = false;
      if (picked == null || !mounted) return;
      final d = jsonDecode(await picked.readAsString());
      if (d is! Map<String, dynamic> || d['boxes'] is! List) {
        _snack('الملف غير صالح لدفتري');
        return;
      }
      await _confirmRestore(d, picked.name);
    } catch (_) {
      _noAutoLock = false;
      _snack('تعذّر قراءة ملف النسخة الاحتياطية');
    }
  }

  Future<void> _pinDialog() async {
    final pC = TextEditingController(text: _pin ?? '');
    final rC = TextEditingController(text: _recWord ?? '');
    bool bio = _useBio;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, st) => AlertDialog(
          title: const Text('القفل السري والبصمة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: pC, maxLength: 4, keyboardType: TextInputType.number, decoration: fieldDec('الرمز السري (4 أرقام)', hint: '1234')),
              const SizedBox(height: 8),
              TextField(controller: rC, decoration: fieldDec('كلمة استرداد احتياطية', hint: 'دمشق')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('الفتح بالبصمة', style: TextStyle(fontSize: 13)), value: bio, onChanged: (v) => st(() => bio = v)),
            ],
          ),
          actions: [
            if (_pin != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _pin = null;
                    _locked = false;
                  });
                  _saveSec();
                  Navigator.pop(ctx);
                  _snack('تم إيقاف القفل');
                },
                child: const Text('إيقاف', style: TextStyle(color: Colors.red)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final clean = normNum(pC.text.trim());
                if (!RegExp(r'^\d{4}$').hasMatch(clean)) {
                  _snack('أدخل 4 أرقام بالضبط');
                  return;
                }
                setState(() {
                  _pin = clean;
                  _recWord = rC.text.trim();
                  _useBio = bio;
                });
                _saveSec();
                Navigator.pop(ctx);
                _snack('تم تفعيل القفل بنجاح');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _securitySheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الحماية والنسخ الاحتياطي', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              if (_lastBk != null) Text('آخر نسخة: $_lastBk', style: const TextStyle(fontSize: 12, color: kTeal)),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.cloud_upload, color: kTeal),
                title: const Text('تصدير ومشاركة نسخة شاملة (مع الإيصالات)'),
                onTap: () {
                  Navigator.pop(sCtx);
                  _exportBackup();
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder_open, color: Color(0xFF2B6CB0)),
                title: const Text('استعادة نسخة احتياطية من ملف'),
                onTap: () {
                  Navigator.pop(sCtx);
                  _importBackup();
                },
              ),
              ListTile(
                leading: const Icon(Icons.save, color: Color(0xFF1B8A5A)),
                title: const Text('حفظ نقطة استعادة محلية فورية'),
                trailing: _hasLocal
                    ? TextButton(
                        onPressed: () async {
                          Navigator.pop(sCtx);
                          final f = await _appFile('daftari_local_restore.json');
                          if (await f.exists()) {
                            final d = jsonDecode(await f.readAsString());
                            if (d is Map<String, dynamic>) await _confirmRestore(d, 'النقطة المحلية');
                          }
                        },
                        child: const Text('استرجاع'),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(sCtx);
                  _saveLocal();
                },
              ),
              const Divider(),
              ListTile(
                leading: Icon(_pin != null ? Icons.lock : Icons.lock_open, color: _pin != null ? const Color(0xFF1B8A5A) : Colors.orange),
                title: Text(_pin != null ? 'تعديل أو إيقاف القفل السري' : 'تفعيل القفل بالرمز والبصمة'),
                onTap: () {
                  Navigator.pop(sCtx);
                  _pinDialog();
                },
              ),
              if (_pin != null)
                ListTile(
                  leading: const Icon(Icons.lock, color: Colors.red),
                  title: const Text('قفل التطبيق الآن'),
                  onTap: () {
                    Navigator.pop(sCtx);
                    setState(() {
                      _locked = true;
                      _typedPin = '';
                      _pinErr = '';
                    });
                  },
                ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'دفتري • $kBrand',
                  style: TextStyle(fontSize: 11, color: _isDark ? Colors.white38 : Colors.black38),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _runPdf(String html, String prefix, String title, bool share) async {
    _showWait('جاري تجهيز ملف PDF...');
    bool open = true;
    try {
      _noAutoLock = true;
      final Uint8List bytes = await Printing.convertHtml(format: PdfPageFormat.a4, html: html);
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        open = false;
      }
      final n = DateTime.now();
      final fn = '${prefix}_${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}.pdf';
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: fn);
      } else {
        await Printing.layoutPdf(name: title, format: PdfPageFormat.a4, onLayout: (_) async => bytes);
      }
      _noAutoLock = false;
    } catch (e) {
      _noAutoLock = false;
      if (open && mounted) Navigator.of(context, rootNavigator: true).pop();
      _snack('تعذّر إنشاء PDF: $e');
    }
  }

  Future<void> _runExcelCsv(String csv, String prefix, String title) async {
    _showWait('جاري تجهيز ملف Excel...');
    bool open = true;
    try {
      final n = DateTime.now();
      final fn = '${prefix}_${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}.csv';
      final out = File('${(await getTemporaryDirectory()).path}/$fn');
      await out.writeAsBytes(utf8.encode('\uFEFF$csv'));
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        open = false;
      }
      _noAutoLock = true;
      await sp.Share.shareXFiles([sp.XFile(out.path)], subject: title, text: '$title — $kBrand');
      _noAutoLock = false;
    } catch (e) {
      _noAutoLock = false;
      if (open && mounted) Navigator.of(context, rootNavigator: true).pop();
      _snack('تعذّر تصدير ملف إكسل: $e');
    }
  }

  Future<void> _voucherDialog(CashBox b, TxItem it) async {
    final vKey = GlobalKey();
    final isTr = it.isTransfer;
    final isInc = it.isIncome;
    final vTitle = isTr ? 'سند تحويل' : (isInc ? 'سند قبض' : 'سند صرف');
    final grad = isTr
        ? const [Color(0xFF1A4B7C), Color(0xFF2B6CB0)]
        : (isInc ? const [Color(0xFF0B5E42), Color(0xFF1B8A5A)] : const [Color(0xFF8B1E24), Color(0xFFC53030)]);
    final tint = isTr ? const Color(0xFFEBF5FF) : (isInc ? const Color(0xFFEAF7F0) : const Color(0xFFFDF0F0));
    final accent = grad.last;
    final digits = it.id.replaceAll(RegExp(r'[^0-9]'), '');
    final refNo = digits.length >= 6 ? digits.substring(digits.length - 6) : digits.padLeft(6, '0');
    bool busy = false;

    Widget rowItem(String lbl, String val) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 68, child: Text(lbl, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600))),
            Expanded(child: Text(val, style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.bold))),
          ]),
        );

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, st) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  key: vKey,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          decoration: BoxDecoration(gradient: LinearGradient(colors: grad, begin: Alignment.topRight, end: Alignment.bottomLeft)),
                          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(vTitle, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              const Text('تطبيق دفتري للمحاسبة', style: TextStyle(color: Colors.white70, fontSize: 11)),
                            ]),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                                child: Text('#$refNo', textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(height: 4),
                              Text(fmtDT(it.date), textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
                            ]),
                          ]),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                              decoration: BoxDecoration(
                                color: tint,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: accent.withAlpha(65)),
                              ),
                              child: Column(children: [
                                Text('المبلغ', style: TextStyle(fontSize: 11.5, color: accent, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: FittedBox(
                                    child: Text(
                                      '${isInc ? '+' : '-'}${fmtN(it.amount)} ${b.currency}',
                                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: accent, fontFeatures: const [ui.FontFeature.tabularFigures()]),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(cLabel(b.currency), style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                              ]),
                            ),
                            const SizedBox(height: 14),
                            rowItem('الحساب:', '${b.name} (${b.currency})'),
                            const Divider(height: 12, color: Color(0xFFE2E8F0)),
                            rowItem('البيان:', it.title),
                            if ((it.note ?? '').trim().isNotEmpty) ...[
                              const Divider(height: 12, color: Color(0xFFE2E8F0)),
                              rowItem('ملاحظة:', it.note!.trim()),
                            ],
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.only(top: 10),
                              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
                              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.verified, size: 15, color: accent),
                                  const SizedBox(width: 4),
                                  const Text('سند معتمد', style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
                                ]),
                                const Text(kBrand, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F6E6E), letterSpacing: 0.4)),
                              ]),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1D9E52), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
                      onPressed: busy
                          ? null
                          : () async {
                              st(() => busy = true);
                              try {
                                await Future.delayed(const Duration(milliseconds: 60));
                                final boundary = vKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                                if (boundary == null) throw Exception('تعذّر تجهيز السند');
                                final image = await boundary.toImage(pixelRatio: 3.0);
                                final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
                                if (byteData == null) throw Exception('تعذّر تحويل الصورة');
                                final out = File('${(await getTemporaryDirectory()).path}/daftari_sanad_$refNo.png');
                                await out.writeAsBytes(byteData.buffer.asUint8List());
                                if (ctx.mounted) Navigator.pop(ctx);
                                _noAutoLock = true;
                                await sp.Share.shareXFiles(
                                  [sp.XFile(out.path)],
                                  text: '$vTitle • ${fmtN(it.amount)} ${b.currency} • ${it.title}\n$kBrand',
                                );
                                _noAutoLock = false;
                              } catch (e) {
                                _noAutoLock = false;
                                st(() => busy = false);
                                _snack('تعذّر مشاركة السند: $e');
                              }
                            },
                      icon: busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.share, size: 18),
                      label: Text(busy ? 'جاري التجهيز...' : 'إرسال للواتساب'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 18)),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إغلاق'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _currSwitch(String sel, ValueChanged<String> onChg) {
    final unselBg = _isDark ? const Color(0xFF233040) : const Color(0xFFF4F6F9);
    final unselTxt = _isDark ? Colors.white70 : Colors.black87;
    Widget b(String c, String t) => Expanded(
          child: InkWell(
            onTap: () => onChg(c),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: sel == c ? kTeal : unselBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: sel == c ? Colors.white : unselTxt))),
            ),
          ),
        );
    return Row(children: [b(kUSD, 'دولار (USD)'), const SizedBox(width: 8), b(kSYP, 'ليرة سورية (SYP)')]);
  }

  Future<void> _rateDialog() async {
    final cur = _curBox;
    String boxSel = cur?.currency ?? kUSD;
    final rC = TextEditingController(text: fmtN(_rate).replaceAll(',', ''));
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, st) => AlertDialog(
          title: const Text('سعر الصرف (للتحويلات)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: rC, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: fieldDec('سعر الدولار بالليرة', pre: '1\$ = ', suf: 'ل.س')),
              if (cur != null) ...[
                const SizedBox(height: 12),
                Text('عملة "${cur.name}":', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                _currSwitch(boxSel, (v) => st(() => boxSel = v)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final r = double.tryParse(normNum(rC.text.trim().replaceAll(',', '')));
                if (r == null || r <= 0) return;
                setState(() {
                  _rate = r;
                  if (cur != null) cur.currency = boxSel;
                });
                _saveData();
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _boxDialog({CashBox? edit}) async {
    final nC = TextEditingController(text: edit?.name ?? '');
    String curr = edit?.currency ?? (_isMasterSyp ? kSYP : kUSD);
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, st) => AlertDialog(
          title: Text(edit == null ? 'إضافة صفحة حساب جديد' : 'تعديل صفحة الحساب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nC, autofocus: true, decoration: fieldDec('اسم الحساب')),
              const SizedBox(height: 12),
              _currSwitch(curr, (v) => st(() => curr = v)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final n = nC.text.trim();
                if (n.isEmpty) return;
                setState(() {
                  if (edit == null) {
                    _boxes.add(CashBox(name: n, currency: curr));
                    _boxIdx = _boxes.length - 1;
                    _filter = 0;
                  } else {
                    edit.name = n;
                    edit.currency = curr;
                  }
                });
                _saveData();
                _scrollToBox(_boxIdx);
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteBox(int idx) async {
    if (idx < 0 || idx >= _boxes.length) return;
    final target = _boxes[idx];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف صفحة الحساب'),
        content: Text('هل تريد حذف حساب "${target.name}" (${target.currency}) نهائياً؟\n\nسيتم حذف جميع العمليات المسجّلة بداخله (${target.items.length} عملية).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD64545)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      final fallbackMaster = target.currency == kSYP ? -2 : -1;
      setState(() {
        _boxes.removeAt(idx);
        if (_boxIdx == idx) {
          _boxIdx = fallbackMaster;
        } else if (_boxIdx > idx) {
          _boxIdx--;
        }
        _filter = 0;
      });
      await _saveData();
      _scrollToBox(_boxIdx);
      _snack('تم حذف حساب "${target.name}"');
    }
  }

  Future<void> _boxOptionsSheet(int idx) async {
    if (idx < 0 || idx >= _boxes.length) return;
    final b = _boxes[idx];
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('${b.name} (${b.currency})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(Icons.edit, color: kTeal),
              title: const Text('تعديل اسم وعملة الحساب'),
              onTap: () {
                Navigator.pop(sCtx);
                _boxDialog(edit: b);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text('حذف صفحة الحساب', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(sCtx);
                _confirmDeleteBox(idx);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _transferDialog({double? initAmt, String? initNote}) async {
    if (_boxes.length < 2) {
      _snack('تحتاج لحسابين على الأقل لإجراء تحويل');
      return;
    }
    int fIdx = _isMaster ? 0 : _boxIdx.clamp(0, _boxes.length - 1);
    int tIdx = fIdx == 0 ? 1 : 0;
    final aC = TextEditingController(text: initAmt != null ? fmtN(initAmt).replaceAll(',', '') : '');
    final rC = TextEditingController(text: fmtN(_rate).replaceAll(',', ''));
    final nC = TextEditingController(text: initNote ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, st) {
          final fb = _boxes[fIdx], tb = _boxes[tIdx];
          final amt = double.tryParse(normNum(aC.text.trim().replaceAll(',', ''))) ?? 0;
          final r = double.tryParse(normNum(rC.text.trim().replaceAll(',', ''))) ?? _rate;
          final outAmt = conv(amt, fb.currency, tb.currency, r);
          DropdownButton<int> dd(int val, ValueChanged<int> chg) => DropdownButton<int>(
                value: val,
                isExpanded: true,
                items: List.generate(_boxes.length, (i) => DropdownMenuItem(value: i, child: Text('${_boxes[i].name} (${_boxes[i].currency})'))),
                onChanged: (v) {
                  if (v != null) chg(v);
                },
              );
          return AlertDialog(
            title: const Text('تحويل بين الحسابات'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  dd(fIdx, (v) => st(() {
                        if (v == tIdx) tIdx = fIdx;
                        fIdx = v;
                      })),
                  dd(tIdx, (v) => st(() {
                        if (v == fIdx) fIdx = tIdx;
                        tIdx = v;
                      })),
                  const SizedBox(height: 8),
                  TextField(controller: aC, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => st(() {}), decoration: fieldDec('المبلغ (${fb.currency})')),
                  if (fb.currency != tb.currency) ...[
                    const SizedBox(height: 8),
                    TextField(controller: rC, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => st(() {}), decoration: fieldDec('سعر الصرف (1\$ = كم ل.س)')),
                    if (amt > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('المعادل: ${fmtN(outAmt)} ${tb.currency}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4299E1)))),
                  ],
                  const SizedBox(height: 8),
                  TextField(controller: nC, decoration: fieldDec('ملاحظة (اختياري)')),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                onPressed: () {
                  if (amt <= 0 || r <= 0) return;
                  final now = DateTime.now(), gid = 'tr_${now.microsecondsSinceEpoch}';
                  final note = [if (nC.text.trim().isNotEmpty) nC.text.trim(), if (fb.currency != tb.currency) '1\$=${fmtN(r)}'].join(' • ');
                  setState(() {
                    _rate = r;
                    fb.items.insert(0, TxItem(id: '${gid}_o', title: 'تحويل إلى ${tb.name}', amount: amt, isIncome: false, date: now, isTransfer: true, transferGroupId: gid, peerBoxName: tb.name, note: note.isEmpty ? null : note));
                    tb.items.insert(0, TxItem(id: '${gid}_i', title: 'تحويل من ${fb.name}', amount: outAmt, isIncome: true, date: now, isTransfer: true, transferGroupId: gid, peerBoxName: fb.name, note: note.isEmpty ? null : note));
                    _ctrl.clear();
                  });
                  _saveData();
                  Navigator.pop(ctx);
                  _snack('تم التحويل بنجاح');
                },
                child: const Text('تأكيد'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _exportSheet() async {
    final cur = _curBox;
    int scope = cur != null ? 0 : (_isMasterSyp ? 2 : 1);
    bool withRecs = false;
    int period = 0;
    DateTime cStart = DateTime.now().subtract(const Duration(days: 30)), cEnd = DateTime.now();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sCtx) => StatefulBuilder(
        builder: (bCtx, st) {
          void go(String kind) {
            Navigator.pop(sCtx);
            final now = DateTime.now();
            DateTime? s, e;
            String pLbl = 'كل الأوقات';
            if (period == 1) {
              s = DateTime(now.year, now.month, now.day);
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLbl = 'اليوم';
            } else if (period == 2) {
              s = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLbl = 'آخر 7 أيام';
            } else if (period == 3) {
              s = DateTime(now.year, now.month, 1);
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLbl = 'هذا الشهر';
            } else if (period == 4) {
              s = DateTime(cStart.year, cStart.month, cStart.day);
              e = DateTime(cEnd.year, cEnd.month, cEnd.day, 23, 59, 59);
              pLbl = '${fmtD(s)} - ${fmtD(e)}';
            }

            final isPool = scope != 0 || cur == null;
            final curr = !isPool ? cur!.currency : (scope == 2 ? kSYP : kUSD);
            final poolBoxes = !isPool ? [cur!] : _boxesByCurr(curr);
            final internalIds = isPool ? _internalTransferIds(poolBoxes) : <String>{};
            var list = !isPool ? cur!.items.map((it) => BoxEntry(cur, it)).toList() : _poolEntries(curr);
            if (s != null && e != null) {
              list = list.where((x) => !x.item.date.isBefore(s!) && !x.item.date.isAfter(e!)).toList();
            }

            double inc = 0, exp = 0, net = 0;
            for (final x in list) {
              final v = x.item.amount;
              if (x.item.isTransfer) {
                final isInt = isPool && x.item.transferGroupId != null && internalIds.contains(x.item.transferGroupId);
                if (!isInt) net += x.item.isIncome ? v : -v;
              } else if (x.item.isIncome) {
                inc += v;
                net += v;
              } else {
                exp += v;
                net -= v;
              }
            }
            final act = !isPool ? cur!.balance : _balByCurr(curr);
            final ttl = !isPool ? 'كشف حساب: ${cur!.name}' : (curr == kUSD ? 'الصفحة الرئيسية — حسابات الدولار (USD)' : 'الصفحة الرئيسية — حسابات السوري (SYP)');
            if (kind == 'excel') {
              _runExcelCsv(
                statementCsv(isPool: isPool, title: ttl, period: pLbl, curr: curr, rate: _rate, inc: inc, exp: exp, net: net, actual: act, boxes: poolBoxes, entries: list, internalIds: internalIds),
                'daftari_excel_$curr',
                ttl,
              );
            } else {
              _runPdf(
                statementHtml(isPool: isPool, title: ttl, period: pLbl, curr: curr, rate: _rate, inc: inc, exp: exp, net: net, actual: act, boxes: poolBoxes, entries: list, internalIds: internalIds, withRecs: withRecs),
                'daftari_$curr',
                ttl,
                kind == 'pdf_share',
              );
            }
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تصدير كشف حساب (PDF / Excel)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  const Text('نطاق الكشف:', style: TextStyle(fontSize: 12)),
                  Wrap(spacing: 6, children: [
                    if (cur != null) ChoiceChip(label: Text('${cur.name} (${cur.currency})'), selected: scope == 0, onSelected: (_) => st(() => scope = 0)),
                    ChoiceChip(label: const Text('كل حسابات الدولار (USD)'), selected: scope == 1, onSelected: (_) => st(() => scope = 1)),
                    ChoiceChip(label: const Text('كل حسابات السوري (SYP)'), selected: scope == 2, onSelected: (_) => st(() => scope = 2)),
                  ]),
                  const SizedBox(height: 8),
                  const Text('الفترة:', style: TextStyle(fontSize: 12)),
                  Wrap(spacing: 6, children: [
                    for (final p in [(0, 'الكل'), (1, 'اليوم'), (2, '7 أيام'), (3, 'الشهر'), (4, 'مخصص')])
                      ChoiceChip(label: Text(p.$2), selected: period == p.$1, onSelected: (_) => st(() => period = p.$1)),
                  ]),
                  if (period == 4)
                    Row(children: [
                      TextButton(
                          onPressed: () async {
                            final d = await showDatePicker(context: bCtx, initialDate: cStart, firstDate: DateTime(2020), lastDate: DateTime(2100));
                            if (d != null) st(() => cStart = d);
                          },
                          child: Text('من: ${fmtD(cStart)}')),
                      TextButton(
                          onPressed: () async {
                            final d = await showDatePicker(context: bCtx, initialDate: cEnd, firstDate: DateTime(2020), lastDate: DateTime(2100));
                            if (d != null) st(() => cEnd = d);
                          },
                          child: Text('إلى: ${fmtD(cEnd)}')),
                    ]),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('تضمين صور الإيصالات (PDF)', style: TextStyle(fontSize: 13)), value: withRecs, onChanged: (v) => st(() => withRecs = v)),
                  Row(children: [
                    Expanded(child: FilledButton.icon(onPressed: () => go('pdf_share'), icon: const Icon(Icons.picture_as_pdf, size: 18), label: const Text('مشاركة PDF'))),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () => go('pdf_print'), icon: const Icon(Icons.print, size: 18), label: const Text('معاينة / حفظ'))),
                  ]),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1D6F42), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 11)),
                      onPressed: () => go('excel'),
                      icon: const Icon(Icons.table_chart, size: 18),
                      label: const Text('تصدير ملف إكسل (Excel CSV)'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  BoxMatch? _findBoxMatch(String clean, List<String> tokens) {
    if (clean.isEmpty || tokens.isEmpty) return null;

    final (spokenCurr, currPos) = detectCurrPos(clean, tokens);
    final padded = ' $clean ';

    for (final mp in const ['صفحه سوري', 'الصفحه سوري', 'صفحه السوري', 'سوري رييسي', 'السوري الرييسي', 'صفحه الليره']) {
      if (padded.contains(' $mp ')) return BoxMatch(-2, <int>{});
    }
    for (final mp in const ['صفحه دولار', 'الصفحه دولار', 'صفحه الدولار']) {
      if (padded.contains(' $mp ')) return BoxMatch(-1, <int>{});
    }
    if (tokens.any((w) => const {'الرييسي', 'رييسي', 'الرييسيه', 'رييسيه'}.contains(w))) {
      return BoxMatch(spokenCurr == kSYP ? -2 : -1, <int>{});
    }

    int numIdx = 999999;
    for (int i = 0; i < tokens.length; i++) {
      if (RegExp(r'^\d+$').hasMatch(tokens[i])) {
        numIdx = i;
        break;
      }
    }

    final curCurr = _curBox?.currency;
    int? bestIdx;
    int bestScore = -999999;
    Set<int> bestTokens = <int>{};

    for (int i = 0; i < _boxes.length; i++) {
      final b = _boxes[i];
      final bClean = cleanMatch(normTxt(b.name));
      if (bClean.isEmpty) continue;
      final bTokens = bClean.split(' ');
      final contentWords = <String>[];
      for (final w in bTokens) {
        final st = stemAr(w);
        if (st.length >= 2 && !isStopWord(w) && !isCurrToken(w) && !RegExp(r'^\d+$').hasMatch(w)) {
          contentWords.add(w);
        }
      }

      if (contentWords.isEmpty) {
        if (spokenCurr == b.currency) {
          final explicit = hasAccountPrefixNearCurr(tokens, b.currency);
          int currTokIdx = 999999;
          final set = b.currency == kUSD ? kUsdWords : kSypWords;
          for (int ti = 0; ti < tokens.length; ti++) {
            if (set.contains(tokens[ti]) || set.contains(stemAr(tokens[ti]))) {
              currTokIdx = ti;
              break;
            }
          }
          bool beforeNum = true;
          if (numIdx < 999999) {
            final firstNumPos = clean.indexOf(tokens[numIdx]);
            beforeNum = currPos < firstNumPos;
          }
          int? score;
          if (explicit) {
            score = 2600;
          } else if (numIdx == 999999 || _isMaster || currTokIdx < numIdx || beforeNum || (curCurr != null && b.currency != curCurr)) {
            score = 500;
          }
          if (score != null && score > bestScore) {
            bestScore = score;
            bestIdx = i;
            bestTokens = <int>{};
          }
        }
        continue;
      }

      int totalW = 0;
      int matchedW = 0;
      final matchedToks = <int>{};

      for (final bw in contentWords) {
        int bestW = 0;
        int bestTi = -1;
        for (int ti = 0; ti < tokens.length; ti++) {
          final sw = tokens[ti];
          if (RegExp(r'^\d+$').hasMatch(sw)) continue;
          if (isStopWord(sw) || isCurrToken(sw)) continue;
          final sc = wordScore(bw, sw);
          if (sc > bestW) {
            bestW = sc;
            bestTi = ti;
          }
        }
        if (bestW > 0) {
          matchedW++;
          totalW += bestW;
          matchedToks.add(bestTi);
        }
      }

      if (matchedW == 0) continue;

      final cov = ((matchedW / contentWords.length) * 600).round();
      int score = 1500 + totalW + cov;
      if (spokenCurr != null) {
        score += b.currency == spokenCurr ? 1500 : -1500;
      }

      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
        bestTokens = matchedToks;
      }
    }

    if (bestIdx == null) return null;
    return BoxMatch(bestIdx, bestTokens);
  }

  Future<void> _process(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final activeFilter = _filter;
    final nt = normTxt(trimmed);
    final clean = cleanMatch(nt);
    final tokens = clean.isEmpty ? <String>[] : clean.split(' ');
    final match = _findBoxMatch(clean, tokens);
    final matchedIdx = match?.index;
    final matchedToks = match?.tokens ?? <int>{};
    final amt = extractAmount(trimmed);

    if (matchedIdx != null) {
      setState(() {
        _boxIdx = matchedIdx;
        if (amt == null || amt <= 0) _filter = 0;
      });
      _saveData();
      _scrollToBox(matchedIdx);
    }

    if (amt == null || amt <= 0) {
      if (matchedIdx != null) {
        setState(() => _ctrl.clear());
        final name = matchedIdx == -1
            ? 'رئيسي دولار (USD)'
            : (matchedIdx == -2 ? 'رئيسي سوري (SYP)' : '${_boxes[matchedIdx].name} (${_boxes[matchedIdx].currency})');
        _snack('تم الانتقال إلى "$name"');
      } else {
        _snack('لم يتطابق اسم حساب مع: "$trimmed"');
      }
      return;
    }

    final txClass = classifyTx(clean, tokens, matchedToks);
    final isTransferWord = txClass.incScore == 0 &&
        txClass.expScore == 0 &&
        tokens.any((w) => const {'حولت', 'تحويل', 'تصريف'}.contains(w) || const {'حولت', 'تحويل', 'تصريف'}.contains(stemAr(w)));
    if (isTransferWord || (activeFilter == 3 && txClass.incScore == 0 && txClass.expScore == 0)) {
      await _transferDialog(initAmt: amt, initNote: RegExp(r'^[\d.,،\s]+$').hasMatch(normNum(trimmed)) ? '' : trimmed);
      return;
    }

    bool isIncome;
    if (activeFilter == 1) {
      isIncome = !(txClass.expScore >= 2 && txClass.incScore == 0);
    } else if (activeFilter == 2) {
      isIncome = txClass.incScore >= 2 && txClass.incScore > txClass.expScore;
    } else {
      isIncome = txClass.isIncome;
    }

    CashBox target;
    if (matchedIdx != null && matchedIdx >= 0) {
      target = _boxes[matchedIdx];
    } else if (_curBox != null) {
      target = _curBox!;
    } else if (_boxes.length == 1) {
      target = _boxes.first;
    } else {
      _snack('اذكر اسم الحساب مع العملية (سمعت: "$trimmed")');
      return;
    }

    final isPureNum = RegExp(r'^[\d.,،\s]+$').hasMatch(normNum(trimmed));
    final txTitle = isPureNum ? (isIncome ? 'دخل' : 'مصروف') : trimmed;

    setState(() {
      target.items.insert(0, TxItem(id: '${DateTime.now().microsecondsSinceEpoch}', title: txTitle, amount: amt, isIncome: isIncome, date: DateTime.now()));
      _ctrl.clear();
    });
    _saveData();
    final kind = isIncome ? 'دخل' : 'مصروف';
    _snack('تم تسجيل $kind (${fmtN(amt)} ${target.currency}) في "${target.name}"');
  }

  void _syncMeta(TxItem it) {
    if (!it.isTransfer || it.transferGroupId == null) return;
    for (final b in _boxes) {
      for (final x in b.items) {
        if (x.transferGroupId == it.transferGroupId && x.id != it.id) {
          x.note = it.note;
          x.receiptPath = it.receiptPath;
        }
      }
    }
  }

  void _delTx(CashBox b, TxItem it) {
    setState(() {
      if (it.isTransfer && it.transferGroupId != null) {
        for (final x in _boxes) {
          x.items.removeWhere((e) => e.transferGroupId == it.transferGroupId);
        }
      } else {
        b.items.remove(it);
      }
    });
    _saveData();
  }

  Future<void> _noteDialog(TxItem it) async {
    final c = TextEditingController(text: it.note ?? '');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ملاحظة'),
        content: TextField(controller: c, maxLines: 3, autofocus: true, decoration: fieldDec('اكتب ملاحظة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              setState(() {
                it.note = c.text.trim().isEmpty ? null : c.text.trim();
                _syncMeta(it);
              });
              _saveData();
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImg(TxItem it, ImageSource src) async {
    try {
      _noAutoLock = true;
      final p = await _picker.pickImage(source: src, imageQuality: 80);
      _noAutoLock = false;
      if (p != null && mounted) {
        final rDir = Directory('${(await getApplicationDocumentsDirectory()).path}/receipts');
        if (!await rDir.exists()) await rDir.create(recursive: true);
        final dest = '${rDir.path}/rec_${DateTime.now().microsecondsSinceEpoch}.jpg';
        await File(p.path).copy(dest);
        setState(() {
          it.receiptPath = dest;
          _syncMeta(it);
        });
        _saveData();
      }
    } catch (_) {
      _noAutoLock = false;
      _snack('تعذّر فتح الكاميرا أو المعرض');
    }
  }

  Future<void> _receiptTap(TxItem it) async {
    final p = it.receiptPath;
    if (p != null && File(p).existsSync()) {
      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(constraints: const BoxConstraints(maxHeight: 400), child: InteractiveViewer(child: Image.file(File(p)))),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickImg(it, ImageSource.camera);
                    },
                    child: const Text('تغيير')),
                TextButton(
                    onPressed: () {
                      setState(() {
                        it.receiptPath = null;
                        _syncMeta(it);
                      });
                      _saveData();
                      Navigator.pop(ctx);
                    },
                    child: const Text('حذف', style: TextStyle(color: Colors.red))),
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
              ]),
            ],
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      builder: (sCtx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('الكاميرا'),
              onTap: () {
                Navigator.pop(sCtx);
                _pickImg(it, ImageSource.camera);
              }),
          ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('المعرض'),
              onTap: () {
                Navigator.pop(sCtx);
                _pickImg(it, ImageSource.gallery);
              }),
        ]),
      ),
    );
  }

  Future<void> _snapDialog() async {
    DateTime d = DateTime.now();
    String snapCurr = _activeCurr;
    final lC = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (bCtx, st) => AlertDialog(
          title: const Text('حفظ الرصيد بتاريخ'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            _currSwitch(snapCurr, (v) => st(() => snapCurr = v)),
            const SizedBox(height: 8),
            Text('الرصيد الحالي: ${fmtS(_balByCurr(snapCurr), snapCurr)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kTeal)),
            ListTile(
              leading: const Icon(Icons.calendar_today),
              title: Text(fmtD(d)),
              onTap: () async {
                final p = await showDatePicker(context: bCtx, initialDate: d, firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (p != null) st(() => d = p);
              },
            ),
            TextField(controller: lC, decoration: fieldDec('بيان اختياري')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                setState(() {
                  _snaps.add(Snap(
                    id: '${DateTime.now().microsecondsSinceEpoch}',
                    date: d,
                    label: lC.text.trim(),
                    baseCurrency: snapCurr,
                    usdToSypRate: _rate,
                    totalBalance: _balByCurr(snapCurr),
                    totalIncome: _incByCurr(snapCurr),
                    totalExpense: _expByCurr(snapCurr),
                  ));
                  _snaps.sort((a, b) => b.date.compareTo(a.date));
                });
                _saveData();
                Navigator.pop(ctx);
                _snack('تم حفظ رصيد $snapCurr');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _compareSheet() async {
    String vc = _activeCurr;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sCtx) => StatefulBuilder(
        builder: (_, st) {
          final list = _snaps.where((s) => s.baseCurrency == vc).toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.7,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    const Expanded(child: Text('مقارنة الأرصدة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                    ChoiceChip(label: const Text('USD'), selected: vc == kUSD, onSelected: (_) => st(() => vc = kUSD)),
                    const SizedBox(width: 6),
                    ChoiceChip(label: const Text('SYP'), selected: vc == kSYP, onSelected: (_) => st(() => vc = kSYP)),
                    if (list.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
                        onPressed: () {
                          Navigator.pop(sCtx);
                          _runPdf(compareHtml(list, vc), 'daftari_cmp_$vc', 'مقارنة الأرصدة ($vc)', true);
                        },
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Expanded(
                    child: list.isEmpty
                        ? Center(child: Text('لا توجد أرصدة محفوظة لعملة $vc'))
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final s = list[i], v = s.totalBalance;
                              final diff = i + 1 < list.length ? v - list[i + 1].totalBalance : null;
                              return Card(
                                child: ListTile(
                                  title: Text('${fmtD(s.date)} ${s.label}'),
                                  subtitle: Text('1\$ = ${fmtN(s.usdToSypRate)} ل.س'),
                                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                    Directionality(textDirection: TextDirection.ltr, child: Text(fmtS(v, vc), style: TextStyle(fontWeight: FontWeight.bold, color: v < 0 ? Colors.red : const Color(0xFF1B8A5A)))),
                                    if (diff != null) Directionality(textDirection: TextDirection.ltr, child: Text('الفرق: ${fmtS(diff, vc)}', style: const TextStyle(fontSize: 11))),
                                  ]),
                                  onLongPress: () {
                                    setState(() => _snaps.removeWhere((x) => x.id == s.id));
                                    _saveData();
                                    st(() {});
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleMic() async {
    if (!_listening) {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) setState(() => _listening = false);
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
      if (ok) {
        _handledSpeech = false;
        setState(() => _listening = true);
        _speech.listen(
          localeId: 'ar_SA',
          onResult: (r) {
            if (!mounted) return;
            setState(() => _ctrl.text = r.recognizedWords);
            if (r.finalResult && r.recognizedWords.isNotEmpty && !_handledSpeech) {
              _handledSpeech = true;
              setState(() => _listening = false);
              _process(r.recognizedWords);
            }
          },
        );
      } else {
        _snack('تأكد من صلاحية الميكروفون');
      }
    } else {
      setState(() => _listening = false);
      _speech.stop();
    }
  }

  Widget _lockScreen() {
    final keyBg = _isDark ? const Color(0xFF1B2734) : Colors.white;
    final keyFg = _isDark ? Colors.white : Colors.black87;
    final accent = _isDark ? const Color(0xFF28B8A8) : kTeal;
    Widget kBtn(String l, {VoidCallback? tap, IconData? ic}) => InkWell(
          onTap: tap ?? () => _pinTap(l),
          borderRadius: BorderRadius.circular(36),
          child: Container(
            width: 68,
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: keyBg, shape: BoxShape.circle),
            child: ic != null ? Icon(ic, color: accent) : Text(l, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: keyFg)),
          ),
        );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock, size: 48, color: accent),
              const SizedBox(height: 10),
              const Text('دفتري محمي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    4,
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _typedPin.length ? accent : (_isDark ? Colors.white24 : Colors.grey.shade300),
                      ),
                    ),
                  ),
                ),
              ),
              if (_pinErr.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_pinErr, style: const TextStyle(color: Colors.red, fontSize: 12))),
              const SizedBox(height: 20),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [kBtn(row[0]), const SizedBox(width: 18), kBtn(row[1]), const SizedBox(width: 18), kBtn(row[2])])),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    kBtn('', ic: Icons.fingerprint, tap: _bioUnlock),
                    const SizedBox(width: 18),
                    kBtn('0'),
                    const SizedBox(width: 18),
                    kBtn('', ic: Icons.backspace, tap: () {
                      if (_typedPin.isNotEmpty) setState(() => _typedPin = _typedPin.substring(0, _typedPin.length - 1));
                    }),
                  ]),
                ]),
              ),
              if (_useBio && _bioOk) TextButton.icon(onPressed: _bioUnlock, icon: const Icon(Icons.fingerprint), label: const Text('فتح بالبصمة')),
              if ((_recWord ?? '').trim().isNotEmpty) TextButton(onPressed: _forgotPin, child: const Text('نسيت الرمز؟')),
              const SizedBox(height: 16),
              Text(
                kBrand,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 12, letterSpacing: 0.8, color: _isDark ? Colors.white54 : Colors.black45),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_locked) return _lockScreen();

    final cur = _curBox;
    final dCurr = _activeCurr;
    final dBal = cur != null ? cur.balance : _balByCurr(dCurr);
    final dInc = cur != null ? cur.totalIncome : _incByCurr(dCurr);
    final dExp = cur != null ? cur.totalExpense : _expByCurr(dCurr);
    final poolCount = _boxesByCurr(dCurr).length;
    final entries = _filtered;

    final cardBg = _isDark ? const Color(0xFF18222D) : Colors.white;
    final barBg = _isDark ? const Color(0xFF151E28) : Colors.white;
    final borderCol = _isDark ? const Color(0xFF263545) : Colors.transparent;
    final subTxtCol = _isDark ? const Color(0xFF94A3B8) : Colors.grey;
    final noteTxtCol = _isDark ? const Color(0xFFF6AD55) : const Color(0xFF744210);
    final accentCol = _isDark ? const Color(0xFF28B8A8) : kTeal;

    final cardColors = dBal < 0
        ? (_isDark ? const [Color(0xFF6B1419), Color(0xFFA62626)] : const [Color(0xFF8B1E24), Color(0xFFC53030)])
        : (_isMasterSyp
            ? (_isDark ? const [Color(0xFF13365A), Color(0xFF1E5288)] : const [Color(0xFF1A4B7C), Color(0xFF2B6CB0)])
            : (_isDark ? const [Color(0xFF073B3F), Color(0xFF106B63)] : const [Color(0xFF0B4F54), Color(0xFF148277)]));

    final inputLabel = _filter == 1
        ? (cur == null ? 'أضف دخل: اذكر الحساب والمبلغ...' : 'أضف دخل في ${cur.name} (${cur.currency}) — رقم فقط...')
        : (_filter == 2
            ? (cur == null ? 'أضف مصروف: اذكر الحساب والمبلغ...' : 'أضف مصروف في ${cur.name} (${cur.currency}) — رقم فقط...')
            : (_filter == 3
                ? 'أدخل مبلغ التحويل...'
                : (cur == null ? 'اذكر اسم الحساب والعملية...' : 'سجّل في ${cur.name} (${cur.currency})')));

    final sendColor = _filter == 1
        ? const Color(0xFF1B8A5A)
        : (_filter == 2 ? const Color(0xFFD64545) : (_filter == 3 ? const Color(0xFF2B6CB0) : null));

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _rateDialog,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text('دفتري', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(width: 6),
                Text(kBrand, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: subTxtCol)),
              ],
            ),
            Text('1\$ = ${fmtN(_rate)} ل.س ✎', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: accentCol)),
          ]),
        ),
        actions: [
          IconButton(
            tooltip: _isDark ? 'الوضع النهاري' : 'الوضع الليلي',
            onPressed: _toggleTheme,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, anim) => RotationTransition(turns: anim, child: FadeTransition(opacity: anim, child: child)),
              child: Icon(
                _isDark ? Icons.light_mode : Icons.dark_mode,
                key: ValueKey(_isDark),
                color: _isDark ? const Color(0xFFF6C453) : const Color(0xFF334155),
              ),
            ),
          ),
          if (_pin != null) IconButton(onPressed: () => setState(() => _locked = true), icon: const Icon(Icons.lock)),
          IconButton(onPressed: _securitySheet, icon: Icon(Icons.security, color: accentCol)),
          IconButton(tooltip: 'تصدير PDF أو Excel', onPressed: _exportSheet, icon: const Icon(Icons.picture_as_pdf, color: Color(0xFFD64545))),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'export') _exportSheet();
              if (v == 'theme') _toggleTheme();
              if (v == 'widget') _pinHomeWidget();
              if (v == 'rate') _rateDialog();
              if (v == 'tr') _transferDialog();
              if (v == 'edit' && cur != null) _boxDialog(edit: cur);
              if (v == 'del' && cur != null) _confirmDeleteBox(_boxIdx);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'export', child: Text('تصدير ملف إكسل / PDF')),
              PopupMenuItem(value: 'theme', child: Text(_isDark ? 'التبديل للوضع النهاري' : 'التبديل للوضع الليلي')),
              const PopupMenuItem(value: 'widget', child: Text('إضافة اختصار الشاشة الرئيسية (Widget)')),
              const PopupMenuItem(value: 'rate', child: Text('تعديل سعر الصرف')),
              const PopupMenuItem(value: 'tr', child: Text('تحويل بين الحسابات')),
              if (cur != null) const PopupMenuItem(value: 'edit', child: Text('تعديل اسم وعملة الحساب')),
              if (cur != null) const PopupMenuItem(value: 'del', child: Text('حذف صفحة الحساب', style: TextStyle(color: Colors.red))),
            ],
          ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(children: [
              ChoiceChip(
                key: _boxKey(-1),
                label: Text('رئيسي دولار (${fmtS(_balByCurr(kUSD), kUSD)})'),
                selected: _isMasterUsd,
                onSelected: (_) {
                  setState(() {
                    _boxIdx = -1;
                    _filter = 0;
                  });
                  _saveData();
                  _scrollToBox(-1);
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                key: _boxKey(-2),
                label: Text('رئيسي سوري (${fmtS(_balByCurr(kSYP), kSYP)})'),
                selected: _isMasterSyp,
                onSelected: (_) {
                  setState(() {
                    _boxIdx = -2;
                    _filter = 0;
                  });
                  _saveData();
                  _scrollToBox(-2);
                },
              ),
              for (int idx = 0; idx < _boxes.length; idx++) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onLongPress: () => _boxOptionsSheet(idx),
                  child: ChoiceChip(
                    key: _boxKey(idx),
                    label: Text('${_boxes[idx].name} (${fmtS(_boxes[idx].balance, _boxes[idx].currency)})'),
                    selected: _boxIdx == idx,
                    onSelected: (_) {
                      setState(() {
                        _boxIdx = idx;
                        _filter = 0;
                      });
                      _saveData();
                      _scrollToBox(idx);
                    },
                  ),
                ),
              ],
              const SizedBox(width: 8),
              ActionChip(avatar: const Icon(Icons.add, size: 16), label: const Text('حساب جديد'), onPressed: () => _boxDialog()),
            ]),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: cardColors, begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: cardColors.last.withAlpha(_isDark ? 72 : 56),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Text(
                    cur != null ? cur.name : (_isMasterSyp ? 'الصفحة الرئيسية — سوري (SYP)' : 'الصفحة الرئيسية — دولار (USD)'),
                    key: ValueKey('hdr_${_boxIdx}_${cur?.name ?? dCurr}'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                InkWell(
                  onTap: () {
                    if (cur == null) {
                      final nxt = _isMasterSyp ? -1 : -2;
                      setState(() {
                        _boxIdx = nxt;
                        _filter = 0;
                      });
                      _saveData();
                      _scrollToBox(nxt);
                    } else {
                      _boxDialog(edit: cur);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      cur == null ? (_isMasterSyp ? 'صفحة الدولار ⇄' : 'صفحة السوري ⇄') : 'العملة: $dCurr ✎',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                if (cur != null) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _confirmDeleteBox(_boxIdx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0x55FF3B30), borderRadius: BorderRadius.circular(12)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.delete_outline, color: Colors.white, size: 13),
                        SizedBox(width: 2),
                        Text('حذف', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      ]),
                    ),
                  ),
                ],
              ]),
            ]),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: FittedBox(
                child: AnimatedPulseNumber(
                  value: dBal,
                  formatter: (v) => fmtS(v, dCurr),
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            if (cur == null)
              Text('مجموع $poolCount ${poolCount == 1 ? 'حساب' : 'حسابات'} بعملة ${cLabel(dCurr)} فقط', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: AnimatedPulseNumber(
                  value: dInc,
                  pulseOnChange: false,
                  formatter: (v) => 'الدخل: ${fmtN(v)} $dCurr',
                  style: const TextStyle(color: Color(0xFF9AE6B4), fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: AnimatedPulseNumber(
                  value: dExp,
                  pulseOnChange: false,
                  formatter: (v) => 'المصاريف: ${fmtN(v)} $dCurr',
                  style: const TextStyle(color: Color(0xFFFEB2B2), fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (final a in [
                (Icons.swap_horiz, 'تحويل', () { _transferDialog(); }),
                (Icons.bookmark_add, 'حفظ', () { _snapDialog(); }),
                (Icons.compare_arrows, 'مقارنة (${_snaps.where((s) => s.baseCurrency == dCurr).length})', () { _compareSheet(); }),
                (Icons.table_chart, 'تصدير', () { _exportSheet(); }),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      onTap: a.$3,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(a.$1, color: Colors.white, size: 14),
                          const SizedBox(width: 3),
                          Flexible(child: Text(a.$2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            for (final f in [(0, 'الكل'), (1, 'الدخل'), (2, 'المصاريف'), (3, 'التحويلات')])
              Padding(padding: const EdgeInsets.only(left: 6), child: ChoiceChip(label: Text(f.$2), selected: _filter == f.$1, onSelected: (_) => setState(() => _filter = f.$1))),
          ]),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: entries.isEmpty
                ? Center(key: ValueKey('empty_${_boxIdx}_$_filter'), child: const Text('لا توجد عمليات بعد'))
                : ListView.separated(
                    key: ValueKey('list_${_boxIdx}_$_filter'),
                    padding: const EdgeInsets.all(14),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final b = entries[i].box, it = entries[i].item;
                      final col = it.isTransfer ? const Color(0xFF4299E1) : (it.isIncome ? const Color(0xFF22A06B) : const Color(0xFFE05252));
                      final hasN = (it.note ?? '').trim().isNotEmpty;
                      final hasR = it.receiptPath != null && File(it.receiptPath!).existsSync();
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(it.isTransfer ? Icons.swap_horiz : (it.isIncome ? Icons.arrow_downward : Icons.arrow_upward), color: col),
                            const SizedBox(width: 8),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(it.title, style: const TextStyle(fontWeight: FontWeight.bold)), Text('${b.name} (${b.currency}) • ${fmtDT(it.date)}', style: TextStyle(fontSize: 11, color: subTxtCol))])),
                            Directionality(textDirection: TextDirection.ltr, child: Text('${it.isIncome ? '+' : '-'}${fmtN(it.amount)} ${b.currency}', style: TextStyle(fontWeight: FontWeight.bold, color: col, fontFeatures: const [ui.FontFeature.tabularFigures()]))),
                            IconButton(icon: Icon(Icons.delete_outline, size: 19, color: subTxtCol), onPressed: () => _delTx(b, it)),
                          ]),
                          if (hasN) Padding(padding: const EdgeInsets.only(top: 4), child: Text('📝 ${it.note}', style: TextStyle(fontSize: 12, color: noteTxtCol))),
                          Row(children: [
                            Expanded(child: TextButton.icon(onPressed: () => _noteDialog(it), icon: const Icon(Icons.note_alt, size: 15), label: Text(hasN ? 'تعديل' : 'ملاحظة', style: const TextStyle(fontSize: 11.5)))),
                            Expanded(child: TextButton.icon(onPressed: () => _receiptTap(it), icon: Icon(hasR ? Icons.receipt_long : Icons.camera_alt, size: 15), label: Text(hasR ? 'الإيصال' : 'إيصال', style: const TextStyle(fontSize: 11.5)))),
                            Expanded(child: TextButton.icon(onPressed: () => _voucherDialog(b, it), icon: Icon(Icons.receipt, size: 15, color: col), label: Text('سند', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: col)))),
                          ]),
                        ]),
                      );
                    },
                  ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: barBg,
            border: Border(top: BorderSide(color: _isDark ? const Color(0xFF223040) : const Color(0xFFE6ECF2))),
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: SafeArea(
            top: false,
            child: Row(children: [
              Expanded(child: TextField(controller: _ctrl, onSubmitted: _process, decoration: fieldDec(inputLabel))),
              const SizedBox(width: 6),
              sendColor != null
                  ? IconButton.filled(style: IconButton.styleFrom(backgroundColor: sendColor, foregroundColor: Colors.white), onPressed: () => _process(_ctrl.text), icon: const Icon(Icons.send))
                  : IconButton.filledTonal(onPressed: () => _process(_ctrl.text), icon: const Icon(Icons.send)),
              const SizedBox(width: 4),
              PulsingMicButton(listening: _listening, onPressed: _toggleMic),
            ]),
          ),
        ),
      ]),
    );
  }
}
// END
