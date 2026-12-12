# Widget AIO Launcher — Linha 110 (Unicamp)

Widget minimalista para o AIO Launcher (Android) que mostra, lado a lado, as
janelas de horários de IDA e VOLTA da Linha 110 (Moradia Estudantil ↔ Campus).
O ônibus destacado é o próximo, com o tempo restante em minutos.

- Design: [Figma — Widget onibus](https://www.figma.com/design/ua52Wms56JRwszBbetX3FB/widgets-aiolauncher?node-id=5-301)
- Dados: `GET /bus/110/around` da [unicamp-api](../unicamp-api/)

## Como funciona

O script faz duas requisições assíncronas (`http:get` com os IDs `ida` e
`volta`) para:

```
http://127.0.0.1:8000/bus/110/around?direction=IDA&before=3&after=3
```

A API já resolve fuso horário (`America/Sao_Paulo`), tipo de dia, feriado e
virada de calendário. O widget apenas formata: `(A)` Área da Saúde, `(B)` Barão
Geraldo, `(C)` Centro Médico e `(P)` quando há paradas. `+` marca ônibus de
amanhã e `-` de ontem.

Atualização: ao abrir o launcher (`on_resume`), no ciclo automático
(`on_alarm`, até 30 min) e a cada toque no widget (`on_click`). Enquanto uma
requisição está em andamento o título ganha `…`; se falhar, os últimos dados
válidos permanecem e o título ganha `!`.

A linha vertical do Figma não é desenhada: com a API Rich UI do launcher, as
duas colunas centralizadas (`center_h`) já produzem a separação limpa entre
IDA e VOLTA.

## Instalação no AIO Launcher

1. Copie `unicamp-bus-110-widget.lua` para
   `/sdcard/Android/data/ru.execbit.aiolauncher/files/` (via ADB ou pelo botão
   “Add Script” do AIO Store).
2. Volte à tela inicial e adicione o script pelo menu lateral do launcher.

Via ADB (com o repositório oficial disponível):

```sh
official-aiolauncher_scripts/manage-scripts.sh \
    validate aio-launcher-scripts/unicamp-bus-110-widget.lua
official-aiolauncher_scripts/manage-scripts.sh \
    install aio-launcher-scripts/unicamp-bus-110-widget.lua
```

Para trocar a URL da API, edite a constante `API_BASE` no topo do script.

## API no Termux (mesmo aparelho)

```sh
pkg install python
cd unicamp-api
python -m venv .venv
.venv/bin/pip install -e .
.venv/bin/uvicorn unicamp_api.app:app --host 127.0.0.1 --port 8000
termux-wake-lock
```

Desative a otimização de bateria para o Termux, caso contrário o sistema pode
encerrar o servidor em segundo plano. Se `127.0.0.1` não funcionar no seu
aparelho, use `--host 0.0.0.0` e troque `API_BASE` pelo IP do celular na LAN.

Teste rápido a partir do próprio aparelho:

```sh
adb shell curl -s 'http://127.0.0.1:8000/bus/110/around?direction=IDA'
```

## Fontes e escala

O frame do Figma mede 183×144 px e usa fontes de 6–9 px. No widget elas foram
escaladas para 10–15 sp para legibilidade, mantendo a hierarquia: cinza para
horários passados/futuros, branco (cor primária do tema) para o próximo e
cinza menor para `em X min`. As cores vêm de `aio:colors()`, então o widget
acompanha o tema do launcher.
