import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/providers/app_provider.dart';
import '../../core/theme/app_theme.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  String? _examType;
  DateTime? _examDate;
  double _dailyHours = 2.0;

  final List<String> _examTypes = [
    'GCE Advanced Level',
    'GCE Ordinary Level',
    'Baccalauréat',
    'BEPC',
    'Probatoire',
    'Custom / Other',
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AppProvider>().currentUser!;
    _nameCtrl = TextEditingController(text: user.name);
    _examType = user.examType;
    _examDate = user.examDate;
    _dailyHours = user.dailyStudyHours;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 1000)),
    );
    if (picked != null) {
      setState(() => _examDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _examDate == null || _examType == null) return;

    final provider = context.read<AppProvider>();
    final updated = provider.currentUser!.copyWith(
      name: _nameCtrl.text.trim(),
      examType: _examType!,
      examDate: _examDate!,
      dailyStudyHours: _dailyHours,
    );

    await provider.updateUserProfile(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully!')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Full Name', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(hintText: 'Your name'),
                validator: (v) => v == null || v.isEmpty ? 'Please enter your name' : null,
              ),
              const SizedBox(height: 24),
              
              Text('Exam Goal', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _examTypes.contains(_examType) ? _examType : 'Custom / Other',
                decoration: const InputDecoration(prefixIcon: Icon(Icons.school_outlined)),
                items: _examTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _examType = v),
              ),
              const SizedBox(height: 24),

              Text('Exam Date', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              InkWell(
                onTap: _selectDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 12),
                      Text(
                        _examDate == null ? 'Select Date' : DateFormat('MMMM d, yyyy').format(_examDate!),
                        style: GoogleFonts.inter(color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Daily Study Goal', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  Text('${_dailyHours.toStringAsFixed(1)} hrs', style: GoogleFonts.outfit(color: AppColors.primary, fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(
                value: _dailyHours,
                min: 0.5,
                max: 12.0,
                divisions: 23,
                label: '${_dailyHours.toStringAsFixed(1)} hrs',
                onChanged: (v) => setState(() => _dailyHours = v),
              ),
              const SizedBox(height: 48),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _save,
                  child: const Text('Save Changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
