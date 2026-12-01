# Prumo

Aplicativo Android para comparar vagas, acompanhar candidaturas, manter um perfil profissional e armazenar currículos em PDF. A vaga indica um currículo e abre o anúncio original para envio manual.

## Executar

Use Flutter 3.41 e Dart 3.11 ou compatíveis. Na raiz do projeto, configure as variáveis do Compose e suba o backend com o serviço de e-mail.

```sh
docker compose --profile mail up -d mysql smtp backend
```

No emulador Android, execute dentro de `mobile`.

```sh
flutter pub get
flutter run
```

O modo debug usa `http://10.0.2.2:8080` por padrão. Com o Mailpit local, o código de acesso chega à caixa em `http://localhost:8025`. Para testar por USB, redirecione a porta do dispositivo para a porta do backend.

```sh
adb reverse tcp:8080 tcp:8080
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

Em builds fora do modo debug, defina `API_BASE_URL` com a URL HTTPS da API. O APK de debug pode ser gerado com `flutter build apk --debug` e fica em `build/app/outputs/flutter-apk/app-debug.apk`.

## Fluxos

- **Acesso** com cadastro, senha, código por e-mail e recuperação. O app guarda o refresh token em armazenamento seguro e mantém o JWT de acesso em memória.
- **Início** mostra o total de vagas salvas, o total e a proporção de vagas com candidatura, as candidaturas dos últimos 7 dias, as vagas abertas sem candidatura e a compatibilidade média. Volte à aba ou puxe para baixo para atualizar os indicadores da conta.
- **Vagas** com filtros, inclusão em lote, edição e exclusão. Informe a plataforma de origem e o link do anúncio ao cadastrar. A origem aparece na lista e no detalhe, permite filtrar pelo nome da plataforma e pode ser preenchida na edição de vagas antigas. Os dois scores aparecem na listagem e o detalhe abre o currículo indicado e o anúncio original.
- **Candidaturas** podem ser registradas pelo botão **Registrar candidatura** no detalhe da vaga. Confira a data sugerida ou escolha outra e toque em **Salvar candidatura**. Use **Editar candidatura** para corrigir a data ou limpe o campo e salve para remover o registro. A data também pode ser preenchida ao cadastrar ou editar uma vaga.
- **Filtros e ordenação** ficam lado a lado na lista de vagas. Filtre por candidaturas registradas, vagas sem candidatura ou um intervalo de datas. Em **Ordenar**, escolha entre data de publicação da mais recente à mais antiga, que é o padrão no app, ou compatibilidade do maior ao menor score, com vagas sem score no fim.
- **Currículos** com upload de um PDF pronto, edição de metadados, substituição do arquivo, download e compartilhamento pelo Android.
- **Perfil e conta** com os seis tipos de item, vínculo de habilidades por experiência, edição de nome, logout e gestão da API Key.

O cliente usa as rotas REST da aplicação. [Contratos da API](../docs/arquitetura-backend.md)

## Identidade

Use o botão de sol ou lua na tela de acesso ou na barra superior para alternar entre o tema claro e o escuro. O app acompanha o tema do dispositivo até a primeira escolha e guarda a preferência no dispositivo.

Prumo usa verde-petróleo, porcelana e lima. O símbolo gerado com o ImageGen integrado combina uma folha de currículo com uma seta de progresso. O recurso do launcher inclui camadas adaptativas e monocromáticas, além dos PNGs por densidade. [Símbolo](assets/brand/prumo-mark.png) · [Ícone adaptativo](android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml)

<details>
<summary>Prompt do símbolo</summary>

```text
Use case: logo-brand. Create the icon mark for Prumo, a Brazilian Android app for comparing job opportunities and aligning each opportunity with a résumé. Produce one compact, flat, geometric symbol on a square truly transparent canvas. One single silhouette: a porcelain ivory sheet with its upper right corner folded into a crisp chartreuse arrow pointing diagonally up and right; the pointed fold is integral to the sheet, suggesting progress and direction. Use only opaque solid porcelain #F7F7F0 and soft lime #C9EF82 in the glyph. The mark will be placed on a flat deep petrol #102D2C Android adaptive icon background added separately. Center its visual weight, keep the entire glyph in the central 56 percent of both dimensions, and optimize readability at 24 pixels with a bold silhouette and no fine lines. No background, no tile, no border, no outline, no gradient, no shadow, no texture, no separate small symbols or text. Clean antialiased edges and true transparent alpha around the glyph.
```

</details>

## Verificar

```sh
flutter analyze
flutter test
```
