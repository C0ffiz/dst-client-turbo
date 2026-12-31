local pt = locale == "pt" or locale == "ptbr" or locale == "br"
name = pt and "Otimizador do Cliente" or "Client Optimizer"
author = "C0FFiz"
version = "0.1.0"
description = pt and "Carrega o mundo e o menu mais rápido. Funciona em qualquer servidor: só você instala."
    or "Loads worlds and the menu faster. Works on any server: only you install it."
api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false
client_only_mod = true
all_clients_require_mod = false
server_filter_tags = {}
configuration_options = {
    {
        name = "ARQUIVOS",
        label = pt and "Carregamento mais rápido" or "Faster loading",
        hover = pt and "Não procura de novo, em cada mod, os arquivos que já se sabe onde estão." or "Does not look again, in every mod, for the files whose place is already known.",
        options = { { description = pt and "Ligado" or "On", data = true }, { description = pt and "Desligado" or "Off", data = false } },
        default = true,
    },
}
