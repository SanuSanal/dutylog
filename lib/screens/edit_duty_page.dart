import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/widget/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class EditDutyPage extends StatefulWidget {
  final DateTime editingDate;
  final String dutyType;
  final String comment;
  final Roster roster;

  const EditDutyPage(
      {super.key,
      required this.editingDate,
      required this.dutyType,
      required this.comment,
      required this.roster});

  @override
  EditDutyPageState createState() => EditDutyPageState();
}

class EditDutyPageState extends State<EditDutyPage> {
  late DutyType _selectedDuty;
  late TextEditingController _commentController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _selectedDuty = DutyType.fromCode(widget.dutyType);
    _commentController = TextEditingController(
      text: widget.comment,
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await DutyApi.instance.saveDuty(widget.roster, widget.editingDate,
          _selectedDuty.code, _commentController.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: TopBar(title: 'Edit duty'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSummary(text),
                const SizedBox(height: 24),
                Text('Duty', style: text.titleLarge),
                const SizedBox(height: 12),
                Row(
                  spacing: 8,
                  children: [
                    for (final type in DutyType.values)
                      Expanded(child: _buildChoice(type)),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Comment', style: text.titleLarge),
                const SizedBox(height: 12),
                TextField(
                  controller: _commentController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      hintText: 'For example, who you swapped with'),
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 500,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                spacing: 12,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: Text(_isSaving ? 'Saving…' : 'Save'),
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

  /// Previews the day as it will look on the home page.
  Widget _buildSummary(TextTheme text) {
    final onColor = _selectedDuty.onColor;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _selectedDuty.color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEEE d MMMM').format(widget.editingDate),
                  style: text.titleMedium?.copyWith(color: onColor),
                ),
                const SizedBox(height: 4),
                Text(
                  _selectedDuty.label,
                  style: text.displaySmall?.copyWith(color: onColor),
                ),
              ],
            ),
          ),
          Icon(_selectedDuty.icon, size: 40, color: onColor),
        ],
      ),
    );
  }

  Widget _buildChoice(DutyType type) {
    final isSelected = type == _selectedDuty;
    final colors = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      label: type.label,
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      onTap: () => setState(() => _selectedDuty = type),
      child: Material(
        color: type.color,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: isSelected
              ? BorderSide(
                  color: colors.onSurface,
                  width: 3,
                  strokeAlign: BorderSide.strokeAlignOutside)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => setState(() => _selectedDuty = type),
          child: Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Icon(type.icon, color: type.onColor),
                  const SizedBox(height: 4),
                  Text(
                    type.shortLabel,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: type.onColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
