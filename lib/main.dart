import 'package:flutter/material.dart';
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
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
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
  final String title;
  final double amount;
  final bool isIncome;
  final DateTime date;

  TransactionItem({
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.date,
  });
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
}

class AccountingHomePage extends StatefulWidget {
  const AccountingHomePage({super.key});

  @override
  State<AccountingHomePage> createState() => _AccountingHomePageState();
}

class _AccountingHomePageState extends State<AccountingHomePage> {
  final TextEditingController _controller = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();

  final List<CashBox> _boxes = [
    CashBox(name: 'الصندوق الرئيسي'),
  ];
  int _selectedBoxIndex = 0;
  bool _isListening = false;

  CashBox get _currentBox => _boxes[_selectedBoxIndex];

  String _normalizeArabicNumbers(String input) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    String result = input;
    for (int i = 0; i < arabic.length; i++) {
      result = result.replaceAll(arabic[i], english[i]);
    }
    return result;
  }

  void _processCommand(String rawText) {
    final text = _normalizeArabicNumbers(rawText.trim());
    if (text.isEmpty) return;

    final match = RegExp(r'\d+(\.\d+)?').firstMatch(text);
    if (match == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لم أجد رقماً في الأمر. مثال: صرفت 5000 خبز'),
        ),
      );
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
          title: rawText.trim(),
          amount: amount,
          isIncome: isIncome,
          date: DateTime.now(),
        ),
      );
      _controller.clear();
    });
  }

  Future<void> _toggleListening() async {
    if (!_isListening) {
      final available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'ar_SA',
          onResult: (result) {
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تأكد من إعطاء إذن الميكروفون للتطبيق')),
        );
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
      builder: (context) => AlertDialog(
        title: const Text('إضافة صندوق جديد'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'مثال: صندوق المحل أو صندوق المنزل',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                setState(() {
                  _boxes.add(CashBox(name: name));
                  _selectedBoxIndex = _boxes.length - 1;
                });
                Navigator.pop(context);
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
      builder: (context) => AlertDialog(
        title: const Text('تغيير اسم الصندوق'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isNotEmpty) {
                setState(() {
                  _currentBox.name = name;
                });
                Navigator.pop(context);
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
      builder: (context) => AlertDialog(
        title: const Text('حذف الصندوق'),
        content: Text('هل تريد حذف "${_currentBox.name}" مع جميع عملياته؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() {
                _boxes.removeAt(_selectedBoxIndex);
                if (_selectedBoxIndex >= _boxes.length) {
                  _selectedBoxIndex = _boxes.length - 1;
                }
              });
              Navigator.pop(context);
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
    final box = _currentBox;

    return Scaffold(
      appBar: AppBar(
        title: Text(box.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'تعديل اسم الصندوق',
            onPressed: _showRenameBoxDialog,
          ),
          if (_boxes.length > 1)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'حذف الصندوق',
              onPressed: _confirmDeleteBox,
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _boxes.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index == _boxes.length) {
                  return ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('صندوق جديد'),
                    onPressed: _showAddBoxDialog,
                  );
                }
                final isSelected = index == _selectedBoxIndex;
                return ChoiceChip(
                  label: Text(_boxes[index].name),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() => _selectedBoxIndex = index);
                  },
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStat('الدخل', box.totalIncome, Colors.green),
                _buildStat('المصاريف', box.totalExpense, Colors.red),
                _buildStat('الصافي', box.balance, Colors.teal),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: 'سجّل في ${box.name}: صرفت 5000 خبز',
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _processCommand,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _processCommand(_controller.text),
                  icon: const Icon(Icons.send),
                  tooltip: 'إضافة',
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: _isListening ? Colors.red : Colors.teal,
                  ),
                  onPressed: _toggleListening,
                  icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                  tooltip: 'أمر صوتي',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: box.items.isEmpty
                ? Center(
                    child: Text(
                      'لا توجد عمليات في "${box.name}" بعد.\nاكتب أو اضغط على الميكروفون وقل: صرفت 5000 خبز',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: box.items.length,
                    itemBuilder: (context, index) {
                      final item = box.items[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: item.isIncome
                                ? Colors.green.shade100
                                : Colors.red.shade100,
                            child: Icon(
                              item.isIncome
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              color: item.isIncome ? Colors.green : Colors.red,
                            ),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.isIncome ? 'دخل' : 'مصروف'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.amount.toStringAsFixed(0),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color:
                                      item.isIncome ? Colors.green : Colors.red,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  setState(() => box.items.removeAt(index));
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStat(String label, double value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        const SizedBox(height: 4),
        Text(
          value.toStringAsFixed(0),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
