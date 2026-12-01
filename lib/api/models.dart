import 'client.dart';

class ApiPage<T> {
  ApiPage.fromJson(Json json, T Function(Json) parse)
    : items = (json['itens'] as List<Object?>)
          .map((item) => parse(item as Json))
          .toList(),
      page = json['pagina'] as int,
      size = json['tamanho'] as int,
      total = json['total'] as int;

  final List<T> items;
  final int page;
  final int size;
  final int total;

  bool get hasMore => (page + 1) * size < total;
}

class Challenge {
  Challenge.fromJson(Json json)
    : id = json['challengeId'] as String,
      email = json['maskedEmail'] as String,
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String id;
  final String email;
  final DateTime expiresAt;
}

class SessionTokens {
  SessionTokens.fromJson(Json json)
    : access = json['token'] as String,
      refresh = json['refreshToken'] as String,
      subject = json['subject'] as String,
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String access;
  final String refresh;
  final String subject;
  final DateTime expiresAt;
}

class Account {
  Account.fromJson(Json json)
    : name = json['name'] as String,
      email = json['email'] as String;

  final String name;
  final String email;
}

class Profile {
  Profile.fromJson(Json json)
    : name = json['nome'] as String,
      email = json['email_contato'] as String?,
      phone = json['telefone'] as String?,
      location = json['localizacao'] as String?,
      summary = json['resumo_base'] as String?;

  final String name;
  final String? email;
  final String? phone;
  final String? location;
  final String? summary;
}

enum ItemType {
  skill('HABILIDADE', 'Habilidade', 'Habilidades'),
  experience('EXPERIENCIA', 'Experiência', 'Experiências'),
  education('FORMACAO', 'Formação', 'Formações'),
  project('PROJETO', 'Projeto', 'Projetos'),
  certificate('CERTIFICACAO', 'Certificação', 'Certificações'),
  language('IDIOMA', 'Idioma', 'Idiomas');

  const ItemType(this.code, this.label, this.plural);

  final String code;
  final String label;
  final String plural;

  static ItemType parse(String code) =>
      values.firstWhere((type) => type.code == code);
}

class ProfileItem {
  ProfileItem.fromJson(Json json)
    : id = json['id'] as String,
      type = ItemType.parse(json['tipo'] as String),
      data = json['dados'] as Json;

  final String id;
  final ItemType type;
  final Json data;

  String get title =>
      data[switch (type) {
            ItemType.experience => 'cargo',
            ItemType.education => 'curso',
            _ => 'nome',
          }]
          as String;

  String? get subtitle =>
      data[switch (type) {
            ItemType.experience => 'empresa',
            ItemType.education => 'instituicao',
            ItemType.certificate => 'emissor',
            _ => 'nivel',
          }]
          as String?;
}

class Resume {
  Resume.fromJson(Json json)
    : id = json['id'] as String,
      fileName = json['nome_arquivo'] as String,
      objective = json['objetivo'] as String,
      description = json['descricao'] as String,
      createdAt = DateTime.parse(json['criado_em'] as String);

  final String id;
  final String fileName;
  final String objective;
  final String description;
  final DateTime createdAt;
}

enum WorkMode {
  remote('REMOTO', 'Remoto'),
  hybrid('HIBRIDO', 'Híbrido'),
  onsite('PRESENCIAL', 'Presencial');

  const WorkMode(this.code, this.label);

  final String code;
  final String label;

  static WorkMode? parse(String? code) =>
      code == null ? null : values.firstWhere((mode) => mode.code == code);
}

enum JobOrder {
  published('PUBLICADA_EM', 'Data de publicação (decrescente)'),
  compatibility('COMPATIBILIDADE', 'Compatibilidade (decrescente)');

  const JobOrder(this.code, this.label);

  final String code;
  final String label;
}

class Job {
  Job.fromJson(Json json)
    : id = json['id'] as String,
      resumeId = json['id_curriculo_indicado'] as String,
      title = json['cargo'] as String,
      company = json['empresa'] as String,
      sourcePlatform = json['origem'] as String?,
      sourceUrl = json['url_origem'] as String,
      published = DateTime.parse(json['publicada_em'] as String),
      closes = parseDate(json['encerra_em']),
      applied = parseDate(json['candidatado_em']),
      location = json['endereco'] as String?,
      mode = WorkMode.parse(json['modalidade'] as String?),
      description = json['descricao'] as String,
      requirements =
          (json['requisitos'] as List<Object?>?)?.cast<String>() ?? const [],
      fit = json['score_compatibilidade'] as int?,
      interview = json['score_chance_entrevista'] as int?;

  final String id;
  final String resumeId;
  final String title;
  final String company;
  final String? sourcePlatform;
  final String sourceUrl;
  final DateTime published;
  final DateTime? closes;
  final DateTime? applied;
  final String? location;
  final WorkMode? mode;
  final String description;
  final List<String> requirements;
  final int? fit;
  final int? interview;

  bool get closed {
    final now = DateTime.now();
    return closes?.isBefore(DateTime(now.year, now.month, now.day)) ?? false;
  }
}

class JobSummary {
  JobSummary.fromJson(Json json)
    : total = json['total_vagas'] as int,
      applications = json['total_candidaturas'] as int,
      recentApplications = json['candidaturas_ultimos_sete_dias'] as int,
      openWithoutApplication = json['vagas_abertas_sem_candidatura'] as int,
      averageFit = (json['compatibilidade_media'] as num?)?.toDouble();

  final int total;
  final int applications;
  final int recentApplications;
  final int openWithoutApplication;
  final double? averageFit;
}

DateTime? parseDate(Object? value) =>
    value is String ? DateTime.parse(value) : null;

String? isoDate(DateTime? value) => value?.toIso8601String().split('T').first;
