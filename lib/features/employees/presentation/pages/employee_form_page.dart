import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/router/navigation.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/responsive.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/adaptive_grid.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/app_assets.dart';
import 'package:hr_management/core/widgets/app_feedback_dialog.dart';
import 'package:hr_management/core/widgets/form_fields.dart';
import 'package:hr_management/core/widgets/inline_banner.dart';
import 'package:hr_management/core/widgets/info_row.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/employees/domain/employee_rules.dart';
import 'package:hr_management/features/employees/domain/entities/department.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';
import 'package:hr_management/features/employees/domain/entities/employee_draft.dart';
import 'package:hr_management/features/employees/domain/entities/gender.dart';
import 'package:hr_management/features/employees/presentation/cubit/employee_form_cubit.dart';
import 'package:hr_management/features/employees/presentation/utils/employee_validators.dart';

/// Create (`employeeId == null`) or edit an employee.
class EmployeeFormPage extends StatelessWidget {
  const EmployeeFormPage({super.key, this.employeeId});

  final String? employeeId;

  bool get _isEditing => employeeId != null;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<EmployeeFormCubit, EmployeeFormState>(
      listenWhen: (p, c) => p.submitStatus != c.submitStatus,
      listener: (context, state) async {
        final cubit = context.read<EmployeeFormCubit>();
        if (state.submitStatus == SubmissionStatus.success) {
          // Reached only after the backend confirmed the operation.
          await AppFeedback.success(
            context,
            illustration: AppIllustration.success,
          );
          if (!context.mounted) return;
          context.popOrGo(AppRoutes.employees, true);
        } else if (state.submitStatus == SubmissionStatus.failure) {
          // Problems tied to one field are shown under that text field.
          final failure = state.submitFailure;
          if (failure is ConflictFailure && failure.field != null) return;
          await AppFeedback.error(
            context,
            failure: state.submitFailure,
            onRetry: cubit.retrySubmit,
          );
        }
      },
      builder: (context, state) {
        // On a phone the on-screen keyboard leaves little room, so the title
        // is hidden while typing to keep the fields and the save bar visible.
        final keyboardOpen =
            Responsive.isCompact(context) &&
            MediaQuery.viewInsetsOf(context).bottom > 0;
        return ContentFrame(
          maxWidth: 1180,
          child: Column(
            children: [
              if (!keyboardOpen) ...[
                PageHeader(
                  title: _isEditing ? 'تعديل بيانات الموظف' : 'إضافة موظف',
                  leading: IconButton(
                    tooltip: 'رجوع',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.popOrGo(AppRoutes.employees),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Expanded(child: _body(context, state)),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, EmployeeFormState state) {
    final cubit = context.read<EmployeeFormCubit>();
    final loadFailure = state.loadFailure;
    switch (state.loadStatus) {
      case ViewStatus.initial:
      case ViewStatus.loading:
        return const LoadingView();
      case ViewStatus.failure:
        return ErrorView(
          failure: loadFailure!,
          onRetry: () => cubit.init(employeeId: employeeId),
        );
      case ViewStatus.success:
        return _EmployeeForm(
          initial: state.initial,
          departments: state.departments,
          submitting: state.submitStatus == SubmissionStatus.submitting,
          fieldFailure: state.submitStatus == SubmissionStatus.failure &&
                  state.submitFailure is ConflictFailure
              ? state.submitFailure as ConflictFailure
              : null,
          onSubmit: cubit.submit,
        );
    }
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({
    required this.departments,
    required this.submitting,
    required this.onSubmit,
    this.initial,
    this.fieldFailure,
  });

  /// Server-side conflict (duplicate phone, check constraint...). When it
  /// names a field, the message is shown under that field.
  final ConflictFailure? fieldFailure;

  final Employee? initial;
  final List<Department> departments;
  final bool submitting;
  final ValueChanged<EmployeeDraft> onSubmit;

  @override
  State<_EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<_EmployeeForm> {
  final _formKey = GlobalKey<FormState>();
  final _phoneKey = GlobalKey<FormFieldState<String>>();
  final _nationalIdKey = GlobalKey<FormFieldState<String>>();

  /// Value sent to the server for each field, to know which server error
  /// still applies. Once the text changes, the server error disappears.
  final Map<String, String> _sentValues = {};
  final Map<String, String> _serverMessages = {};

  late final TextEditingController _fullName;
  late final TextEditingController _address;
  late final TextEditingController _nationality;
  late final TextEditingController _phone;
  late final TextEditingController _nationalId;
  late final TextEditingController _salary;

  DateTime? _dateOfBirth;
  DateTime? _contractDate;
  Gender? _gender;
  ClockTime? _checkIn;
  ClockTime? _checkOut;
  String? _departmentId;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _fullName = TextEditingController(text: e?.fullName);
    _address = TextEditingController(text: e?.address);
    _nationality = TextEditingController(text: e?.nationality);
    _phone = TextEditingController(text: e?.phone);
    _nationalId = TextEditingController(text: e?.nationalId);
    _salary = TextEditingController(
      text: e == null ? null : _plainNumber(e.salary),
    );
    _dateOfBirth = e?.dateOfBirth;
    _contractDate = e?.contractDate;
    _gender = e?.gender;
    _checkIn = e?.checkInTime;
    _checkOut = e?.checkOutTime;
    _departmentId = e?.departmentId;
  }

  @override
  void didUpdateWidget(covariant _EmployeeForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final failure = widget.fieldFailure;
    if (failure == null || failure == oldWidget.fieldFailure) return;
    final field = failure.field;
    if (field == null) return;
    _serverMessages[field] = failure.message;
    final key = field == 'phone' ? _phoneKey : _nationalIdKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      key.currentState?.validate();
      final ctx = key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  @override
  void dispose() {
    _fullName.dispose();
    _address.dispose();
    _nationality.dispose();
    _phone.dispose();
    _nationalId.dispose();
    _salary.dispose();
    super.dispose();
  }

  static String _plainNumber(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  String _normalized(String field, String raw) => field == 'phone'
      ? EmployeeRules.normalizePhone(raw)
      : EmployeeRules.normalizeNationalId(raw);

  /// Message from the last server rejection, only while the text is unchanged.
  String? _serverError(String field, String? value) {
    final message = _serverMessages[field];
    if (message == null || value == null) return null;
    return _sentValues[field] == _normalized(field, value) ? message : null;
  }

  /// The national id depends on the gender and the birth date, so re-check it
  /// when either one changes.
  void _recheckNationalId() {
    if (_nationalId.text.trim().isEmpty) return;
    _nationalIdKey.currentState?.validate();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final phone = EmployeeRules.normalizePhone(_phone.text);
    final nationalId = EmployeeRules.normalizeNationalId(_nationalId.text);
    _sentValues['phone'] = phone;
    _sentValues['national_id'] = nationalId;
    widget.onSubmit(
      EmployeeDraft(
        fullName: _fullName.text,
        address: _address.text,
        dateOfBirth: _dateOfBirth!,
        gender: _gender!,
        nationality: _nationality.text,
        phone: phone,
        nationalId: nationalId,
        contractDate: _contractDate!,
        salary: EmployeeValidators.parseSalary(_salary.text),
        checkInTime: _checkIn!,
        checkOutTime: _checkOut!,
        departmentId: _departmentId,
      ),
    );
  }

  /// Active departments, plus the employee's current one even if inactive.
  List<Department> get _selectableDepartments {
    final currentId = widget.initial?.departmentId;
    return widget.departments
        .where((d) => d.isActive || d.id == currentId)
        .toList();
  }

  /// Cancel + save. Full-width pair on phones, end-aligned on larger screens.
  Widget _actions(BuildContext context) {
    final cancel = OutlinedButton(
      onPressed: widget.submitting
          ? null
          : () => context.popOrGo(AppRoutes.employees),
      child: const Text('إلغاء'),
    );
    final save = FilledButton(
      onPressed: widget.submitting ? null : _save,
      child: widget.submitting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(widget.initial == null ? 'إضافة الموظف' : 'حفظ التعديلات'),
    );
    if (Responsive.isCompact(context)) {
      return Row(
        children: [
          Expanded(child: cancel),
          const SizedBox(width: AppSpacing.sm),
          Expanded(flex: 2, child: save),
        ],
      );
    }
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [cancel, save],
    );
  }

  @override
  Widget build(BuildContext context) {
    final departments = _selectableDepartments;
    final now = DateTime.now();

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Only the fields scroll; the action bar below stays pinned so the
          // save button is always visible next to the data.
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (departments.isEmpty) ...[
                    const InlineBanner(
                      message: 'لا توجد أقسام متاحة. يمكنك حفظ الموظف دون قسم.',
                      tone: StatusTone.info,
                      icon: Icons.info_outline,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.sm + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('البيانات الشخصية'),
                        AdaptiveGrid(
                          minItemWidth: 220,
                        spacing: 16,
                          children: [
                            TextFormField(
                              controller: _fullName,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'الاسم الكامل',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: EmployeeValidators.fullName,
                            ),
                            DropdownButtonFormField<Gender>(
                              initialValue: _gender,
                              decoration: const InputDecoration(
                                labelText: 'النوع',
                                prefixIcon: Icon(Icons.people_outline),
                              ),
                              items: [
                                for (final g in Gender.values)
                                  DropdownMenuItem<Gender>(
                                    value: g,
                                    child: Text(g.label),
                                  ),
                              ],
                              onChanged: (value) {
                                setState(() => _gender = value);
                                _recheckNationalId();
                              },
                              validator: EmployeeValidators.gender,
                            ),
                            AppDateField(
                              label: 'تاريخ الميلاد',
                              initialValue: _dateOfBirth,
                              firstDate: DateTime(1940),
                              lastDate: now,
                              onChanged: (value) {
                                _dateOfBirth = value;
                                _recheckNationalId();
                              },
                              validator: EmployeeValidators.dateOfBirth,
                            ),
                            TextFormField(
                              controller: _nationality,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'الجنسية',
                                prefixIcon: Icon(Icons.public_outlined),
                              ),
                              validator: EmployeeValidators.nationality,
                            ),
                            TextFormField(
                              key: _phoneKey,
                              controller: _phone,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.left,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'رقم الهاتف',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                              validator: (v) =>
                                  EmployeeValidators.phone(v) ??
                                  _serverError('phone', v),
                            ),
                            TextFormField(
                              key: _nationalIdKey,
                              controller: _nationalId,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.left,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الرقم القومي',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              validator: (v) =>
                                  EmployeeValidators.nationalId(
                                    v,
                                    dateOfBirth: _dateOfBirth,
                                    isMale: _gender == null
                                        ? null
                                        : _gender == Gender.male,
                                  ) ??
                                  _serverError('national_id', v),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _address,
                          minLines: 1,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'العنوان',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          validator: EmployeeValidators.address,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.sm + 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('بيانات العمل'),
                        AdaptiveGrid(
                          minItemWidth: 220,
                        spacing: 16,
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: _departmentId ?? '',
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'القسم (اختياري)',
                                prefixIcon: Icon(Icons.business_outlined),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('بدون قسم'),
                                ),
                                for (final d in departments)
                                  DropdownMenuItem<String>(
                                    value: d.id,
                                    child: Text(
                                      d.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (value) => setState(
                                () => _departmentId = value == null || value.isEmpty
                                    ? null
                                    : value,
                              ),
                            ),
                            AppDateField(
                              label: 'تاريخ العقد',
                              initialValue: _contractDate,
                              firstDate: EmployeeRules.minContractDate,
                              lastDate: DateTime(now.year + 1, 12, 31),
                              onChanged: (value) => _contractDate = value,
                              validator: EmployeeValidators.contractDate,
                            ),
                            TextFormField(
                              controller: _salary,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.left,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'الراتب',
                                prefixIcon: Icon(Icons.payments_outlined),
                              ),
                              validator: EmployeeValidators.salary,
                            ),
                            AppTimeField(
                              label: 'بداية الدوام',
                              initialValue: _checkIn,
                              onChanged: (value) => _checkIn = value,
                              validator: (v) =>
                                  EmployeeValidators.time(v, 'بداية الدوام'),
                            ),
                            AppTimeField(
                              label: 'نهاية الدوام',
                              initialValue: _checkOut,
                              onChanged: (value) => _checkOut = value,
                              validator: (v) =>
                                  EmployeeValidators.time(v, 'نهاية الدوام'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: _actions(context),
          ),
        ],
      ),
    );
  }
}
