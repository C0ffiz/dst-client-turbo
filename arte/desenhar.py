"""Desenha o ícone do mod (arte/modicon.png) e as quatro cores do ícone na tela (arte/client_turbo.png): um monitor com um raio, no
mesmo traço do medidor do dst-server-turbo. Precisa de Pillow e numpy. Os .tex saem dos PNG com arte/converter.mjs."""
import os
import sys
from pathlib import Path

if os.environ.get("WW_PIL_DIR"):
    sys.path.insert(0, os.environ["WW_PIL_DIR"])
import numpy as np
from PIL import Image, ImageDraw

AQUI = Path(__file__).resolve().parent
N = 1024
OURO, OURO_CLARO, PRETO, ESCURO = (214, 163, 84), (244, 208, 140), (16, 12, 9), (33, 24, 17)
CORES = {"leve": (112, 178, 82), "puxado": (232, 178, 66), "pesado": (205, 72, 58), "apagado": (150, 140, 126)}


def tremer(img, forca, grao):
    """Entorta um pouco cada traço, como desenho à mão."""
    rng = np.random.default_rng(7)
    a = np.asarray(img)
    h, w = a.shape[:2]
    def ruido():
        r = Image.fromarray((rng.random((grao, grao)) * 255).astype(np.uint8)).resize((w, h), Image.Resampling.BICUBIC)
        return np.asarray(r).astype(np.float32) / 127.5 - 1
    y, x = np.mgrid[0:h, 0:w]
    return Image.fromarray(a[(y + ruido() * forca).round().astype(int).clip(0, h - 1), (x + ruido() * forca).round().astype(int).clip(0, w - 1)])


def monitor(cor, fundo):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if fundo:
        d.rounded_rectangle([14, 14, N - 14, N - 14], 120, fill=PRETO)
        d.rounded_rectangle([40, 40, N - 40, N - 40], 100, fill=OURO)
        d.rounded_rectangle([72, 72, N - 72, N - 72], 78, fill=(47, 34, 23))
        d.rounded_rectangle([88, 88, N - 88, N - 88], 66, fill=ESCURO)
    m = 150 if fundo else 40
    x1, y1, x2, y2 = m, m + 20, N - m, N - m - 190
    pe = (x1 + x2) / 2
    d.polygon([(pe - 90, y2), (pe + 90, y2), (pe + 130, y2 + 150), (pe - 130, y2 + 150)], fill=PRETO)
    d.polygon([(pe - 58, y2), (pe + 58, y2), (pe + 80, y2 + 120), (pe - 80, y2 + 120)], fill=OURO)
    d.rounded_rectangle([pe - 230, y2 + 100, pe + 230, y2 + 180], 34, fill=PRETO)
    d.rounded_rectangle([pe - 204, y2 + 124, pe + 204, y2 + 158], 17, fill=OURO_CLARO)
    d.rounded_rectangle([x1, y1, x2, y2], 84, fill=PRETO)
    d.rounded_rectangle([x1 + 26, y1 + 26, x2 - 26, y2 - 26], 62, fill=OURO)
    d.rounded_rectangle([x1 + 78, y1 + 78, x2 - 78, y2 - 78], 34, fill=PRETO)
    d.rounded_rectangle([x1 + 92, y1 + 92, x2 - 92, y2 - 92], 26, fill=(44, 40, 36))
    cx, cy, k = (x1 + x2) / 2, (y1 + y2) / 2, (y2 - y1) / 640
    raio = [(70, -235), (-150, 40), (-18, 40), (-78, 235), (150, -52), (14, -52)]
    def forma(e):
        return [(cx + x * k * e, cy + y * k * e) for x, y in raio]
    d.line(forma(1) + forma(1)[:2], fill=PRETO, width=int(64 * k), joint="curve")
    d.polygon(forma(1), fill=cor)
    d.polygon([(cx + 52 * k, cy - 190 * k), (cx - 104 * k, cy + 14 * k), (cx - 64 * k, cy + 14 * k), (cx + 40 * k, cy - 130 * k)], fill=tuple(min(255, int(c * 1.2) + 20) for c in cor))
    return tremer(img, 5, 14)


def main():
    monitor(CORES["puxado"], True).resize((128, 128), Image.Resampling.LANCZOS).save(AQUI / "modicon.png")
    (AQUI.parent / "oficina").mkdir(exist_ok=True)
    monitor(CORES["puxado"], True).resize((512, 512), Image.Resampling.LANCZOS).save(AQUI.parent / "oficina/capa.png", optimize=True)
    folha = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    xml = ['<Atlas><Texture filename="client_turbo.tex" /><Elements>']
    for i, (nome, cor) in enumerate(CORES.items()):
        m = monitor(cor, False)
        m = m.crop(m.getbbox())
        k = 116 / max(m.size)
        m = m.resize((round(m.width * k), round(m.height * k)), Image.Resampling.LANCZOS)
        x, y = i % 2 * 128, i // 2 * 128
        folha.alpha_composite(m, (x + (128 - m.width) // 2, y + (128 - m.height) // 2))
        # meio pixel para dentro, para a borda não pegar cor da vizinha; v conta de baixo para cima
        u1, u2, v1, v2 = (x + .5) / 256, (x + 127.5) / 256, 1 - (y + 127.5) / 256, 1 - (y + .5) / 256
        xml.append(f'<Element name="{nome}.tex" u1="{u1}" u2="{u2}" v1="{v1}" v2="{v2}" />')
    folha.save(AQUI / "client_turbo.png")
    (AQUI.parent / "images/client_turbo.xml").write_text("".join(xml) + "</Elements></Atlas>", "utf-8")


if __name__ == "__main__":
    main()
