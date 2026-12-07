[中文](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Português](README.pt-BR.md)

# AirPlay com aceitação automática

Quando você transmite áudio do Windows (TuneBlade ou outro remetente AirPlay de terceiros) para este Mac, o macOS mostra "… would like to AirPlay to this Mac" a cada conexão e é preciso clicar em **Accept**. Esta ferramenta clica por você.

- Clica no diálogo no instante em que ele aparece (normalmente em menos de 0,1 s)
- Inicia no login; depois de instalar, não precisa fazer mais nada
- Funciona em Macs Intel e Apple Silicon (macOS 13+)

## Quando usar

- **Uso principal: Windows → Mac (áudio).** Ao conectar do TuneBlade (ou de um remetente semelhante) a este Mac, o macOS pede confirmação toda vez; a ferramenta elimina esse clique.
- **Dispositivos Apple (iPhone / iPad / Mac):** normalmente não é necessário — o sistema costuma conectar direto; se aparecer o diálogo, a ferramenta também resolve.
- Qualquer confirmação de receptor AirPlay com Accept / Decline funciona.

## Instalação (3 passos)

### 1. Baixar

Baixe `airplay-accept-v1.0.1.zip` em [Releases](https://github.com/JesseBa1/airplay-accept/releases/latest) e extraia em uma **pasta fixa** (ex.: `Documentos/AirPlayAutoAccept`).

> Não mova a pasta depois; mover exige autorizar novamente.

### 2. Executar o instalador

Na pasta extraída, **clique com o botão direito** em `install.command` (instalar) → Abrir → Abrir de novo.

Uma janela do Terminal registra o agente de login e abre as configurações de Acessibilidade. Quando aparecer **3/3 完成** (concluído), pode fechar.

### 3. Conceder permissão

Em Ajustes do Sistema → Privacidade e Segurança → Acessibilidade:

1. Clique em **＋**
2. Selecione `airplay-accept` na pasta extraída (o instalador também imprime o caminho completo)
3. Ative a chave de **airplay-accept**

Pronto — a próxima solicitação AirPlay será aceita automaticamente.

## Verificar

Transmita uma vez e acompanhe o log:

```sh
tail -f ~/Library/Logs/airplay-accept.log
```

A linha abaixo indica que está rodando (o texto do log é em chinês):

```
[airplay-accept] 就绪（自动接受），监听 AirPlayUIAgent / ControlCenter / NotificationCenter
```

Cada clique automático também gera uma linha com `按钮="Accept" … -> 已点击` (clicado).

## Desinstalar

**Clique com o botão direito** em `uninstall.command` (desinstalar) → Abrir.

Ou manualmente:

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

Por fim, remova **airplay-accept** de Acessibilidade.

## Perguntas frequentes

**"Não é possível abrir porque é de um desenvolvedor não identificado"**

Botão direito → Abrir → Abrir de novo. Se não funcionar, no Terminal (ajuste o caminho):

```sh
xattr -dr com.apple.quarantine ~/Documents/AirPlayAutoAccept
```

**Continua pedindo confirmação e o log não mostra nada**

Verifique se a chave de `airplay-accept` em Acessibilidade está ativa e execute:

```sh
launchctl kickstart -k "gui/$(id -u)/com.local.airplay-accept"
```

Se persistir, abra uma issue com as últimas linhas de `~/Library/Logs/airplay-accept.log`.

**O remetente pede um código de 4 dígitos**

Desative "Exigir senha" em Ajustes do Sistema → Geral → AirDrop e Handoff → Receptor AirPlay. O código precisa ser digitado manualmente e não pode ser automatizado.

**Onde fica o log?**

`~/Library/Logs/airplay-accept.log`

**Novo Mac / pasta movida**

Execute `install.command` de novo e reative `airplay-accept` em Acessibilidade (a permissão é vinculada ao caminho do arquivo).

## Compilar do código-fonte

```sh
./build.sh          # binário universal (x86_64 + arm64) na pasta atual
OUT=dist/airplay-accept ./build.sh   # ou em um caminho personalizado
```

Requer Xcode Command Line Tools (`xcode-select --install`).

## Como funciona

- Usa a API de Acessibilidade do macOS para observar diálogos do sistema e pressionar **Accept**. Não injeta processos nem altera arquivos do sistema.
- Neste Mac o diálogo é hospedado pelo `NotificationCenter` como `AXSystemDialog`, com os rótulos dos botões em `description` (o título é vazio); a ferramenta trata esse formato.
- Observa `AirPlayUIAgent`, `ControlCenter` e `NotificationCenter`; clica assim que a janela aparece, com polling de 0,5 s como reserva.
- Não depende do nome do dispositivo remetente nem do idioma do sistema: prioriza botões localizados Accept / Allow e, se não houver, exige um botão Decline pareado em um diálogo do sistema.
- Trata apenas o diálogo local; receptores de terceiros não são cobertos.

## Segurança

Aceitar automaticamente significa que **qualquer dispositivo permitido na mesma rede pode transmitir sem confirmação**. Mantenha "Permitir AirPlay para" em "Usuário atual / Contatos" ou execute a ferramenta apenas quando precisar.

## Contribuidores

- [JesseBa1](https://github.com/JesseBa1) — requisitos, testes e lançamentos
- DeepSeek — colaboração em código

## Manutenção

- A permissão de Acessibilidade é vinculada ao **caminho absoluto**: mover a pasta ou recompilar o binário exige autorizar novamente.
- O log em tempo real depende de `NSUnbufferedIO=YES` no LaunchAgent.
