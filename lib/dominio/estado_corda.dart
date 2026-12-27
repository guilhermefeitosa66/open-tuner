/// Tolerância mínima e máxima que o usuário pode escolher, em cents.
const toleranciaMinima = 1;
const toleranciaMaxima = 10;

/// Quanto a corda pode fugir do alvo e ainda contar como afinada (RF-17), em
/// [cents] inteiros. [normal] e [fina] são os atalhos dos ajustes.
class Precisao {
  const Precisao(this.cents);

  static const normal = Precisao(5);
  static const fina = Precisao(2);

  final int cents;

  /// A tolerância como número real, para as contas.
  double get tolerancia => cents.toDouble();

  /// Quantas vezes a tolerância o desvio precisa passar para o ✓ apagar
  /// (RF-06): sem essa folga ele piscaria na borda.
  static const fatorSaida = 1.6;

  /// Além de quantos cents o ✓ apaga.
  double get saida => fatorSaida * cents;

  /// A precisão presa entre [toleranciaMinima] e [toleranciaMaxima].
  Precisao get limitada =>
      Precisao(cents.clamp(toleranciaMinima, toleranciaMaxima));

  @override
  bool operator ==(Object outro) => outro is Precisao && outro.cents == cents;

  @override
  int get hashCode => cents.hashCode;

  @override
  String toString() => '±$cents cents';
}

/// Estado da corda, que define a cor do indicador e do rastro (RF-08).
enum EstadoCorda { afinada, perto, longe }

/// Até quantos cents, fora da tolerância, a corda conta como "perto".
const double limitePerto = 15;

/// Classifica o desvio [cents] (com sinal) segundo a [precisao]: afinada dentro
/// da tolerância, perto até [limitePerto] cents, longe acima disso. As
/// fronteiras são inclusivas (5 cents ainda é afinada; 15, ainda perto).
EstadoCorda classificar(double cents, Precisao precisao) {
  final distancia = cents.abs();
  if (distancia <= precisao.tolerancia) return EstadoCorda.afinada;
  if (distancia <= limitePerto) return EstadoCorda.perto;
  return EstadoCorda.longe;
}
