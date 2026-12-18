import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'payroll_models.dart';

class PayrollApi {
  PayrollApi(this._dio);

  final Dio _dio;

  Future<List<PayslipSummary>> fetchPayslips() async {
    try {
      final response = await _dio.get<dynamic>('/payroll/payslip/');
      final body = response.data;
      final raw = switch (body) {
        final Map<String, dynamic> map => map['results'],
        final List list => list,
        _ => null,
      };
      if (raw is! List) return const [];

      final payslips =
          raw.map(PayslipSummary.fromJson).whereType<PayslipSummary>().toList()
            // Newest first: the one someone opens the screen for is the last one
            // they were paid.
            ..sort((a, b) => b.endDate.compareTo(a.endDate));
      return payslips;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<PayslipDetail> fetchPayslip(int id) async {
    try {
      final response = await _dio.get<dynamic>('/payroll/payslip/$id');
      final detail = PayslipDetail.fromJson(response.data);
      if (detail == null) throw const ApiIncompatibleServer();
      return detail;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<Uint8List> fetchPayslipPdf(int id) async {
    try {
      final response = await _dio.get<List<int>>(
        '/payroll/payslip-download/$id',
        queryParameters: const {'format': 'pdf'},
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': 'application/pdf, application/json'},
        ),
      );
      final raw = response.data;
      if (raw == null || raw.isEmpty) {
        throw const ApiServer('Payslip PDF came back empty.');
      }
      final bytes = Uint8List.fromList(raw);
      if (!_looksLikePdf(bytes)) {
        final detail = _extractDetailFromBytes(bytes);
        throw ApiServer(
          detail ?? 'Server did not return a PDF for this payslip.',
        );
      }
      return bytes;
    } on DioException catch (e) {
      final detail = _extractDetailFromBytes(e.response?.data);
      if (detail != null && detail.isNotEmpty) {
        throw ApiServer(detail);
      }
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  static bool _looksLikePdf(List<int> bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
  }

  static String? _extractDetailFromBytes(Object? raw) {
    if (raw is! List<int> || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(raw, allowMalformed: true));
      if (decoded is Map) {
        final detail = decoded['detail'] ?? decoded['error'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
      }
    } catch (_) {
      // Non-JSON payload (HTML error page, binary, etc.).
    }
    return null;
  }
}

final payrollApiProvider = Provider<PayrollApi>(
  (ref) => PayrollApi(ref.watch(apiClientProvider).dio),
);

final payslipsProvider = FutureProvider<List<PayslipSummary>>((ref) {
  return ref.watch(payrollApiProvider).fetchPayslips();
});

final payslipProvider = FutureProvider.family<PayslipDetail, int>((ref, id) {
  return ref.watch(payrollApiProvider).fetchPayslip(id);
});

/// The configured currency symbol, when the server tells us.
///
/// Not guessed. `PayrollSettings.currency_symbol` is per-install and defaults
/// to `$`, so rendering a payslip in an assumed currency would be wrong for
/// most deployments -- and a wrong currency on a payslip is worse than none.
final currencySymbolProvider = Provider<String?>((ref) {
  return ref.watch(sessionProvider)?.capabilities.currencySymbol;
});
