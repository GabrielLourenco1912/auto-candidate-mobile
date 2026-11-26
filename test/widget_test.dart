import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/api/client.dart';
import 'package:mobile/api/session.dart';
import 'package:mobile/main.dart';

http.Response _reply(Object? data, {int status = 200}) => http.Response(
  jsonEncode({'data': data}),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _tokens() => {
  'token': 'access',
  'refreshToken': 'refresh',
  'subject': 'account',
  'expiresAt': DateTime.now()
      .add(const Duration(minutes: 15))
      .toIso8601String(),
};

void main() {
  final baseUrl = Uri.parse('https://prumo.test');
  const storage = FlutterSecureStorage();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets(
    'Mobile login confirms an emailed code and loads the account jobs',
    (tester) async {
      final client = MockClient((request) async {
        expect(request.headers['X-Client-Type'], 'MOBILE');
        switch (request.url.path) {
          case '/api/auth/login':
            expect(jsonDecode(request.body), {
              'email': 'ana@example.test',
              'password': 'senha-forte',
            });
            return _reply({
              'challengeId': 'challenge',
              'maskedEmail': 'a***@example.test',
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 5))
                  .toIso8601String(),
            }, status: 202);
          case '/api/auth/challenge/verify':
            expect(jsonDecode(request.body), {
              'challengeId': 'challenge',
              'code': '638271',
            });
            return _reply(_tokens());
          case '/api/vagas':
            expect(request.headers['Authorization'], 'Bearer access');
            return _reply({
              'itens': [],
              'total': 0,
              'pagina': 0,
              'tamanho': 20,
            });
          default:
            throw StateError('Unexpected route: ${request.url.path}');
        }
      });
      final session = SessionController(ApiClient(baseUrl, client), storage);
      await session.restore();
      await tester.pumpWidget(PrumoApp(session: session));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'ana@example.test',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'senha-forte');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Confira seu e-mail'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '638271');
      await tester.tap(find.text('Confirmar código'));
      await tester.pumpAndSettle();
      expect(find.text('Suas vagas salvas aparecem aqui'), findsOneWidget);
      expect(await storage.read(key: 'prumo.refresh.$baseUrl'), 'refresh');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Long job content fits compact dark and wide light layouts', (
    tester,
  ) async {
    const platform =
        'Portal de Carreiras da Cooperativa de Tecnologia e Serviços Financeiros';
    FlutterSecureStorage.setMockInitialValues({
      'prumo.refresh.$baseUrl': 'saved',
    });
    final session = SessionController(
      ApiClient(
        baseUrl,
        MockClient((request) async {
          switch (request.url.path) {
            case '/api/auth/refresh':
              return _reply(_tokens());
            case '/api/vagas':
              return _reply({
                'itens': [
                  {
                    'id': '01JOB',
                    'id_curriculo_indicado': '01RESUME',
                    'cargo':
                        'Engenheira de Software Backend Sênior para Plataformas de Dados e Integrações',
                    'empresa':
                        'Cooperativa de Tecnologia e Serviços Financeiros',
                    'origem': platform,
                    'url_origem': 'https://example.test/vaga',
                    'publicada_em': '2026-11-24',
                    'endereco': 'Belo Horizonte - MG',
                    'modalidade': 'HIBRIDO',
                    'descricao': 'Desenvolva serviços Java e integrações.',
                    'score_compatibilidade': 94,
                    'score_chance_entrevista': 63,
                  },
                ],
                'total': 1,
                'pagina': 0,
                'tamanho': 20,
              });
            default:
              throw StateError('Unexpected route: ${request.url.path}');
          }
        }),
      ),
      storage,
    );
    await session.restore();
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    await tester.pumpWidget(PrumoApp(session: session));
    await tester.pumpAndSettle();
    expect(find.text('Origem · $platform'), findsOneWidget);
    expect(find.text('Belo Horizonte - MG'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1024, 760);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Compatibilidade 94/100'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('An older job can be edited and filtered by origin', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'prumo.refresh.$baseUrl': 'saved',
    });
    final job = <String, Object?>{
      'id': '01JOB',
      'id_curriculo_indicado': '01RESUME',
      'cargo': 'Engenheira Java',
      'empresa': 'Acme',
      'url_origem': 'https://example.test/vaga',
      'publicada_em': '2026-11-24',
      'descricao': 'Desenvolva serviços Java.',
    };
    String? originFilter;
    final session = SessionController(
      ApiClient(
        baseUrl,
        MockClient((request) async {
          switch (request.url.path) {
            case '/api/auth/refresh':
              return _reply(_tokens());
            case '/api/vagas':
              originFilter = request.url.queryParameters['origem'];
              return _reply({
                'itens': [job],
                'total': 1,
                'pagina': 0,
                'tamanho': 20,
              });
            case '/api/vagas/01JOB':
              if (request.method == 'PATCH') {
                final body = jsonDecode(request.body) as Json;
                expect(body['origem'], 'LinkedIn');
                expect(body['url_origem'], job['url_origem']);
                job['origem'] = body['origem'];
              }
              return _reply(job);
            case '/api/curriculos/01RESUME':
              return _reply({
                'id': '01RESUME',
                'nome_arquivo': 'cv.pdf',
                'objetivo': 'Engenharia Java',
                'descricao': 'Currículo técnico',
                'criado_em': '2026-11-24T12:00:00Z',
              });
            default:
              throw StateError('Unexpected route: ${request.url.path}');
          }
        }),
      ),
      storage,
    );
    await session.restore();
    await tester.pumpWidget(PrumoApp(session: session));
    await tester.pumpAndSettle();
    expect(find.text('Origem · Desconhecida'), findsOneWidget);

    await tester.tap(find.text('Engenheira Java'));
    await tester.pumpAndSettle();
    final edit = find.text('Editar vaga');
    await tester.scrollUntilVisible(
      edit,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final source = find.widgetWithText(TextFormField, 'Plataforma de origem');
    await tester.enterText(source, '  LinkedIn  ');
    final save = find.text('Salvar vaga');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Origem · LinkedIn'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.enterText(source, 'linkedin');
    final apply = find.text('Aplicar filtros');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(originFilter, 'linkedin');
    expect(find.text('Filtros (1)'), findsOneWidget);
    expect(find.text('Origem · LinkedIn'), findsOneWidget);
  });
}
