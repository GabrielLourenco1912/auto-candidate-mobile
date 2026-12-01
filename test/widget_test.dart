import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/api/client.dart';
import 'package:mobile/api/models.dart';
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

Json _summary({int total = 0, int applications = 0}) => {
  'total_vagas': total,
  'total_candidaturas': applications,
  'candidaturas_ultimos_sete_dias': applications,
  'vagas_abertas_sem_candidatura': total - applications,
  'compatibilidade_media': total == 0 ? null : 84.5,
};

void main() {
  final baseUrl = Uri.parse('https://prumo.test');
  const storage = FlutterSecureStorage();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Theme choice overrides the device and survives an app restart', (
    tester,
  ) async {
    final session = SessionController(
      ApiClient(
        baseUrl,
        MockClient((request) async {
          throw StateError('Unexpected route: ${request.url.path}');
        }),
      ),
      storage,
    );
    await session.restore();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(PrumoApp(session: session));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ativar tema claro'), findsOneWidget);

    await tester.tap(find.byTooltip('Ativar tema claro'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(PrumoApp(session: session));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ativar tema escuro'), findsOneWidget);

    await tester.tap(find.byTooltip('Ativar tema escuro'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
  });

  testWidgets(
    'Mobile login confirms an emailed code and opens the account dashboard',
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
          case '/api/vagas/resumo':
            expect(request.headers['Authorization'], 'Bearer access');
            return _reply(_summary());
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
      expect(find.text('Nenhuma vaga salva'), findsOneWidget);
      await tester.tap(find.text('Ver vagas'));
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
            case '/api/vagas/resumo':
              return _reply(_summary(total: 1));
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
    expect(find.text('Vagas abertas sem candidatura'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ver vagas'));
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
            case '/api/vagas/resumo':
              return _reply(_summary(total: 1));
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
                expect(body.containsKey('candidatado_em'), isFalse);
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
    await tester.tap(find.text('Ver vagas'));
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

  testWidgets('Recording and clearing an application updates the dashboard', (
    tester,
  ) async {
    final today = isoDate(DateTime.now());
    final job = <String, Object?>{
      'id': '01JOB',
      'id_curriculo_indicado': '01RESUME',
      'cargo': 'Engenheira Java',
      'empresa': 'Acme',
      'url_origem': 'https://example.test/vaga',
      'publicada_em': '2026-11-24',
      'descricao': 'Desenvolva serviços Java.',
    };
    final patches = <Json>[];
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
            case '/api/vagas/resumo':
              return _reply(
                _summary(
                  total: 1,
                  applications: job['candidatado_em'] == null ? 0 : 1,
                ),
              );
            case '/api/vagas':
              return _reply({
                'itens': [job],
                'total': 1,
                'pagina': 0,
                'tamanho': 20,
              });
            case '/api/vagas/01JOB':
              if (request.method == 'PATCH') {
                final patch = jsonDecode(request.body) as Json;
                patches.add(patch);
                job['candidatado_em'] = patch['candidatado_em'];
              }
              return _reply(job);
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
    expect(find.text('0%'), findsOneWidget);

    await tester.tap(find.text('Ver vagas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Engenheira Java'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar candidatura'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar candidatura'));
    await tester.pumpAndSettle();
    expect(patches, [
      {'candidatado_em': today},
    ]);
    expect(find.text('Editar candidatura'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Candidatura em '), findsOneWidget);
    await tester.tap(find.text('Início'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    await tester.tap(find.text('Ver vagas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Engenheira Java'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar candidatura'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Limpar Data da candidatura'));
    await tester.tap(find.text('Salvar candidatura'));
    await tester.pumpAndSettle();
    expect(patches.last, {'candidatado_em': null});
    expect(find.text('Sem candidatura registrada'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Início'));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets('Jobs keep application filters when changing the sort order', (
    tester,
  ) async {
    Map<String, String>? query;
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
            case '/api/vagas/resumo':
              return _reply(_summary());
            case '/api/vagas':
              query = request.url.queryParameters;
              return _reply({
                'itens': [],
                'total': 0,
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
    await tester.pumpWidget(PrumoApp(session: session));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver vagas'));
    await tester.pumpAndSettle();
    expect(query, {'pagina': '0', 'ordem': 'PUBLICADA_EM'});

    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    final status = find.widgetWithText(
      DropdownButtonFormField<String>,
      'Candidatura',
    );
    await tester.ensureVisible(status);
    await tester.tap(status);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Com candidatura').last);
    await tester.pumpAndSettle();
    final from = find.text('Candidatura a partir de');
    await tester.ensureVisible(from);
    await tester.tap(from);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final apply = find.text('Aplicar filtros');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(query?['candidatada'], 'true');
    expect(query?['candidatado_desde'], isoDate(DateTime.now()));

    await tester.tap(find.text('Ordenar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compatibilidade (decrescente)'));
    await tester.pumpAndSettle();
    expect(query, {
      'pagina': '0',
      'ordem': 'COMPATIBILIDADE',
      'candidatada': 'true',
      'candidatado_desde': isoDate(DateTime.now()),
    });

    await tester.tap(find.byTooltip('Ativar tema escuro'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ativar tema claro'), findsOneWidget);
    expect(
      find.textContaining('Compatibilidade (decrescente)'),
      findsOneWidget,
    );
  });
}
