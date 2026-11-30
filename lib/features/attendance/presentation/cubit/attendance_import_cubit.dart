import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_import.dart';
import 'package:hr_management/features/attendance/domain/services/attendance_import_parser.dart';
import 'package:hr_management/features/attendance/domain/usecases/attendance_usecases.dart';

enum AttendanceImportStep { pick, preview, importing, done }

class AttendanceImportState extends Equatable {
  const AttendanceImportState({
    this.step = AttendanceImportStep.pick,
    this.preview,
    this.result,
    this.fileError,
    this.failure,
  });

  final AttendanceImportStep step;

  /// Set from [AttendanceImportStep.preview] on.
  final AttendanceImportPreview? preview;

  /// Set when [step] is [AttendanceImportStep.done].
  final AttendanceImportResult? result;

  /// The chosen file could not be used (shown on the pick step).
  final String? fileError;

  /// The server call failed (shown on the preview step, with retry).
  final Failure? failure;

  @override
  List<Object?> get props => [step, preview, result, fileError, failure];
}

class AttendanceImportCubit extends Cubit<AttendanceImportState> {
  AttendanceImportCubit({required ImportAttendance importAttendance})
    : _importAttendance = importAttendance,
      super(const AttendanceImportState());

  final ImportAttendance _importAttendance;

  /// Reads and validates the file locally. Nothing is sent to the server yet.
  void loadFile(String fileName, Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) {
      emit(const AttendanceImportState(fileError: 'تعذر قراءة الملف.'));
      return;
    }
    try {
      final preview = AttendanceImportParser.parse(
        fileName: fileName,
        bytes: bytes,
      );
      emit(
        AttendanceImportState(
          step: AttendanceImportStep.preview,
          preview: preview,
        ),
      );
    } on AttendanceImportFileException catch (e) {
      emit(AttendanceImportState(fileError: e.message));
    } catch (_) {
      emit(
        const AttendanceImportState(
          fileError: 'تعذر قراءة الملف. تأكد من صيغته وأعد المحاولة.',
        ),
      );
    }
  }

  /// Sends only the valid rows to `import_attendance`.
  Future<void> confirm() async {
    final preview = state.preview;
    if (preview == null ||
        preview.rows.isEmpty ||
        state.step == AttendanceImportStep.importing) {
      return;
    }
    emit(
      AttendanceImportState(
        step: AttendanceImportStep.importing,
        preview: preview,
      ),
    );
    final result = await _importAttendance(preview.rows);
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        AttendanceImportState(
          step: AttendanceImportStep.preview,
          preview: preview,
          failure: failure,
        ),
      ),
      (done) => emit(
        AttendanceImportState(
          step: AttendanceImportStep.done,
          preview: preview,
          result: done,
        ),
      ),
    );
  }

  void reset() => emit(const AttendanceImportState());
}
