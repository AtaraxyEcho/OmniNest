import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/files/data/file_providers.dart';
import 'package:omninest/features/files/domain/file_preview_target.dart';

/// 外部文件直览/直下票据 Provider（页面退出自动销毁）。
final externalContentTicketProvider = FutureProvider.autoDispose
    .family<ExternalContentTicket, ExternalFilePreviewTarget>((ref, target) {
      return ref
          .read(fileApiProvider)
          .createExternalContentTicket(target.accountId, path: target.path);
    });

/// 外部文本文件预览 Provider（按 1 MiB 区间截断加载）。
final externalTextPreviewProvider = FutureProvider.autoDispose.family<
  String,
  ExternalFilePreviewTarget
>((ref, target) async {
  final ticket = await ref.watch(externalContentTicketProvider(target).future);
  return ref
      .read(fileApiProvider)
      .loadExternalTextPreview(ticket.contentUrl, sizeBytes: ticket.sizeBytes);
});
