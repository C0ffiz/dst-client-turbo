"""As telas, contra os scripts de verdade do jogo, na bancada do Workshop Weaver. Os dois mods ficam instalados: cada teste liga o que quer.

    python tests/rodar.py [nome] [--lang pt] [--render PASTA] [--weaver PASTA] [--servidor PASTA]
Precisa de lupa em WW_LUPA_DIR e de Pillow em WW_PIL_DIR."""
import argparse, pathlib, shutil, sys, tempfile, time
AQUI = pathlib.Path(__file__).resolve().parent
RAIZ = AQUI.parent
JOGO = pathlib.Path(r"C:/Program Files (x86)/Steam/steamapps/common/Don't Starve Together")
ap = argparse.ArgumentParser()
ap.add_argument("qual", nargs="?", default="")
ap.add_argument("--lang", default="")
ap.add_argument("--render", default="")
ap.add_argument("--weaver", default=str(pathlib.Path(__file__).resolve().parents[2] / "workshop-weaver"))
ap.add_argument("--servidor", default=str(RAIZ.parent / "servidor-dst" / "otimizador-servidor"))
ap.add_argument("--verbose", action="store_true")
a = ap.parse_args()
sys.path.insert(0, str(pathlib.Path(a.weaver) / "tests" / "game"))
import run
jogo, assets, total, falhas, t0 = run.find_game(), None, 0, 0, time.time()
import render  # as letras do jogo: sem elas não dá para saber se um texto cabe
assets = render.Assets(jogo)
if a.render: pathlib.Path(a.render).mkdir(parents=True, exist_ok=True)
sem = shutil.ignore_patterns(".git", "oficina", "arte", "pacote", "servidor")
for spec in sorted(AQUI.glob("spec_*.lua")):
    if a.qual and not spec.stem[5:].startswith(a.qual): continue
    linguas = [l for l in run.LANGS if not a.lang or l == a.lang] if spec.stem == "spec_idioma" else ["pt"]
    for lingua in linguas:
        with tempfile.TemporaryDirectory(prefix="turbo-") as tmp:
            mods = {}
            for nome, pasta in (("dst-client-turbo", RAIZ), ("otimizador-servidor", pathlib.Path(a.servidor))):
                d = pathlib.Path(tmp) / "mods" / nome
                shutil.copytree(pasta, d, ignore=sem)
                mods[nome] = d
            # a bancada só abre o menu do jogo, que não carrega mods de servidor: a cópia se declara um de cliente
            m = mods["otimizador-servidor"] / "modinfo.lua"
            m.write_text(m.read_text("utf-8").replace("client_only_mod = false", "client_only_mod = true", 1), "utf-8")
            host, vm, g, s = run.new_world(jogo, pathlib.Path(tmp), mods, assets, run.LANGS[lingua])
            g[b"VERBOSE"] = a.verbose
            def shot(nome):
                if a.render: render.render(vm, assets, host, pathlib.Path(a.render) / (s(nome) + ".png"))
            g[b"shot"] = shot
            print(f"== {spec.stem} ({lingua})")
            try:
                vm.execute(spec.read_bytes())
                r = vm.eval(b"T.finish()")
            except Exception as erro:
                falhas += 1
                print("  FALHOU ao carregar:", s(erro.args[0]) if erro.args else erro)
                continue
            total += int(r[0])
            falhas += int(r[1])
print(f"\n{total} testes, {falhas} falhas ({time.time() - t0:.1f} s)")
sys.exit(1 if falhas else 0)
