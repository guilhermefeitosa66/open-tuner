import 'package:flutter_test/flutter_test.dart';
import 'package:open_tuner/dominio/estado_corda.dart';

void main() {
  test('tolerâncias', () {
    expect(Precisao.normal.tolerancia, 5);
    expect(Precisao.fina.tolerancia, 2);
    expect(Precisao.normal.saida, 8);
  });

  test('a tolerância escolhida fica entre ±1 e ±10', () {
    expect(const Precisao(0).limitada, const Precisao(1));
    expect(const Precisao(7).limitada, const Precisao(7));
    expect(const Precisao(30).limitada, const Precisao(10));
    expect(classificar(1, const Precisao(1)), EstadoCorda.afinada);
    expect(classificar(1.1, const Precisao(1)), EstadoCorda.perto);
    expect(classificar(10, const Precisao(10)), EstadoCorda.afinada);
    expect(classificar(10.1, const Precisao(10)), EstadoCorda.perto);
  });

  group('precisão normal', () {
    EstadoCorda estado(double cents) => classificar(cents, Precisao.normal);

    test('afinada até 5 cents, dos dois lados', () {
      expect(estado(0), EstadoCorda.afinada);
      expect(estado(5), EstadoCorda.afinada);
      expect(estado(-5), EstadoCorda.afinada);
    });

    test('perto acima de 5 e até 15', () {
      expect(estado(5.01), EstadoCorda.perto);
      expect(estado(-5.01), EstadoCorda.perto);
      expect(estado(15), EstadoCorda.perto);
      expect(estado(-15), EstadoCorda.perto);
    });

    test('longe acima de 15', () {
      expect(estado(15.01), EstadoCorda.longe);
      expect(estado(-15.01), EstadoCorda.longe);
      expect(estado(-120), EstadoCorda.longe);
    });
  });

  group('precisão fina', () {
    EstadoCorda estado(double cents) => classificar(cents, Precisao.fina);

    test('afinada só até 2 cents', () {
      expect(estado(2), EstadoCorda.afinada);
      expect(estado(-2), EstadoCorda.afinada);
      expect(estado(2.01), EstadoCorda.perto);
      expect(estado(-4), EstadoCorda.perto);
    });

    test('perto e longe não mudam', () {
      expect(estado(15), EstadoCorda.perto);
      expect(estado(15.01), EstadoCorda.longe);
    });
  });
}
