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
  String? note;
  String? receiptPath;

  TransactionItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.date,
    this.note,
    this.receiptPath,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'isIncome': isIncome,
        'date': date.toIso8601String(),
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
      note: json['note']?.toString(),
      receiptPath: json['receiptPath']?.toString(),
    );
  }
}

class CashBox {
  String name;
  final List<TransactionItem> items;

  CashBox({required this.name, List<TransactionItem>? items})
      : items = items ?? [];

  double get totalIncome =>
      items.where((e) => e.isIncome).fold(0.0, (sum, e) => sum + e.amount);

  double get totalExpense =>
      items.where((e) => !e.isIncome).fold(0.0, (sum, e) => sum + e.amount);

  double get balance => totalIncome - totalExpense;

  Map<String, dynamic> toJson() => {
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory CashBox.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    return CashBox(
      name: (json['name'] ?? 'صندوق').toString(),
      items: rawItems
          .whereType()
          .map((e) => TransactionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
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

  final List<CashBox> _boxes = [
    CashBox(name: 'الصندوق الرئيسي'),
  ];
  int _selectedBoxIndex = 0;
  int _selectedFilter = 0; // 0: الكل، 1: الدخل، 2: المصاريف
  bool _isListening = false;
  bool _isLoading = true;

  CashBox get _currentBox => _boxes[_selectedBoxIndex];

  List<TransactionItem> get _filteredItems {
    if (_selectedFilter == 1) {
      return _currentBox.items.where((e) => e.isIncome).toList();
    }
    if (_selectedFilter == 2) {
      return _currentBox.items.where((e) => !e.isIncome).toList();
    }
    return _currentBox.items;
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
          final rawBoxes = (decoded['boxes'] as List?) ?? [];
          final loadedBoxes = rawBoxes
              .whereType()
              .map((e) => CashBox.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (loadedBoxes.isNotEmpty) {
            final savedIndex =
                (decoded['selectedBoxIndex'] as num?)?.toInt() ?? 0;
            if (mounted) {
              setState(() {
                _boxes
                  ..clear()
                  ..addAll(loadedBoxes);
                _selectedBoxIndex = savedIndex.clamp(0, _boxes.length - 1);
              });
            }
          }
        }
      }
    } catch (_) {
      // الاحتفاظ بالصندوق الافتراضي في حال عدم وجود ملف سابق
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
        'selectedBoxIndex': _selectedBoxIndex,
        'boxes': _boxes.map((b) => b.toJson()).toList(),
      };
      await file.writeAsString(jsonEncode(payload));
    } catch (_) {
      // تجاهل أخطاء الكتابة المؤقتة
    }
  }

  String _formatAmount(double value) {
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

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(message),
      ),
    );
  }

  void _processCommand(String rawText) {
    final text = _normalizeArabicNumbers(rawText.trim());
    if (text.isEmpty) return;

    final match = RegExp(r'\d+(\.\d+)?').firstMatch(text);
    if (match == null) {
      _showSnack('لم أجد رقماً في الأمر. مثال: صرفت 5000 خبز');
      return;
    }

    final amount = double.tryParse(match.group(0)!) ?? 0;
    if (amount <= 0) return;

    final incomeWords = [
      'دخل',
      'قبضت',
      'قبض',
      'إيراد',
      'ايراد',
      'مبيعات',
      'ربح',
      'له',
      'وارد',
    ];
    final isIncome = incomeWords.any((word) => text.contains(word));

    setState(() {
      _currentBox.items.insert(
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
  }

  void _deleteTransaction(TransactionItem item) {
    final box = _currentBox;
    final removedIndex = box.items.indexOf(item);
    if (removedIndex == -1) return;

    setState(() {
      box.items.removeAt(removedIndex);
    });
    _saveData();

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: const Text('تم حذف العملية'),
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
      ),
    );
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
                setState(() => item.note = null);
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
                subtitle: const Text('التقاط صورة جديدة الآن'),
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
                subtitle: const Text('إرفاق صورة إيصال محفوظة سابقاً'),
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
                      setState(() => item.receiptPath = null);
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
              _processCommand(result.recognizedWords);
              setState(() => _isListening = false);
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
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('إضافة صندوق جديد'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'مثال: صندوق المحل أو صندوق المنزل',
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
                  _boxes.add(CashBox(name: name));
                  _selectedBoxIndex = _boxes.length - 1;
                  _selectedFilter = 0;
                });
                _saveData();
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _showRenameBoxDialog() async {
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
    if (_boxes.length <= 1) return;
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
                if (_selectedBoxIndex >= _boxes.length) {
                  _selectedBoxIndex = _boxes.length - 1;
                }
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
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final box = _currentBox;
    final filtered = _filteredItems;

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
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'دفتري',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                    color: Color(0xFF1A2530),
                  ),
                ),
                Text(
                  'المحاسبة الصوتية الذكية',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7A8C),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF1A2530)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'rename') _showRenameBoxDialog();
              if (value == 'delete') _confirmDeleteBox();
            },
            itemBuilder: (context) => [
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
              if (_boxes.length > 1)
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
              itemCount: _boxes.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                if (index == _boxes.length) {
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

                final current = _boxes[index];
                final isSelected = index == _selectedBoxIndex;

                return InkWell(
                  onTap: () {
                    setState(() {
                      _selectedBoxIndex = index;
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
                      boxShadow: [
                        if (isSelected)
                          BoxShadow(
                            color: const Color(0xFF0F6E6E).withAlpha(65),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                      ],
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
                              _formatAmount(current.balance),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF5A6B7C),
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
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0xFF0B4F54),
                  Color(0xFF0F6E6E),
                  Color(0xFF178D82),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F6E6E).withAlpha(75),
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
                        box.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withAlpha(220),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${box.items.length} عملية',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'الرصيد الصافي',
                  style: TextStyle(
                    color: Colors.white.withAlpha(185),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      _formatAmount(box.balance),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildCardStat(
                        label: 'الدخل',
                        value: _formatAmount(box.totalIncome),
                        icon: Icons.arrow_downward_rounded,
                        iconColor: const Color(0xFF69F0AE),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildCardStat(
                        label: 'المصاريف',
                        value: _formatAmount(box.totalExpense),
                        icon: Icons.arrow_upward_rounded,
                        iconColor: const Color(0xFFFF8A80),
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
                const Text(
                  'العمليات',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A2530),
                  ),
                ),
                const Spacer(),
                _buildFilterPill('الكل', 0),
                const SizedBox(width: 6),
                _buildFilterPill('الدخل', 1),
                const SizedBox(width: 6),
                _buildFilterPill('المصاريف', 2),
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
                                ? 'لا توجد عمليات في "${box.name}" بعد'
                                : 'لا توجد عمليات مطابقة لهذا التصنيف',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF2D3A46),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'اكتب في الأسفل أو اضغط الميكروفون وقل:\n"صرفت 5000 خبز" أو "قبضت 25000 مبيعات"',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF7A8999),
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
                      final item = filtered[index];
                      final color = item.isIncome
                          ? const Color(0xFF1B8A5A)
                          : const Color(0xFFD64545);
                      final hasNote =
                          item.note != null && item.note!.trim().isNotEmpty;
                      final hasReceipt = item.receiptPath != null &&
                          File(item.receiptPath!).existsSync();

                      return Dismissible(
                        key: ValueKey(item.id),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteTransaction(item),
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
                                      item.isIncome
                                          ? Icons.arrow_downward_rounded
                                          : Icons.arrow_upward_rounded,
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
                                          item.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: Color(0xFF1A2530),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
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
                                                item.isIncome ? 'دخل' : 'مصروف',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: color,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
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
                                      '${item.isIncome ? '+' : '-'}${_formatAmount(item.amount)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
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
                                    onPressed: () => _deleteTransaction(item),
                                  ),
                                ],
                              ),

                              // عرض الملاحظة أو صورة الإيصال المصغّرة إن وُجدت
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

                              // أزرار الملاحظة وتصوير الإيصال بجانب كل دفعة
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

          // شريط تنبيه الاستماع الصوتي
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
                        hintText: 'سجّل في ${box.name}...',
                        hintStyle: const TextStyle(
                          color: Color(0xFF8A98A8),
                          fontSize: 14,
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
                      tooltip: 'إضافة',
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
                      tooltip: 'أمر صوتي',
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
          color: isActive
              ? activeColor.withAlpha(22)
              : const Color(0xFFF4F6F9),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
