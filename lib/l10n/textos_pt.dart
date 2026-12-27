// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'textos.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class TextosPt extends Textos {
  TextosPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'OpenTuner';

  @override
  String get toqueQualquerCorda => 'Toque qualquer corda para começar';

  @override
  String get aperteACorda => 'Aperte a corda';

  @override
  String get afrouxeACorda => 'Afrouxe a corda';

  @override
  String get afinada => 'Afinada';

  @override
  String get auto => 'AUTO';

  @override
  String get autoDescricao => 'Detectar a corda automaticamente';

  @override
  String get ajustes => 'Ajustes';

  @override
  String get fechar => 'Fechar';

  @override
  String get instrumento => 'Instrumento';

  @override
  String get afinacao => 'Afinação';

  @override
  String quantidadeCordas(int quantidade) {
    String _temp0 = intl.Intl.pluralLogic(
      quantidade,
      locale: localeName,
      other: '$quantidade cordas',
      one: '1 corda',
    );
    return '$_temp0';
  }

  @override
  String quantidadePares(int quantidade) {
    String _temp0 = intl.Intl.pluralLogic(
      quantidade,
      locale: localeName,
      other: '$quantidade pares',
      one: '1 par',
    );
    return '$_temp0';
  }

  @override
  String cordaNota(String nota) {
    return 'Corda $nota';
  }

  @override
  String parNota(String nota) {
    return 'Par $nota';
  }

  @override
  String cordaAfinada(String rotulo) {
    return '$rotulo, afinada';
  }

  @override
  String desvioCents(int cents) {
    return '$cents cents';
  }

  @override
  String get tema => 'Tema';

  @override
  String get temaSistema => 'Sistema';

  @override
  String get temaClaro => 'Claro';

  @override
  String get temaEscuro => 'Escuro';

  @override
  String get nomeDasNotas => 'Nome das notas';

  @override
  String get notasLetras => 'C D E';

  @override
  String get notasSolfejo => 'Dó Ré Mi';

  @override
  String get tolerancia => 'Tolerância';

  @override
  String toleranciaCents(String cents) {
    return '±$cents cents';
  }

  @override
  String get precisaoNormal => 'Normal · ±5';

  @override
  String get precisaoFina => 'Fina · ±2';

  @override
  String get diminuirTolerancia => 'Diminuir a tolerância';

  @override
  String get aumentarTolerancia => 'Aumentar a tolerância';

  @override
  String toleranciaSaida(String cents) {
    return 'O ✓ apaga além de ±$cents cents';
  }

  @override
  String get sensibilidade => 'Sensibilidade do microfone';

  @override
  String get sensibilidadeDescricao =>
      'Mais sensível pega instrumentos de som fraco; menos sensível ignora o barulho em volta';

  @override
  String limiarDb(String db) {
    return '$db dB';
  }

  @override
  String get maisSensivel => 'Mais sensível';

  @override
  String get menosSensivel => 'Menos sensível';

  @override
  String get microfoneEscutando => 'Escutando';

  @override
  String get microfoneIgnorando => 'Som baixo, ignorado';

  @override
  String get microfoneParado => 'Abra o afinador para ver o nível do microfone';

  @override
  String get restaurarEscuta => 'Voltar tolerância e sensibilidade ao padrão';

  @override
  String get referenciaLa => 'Referência do Lá';

  @override
  String get referenciaLaDescricao => 'A4, a nota que calibra todas as outras';

  @override
  String get diminuirReferencia => 'Diminuir referência';

  @override
  String get aumentarReferencia => 'Aumentar referência';

  @override
  String get manterTelaLigada => 'Manter a tela ligada';

  @override
  String get manterTelaLigadaDescricao =>
      'Só com o afinador ou o metrônomo aberto';

  @override
  String sobre(String versao) {
    return 'OpenTuner $versao · código aberto, Apache 2.0';
  }

  @override
  String get permissaoTitulo => 'O afinador precisa ouvir o instrumento';

  @override
  String get permissaoTexto =>
      'O microfone é usado só para ouvir a corda. Nada é gravado nem sai do aparelho.';

  @override
  String get permissaoPermitir => 'Permitir o microfone';

  @override
  String get permissaoNegada =>
      'O acesso ao microfone está desligado. Ligue nas configurações do sistema para afinar.';

  @override
  String get abrirConfiguracoes => 'Abrir configurações';

  @override
  String get grupoUkuleleCavaquinho => 'Ukulele e cavaquinho';

  @override
  String get grupoViolaoViola => 'Violão, guitarra e viola';

  @override
  String get grupoBaixo => 'Baixo';

  @override
  String get grupoArco => 'Arco';

  @override
  String get instrumentoUkulele => 'Ukulele';

  @override
  String get instrumentoUkuleleBaritono => 'Ukulele barítono';

  @override
  String get instrumentoCavaquinho => 'Cavaquinho';

  @override
  String get instrumentoViolao => 'Violão / Guitarra';

  @override
  String get instrumentoViolao7 => 'Violão 7 cordas';

  @override
  String get instrumentoViolaCaipira => 'Viola caipira';

  @override
  String get instrumentoBaixo => 'Baixo';

  @override
  String get instrumentoBaixo5 => 'Baixo 5 cordas';

  @override
  String get instrumentoBaixo6 => 'Baixo 6 cordas';

  @override
  String get instrumentoViolino => 'Violino (beta)';

  @override
  String get afinacaoPadrao => 'Padrão';

  @override
  String get afinacaoSolGrave => 'Sol grave (Low G)';

  @override
  String get afinacaoEmRe => 'Em Ré';

  @override
  String get afinacaoNatural => 'Natural';

  @override
  String get afinacaoDropD => 'Drop D';

  @override
  String get afinacaoMeioTomAbaixo => 'Meio tom abaixo';

  @override
  String get afinacaoUmTomAbaixo => 'Um tom abaixo';

  @override
  String get afinacaoDadgad => 'DADGAD';

  @override
  String get afinacaoOpenG => 'Open G';

  @override
  String get afinacaoOpenD => 'Open D';

  @override
  String get afinacaoSetimaEmDo => 'Sétima em Dó';

  @override
  String get afinacaoSetimaEmSi => 'Sétima em Si';

  @override
  String get afinacaoCebolaoEmMi => 'Cebolão em Mi';

  @override
  String get afinacaoCebolaoEmRe => 'Cebolão em Ré';

  @override
  String get afinacaoRioAbaixo => 'Rio abaixo';

  @override
  String get afinacaoComDoAgudo => 'Com Dó agudo';

  @override
  String get solfejoC => 'Dó';

  @override
  String get solfejoD => 'Ré';

  @override
  String get solfejoE => 'Mi';

  @override
  String get solfejoF => 'Fá';

  @override
  String get solfejoG => 'Sol';

  @override
  String get solfejoA => 'Lá';

  @override
  String get solfejoB => 'Si';

  @override
  String get esperandoCorda => 'Esperando uma corda';

  @override
  String frequenciaHz(String frequencia) {
    return '$frequencia Hz';
  }

  @override
  String notaAlvo(String nota) {
    return 'Nota alvo $nota';
  }

  @override
  String get recomecar => 'Recomeçar';

  @override
  String get recomecarDescricao => 'Limpar as cordas afinadas';

  @override
  String get idioma => 'Idioma';

  @override
  String get idiomaSistema => 'Idioma do sistema';

  @override
  String get nomeIdiomaPt => 'Português (Brasil)';

  @override
  String get nomeIdiomaEn => 'English';

  @override
  String get nomeIdiomaEs => 'Español';

  @override
  String get linkSite => 'Site do OpenTuner';

  @override
  String get linkFundacao => 'Libre Apps, a fundação de apps livres';

  @override
  String get sobreTitulo => 'Sobre o OpenTuner';

  @override
  String versaoApp(String versao) {
    return 'Versão $versao';
  }

  @override
  String get sobreDescricao =>
      'Um afinador de cordas com metrônomo, livre e de código aberto, sem anúncios e sem internet. Faz parte da Libre Apps.';

  @override
  String get linkCodigo => 'Código-fonte no GitHub';

  @override
  String get linkPrivacidade => 'Política de privacidade';

  @override
  String get linkTermos => 'Termos de uso';

  @override
  String get linkLicencas => 'Licenças';

  @override
  String get afinador => 'Afinador';

  @override
  String get metronomo => 'Metrônomo';

  @override
  String get ferramenta => 'Ferramenta';

  @override
  String get andamento => 'Andamento';

  @override
  String get bpm => 'BPM';

  @override
  String get andamentos => 'Andamentos';

  @override
  String get compasso => 'Compasso';

  @override
  String get tocarMetronomo => 'Tocar';

  @override
  String get pararMetronomo => 'Parar';

  @override
  String get tap => 'TAP';

  @override
  String get tapDescricao => 'Toque no ritmo para marcar o andamento';

  @override
  String get ligarSom => 'Ligar o som';

  @override
  String get desligarSom => 'Desligar o som (só visual)';

  @override
  String get maisDevagar => 'Mais devagar';

  @override
  String get maisRapido => 'Mais rápido';

  @override
  String batidasPorMinuto(int bpm) {
    return '$bpm batidas por minuto';
  }

  @override
  String pautaDescricao(String compasso) {
    return 'Pauta rolando em $compasso, com o tempo atual sob o cursor';
  }

  @override
  String nomeAndamento(String andamento) {
    String _temp0 = intl.Intl.selectLogic(andamento, {
      'grave': 'Grave',
      'largo': 'Largo',
      'larghetto': 'Larghetto',
      'adagio': 'Adagio',
      'andante': 'Andante',
      'moderato': 'Moderato',
      'allegro': 'Allegro',
      'vivace': 'Vivace',
      'presto': 'Presto',
      'prestissimo': 'Prestissimo',
      'other': '$andamento',
    });
    return '$_temp0';
  }
}
