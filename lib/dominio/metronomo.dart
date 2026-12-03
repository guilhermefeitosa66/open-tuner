/// O domínio do metrônomo: compassos, acentos, andamentos e o "toque no
/// ritmo" (tap tempo). Dart puro, sem Flutter.
library;

/// Andamento mínimo e máximo, em batidas por minuto.
const bpmMinimo = 30;
const bpmMaximo = 250;

/// Andamento com que o metrônomo abre na primeira vez.
const bpmPadrao = 96;

/// O peso de cada tempo do compasso: o primeiro é forte; o começo de cada
/// grupo (o 4 do 6/8, o 3 e o 5 do 7/8), médio; o resto, normal.
enum Acento { forte, medio, normal }

/// Um compasso: [tempos] por compasso, cada um valendo a figura [unidade]
/// (4 é a semínima, 8 a colcheia). O metrônomo bate um clique por tempo; num
/// compasso de colcheia, o BPM é o das colcheias.
class Compasso {
  const Compasso(this.tempos, this.unidade, this.grupos);

  final int tempos;
  final int unidade;

  /// Quantos tempos tem cada grupo, na ordem: 6/8 é 3+3, 7/8 é 2+2+3. Os
  /// grupos decidem os acentos e, na pauta, quais colcheias vão ligadas.
  final List<int> grupos;

  /// "4/4", "6/8"... Igual em todos os idiomas.
  String get rotulo => '$tempos/$unidade';

  /// O acento de cada tempo, na ordem.
  List<Acento> get acentos {
    final lista = List.filled(tempos, Acento.normal);
    var inicio = 0;
    for (final grupo in grupos) {
      lista[inicio] = Acento.medio;
      inicio += grupo;
    }
    lista[0] = Acento.forte;
    return lista;
  }

  @override
  String toString() => rotulo;
}

/// Os compassos que o metrônomo oferece, na ordem do controle. Nos compassos
/// de semínima cada tempo é um grupo (só o primeiro é acentuado), menos o
/// 5/4, que se conta 3+2.
const compassos = [
  Compasso(2, 4, [2]),
  Compasso(3, 4, [3]),
  Compasso(4, 4, [4]),
  Compasso(5, 4, [3, 2]),
  Compasso(6, 8, [3, 3]),
  Compasso(7, 8, [2, 2, 3]),
  Compasso(9, 8, [3, 3, 3]),
  Compasso(12, 8, [3, 3, 3, 3]),
];

/// Índice do 4/4 em [compassos], o compasso da primeira abertura.
const compassoPadrao = 2;

/// Os nomes italianos de andamento, do mais lento ao mais rápido, com o BPM
/// em que cada atalho põe o metrônomo e o limite de cima da faixa de cada um.
enum Andamento {
  grave(35, 40),
  largo(50, 60),
  larghetto(63, 66),
  adagio(70, 76),
  andante(92, 108),
  moderato(112, 120),
  allegro(132, 156),
  vivace(166, 176),
  presto(184, 200),
  prestissimo(208, bpmMaximo + 1);

  const Andamento(this.bpm, this.ate);

  /// O BPM do atalho.
  final int bpm;

  /// A faixa vai até este BPM, sem incluí-lo.
  final int ate;

  /// O andamento a que o [bpm] pertence.
  static Andamento de(int bpm) =>
      values.firstWhere((a) => bpm < a.ate, orElse: () => prestissimo);
}

/// Prende o BPM entre [bpmMinimo] e [bpmMaximo].
int limitarBpm(num bpm) => bpm.round().clamp(bpmMinimo, bpmMaximo);

/// Calcula o andamento dos toques no botão TAP: a média dos intervalos dos
/// últimos [maximoDeToques] toques. Um intervalo maior que [esquecerApos]
/// começa uma contagem nova.
class MarcadorToque {
  MarcadorToque({
    this.maximoDeToques = 5,
    this.esquecerApos = const Duration(seconds: 2),
  });

  final int maximoDeToques;
  final Duration esquecerApos;
  final List<Duration> _toques = [];

  /// Registra um toque no instante [agora] e devolve o BPM, ou null enquanto
  /// só houver um toque.
  int? tocar(Duration agora) {
    if (_toques.isNotEmpty && agora - _toques.last > esquecerApos) {
      _toques.clear();
    }
    _toques.add(agora);
    if (_toques.length > maximoDeToques) _toques.removeAt(0);
    if (_toques.length < 2) return null;
    final intervalo =
        (_toques.last - _toques.first).inMicroseconds / (_toques.length - 1);
    if (intervalo <= 0) return null;
    return limitarBpm(60000000 / intervalo);
  }

  void esquecer() => _toques.clear();
}
