import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/router/navigation.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/app_feedback_dialog.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/info_row.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';
import 'package:hr_management/features/employees/presentation/cubit/employee_details_cubit.dart';

class EmployeeDetailsPage extends StatelessWidget {
  const EmployeeDetailsPage({required this.employeeId, super.key});

  final String employeeId;

  static const int _maxPhotoBytes = 2 * 1024 * 1024;
  static const XTypeGroup _photoTypes = XTypeGroup(
    label: 'صور',
    extensions: ['jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: [
      'public.jpeg',
      'public.png',
      'org.webmproject.webp',
    ],
  );

  static String? _contentType(String fileName) {
    final dot = fileName.lastIndexOf('.');
    switch (dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
    }
    return null;
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final cubit = context.read<EmployeeDetailsCubit>();
    final file = await openFile(acceptedTypeGroups: const [_photoTypes]);
    if (file == null) return;
    final contentType = _contentType(file.name);
    if (!context.mounted) return;
    if (contentType == null) {
      await AppFeedback.error(
        context,
        message: 'اختر صورة بصيغة jpg أو png أو webp.',
      );
      return;
    }
    final bytes = await file.readAsBytes();
    if (!context.mounted) return;
    if (bytes.length > _maxPhotoBytes) {
      await AppFeedback.error(
        context,
        message: 'حجم الصورة يجب ألا يتجاوز 2 ميجابايت.',
      );
      return;
    }
    await cubit.uploadPhoto(bytes, contentType);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<EmployeeDetailsCubit, EmployeeDetailsState>(
      listenWhen: (p, c) =>
          c.actionStatus == SubmissionStatus.failure &&
          p.actionStatus != SubmissionStatus.failure,
      listener: (context, state) =>
          AppFeedback.error(context, failure: state.actionFailure),
      builder: (context, state) {
        final employee = state.employee;
        return ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PageHeader(
                title: employee?.fullName ?? 'الموظف',
                subtitle: employee?.departmentName,
                leading: IconButton(
                  tooltip: 'رجوع',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.popOrGo(AppRoutes.employees),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(child: _body(context, state, employee)),
            ],
          ),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    EmployeeDetailsState state,
    Employee? employee,
  ) {
    final failure = state.failure;
    if (state.status == ViewStatus.failure && failure != null) {
      return ErrorView(
        failure: failure,
        onRetry: () => context.read<EmployeeDetailsCubit>().reload(),
      );
    }
    if (employee == null) return const LoadingView();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(
                label: employee.isActive ? 'نشط' : 'غير نشط',
                tone: employee.isActive
                    ? StatusTone.success
                    : StatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final personal = _PersonalCard(
                employee: employee,
                busy: state.actionStatus == SubmissionStatus.submitting,
                onChangePhoto: () => _pickPhoto(context),
              );
              final employment = _EmploymentCard(employee: employee);
              if (constraints.maxWidth >= 760) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: personal),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: employment),
                  ],
                );
              }
              return Column(
                children: [
                  personal,
                  const SizedBox(height: AppSpacing.md),
                  employment,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PersonalCard extends StatelessWidget {
  const _PersonalCard({
    required this.employee,
    required this.busy,
    required this.onChangePhoto,
  });

  final Employee employee;
  final bool busy;
  final VoidCallback onChangePhoto;

  /// The avatar; tapping it opens the photo larger when there is one.
  Widget _tappablePhoto(BuildContext context) {
    final avatar = AvatarInitials(
      name: employee.fullName,
      size: 52,
      imageUrl: employee.photoUrl,
    );
    final url = employee.photoUrl;
    if (url == null || url.isEmpty) return avatar;
    return Tooltip(
      message: 'عرض الصورة',
      child: InkResponse(
        onTap: () => _showPhoto(context, url),
        radius: 30,
        child: avatar,
      ),
    );
  }

  void _showPhoto(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final maxHeight = MediaQuery.sizeOf(dialogContext).height * 0.8;
        return Dialog(
          insetPadding: const EdgeInsets.all(AppSpacing.md),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720, maxHeight: maxHeight),
            child: Stack(
              children: [
                InteractiveViewer(
                  maxScale: 4,
                  child: Image.network(
                    url,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : const SizedBox(
                            height: 240,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 240,
                      child: Center(child: Text('تعذر تحميل الصورة.')),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: IconButton.filledTonal(
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _tappablePhoto(context),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  employee.fullName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: busy ? null : onChangePhoto,
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(
                  employee.photoUrl == null ? 'إضافة صورة' : 'تغيير الصورة',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const SectionTitle('البيانات الشخصية'),
          InfoRow(label: 'النوع', value: employee.gender.label),
          InfoRow(
            label: 'تاريخ الميلاد',
            value: AppFormat.date(employee.dateOfBirth),
          ),
          InfoRow(label: 'الجنسية', value: employee.nationality),
          InfoRow(label: 'الرقم القومي', value: employee.nationalId),
          InfoRow(label: 'الهاتف', value: employee.phone),
          InfoRow(label: 'العنوان', value: employee.address),
        ],
      ),
    );
  }
}

class _EmploymentCard extends StatelessWidget {
  const _EmploymentCard({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('بيانات العمل'),
          InfoRow(label: 'القسم', value: employee.departmentName ?? 'غير متاح'),
          InfoRow(
            label: 'تاريخ العقد',
            value: AppFormat.date(employee.contractDate),
          ),
          InfoRow(label: 'الراتب', value: AppFormat.number(employee.salary)),
          InfoRow(
            label: 'ساعات العمل',
            value:
                '${AppFormat.time(employee.checkInTime)} – '
                '${AppFormat.time(employee.checkOutTime)}',
          ),
          InfoRow(
            label: 'حساب تسجيل الدخول',
            value: employee.hasLinkedAccount ? 'مرتبط' : 'غير مرتبط',
          ),
          InfoRow(
            label: 'تاريخ الإضافة',
            value: AppFormat.dateTime(employee.createdAt),
          ),
          InfoRow(
            label: 'آخر تحديث',
            value: AppFormat.dateTime(employee.updatedAt),
          ),
        ],
      ),
    );
  }
}
