import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const DaftariApp());
}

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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F6E6E),
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F6F9),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
      },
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

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString())
          .toString(),
      title: (json['title'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      isIncome: json['isIncome'] == true,
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      isTransfer: json['isTransfer'] == true,
      transferGroupId: json['transferGroupId']?.toString(),
      peerBoxName: json['peerBoxName']?.toString(),
      note: json['note']?.toString(),
      receiptPath: json['receiptPath']?.toString(),
    );
  }
}

class CashBox {
  String name;
  String currency;
  double rateToBase; // قيمة وحدة واحدة من عملة الصندوق بالعملة الأساسية
  final List<TransactionItem> items;

  CashBox({
    required this.name,
    this.currency = 'USD',
    this.rateToBase = 1.0,
    List<TransactionItem>? items,
  }) : items = items ?? [];

  double get totalIncome => items
      .where((e) => e.isIncome && !e.isTransfer)
      .fold(0.0, (sum, e) => sum + e.amount);

  double get totalExpense => items
      .where((e) => !e.isIncome && !e.isTransfer)
      .fold(0.0, (sum, e) => sum + e.amount);

  double get balance => items.fold(
        0.0,
        (sum, e) => sum + (e.isIncome ? e.amount : -e.amount),
      );

  double get baseIncome => totalIncome * rateToBase;
  double get baseExpense => totalExpense * rateToBase;
  double get baseBalance => balance * rateToBase;

  Map<String, dynamic> toJson() => {
        'name': name,
        'currency': currency,
        'rateToBase': rateToBase,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory CashBox.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    final rate = (json['rateToBase'] as num?)?.toDouble() ?? 1.0;
    return CashBox(
      name: (json['name'] ?? 'صندوق').toString(),
      currency: (json['currency'] ?? 'USD').toString(),
      rateToBase: rate > 0 ? rate : 1.0,
      items: rawItems
          .whereType()
          .map((e) => TransactionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class BalanceSnapshot {
  final String id;
  final DateTime date;
  final String label;
  final String baseCurrency;
  final double totalBalance;
  final double totalIncome;
  final double totalExpense;
  final Map<String, double> boxBalances;

  BalanceSnapshot({
    required this.id,
    required this.date,
    required this.label,
    this.baseCurrency = 'USD',
    required this.totalBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.boxBalances,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'label': label,
        'baseCurrency': baseCurrency,
        'totalBalance': totalBalance,
        'totalIncome': totalIncome,
        'totalExpense': totalExpense,
        'boxBalances': boxBalances,
      };

  factory BalanceSnapshot.fromJson(Map<String, dynamic> json) {
    final rawMap = (json['boxBalances'] as Map?) ?? {};
    final parsedBoxes = <String, double>{};
    rawMap.forEach((key, value) {
      parsedBoxes[key.toString()] = (value as num?)?.toDouble() ?? 0.0;
    });
    return BalanceSnapshot(
      id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString())
          .toString(),
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      label: (json['label'] ?? '').toString(),
      baseCurrency: (json['baseCurrency'] ?? 'USD').toString(),
      totalBalance: (json['totalBalance'] as num?)?.toDouble() ?? 0.0,
      totalIncome: (json['totalIncome'] as num?)?.toDouble() ?? 0.0,
      totalExpense: (json['totalExpense'] as num?)?.toDouble() ?? 0.0,
      boxBalances: parsedBoxes,
    );
  }
}

class _BoxTransactionEntry {
  final CashBox box;
  final TransactionItem item;

  _BoxTransactionEntry({required this.box, required this.item});
}

class _RemovedEntry {
  final CashBox box;
  final int index;
  final TransactionItem item;

  _RemovedEntry({required this.box, required this.index, required this.item});
}

class _MatchedBoxPos {
  final int position;
  final int boxIndex;

  _MatchedBoxPos({required this.position, required this.boxIndex});
}

const List<String> kCommonCurrencies = [
  'USD',
  'EUR',
  'SAR',
  'AED',
  'TRY',
  'SYP',
  'GBP',
];

String formatAmount(double value) {
  final isNegative = value < 0;
  final absVal = value.abs();
  final isWhole = absVal == absVal.truncateToDouble();
  final raw = isWhole ? absVal.toStringAsFixed(0) : absVal.toStringAsFixed(2);
  final parts = raw.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  final formatted = parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
  return isNegative ? '-$formatted' : formatted;
}

String formatSignedAmount(double value, {String? currency}) {
  final prefix = value > 0 ? '+' : '';
  final numStr = '$prefix${formatAmount(value)}';
  return currency == null || currency.isEmpty ? numStr : '$numStr $currency';
}

String formatDateOnly(DateTime dt) {
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '${dt.year}/$m/$d';
}

class AccountingHomePage extends StatefulWidget {
  const AccountingHomePage({super.key});

  @override
  State<AccountingHomePage> createState() => _AccountingHomePageState();
}

class _AccountingHomePageState extends State<AccountingHomePage> {
  final TextEditingController _controller = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final ImagePicker _picker = ImagePicker();

  String _baseCurrency = 'USD';
  final List<CashBox> _boxes = [
    CashBox(name: 'الصندوق العام', currency: 'USD', rateToBase: 1.0),
  ];
  final List<BalanceSnapshot> _snapshots = [];

  int _selectedBoxIndex = -1;
  int _selectedFilter = 0; // 0: الكل، 1: الدخل، 2: المصاريف، 3: التحويلات
  bool _isListening = false;
  bool _isLoading = true;

  bool get _isMasterSelected => _selectedBoxIndex == -1;
  CashBox get _currentBox => _boxes[_selectedBoxIndex];

  double get _allBoxesIncome =>
      _boxes.fold(0.0, (sum, box) => sum + box.baseIncome);

  double get _allBoxesExpense =>
      _boxes.fold(0.0, (sum, box) => sum + box.baseExpense);

  double get _allBoxesBalance =>
      _boxes.fold(0.0, (sum, box) => sum + box.baseBalance);

  Set<String> get _outgoingTransferIds {
    final ids = <String>{};
    for (final box in _boxes) {
      for (final item in box.items) {
        if (item.isTransfer && !item.isIncome && item.transferGroupId != null) {
          ids.add(item.transferGroupId!);
        }
      }
    }
    return ids;
  }

  int get _allTransactionsCount {
    final outgoingIds = _outgoingTransferIds;
    int count = 0;
    for (final box in _boxes) {
      for (final item in box.items) {
        if (item.isTransfer &&
            item.isIncome &&
            item.transferGroupId != null &&
            outgoingIds.contains(item.transferGroupId!)) {
          continue;
        }
        count++;
      }
    }
    return count;
  }

  List<_BoxTransactionEntry> get _filteredEntries {
    final List<_BoxTransactionEntry> entries = [];
    if (_isMasterSelected) {
      final outgoingIds = _outgoingTransferIds;
      for (final box in _boxes) {
        for (final item in box.items) {
          if (item.isTransfer &&
              item.isIncome &&
              item.transferGroupId != null &&
              outgoingIds.contains(item.transferGroupId!)) {
            continue;
          }
          entries.add(_BoxTransactionEntry(box: box, item: item));
        }
      }
      entries.sort((a, b) => b.item.date.compareTo(a.item.date));
    } else {
      final box = _currentBox;
      for (final item in box.items) {
        entries.add(_BoxTransactionEntry(box: box, item: item));
      }
    }

    if (_selectedFilter == 1) {
      return entries.where((e) => e.item.isIncome && !e.item.isTransfer).toList();
    }
    if (_selectedFilter == 2) {
      return entries.where((e) => !e.item.isIncome && !e.item.isTransfer).toList();
    }
    if (_selectedFilter == 3) {
      return entries.where((e) => e.item.isTransfer).toList();
    }
    return entries;
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<File> _getDataFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/daftari_data.json');
  }

  Future<void> _loadData() async {
    try {
      final file = await _getDataFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic>) {
          final dataVersion = (decoded['dataVersion'] as num?)?.toInt() ?? 1;
          final savedBase = (decoded['baseCurrency'] ?? 'USD').toString();
          final rawBoxes = (decoded['boxes'] as List?) ?? [];
          final loadedBoxes = rawBoxes
              .whereType()
              .map((e) => CashBox.fromJson(Map<String, dynamic>.from(e)))
              .toList();

          if (loadedBoxes.isNotEmpty) {
            if (dataVersion < 2 && loadedBoxes[0].name == 'الصندوق الرئيسي') {
              loadedBoxes[0].name = 'الصندوق العام';
            }
          }

          final rawSnapshots = (decoded['snapshots'] as List?) ?? [];
          final loadedSnapshots = rawSnapshots
              .whereType()
              .map((e) =>
                  BalanceSnapshot.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          loadedSnapshots.sort((a, b) => b.date.compareTo(a.date));

          final savedIndex =
              (decoded['selectedBoxIndex'] as num?)?.toInt() ?? -1;

          if (mounted) {
            setState(() {
              _baseCurrency = savedBase.isEmpty ? 'USD' : savedBase;
              if (loadedBoxes.isNotEmpty) {
                _boxes
                  ..clear()
                  ..addAll(loadedBoxes);
              }
              _snapshots
                ..clear()
                ..addAll(loadedSnapshots);
              _selectedBoxIndex = dataVersion < 2
                  ? -1
                  : savedIndex.clamp(-1, _boxes.length - 1);
            });
          }
        }
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveData() async {
    try {
      final file = await _getDataFile();
      final payload = {
        'dataVersion': 4,
        'baseCurrency': _baseCurrency,
        'selectedBoxIndex': _selectedBoxIndex,
        'boxes': _boxes.map((b) => b.toJson()).toList(),
        'snapshots': _snapshots.map((s) => s.toJson()).toList(),
      };
      await file.writeAsString(jsonEncode(payload));
    } catch (_) {}
  }

  String _formatDateTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} • $hour:$minute';
  }

  String _normalizeArabicNumbers(String input) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    String result = input;
    for (int i = 0; i < arabic.length; i++) {
      result = result.replaceAll(arabic[i], english[i]);
    }
    return result;
  }

  String _normalizeArabicText(String input) {
    return _normalizeArabicNumbers(input)
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .toLowerCase();
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(message),
        action: action,
      ),
    );
  }

  Future<void> _showCurrencySettingsDialog() async {
    final baseController = TextEditingController(text: _baseCurrency);
    final boxCurrencyController = TextEditingController(
      text: _isMasterSelected ? _baseCurrency : _currentBox.currency,
    );
    final boxRateController = TextEditingController(
      text: _isMasterSelected ? '1' : _currentBox.rateToBase.toString(),
    );

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.currency_exchange_rounded, color: Color(0xFF0F6E6E)),
                SizedBox(width: 8),
                Text('إعدادات العملات والصرف'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'العملة الأساسية (لتوحيد الصندوق الرئيسي)',
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7A8C)),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: baseController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      hintText: 'مثال: USD أو SAR أو SYP',
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kCommonCurrencies.map((c) {
                      return ChoiceChip(
                        label: Text(c, style: const TextStyle(fontSize: 11)),
                        selected: baseController.text.trim().toUpperCase() == c,
                        onSelected: (_) {
                          setDialogState(() {
                            baseController.text = c;
                            if (_isMasterSelected) {
                              boxCurrencyController.text = c;
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (!_isMasterSelected) ...[
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text(
                      'عملة "${_currentBox.name}"',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A2530),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: boxCurrencyController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: 'رمز العملة',
                        filled: true,
                        fillColor: const Color(0xFFF4F6F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: boxRateController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'سعر الصرف مقابل العملة الأساسية',
                        helperText: 'كم تساوي 1 وحدة من عملة الصندوق بالأساسية؟',
                        filled: true,
                        fillColor: const Color(0xFFF4F6F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final newBase = baseController.text.trim().toUpperCase();
                  if (newBase.isEmpty) return;

                  setState(() {
                    _baseCurrency = newBase;
                    if (!_isMasterSelected) {
                      final newCurr =
                          boxCurrencyController.text.trim().toUpperCase();
                      if (newCurr.isNotEmpty) {
                        _currentBox.currency = newCurr;
                      }
                      final parsedRate = double.tryParse(
                        _normalizeArabicNumbers(boxRateController.text.trim()),
                      );
                      if (parsedRate != null && parsedRate > 0) {
                        _currentBox.rateToBase = parsedRate;
                      }
                      if (_currentBox.currency == _baseCurrency) {
                        _currentBox.rateToBase = 1.0;
                      }
                    }
                  });
                  _saveData();
                  Navigator.pop(dialogContext);
                  _showSnack('تم تحديث إعدادات العملة والمحصلة');
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _syncTransferAttachments(TransactionItem sourceItem) {
    final groupId = sourceItem.transferGroupId;
    if (!sourceItem.isTransfer || groupId == null) return;
    for (final box in _boxes) {
      for (final item in box.items) {
        if (item.transferGroupId == groupId && item.id != sourceItem.id) {
          item.note = sourceItem.note;
          item.receiptPath = sourceItem.receiptPath;
        }
      }
    }
  }

  void _executeTransfer({
    required CashBox fromBox,
    required CashBox toBox,
    required double amount,
    double? convertedIncomingAmount,
    String? note,
  }) {
    final now = DateTime.now();
    final groupId = 'tr_${now.microsecondsSinceEpoch}';
    final cleanNote =
        (note != null && note.trim().isNotEmpty) ? note.trim() : null;

    final double incomingAmount = convertedIncomingAmount ??
        (fromBox.currency == toBox.currency
            ? amount
            : (amount * fromBox.rateToBase) / toBox.rateToBase);

    final outgoing = TransactionItem(
      id: '${groupId}_out',
      title: 'تحويل إلى ${toBox.name}',
      amount: amount,
      isIncome: false,
      date: now,
      isTransfer: true,
      transferGroupId: groupId,
      peerBoxName: toBox.name,
      note: cleanNote,
    );

    final incoming = TransactionItem(
      id: '${groupId}_in',
      title: 'تحويل من ${fromBox.name}',
      amount: incomingAmount,
      isIncome: true,
      date: now,
      isTransfer: true,
      transferGroupId: groupId,
      peerBoxName: fromBox.name,
      note: cleanNote,
    );

    setState(() {
      fromBox.items.insert(0, outgoing);
      toBox.items.insert(0, incoming);
      _controller.clear();
    });
    _saveData();

    _showSnack(
      'تم تحويل ${formatAmount(amount)} ${fromBox.currency} إلى "${toBox.name}" (${formatAmount(incomingAmount)} ${toBox.currency})',
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () {
          setState(() {
            fromBox.items.removeWhere((e) => e.transferGroupId == groupId);
            toBox.items.removeWhere((e) => e.transferGroupId == groupId);
          });
          _saveData();
        },
      ),
    );
  }

  Future<void> _showTransferDialog({
    double? initialAmount,
    int? initialFromIndex,
    int? initialToIndex,
    String? initialNote,
  }) async {
    if (_boxes.length < 2) {
      _showSnack(
        'تحتاج لصندوقين على الأقل لإجراء تحويل',
        action: SnackBarAction(
          label: 'إضافة صندوق',
          onPressed: _showAddBoxDialog,
        ),
      );
      return;
    }

    int fromIdx = initialFromIndex ??
        (_isMasterSelected ? 0 : _selectedBoxIndex.clamp(0, _boxes.length - 1));
    int toIdx = initialToIndex ?? (fromIdx == 0 ? 1 : 0);
    if (toIdx == fromIdx) {
      toIdx = (fromIdx + 1) % _boxes.length;
    }

    final amountController = TextEditingController(
      text: initialAmount != null
          ? formatAmount(initialAmount).replaceAll(',', '')
          : '',
    );
    final noteController = TextEditingController(text: initialNote ?? '');

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final fromBox = _boxes[fromIdx];
          final toBox = _boxes[toIdx];
          final rawAmt = double.tryParse(
                _normalizeArabicNumbers(
                    amountController.text.trim().replaceAll(',', '')),
              ) ??
              0;
          final estimatedTo = (fromBox.currency == toBox.currency)
              ? rawAmt
              : (rawAmt * fromBox.rateToBase) / toBox.rateToBase;

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.swap_horiz_rounded, color: Color(0xFF2B6CB0)),
                SizedBox(width: 8),
                Text('تحويل بين الصناديق'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'من صندوق (الصادر)',
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7A8C)),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    value: fromIdx,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: List.generate(_boxes.length, (i) {
                      final b = _boxes[i];
                      return DropdownMenuItem<int>(
                        value: i,
                        child: Text(
                          '${b.name} (${formatSignedAmount(b.balance, currency: b.currency)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                    onChanged: (val) {
                      if (val == null) return;
                      setDialogState(() {
                        if (val == toIdx) toIdx = fromIdx;
                        fromIdx = val;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'إلى صندوق (الوارد)',
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7A8C)),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    value: toIdx,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: List.generate(_boxes.length, (i) {
                      final b = _boxes[i];
                      return DropdownMenuItem<int>(
                        value: i,
                        child: Text(
                          '${b.name} (${formatSignedAmount(b.balance, currency: b.currency)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                    onChanged: (val) {
                      if (val == null) return;
                      setDialogState(() {
                        if (val == fromIdx) fromIdx = toIdx;
                        toIdx = val;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountController,
                    autofocus: initialAmount == null,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: 'المبلغ (${fromBox.currency})',
                      hintText: 'مثال: 500',
                      prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (fromBox.currency != toBox.currency && rawAmt > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEBF4FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'التقديري بالصندوق المستلم: ${formatAmount(estimatedTo)} ${toBox.currency}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2B6CB0),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteController,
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2B6CB0),
                ),
                onPressed: () {
                  final amt = double.tryParse(
                        _normalizeArabicNumbers(
                            amountController.text.trim().replaceAll(',', '')),
                      ) ??
                      0;
                  if (amt <= 0) {
                    _showSnack('أدخل مبلغاً صحيحاً أكبر من صفر');
                    return;
                  }
                  if (fromIdx == toIdx) {
                    _showSnack('اختر صندوقين مختلفين للتحويل');
                    return;
                  }
                  Navigator.pop(dialogContext);
                  _executeTransfer(
                    fromBox: fromBox,
                    toBox: toBox,
                    amount: amt,
                    convertedIncomingAmount: estimatedTo,
                    note: noteController.text,
                  );
                },
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: const Text('تأكيد التحويل'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleTransferCommand(String rawText, double amount) async {
    if (_boxes.length < 2) {
      _showSnack(
        'أضف صندوقاً ثانياً أولاً لتتمكن من التحويل بين الصناديق',
        action: SnackBarAction(
          label: 'إضافة صندوق',
          onPressed: _showAddBoxDialog,
        ),
      );
      return;
    }

    final normText = _normalizeArabicText(rawText);
    final matches = <_MatchedBoxPos>[];

    for (int i = 0; i < _boxes.length; i++) {
      final fullName = _normalizeArabicText(_boxes[i].name).trim();
      if (fullName.isEmpty) continue;

      int pos = normText.indexOf(fullName);
      if (pos == -1) {
        String shortName = fullName;
        if (shortName.startsWith('صندوق ')) {
          shortName = shortName.substring('صندوق '.length).trim();
        }
        if (shortName.length >= 2) {
          pos = normText.indexOf(shortName);
          if (pos == -1 &&
              shortName.startsWith('ال') &&
              shortName.length >= 4) {
            pos = normText.indexOf(shortName.substring(2));
          }
        }
      }

      if (pos != -1) {
        matches.add(_MatchedBoxPos(position: pos, boxIndex: i));
      }
    }

    matches.sort((a, b) => a.position.compareTo(b.position));

    if (matches.length >= 2 && matches[0].boxIndex != matches[1].boxIndex) {
      _executeTransfer(
        fromBox: _boxes[matches[0].boxIndex],
        toBox: _boxes[matches[1].boxIndex],
        amount: amount,
        note: rawText.trim(),
      );
    } else {
      await _showTransferDialog(
        initialAmount: amount,
        initialFromIndex: matches.isNotEmpty ? matches[0].boxIndex : null,
        initialNote: rawText.trim(),
      );
    }
  }

  Future<CashBox?> _chooseTargetBoxSheet(String transactionTitle) async {
    return showModalBottomSheet<CashBox>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Text(
                'اختر الصندوق لتسجيل العملية',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A2530),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  transactionTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6B7A8C),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _boxes.length,
                  itemBuilder: (_, index) {
                    final b = _boxes[index];
                    return ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F6E6E).withAlpha(25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Color(0xFF0F6E6E),
                          size: 20,
                        ),
                      ),
                      title: Text(
                        '${b.name} (${b.currency})',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          formatSignedAmount(b.balance, currency: b.currency),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: b.balance < 0
                                ? const Color(0xFFD64545)
                                : const Color(0xFF1B8A5A),
                          ),
                        ),
                      ),
                      onTap: () => Navigator.pop(sheetContext, b),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _processCommand(String rawText) async {
    final text = _normalizeArabicNumbers(rawText.trim());
    if (text.isEmpty) return;

    final match = RegExp(r'\d+(\.\d+)?').firstMatch(text);
    if (match == null) {
      _showSnack(
          'لم أجد رقماً في الأمر. مثال: صرفت 5000 خبز أو حولت 500 من المحل للمنزل');
      return;
    }

    final amount = double.tryParse(match.group(0)!) ?? 0;
    if (amount <= 0) return;

    final normalized = _normalizeArabicText(text);
    final transferWords = [
      'حولت',
      'تحويل',
      'حول',
      'انقل',
      'نقل',
      'نقلت',
    ];
    if (transferWords.any((w) => normalized.contains(w))) {
      await _handleTransferCommand(rawText, amount);
      return;
    }

    final incomeWords = [
      'دخل',
      'قبضت',
      'قبض',
      'ايراد',
      'مبيعات',
      'ربح',
      'له',
      'وارد',
    ];
    final isIncome = incomeWords.any((word) => normalized.contains(word));

    CashBox targetBox;
    if (_isMasterSelected) {
      if (_boxes.length == 1) {
        targetBox = _boxes.first;
      } else {
        final chosen = await _chooseTargetBoxSheet(rawText.trim());
        if (chosen == null || !mounted) return;
        targetBox = chosen;
      }
    } else {
      targetBox = _currentBox;
    }

    setState(() {
      targetBox.items.insert(
        0,
        TransactionItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: rawText.trim(),
          amount: amount,
          isIncome: isIncome,
          date: DateTime.now(),
        ),
      );
      _controller.clear();
    });
    _saveData();

    if (_isMasterSelected) {
      _showSnack('تم التسجيل في "${targetBox.name}" وتحديث الصندوق الرئيسي');
    }
  }

  void _deleteTransaction(CashBox box, TransactionItem item) {
    final removedEntries = <_RemovedEntry>[];

    if (item.isTransfer && item.transferGroupId != null) {
      final groupId = item.transferGroupId!;
      for (final b in _boxes) {
        for (int i = b.items.length - 1; i >= 0; i--) {
          if (b.items[i].transferGroupId == groupId) {
            removedEntries
                .add(_RemovedEntry(box: b, index: i, item: b.items[i]));
          }
        }
      }
      if (removedEntries.isEmpty) return;

      setState(() {
        for (final entry in removedEntries) {
          entry.box.items.remove(entry.item);
        }
      });
      _saveData();

      _showSnack(
        'تم حذف التحويل من الصندوقين',
        action: SnackBarAction(
          label: 'تراجع',
          onPressed: () {
            setState(() {
              for (final entry in removedEntries) {
                final insertAt = entry.index <= entry.box.items.length
                    ? entry.index
                    : entry.box.items.length;
                entry.box.items.insert(insertAt, entry.item);
              }
            });
            _saveData();
          },
        ),
      );
      return;
    }

    final removedIndex = box.items.indexOf(item);
    if (removedIndex == -1) return;

    setState(() {
      box.items.removeAt(removedIndex);
    });
    _saveData();

    _showSnack(
      'تم حذف العملية من "${box.name}"',
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () {
          setState(() {
            final insertAt = removedIndex <= box.items.length
                ? removedIndex
                : box.items.length;
            box.items.insert(insertAt, item);
          });
          _saveData();
        },
      ),
    );
  }

  Future<void> _showSaveSnapshotDialog() async {
    DateTime selectedDate = DateTime.now();
    final labelController = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('حفظ الرصيد للمقارنة'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F6F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'محصلة الصندوق الرئيسي الموحدة',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7A8C),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            formatSignedAmount(
                              _allBoxesBalance,
                              currency: _baseCurrency,
                            ),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: _allBoxesBalance < 0
                                  ? const Color(0xFFD64545)
                                  : const Color(0xFF0F6E6E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            DateTime.now().hour,
                            DateTime.now().minute,
                          );
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F6F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF0F6E6E).withAlpha(80),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: Color(0xFF0F6E6E),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'تاريخ الرصيد (اضغط للتغيير)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF6B7A8C),
                                  ),
                                ),
                                Text(
                                  formatDateOnly(selectedDate),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1A2530),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.edit_calendar_rounded,
                              size: 18, color: Color(0xFF6B7A8C)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelController,
                    decoration: InputDecoration(
                      hintText: 'عنوان اختياري (مثال: جرد نهاية الشهر)',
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton.icon(
                onPressed: () {
                  final boxMap = <String, double>{};
                  for (final b in _boxes) {
                    boxMap['${b.name} (${b.currency})'] = b.baseBalance;
                  }
                  final snapshot = BalanceSnapshot(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    date: selectedDate,
                    label: labelController.text.trim(),
                    baseCurrency: _baseCurrency,
                    totalBalance: _allBoxesBalance,
                    totalIncome: _allBoxesIncome,
                    totalExpense: _allBoxesExpense,
                    boxBalances: boxMap,
                  );
                  setState(() {
                    _snapshots.add(snapshot);
                    _snapshots.sort((a, b) => b.date.compareTo(a.date));
                  });
                  _saveData();
                  Navigator.pop(dialogContext);
                  _showSnack(
                    'تم حفظ الرصيد بتاريخ ${formatDateOnly(selectedDate)}',
                    action: SnackBarAction(
                      label: 'عرض المقارنة',
                      onPressed: _openComparisonPage,
                    ),
                  );
                },
                icon: const Icon(Icons.bookmark_added_rounded, size: 18),
                label: const Text('حفظ الرصيد'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openComparisonPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BalanceComparisonPage(
          snapshots: _snapshots,
          fallbackCurrency: _baseCurrency,
          onSaveNewSnapshot: _showSaveSnapshotDialog,
          onDeleteSnapshot: (snapshot) {
            setState(() {
              _snapshots.removeWhere((s) => s.id == snapshot.id);
            });
            _saveData();
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _showNoteDialog(TransactionItem item) async {
    final noteController = TextEditingController(text: item.note ?? '');
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('ملاحظة العملية'),
        content: TextField(
          controller: noteController,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'اكتب تفاصيل أو ملاحظة إضافية...',
            filled: true,
            fillColor: const Color(0xFFF4F6F9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          if ((item.note ?? '').isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  item.note = null;
                  _syncTransferAttachments(item);
                });
                _saveData();
                Navigator.pop(dialogContext);
              },
              child: Text(
                'مسح',
                style: TextStyle(color: Colors.red.shade600),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final text = noteController.text.trim();
              setState(() {
                item.note = text.isEmpty ? null : text;
                _syncTransferAttachments(item);
              });
              _saveData();
              Navigator.pop(dialogContext);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickReceipt(TransactionItem item, ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (picked != null && mounted) {
        final dir = await getApplicationDocumentsDirectory();
        final receiptsDir = Directory('${dir.path}/receipts');
        if (!await receiptsDir.exists()) {
          await receiptsDir.create(recursive: true);
        }
        final ext =
            picked.path.contains('.') ? picked.path.split('.').last : 'jpg';
        final savedPath =
            '${receiptsDir.path}/receipt_${DateTime.now().microsecondsSinceEpoch}.$ext';
        await File(picked.path).copy(savedPath);

        setState(() {
          item.receiptPath = savedPath;
          _syncTransferAttachments(item);
        });
        _saveData();
      }
    } catch (_) {
      if (mounted) {
        _showSnack('تعذّر فتح الكاميرا أو المعرض، تأكد من الأذونات');
      }
    }
  }

  Future<void> _showReceiptOptions(TransactionItem item) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Text(
                'إرفاق إيصال العملية',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A2530),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F6E6E).withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Color(0xFF0F6E6E),
                  ),
                ),
                title: const Text('تصوير الإيصال بالكاميرا'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickReceipt(item, ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F6E6E).withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    color: Color(0xFF0F6E6E),
                  ),
                ),
                title: const Text('اختيار صورة من المعرض'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickReceipt(item, ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showReceiptPreview(TransactionItem item) async {
    final path = item.receiptPath;
    if (path == null || !File(path).existsSync()) {
      _showReceiptOptions(item);
      return;
    }

    await showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFF0F6E6E),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long_rounded,
                      color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
              ),
              child: Container(
                color: Colors.black,
                width: double.infinity,
                child: InteractiveViewer(
                  child: Image.file(
                    File(path),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _showReceiptOptions(item);
                    },
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('تغيير الصورة'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                    ),
                    onPressed: () {
                      setState(() {
                        item.receiptPath = null;
                        _syncTransferAttachments(item);
                      });
                      _saveData();
                      Navigator.pop(dialogContext);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('حذف الإيصال'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleListening() async {
    if (!_isListening) {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'ar_SA',
          onResult: (result) {
            if (!mounted) return;
            setState(() {
              _controller.text = result.recognizedWords;
            });
            if (result.finalResult && result.recognizedWords.isNotEmpty) {
              setState(() => _isListening = false);
              _processCommand(result.recognizedWords);
            }
          },
        );
      } else {
        if (!mounted) return;
        _showSnack('تأكد من إعطاء إذن الميكروفون للتطبيق');
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  Future<void> _showAddBoxDialog() async {
    final nameController = TextEditingController();
    final currencyController = TextEditingController(text: _baseCurrency);
    final rateController = TextEditingController(text: '1');

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('إضافة صندوق جديد'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'مثال: صندوق الدولار أو صندوق المحل',
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: currencyController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'رمز العملة',
                      hintText: 'USD, EUR, SAR, SYP...',
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kCommonCurrencies.map((c) {
                      return ChoiceChip(
                        label: Text(c, style: const TextStyle(fontSize: 11)),
                        selected:
                            currencyController.text.trim().toUpperCase() == c,
                        onSelected: (_) {
                          setDialogState(() {
                            currencyController.text = c;
                            if (c == _baseCurrency) rateController.text = '1';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rateController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'سعر الصرف مقابل $_baseCurrency',
                      helperText: '1 من عملة الصندوق = كم $_baseCurrency؟',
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  if (name.isEmpty) return;
                  final curr = currencyController.text.trim().toUpperCase();
                  final rate = double.tryParse(
                        _normalizeArabicNumbers(rateController.text.trim()),
                      ) ??
                      1.0;
                  setState(() {
                    _boxes.add(
                      CashBox(
                        name: name,
                        currency: curr.isEmpty ? _baseCurrency : curr,
                        rateToBase: rate > 0 ? rate : 1.0,
                      ),
                    );
                    _selectedBoxIndex = _boxes.length - 1;
                    _selectedFilter = 0;
                  });
                  _saveData();
                  Navigator.pop(dialogContext);
                },
                child: const Text('إضافة'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRenameBoxDialog() async {
    if (_isMasterSelected) return;
    final nameController = TextEditingController(text: _currentBox.name);
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('تغيير اسم الصندوق'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF4F6F9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                setState(() {
                  _currentBox.name = name;
                });
                _saveData();
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteBox() async {
    if (_isMasterSelected || _boxes.length <= 1) return;
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('حذف الصندوق'),
        content: Text('هل تريد حذف "${_currentBox.name}" مع جميع عملياته؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () {
              setState(() {
                _boxes.removeAt(_selectedBoxIndex);
                _selectedBoxIndex = -1;
                _selectedFilter = 0;
              });
              _saveData();
              Navigator.pop(dialogContext);
            },
            child: const Text('حذف'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final displayName =
        _isMasterSelected ? 'الصندوق الرئيسي (موحد)' : _currentBox.name;
    final displayCurrency =
        _isMasterSelected ? _baseCurrency : _currentBox.currency;
    final displayBalance =
        _isMasterSelected ? _allBoxesBalance : _currentBox.balance;
    final displayIncome =
        _isMasterSelected ? _allBoxesIncome : _currentBox.totalIncome;
    final displayExpense =
        _isMasterSelected ? _allBoxesExpense : _currentBox.totalExpense;
    final displayCount =
        _isMasterSelected ? _allTransactionsCount : _currentBox.items.length;
    final isNegativeBalance = displayBalance < 0;
    final filtered = _filteredEntries;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F6E6E).withAlpha(25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: Color(0xFF0F6E6E),
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'دفتري',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                    color: Color(0xFF1A2530),
                  ),
                ),
                Text(
                  'العملة الموحدة: $_baseCurrency',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7A8C),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'إعدادات العملات',
            onPressed: _showCurrencySettingsDialog,
            icon: const Icon(Icons.currency_exchange_rounded,
                color: Color(0xFF0F6E6E)),
          ),
          IconButton(
            tooltip: 'تحويل بين الصناديق',
            onPressed: () => _showTransferDialog(),
            icon: const Icon(Icons.swap_horiz_rounded,
                color: Color(0xFF2B6CB0)),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF1A2530)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'currency') _showCurrencySettingsDialog();
              if (value == 'transfer') _showTransferDialog();
              if (value == 'save_snapshot') _showSaveSnapshotDialog();
              if (value == 'compare') _openComparisonPage();
              if (value == 'rename') _showRenameBoxDialog();
              if (value == 'delete') _confirmDeleteBox();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'currency',
                child: Row(
                  children: [
                    Icon(Icons.currency_exchange_rounded,
                        size: 18, color: Color(0xFF0F6E6E)),
                    SizedBox(width: 8),
                    Text('إعدادات العملات والصرف'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'transfer',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded,
                        size: 18, color: Color(0xFF2B6CB0)),
                    SizedBox(width: 8),
                    Text('تحويل بين الصناديق'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'save_snapshot',
                child: Row(
                  children: [
                    Icon(Icons.bookmark_add_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('حفظ الرصيد بتاريخ'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'compare',
                child: Row(
                  children: [
                    Icon(Icons.compare_arrows_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('مقارنة الأرصدة المحفوظة'),
                  ],
                ),
              ),
              if (!_isMasterSelected)
                const PopupMenuItem(
                  value: 'rename',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('تعديل اسم الصندوق'),
                    ],
                  ),
                ),
              if (!_isMasterSelected && _boxes.length > 1)
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline,
                          size: 18, color: Colors.red.shade600),
                      const SizedBox(width: 8),
                      Text(
                        'حذف الصندوق',
                        style: TextStyle(color: Colors.red.shade600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط الصناديق
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _boxes.length + 2,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final isSelected = _isMasterSelected;
                  final totalBal = _allBoxesBalance;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedBoxIndex = -1;
                        _selectedFilter = 0;
                      });
                      _saveData();
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (totalBal < 0
                                ? const Color(0xFFA62630)
                                : const Color(0xFF0B4F54))
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: isSelected
                            ? null
                            : Border.all(
                                color: const Color(0xFF0B4F54).withAlpha(70),
                              ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.account_balance_rounded,
                            size: 16,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF0B4F54),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'الصندوق الرئيسي',
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF1A2530),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withAlpha(45)
                                  : (totalBal < 0
                                      ? Colors.red.shade50
                                      : const Color(0xFFE6F4F1)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                formatSignedAmount(totalBal,
                                    currency: _baseCurrency),
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : (totalBal < 0
                                          ? const Color(0xFFD64545)
                                          : const Color(0xFF0F6E6E)),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (index == _boxes.length + 1) {
                  return InkWell(
                    onTap: _showAddBoxDialog,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF0F6E6E).withAlpha(110),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.add_rounded,
                              size: 18, color: Color(0xFF0F6E6E)),
                          SizedBox(width: 4),
                          Text(
                            'صندوق جديد',
                            style: TextStyle(
                              color: Color(0xFF0F6E6E),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final boxIdx = index - 1;
                final current = _boxes[boxIdx];
                final isSelected = boxIdx == _selectedBoxIndex;

                return InkWell(
                  onTap: () {
                    setState(() {
                      _selectedBoxIndex = boxIdx;
                      _selectedFilter = 0;
                    });
                    _saveData();
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF0F6E6E)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Text(
                          current.name,
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF2D3A46),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withAlpha(45)
                                : const Color(0xFFF0F3F7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              formatSignedAmount(current.balance,
                                  currency: current.currency),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : (current.balance < 0
                                        ? const Color(0xFFD64545)
                                        : const Color(0xFF5A6B7C)),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // بطاقة الرصيد الرئيسية
          Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isNegativeBalance
                    ? const [
                        Color(0xFF7D1B23),
                        Color(0xFFA62630),
                        Color(0xFFC83E46),
                      ]
                    : const [
                        Color(0xFF0B4F54),
                        Color(0xFF0F6E6E),
                        Color(0xFF178D82),
                      ],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: (isNegativeBalance
                          ? const Color(0xFFA62630)
                          : const Color(0xFF0F6E6E))
                      .withAlpha(75),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        displayName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withAlpha(235),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(38),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _isMasterSelected
                            ? '${_boxes.length} صندوق • $displayCount عملية'
                            : '$displayCurrency • 1=${formatAmount(_currentBox.rateToBase)} $_baseCurrency',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      _isMasterSelected
                          ? 'المحصلة الموحدة لجميع الصناديق'
                          : 'الرصيد الصافي',
                      style: TextStyle(
                        color: Colors.white.withAlpha(195),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (displayBalance != 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(45),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isNegativeBalance ? 'سالب' : 'موجب',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      formatSignedAmount(displayBalance,
                          currency: displayCurrency),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildCardStat(
                        label: 'الدخل ($displayCurrency)',
                        value: formatAmount(displayIncome),
                        icon: Icons.arrow_downward_rounded,
                        iconColor: const Color(0xFF69F0AE),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildCardStat(
                        label: 'المصاريف ($displayCurrency)',
                        value: formatAmount(displayExpense),
                        icon: Icons.arrow_upward_rounded,
                        iconColor: const Color(0xFFFF8A80),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildCardActionBtn(
                        icon: Icons.swap_horiz_rounded,
                        label: 'تحويل',
                        onTap: () => _showTransferDialog(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCardActionBtn(
                        icon: Icons.bookmark_add_outlined,
                        label: 'حفظ رصيد',
                        onTap: _showSaveSnapshotDialog,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCardActionBtn(
                        icon: Icons.compare_arrows_rounded,
                        label: 'مقارنة (${_snapshots.length})',
                        onTap: _openComparisonPage,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // أزرار التصفية
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  _isMasterSelected ? 'جميع العمليات' : 'العمليات',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A2530),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterPill('الكل', 0),
                        const SizedBox(width: 6),
                        _buildFilterPill('الدخل', 1),
                        const SizedBox(width: 6),
                        _buildFilterPill('المصاريف', 2),
                        const SizedBox(width: 6),
                        _buildFilterPill('التحويلات', 3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // قائمة العمليات
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F6E6E).withAlpha(20),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.receipt_long_rounded,
                              size: 40,
                              color: Color(0xFF0F6E6E),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _selectedFilter == 0
                                ? (_isMasterSelected
                                    ? 'لا توجد عمليات في أي صندوق بعد'
                                    : 'لا توجد عمليات في "${_currentBox.name}" بعد')
                                : 'لا توجد عمليات مطابقة لهذا التصنيف',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF2D3A46),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final item = entry.item;
                      final ownerBox = entry.box;

                      final Color color = item.isTransfer
                          ? const Color(0xFF2B6CB0)
                          : (item.isIncome
                              ? const Color(0xFF1B8A5A)
                              : const Color(0xFFD64545));

                      final IconData iconData = item.isTransfer
                          ? Icons.swap_horiz_rounded
                          : (item.isIncome
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded);

                      final String displayTitle = (item.isTransfer &&
                              _isMasterSelected &&
                              !item.isIncome &&
                              item.peerBoxName != null)
                          ? 'تحويل: ${ownerBox.name} ← ${item.peerBoxName}'
                          : item.title;

                      final String typeBadge = item.isTransfer
                          ? (_isMasterSelected
                              ? 'تحويل داخلي'
                              : (item.isIncome ? 'تحويل وارد' : 'تحويل صادر'))
                          : (item.isIncome ? 'دخل' : 'مصروف');

                      final String amountText = (item.isTransfer &&
                              _isMasterSelected)
                          ? '${formatAmount(item.amount)} ${ownerBox.currency}'
                          : '${item.isIncome ? '+' : '-'}${formatAmount(item.amount)} ${ownerBox.currency}';

                      final hasNote =
                          item.note != null && item.note!.trim().isNotEmpty;
                      final hasReceipt = item.receiptPath != null &&
                          File(item.receiptPath!).existsSync();

                      return Dismissible(
                        key: ValueKey('${ownerBox.name}_${item.id}'),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteTransaction(ownerBox, item),
                        background: Container(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(
                            color: Colors.red.shade500,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.white,
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(10),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: color.withAlpha(24),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      iconData,
                                      color: color,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayTitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: Color(0xFF1A2530),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1),
                                              decoration: BoxDecoration(
                                                color: color.withAlpha(20),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                typeBadge,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: color,
                                                ),
                                              ),
                                            ),
                                            if (_isMasterSelected &&
                                                !item.isTransfer)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF0F6E6E)
                                                      .withAlpha(20),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '${ownerBox.name} (${ownerBox.currency})',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF0F6E6E),
                                                  ),
                                                ),
                                              ),
                                            Text(
                                              _formatDateTime(item.date),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF8A98A8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      amountText,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 20,
                                      color: Color(0xFF9AA7B5),
                                    ),
                                    onPressed: () =>
                                        _deleteTransaction(ownerBox, item),
                                  ),
                                ],
                              ),
                              if (hasNote || hasReceipt) ...[
                                const SizedBox(height: 10),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (hasNote)
                                      Expanded(
                                        child: InkWell(
                                          onTap: () => _showNoteDialog(item),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFF8E6),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: const Color(0xFFFFE099),
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Icon(
                                                  Icons.sticky_note_2_outlined,
                                                  size: 16,
                                                  color: Color(0xFFB7791F),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    item.note!,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: Color(0xFF5A4318),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (hasNote && hasReceipt)
                                      const SizedBox(width: 8),
                                    if (hasReceipt)
                                      GestureDetector(
                                        onTap: () => _showReceiptPreview(item),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Image.file(
                                            File(item.receiptPath!),
                                            width: 48,
                                            height: 48,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 10),
                              const Divider(
                                  height: 1, color: Color(0xFFF0F2F5)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildItemAction(
                                      icon: hasNote
                                          ? Icons.sticky_note_2_rounded
                                          : Icons.note_add_outlined,
                                      label: hasNote
                                          ? 'تعديل الملاحظة'
                                          : 'إضافة ملاحظة',
                                      isActive: hasNote,
                                      onTap: () => _showNoteDialog(item),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildItemAction(
                                      icon: hasReceipt
                                          ? Icons.receipt_long_rounded
                                          : Icons.camera_alt_outlined,
                                      label: hasReceipt
                                          ? 'عرض الإيصال'
                                          : 'تصوير إيصال',
                                      isActive: hasReceipt,
                                      onTap: () => hasReceipt
                                          ? _showReceiptPreview(item)
                                          : _showReceiptOptions(item),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          if (_isListening)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.red.shade50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.graphic_eq_rounded,
                      size: 18, color: Colors.red.shade600),
                  const SizedBox(width: 8),
                  Text(
                    'جاري الاستماع... تحدّث الآن بوضوح',
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          // شريط الإدخال السفلي
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _processCommand,
                      decoration: InputDecoration(
                        hintText: _isMasterSelected
                            ? 'سجّل أو قل "حولت 500 من.. إلى.."'
                            : 'سجّل في ${_currentBox.name} (${_currentBox.currency})...',
                        hintStyle: const TextStyle(
                          color: Color(0xFF8A98A8),
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF1F4F8),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFE6F2F2),
                        foregroundColor: const Color(0xFF0F6E6E),
                      ),
                      onPressed: () => _processCommand(_controller.text),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: _isListening
                            ? Colors.red.shade600
                            : const Color(0xFF0F6E6E),
                        foregroundColor: Colors.white,
                        elevation: 2,
                      ),
                      onPressed: _toggleListening,
                      icon: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardActionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(35),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemAction({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    const activeColor = Color(0xFF0F6E6E);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color:
              isActive ? activeColor.withAlpha(22) : const Color(0xFFF4F6F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? activeColor : const Color(0xFF5A6B7C),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? activeColor : const Color(0xFF5A6B7C),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardStat({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(28),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(35),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withAlpha(200),
                    fontSize: 11,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String label, int filterIndex) {
    final isSelected = _selectedFilter == filterIndex;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = filterIndex),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F6E6E) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF5A6B7C),
          ),
        ),
      ),
    );
  }
}

class BalanceComparisonPage extends StatefulWidget {
  final List<BalanceSnapshot> snapshots;
  final String fallbackCurrency;
  final Future<void> Function() onSaveNewSnapshot;
  final void Function(BalanceSnapshot snapshot) onDeleteSnapshot;

  const BalanceComparisonPage({
    super.key,
    required this.snapshots,
    required this.fallbackCurrency,
    required this.onSaveNewSnapshot,
    required this.onDeleteSnapshot,
  });

  @override
  State<BalanceComparisonPage> createState() => _BalanceComparisonPageState();
}

class _BalanceComparisonPageState extends State<BalanceComparisonPage> {
  String? _olderId;
  String? _newerId;

  @override
  void initState() {
    super.initState();
    _syncSelections();
  }

  void _syncSelections() {
    final list = widget.snapshots;
    if (list.length >= 2) {
      if (_newerId == null || !list.any((s) => s.id == _newerId)) {
        _newerId = list.first.id;
      }
      if (_olderId == null || !list.any((s) => s.id == _olderId)) {
        _olderId = list[1].id;
      }
    } else {
      _olderId = null;
      _newerId = null;
    }
  }

  String _snapshotTitle(BalanceSnapshot s) {
    final dateStr = formatDateOnly(s.date);
    return s.label.isEmpty ? dateStr : '$dateStr (${s.label})';
  }

  @override
  Widget build(BuildContext context) {
    _syncSelections();
    final list = widget.snapshots;
    BalanceSnapshot? olderSnap;
    BalanceSnapshot? newerSnap;
    if (_olderId != null && _newerId != null && list.length >= 2) {
      olderSnap = list.firstWhere((s) => s.id == _olderId);
      newerSnap = list.firstWhere((s) => s.id == _newerId);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'سجل ومقارنة الأرصدة',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A2530),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await widget.onSaveNewSnapshot();
              if (mounted) setState(() => _syncSelections());
            },
            icon: const Icon(Icons.bookmark_add_rounded, size: 18),
            label: const Text('حفظ الآن'),
          ),
        ],
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F6E6E).withAlpha(20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.compare_arrows_rounded,
                        size: 44,
                        color: Color(0xFF0F6E6E),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'لا توجد أرصدة محفوظة بعد',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A2530),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'احفظ رصيد الصندوق الرئيسي في تواريخ مختلفة لمقارنة التغيّر بالعملة الموحدة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Color(0xFF6B7A8C)),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (olderSnap != null && newerSnap != null)
                  _buildComparisonCard(list, olderSnap, newerSnap),
                const Text(
                  'الأرصدة المحفوظة حسب التاريخ',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A2530),
                  ),
                ),
                const SizedBox(height: 10),
                ...List.generate(list.length, (index) {
                  final snap = list[index];
                  final curr = snap.baseCurrency.isEmpty
                      ? widget.fallbackCurrency
                      : snap.baseCurrency;
                  final prevSnap =
                      index + 1 < list.length ? list[index + 1] : null;
                  final diffFromPrev = prevSnap != null
                      ? snap.totalBalance - prevSnap.totalBalance
                      : null;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F6E6E).withAlpha(22),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.calendar_month_rounded,
                                color: Color(0xFF0F6E6E),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatDateOnly(snap.date),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Color(0xFF1A2530),
                                    ),
                                  ),
                                  if (snap.label.isNotEmpty)
                                    Text(
                                      snap.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF6B7A8C),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    formatSignedAmount(snap.totalBalance,
                                        currency: curr),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: snap.totalBalance < 0
                                          ? const Color(0xFFD64545)
                                          : const Color(0xFF1B8A5A),
                                    ),
                                  ),
                                ),
                                if (diffFromPrev != null)
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      'عن السابق: ${formatSignedAmount(diffFromPrev, currency: curr)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: diffFromPrev >= 0
                                            ? const Color(0xFF1B8A5A)
                                            : const Color(0xFFD64545),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 20, color: Color(0xFF9AA7B5)),
                              onPressed: () {
                                widget.onDeleteSnapshot(snap);
                                setState(() => _syncSelections());
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }

  Widget _buildComparisonCard(
    List<BalanceSnapshot> list,
    BalanceSnapshot older,
    BalanceSnapshot newer,
  ) {
    final curr = newer.baseCurrency.isEmpty
        ? widget.fallbackCurrency
        : newer.baseCurrency;
    final diff = newer.totalBalance - older.totalBalance;
    final isUp = diff >= 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'مقارنة مباشرة بين تاريخين',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A2530),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDateDropdown(
                  label: 'التاريخ الأول',
                  value: older.id,
                  list: list,
                  onChanged: (val) => setState(() => _olderId = val),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDateDropdown(
                  label: 'التاريخ الثاني',
                  value: newer.id,
                  list: list,
                  onChanged: (val) => setState(() => _newerId = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isUp
                  ? const Color(0xFF1B8A5A).withAlpha(20)
                  : const Color(0xFFD64545).withAlpha(20),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isUp ? 'الفرق (زيادة في الرصيد)' : 'الفرق (نقص في الرصيد)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isUp
                            ? const Color(0xFF1B8A5A)
                            : const Color(0xFFD64545),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        formatSignedAmount(diff, currency: curr),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: isUp
                              ? const Color(0xFF1B8A5A)
                              : const Color(0xFFD64545),
                        ),
                      ),
                    ),
                  ],
                ),
                Icon(
                  isUp
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  size: 34,
                  color: isUp
                      ? const Color(0xFF1B8A5A)
                      : const Color(0xFFD64545),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateDropdown({
    required String label,
    required String value,
    required List<BalanceSnapshot> list,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF6B7A8C))),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F6F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A2530),
              ),
              items: list
                  .map(
                    (s) => DropdownMenuItem<String>(
                      value: s.id,
                      child: Text(
                        _snapshotTitle(s),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
