import 'package:flutter/foundation.dart';

import '../app/idioma.dart';
import '../dominio/estado_corda.dart';
import '../dominio/sensibilidade.dart';
import 'preferencias.dart';

/// Os ajustes da folha de ajustes (RF-17), lidos e gravados nas
/// [Preferencias]. Quem desenha o tema, os nomes das notas e o afinador
/// escuta este objeto.
class Ajustes extends ChangeNotifier {
  Ajustes(this._preferencias)
    : _tema = _preferencias.tema,
      _notacao = _preferencias.notacao,
      _precisao = _preferencias.precisao,
      _limiarDb = _preferencias.limiarDb,
      _a4 = _preferencias.a4,
      _telaLigada = _preferencias.telaLigada,
      _idioma = _idiomaValido(_preferencias.idioma);

  final Preferencias _preferencias;

  TemaEscolhido _tema;
  Notacao _notacao;
  Precisao _precisao;
  int _limiarDb;
  int _a4;
  bool _telaLigada;
  String? _idioma;

  TemaEscolhido get tema => _tema;
  set tema(TemaEscolhido valor) {
    if (valor == _tema) return;
    _tema = valor;
    _preferencias.tema = valor;
    notifyListeners();
  }

  Notacao get notacao => _notacao;
  set notacao(Notacao valor) {
    if (valor == _notacao) return;
    _notacao = valor;
    _preferencias.notacao = valor;
    notifyListeners();
  }

  Precisao get precisao => _precisao;
  set precisao(Precisao valor) {
    final limitada = valor.limitada;
    if (limitada == _precisao) return;
    _precisao = limitada;
    _preferencias.precisao = limitada;
    notifyListeners();
  }

  /// Quanto som o afinador precisa para começar a ler, em dB: quanto menor,
  /// mais sensível.
  int get limiarDb => _limiarDb;
  set limiarDb(int valor) {
    final limitado = limitarLimiar(valor);
    if (limitado == _limiarDb) return;
    _limiarDb = limitado;
    _preferencias.limiarDb = limitado;
    notifyListeners();
  }

  /// Se a tolerância e a sensibilidade estão como vieram de fábrica.
  bool get escutaNoPadrao =>
      _precisao == Precisao.normal && _limiarDb == limiarPadraoDb;

  /// Volta a tolerância e a sensibilidade ao padrão.
  void restaurarEscuta() {
    precisao = Precisao.normal;
    limiarDb = limiarPadraoDb;
  }

  /// Referência do Lá, em Hz inteiros.
  int get a4 => _a4;
  set a4(int valor) {
    final limitado = valor.clamp(a4Minimo, a4Maximo).toInt();
    if (limitado == _a4) return;
    _a4 = limitado;
    _preferencias.a4 = limitado;
    notifyListeners();
  }

  bool get telaLigada => _telaLigada;
  set telaLigada(bool valor) {
    if (valor == _telaLigada) return;
    _telaLigada = valor;
    _preferencias.telaLigada = valor;
    notifyListeners();
  }

  /// Código do idioma escolhido ('pt', 'en', 'es'); null segue o aparelho.
  /// Um código que o app não suporta vale como null.
  String? get idioma => _idioma;
  set idioma(String? codigo) {
    final valido = _idiomaValido(codigo);
    if (valido == _idioma) return;
    _idioma = valido;
    _preferencias.idioma = valido;
    notifyListeners();
  }

  static String? _idiomaValido(String? codigo) =>
      idiomasSuportados.any((idioma) => idioma.languageCode == codigo)
      ? codigo
      : null;
}
