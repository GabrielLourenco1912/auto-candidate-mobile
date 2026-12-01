import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/api/candidate_api.dart';
import 'package:mobile/api/client.dart';
import 'package:mobile/api/models.dart';
import 'package:mobile/api/session.dart';

http.Response _reply(Object? value, [int status = 200]) =>
    http.Response(jsonEncode({'data': value}), status);

Map<String, Object?> _tokens(String suffix) => {
  'subject': 'account',
  'token': 'access-$suffix',
  'refreshToken': 'refresh-$suffix',
  'expiresAt': DateTime.now()
      .add(const Duration(minutes: 15))
      .toIso8601String(),
};

void main() {
  final url = Uri.parse('https://prumo.test');
  const storage = FlutterSecureStorage();
  final storageKey = 'prumo.refresh.$url';

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({storageKey: 'refresh-old'});
  });

  test('Concurrent 401 responses rotate the refresh token once', () async {
    var rotations = 0;
    var denied = 0;
    final bothDenied = Completer<void>();
    final api = ApiClient(
      url,
      MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') {
          expect(request.headers['X-Client-Type'], 'MOBILE');
          final refresh = (jsonDecode(request.body) as Json)['refreshToken'];
          rotations++;
          if (refresh == 'refresh-old') return _reply(_tokens('first'));
          expect(refresh, 'refresh-first');
          await bothDenied.future;
          return _reply(_tokens('second'));
        }
        final bearer = request.headers['Authorization'];
        if (bearer == 'Bearer access-first') {
          denied++;
          if (denied == 2) bothDenied.complete();
          return _reply(null, 401);
        }
        expect(bearer, 'Bearer access-second');
        return _reply('ok');
      }),
    );
    final session = SessionController(api, storage);
    await session.restore();
    final results = await Future.wait([
      session.json('GET', '/api/vagas'),
      session.json('GET', '/api/curriculos'),
    ]);

    expect(results, ['ok', 'ok']);
    expect(rotations, 2); // Initial restore and one shared rotation.
    expect(await storage.read(key: storageKey), 'refresh-second');
  });

  test(
    'Jobs use a JSON array on creation and preserve filters and order on paging',
    () async {
      const draft = {
        'cargo': 'Desenvolvedora Java',
        'id_curriculo_indicado': 'resume',
        'origem': 'Gupy',
        'candidatado_em': '2026-11-28',
      };
      const filter = {
        'endereco': 'São Paulo - SP',
        'modalidade': 'HIBRIDO',
        'origem': 'Gupy',
      };
      final api = ApiClient(
        url,
        MockClient((request) async {
          if (request.url.path == '/api/auth/refresh') {
            return _reply(_tokens('active'));
          }
          expect(request.url.path, '/api/vagas');
          expect(request.headers['Authorization'], 'Bearer access-active');
          if (request.method == 'POST') {
            expect(jsonDecode(utf8.decode(request.bodyBytes)), [draft, draft]);
            return _reply([], 201);
          }
          expect(request.url.queryParameters, {
            'pagina': '1',
            ...filter,
            'ordem': 'COMPATIBILIDADE',
          });
          return _reply({'itens': [], 'total': 0, 'pagina': 1, 'tamanho': 20});
        }),
      );
      final session = SessionController(api, storage);
      await session.restore();
      final candidate = CandidateApi(session);
      await candidate.createJobs([draft, draft]);
      final page = await candidate.jobs(
        1,
        filter,
        order: JobOrder.compatibility,
      );
      expect(page.total, 0);
    },
  );

  test('Resume creation uploads the selected bytes in multipart', () async {
    const metadata = {
      'nome_arquivo': 'curriculo.pdf',
      'objetivo': 'Engenharia de software',
      'descricao': 'Currículo criado pelo modelo',
    };
    final pdf = Uint8List.fromList([37, 80, 68, 70, 45, 10, 0, 128, 255]);
    var uploads = 0;
    final api = ApiClient(
      url,
      MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') {
          return _reply(_tokens('active'));
        }
        expect(request.url.path, '/api/curriculos');
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Bearer access-active');
        expect(
          request.headers['Content-Type'],
          startsWith('multipart/form-data; boundary='),
        );
        final body = latin1.decode(request.bodyBytes);
        expect(body, contains('name="metadados"'));
        expect(body, contains('content-type: application/json'));
        expect(
          body,
          contains(latin1.decode(utf8.encode(jsonEncode(metadata)))),
        );
        expect(body, contains('name="arquivo"; filename="curriculo.pdf"'));
        expect(body, contains('content-type: application/pdf'));
        expect(body, contains(latin1.decode(pdf)));
        uploads++;
        return _reply({'id': 'novo-curriculo'}, 201);
      }),
    );
    final session = SessionController(api, storage);
    await session.restore();
    final candidate = CandidateApi(session);
    await expectLater(
      candidate.saveResume(metadata),
      throwsA(isA<ApiException>()),
    );
    expect(uploads, 0);
    await candidate.saveResume(metadata, pdf: pdf);
    expect(uploads, 1);
  });
}
