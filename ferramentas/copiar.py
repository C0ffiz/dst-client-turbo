"""Traz do dst-server-turbo o código da tela, que é o mesmo nos dois mods, para scripts/client_turbo/painel/.
Lá é onde se muda; aqui é cópia. Cada mod usa a sua, com outro nome, para um não depender da versão do outro.

    python ferramentas/copiar.py [pasta do dst-server-turbo]            copia
    python ferramentas/copiar.py --conferir [pasta]                     só diz se está em dia (saída 1 se não)
"""
import pathlib, sys
AQUI = pathlib.Path(__file__).resolve().parent.parent
args = [a for a in sys.argv[1:] if a != "--conferir"]
conferir = "--conferir" in sys.argv
origem = pathlib.Path(args[0] if args else AQUI.parent / "servidor-dst" / "otimizador-servidor") / "scripts" / "painel_servidor"
destino = AQUI / "scripts" / "client_turbo" / "painel"
nomes = ["tela.lua", "icone.lua", "graficos.lua", "mods.lua", "reconectar.lua", "proteger.lua", "soltar.lua", "textos.lua"] + sorted("textos/" + p.name for p in (origem / "textos").glob("*.lua"))
velhos = {p.relative_to(destino).as_posix() for p in destino.rglob("*.lua")} if destino.exists() else set()
diferentes = sorted(velhos - set(nomes))
for nome in nomes:
    t = "-- Copiado do dst-server-turbo por ferramentas/copiar.py: mude lá, não aqui.\n" + (origem / nome).read_text("utf-8").replace("painel_servidor/", "client_turbo/painel/")
    d = destino / nome
    if not d.exists() or d.read_text("utf-8") != t:
        diferentes.append(nome)
        if not conferir:
            d.parent.mkdir(parents=True, exist_ok=True)
            d.write_text(t, "utf-8", newline="\n")
if not conferir:
    for nome in velhos - set(nomes): (destino / nome).unlink()
print(f"{len(nomes)} arquivos, {len(diferentes)} " + ("fora de dia: " + ", ".join(diferentes) if conferir and diferentes else "diferentes" if conferir else "copiados"))
sys.exit(1 if conferir and diferentes else 0)
