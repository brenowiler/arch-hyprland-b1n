# b1n dark · Arch Linux + Hyprland

Instalação limpa do Arch Linux com Hyprland, já com o visual **b1n dark**: barra
suspensa de vidro em ilhas, cantos retos em tudo, borda âmbar na janela ativa,
paleta grafite/âmbar/ciano, IBM Plex Sans + JetBrains Mono.

Você roda **um script** a partir da ISO oficial do Arch e ele faz o resto:

| Parte | O que fica instalado |
|---|---|
| Disco | GPT · EFI 1 GiB · **LUKS2** (senha no boot) · **btrfs** com `@ @home @snapshots @var_log @pkg` (zstd) |
| Boot | systemd-boot · `linux` + `linux-lts` (reserva) · microcódigo Intel · swap em zram |
| Snapshots | **snapper + snap-pac**: snapshot antes e depois de todo `pacman`, 15 guardados |
| Login | greetd + tuigreet (texto, âmbar/ciano) → Hyprland |
| Desktop | Hyprland 0.57 (config em Lua) · Waybar · fuzzel (rofi de reserva) · swaync · hyprlock · kitty · Nautilus |
| Sistema | NetworkManager · PipeWire · Bluetooth · perfis de energia · gnome-keyring · portais (compartilhar tela no Meet) |
| Barra | Waybar em ilhas · painéis rápidos de volume, brilho e Bluetooth ao clicar nos ícones (b1n-quick) · música tocando |
| Apps (oficiais) | Firefox · DBeaver · Wireshark · qBittorrent |
| Apps (AUR) | Google Chrome · VS Code · HopToDesk · ícones Kora |
| Apps (Flathub) | Discord · Teams · Whatsie · Spotify · Telegram · OBS |

Feito e testado para: **ASUS Vivobook X1504ZA** (i5-1235U, Iris Xe, NVMe). Serve em
qualquer PC UEFI com Intel; em AMD troque `intel-ucode` por `amd-ucode` em
`packages/base.txt` e `vulkan-intel intel-media-driver` por `vulkan-radeon` em `packages/desktop.txt`.

> **O instalador apaga o disco escolhido inteiro.** Salve antes tudo o que importa do
> Debian (documentos, `~/.ssh`, `~/.gnupg`, senhas do navegador, chaves do VS Code etc.).

---

## 1. Antes de começar (ainda no Debian)

1. **Backup** dos seus arquivos num HD externo ou na nuvem.
2. Baixe a ISO oficial: <https://archlinux.org/download/> (`archlinux-x86_64.iso`).
3. Grave a ISO num pendrive (Ventoy, balenaEtcher ou `dd`). O projeto é baixado
   direto do GitHub durante a instalação, não precisa copiar nada.
4. Na BIOS da ASUS (**F2** ao ligar):
   - **Secure Boot: Disabled** (a ISO do Arch não é assinada);
   - se na instalação nenhum NVMe aparecer, desative **VMD** (*Advanced → VMD setup menu*).
   - Menu de boot para escolher o pendrive: **Esc** ao ligar.

## 2. Instalação (na ISO do Arch)

```bash
loadkeys br-abnt2
```

Wi-Fi (no cabo, pule):

```bash
iwctl --passphrase 'SENHA_DO_WIFI' station wlan0 connect 'NOME_DA_REDE'
```

Baixe o projeto e rode o instalador:

```bash
curl -L https://github.com/brenowiler/arch-hyprland-b1n/archive/main.tar.gz | tar xz -C /root
```

```bash
bash /root/arch-hyprland-b1n-main/install.sh
```

Ele pergunta: disco (o pendrive da ISO não aparece na lista), hostname, usuário, fuso
(`America/Sao_Paulo`), teclado (`br-abnt2`), idioma (`pt_BR.UTF-8`), **senha do disco** e
**senha do usuário**. Mostra um resumo e só apaga depois que você digitar `APAGAR`.
Leva uns 20–40 minutos (a maior parte é download e a compilação do AUR).

No fim: `reboot`, tire o pendrive → senha do disco → login → Hyprland.
O Wi-Fi conectado na ISO é copiado para o sistema: ele já sobe conectado.

O root fica bloqueado; use `sudo` com a sua senha. O log fica em `/var/log/b1n-install.log`.

## 3. Primeiro uso

| Atalho | Ação |
|---|---|
| `Super + Enter` | terminal (kitty) |
| `Super + Espaço` ou `Super + D` | apps (fuzzel) |
| `Super + E` / `Super + B` | arquivos (Nautilus) / Chrome |
| `Super + Q` | fechar janela |
| `Super + F` / `Super + Shift + F` | tela cheia / maximizar |
| `Super + V` | janela flutuante ↔ lado a lado |
| `Super + setas` · `Super + Shift + setas` | foco · mover janela |
| `Super + Ctrl + setas` | redimensionar |
| `Super + 1…0` · `Super + Shift + 1…0` | área de trabalho · mandar janela para ela |
| `Super + Tab` · 3 dedos no touchpad | próxima/anterior área de trabalho |
| `Alt + Tab` | alternar janelas |
| `Super + S` | rascunho (área especial que aparece por cima) |
| `Super + N` | central de notificações |
| `Super + C` | histórico da área de transferência |
| `Super + L` | bloquear |
| `Super + Esc` ou botão ⏻ | menu de energia (bloquear, sair, suspender, reiniciar, desligar) |
| `Print` · `Ctrl + Print` · `Shift + Print` | captura de área (com editor) · área direto para o Ctrl+V · tela inteira |
| `Super + arrastar` · `Super + botão direito` | mover · redimensionar com o mouse |
| `Super + Shift + W` | reinicia a barra |

Capturas vão para `~/Imagens/Capturas`. Fechar a tampa não suspende (como no Debian).

Se algum app do AUR ou do Flathub falhou na instalação (internet caiu, AUR fora do ar):

```bash
sudo /opt/b1n-dark/scripts/apps.sh
```

Wi-Fi sem conexão (ex.: instalou no cabo, ou a rede mudou):

```bash
nmcli device wifi list
```

```bash
nmcli --ask device wifi connect 'NOME_DA_REDE'
```

Se o `wlo1` aparecer como "não disponível", o rádio está bloqueado (modo avião / firmware ASUS):

```bash
nmcli radio wifi on && sudo rfkill unblock wifi
```

## 4. Snapshots e como voltar atrás

Todo `pacman -S/-U/-R/-Syu` cria um snapshot antes e outro depois.

```bash
sudo snapper list
```

Desfazer as mudanças de uma atualização (ex.: entre os snapshots 41 e 42):

```bash
sudo snapper undochange 41..42
```

Se o sistema não subir depois de uma atualização: no menu do boot escolha
**Arch Linux · b1n dark (LTS)**; se mesmo assim não subir, dá para desfazer pela ISO
(abra o LUKS, monte o `@` e use `snapper --root`). O `/home` fica fora dos snapshots
do sistema, então seus arquivos nunca voltam no tempo junto.

## 5. Personalizar

- **Seus ajustes** (monitor externo, teclado, atalhos próprios): `~/.config/hypr/b1n-local.lua`.
  É carregado por último e o b1n nunca sobrescreve.
- **Reaplicar o visual** (depois de mexer nas configs, ou para voltar ao padrão):
  ```bash
  /opt/b1n-dark/scripts/apply-dotfiles.sh
  ```
  O primeiro original de cada arquivo substituído fica em `~/.local/state/b1n-dark/backup`.
- **Atualizar o projeto** (correções novas do repositório) e reaplicar:
  ```bash
  curl -L https://github.com/brenowiler/arch-hyprland-b1n/archive/main.tar.gz | sudo tar xz -C /opt/b1n-dark --strip-components=1
  ```
  ```bash
  /opt/b1n-dark/scripts/apply-dotfiles.sh
  ```
- **Conferir as configs**:
  ```bash
  /opt/b1n-dark/scripts/check.sh --home
  ```

## Estrutura

```
install.sh                    instalador (roda na ISO)
scripts/chroot-setup.sh       sistema: idioma, boot, LUKS, usuário, serviços, snapper
scripts/apps.sh               AUR (yay) e Flathub — pode repetir depois
scripts/apply-dotfiles.sh     visual do usuário — pode repetir depois
scripts/check.sh              validação (scripts, JSON, pacotes, Hyprland, fuzzel)
packages/*.txt                listas de pacotes (base, desktop, apps, aur, flatpak)
system/                       greetd, logind, zram, sudoers, mkinitcpio, systemd-boot
config/                       hypr (Lua), waybar, fuzzel, swaync, kitty, swappy, b1n-*
themes/b1n-dark, assets/      tema GTK 3/4, cantos retos, paleta Qt, fontes, papel de parede
```

## O que foi validado

- Os 100 pacotes oficiais existem nos repositórios do Arch (consulta às bases `core`/`extra`);
  os 4 do AUR existem no AUR.
- `hyprland.lua` passa no `Hyprland --verify-config` do próprio Hyprland 0.57 (inclusive
  com o `b1n-local.lua`); fuzzel `--check-config`; kitty pelo parser do kitty; swaync pelo
  `configSchema.json` dele; Waybar (JSON e módulos); ShellCheck em todos os scripts.
- `apply-dotfiles.sh` rodado de ponta a ponta num usuário de teste (e de novo, idempotente).
- **Não** foi possível rodar a instalação completa numa VM (o ambiente de testes não tem
  KVM): particionamento, LUKS, boot e AUR seguem o guia oficial do Arch, mas a primeira
  execução real é na sua máquina. Se algo falhar, o log está em `/tmp/b1n-install.log`
  (na ISO) e nada além do disco escolhido é tocado.

## Extra: pós-instalação para o Omarchy

Se você usa o [Omarchy](https://omarchy.org) (4.x) em vez deste instalador, `omarchy/pos-instalacao.sh`
instala o tema [Minimalist](https://github.com/athoulmuwafiq/omarchy-minimalist-theme)
(Space Gray/Graphite), o [Claude Desktop](https://claude.com/download) (app oficial da Anthropic, pacote `claude-desktop`), os apps qBittorrent, Firefox, DBeaver, Wireshark, Telegram, VS Code, HopToDesk e Teams (cliente `teams-for-linux`) e, se você quiser, desliga o tiling: todas as janelas passam a abrir
flutuando, em cascata, com barra de título e botões de minimizar, maximizar e fechar. Rode como seu usuário, sem sudo:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/brenowiler/arch-hyprland-b1n/main/omarchy/pos-instalacao.sh)
```

Opções: `--flutuante` (sem tiling), `--tiling` (volta ao padrão), `--manter` (não mexe no layout),
`--sem-tema`, `--claude` / `--sem-claude`, `--apps` / `--sem-apps`. Só instala o que falta. Depois, `Super + L` ainda troca o layout só da área de trabalho atual.
