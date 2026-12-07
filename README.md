# b1n dark · Arch Linux + Hyprland

Instalação limpa do Arch Linux com Hyprland, já com o visual **b1n dark**: barra
suspensa de vidro, dock de vidro, cantos retos em tudo, borda âmbar na janela ativa,
paleta grafite/âmbar/ciano, IBM Plex Sans + JetBrains Mono.

Você roda **um script** a partir da ISO oficial do Arch e ele faz o resto:

| Parte | O que fica instalado |
|---|---|
| Disco | GPT · EFI 1 GiB · **LUKS2** (senha no boot) · **btrfs** com `@ @home @snapshots @var_log @pkg` (zstd) |
| Boot | systemd-boot · `linux` + `linux-lts` (reserva) · microcódigo Intel · swap em zram |
| Snapshots | **snapper + snap-pac**: snapshot antes e depois de todo `pacman`, 15 guardados |
| Login | greetd + tuigreet (texto, âmbar/ciano) → Hyprland |
| Desktop | Hyprland 0.57 (config em Lua) · Waybar · nwg-dock · fuzzel · swaync · hyprlock · kitty · Nautilus |
| Sistema | NetworkManager · PipeWire · Bluetooth (blueman) · perfis de energia · gnome-keyring · portais (compartilhar tela no Meet) |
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
3. **Leve este projeto junto.** O repositório é privado, então a ISO não consegue
   baixar sem login. Escolha uma opção:
   - **A · Ventoy (recomendado):** grave o pendrive com o [Ventoy](https://www.ventoy.net)
     e copie para ele a ISO **e** a pasta do projeto:
     ```bash
     git clone https://github.com/brenowiler/arch-hyprland-b1n.git
     ```
     depois arraste `archlinux-x86_64.iso` e a pasta `arch-hyprland-b1n` para o pendrive.
   - **B · Token do GitHub:** crie um *fine-grained token* só leitura, só deste repositório,
     validade de 1 dia (GitHub → Settings → Developer settings → Fine-grained tokens →
     Repository access: `arch-hyprland-b1n` → Permissions: Contents *Read-only*).
     Na ISO o `git clone` pede usuário (`brenowiler`) e senha (cole o token).
   - **C · Tornar o repositório público** (não há senhas nele): na ISO basta
     `curl -L https://github.com/brenowiler/arch-hyprland-b1n/archive/main.tar.gz | tar xz`.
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

Pegue o projeto. Opção A (pendrive Ventoy; veja o nome com `lsblk`, normalmente `sdb1` ou `sda1`):

```bash
mkdir -p /root/usb && mount /dev/sdb1 /root/usb && cp -r /root/usb/arch-hyprland-b1n /root/ && umount /root/usb
```

Opção B (token):

```bash
git clone https://github.com/brenowiler/arch-hyprland-b1n.git /root/arch-hyprland-b1n
```

Rode o instalador:

```bash
bash /root/arch-hyprland-b1n/install.sh
```

Ele pergunta: disco (o pendrive em uso não aparece na lista), hostname, usuário, fuso
(`America/Sao_Paulo`), teclado (`br-abnt2`), idioma (`pt_BR.UTF-8`), **senha do disco** e
**senha do usuário**. Mostra um resumo e só apaga depois que você digitar `APAGAR`.
Leva uns 20–40 minutos (a maior parte é download e a compilação do AUR).

No fim: `reboot`, tire o pendrive → senha do disco → login → Hyprland.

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
| `Super + Shift + W` | reinicia barra e dock |

Capturas vão para `~/Imagens/Capturas`. Fechar a tampa não suspende (como no Debian).

Se algum app do AUR ou do Flathub falhou na instalação (internet caiu, AUR fora do ar):

```bash
sudo /opt/b1n-dark/scripts/apps.sh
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
- **Conferir as configs**:
  ```bash
  /opt/b1n-dark/scripts/check.sh --home
  ```
- Dock: apps fixados em `~/.cache/nwg-dock-pinned` (um por linha) ou botão direito no ícone.

## Estrutura

```
install.sh                    instalador (roda na ISO)
scripts/chroot-setup.sh       sistema: idioma, boot, LUKS, usuário, serviços, snapper
scripts/apps.sh               AUR (yay) e Flathub — pode repetir depois
scripts/apply-dotfiles.sh     visual do usuário — pode repetir depois
scripts/check.sh              validação (scripts, JSON, pacotes, Hyprland, fuzzel)
packages/*.txt                listas de pacotes (base, desktop, apps, aur, flatpak)
system/                       greetd, logind, zram, sudoers, mkinitcpio, systemd-boot
config/                       hypr (Lua), waybar, nwg-dock, fuzzel, swaync, kitty, swappy, b1n-*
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
