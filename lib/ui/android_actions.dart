import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../api/client.dart';

const _channel = MethodChannel('prumo/android');

class PickedPdf {
  const PickedPdf(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

Future<PickedPdf?> pickPdf() async {
  try {
    final file = await _channel.invokeMapMethod<String, Object?>('pickPdf');
    return file == null
        ? null
        : PickedPdf(file['name'] as String, file['bytes'] as Uint8List);
  } on PlatformException catch (error) {
    throw ApiException(
      error.code == 'pdf_too_large'
          ? 'O PDF pode ter até 5 MiB.'
          : 'Não foi possível ler o PDF selecionado.',
    );
  } on MissingPluginException {
    throw const ApiException('Use o app Android para selecionar um PDF.');
  }
}

enum PdfAction {
  open(
    'openPdf',
    'Não foi possível abrir o PDF. Use Baixar PDF para salvar o arquivo.',
  ),
  save('savePdf', 'Não foi possível gravar o PDF no destino selecionado.'),
  share('sharePdf', 'Não foi possível compartilhar o PDF.');

  const PdfAction(this.method, this.error);

  final String method;
  final String error;
}

Future<bool> exportPdf(Uint8List bytes, String name, PdfAction action) async {
  try {
    return await _channel.invokeMethod<bool>(action.method, {
          'bytes': bytes,
          'name': name,
        }) ??
        false;
  } on PlatformException {
    throw ApiException(action.error);
  } on MissingPluginException {
    throw const ApiException(
      'Use o app Android para salvar ou compartilhar o PDF.',
    );
  }
}

Future<void> copySecret(String value) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await _channel.invokeMethod<void>('copySecret', value);
  } else {
    await Clipboard.setData(ClipboardData(text: value));
  }
}
