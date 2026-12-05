import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

const Color _kUtilityPurple = Color(0xFF5B3DF5);
const Color _kUtilityLavender = Color(0xFFF6F5FF);

// ==================== 1. SMART CALCULATOR SUITE (BASIC/SCIENTIFIC, AGE, BMI) ====================
void showScientificCalculatorDialog(BuildContext context, {int initialTab = 0}) {
  showDialog(
    context: context,
    builder: (_) => _ScientificCalculatorDialog(initialTab: initialTab),
  );
}

class _ScientificCalculatorDialog extends StatefulWidget {
  final int initialTab;
  const _ScientificCalculatorDialog({this.initialTab = 0});

  @override
  State<_ScientificCalculatorDialog> createState() => _ScientificCalculatorDialogState();
}

class _ScientificCalculatorDialogState extends State<_ScientificCalculatorDialog> {
  late int _activeTab; // 0: Calc, 1: Age, 2: BMI

  // Calc state
  String _display = '0';
  String _expression = '';
  double? _firstOperand;
  String? _operator;
  bool _shouldReset = false;
  bool _scientificMode = false;

  // Age Calculator state
  DateTime _dob = DateTime(2002, 1, 1);
  DateTime _asOfDate = DateTime.now();

  // BMI Calculator state
  bool _useMetric = true;
  final _heightCmCtrl = TextEditingController(text: '170');
  final _heightFtCtrl = TextEditingController(text: '5');
  final _heightInCtrl = TextEditingController(text: '7');
  final _weightCtrl = TextEditingController(text: '65');

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 2);
  }

  @override
  void dispose() {
    _heightCmCtrl.dispose();
    _heightFtCtrl.dispose();
    _heightInCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  String _formatNum(double val) {
    if (val.isNaN || val.isInfinite) return 'Error';
    if (val.abs() > 1e12 || (val != 0 && val.abs() < 1e-6)) {
      return val.toStringAsExponential(4);
    }
    if (val % 1 == 0) return val.toInt().toString();
    return val.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  void _onDigit(String d) {
    setState(() {
      if (_display == 'Error') _display = '0';
      if (_shouldReset || _display == '0') {
        _display = d == '.' ? '0.' : d;
        _shouldReset = false;
      } else {
        if (d == '.' && _display.contains('.')) return;
        _display += d;
      }
    });
  }

  void _onOperator(String op) {
    final val = double.tryParse(_display);
    if (val == null) return;
    if (_firstOperand != null && _operator != null && !_shouldReset) {
      _calculate();
    }
    setState(() {
      _firstOperand = double.tryParse(_display);
      _operator = op;
      _expression = '$_display $op';
      _shouldReset = true;
    });
  }

  void _calculate() {
    if (_firstOperand == null || _operator == null) return;
    final second = double.tryParse(_display);
    if (second == null) return;
    double res = second;
    switch (_operator) {
      case '+':
        res = _firstOperand! + second;
        break;
      case '-':
        res = _firstOperand! - second;
        break;
      case '×':
        res = _firstOperand! * second;
        break;
      case '÷':
        res = second == 0 ? double.nan : _firstOperand! / second;
        break;
      case '^':
        res = math.pow(_firstOperand!, second).toDouble();
        break;
    }
    setState(() {
      _expression = '${_formatNum(_firstOperand!)} $_operator ${_formatNum(second)} =';
      _display = _formatNum(res);
      _firstOperand = null;
      _operator = null;
      _shouldReset = true;
    });
  }

  void _applyUnary(String fn) {
    final val = double.tryParse(_display);
    if (val == null) return;
    double res = val;
    switch (fn) {
      case '√':
        res = val < 0 ? double.nan : math.sqrt(val);
        break;
      case 'x²':
        res = val * val;
        break;
      case 'sin':
        res = math.sin(val * math.pi / 180);
        break;
      case 'cos':
        res = math.cos(val * math.pi / 180);
        break;
      case 'tan':
        res = math.tan(val * math.pi / 180);
        break;
      case 'log':
        res = val <= 0 ? double.nan : math.log(val) / math.ln10;
        break;
      case 'ln':
        res = val <= 0 ? double.nan : math.log(val);
        break;
      case '1/x':
        res = val == 0 ? double.nan : 1 / val;
        break;
    }
    setState(() {
      _expression = '$fn($_display)';
      _display = _formatNum(res);
      _shouldReset = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.calculate_rounded, color: _kUtilityPurple),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Smart Calculator', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          if (_activeTab == 0)
            ChoiceChip(
              label: Text(
                _scientificMode ? 'Sci' : 'Basic',
                style: TextStyle(fontSize: 11, color: _scientificMode ? Colors.white : _kUtilityPurple),
              ),
              selected: _scientificMode,
              selectedColor: _kUtilityPurple,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _scientificMode = v),
            ),
        ],
      ),
      content: SizedBox(
        width: 310,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 3 Mode Pills: Calc | Age | BMI
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _kUtilityLavender,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _modeTab(0, 'Calculator', Icons.calculate_outlined),
                    _modeTab(1, 'Age', Icons.cake_outlined),
                    _modeTab(2, 'BMI', Icons.monitor_weight_outlined),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_activeTab == 0) _buildStandardCalcTab(),
              if (_activeTab == 1) _buildAgeCalculatorTab(),
              if (_activeTab == 2) _buildBmiCalculatorTab(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }

  Widget _modeTab(int idx, String label, IconData icon) {
    final sel = _activeTab == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = idx),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: sel ? _kUtilityPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: sel ? Colors.white : _kUtilityPurple),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: sel ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStandardCalcTab() {
    final basicRows = [
      ['C', '√', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['0', '.', '⌫', '='],
    ];
    final sciRows = [
      ['sin', 'cos', 'tan', 'π'],
      ['log', 'ln', 'x²', '^'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _kUtilityLavender,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE0DAFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_expression.isNotEmpty)
                Text(
                  _expression,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              Text(
                _display,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_scientificMode) ...[
          ...sciRows.map((row) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: row.map((k) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEDE9FE),
                            foregroundColor: _kUtilityPurple,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () {
                            if (k == 'π') {
                              setState(() {
                                _display = _formatNum(math.pi);
                                _shouldReset = true;
                              });
                            } else if (k == '^') {
                              _onOperator('^');
                            } else {
                              _applyUnary(k);
                            }
                          },
                          child: Text(k, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              )),
        ],
        ...basicRows.map((row) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: row.map((k) {
                  final isOp = ['÷', '×', '-', '+', '='].contains(k);
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: k == '='
                              ? _kUtilityPurple
                              : isOp
                                  ? const Color(0xFFEDE9FE)
                                  : Colors.grey.shade100,
                          foregroundColor: k == '='
                              ? Colors.white
                              : isOp
                                  ? _kUtilityPurple
                                  : const Color(0xFF1E293B),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          if (k == 'C') {
                            setState(() {
                              _display = '0';
                              _expression = '';
                              _firstOperand = null;
                              _operator = null;
                            });
                          } else if (k == '⌫') {
                            setState(() {
                              _display = _display.length > 1 ? _display.substring(0, _display.length - 1) : '0';
                            });
                          } else if (k == '√') {
                            _applyUnary('√');
                          } else if (k == '%') {
                            final v = double.tryParse(_display);
                            if (v != null) setState(() => _display = _formatNum(v / 100));
                          } else if (k == '=') {
                            _calculate();
                          } else if (isOp) {
                            _onOperator(k);
                          } else {
                            _onDigit(k);
                          }
                        },
                        child: Text(k, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            )),
      ],
    );
  }

  Widget _buildAgeCalculatorTab() {
    final start = DateTime(_dob.year, _dob.month, _dob.day);
    final end = DateTime(_asOfDate.year, _asOfDate.month, _asOfDate.day);
    final bool valid = !end.isBefore(start);

    int years = 0;
    int months = 0;
    int days = 0;
    int totalDays = 0;
    int nextBdayDays = 0;

    if (valid) {
      years = end.year - start.year;
      months = end.month - start.month;
      days = end.day - start.day;
      if (days < 0) {
        final prevMonthLastDay = DateTime(end.year, end.month, 0).day;
        days += prevMonthLastDay;
        months--;
      }
      if (months < 0) {
        months += 12;
        years--;
      }
      totalDays = end.difference(start).inDays;

      DateTime nextBday = DateTime(end.year, start.month, start.day);
      if (!nextBday.isAfter(end)) {
        nextBday = DateTime(end.year + 1, start.month, start.day);
      }
      nextBdayDays = nextBday.difference(end).inDays;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Date of Birth', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.cake_rounded, size: 18, color: _kUtilityPurple),
          label: Text(DateFormat('dd MMMM yyyy').format(_dob)),
          onPressed: () async {
            final p = await showDatePicker(
              context: context,
              initialDate: _dob,
              firstDate: DateTime(1920),
              lastDate: DateTime.now(),
            );
            if (p != null) setState(() => _dob = p);
          },
        ),
        const SizedBox(height: 10),
        const Text('Calculate Age As Of', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.calendar_today_rounded, size: 17, color: _kUtilityPurple),
          label: Text(DateFormat('dd MMMM yyyy').format(_asOfDate)),
          onPressed: () async {
            final p = await showDatePicker(
              context: context,
              initialDate: _asOfDate,
              firstDate: DateTime(1920),
              lastDate: DateTime(2100),
            );
            if (p != null) setState(() => _asOfDate = p);
          },
        ),
        const SizedBox(height: 14),
        if (!valid)
          const Text('Target date must be on or after Date of Birth.',
              style: TextStyle(color: Colors.redAccent, fontSize: 12.5))
        else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_kUtilityPurple, Color(0xFF8B5CF6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text('Your Exact Age', style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  '$years Yrs  •  $months Mos  •  $days Days',
                  style: const TextStyle(color: Colors.white, fontSize: 17.5, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kUtilityLavender,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _statRow('Total Months', '${years * 12 + months} months'),
                _statRow('Total Weeks', '${totalDays ~/ 7} weeks'),
                _statRow('Total Days', '$totalDays days'),
                _statRow('Next Birthday In', '$nextBdayDays days 🎂'),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _statRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Text(val, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: _kUtilityPurple)),
        ],
      ),
    );
  }

  Widget _buildBmiCalculatorTab() {
    double heightMeters = 1.70;
    double weightKg = double.tryParse(_weightCtrl.text.trim()) ?? 65;

    if (_useMetric) {
      final cm = double.tryParse(_heightCmCtrl.text.trim()) ?? 170;
      heightMeters = cm / 100.0;
    } else {
      final ft = double.tryParse(_heightFtCtrl.text.trim()) ?? 5;
      final inch = double.tryParse(_heightInCtrl.text.trim()) ?? 7;
      heightMeters = ((ft * 12) + inch) * 0.0254;
      weightKg = weightKg * 0.45359237; // lb -> kg
    }

    final double bmi = (heightMeters > 0 && weightKg > 0)
        ? weightKg / (heightMeters * heightMeters)
        : 0;
    final double minHealthyKg = 18.5 * heightMeters * heightMeters;
    final double maxHealthyKg = 24.9 * heightMeters * heightMeters;

    String category = 'Enter valid values';
    Color badgeColor = Colors.grey;
    if (bmi > 0) {
      if (bmi < 18.5) {
        category = 'Underweight';
        badgeColor = const Color(0xFF2563EB);
      } else if (bmi < 25) {
        category = 'Normal (Healthy)';
        badgeColor = const Color(0xFF059669);
      } else if (bmi < 30) {
        category = 'Overweight';
        badgeColor = const Color(0xFFEA580C);
      } else {
        category = 'Obese';
        badgeColor = const Color(0xFFE11D48);
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ChoiceChip(
              label: Text('Metric (cm / kg)',
                  style: TextStyle(fontSize: 11.5, color: _useMetric ? Colors.white : _kUtilityPurple)),
              selected: _useMetric,
              selectedColor: _kUtilityPurple,
              onSelected: (_) => setState(() => _useMetric = true),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Imperial (ft / lb)',
                  style: TextStyle(fontSize: 11.5, color: !_useMetric ? Colors.white : _kUtilityPurple)),
              selected: !_useMetric,
              selectedColor: _kUtilityPurple,
              onSelected: (_) => setState(() => _useMetric = false),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_useMetric)
          TextField(
            controller: _heightCmCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Height (cm)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _heightFtCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Feet (ft)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _heightInCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Inches (in)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 10),
        TextField(
          controller: _weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: _useMetric ? 'Weight (kg)' : 'Weight (lbs)',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: badgeColor.withOpacity(0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: badgeColor.withOpacity(0.35)),
          ),
          child: Column(
            children: [
              Text(
                bmi > 0 ? bmi.toStringAsFixed(1) : '--',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: badgeColor),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  category,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              if (bmi > 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ((bmi - 12) / 28).clamp(0.05, 1.0),
                    minHeight: 7,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Healthy range: ${minHealthyKg.toStringAsFixed(1)} – ${maxHealthyKg.toStringAsFixed(1)} kg',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ==================== 2. TIME & DATE CONVERTER ====================
void showTimeConverterDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => const _TimeConverterDialog(),
  );
}

class _TimeConverterDialog extends StatefulWidget {
  const _TimeConverterDialog();

  @override
  State<_TimeConverterDialog> createState() => _TimeConverterDialogState();
}

class _TimeConverterDialogState extends State<_TimeConverterDialog> {
  final _valCtrl = TextEditingController(text: '1');
  String _fromUnit = 'Hours';
  String _toUnit = 'Minutes';
  DateTime _date1 = DateTime.now();
  DateTime _date2 = DateTime.now().add(const Duration(days: 30));

  static const Map<String, double> _secondsFactor = {
    'Seconds': 1,
    'Minutes': 60,
    'Hours': 3600,
    'Days': 86400,
    'Weeks': 604800,
  };

  @override
  void dispose() {
    _valCtrl.dispose();
    super.dispose();
  }

  double get _convertedValue {
    final input = double.tryParse(_valCtrl.text.trim()) ?? 0;
    final inSeconds = input * (_secondsFactor[_fromUnit] ?? 1);
    return inSeconds / (_secondsFactor[_toUnit] ?? 1);
  }

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final diffDays = _date2.difference(_date1).inDays.abs();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.schedule_rounded, color: Color(0xFF059669)),
          SizedBox(width: 8),
          Text('Time & Date Converter', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Time Unit Converter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: _valCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Enter Value',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _fromUnit,
                      decoration: InputDecoration(
                        labelText: 'From',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: _secondsFactor.keys
                          .map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) => setState(() => _fromUnit = v ?? 'Hours'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.swap_horiz_rounded, color: _kUtilityPurple),
                  ),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _toUnit,
                      decoration: InputDecoration(
                        labelText: 'To',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: _secondsFactor.keys
                          .map((u) => DropdownMenuItem(value: u, child: Text(u, style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) => setState(() => _toUnit = v ?? 'Minutes'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${_valCtrl.text.isEmpty ? "0" : _valCtrl.text} $_fromUnit = ${_convertedValue.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '')} $_toUnit',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF065F46)),
                ),
              ),
              const Divider(height: 22),
              const Text('World Clock Reference', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              _tzRow('IST (India, +5:30)', nowUtc.add(const Duration(hours: 5, minutes: 30))),
              _tzRow('UTC / GMT (+0:00)', nowUtc),
              _tzRow('EST (New York, -5:00)', nowUtc.subtract(const Duration(hours: 5))),
              _tzRow('JST (Tokyo, +9:00)', nowUtc.add(const Duration(hours: 9))),
              const Divider(height: 22),
              const Text('Date Difference Calculator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _date1,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (p != null) setState(() => _date1 = p);
                      },
                      child: Text(DateFormat('dd MMM yy').format(_date1), style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text('to', style: TextStyle(fontSize: 12)),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _date2,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (p != null) setState(() => _date2 = p);
                      },
                      child: Text(DateFormat('dd MMM yy').format(_date2), style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Difference: $diffDays Days (${(diffDays / 7).toStringAsFixed(1)} Weeks)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: _kUtilityPurple),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }

  Widget _tzRow(String label, DateTime dt) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Text(DateFormat('hh:mm a • dd MMM').format(dt),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

// ==================== 3. UNIT CONVERTERS (LENGTH, WEIGHT, TEMP, CURRENCY) ====================
void showUnitConverterDialog(BuildContext context, {int initialTab = 0}) {
  showDialog(
    context: context,
    builder: (_) => _UnitConverterDialog(initialTab: initialTab),
  );
}

class _UnitConverterDialog extends StatefulWidget {
  final int initialTab;
  const _UnitConverterDialog({required this.initialTab});

  @override
  State<_UnitConverterDialog> createState() => _UnitConverterDialogState();
}

class _UnitConverterDialogState extends State<_UnitConverterDialog> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _inputCtrl = TextEditingController(text: '1');

  // Length (base: meter)
  static const Map<String, double> _lengthFactors = {
    'Meter (m)': 1.0,
    'Kilometer (km)': 1000.0,
    'Centimeter (cm)': 0.01,
    'Millimeter (mm)': 0.001,
    'Inch (in)': 0.0254,
    'Foot (ft)': 0.3048,
    'Yard (yd)': 0.9144,
    'Mile (mi)': 1609.344,
  };
  String _lenFrom = 'Kilometer (km)';
  String _lenTo = 'Meter (m)';

  // Weight (base: gram)
  static const Map<String, double> _weightFactors = {
    'Kilogram (kg)': 1000.0,
    'Gram (g)': 1.0,
    'Milligram (mg)': 0.001,
    'Pound (lb)': 453.59237,
    'Ounce (oz)': 28.34952,
    'Metric Ton (t)': 1000000.0,
  };
  String _wtFrom = 'Kilogram (kg)';
  String _wtTo = 'Pound (lb)';

  // Temperature
  final List<String> _tempUnits = const ['Celsius (°C)', 'Fahrenheit (°F)', 'Kelvin (K)'];
  String _tempFrom = 'Celsius (°C)';
  String _tempTo = 'Fahrenheit (°F)';

  // Currency (base: INR approximate reference rates)
  static const Map<String, double> _currencyToInr = {
    'INR (₹)': 1.0,
    'USD (\$)': 84.5,
    'EUR (€)': 91.2,
    'GBP (£)': 107.4,
    'AED (د.إ)': 23.0,
    'JPY (¥)': 0.56,
    'AUD (A\$)': 55.1,
    'CAD (C\$)': 60.8,
  };
  String _curFrom = 'USD (\$)';
  String _curTo = 'INR (₹)';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: widget.initialTab.clamp(0, 3));
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  String _computeResult() {
    final val = double.tryParse(_inputCtrl.text.trim()) ?? 0.0;
    switch (_tabCtrl.index) {
      case 0:
        final base = val * (_lengthFactors[_lenFrom] ?? 1.0);
        final res = base / (_lengthFactors[_lenTo] ?? 1.0);
        return '${_fmt(res)} $_lenTo';
      case 1:
        final base = val * (_weightFactors[_wtFrom] ?? 1.0);
        final res = base / (_weightFactors[_wtTo] ?? 1.0);
        return '${_fmt(res)} $_wtTo';
      case 2:
        double celsius = val;
        if (_tempFrom.startsWith('Fahrenheit')) celsius = (val - 32) * 5 / 9;
        if (_tempFrom.startsWith('Kelvin')) celsius = val - 273.15;
        double res = celsius;
        if (_tempTo.startsWith('Fahrenheit')) res = (celsius * 9 / 5) + 32;
        if (_tempTo.startsWith('Kelvin')) res = celsius + 273.15;
        return '${_fmt(res)} $_tempTo';
      case 3:
      default:
        final inr = val * (_currencyToInr[_curFrom] ?? 1.0);
        final res = inr / (_currencyToInr[_curTo] ?? 1.0);
        return '${_fmt(res)} $_curTo';
    }
  }

  String _fmt(double v) => v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  Widget build(BuildContext context) {
    final idx = _tabCtrl.index;
    final List<String> currentKeys = idx == 0
        ? _lengthFactors.keys.toList()
        : idx == 1
            ? _weightFactors.keys.toList()
            : idx == 2
                ? _tempUnits
                : _currencyToInr.keys.toList();

    final String fromVal = idx == 0
        ? _lenFrom
        : idx == 1
            ? _wtFrom
            : idx == 2
                ? _tempFrom
                : _curFrom;
    final String toVal = idx == 0
        ? _lenTo
        : idx == 1
            ? _wtTo
            : idx == 2
                ? _tempTo
                : _curTo;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.swap_horiz_rounded, color: _kUtilityPurple),
          SizedBox(width: 8),
          Text('Unit Converters', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TabBar(
              controller: _tabCtrl,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: _kUtilityPurple,
              indicatorColor: _kUtilityPurple,
              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              tabs: const [
                Tab(text: 'Length'),
                Tab(text: 'Weight'),
                Tab(text: 'Temp'),
                Tab(text: 'Currency'),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _inputCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Enter Value',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: fromVal,
              decoration: InputDecoration(
                labelText: 'From',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              items: currentKeys
                  .map((k) => DropdownMenuItem(value: k, child: Text(k, style: const TextStyle(fontSize: 13))))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  if (idx == 0) _lenFrom = v;
                  if (idx == 1) _wtFrom = v;
                  if (idx == 2) _tempFrom = v;
                  if (idx == 3) _curFrom = v;
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: toVal,
              decoration: InputDecoration(
                labelText: 'To',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              items: currentKeys
                  .map((k) => DropdownMenuItem(value: k, child: Text(k, style: const TextStyle(fontSize: 13))))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  if (idx == 0) _lenTo = v;
                  if (idx == 1) _wtTo = v;
                  if (idx == 2) _tempTo = v;
                  if (idx == 3) _curTo = v;
                });
              },
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEDE9FE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _computeResult(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _kUtilityPurple),
              ),
            ),
            if (idx == 3)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Offline approximate reference rates',
                  style: TextStyle(fontSize: 10.5, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

// ==================== 4. TEXT TOOLS (CASE, WORD COUNT, CLEANER) ====================
void showTextToolsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => const _TextToolsDialog(),
  );
}

class _TextToolsDialog extends StatefulWidget {
  const _TextToolsDialog();

  @override
  State<_TextToolsDialog> createState() => _TextToolsDialogState();
}

class _TextToolsDialogState extends State<_TextToolsDialog> {
  final _textCtrl = TextEditingController();

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  String _toTitleCase(String s) {
    return s.split(RegExp(r'(\s+)')).map((word) {
      if (word.trim().isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join();
  }

  @override
  Widget build(BuildContext context) {
    final text = _textCtrl.text;
    final words = text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    final chars = text.length;
    final lines = text.isEmpty ? 0 : text.split('\n').length;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.text_fields_rounded, color: _kUtilityPurple),
          SizedBox(width: 8),
          Text('Text Tools (Case & Count)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _kUtilityLavender,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('Words: $words', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _kUtilityPurple)),
                    Text('Chars: $chars', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _kUtilityPurple)),
                    Text('Lines: $lines', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _kUtilityPurple)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _textCtrl,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Paste or type your notes/essay here...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _toolBtn('UPPERCASE', () => setState(() => _textCtrl.text = text.toUpperCase())),
                  _toolBtn('lowercase', () => setState(() => _textCtrl.text = text.toLowerCase())),
                  _toolBtn('Title Case', () => setState(() => _textCtrl.text = _toTitleCase(text))),
                  _toolBtn('Trim Spaces', () => setState(() => _textCtrl.text = text.replaceAll(RegExp(r' +'), ' ').trim())),
                  _toolBtn('Reverse', () => setState(() => _textCtrl.text = text.split('').reversed.join())),
                  _toolBtn('Clear', () => setState(() => _textCtrl.clear())),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _textCtrl.text));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Copied text to clipboard!')),
            );
          },
          child: const Text('Copy'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }

  Widget _toolBtn(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _kUtilityPurple)),
      backgroundColor: const Color(0xFFEDE9FE),
      onPressed: onTap,
    );
  }
}

// ==================== 5. PURE-DART QR CODE GENERATOR ====================
void showQrCodeToolDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => const _QrCodeToolDialog(),
  );
}

class _QrCodeToolDialog extends StatefulWidget {
  const _QrCodeToolDialog();

  @override
  State<_QrCodeToolDialog> createState() => _QrCodeToolDialogState();
}

class _QrCodeToolDialogState extends State<_QrCodeToolDialog> {
  final _ctrl = TextEditingController(text: 'https://medhavi.study');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _ctrl.text.trim().isEmpty ? 'Medhavi Study App' : _ctrl.text.trim();
    final matrix = _PureQrEncoder.encode(text);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.qr_code_2_rounded, color: Color(0xFFEA580C)),
          SizedBox(width: 8),
          Text('QR Code Generator', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _ctrl,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Enter Link, Note or Text (up to 78 chars)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 16),
              if (matrix == null)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Text too long (max 78 UTF-8 bytes for offline QR).',
                      style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE0DAFF)),
                  ),
                  child: CustomPaint(
                    size: const Size(190, 190),
                    painter: _QrMatrixPainter(matrix),
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'Scan with any phone camera',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: text));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Text copied!')),
            );
          },
          child: const Text('Copy Text'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final List<List<bool>> matrix;
  const _QrMatrixPainter(this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    final n = matrix.length;
    final cell = size.width / n;
    final paint = Paint()..color = const Color(0xFF1E1B4B);
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) => true;
}

/// Pure-Dart QR Code Encoder supporting Version 2 (25x25) & Version 4 (33x33), EC Level L, Byte Mode.
class _PureQrEncoder {
  static final List<int> _exp = _buildExp();
  static final List<int> _log = _buildLog(_exp);

  static List<int> _buildExp() {
    final exp = List<int>.filled(512, 0);
    int x = 1;
    for (int i = 0; i < 255; i++) {
      exp[i] = x;
      exp[i + 255] = x;
      x <<= 1;
      if ((x & 0x100) != 0) x ^= 0x11D;
    }
    return exp;
  }

  static List<int> _buildLog(List<int> exp) {
    final log = List<int>.filled(256, 0);
    for (int i = 0; i < 255; i++) {
      log[exp[i]] = i;
    }
    return log;
  }

  static int _gfMul(int a, int b) => (a == 0 || b == 0) ? 0 : _exp[_log[a] + _log[b]];

  static List<int> _rsGenerator(int degree) {
    var gen = <int>[1];
    for (int i = 0; i < degree; i++) {
      final factor = [1, _exp[i]];
      final next = List<int>.filled(gen.length + 1, 0);
      for (int a = 0; a < gen.length; a++) {
        for (int b = 0; b < factor.length; b++) {
          next[a + b] ^= _gfMul(gen[a], factor[b]);
        }
      }
      gen = next;
    }
    return gen;
  }

  static List<int> _rsRemainder(List<int> data, int ecLen) {
    final gen = _rsGenerator(ecLen);
    final res = List<int>.from(data)..addAll(List<int>.filled(ecLen, 0));
    for (int i = 0; i < data.length; i++) {
      final coef = res[i];
      if (coef != 0) {
        for (int j = 0; j < gen.length; j++) {
          res[i + j] ^= _gfMul(gen[j], coef);
        }
      }
    }
    return res.sublist(data.length);
  }

  static List<List<bool>>? encode(String text) {
    final bytes = Uint8List.fromList(utf8.encode(text));
    if (bytes.length > 78) return null;

    final bool useV2 = bytes.length <= 32;
    final int version = useV2 ? 2 : 4;
    final int size = version * 4 + 17; // 25 or 33
    final int dataCount = useV2 ? 34 : 80;
    final int ecCount = useV2 ? 10 : 20;

    // Bit buffer: Mode (0100) + Length (8 bits) + Bytes + Terminator + Pad
    final bits = <int>[];
    void addBits(int val, int len) {
      for (int i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    addBits(4, 4); // Byte mode
    addBits(bytes.length, 8);
    for (final b in bytes) {
      addBits(b, 8);
    }
    final maxBits = dataCount * 8;
    final term = (maxBits - bits.length).clamp(0, 4);
    addBits(0, term);
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    final dataCodewords = <int>[];
    for (int i = 0; i < bits.length; i += 8) {
      int byteVal = 0;
      for (int j = 0; j < 8; j++) {
        byteVal = (byteVal << 1) | bits[i + j];
      }
      dataCodewords.add(byteVal);
    }
    bool togglePad = true;
    while (dataCodewords.length < dataCount) {
      dataCodewords.add(togglePad ? 0xEC : 0x11);
      togglePad = !togglePad;
    }

    final ecCodewords = _rsRemainder(dataCodewords, ecCount);
    final allCodewords = [...dataCodewords, ...ecCodewords];
    final finalBits = <int>[];
    for (final cw in allCodewords) {
      for (int i = 7; i >= 0; i--) {
        finalBits.add((cw >> i) & 1);
      }
    }
    // Remainder bits (7 for V2..V6)
    finalBits.addAll(List<int>.filled(7, 0));

    final matrix = List.generate(size, (_) => List<bool>.filled(size, false));
    final isFunc = List.generate(size, (_) => List<bool>.filled(size, false));

    void setFunc(int r, int c, bool val) {
      if (r >= 0 && r < size && c >= 0 && c < size) {
        matrix[r][c] = val;
        isFunc[r][c] = true;
      }
    }

    void drawFinder(int r0, int c0) {
      for (int dr = -1; dr <= 7; dr++) {
        for (int dc = -1; dc <= 7; dc++) {
          final r = r0 + dr;
          final c = c0 + dc;
          if (r < 0 || r >= size || c < 0 || c >= size) continue;
          final in7 = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6;
          final dark = in7 &&
              (dr == 0 || dr == 6 || dc == 0 || dc == 6 || (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
          setFunc(r, c, dark);
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, size - 7);
    drawFinder(size - 7, 0);

    // Alignment pattern at (18, 18) for V2 or (26, 26) for V4
    final align = useV2 ? 18 : 26;
    for (int dr = -2; dr <= 2; dr++) {
      for (int dc = -2; dc <= 2; dc++) {
        final dark = dr == -2 || dr == 2 || dc == -2 || dc == 2 || (dr == 0 && dc == 0);
        setFunc(align + dr, align + dc, dark);
      }
    }

    // Timing patterns
    for (int i = 8; i < size - 8; i++) {
      setFunc(6, i, i % 2 == 0);
      setFunc(i, 6, i % 2 == 0);
    }

    // Dark module
    setFunc(size - 8, 8, true);

    // Format info (Level L, Mask 0 -> 0x77C4)
    const int fmt = 0x77C4;
    for (int i = 0; i < 15; i++) {
      final bit = ((fmt >> i) & 1) == 1;
      if (i < 6) {
        setFunc(i, 8, bit);
      } else if (i < 8) {
        setFunc(i + 1, 8, bit);
      } else {
        setFunc(size - 15 + i, 8, bit);
      }
      if (i < 8) {
        setFunc(8, size - 1 - i, bit);
      } else if (i < 9) {
        setFunc(8, 15 - i, bit);
      } else {
        setFunc(8, 14 - i, bit);
      }
    }

    // Data placement (zig-zag) with Mask 0: (r + c) % 2 == 0
    int bitIdx = 0;
    int col = size - 1;
    bool upward = true;
    while (col > 0) {
      if (col == 6) col--;
      for (int step = 0; step < size; step++) {
        final r = upward ? (size - 1 - step) : step;
        for (int dc = 0; dc < 2; dc++) {
          final c = col - dc;
          if (!isFunc[r][c]) {
            final rawBit = bitIdx < finalBits.length ? finalBits[bitIdx++] : 0;
            final masked = ((r + c) % 2 == 0) ? (rawBit == 0) : (rawBit == 1);
            matrix[r][c] = masked;
          }
        }
      }
      col -= 2;
      upward = !upward;
    }

    return matrix;
  }
}
