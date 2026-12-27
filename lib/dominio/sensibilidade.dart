import 'dart:math' as math;

/// A sensibilidade do microfone (RF-17) é o limiar de som para o afinador
/// começar a ler, em decibéis abaixo do máximo do microfone (dBFS, sobre o
/// RMS). Limiar baixo é mais sensível: pega instrumento de som fraco, e
/// também o barulho da sala; limiar alto ignora o barulho.
const limiarMinimoDb = -60;
const limiarMaximoDb = -30;

/// O limiar de fábrica: RMS de 0,004.
const limiarPadraoDb = -48;

/// Prende o limiar entre [limiarMinimoDb] e [limiarMaximoDb].
int limitarLimiar(int db) => db.clamp(limiarMinimoDb, limiarMaximoDb);

/// Decibéis para RMS (amostras em −1..1).
double rmsDeDb(num db) => math.pow(10, db / 20).toDouble();

/// RMS para decibéis; o silêncio total dá −infinito.
double dbDeRms(double rms) =>
    rms <= 0 ? double.negativeInfinity : 20 * math.log(rms) / math.ln10;

/// Energia mínima (RMS) de uma palhetada com o limiar de fábrica.
const energiaPalhetadaPadrao = 0.01;

/// Energia mínima de uma palhetada com o limiar [limiarDb]. Desce junto com
/// ele, a 2,5 vezes o limiar: um instrumento fraco, que só se ouve com o
/// limiar baixo, também precisa ter as palhetadas reconhecidas. Não sobe: com
/// o limiar alto, tudo o que o detector lê já está acima dela.
double energiaPalhetadaPara(int limiarDb) => limiarDb >= limiarPadraoDb
    ? energiaPalhetadaPadrao
    : 2.5 * rmsDeDb(limiarDb);
