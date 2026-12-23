import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart' show openFile;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart' show Share;
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() => runApp(const DaftariApp());

const String kSYP = 'SYP';
const String kUSD = 'USD';

String currencyLabel(String c) => c == kUSD ? 'دولار (USD)' : 'ليرة سورية (SYP)';

double convertAmount(double amount, String from, String to, double rate) {
  if (from == to) return amount;
  final r = rate > 0 ? rate : 150.0;
  if (from == kUSD && to == kSYP) return amount * r;
  if (from == kSYP && to == kUSD) return amount / r;
  return amount;
}

String fmtNum(double value) {
  final neg = value < 0;
  final rounded = (value.abs() * 100).roundToDouble() / 100;
  final whole = (rounded - rounded.truncateToDouble()).abs() < 0.001;
  final raw = whole ? rounded.toStringAsFixed(0) : rounded.toStringAsFixed(2);
  final parts = raw.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  final res = parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  return neg ? '-$res' : res;
}

String fmtSigned(double v, [String? curr]) {
  final s = '${v > 0 ? '+' : ''}${fmtNum(v)}';
  return (curr == null || curr.isEmpty) ? s : '$s $curr';
}

String fmtDate(DateTime d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

String fmtDateTime(DateTime d) =>
    '${fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll('\n', '<br/>');

class DaftariApp extends StatelessWidget {
  const DaftariApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'دفتري للمحاسبة',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F6F9),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F6E6E)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F6F9),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const AccountingHomePage(),
    );
  }
}

class TransactionItem {
  final String id;
  final String title;
  final double amount;
  final bool isIncome;
  final DateTime date;
  final bool isTransfer;
  final String? transferGroupId;
  final String? peerBoxName;
  String? note;
  String? receiptPath;

  TransactionItem({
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

  factory TransactionItem.fromJson(Map<String, dynamic> j) => TransactionItem(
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
  String name;
  String currency;
  final List<TransactionItem> items;

  CashBox({
    required this.name,
    String currency = kSYP,
    List<TransactionItem>? items,
  })  : currency = currency == kUSD ? kUSD : kSYP,
        items = items ?? [];

  double get totalIncome => items
      .where((e) => e.isIncome && !e.isTransfer)
      .fold(0.0, (s, e) => s + e.amount);

  double get totalExpense => items
      .where((e) => !e.isIncome && !e.isTransfer)
      .fold(0.0, (s, e) => s + e.amount);

  double get balance =>
      items.fold(0.0, (s, e) => s + (e.isIncome ? e.amount : -e.amount));

  double incomeIn(String target, double rate) =>
      convertAmount(totalIncome, currency, target, rate);
  double expenseIn(String target, double rate) =>
      convertAmount(totalExpense, currency, target, rate);
  double balanceIn(String target, double rate) =>
      convertAmount(balance, currency, target, rate);

  Map<String, dynamic> toJson() => {
        'name': name,
        'currency': currency,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory CashBox.fromJson(Map<String, dynamic> j) => CashBox(
        name: (j['name'] ?? 'حساب').toString(),
        currency: (j['currency'] ?? kSYP).toString().toUpperCase() == kUSD
            ? kUSD
            : kSYP,
        items: ((j['items'] as List?) ?? [])
            .whereType()
            .map((e) => TransactionItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class BalanceSnapshot {
  final String id;
  final DateTime date;
  final String label;
  final String baseCurrency;
  final double usdToSypRate;
  final double totalBalance;
  final double totalIncome;
  final double totalExpense;

  BalanceSnapshot({
    required this.id,
    required this.date,
    required this.label,
    required this.baseCurrency,
    required this.usdToSypRate,
    required this.totalBalance,
    required this.totalIncome,
    required this.totalExpense,
  });

  double balIn(String target, double fallbackRate) => convertAmount(
        totalBalance,
        baseCurrency,
        target,
        usdToSypRate > 0 ? usdToSypRate : fallbackRate,
      );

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

  factory BalanceSnapshot.fromJson(Map<String, dynamic> j) => BalanceSnapshot(
        id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
        date: DateTime.tryParse((j['date'] ?? '').toString()) ?? DateTime.now(),
        label: (j['label'] ?? '').toString(),
        baseCurrency:
            (j['baseCurrency'] ?? kSYP).toString().toUpperCase() == kUSD
                ? kUSD
                : kSYP,
        usdToSypRate: ((j['usdToSypRate'] as num?)?.toDouble() ?? 150.0) > 0
            ? ((j['usdToSypRate'] as num?)?.toDouble() ?? 150.0)
            : 150.0,
        totalBalance: (j['totalBalance'] as num?)?.toDouble() ?? 0.0,
        totalIncome: (j['totalIncome'] as num?)?.toDouble() ?? 0.0,
        totalExpense: (j['totalExpense'] as num?)?.toDouble() ?? 0.0,
      );
}

class BoxEntry {
  final CashBox box;
  final TransactionItem item;
  BoxEntry(this.box, this.item);
}

String buildStatementHtml({
  required bool isMaster,
  required String title,
  required String period,
  required String mode,
  required String sumCurr,
  required double rate,
  required double sumInc,
  required double sumExp,
  required double sumNet,
  required double actualBal,
  required List<CashBox> boxes,
  required List<BoxEntry> entries,
  required bool withReceipts,
}) {
  final forceConv = mode == kSYP || mode == kUSD;
  final boxesHtml = StringBuffer();
  if (isMaster && boxes.isNotEmpty) {
    boxesHtml.writeln('<h3>ملخص أرصدة الحسابات</h3><table><thead><tr>'
        '<th>الحساب</th><th>العملة</th><th>الدخل</th><th>المصاريف</th>'
        '<th>الرصيد الأصلي</th><th>المعادل ($sumCurr)</th></tr></thead><tbody>');
    for (final b in boxes) {
      final eq = b.balanceIn(sumCurr, rate);
      final col = b.balance < 0 ? '#C53030' : '#1B8A5A';
      boxesHtml.writeln('<tr><td><b>${esc(b.name)}</b></td><td>${b.currency}</td>'
          '<td><span dir="ltr">${fmtNum(b.totalIncome)} ${b.currency}</span></td>'
          '<td><span dir="ltr">${fmtNum(b.totalExpense)} ${b.currency}</span></td>'
          '<td style="color:$col;font-weight:bold;"><span dir="ltr">${fmtSigned(b.balance, b.currency)}</span></td>'
          '<td style="color:$col;font-weight:bold;"><span dir="ltr">${fmtSigned(eq, sumCurr)}</span></td></tr>');
    }
    boxesHtml.writeln('</tbody></table>');
  }

  final rows = StringBuffer();
  final receipts = StringBuffer();
  int recCount = 0;

  if (entries.isEmpty) {
    rows.writeln(
        '<tr><td colspan="${isMaster ? 7 : 6}" style="text-align:center;padding:18px;">لا توجد عمليات في هذه الفترة</td></tr>');
  } else {
    for (int i = 0; i < entries.length; i++) {
      final b = entries[i].box;
      final it = entries[i].item;
      final type = it.isTransfer
          ? (isMaster
              ? 'تحويل داخلي'
              : (it.isIncome ? 'تحويل وارد' : 'تحويل صادر'))
          : (it.isIncome ? 'دخل' : 'مصروف');
      final col =
          it.isTransfer ? '#2B6CB0' : (it.isIncome ? '#1B8A5A' : '#C53030');
      final rowCurr = forceConv ? sumCurr : b.currency;
      final rowAmt = forceConv
          ? convertAmount(it.amount, b.currency, sumCurr, rate)
          : it.amount;
      final amtTxt = (it.isTransfer && isMaster)
          ? '${fmtNum(rowAmt)} $rowCurr'
          : '${it.isIncome ? '+' : '-'}${fmtNum(rowAmt)} $rowCurr';
      final desc =
          (it.isTransfer && isMaster && !it.isIncome && it.peerBoxName != null)
              ? 'تحويل: ${b.name} ← ${it.peerBoxName}'
              : it.title;

      final notes = <String>[];
      if (forceConv && b.currency != sumCurr) {
        notes.add('الأصل: ${fmtNum(it.amount)} ${b.currency}');
      }
      if ((it.note ?? '').trim().isNotEmpty) notes.add(esc(it.note!.trim()));
      final hasRec =
          it.receiptPath != null && File(it.receiptPath!).existsSync();
      if (hasRec) notes.add('✓ إيصال مرفق');

      if (withReceipts && hasRec && recCount < 12) {
        try {
          final f = File(it.receiptPath!);
          if (f.lengthSync() <= 2500000) {
            final b64 = base64Encode(f.readAsBytesSync());
            final mime = it.receiptPath!.toLowerCase().endsWith('.png')
                ? 'image/png'
                : 'image/jpeg';
            recCount++;
            receipts.writeln(
                '<div class="rec"><div><b>#${i + 1} ${esc(desc)}</b> — <span dir="ltr">$amtTxt</span></div>'
                '<img src="data:$mime;base64,$b64"/></div>');
          }
        } catch (_) {}
      }

      rows.writeln(
          '<tr><td>${i + 1}</td><td><span dir="ltr">${fmtDateTime(it.date)}</span></td>'
          '<td><b>${esc(desc)}</b></td>'
          '${isMaster ? '<td>${esc(b.name)} (${b.currency})</td>' : ''}'
          '<td style="color:$col;font-weight:bold;">$type</td>'
          '<td style="color:$col;font-weight:bold;"><span dir="ltr">$amtTxt</span></td>'
          '<td>${notes.isEmpty ? '—' : notes.join('<br/>')}</td></tr>');
    }
  }

  return '''<!DOCTYPE html><html dir="rtl" lang="ar"><head><meta charset="UTF-8"/>
<style>
@page { size: A4; margin: 12mm; }
* { box-sizing: border-box; -webkit-print-color-adjust: exact !important; print-color-adjust: exact !important; }
body { font-family: Tahoma, Arial, sans-serif; direction: rtl; color: #1A2530; font-size: 11.5px; margin: 0; }
.hdr { background: #0F6E6E; color: #fff; padding: 16px 18px; border-radius: 12px; margin-bottom: 14px; display: flex; justify-content: space-between; }
.kpis { display: flex; gap: 8px; margin-bottom: 14px; }
.kpi { flex: 1; background: #F8FAFC; border: 1px solid #CBD5E1; border-radius: 10px; padding: 10px; }
.kpi small { color: #64748B; display: block; margin-bottom: 4px; }
.kpi b { font-size: 14.5px; }
h3 { color: #0B4F54; border-right: 4px solid #0F6E6E; padding-right: 8px; margin: 14px 0 8px; }
table { width: 100%; border-collapse: collapse; margin-bottom: 14px; font-size: 11px; }
th { background: #0F6E6E; color: #fff; padding: 7px; text-align: right; border: 1px solid #0F6E6E; }
td { padding: 6px 7px; border: 1px solid #CBD5E1; vertical-align: top; }
tr:nth-child(even) td { background: #F8FAFC; }
.rec { border: 1px solid #CBD5E1; border-radius: 10px; padding: 8px; margin-bottom: 10px; page-break-inside: avoid; }
.rec img { max-width: 100%; max-height: 230px; margin-top: 6px; }
</style></head><body>
<div class="hdr">
  <div>
    <div style="font-size:19px;font-weight:bold;">دفتري — كشف حساب مالي</div>
    <div style="margin-top:4px;">${esc(title)}</div>
    <div style="font-size:11px;opacity:0.9;margin-top:3px;">عملة الكشف: ${forceConv ? currencyLabel(sumCurr) : 'الأصلية (الملخص بـ $sumCurr)'}</div>
  </div>
  <div style="text-align:left;font-size:11px;">
    <div>التاريخ: <span dir="ltr">${fmtDateTime(DateTime.now())}</span></div>
    <div>الفترة: ${esc(period)}</div>
    <div>سعر الصرف: <span dir="ltr">1 USD = ${fmtNum(rate)} SYP</span></div>
  </div>
</div>
<div class="kpis">
  <div class="kpi"><small>دخل الفترة</small><b style="color:#1B8A5A;"><span dir="ltr">${fmtNum(sumInc)} $sumCurr</span></b></div>
  <div class="kpi"><small>مصاريف الفترة</small><b style="color:#C53030;"><span dir="ltr">${fmtNum(sumExp)} $sumCurr</span></b></div>
  <div class="kpi"><small>صافي الفترة</small><b style="color:${sumNet < 0 ? '#C53030' : '#0F6E6E'};"><span dir="ltr">${fmtSigned(sumNet, sumCurr)}</span></b></div>
  <div class="kpi"><small>الرصيد الكلي الحالي</small><b style="color:${actualBal < 0 ? '#C53030' : '#0B4F54'};"><span dir="ltr">${fmtSigned(actualBal, sumCurr)}</span></b></div>
</div>
$boxesHtml
<h3>سجل العمليات (${entries.length})</h3>
<table><thead><tr><th>#</th><th>التاريخ</th><th>البيان</th>${isMaster ? '<th>الحساب</th>' : ''}<th>النوع</th><th>المبلغ</th><th>ملاحظات</th></tr></thead>
<tbody>$rows</tbody></table>
${recCount > 0 ? '<h3>ملحق الإيصالات ($recCount)</h3>$receipts' : ''}
</body></html>''';
}

String buildComparisonHtml({
  required List<BalanceSnapshot> snapshots,
  required String curr,
  required double fallbackRate,
}) {
  final rows = StringBuffer();
  for (int i = 0; i < snapshots.length; i++) {
    final s = snapshots[i];
    final val = s.balIn(curr, fallbackRate);
    final prev = i + 1 < snapshots.length
        ? snapshots[i + 1].balIn(curr, fallbackRate)
        : null;
    final diff = prev != null ? val - prev : null;
    final col = val < 0 ? '#C53030' : '#1B8A5A';
    rows.writeln('<tr><td>${i + 1}</td>'
        '<td><span dir="ltr">${fmtDate(s.date)}</span></td>'
        '<td>${s.label.isEmpty ? '—' : esc(s.label)}</td>'
        '<td><span dir="ltr">1 USD = ${fmtNum(s.usdToSypRate)} SYP</span></td>'
        '<td style="color:$col;font-weight:bold;"><span dir="ltr">${fmtSigned(val, curr)}</span></td>'
        '<td>${diff == null ? '—' : '<span dir="ltr" style="font-weight:bold;color:${diff >= 0 ? '#1B8A5A' : '#C53030'};">${fmtSigned(diff, curr)}</span>'}</td></tr>');
  }
  return '''<!DOCTYPE html><html dir="rtl" lang="ar"><head><meta charset="UTF-8"/>
<style>
@page { size: A4; margin: 12mm; }
* { box-sizing: border-box; -webkit-print-color-adjust: exact !important; print-color-adjust: exact !important; }
body { font-family: Tahoma, Arial, sans-serif; direction: rtl; color: #1A2530; font-size: 11.5px; margin: 0; }
.hdr { background: #0F6E6E; color: #fff; padding: 16px 18px; border-radius: 12px; margin-bottom: 14px; display: flex; justify-content: space-between; }
table { width: 100%; border-collapse: collapse; font-size: 11px; }
th { background: #0F6E6E; color: #fff; padding: 7px; text-align: right; border: 1px solid #0F6E6E; }
td { padding: 6px 7px; border: 1px solid #CBD5E1; }
tr:nth-child(even) td { background: #F8FAFC; }
</style></head><body>
<div class="hdr">
  <div><div style="font-size:18px;font-weight:bold;">دفتري — تقرير مقارنة الأرصدة ($curr)</div>
  <div style="font-size:11px;margin-top:4px;">عملة التقرير: ${currencyLabel(curr)}</div></div>
  <div style="font-size:11px;">التاريخ: <span dir="ltr">${fmtDateTime(DateTime.now())}</span></div>
</div>
<table><thead><tr><th>#</th><th>التاريخ</th><th>البيان</th><th>سعر الصرف</th><th>المحصلة ($curr)</th><th>الفرق عن السابق</th></tr></thead>
<tbody>$rows</tbody></table></body></html>''';
}

class AccountingHomePage extends StatefulWidget {
  const AccountingHomePage({super.key});
  @override
  State<AccountingHomePage> createState() => _AccountingHomePageState();
}

class _AccountingHomePageState extends State<AccountingHomePage>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final ImagePicker _picker = ImagePicker();
  final LocalAuthentication _localAuth = LocalAuthentication();

  String _baseCurrency = kSYP;
  double _usdToSypRate = 150.0;
  final List<CashBox> _boxes = [
    CashBox(name: 'حساب الليرة', currency: kSYP),
    CashBox(name: 'حساب الدولار', currency: kUSD),
  ];
  final List<BalanceSnapshot> _snapshots = [];

  int _selectedBoxIndex = -1;
  int _selectedFilter = 0;
  bool _isListening = false;
  bool _isLoading = true;

  // إعدادات الحماية والنسخ الاحتياطي
  String? _pinCode;
  String? _recoveryWord;
  bool _useBiometrics = true;
  bool _isLocked = false;
  String _enteredPin = '';
  String _pinError = '';
  bool _biometricAvailable = false;
  bool _suspendAutoLock = false;
  DateTime? _pausedAt;
  String? _lastBackupDateStr;
  bool _hasLocalRestorePoint = false;

  bool get _isMaster => _selectedBoxIndex == -1;
  CashBox get _curBox => _boxes[_selectedBoxIndex];

  double get _allIncome =>
      _boxes.fold(0.0, (s, b) => s + b.incomeIn(_baseCurrency, _usdToSypRate));
  double get _allExpense =>
      _boxes.fold(0.0, (s, b) => s + b.expenseIn(_baseCurrency, _usdToSypRate));
  double get _allBalance =>
      _boxes.fold(0.0, (s, b) => s + b.balanceIn(_baseCurrency, _usdToSypRate));

  Set<String> get _outTransferIds {
    final ids = <String>{};
    for (final b in _boxes) {
      for (final it in b.items) {
        if (it.isTransfer && !it.isIncome && it.transferGroupId != null) {
          ids.add(it.transferGroupId!);
        }
      }
    }
    return ids;
  }

  List<BoxEntry> _getEntries(bool master) {
    final list = <BoxEntry>[];
    if (master) {
      final outIds = _outTransferIds;
      for (final b in _boxes) {
        for (final it in b.items) {
          if (it.isTransfer &&
              it.isIncome &&
              it.transferGroupId != null &&
              outIds.contains(it.transferGroupId!)) {
            continue;
          }
          list.add(BoxEntry(b, it));
        }
      }
      list.sort((a, b) => b.item.date.compareTo(a.item.date));
    } else {
      for (final it in _curBox.items) {
        list.add(BoxEntry(_curBox, it));
      }
    }
    return list;
  }

  List<BoxEntry> get _filteredEntries {
    final all = _getEntries(_isMaster);
    if (_selectedFilter == 1) {
      return all.where((e) => e.item.isIncome && !e.item.isTransfer).toList();
    }
    if (_selectedFilter == 2) {
      return all.where((e) => !e.item.isIncome && !e.item.isTransfer).toList();
    }
    if (_selectedFilter == 3) {
      return all.where((e) => e.item.isTransfer).toList();
    }
    return all;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_pinCode == null || _pinCode!.isEmpty) return;
    if (state == AppLifecycleState.paused) {
      if (!_suspendAutoLock) _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (!_suspendAutoLock &&
          _pausedAt != null &&
          DateTime.now().difference(_pausedAt!).inSeconds >= 90) {
        setState(() {
          _isLocked = true;
          _enteredPin = '';
          _pinError = '';
        });
      }
      _pausedAt = null;
    }
  }

  Future<File> _dataFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/daftari_data.json');
  }

  Future<File> _securityFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/daftari_security.json');
  }

  Future<File> _localBackupFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/daftari_local_restore.json');
  }

  Future<void> _initApp() async {
    await _loadData();
    await _loadSecurity();
    try {
      final canBio = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      final localBk = await _localBackupFile();
      final existsLocal = await localBk.exists();
      if (mounted) {
        setState(() {
          _biometricAvailable = canBio;
          _hasLocalRestorePoint = existsLocal;
          _isLoading = false;
        });
      }
      if (_isLocked && _useBiometrics && canBio) {
        Future.delayed(const Duration(milliseconds: 300), _tryBiometricUnlock);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSecurity() async {
    try {
      final f = await _securityFile();
      if (await f.exists()) {
        final d = jsonDecode(await f.readAsString());
        if (d is Map<String, dynamic>) {
          final pin = d['pinCode']?.toString();
          _pinCode = (pin != null && pin.isNotEmpty) ? pin : null;
          _recoveryWord = d['recoveryWord']?.toString();
          _useBiometrics = d['useBiometrics'] != false;
          _lastBackupDateStr = d['lastBackupDate']?.toString();
          _isLocked = _pinCode != null;
        }
      }
    } catch (_) {}
  }

  Future<void> _saveSecurity() async {
    try {
      final f = await _securityFile();
      await f.writeAsString(jsonEncode({
        'pinCode': _pinCode,
        'recoveryWord': _recoveryWord,
        'useBiometrics': _useBiometrics,
        'lastBackupDate': _lastBackupDateStr,
      }));
    } catch (_) {}
  }

  Future<void> _loadData() async {
    try {
      final f = await _dataFile();
      if (await f.exists()) {
        final d = jsonDecode(await f.readAsString());
        if (d is Map<String, dynamic>) {
          final ver = (d['dataVersion'] as num?)?.toInt() ?? 1;
          final base = (d['baseCurrency'] ?? kSYP).toString().toUpperCase();
          final savedRate = (d['usdToSypRate'] as num?)?.toDouble() ?? 150.0;
          final loadedBoxes = ((d['boxes'] as List?) ?? [])
              .whereType()
              .map((e) => CashBox.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          final loadedSnaps = ((d['snapshots'] as List?) ?? [])
              .whereType()
              .map((e) =>
                  BalanceSnapshot.fromJson(Map<String, dynamic>.from(e)))
              .toList()
            ..sort((a, b) => b.date.compareTo(a.date));
          final idx = (d['selectedBoxIndex'] as num?)?.toInt() ?? -1;

          if (mounted) {
            setState(() {
              _baseCurrency = base == kUSD ? kUSD : kSYP;
              _usdToSypRate = (ver >= 6 && savedRate > 0) ? savedRate : 150.0;
              if (loadedBoxes.isNotEmpty) {
                _boxes
                  ..clear()
                  ..addAll(loadedBoxes);
              }
              _snapshots
                ..clear()
                ..addAll(loadedSnaps);
              _selectedBoxIndex = idx.clamp(-1, _boxes.length - 1);
            });
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _saveData() async {
    try {
      final f = await _dataFile();
      await f.writeAsString(jsonEncode({
        'dataVersion': 6,
        'baseCurrency': _baseCurrency,
        'usdToSypRate': _usdToSypRate,
        'selectedBoxIndex': _selectedBoxIndex,
        'boxes': _boxes.map((b) => b.toJson()).toList(),
        'snapshots': _snapshots.map((s) => s.toJson()).toList(),
      }));
    } catch (_) {}
  }

  Future<void> _tryBiometricUnlock() async {
    if (!_isLocked) return;
    try {
      _suspendAutoLock = true;
      final ok = await _localAuth.authenticate(
        localizedReason: 'تأكيد الهوية لفتح تطبيق دفتري',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      _suspendAutoLock = false;
      if (ok && mounted) {
        setState(() {
          _isLocked = false;
          _enteredPin = '';
          _pinError = '';
        });
      }
    } catch (_) {
      _suspendAutoLock = false;
      if (mounted) {
        setState(() => _pinError = 'أدخل الرمز السري المكون من 4 أرقام للفتح');
      }
    }
  }

  void _onPinDigitTap(String digit) {
    if (_enteredPin.length >= 4) return;
    final next = _enteredPin + digit;
    setState(() {
      _enteredPin = next;
      _pinError = '';
    });
    if (next.length == 4) {
      if (next == _pinCode) {
        setState(() {
          _isLocked = false;
          _enteredPin = '';
          _pinError = '';
        });
      } else {
        Future.delayed(const Duration(milliseconds: 220), () {
          if (mounted) {
            setState(() {
              _enteredPin = '';
              _pinError = 'الرمز السري غير صحيح، حاول مرة أخرى';
            });
          }
        });
      }
    }
  }

  Future<void> _showForgotPinDialog() async {
    if ((_recoveryWord ?? '').trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لم يتم تعيين كلمة استرداد عند إعداد القفل')),
      );
      return;
    }
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استرداد الدخول'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'أدخل كلمة الاسترداد الاحتياطية',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().toLowerCase() ==
                  _recoveryWord!.trim().toLowerCase()) {
                setState(() {
                  _pinCode = null;
                  _isLocked = false;
                  _enteredPin = '';
                });
                _saveSecurity();
                Navigator.pop(ctx);
                _snack('تم إلغاء القفل بنجاح، يمكنك تعيين رمز جديد');
              } else {
                Navigator.pop(ctx);
                setState(() => _pinError = 'كلمة الاسترداد غير مطابقة');
              }
            },
            child: const Text('تحقق وفتح'),
          ),
        ],
      ),
    );
  }

  Future> _buildFullBackupPayload() async {
    final receiptsMap = <String, String>{};
    for (final b in _boxes) {
      for (final it in b.items) {
        final p = it.receiptPath;
        if (p != null && p.isNotEmpty) {
          final f = File(p);
          if (await f.exists()) {
            final name = p.split('/').last;
            if (!receiptsMap.containsKey(name)) {
              try {
                if (await f.length() <= 4000000) {
                  receiptsMap[name] = base64Encode(await f.readAsBytes());
                }
              } catch (_) {}
            }
          }
        }
      }
    }
    return {
      'app': 'daftari',
      'backupFormat': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'dataVersion': 6,
      'baseCurrency': _baseCurrency,
      'usdToSypRate': _usdToSypRate,
      'selectedBoxIndex': _selectedBoxIndex,
      'boxes': _boxes.map((b) => b.toJson()).toList(),
      'snapshots': _snapshots.map((s) => s.toJson()).toList(),
      'receiptImages': receiptsMap,
    };
  }

  Future<void> _applyBackupPayload(Map<String, dynamic> d) async {
    final dir = await getApplicationDocumentsDirectory();
    final rDir = Directory('${dir.path}/receipts');
    if (!await rDir.exists()) await rDir.create(recursive: true);

    final rawRecs = d['receiptImages'];
    if (rawRecs is Map) {
      for (final entry in rawRecs.entries) {
        try {
          final fileName = entry.key.toString().split('/').last;
          final bytes = base64Decode(entry.value.toString());
          await File('${rDir.path}/$fileName').writeAsBytes(bytes);
        } catch (_) {}
      }
    }

    final loadedBoxes = ((d['boxes'] as List?) ?? [])
        .whereType()
        .map((e) => CashBox.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    for (final b in loadedBoxes) {
      for (final it in b.items) {
        if (it.receiptPath != null && it.receiptPath!.isNotEmpty) {
          final name = it.receiptPath!.split('/').last;
          final candidate = '${rDir.path}/$name';
          if (File(candidate).existsSync()) {
            it.receiptPath = candidate;
          }
        }
      }
    }

    final loadedSnaps = ((d['snapshots'] as List?) ?? [])
        .whereType()
        .map((e) => BalanceSnapshot.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final base = (d['baseCurrency'] ?? kSYP).toString().toUpperCase();
    final rate = (d['usdToSypRate'] as num?)?.toDouble() ?? 150.0;
    final idx = (d['selectedBoxIndex'] as num?)?.toInt() ?? -1;

    if (loadedBoxes.isEmpty) {
      throw Exception('النسخة لا تحتوي على أي حسابات');
    }

    setState(() {
      _baseCurrency = base == kUSD ? kUSD : kSYP;
      _usdToSypRate = rate > 0 ? rate : 150.0;
      _boxes
        ..clear()
        ..addAll(loadedBoxes);
      _snapshots
        ..clear()
        ..addAll(loadedSnaps);
      _selectedBoxIndex = idx.clamp(-1, _boxes.length - 1);
      _selectedFilter = 0;
    });
    await _saveData();
  }

  Future<void> _exportFullBackup() async {
    bool open = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('جاري حزم البيانات وصور الإيصالات...'),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final payload = await _buildFullBackupPayload();
      final jsonStr = jsonEncode(payload);
      final tmp = await getTemporaryDirectory();
      final n = DateTime.now();
      final stamp =
          '${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}_${n.hour.toString().padLeft(2, '0')}${n.minute.toString().padLeft(2, '0')}';
      final out = File('${tmp.path}/daftari_backup_$stamp.json');
      await out.writeAsString(jsonStr);

      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        open = false;
      }

      setState(() => _lastBackupDateStr = fmtDateTime(n));
      await _saveSecurity();

      _suspendAutoLock = true;
      await Share.shareXFiles(
        [XFile(out.path)],
        subject: 'نسخة احتياطية شاملة - دفتري',
        text: 'نسخة احتياطية شاملة لتطبيق دفتري بتاريخ ${fmtDateTime(n)}',
      );
      _suspendAutoLock = false;
    } catch (e) {
      _suspendAutoLock = false;
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      _snack('تعذّر تصدير النسخة الاحتياطية: $e');
    }
  }

  Future<void> _saveLocalRestorePoint({bool silent = false}) async {
    try {
      final payload = await _buildFullBackupPayload();
      final f = await _localBackupFile();
      await f.writeAsString(jsonEncode(payload));
      if (mounted) {
        setState(() {
          _hasLocalRestorePoint = true;
          _lastBackupDateStr = fmtDateTime(DateTime.now());
        });
      }
      await _saveSecurity();
      if (!silent) _snack('تم حفظ نسخة احتياطية محلية سريعة داخل الهاتف');
    } catch (_) {
      if (!silent) _snack('تعذّر حفظ النسخة المحلية');
    }
  }

  Future<void> _restoreFromLocalPoint() async {
    try {
      final f = await _localBackupFile();
      if (!await f.exists()) {
        _snack('لا توجد نسخة محلية محفوظة بعد');
        return;
      }
      final decoded = jsonDecode(await f.readAsString());
      if (decoded is! Map<String, dynamic>) return;
      await _confirmAndRestoreMap(decoded, sourceLabel: 'النسخة المحلية السريعة');
    } catch (_) {
      _snack('تعذّر قراءة النسخة المحلية');
    }
  }

  Future<void> _importExternalBackup() async {
    try {
      _suspendAutoLock = true;
      final XFile? picked = await openFile();
      _suspendAutoLock = false;
      if (picked == null || !mounted) return;

      final content = await picked.readAsString();
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic> || decoded['boxes'] is! List) {
        _snack('الملف المختار ليس ملف نسخة احتياطية صالح لدفتري');
        return;
      }
      await _confirmAndRestoreMap(decoded, sourceLabel: picked.name);
    } catch (_) {
      _suspendAutoLock = false;
      _snack('تعذّر قراءة الملف، تأكد من اختيار ملف نسخة دفتري (.json)');
    }
  }

  Future<void> _confirmAndRestoreMap(
    Map<String, dynamic> decoded, {
    required String sourceLabel,
  }) async {
    final boxesList = (decoded['boxes'] as List?) ?? [];
    int txCount = 0;
    for (final b in boxesList.whereType()) {
      txCount += ((b['items'] as List?) ?? []).length;
    }
    final recCount = (decoded['receiptImages'] is Map)
        ? (decoded['receiptImages'] as Map).length
        : 0;
    final created = DateTime.tryParse((decoded['createdAt'] ?? '').toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('تأكيد استعادة البيانات'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('المصدر: $sourceLabel',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            if (created != null)
              Text('تاريخ النسخة: ${fmtDateTime(created)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 10),
            Text('• عدد الحسابات: ${boxesList.length}'),
            Text('• إجمالي السجلات: $txCount'),
            Text('• صور الإيصالات المضمّنة: $recCount'),
            const SizedBox(height: 10),
            const Text(
              'سيتم حفظ بياناتك الحالية تلقائياً في النقطة المحلية قبل الاستبدال.',
              style: TextStyle(fontSize: 12, color: Color(0xFF0F6E6E)),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة الآن'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await _saveLocalRestorePoint(silent: true);
      await _applyBackupPayload(decoded);
      _snack('تمت استعادة جميع الحسابات والعمليات والإيصالات بنجاح');
    }
  }

  Future<void> _showSetPinDialog() async {
    final pinCtrl = TextEditingController(text: _pinCode ?? '');
    final recCtrl = TextEditingController(text: _recoveryWord ?? '');
    bool bio = _useBiometrics;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('إعداد القفل السري والبصمة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pinCtrl,
                  autofocus: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'الرمز السري (4 أرقام)',
                    hintText: 'مثال: 1234',
                    filled: true,
                    fillColor: const Color(0xFFF4F6F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: recCtrl,
                  decoration: InputDecoration(
                    labelText: 'كلمة استرداد احتياطية (عند نسيان الرمز)',
                    hintText: 'مثال: دمشق',
                    filled: true,
                    fillColor: const Color(0xFFF4F6F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تفعيل الفتح بالبصمة / قفل الهاتف',
                      style: TextStyle(fontSize: 13)),
                  value: bio,
                  onChanged: (v) => setSt(() => bio = v),
                ),
              ],
            ),
          ),
          actions: [
            if (_pinCode != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _pinCode = null;
                    _isLocked = false;
                  });
                  _saveSecurity();
                  Navigator.pop(ctx);
                  _snack('تم إيقاف قفل التطبيق');
                },
                child: const Text('إلغاء القفل',
                    style: TextStyle(color: Colors.red)),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('تراجع')),
            FilledButton(
              onPressed: () {
                final cleanPin = _normNum(pinCtrl.text.trim());
                if (!RegExp(r'^\d{4}$').hasMatch(cleanPin)) {
                  _snack('الرجاء إدخال رمز مكوّن من 4 أرقام بالضبط');
                  return;
                }
                setState(() {
                  _pinCode = cleanPin;
                  _recoveryWord = recCtrl.text.trim();
                  _useBiometrics = bio;
                });
                _saveSecurity();
                Navigator.pop(ctx);
                _snack('تم تفعيل حماية التطبيق بالرمز السري والبصمة');
              },
              child: const Text('حفظ التفعيل'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSecurityAndBackupCenter() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetSt) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_rounded, color: Color(0xFF0F6E6E)),
                      SizedBox(width: 8),
                      Text(
                        'مركز الحماية والنسخ الاحتياطي',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (_lastBackupDateStr != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'آخر نسخة احتياطية: $_lastBackupDateStr',
                      style:
                          const TextStyle(fontSize: 12, color: Color(0xFF1B8A5A)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text('النسخ الاحتياطي والاستعادة',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6B7A8C))),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    color: const Color(0xFFF4F6F9),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.cloud_upload_rounded,
                              color: Color(0xFF0F6E6E)),
                          title: const Text('تصدير ومشاركة نسخة احتياطية شاملة',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5)),
                          subtitle: const Text(
                              'تشمل الحسابات والعمليات وصور الإيصالات (واتساب / Drive)',
                              style: TextStyle(fontSize: 11.5)),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _exportFullBackup();
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.folder_open_rounded,
                              color: Color(0xFF2B6CB0)),
                          title: const Text('استعادة نسخة احتياطية من ملف',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5)),
                          subtitle: const Text(
                              'اختيار ملف نسخة محفوظ سابقاً على الهاتف',
                              style: TextStyle(fontSize: 11.5)),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _importExternalBackup();
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.save_rounded,
                              color: Color(0xFF1B8A5A)),
                          title: const Text('حفظ نقطة استعادة محلية فورية',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5)),
                          subtitle: Text(
                              _hasLocalRestorePoint
                                  ? 'توجد نقطة محلية جاهزة — اضغط لتحديثها'
                                  : 'حفظ سريع داخل ذاكرة التطبيق',
                              style: const TextStyle(fontSize: 11.5)),
                          trailing: _hasLocalRestorePoint
                              ? TextButton(
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    _restoreFromLocalPoint();
                                  },
                                  child: const Text('استرجاع'),
                                )
                              : null,
                          onTap: () async {
                            await _saveLocalRestorePoint();
                            setSheetSt(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('حماية وقفل التطبيق',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6B7A8C))),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    color: const Color(0xFFF4F6F9),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            _pinCode != null
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            color: _pinCode != null
                                ? const Color(0xFF1B8A5A)
                                : Colors.orange.shade800,
                          ),
                          title: Text(
                            _pinCode != null
                                ? 'القفل مفعّل (رمز سري + بصمة)'
                                : 'تفعيل قفل التطبيق بالرمز والبصمة',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                          subtitle: Text(
                            _pinCode != null
                                ? 'اضغط لتغيير الرمز أو إيقاف القفل'
                                : 'حماية حساباتك من التطفل عند فتح التطبيق',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _showSetPinDialog();
                          },
                        ),
                        if (_pinCode != null) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.phonelink_lock_rounded,
                                color: Color(0xFFD64545)),
                            title: const Text('قفل التطبيق الآن فوراً',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5)),
                            onTap: () {
                              Navigator.pop(sheetCtx);
                              setState(() {
                                _isLocked = true;
                                _enteredPin = '';
                                _pinError = '';
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportHtmlPdf({
    required String html,
    required String filePrefix,
    required String docTitle,
    required bool share,
  }) async {
    bool open = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('جاري إنشاء ملف PDF...'),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      _suspendAutoLock = true;
      final Uint8List bytes =
          await Printing.convertHtml(format: PdfPageFormat.a4, html: html);
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        open = false;
      }
      final n = DateTime.now();
      final name =
          '${filePrefix}_${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}_${n.hour}${n.minute}.pdf';
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: name);
      } else {
        await Printing.layoutPdf(
            name: docTitle,
            format: PdfPageFormat.a4,
            onLayout: (_) async => bytes);
      }
      _suspendAutoLock = false;
    } catch (e) {
      _suspendAutoLock = false;
      if (open && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      _snack('تعذّر تصدير PDF: $e');
    }
  }

  String _normNum(String s) {
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    for (int i = 0; i < 10; i++) {
      s = s.replaceAll(ar[i], en[i]);
    }
    return s;
  }

  String _normTxt(String s) => _normNum(s)
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase();

  void _snack(String msg, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(msg),
      action: action,
    ));
  }

  Widget _currencySwitch(String selected, ValueChanged<String> onChanged) {
    Widget btn(String code, String text) {
      final active = selected == code;
      return Expanded(
        child: InkWell(
          onTap: () => onChanged(code),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? const Color(0xFF0F6E6E) : const Color(0xFFF4F6F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? const Color(0xFF0F6E6E) : Colors.grey.shade300,
              ),
            ),
            child: Center(
              child: Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: active ? Colors.white : const Color(0xFF1A2530),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        btn(kSYP, 'ليرة سورية (SYP)'),
        const SizedBox(width: 8),
        btn(kUSD, 'دولار (USD)'),
      ],
    );
  }

  Future<void> _showRateAndCurrencyDialog() async {
    String baseSel = _baseCurrency;
    String boxSel = _isMaster ? _baseCurrency : _curBox.currency;
    final rateCtrl =
        TextEditingController(text: fmtNum(_usdToSypRate).replaceAll(',', ''));

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('سعر الصرف والعملة (SYP / USD)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('سعر صرف الدولار بالليرة السورية (قابل للتعديل):',
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7A8C))),
                const SizedBox(height: 6),
                TextField(
                  controller: rateCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixText: '1 دولار = ',
                    suffixText: 'ليرة سورية',
                    filled: true,
                    fillColor: const Color(0xFFF4F6F9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('عملة عرض المحصلة في الصندوق الرئيسي:',
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7A8C))),
                const SizedBox(height: 6),
                _currencySwitch(baseSel, (v) => setSt(() => baseSel = v)),
                if (!_isMaster) ...[
                  const SizedBox(height: 14),
                  const Divider(),
                  Text('عملة حساب "${_curBox.name}":',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  _currencySwitch(boxSel, (v) => setSt(() => boxSel = v)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final r = double.tryParse(
                    _normNum(rateCtrl.text.trim().replaceAll(',', '')));
                if (r == null || r <= 0) {
                  _snack('أدخل سعر صرف صحيح أكبر من صفر');
                  return;
                }
                setState(() {
                  _usdToSypRate = r;
                  _baseCurrency = baseSel;
                  if (!_isMaster) _curBox.currency = boxSel;
                });
                _saveData();
                Navigator.pop(ctx);
                _snack('تم حفظ السعر: 1 دولار = ${fmtNum(_usdToSypRate)} ليرة');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddOrEditBoxDialog({CashBox? editBox}) async {
    final nameCtrl = TextEditingController(text: editBox?.name ?? '');
    String curr = editBox?.currency ?? kSYP;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(editBox == null ? 'إضافة حساب جديد' : 'تعديل الحساب'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'اسم الحساب',
                  hintText: 'مثال: صندوق الليرة أو صندوق الدولار',
                  filled: true,
                  fillColor: const Color(0xFFF4F6F9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('عملة هذا الحساب:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _currencySwitch(curr, (v) => setSt(() => curr = v)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                final n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                setState(() {
                  if (editBox == null) {
                    _boxes.add(CashBox(name: n, currency: curr));
                    _selectedBoxIndex = _boxes.length - 1;
                    _selectedFilter = 0;
                  } else {
                    editBox.name = n;
                    editBox.currency = curr;
                  }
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

  void _executeTransfer({
    required CashBox fromBox,
    required CashBox toBox,
    required double amount,
    required double rate,
    String? note,
  }) {
    final now = DateTime.now();
    final gid = 'tr_${now.microsecondsSinceEpoch}';
    final inAmt = convertAmount(amount, fromBox.currency, toBox.currency, rate);
    final rateInfo = fromBox.currency != toBox.currency
        ? 'سعر الصرف: 1\$ = ${fmtNum(rate)} ل.س'
        : '';
    final clean = (note ?? '').trim();
    final fullNote = clean.isNotEmpty && rateInfo.isNotEmpty
        ? '$clean ($rateInfo)'
        : (clean.isNotEmpty ? clean : (rateInfo.isNotEmpty ? rateInfo : null));

    setState(() {
      _usdToSypRate = rate;
      fromBox.items.insert(
        0,
        TransactionItem(
          id: '${gid}_out',
          title: 'تحويل إلى ${toBox.name}',
          amount: amount,
          isIncome: false,
          date: now,
          isTransfer: true,
          transferGroupId: gid,
          peerBoxName: toBox.name,
          note: fullNote,
        ),
      );
      toBox.items.insert(
        0,
        TransactionItem(
          id: '${gid}_in',
          title: 'تحويل من ${fromBox.name}',
          amount: inAmt,
          isIncome: true,
          date: now,
          isTransfer: true,
          transferGroupId: gid,
          peerBoxName: fromBox.name,
          note: fullNote,
        ),
      );
      _controller.clear();
    });
    _saveData();
    _snack(
      'تم تحويل ${fmtNum(amount)} ${fromBox.currency} إلى ${fmtNum(inAmt)} ${toBox.currency}',
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () {
          setState(() {
            fromBox.items.removeWhere((e) => e.transferGroupId == gid);
            toBox.items.removeWhere((e) => e.transferGroupId == gid);
          });
          _saveData();
        },
      ),
    );
  }

  Future<void> _showTransferDialog(
      {double? initAmt, int? initFrom, String? initNote}) async {
    if (_boxes.length < 2) {
      final otherCurr = _boxes.first.currency == kUSD ? kSYP : kUSD;
      final otherName = otherCurr == kSYP ? 'حساب الليرة' : 'حساب الدولار';
      setState(() => _boxes.add(CashBox(name: otherName, currency: otherCurr)));
      _saveData();
    }

    int fromIdx =
        initFrom ?? (_isMaster ? 0 : _selectedBoxIndex.clamp(0, _boxes.length - 1));
    int toIdx = fromIdx == 0 ? 1 : 0;
    final amtCtrl = TextEditingController(
        text: initAmt != null ? fmtNum(initAmt).replaceAll(',', '') : '');
    final rateCtrl =
        TextEditingController(text: fmtNum(_usdToSypRate).replaceAll(',', ''));
    final noteCtrl = TextEditingController(text: initNote ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) {
          final fBox = _boxes[fromIdx];
          final tBox = _boxes[toIdx];
          final amt = double.tryParse(
                  _normNum(amtCtrl.text.trim().replaceAll(',', ''))) ??
              0;
          final r = double.tryParse(
                  _normNum(rateCtrl.text.trim().replaceAll(',', ''))) ??
              _usdToSypRate;
          final converted = convertAmount(amt, fBox.currency, tBox.currency, r);

          Widget boxDrop(int val, ValueChanged<int> onChg) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: val,
                  isExpanded: true,
                  items: List.generate(_boxes.length, (i) {
                    final b = _boxes[i];
                    return DropdownMenuItem(
                      value: i,
                      child: Text(
                        '${b.name} (${fmtSigned(b.balance, b.currency)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }),
                  onChanged: (v) {
                    if (v != null) onChg(v);
                  },
                ),
              ),
            );
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('تحويل وتصريف بين الحسابات'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('من حساب:', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  boxDrop(fromIdx, (v) {
                    setSt(() {
                      if (v == toIdx) toIdx = fromIdx;
                      fromIdx = v;
                    });
                  }),
                  const SizedBox(height: 10),
                  const Text('إلى حساب:', style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  boxDrop(toIdx, (v) {
                    setSt(() {
                      if (v == fromIdx) fromIdx = toIdx;
                      toIdx = v;
                    });
                  }),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amtCtrl,
                    autofocus: initAmt == null,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setSt(() {}),
                    decoration: InputDecoration(
                      labelText: 'المبلغ (${fBox.currency})',
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (fBox.currency != tBox.currency) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: rateCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setSt(() {}),
                      decoration: InputDecoration(
                        labelText: 'سعر الصرف (1 دولار = كم ليرة)',
                        filled: true,
                        fillColor: const Color(0xFFF4F6F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (amt > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEBF4FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'سيُقيّد في "${tBox.name}": ${fmtNum(converted)} ${tBox.currency}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFF2B6CB0)),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: 'ملاحظة (اختياري)',
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                onPressed: () {
                  if (amt <= 0 || r <= 0) {
                    _snack('تأكد من إدخال المبلغ وسعر الصرف بشكل صحيح');
                    return;
                  }
                  Navigator.pop(ctx);
                  _executeTransfer(
                    fromBox: fBox,
                    toBox: tBox,
                    amount: amt,
                    rate: r,
                    note: noteCtrl.text,
                  );
                },
                child: const Text('تأكيد التحويل'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showExportPdfSheet() async {
    bool allBoxes = _isMaster;
    String pdfCurr = _isMaster ? _baseCurrency : _curBox.currency;
    int period = 0;
    DateTime cStart = DateTime.now().subtract(const Duration(days: 30));
    DateTime cEnd = DateTime.now();
    bool withReceipts = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSt) {
          Future<void> doExport(bool share) async {
            Navigator.pop(sheetCtx);
            final now = DateTime.now();
            DateTime? s;
            DateTime? e;
            String pLabel = 'كل الأوقات';
            if (period == 1) {
              s = DateTime(now.year, now.month, now.day);
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLabel = 'اليوم (${fmtDate(now)})';
            } else if (period == 2) {
              s = DateTime(now.year, now.month, now.day)
                  .subtract(const Duration(days: 6));
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLabel = 'آخر 7 أيام';
            } else if (period == 3) {
              s = DateTime(now.year, now.month, 1);
              e = DateTime(now.year, now.month, now.day, 23, 59, 59);
              pLabel = 'هذا الشهر';
            } else if (period == 4) {
              s = DateTime(cStart.year, cStart.month, cStart.day);
              e = DateTime(cEnd.year, cEnd.month, cEnd.day, 23, 59, 59);
              pLabel = '${fmtDate(s)} إلى ${fmtDate(e)}';
            }

            var list = _getEntries(allBoxes);
            if (s != null && e != null) {
              list = list
                  .where(
                      (x) => !x.item.date.isBefore(s!) && !x.item.date.isAfter(e!))
                  .toList();
            }

            final sumCurr = (pdfCurr == kSYP || pdfCurr == kUSD)
                ? pdfCurr
                : (allBoxes ? _baseCurrency : _curBox.currency);

            double inc = 0, exp = 0, net = 0;
            for (final x in list) {
              final v = convertAmount(
                  x.item.amount, x.box.currency, sumCurr, _usdToSypRate);
              if (x.item.isTransfer) {
                if (!allBoxes) net += x.item.isIncome ? v : -v;
              } else if (x.item.isIncome) {
                inc += v;
                net += v;
              } else {
                exp += v;
                net -= v;
              }
            }

            final actual = allBoxes
                ? _boxes.fold(
                    0.0, (a, b) => a + b.balanceIn(sumCurr, _usdToSypRate))
                : _curBox.balanceIn(sumCurr, _usdToSypRate);
            final title = allBoxes
                ? 'التقرير الشامل الموحّد — الصندوق الرئيسي'
                : 'كشف حساب: ${_curBox.name}';

            final html = buildStatementHtml(
              isMaster: allBoxes,
              title: title,
              period: pLabel,
              mode: pdfCurr,
              sumCurr: sumCurr,
              rate: _usdToSypRate,
              sumInc: inc,
              sumExp: exp,
              sumNet: net,
              actualBal: actual,
              boxes: _boxes,
              entries: list,
              withReceipts: withReceipts,
            );

            await _exportHtmlPdf(
              html: html,
              filePrefix: 'daftari_$sumCurr',
              docTitle: title,
              share: share,
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.picture_as_pdf_rounded,
                            color: Color(0xFFD64545)),
                        SizedBox(width: 8),
                        Text('تصدير كشف حساب PDF',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!_isMaster) ...[
                      const Text('نطاق الكشف:',
                          style:
                              TextStyle(fontSize: 12, color: Color(0xFF6B7A8C))),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ChoiceChip(
                            label:
                                Text('${_curBox.name} (${_curBox.currency})'),
                            selected: !allBoxes,
                            onSelected: (_) => setSt(() => allBoxes = false),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('كل الحسابات معاً'),
                            selected: allBoxes,
                            onSelected: (_) => setSt(() => allBoxes = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'اختر عملة هذا الملف (الصرف: 1\$ = ${fmtNum(_usdToSypRate)} ل.س):',
                      style:
                          const TextStyle(fontSize: 12, color: Color(0xFF6B7A8C)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('ليرة سورية (SYP)'),
                          selected: pdfCurr == kSYP,
                          onSelected: (_) => setSt(() => pdfCurr = kSYP),
                        ),
                        ChoiceChip(
                          label: const Text('دولار (USD)'),
                          selected: pdfCurr == kUSD,
                          onSelected: (_) => setSt(() => pdfCurr = kUSD),
                        ),
                        ChoiceChip(
                          label: const Text('عملة كل حساب الأصلية'),
                          selected: pdfCurr == 'ORIG',
                          onSelected: (_) => setSt(() => pdfCurr = 'ORIG'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('الفترة الزمنية:',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF6B7A8C))),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in [
                          (0, 'الكل'),
                          (1, 'اليوم'),
                          (2, 'آخر 7 أيام'),
                          (3, 'هذا الشهر'),
                          (4, 'مخصص'),
                        ])
                          ChoiceChip(
                            label: Text(p.$2),
                            selected: period == p.$1,
                            onSelected: (_) => setSt(() => period = p.$1),
                          ),
                      ],
                    ),
                    if (period == 4) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: cStart,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (d != null) setSt(() => cStart = d);
                              },
                              child: Text('من: ${fmtDate(cStart)}',
                                  style: const TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: cEnd,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (d != null) setSt(() => cEnd = d);
                              },
                              child: Text('إلى: ${fmtDate(cEnd)}',
                                  style: const TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('إرفاق صور الإيصالات في نهاية الملف',
                          style: TextStyle(fontSize: 13)),
                      value: withReceipts,
                      onChanged: (v) => setSt(() => withReceipts = v),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => doExport(true),
                            icon: const Icon(Icons.share_rounded, size: 18),
                            label: const Text('مشاركة PDF'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => doExport(false),
                            icon: const Icon(Icons.print_rounded, size: 18),
                            label: const Text('معاينة / حفظ'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _processCommand(String raw) async {
    final text = _normNum(raw.trim());
    if (text.isEmpty) return;
    final m = RegExp(r'\d+(\.\d+)?').firstMatch(text);
    if (m == null) {
      _snack('أدخل رقماً مع العملية، مثل: صرفت 500 خبز أو قبضت 100 مبيعات');
      return;
    }
    final amt = double.tryParse(m.group(0)!) ?? 0;
    if (amt <= 0) return;

    final norm = _normTxt(text);
    if (['حولت', 'تحويل', 'حول', 'انقل', 'نقل', 'تصريف']
        .any((w) => norm.contains(w))) {
      await _showTransferDialog(initAmt: amt, initNote: raw.trim());
      return;
    }

    final isInc = [
      'دخل',
      'داخل',
      'قبضت',
      'قبض',
      'ايراد',
      'مبيعات',
      'ربح',
      'له',
      'وارد',
      'استلمت',
      'وصلني'
    ].any((w) => norm.contains(w));

    CashBox target;
    if (_isMaster) {
      if (_boxes.length == 1) {
        target = _boxes.first;
      } else {
        final chosen = await showModalBottomSheet<CashBox>(
          context: context,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
          builder: (sCtx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('اختر الحساب لتسجيل العملية',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                ..._boxes.map((b) => ListTile(
                      title: Text('${b.name} (${b.currency})'),
                      trailing: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(fmtSigned(b.balance, b.currency)),
                      ),
                      onTap: () => Navigator.pop(sCtx, b),
                    )),
              ],
            ),
          ),
        );
        if (chosen == null || !mounted) return;
        target = chosen;
      }
    } else {
      target = _curBox;
    }

    setState(() {
      target.items.insert(
        0,
        TransactionItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: raw.trim(),
          amount: amt,
          isIncome: isInc,
          date: DateTime.now(),
        ),
      );
      _controller.clear();
    });
    _saveData();
  }

  void _syncTransferMeta(TransactionItem item) {
    final gid = item.transferGroupId;
    if (!item.isTransfer || gid == null) return;
    for (final b in _boxes) {
      for (final it in b.items) {
        if (it.transferGroupId == gid && it.id != item.id) {
          it.note = item.note;
          it.receiptPath = item.receiptPath;
        }
      }
    }
  }

  void _deleteItem(CashBox box, TransactionItem item) {
    if (item.isTransfer && item.transferGroupId != null) {
      final gid = item.transferGroupId!;
      setState(() {
        for (final b in _boxes) {
          b.items.removeWhere((e) => e.transferGroupId == gid);
        }
      });
    } else {
      setState(() => box.items.remove(item));
    }
    _saveData();
    _snack('تم حذف العملية');
  }

  Future<void> _editNote(TransactionItem item) async {
    final ctrl = TextEditingController(text: item.note ?? '');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ملاحظة العملية'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'اكتب ملاحظة...'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              setState(() {
                final t = ctrl.text.trim();
                item.note = t.isEmpty ? null : t;
                _syncTransferMeta(item);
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

  Future<void> _pickReceipt(TransactionItem item, ImageSource src) async {
    try {
      _suspendAutoLock = true;
      final picked = await _picker.pickImage(source: src, imageQuality: 80);
      _suspendAutoLock = false;
      if (picked != null && mounted) {
        final dir = await getApplicationDocumentsDirectory();
        final rDir = Directory('${dir.path}/receipts');
        if (!await rDir.exists()) await rDir.create(recursive: true);
        final dest =
            '${rDir.path}/rec_${DateTime.now().microsecondsSinceEpoch}.jpg';
        await File(picked.path).copy(dest);
        setState(() {
          item.receiptPath = dest;
          _syncTransferMeta(item);
        });
        _saveData();
      }
    } catch (_) {
      _suspendAutoLock = false;
      _snack('تعذّر فتح الكاميرا أو المعرض');
    }
  }

  Future<void> _receiptTap(TransactionItem item) async {
    final p = item.receiptPath;
    if (p != null && File(p).existsSync()) {
      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: InteractiveViewer(child: Image.file(File(p))),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickReceipt(item, ImageSource.camera);
                    },
                    child: const Text('تغيير'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        item.receiptPath = null;
                        _syncTransferMeta(item);
                      });
                      _saveData();
                      Navigator.pop(ctx);
                    },
                    child:
                        const Text('حذف', style: TextStyle(color: Colors.red)),
                  ),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('إغلاق')),
                ],
              ),
            ],
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('تصوير بالكاميرا'),
              onTap: () {
                Navigator.pop(ctx);
                _pickReceipt(item, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('اختيار من المعرض'),
              onTap: () {
                Navigator.pop(ctx);
                _pickReceipt(item, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveSnapshotDialog() async {
    DateTime d = DateTime.now();
    final lbl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          title: const Text('حفظ الرصيد بتاريخ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_rounded),
                title: Text(fmtDate(d)),
                subtitle: const Text('اضغط لتغيير التاريخ'),
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: d,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (p != null) setSt(() => d = p);
                },
              ),
              TextField(
                controller: lbl,
                decoration:
                    const InputDecoration(hintText: 'بيان اختياري (مثل: جرد)'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                setState(() {
                  _snapshots.add(BalanceSnapshot(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    date: d,
                    label: lbl.text.trim(),
                    baseCurrency: _baseCurrency,
                    usdToSypRate: _usdToSypRate,
                    totalBalance: _allBalance,
                    totalIncome: _allIncome,
                    totalExpense: _allExpense,
                  ));
                  _snapshots.sort((a, b) => b.date.compareTo(a.date));
                });
                _saveData();
                Navigator.pop(ctx);
                _snack('تم حفظ الرصيد بتاريخ ${fmtDate(d)}');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openComparisonSheet() async {
    String viewCurr = _baseCurrency;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) => SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('سجل ومقارنة الأرصدة',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                      ),
                      TextButton.icon(
                        onPressed: () => setSt(
                            () => viewCurr = viewCurr == kSYP ? kUSD : kSYP),
                        icon: const Icon(Icons.sync_alt_rounded, size: 16),
                        label: Text(viewCurr),
                      ),
                      if (_snapshots.isNotEmpty)
                        IconButton(
                          tooltip: 'تصدير المقارنة PDF',
                          icon: const Icon(Icons.picture_as_pdf_rounded,
                              color: Color(0xFFD64545)),
                          onPressed: () {
                            Navigator.pop(ctx);
                            final html = buildComparisonHtml(
                              snapshots: _snapshots,
                              curr: viewCurr,
                              fallbackRate: _usdToSypRate,
                            );
                            _exportHtmlPdf(
                              html: html,
                              filePrefix: 'daftari_compare_$viewCurr',
                              docTitle: 'تقرير مقارنة الأرصدة ($viewCurr)',
                              share: true,
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _snapshots.isEmpty
                        ? const Center(child: Text('لا توجد أرصدة محفوظة بعد'))
                        : ListView.builder(
                            controller: scrollCtrl,
                            itemCount: _snapshots.length,
                            itemBuilder: (_, i) {
                              final s = _snapshots[i];
                              final val = s.balIn(viewCurr, _usdToSypRate);
                              final prev = i + 1 < _snapshots.length
                                  ? _snapshots[i + 1]
                                      .balIn(viewCurr, _usdToSypRate)
                                  : null;
                              final diff = prev != null ? val - prev : null;
                              return Card(
                                child: ListTile(
                                  title: Text(
                                      '${fmtDate(s.date)} ${s.label.isEmpty ? '' : '(${s.label})'}'),
                                  subtitle: Text(
                                      'الصرف وقتها: 1\$ = ${fmtNum(s.usdToSypRate)} ل.س'),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          fmtSigned(val, viewCurr),
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: val < 0
                                                ? Colors.red
                                                : const Color(0xFF1B8A5A),
                                          ),
                                        ),
                                      ),
                                      if (diff != null)
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            'الفرق: ${fmtSigned(diff, viewCurr)}',
                                            style:
                                                const TextStyle(fontSize: 11),
                                          ),
                                        ),
                                    ],
                                  ),
                                  onLongPress: () {
                                    setState(() => _snapshots.removeAt(i));
                                    _saveData();
                                    setSt(() {});
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleMic() async {
    if (!_isListening) {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (ok) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'ar_SA',
          onResult: (r) {
            if (!mounted) return;
            setState(() => _controller.text = r.recognizedWords);
            if (r.finalResult && r.recognizedWords.isNotEmpty) {
              setState(() => _isListening = false);
              _processCommand(r.recognizedWords);
            }
          },
        );
      } else {
        _snack('تأكد من صلاحية الميكروفون');
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  Widget _buildLockScreen() {
    Widget keyBtn(String label, {VoidCallback? onTap, IconData? icon}) {
      return InkWell(
        onTap: onTap ?? () => _onPinDigitTap(label),
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(12),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: icon != null
              ? Icon(icon, size: 26, color: const Color(0xFF0F6E6E))
              : Text(
                  label,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A2530),
                  ),
                ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F6E6E).withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_rounded,
                      size: 42, color: Color(0xFF0F6E6E)),
                ),
                const SizedBox(height: 14),
                const Text(
                  'دفتري محمي',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'أدخل الرمز السري أو استخدم البصمة للمتابعة',
                  style: TextStyle(fontSize: 13, color: Color(0xFF6B7A8C)),
                ),
                const SizedBox(height: 22),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final filled = i < _enteredPin.length;
                      return Container(
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled
                              ? const Color(0xFF0F6E6E)
                              : Colors.grey.shade300,
                        ),
                      );
                    }),
                  ),
                ),
                if (_pinError.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_pinError,
                      style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
                const SizedBox(height: 26),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    children: [
                      for (final row in const [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              keyBtn(row[0]),
                              const SizedBox(width: 22),
                              keyBtn(row[1]),
                              const SizedBox(width: 22),
                              keyBtn(row[2]),
                            ],
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          keyBtn(
                            '',
                            icon: Icons.fingerprint_rounded,
                            onTap: _tryBiometricUnlock,
                          ),
                          const SizedBox(width: 22),
                          keyBtn('0'),
                          const SizedBox(width: 22),
                          keyBtn(
                            '',
                            icon: Icons.backspace_outlined,
                            onTap: () {
                              if (_enteredPin.isNotEmpty) {
                                setState(() => _enteredPin = _enteredPin
                                    .substring(0, _enteredPin.length - 1));
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (_useBiometrics && _biometricAvailable)
                  TextButton.icon(
                    onPressed: _tryBiometricUnlock,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: const Text('فتح بالبصمة'),
                  ),
                if ((_recoveryWord ?? '').trim().isNotEmpty)
                  TextButton(
                    onPressed: _showForgotPinDialog,
                    child: const Text('نسيت الرمز السري؟'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isLocked) {
      return _buildLockScreen();
    }

    final dispCurr = _isMaster ? _baseCurrency : _curBox.currency;
    final dispBal = _isMaster ? _allBalance : _curBox.balance;
    final dispInc = _isMaster ? _allIncome : _curBox.totalIncome;
    final dispExp = _isMaster ? _allExpense : _curBox.totalExpense;
    final otherCurr = dispCurr == kUSD ? kSYP : kUSD;
    final equivBal = convertAmount(dispBal, dispCurr, otherCurr, _usdToSypRate);
    final isNeg = dispBal < 0;
    final entries = _filteredEntries;

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _showRateAndCurrencyDialog,
          borderRadius: BorderRadius.circular(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('دفتري',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              Text(
                '1\$ = ${fmtNum(_usdToSypRate)} ل.س ✎',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F6E6E),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (_pinCode != null)
            IconButton(
              tooltip: 'قفل فوري',
              onPressed: () => setState(() {
                _isLocked = true;
                _enteredPin = '';
                _pinError = '';
              }),
              icon: const Icon(Icons.lock_outline_rounded,
                  color: Color(0xFF1A2530)),
            ),
          IconButton(
            tooltip: 'الحماية والنسخ الاحتياطي',
            onPressed: _showSecurityAndBackupCenter,
            icon: const Icon(Icons.shield_outlined, color: Color(0xFF0F6E6E)),
          ),
          IconButton(
            tooltip: 'كشف حساب PDF',
            onPressed: _showExportPdfSheet,
            icon: const Icon(Icons.picture_as_pdf_rounded,
                color: Color(0xFFD64545)),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'backup') _showSecurityAndBackupCenter();
              if (v == 'pdf') _showExportPdfSheet();
              if (v == 'rate') _showRateAndCurrencyDialog();
              if (v == 'transfer') _showTransferDialog();
              if (v == 'edit' && !_isMaster) {
                _showAddOrEditBoxDialog(editBox: _curBox);
              }
              if (v == 'del' && !_isMaster && _boxes.length > 1) {
                setState(() {
                  _boxes.removeAt(_selectedBoxIndex);
                  _selectedBoxIndex = -1;
                });
                _saveData();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'backup',
                  child: Text('الحماية والنسخ الاحتياطي الشامل')),
              const PopupMenuItem(
                  value: 'pdf', child: Text('تصدير كشف حساب PDF')),
              const PopupMenuItem(
                  value: 'rate', child: Text('تعديل سعر الصرف (1\$ / ل.س)')),
              const PopupMenuItem(
                  value: 'transfer', child: Text('تحويل بين الحسابات')),
              if (!_isMaster)
                const PopupMenuItem(
                    value: 'edit', child: Text('تعديل اسم وعملة الحساب')),
              if (!_isMaster && _boxes.length > 1)
                const PopupMenuItem(
                  value: 'del',
                  child:
                      Text('حذف الحساب', style: TextStyle(color: Colors.red)),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط الحسابات
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _boxes.length + 2,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return ChoiceChip(
                    label: Text(
                        'الرئيسي (${fmtSigned(_allBalance, _baseCurrency)})'),
                    selected: _isMaster,
                    onSelected: (_) {
                      setState(() {
                        _selectedBoxIndex = -1;
                        _selectedFilter = 0;
                      });
                      _saveData();
                    },
                  );
                }
                if (i == _boxes.length + 1) {
                  return ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('حساب جديد'),
                    onPressed: () => _showAddOrEditBoxDialog(),
                  );
                }
                final idx = i - 1;
                final b = _boxes[idx];
                return ChoiceChip(
                  label:
                      Text('${b.name} (${fmtSigned(b.balance, b.currency)})'),
                  selected: _selectedBoxIndex == idx,
                  onSelected: (_) {
                    setState(() {
                      _selectedBoxIndex = idx;
                      _selectedFilter = 0;
                    });
                    _saveData();
                  },
                );
              },
            ),
          ),

          // البطاقة الرئيسية
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isNeg
                    ? const [Color(0xFF8B1E24), Color(0xFFC53030)]
                    : const [Color(0xFF0B4F54), Color(0xFF148277)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        _isMaster ? 'الصندوق الرئيسي (المحصلة)' : _curBox.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        if (_isMaster) {
                          setState(() => _baseCurrency =
                              _baseCurrency == kSYP ? kUSD : kSYP);
                          _saveData();
                        } else {
                          _showAddOrEditBoxDialog(editBox: _curBox);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _isMaster
                              ? 'تبديل لـ $otherCurr ⇄'
                              : 'عملة الحساب: $dispCurr ✎',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: FittedBox(
                    child: Text(
                      fmtSigned(dispBal, dispCurr),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '≈ ${fmtSigned(equivBal, otherCurr)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text('الدخل: ${fmtNum(dispInc)} $dispCurr',
                          style: const TextStyle(
                              color: Color(0xFF9AE6B4),
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ),
                    Expanded(
                      child: Text('المصاريف: ${fmtNum(dispExp)} $dispCurr',
                          style: const TextStyle(
                              color: Color(0xFFFEB2B2),
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final btn in [
                      (
                        Icons.swap_horiz_rounded,
                        'تحويل',
                        () => _showTransferDialog()
                      ),
                      (Icons.bookmark_add_outlined, 'حفظ', _saveSnapshotDialog),
                      (
                        Icons.compare_arrows_rounded,
                        'مقارنة (${_snapshots.length})',
                        _openComparisonSheet
                      ),
                      (
                        Icons.picture_as_pdf_rounded,
                        'كشف PDF',
                        _showExportPdfSheet
                      ),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            onTap: btn.$3,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(btn.$1, color: Colors.white, size: 14),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      btn.$2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // فلاتر العمليات
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final f in [
                  (0, 'الكل'),
                  (1, 'الدخل'),
                  (2, 'المصاريف'),
                  (3, 'التحويلات'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(f.$2),
                      selected: _selectedFilter == f.$1,
                      onSelected: (_) => setState(() => _selectedFilter = f.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // قائمة العمليات
          Expanded(
            child: entries.isEmpty
                ? const Center(child: Text('لا توجد عمليات مسجلة بعد'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final b = entries[i].box;
                      final it = entries[i].item;
                      final col = it.isTransfer
                          ? const Color(0xFF2B6CB0)
                          : (it.isIncome
                              ? const Color(0xFF1B8A5A)
                              : const Color(0xFFD64545));
                      final hasNote = (it.note ?? '').trim().isNotEmpty;
                      final hasRec = it.receiptPath != null &&
                          File(it.receiptPath!).existsSync();
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  it.isTransfer
                                      ? Icons.swap_horiz_rounded
                                      : (it.isIncome
                                          ? Icons.arrow_downward_rounded
                                          : Icons.arrow_upward_rounded),
                                  color: col,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(it.title,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      Text(
                                        '${b.name} (${b.currency}) • ${fmtDateTime(it.date)}',
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    '${it.isIncome ? '+' : '-'}${fmtNum(it.amount)} ${b.currency}',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: col),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      size: 19, color: Colors.grey),
                                  onPressed: () => _deleteItem(b, it),
                                ),
                              ],
                            ),
                            if (hasNote)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text('📝 ${it.note}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF744210))),
                              ),
                            const Divider(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: () => _editNote(it),
                                    icon: const Icon(Icons.note_alt_outlined,
                                        size: 16),
                                    label: Text(
                                        hasNote ? 'تعديل الملاحظة' : 'ملاحظة',
                                        style: const TextStyle(fontSize: 12)),
                                  ),
                                ),
                                Expanded(
                                  child: TextButton.icon(
                                    onPressed: () => _receiptTap(it),
                                    icon: Icon(
                                        hasRec
                                            ? Icons.receipt_long
                                            : Icons.camera_alt_outlined,
                                        size: 16),
                                    label: Text(
                                        hasRec ? 'عرض الإيصال' : 'تصوير إيصال',
                                        style: const TextStyle(fontSize: 12)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          // شريط الإدخال
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onSubmitted: _processCommand,
                      decoration: InputDecoration(
                        hintText: _isMaster
                            ? 'سجّل عملية أو تحويل...'
                            : 'سجّل في ${_curBox.name} (${_curBox.currency})...',
                        filled: true,
                        fillColor: const Color(0xFFF1F4F8),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    onPressed: () => _processCommand(_controller.text),
                    icon: const Icon(Icons.send_rounded),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor:
                          _isListening ? Colors.red : const Color(0xFF0F6E6E),
                    ),
                    onPressed: _toggleMic,
                    icon: Icon(_isListening ? Icons.stop : Icons.mic),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
