import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

typedef Json = Map<String, Object?>;

class ApiException implements Exception {
  const ApiException(this.message, [this.status]);

  final String message;
  final int? status;
}

String errorMessage(Object error) => switch (error) {
  ApiException(:final message) => message,
  _ => 'Não foi possível concluir a operação. Tente novamente.',
};

class ApiClient {
  ApiClient(this.baseUrl, this.httpClient);

  static Uri configuredUrl() {
    const value = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: kDebugMode ? 'http://10.0.2.2:8080' : '',
    );
    final url = Uri.tryParse(value);
    if (url == null ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        (url.scheme != 'https' && !(kDebugMode && url.scheme == 'http'))) {
      throw const ApiException('Configure uma URL HTTPS para o servidor.');
    }
    return url;
  }

  final Uri baseUrl;
  final http.Client httpClient;

  Future<Object?> json(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    String? token,
  }) async {
    final response = await _send(
      method,
      path,
      body: body,
      query: query,
      token: token,
    );
    if (response.statusCode == 204) return null;
    try {
      final envelope = jsonDecode(utf8.decode(response.bodyBytes));
      if (envelope is! Json || !envelope.containsKey('data')) {
        // Spring omits null values from some successful responses.
        if (envelope is Json && envelope['status'] != null) return null;
        throw const FormatException('Invalid envelope');
      }
      return envelope['data'];
    } on FormatException {
      throw const ApiException('O servidor retornou uma resposta inválida.');
    }
  }

  Future<Uint8List> pdf(String path, {required String token}) async {
    final response = await _send(
      'GET',
      path,
      token: token,
      accept: 'application/pdf',
    );
    if (response.headers['content-type']?.split(';').first !=
        'application/pdf') {
      throw const ApiException('O servidor não retornou um arquivo PDF.');
    }
    return response.bodyBytes;
  }

  Future<void> uploadPdf(
    String method,
    String path,
    Json metadata,
    Uint8List bytes, {
    required String token,
  }) async {
    await _send(
      method,
      path,
      token: token,
      files: [
        http.MultipartFile.fromString(
          'metadados',
          jsonEncode(metadata),
          contentType: MediaType('application', 'json'),
        ),
        http.MultipartFile.fromBytes(
          'arquivo',
          bytes,
          filename: metadata['nome_arquivo'] as String,
          contentType: MediaType('application', 'pdf'),
        ),
      ],
    );
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    String? token,
    String accept = 'application/json',
    List<http.MultipartFile>? files,
  }) async {
    final prefix = baseUrl.path.replaceFirst(RegExp(r'/+$'), '');
    final url = baseUrl.replace(path: '$prefix$path', queryParameters: query);
    final http.BaseRequest request;
    if (files == null) {
      final jsonRequest = http.Request(method, url);
      if (body != null) {
        jsonRequest.headers['Content-Type'] = 'application/json; charset=utf-8';
        jsonRequest.body = jsonEncode(body);
      }
      request = jsonRequest;
    } else {
      request = http.MultipartRequest(method, url)..files.addAll(files);
    }
    request
      ..followRedirects = false
      ..headers.addAll({
        'Accept': accept,
        'X-Client-Type': 'MOBILE',
        if (token != null) 'Authorization': 'Bearer $token',
      });
    final http.Response response;
    try {
      response = await httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
            files == null
                ? const Duration(seconds: 15)
                : const Duration(minutes: 1),
          );
    } on TimeoutException {
      throw const ApiException(
        'O servidor demorou para responder. Tente novamente.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Sem conexão com o servidor. Verifique sua rede.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiError(response);
    }
    return response;
  }

  ApiException _apiError(http.Response response) {
    final status = response.statusCode;
    String? message;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Json) message = decoded['message'] as String?;
    } on FormatException {
      // Proxies can return HTML on failure.
    }
    final localized = switch (message) {
      'Invalid credentials' => 'Confira o e-mail e a senha.',
      'Invalid or expired authentication code' =>
        'O código é inválido ou expirou. Confira os dígitos ou solicite outro.',
      'Password reset is unavailable for this account' =>
        'Não foi possível recuperar esta conta. Confira o e-mail.',
      'Email already in use' => 'Este e-mail já está em uso.',
      'Authentication email could not be sent' =>
        'Não foi possível enviar o código. Tente novamente.',
      'The operation conflicts with a concurrent change' =>
        'Os dados foram alterados. Atualize e tente novamente.',
      _ => null,
    };
    if (localized != null) return ApiException(localized, status);
    // Domain conflicts and validation errors already come from the API in pt-BR.
    if (status < 500 &&
        message != null &&
        RegExp(r'[áàãâéêíóôõúç]', caseSensitive: false).hasMatch(message)) {
      return ApiException(message, status);
    }
    return ApiException(switch (status) {
      400 => 'Confira os dados preenchidos e tente novamente.',
      401 => 'Sua sessão ou seu código expirou. Tente novamente.',
      403 => 'Esta operação não está disponível para sua conta.',
      404 => 'Este registro não está mais disponível.',
      409 => 'Esta alteração entra em conflito com dados existentes.',
      413 => 'O PDF pode ter até 5 MiB.',
      429 => 'Muitas tentativas. Aguarde um pouco.',
      _ => 'O servidor está indisponível. Tente novamente.',
    }, status);
  }
}
