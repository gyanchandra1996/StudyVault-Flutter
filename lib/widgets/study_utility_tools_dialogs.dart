import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr/qr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';
import '../screens/stopwatch_screen.dart';
import '../services/share_service.dart';

const Color _kUtilityPurple = Color(0xFF5B3DF5);
const Color _kUtilityLavender = Color(0xFFF6F5FF);

// ==================== 1. SMART CALCULATOR SUITE (BASIC/SCIENTIFIC, AGE, BMI) ====================
void showScientificCalculatorDialog(BuildContext context,
    {int initialTab = 0}) {
  showDialog(
    context: context,
    builder: (_) => _ScientificCalculatorDialog(initialTab: initialTab),
  );
}

class _ScientificCalculatorDialog extends StatefulWidget {
  final int initialTab;
  const _ScientificCalculatorDialog({this.initialTab = 0});

  @override
  State<_ScientificCalculatorDialog> createState() =>
      _ScientificCalculatorDialogState();
}

class _ScientificCalculatorDialogState
    extends State<_ScientificCalculatorDialog> {
  late int _activeTab; // 0: Calc, 1: Age, 2: BMI

  // Calc state
  String _display = '0';
  String _expression = '';
  double? _firstOperand;
  String? _operator;
  bool _shouldReset = false;
  bool _scientificMode = false;
  bool _useRadians = false;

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
    if (_display == 'Error') {
      setState(() {
        _display = '0';
        _expression = '';
        _firstOperand = null;
        _operator = null;
        _shouldReset = false;
      });
      return;
    }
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
      _expression =
          '${_formatNum(_firstOperand!)} $_operator ${_formatNum(second)} =';
      _display = _formatNum(res);
      _firstOperand = null;
      _operator = null;
      _shouldReset = true;
    });
  }

  void _applyUnary(String fn) {
    final val = double.tryParse(_display);
    if (val == null) return;
    final angle = _useRadians ? val : val * math.pi / 180;
    double res = val;
    switch (fn) {
      case '√':
        res = val < 0 ? double.nan : math.sqrt(val);
        break;
      case 'x²':
        res = val * val;
        break;
      case 'sin':
        res = math.sin(angle);
        if (res.abs() < 1e-12) res = 0;
        break;
      case 'cos':
        res = math.cos(angle);
        if (res.abs() < 1e-12) res = 0;
        break;
      case 'tan':
        final cosVal = math.cos(angle);
        res = cosVal.abs() < 1e-12 ? double.nan : math.tan(angle);
        if (!res.isNaN && res.abs() < 1e-12) res = 0;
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
            child: Text('Smart Calculator',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          if (_activeTab == 0) ...[
            if (_scientificMode)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(
                    _useRadians ? 'RAD' : 'DEG',
                    style: const TextStyle(
                        fontSize: 10.5, fontWeight: FontWeight.bold),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _useRadians = !_useRadians),
                ),
              ),
            ChoiceChip(
              label: Text(
                _scientificMode ? 'Sci' : 'Basic',
                style: TextStyle(
                    fontSize: 11,
                    color: _scientificMode ? Colors.white : _kUtilityPurple),
              ),
              selected: _scientificMode,
              selectedColor: _kUtilityPurple,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _scientificMode = v),
            ),
          ],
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
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1E293B)
                      : _kUtilityLavender,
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
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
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
                  color: sel
                      ? Colors.white
                      : (Theme.of(context).brightness == Brightness.dark
                          ? Colors.white70
                          : const Color(0xFF334155)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStandardCalcTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final basicRows = [
      ['C', '±', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
      ['0', '.', '⌫', '='],
    ];
    final sciRows = [
      ['sin', 'cos', 'tan', 'π'],
      ['log', 'ln', '√', '^'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : _kUtilityLavender,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_expression.isNotEmpty)
                Text(
                  _expression,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              Text(
                _display,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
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
                            backgroundColor: isDark
                                ? const Color(0xFF312E81)
                                : const Color(0xFFEDE9FE),
                            foregroundColor:
                                isDark ? Colors.white : _kUtilityPurple,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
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
                          child: Text(k,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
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
                                  ? (isDark
                                      ? const Color(0xFF312E81)
                                      : const Color(0xFFEDE9FE))
                                  : (isDark
                                      ? const Color(0xFF1E293B)
                                      : Colors.grey.shade100),
                          foregroundColor: k == '='
                              ? Colors.white
                              : isOp
                                  ? (isDark ? Colors.white : _kUtilityPurple)
                                  : (isDark
                                      ? Colors.white
                                      : const Color(0xFF1E293B)),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          if (k == 'C') {
                            setState(() {
                              _display = '0';
                              _expression = '';
                              _firstOperand = null;
                              _operator = null;
                              _shouldReset = false;
                            });
                          } else if (k == '⌫') {
                            setState(() {
                              if (_display == 'Error' || _shouldReset) {
                                _display = '0';
                                _shouldReset = false;
                              } else {
                                final trimmed =
                                    _display.substring(0, _display.length - 1);
                                _display = (trimmed.isEmpty || trimmed == '-')
                                    ? '0'
                                    : trimmed;
                              }
                            });
                          } else if (k == '±') {
                            final v = double.tryParse(_display);
                            if (v != null && v != 0) {
                              setState(() => _display = _formatNum(-v));
                            }
                          } else if (k == '%') {
                            final v = double.tryParse(_display);
                            if (v != null) {
                              setState(() {
                                _expression = '$_display%';
                                _display = _formatNum(v / 100);
                                _shouldReset = true;
                              });
                            }
                          } else if (k == '=') {
                            _calculate();
                          } else if (isOp) {
                            _onOperator(k);
                          } else {
                            _onDigit(k);
                          }
                        },
                        child: Text(k,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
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
        const Text('Date of Birth',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 44),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon:
              const Icon(Icons.cake_rounded, size: 18, color: _kUtilityPurple),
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
        const Text('Calculate Age As Of',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 44),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.calendar_today_rounded,
              size: 17, color: _kUtilityPurple),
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
                const Text('Your Exact Age',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  '$years Yrs  •  $months Mos  •  $days Days',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17.5,
                      fontWeight: FontWeight.bold),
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
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _kUtilityPurple,
                side: const BorderSide(color: _kUtilityPurple),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.share_rounded, size: 17),
              label: const Text('Share Age Result',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                final dobStr = DateFormat('dd MMM yyyy').format(_dob);
                final asOfStr = DateFormat('dd MMM yyyy').format(_asOfDate);
                ShareService.shareText(
                  '🎂 Age Calculation (SmartDesk)\n'
                  'Date of Birth: $dobStr\n'
                  'As of: $asOfStr\n'
                  'Exact Age: $years Years, $months Months, $days Days\n'
                  'Total Months: ${years * 12 + months}\n'
                  'Total Weeks: ${totalDays ~/ 7}\n'
                  'Total Days: $totalDays\n'
                  'Next Birthday In: $nextBdayDays days',
                  title: 'Age Result',
                );
              },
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
          Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Text(val,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: _kUtilityPurple)),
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
                  style: TextStyle(
                      fontSize: 11.5,
                      color: _useMetric ? Colors.white : _kUtilityPurple)),
              selected: _useMetric,
              selectedColor: _kUtilityPurple,
              onSelected: (_) => setState(() => _useMetric = true),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Imperial (ft / lb)',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: !_useMetric ? Colors.white : _kUtilityPurple)),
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
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _heightInCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Inches (in)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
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
                style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: badgeColor),
              ),
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  category,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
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
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569)),
                ),
              ],
            ],
          ),
        ),
        if (bmi > 0) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _kUtilityPurple,
                side: const BorderSide(color: _kUtilityPurple),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.share_rounded, size: 17),
              label: const Text('Share BMI Result',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                final heightDesc = _useMetric
                    ? '${_heightCmCtrl.text.trim()} cm'
                    : '${_heightFtCtrl.text.trim()} ft ${_heightInCtrl.text.trim()} in';
                final weightDesc =
                    '${_weightCtrl.text.trim()} ${_useMetric ? 'kg' : 'lbs'}';
                ShareService.shareText(
                  '⚖️ BMI Report (SmartDesk)\n'
                  'Height: $heightDesc | Weight: $weightDesc\n'
                  'BMI: ${bmi.toStringAsFixed(1)} ($category)\n'
                  'Healthy Weight Range: ${minHealthyKg.toStringAsFixed(1)} – ${maxHealthyKg.toStringAsFixed(1)} kg',
                  title: 'BMI Report',
                );
              },
            ),
          ),
        ],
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
  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  late DateTime _date1 = _dayOnly(DateTime.now());
  late DateTime _date2 = _dayOnly(DateTime.now().add(const Duration(days: 30)));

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
    final diffDays = _dayOnly(_date2).difference(_dayOnly(_date1)).inDays.abs();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.schedule_rounded, color: Color(0xFF059669)),
          SizedBox(width: 8),
          Text('Time & Date Converter',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Time Unit Converter',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: _valCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Enter Value',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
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
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: _secondsFactor.keys
                          .map((u) => DropdownMenuItem(
                              value: u,
                              child: Text(u,
                                  style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _fromUnit = v ?? 'Hours'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child:
                        Icon(Icons.swap_horiz_rounded, color: _kUtilityPurple),
                  ),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _toUnit,
                      decoration: InputDecoration(
                        labelText: 'To',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      items: _secondsFactor.keys
                          .map((u) => DropdownMenuItem(
                              value: u,
                              child: Text(u,
                                  style: const TextStyle(fontSize: 12.5))))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _toUnit = v ?? 'Minutes'),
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
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF065F46)),
                ),
              ),
              const Divider(height: 22),
              const Text('World Clock Reference',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              _tzRow('IST (India, +5:30)',
                  nowUtc.add(const Duration(hours: 5, minutes: 30))),
              _tzRow('UTC / GMT (+0:00)', nowUtc),
              _tzRow('EST (New York, -5:00)',
                  nowUtc.subtract(const Duration(hours: 5))),
              _tzRow(
                  'JST (Tokyo, +9:00)', nowUtc.add(const Duration(hours: 9))),
              const Divider(height: 22),
              const Text('Date Difference Calculator',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                        if (p != null) setState(() => _date1 = _dayOnly(p));
                      },
                      child: Text(DateFormat('dd MMM yy').format(_date1),
                          style: const TextStyle(fontSize: 12)),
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
                        if (p != null) setState(() => _date2 = _dayOnly(p));
                      },
                      child: Text(DateFormat('dd MMM yy').format(_date2),
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Difference: $diffDays Days (${(diffDays / 7).toStringAsFixed(1)} Weeks)',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                      color: _kUtilityPurple),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }

  Widget _tzRow(String label, DateTime dt) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
          Text(DateFormat('hh:mm a • dd MMM').format(dt),
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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

class _UnitConverterDialogState extends State<_UnitConverterDialog>
    with SingleTickerProviderStateMixin {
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
  final List<String> _tempUnits = const [
    'Celsius (°C)',
    'Fahrenheit (°F)',
    'Kelvin (K)'
  ];
  String _tempFrom = 'Celsius (°C)';
  String _tempTo = 'Fahrenheit (°F)';

  // Currency (USD-based rates; live third-party API with offline cache fallback)
  static const String _ratesCacheKey = 'currency_live_rates_usd_v1';
  static const String _ratesUpdatedKey = 'currency_live_rates_updated_v1';
  static const Map<String, String> _currencyLabels = {
    'INR': 'INR (₹)',
    'USD': 'USD (\$)',
    'EUR': 'EUR (€)',
    'GBP': 'GBP (£)',
    'AED': 'AED (د.إ)',
    'JPY': 'JPY (¥)',
    'AUD': 'AUD (A\$)',
    'CAD': 'CAD (C\$)',
    'SGD': 'SGD (S\$)',
    'CHF': 'CHF (Fr)',
    'SAR': 'SAR (﷼)',
    'CNY': 'CNY (¥)',
  };

  // Fallback USD -> Currency rates if offline and never fetched
  Map<String, double> _usdRates = {
    'USD': 1.0,
    'INR': 84.5,
    'EUR': 0.92,
    'GBP': 0.79,
    'AED': 3.67,
    'JPY': 150.5,
    'AUD': 1.53,
    'CAD': 1.39,
    'SGD': 1.34,
    'CHF': 0.88,
    'SAR': 3.75,
    'CNY': 7.24,
  };
  String _curFrom = 'USD';
  String _curTo = 'INR';
  bool _isFetchingRates = false;
  bool _isLiveRate = false;
  DateTime? _ratesUpdatedAt;
  String? _rateError;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
        length: 4, vsync: this, initialIndex: widget.initialTab.clamp(0, 3));
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAndFetchCurrencyRates();
  }

  Future<void> _loadAndFetchCurrencyRates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_ratesCacheKey);
      final updatedMs = prefs.getInt(_ratesUpdatedKey);
      if (cachedJson != null) {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        final loaded = <String, double>{};
        decoded.forEach((k, v) {
          if (v is num) loaded[k] = v.toDouble();
        });
        if (loaded.isNotEmpty && mounted) {
          setState(() {
            _usdRates = {..._usdRates, ...loaded};
            _isLiveRate = true;
            if (updatedMs != null) {
              _ratesUpdatedAt = DateTime.fromMillisecondsSinceEpoch(updatedMs);
            }
          });
        }
      }
    } catch (_) {}

    // Auto-refresh if no timestamp or older than 30 minutes
    final shouldFetch = _ratesUpdatedAt == null ||
        DateTime.now().difference(_ratesUpdatedAt!).inMinutes >= 30;
    if (shouldFetch) {
      await _fetchLiveCurrencyRates();
    }
  }

  Future<void> _fetchLiveCurrencyRates() async {
    if (_isFetchingRates) return;
    setState(() {
      _isFetchingRates = true;
      _rateError = null;
    });

    Map<String, double>? fetched;

    // Primary: open.er-api.com (no API key required, supports INR/AED/SAR/etc.)
    try {
      final resp = await http
          .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final rates = json['rates'] as Map<String, dynamic>?;
        if (rates != null && rates.isNotEmpty) {
          fetched = {};
          for (final code in _currencyLabels.keys) {
            final v = rates[code];
            if (v is num) fetched[code] = v.toDouble();
          }
          fetched['USD'] = 1.0;
        }
      }
    } catch (_) {}

    // Fallback: api.frankfurter.app
    if (fetched == null || fetched.length < 4) {
      try {
        final resp = await http
            .get(Uri.parse('https://api.frankfurter.app/latest?from=USD'))
            .timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final json = jsonDecode(resp.body) as Map<String, dynamic>;
          final rates = json['rates'] as Map<String, dynamic>?;
          if (rates != null && rates.isNotEmpty) {
            fetched = {'USD': 1.0};
            for (final code in _currencyLabels.keys) {
              final v = rates[code];
              if (v is num) fetched[code] = v.toDouble();
            }
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (fetched != null && fetched.isNotEmpty) {
      final now = DateTime.now();
      setState(() {
        _usdRates = {..._usdRates, ...fetched!};
        _isLiveRate = true;
        _ratesUpdatedAt = now;
        _isFetchingRates = false;
        _rateError = null;
      });
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_ratesCacheKey, jsonEncode(_usdRates));
        await prefs.setInt(_ratesUpdatedKey, now.millisecondsSinceEpoch);
      } catch (_) {}
    } else {
      setState(() {
        _isFetchingRates = false;
        _rateError =
            'Offline — showing ${_isLiveRate ? "last cached" : "reference"} rates';
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  double _computeCurrencyAmount(double val) {
    final fromRate = _usdRates[_curFrom] ?? 1.0;
    final toRate = _usdRates[_curTo] ?? 1.0;
    if (fromRate <= 0) return 0.0;
    return (val / fromRate) * toRate;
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
        final res = _computeCurrencyAmount(val);
        return '${_fmt(res)} ${_currencyLabels[_curTo] ?? _curTo}';
    }
  }

  String _fmt(double v) =>
      v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  Widget build(BuildContext context) {
    final idx = _tabCtrl.index;
    final List<String> currentKeys = idx == 0
        ? _lengthFactors.keys.toList()
        : idx == 1
            ? _weightFactors.keys.toList()
            : idx == 2
                ? _tempUnits
                : _currencyLabels.keys.toList();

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

    final resultText = _computeResult();
    final inputRaw =
        _inputCtrl.text.trim().isEmpty ? '0' : _inputCtrl.text.trim();
    final oneUnitRate = idx == 3 ? _computeCurrencyAmount(1.0) : 0.0;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.swap_horiz_rounded, color: _kUtilityPurple),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Unit Converters',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          if (idx == 3)
            IconButton(
              tooltip: 'Refresh Live Rates',
              visualDensity: VisualDensity.compact,
              onPressed: _isFetchingRates ? null : _fetchLiveCurrencyRates,
              icon: _isFetchingRates
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _kUtilityPurple),
                    )
                  : const Icon(Icons.refresh_rounded,
                      color: _kUtilityPurple, size: 20),
            ),
        ],
      ),
      content: SizedBox(
        width: 325,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                controller: _tabCtrl,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: _kUtilityPurple,
                indicatorColor: _kUtilityPurple,
                labelStyle:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Enter Value',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: fromVal,
                decoration: InputDecoration(
                  labelText: 'From',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
                items: currentKeys
                    .map((k) => DropdownMenuItem(
                          value: k,
                          child: Text(
                            idx == 3 ? (_currencyLabels[k] ?? k) : k,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ))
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
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _kUtilityPurple,
                  ),
                  icon: const Icon(Icons.swap_vert_rounded, size: 17),
                  label: const Text('Swap',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  onPressed: () {
                    setState(() {
                      if (idx == 0) {
                        final t = _lenFrom;
                        _lenFrom = _lenTo;
                        _lenTo = t;
                      } else if (idx == 1) {
                        final t = _wtFrom;
                        _wtFrom = _wtTo;
                        _wtTo = t;
                      } else if (idx == 2) {
                        final t = _tempFrom;
                        _tempFrom = _tempTo;
                        _tempTo = t;
                      } else {
                        final t = _curFrom;
                        _curFrom = _curTo;
                        _curTo = t;
                      }
                    });
                  },
                ),
              ),
              DropdownButtonFormField<String>(
                value: toVal,
                decoration: InputDecoration(
                  labelText: 'To',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
                items: currentKeys
                    .map((k) => DropdownMenuItem(
                          value: k,
                          child: Text(
                            idx == 3 ? (_currencyLabels[k] ?? k) : k,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ))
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
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      resultText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : _kUtilityPurple,
                      ),
                    ),
                    if (idx == 3) ...[
                      const SizedBox(height: 4),
                      Text(
                        '1 $_curFrom = ${_fmt(oneUnitRate)} $_curTo',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : const Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (idx == 3) ...[
                const SizedBox(height: 8),
                Text(
                  _rateError ??
                      (_isLiveRate && _ratesUpdatedAt != null
                          ? 'Live API rates • Updated ${DateFormat('dd MMM, hh:mm a').format(_ratesUpdatedAt!)}'
                          : 'Fetching live exchange rates...'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _rateError != null
                        ? Colors.orange.shade800
                        : Colors.green.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kUtilityPurple,
                      side: const BorderSide(color: _kUtilityPurple),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: const Text('Share Conversion',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () {
                      final rateStamp = _ratesUpdatedAt != null
                          ? DateFormat('dd MMM yyyy, hh:mm a')
                              .format(_ratesUpdatedAt!)
                          : 'Reference';
                      ShareService.shareText(
                        '💱 Currency Conversion (SmartDesk)\n'
                        '$inputRaw ${_currencyLabels[_curFrom] ?? _curFrom} = $resultText\n'
                        'Rate: 1 $_curFrom = ${_fmt(oneUnitRate)} $_curTo\n'
                        'Updated: $rateStamp',
                        title: 'Currency Conversion',
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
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
    final words =
        text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    final chars = text.length;
    final lines = text.isEmpty ? 0 : text.split('\n').length;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.text_fields_rounded, color: _kUtilityPurple),
          SizedBox(width: 8),
          Text('Text Tools (Case & Count)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1E293B)
                      : _kUtilityLavender,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      'Words: $words',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : _kUtilityPurple,
                      ),
                    ),
                    Text(
                      'Chars: $chars',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : _kUtilityPurple,
                      ),
                    ),
                    Text(
                      'Lines: $lines',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : _kUtilityPurple,
                      ),
                    ),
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
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _toolBtn(
                      'UPPERCASE',
                      () =>
                          setState(() => _textCtrl.text = text.toUpperCase())),
                  _toolBtn(
                      'lowercase',
                      () =>
                          setState(() => _textCtrl.text = text.toLowerCase())),
                  _toolBtn(
                      'Title Case',
                      () =>
                          setState(() => _textCtrl.text = _toTitleCase(text))),
                  _toolBtn(
                      'Trim Spaces',
                      () => setState(() => _textCtrl.text =
                          text.replaceAll(RegExp(r' +'), ' ').trim())),
                  _toolBtn(
                      'Reverse',
                      () => setState(() =>
                          _textCtrl.text = text.split('').reversed.join())),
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
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }

  Widget _toolBtn(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label,
          style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _kUtilityPurple)),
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
  final _ctrl = TextEditingController(text: 'https://smartdesk.study');
  final _labelCtrl = TextEditingController();
  List<Map<String, dynamic>> _savedQrs = [];
  bool _showSavedList = false;
  bool _isSavingOrSharing = false;

  @override
  void initState() {
    super.initState();
    _loadSavedQrs();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedQrs() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query('saved_qr_codes', orderBy: 'created_at DESC');
      if (mounted) {
        setState(() => _savedQrs = rows);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save QR locally: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<Uint8List?> _renderQrPngBytes(List<List<bool>> matrix) async {
    try {
      final n = matrix.length;
      final double imageSize = n > 65 ? 1024 : (n > 45 ? 840 : 640);
      final double padding = imageSize * 0.075;
      final recorder = ui.PictureRecorder();
      final canvas =
          Canvas(recorder, Rect.fromLTWH(0, 0, imageSize, imageSize));

      // White quiet-zone background for reliable scanning
      canvas.drawRect(
        Rect.fromLTWH(0, 0, imageSize, imageSize),
        Paint()..color = Colors.white,
      );

      final cell = (imageSize - padding * 2) / n;
      final darkPaint = Paint()..color = const Color(0xFF1E1B4B);
      for (int r = 0; r < n; r++) {
        for (int c = 0; c < n; c++) {
          if (matrix[r][c]) {
            canvas.drawRect(
              Rect.fromLTWH(padding + c * cell, padding + r * cell, cell + 0.35,
                  cell + 0.35),
              darkPaint,
            );
          }
        }
      }

      final picture = recorder.endRecording();
      final img = await picture.toImage(imageSize.toInt(), imageSize.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareQr(List<List<bool>> matrix, String text) async {
    if (_isSavingOrSharing) return;
    setState(() => _isSavingOrSharing = true);
    try {
      final bytes = await _renderQrPngBytes(matrix);
      if (bytes == null) return;
      final tempDir = await getTemporaryDirectory();
      final file = File(
          '${tempDir.path}/smartdesk_qr_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes, flush: true);
      final saved = await ShareService.shareFile(file.path,
          title: 'QR Code: $text', mimeType: 'image/png');
      if (!saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not open share sheet for QR image.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Share failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingOrSharing = false);
    }
  }

  Future<void> _downloadQr(List<List<bool>> matrix) async {
    if (_isSavingOrSharing) return;
    setState(() => _isSavingOrSharing = true);
    try {
      final bytes = await _renderQrPngBytes(matrix);
      if (bytes == null) return;
      final fileName =
          'SmartDesk_QR_${DateTime.now().millisecondsSinceEpoch}.png';
      final savedLocation =
          await ShareService.saveImageToDownloads(bytes, fileName);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedLocation != null
                ? 'QR saved to $savedLocation'
                : 'Failed to save QR image',
          ),
          backgroundColor:
              savedLocation != null ? const Color(0xFF059669) : Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingOrSharing = false);
    }
  }

  Future<void> _saveLocally(String text) async {
    final label = _labelCtrl.text.trim().isNotEmpty
        ? _labelCtrl.text.trim()
        : (text.length > 28 ? '${text.substring(0, 28)}...' : text);
    try {
      final db = await AppDatabase.instance.database;
      await db.insert('saved_qr_codes', {
        'label': label,
        'content': text,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      _labelCtrl.clear();
      await _loadSavedQrs();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved "$label" locally!'),
            backgroundColor: _kUtilityPurple,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save QR locally: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteSavedQr(int id) async {
    try {
      final db = await AppDatabase.instance.database;
      await db.delete('saved_qr_codes', where: 'id = ?', whereArgs: [id]);
      await _loadSavedQrs();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save QR locally: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final text =
        _ctrl.text.trim().isEmpty ? 'SmartDesk Study App' : _ctrl.text.trim();
    final byteLen = utf8.encode(text).length;
    final matrix = _PureQrEncoder.encode(text);
    final previewSize = (matrix != null && matrix.length > 45) ? 216.0 : 185.0;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.qr_code_2_rounded, color: Color(0xFFEA580C)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isHi ? 'QR कोड जनरेटर' : 'QR Code Generator',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: _kUtilityPurple,
            ),
            icon: Icon(
                _showSavedList
                    ? Icons.qr_code_rounded
                    : Icons.bookmarks_outlined,
                size: 16),
            label: Text(
              _showSavedList
                  ? (isHi ? 'बनाएं' : 'Create')
                  : (isHi
                      ? 'सेव (${_savedQrs.length})'
                      : 'Saved (${_savedQrs.length})'),
              style:
                  const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
            onPressed: () => setState(() => _showSavedList = !_showSavedList),
          ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: _showSavedList
              ? _buildSavedQrsView()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _ctrl,
                      minLines: 2,
                      maxLines: 4,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: isHi
                            ? 'लिंक, नोट या लंबा टेक्स्ट दर्ज करें'
                            : 'Enter Link, Note or Long Text',
                        helperText: isHi
                            ? '$byteLen / 2953 बाइट्स • लंबे व हिन्दी टेक्स्ट सपोर्टेड'
                            : '$byteLen / 2953 UTF-8 bytes • Long & Hindi text supported',
                        helperStyle: const TextStyle(fontSize: 10.5),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _labelCtrl,
                      decoration: InputDecoration(
                        labelText: isHi
                            ? 'लेबल (वैकल्पिक, लोकल सेव के लिए)'
                            : 'Label (Optional, for local save)',
                        hintText: isHi
                            ? 'जैसे: मेरे नोट्स लिंक / WiFi'
                            : 'e.g. My Notes Link / WiFi',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (matrix == null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          isHi
                              ? 'टेक्स्ट बहुत लंबा है (अधिकतम 2953 UTF-8 बाइट्स)।'
                              : 'Text too long (max 2953 UTF-8 bytes for QR code).',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.redAccent, fontSize: 12),
                        ),
                      )
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE0DAFF)),
                        ),
                        child: CustomPaint(
                          size: Size(previewSize, previewSize),
                          painter: _QrMatrixPainter(matrix),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kUtilityPurple,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 16),
                              label: Text(
                                isHi ? 'शेयर' : 'Share',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              onPressed: _isSavingOrSharing
                                  ? null
                                  : () => _shareQr(matrix, text),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              icon:
                                  const Icon(Icons.download_rounded, size: 16),
                              label: Text(
                                isHi ? 'डाउनलोड' : 'Download',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              onPressed: _isSavingOrSharing
                                  ? null
                                  : () => _downloadQr(matrix),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFEA580C),
                            side: const BorderSide(color: Color(0xFFEA580C)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon:
                              const Icon(Icons.bookmark_add_outlined, size: 17),
                          label: Text(
                            isHi
                                ? 'ऐप में लोकल सेव करें'
                                : 'Save Locally in App',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => _saveLocally(text),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: text));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content:
                      Text(isHi ? 'टेक्स्ट कॉपी हो गया!' : 'Text copied!')),
            );
          },
          child: Text(isHi ? 'टेक्स्ट कॉपी' : 'Copy Text'),
        ),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isHi ? 'बंद करें' : 'Close')),
      ],
    );
  }

  Widget _buildSavedQrsView() {
    if (_savedQrs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Column(
          children: [
            Icon(Icons.qr_code_2_rounded, size: 42, color: Colors.grey),
            SizedBox(height: 8),
            Text('No saved QR codes yet.',
                style: TextStyle(fontWeight: FontWeight.w600)),
            SizedBox(height: 4),
            Text(
              'Generate a QR and tap "Save Locally in App" to keep it here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: _savedQrs.map((item) {
        final id = item['id'] as int;
        final label = (item['label'] as String?) ?? 'QR';
        final content = (item['content'] as String?) ?? '';
        final matrix = _PureQrEncoder.encode(content);
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E293B)
                : _kUtilityLavender,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white12
                  : const Color(0xFFE0DAFF),
            ),
          ),
          child: Row(
            children: [
              if (matrix != null)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: CustomPaint(
                    size: const Size(42, 42),
                    painter: _QrMatrixPainter(matrix),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _ctrl.text = content;
                      _labelCtrl.text = label;
                      _showSavedList = false;
                    });
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
              if (matrix != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Share QR',
                  icon: const Icon(Icons.share_rounded,
                      size: 18, color: _kUtilityPurple),
                  onPressed: () => _shareQr(matrix, content),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline,
                    size: 18, color: Colors.red),
                onPressed: () => _deleteSavedQr(id),
              ),
            ],
          ),
        );
      }).toList(),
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
          canvas.drawRect(
              Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.matrix != matrix;
}

/// Pure-Dart QR Code Encoder supporting all QR versions (V1–V40, up to 2,953 UTF-8 bytes)
/// including long links, notes, and Hindi/Devanagari text completely offline.
class _PureQrEncoder {
  static List<List<bool>>? encode(String text) {
    final byteLen = utf8.encode(text).length;
    if (byteLen > 2953) return null;
    try {
      final qrCode = QrCode.fromData(
        data: text,
        errorCorrectLevel: QrErrorCorrectLevel.L,
      );
      final qrImage = QrImage(qrCode);
      final n = qrImage.moduleCount;
      return List.generate(
        n,
        (r) => List.generate(n, (c) => qrImage.isDark(r, c)),
      );
    } catch (_) {
      return null;
    }
  }
}

// ==================== 6. STUDY STOPWATCH & LAP LOGGER ====================
void showStopwatchStudyLogDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.timer_rounded, color: _kUtilityPurple),
          SizedBox(width: 8),
          Text('Study Stopwatch & Laps',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      content: const SizedBox(
        width: 340,
        child: StopwatchPanel(isDialog: true),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const StopwatchScreen()));
          },
          child: const Text('Full Screen'),
        ),
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
      ],
    ),
  );
}
