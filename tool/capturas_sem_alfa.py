#!/usr/bin/env python3
"""Tira o canal alfa das capturas da App Store em `docs/loja/capturas/ios/`.

O teste de capturas grava PNG com alfa (todo opaco), e o App Store Connect
recusa captura com canal alfa. Rode depois de gerar as capturas:

    CAPTURAS=1 flutter test test/capturas --update-goldens
    python3 tool/capturas_sem_alfa.py

Dependência: `pip install pillow`.
"""

from pathlib import Path

from PIL import Image

PASTA = Path(__file__).resolve().parent.parent / "docs/loja/capturas/ios"

for arquivo in sorted(PASTA.glob("*/*.png")):
    imagem = Image.open(arquivo)
    if imagem.mode != "RGB":
        imagem.convert("RGB").save(arquivo, "PNG", optimize=True)
    print(f"{arquivo.relative_to(PASTA)}: {imagem.size[0]} × {imagem.size[1]}")
