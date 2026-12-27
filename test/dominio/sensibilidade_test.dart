import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/dominio/sensibilidade.dart';

void main() {
  test('decibéis e RMS vão e voltam', () {
    expect(rmsDeDb(0), 1);
    expect(rmsDeDb(-20), closeTo(0.1, 1e-12));
    expect(rmsDeDb(limiarPadraoDb), closeTo(0.004, 5e-5));
    expect(dbDeRms(rmsDeDb(-37)), closeTo(-37, 1e-9));
    expect(dbDeRms(0), double.negativeInfinity);
  });

  test('o limiar fica na faixa', () {
    expect(limitarLimiar(-90), limiarMinimoDb);
    expect(limitarLimiar(0), limiarMaximoDb);
  });

  test('a energia de palhetada desce com o limiar e não sobe', () {
    expect(energiaPalhetadaPara(limiarPadraoDb), energiaPalhetadaPadrao);
    expect(energiaPalhetadaPara(limiarMaximoDb), energiaPalhetadaPadrao);
    expect(energiaPalhetadaPara(-60), closeTo(0.0025, 1e-9));
  });
}
