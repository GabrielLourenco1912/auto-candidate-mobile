import 'dart:typed_data';

import 'client.dart';
import 'models.dart';
import 'session.dart';

class CandidateApi {
  CandidateApi(this.session);

  final SessionController session;

  static const jobsPath = '/api/vagas';
  static const resumesPath = '/api/curriculos';
  static const profilePath = '/api/perfil-cv';
  static const itemsPath = '$profilePath/itens';
  static const accountPath = '/api/users/me';
  static const keysPath = '/api/api-keys';

  Future<ApiPage<T>> _page<T>(
    String path,
    int page,
    T Function(Json) parse, [
    Map<String, String> filters = const {},
  ]) async => ApiPage.fromJson(
    await session.json('GET', path, query: {'pagina': '$page', ...filters})
        as Json,
    parse,
  );

  Future<ApiPage<Job>> jobs(
    int page,
    Map<String, String> filters, {
    JobOrder? order,
  }) => _page(jobsPath, page, Job.fromJson, {
    ...filters,
    if (order != null) 'ordem': order.code,
  });

  Future<JobSummary> jobSummary() async => JobSummary.fromJson(
    await session.json('GET', '$jobsPath/resumo') as Json,
  );

  Future<Job> job(String id) async =>
      Job.fromJson(await session.json('GET', '$jobsPath/$id') as Json);

  Future<void> createJobs(List<Json> jobs) async {
    await session.json('POST', jobsPath, body: jobs);
  }

  Future<void> updateJob(String id, Json job) async {
    await session.json('PATCH', '$jobsPath/$id', body: job);
  }

  Future<void> deleteJob(String id) async {
    await session.json('DELETE', '$jobsPath/$id');
  }

  Future<ApiPage<Resume>> resumes(int page) =>
      _page(resumesPath, page, Resume.fromJson);

  Future<Resume> resume(String id) async =>
      Resume.fromJson(await session.json('GET', '$resumesPath/$id') as Json);

  Future<void> saveResume(Json data, {String? id, Uint8List? pdf}) async {
    final path = id == null ? resumesPath : '$resumesPath/$id';
    if (pdf != null) {
      await session.uploadPdf(id == null ? 'POST' : 'PATCH', path, data, pdf);
      return;
    }
    if (id == null) throw const ApiException('Selecione o arquivo PDF.');
    await session.json('PATCH', path, body: data);
  }

  Future<void> deleteResume(String id) async {
    await session.json('DELETE', '$resumesPath/$id');
  }

  Future<Uint8List> resumePdf(String id) =>
      session.pdf('$resumesPath/$id/arquivo');

  Future<Profile?> profile() async {
    try {
      return Profile.fromJson(await session.json('GET', profilePath) as Json);
    } on ApiException catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
  }

  Future<void> saveProfile(Json data) async {
    await session.json('PUT', profilePath, body: data);
  }

  Future<void> deleteProfile() async {
    await session.json('DELETE', profilePath);
  }

  Future<ApiPage<ProfileItem>> items(int page, {ItemType? type}) => _page(
    itemsPath,
    page,
    ProfileItem.fromJson,
    {if (type != null) 'tipo': type.code},
  );

  Future<ProfileItem> item(String id) async =>
      ProfileItem.fromJson(await session.json('GET', '$itemsPath/$id') as Json);

  Future<void> saveItem(ItemType type, Json data, {String? id}) async {
    await session.json(
      id == null ? 'POST' : 'PUT',
      id == null ? itemsPath : '$itemsPath/$id',
      body: {'tipo': type.code, 'dados': data},
    );
  }

  Future<void> deleteItem(String id) async {
    await session.json('DELETE', '$itemsPath/$id');
  }

  Future<List<String>> experienceSkills(String id) async {
    final data =
        await session.json('GET', '$profilePath/experiencias/$id/habilidades')
            as Json;
    return (data['habilidade_ids'] as List<Object?>).cast<String>();
  }

  Future<void> saveExperienceSkills(String id, List<String> skills) async {
    await session.json(
      'PUT',
      '$profilePath/experiencias/$id/habilidades',
      body: {'habilidade_ids': skills},
    );
  }

  Future<Account> account() async =>
      Account.fromJson(await session.json('GET', accountPath) as Json);

  Future<void> updateAccount(String name) async {
    await session.json('PUT', accountPath, body: {'name': name});
  }

  Future<String> issueKey({required bool rotate}) async {
    final data =
        await session.json('POST', rotate ? '$keysPath/rotate' : keysPath)
            as Json;
    return data['apiKey'] as String;
  }

  Future<void> revokeKey() async {
    await session.json('DELETE', '$keysPath/active');
  }
}
