# Dotfiles

Meus arquivos de configuração gerenciados com [GNU Stow](https://www.gnu.org/software/stow/).

## Estrutura

```
dotfiles/
├── install.sh              # Script de instalação
├── alacritty/              # Alacritty → ~/.config/alacritty/
│   └── .config/
│       └── alacritty/
│           ├── alacritty.toml
│           └── gruvebox_material.toml
├── bash/                   # Bash → ~/.bashrc
│   └── .bashrc
├── git/                    # Git → ~/.gitconfig
│   ├── .gitconfig
│   └── .gitconfig-github-example
├── nvim/                   # Neovim → ~/.config/nvim/init.vim
│   └── .config/
│       └── nvim/
│           └── init.vim
├── tmux/                   # Tmux → ~/.tmux.conf, ~/.tmux/status/, ~/.tmux/scripts/
│   ├── .tmux.conf
│   └── .tmux/
│       ├── scripts/
│       │   ├── sysmon.sh       # medidores de CPU, memória e disco do status line
│       │   ├── clip.sh         # copiar seleção para o clipboard (Wayland/X11/macOS)
│       │   └── validate-tmux.sh # valida o ~/.tmux.conf e o que ele referencia
│       └── status/
│           ├── cpu.conf        # módulo catppuccin de CPU
│           ├── ram.conf        # módulo catppuccin de memória
│           └── disk.conf       # módulo catppuccin de disco
├── vim/                    # Vim → ~/.vimrc
│   └── .vimrc
├── zsh/                    # Zsh → ~/.zshrc e ~/.p10k.zsh
│   ├── .zshrc
│   └── .p10k.zsh
└── windows/                # Apenas Windows (não gerenciado por stow)
    ├── alacritty.toml
    ├── Microsoft.PowerShell_profile.ps1
    └── settings.json
```

## Como usar

### 1. Instalar o GNU Stow

```bash
# Ubuntu/Debian
sudo apt install stow

# Fedora
sudo dnf install stow

# Arch Linux
sudo pacman -S stow

# openSUSE
sudo zypper install stow
```

### 2. Instalar os dotfiles

```bash
# Instalar todos os pacotes
./install.sh

# Instalar apenas pacotes específicos (ex: zsh, git e alacritty)
./install.sh zsh git alacritty

# Ver ajuda
./install.sh --help
```

O script faz backup automático dos arquivos existentes antes de criar os symlinks.

### 3. Gerenciar manualmente com Stow

Cada diretório na raiz do repositório é um "pacote" Stow. Substitua `<pacote>` pelo nome do diretório desejado (ex: `bash`, `zsh`, `git`, `alacritty`, `tmux`, `vim`, `nvim`).

```bash
# Instalar um pacote (ex: zsh)
stow -d ~/projetos/github/dotfiles -t $HOME zsh

# Remover um pacote
stow -D -d ~/projetos/github/dotfiles -t $HOME zsh

# Atualizar após alterações
stow --restow -d ~/projetos/github/dotfiles -t $HOME zsh
```

## Pós-instalação

Após instalar os dotfiles com Stow, é necessário configurar os gerenciadores de plugins:

### Alacritty

A configuração do Alacritty para Linux é gerenciada pelo Stow. Para instalar apenas o Alacritty:

```bash
# Via script (recomendado)
./install.sh alacritty

# Ou manualmente com Stow
stow --restow -d ~/projetos/github/dotfiles -t $HOME alacritty
```

Isso criará o symlink `~/.config/alacritty/alacritty.toml` apontando para o arquivo no repositório.

> **Nota para Windows**: a configuração do Alacritty para Windows está em `windows/alacritty.toml` e deve ser copiada manualmente para `%APPDATA%\alacritty\alacritty.toml`.

### Tmux - Instalar plugins

O Tmux usa o [TPM (Tmux Plugin Manager)](https://github.com/tmux-plugins/tpm).

```bash
# 1. Instalar o TPM
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# 2. Instalar os plugins (dentro do tmux, pressione)
#    Prefix + I  (Ctrl-b seguido de Shift+i)
```

Os medidores de CPU e memória da barra de status **não** dependem do plugin
`tmux-cpu`: os números vêm de `~/.tmux/scripts/sysmon.sh`, instalado junto com o
pacote `tmux`. O script precisa do bit de execução (o Stow preserva as permissões
do repositório):

```bash
chmod +x ~/.tmux/scripts/sysmon.sh

# Testar os valores sem abrir o tmux
~/.tmux/scripts/sysmon.sh cpu         # ex: 14%
~/.tmux/scripts/sysmon.sh mem         # ex: 52%
~/.tmux/scripts/sysmon.sh disk /      # ex: 75%
```

A barra mostra três medidores, cada um com o nome do recurso no lugar do ícone
(a fonte do terminal pode não ter os glifos do Nerd Font):

```
CPU 14%   RAM 52%   DISCO 75%
```

- CPU: média do intervalo de atualização da barra (`status-interval`)
- memória: `MemTotal - MemAvailable`, então cache de página não conta como uso
- disco: `df` do caminho em `@sysmon_disk_path` (padrão `/`)

Os valores ficam `peach` a partir de 60% (80% no disco) e `red` a partir de 85%
(90% no disco). Tudo é ajustável no `~/.tmux.conf`:

```tmux
set -g @sysmon_cpu_label "CPU"        # rótulo de cada medidor
set -g @sysmon_ram_label "RAM"
set -g @sysmon_disk_label "DISCO"
set -g @sysmon_disk_path "/"          # qualquer caminho ou ponto de montagem
```

Para monitorar um segundo disco, copie `~/.tmux/status/disk.conf` para
`~/.tmux/status/home.conf`, troque `MODULE_NAME="disk"` por `"home"`, ajuste
`@sysmon_disk_path` e acrescente `#{E:@catppuccin_status_home}` ao `status-right`.

### Tmux - Validar a configuração

O pacote `tmux` traz um validador que sobe um servidor tmux descartável (em socket
próprio, sem tocar em sessões abertas) e confere o que o config precisa para
funcionar de fato:

```bash
# pela cópia instalada
~/.tmux/scripts/validate-tmux.sh

# ou direto do repositório
./tmux/.tmux/scripts/validate-tmux.sh
```

Ele verifica: parse do config sem erros, versão do tmux (>= 3.2), TPM e plugins
declarados com `@plugin`, caminhos dos módulos e scripts, se o tema catppuccin
foi realmente aplicado, se os módulos de CPU/memória usam o `sysmon.sh` e devolvem
valor, terminfo do `default-terminal`, backend de clipboard da sessão (Wayland vs
X11) e os key bindings do config. Sai com código 1 se algo falhar — o `install.sh`
roda essa validação ao instalar o pacote `tmux`.

### Tmux - Copiar do copy-mode

`y` (e o fim de um arrasto com o mouse) copiam usando `~/.tmux/scripts/clip.sh`,
que escolhe o backend disponível: `wl-copy` em Wayland, `xsel`/`xclip` em X11,
`pbcopy` no macOS. Antes o bind chamava `xsel` direto, o que não funciona numa
sessão Wayland.

### Zsh - Powerlevel10k

O tema [Powerlevel10k](https://github.com/romkatv/powerlevel10k) é gerenciado pelo Oh My Zsh.

```bash
# 1. Instalar o Oh My Zsh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

# 2. Instalar o Powerlevel10k
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git \
  ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k

# 3. Personalizar o prompt (opcional)
p10k configure
```

### Neovim - vim-plug

O Neovim usa o [vim-plug](https://github.com/junegunn/vim-plug) para gerenciar plugins.

```bash
# 1. Instalar o vim-plug
sh -c 'curl -fLo "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/site/autoload/plug.vim \
  --create-dirs \
  https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim'

# 2. Instalar os plugins (dentro do nvim, execute)
#    :PlugInstall
```

> A catppuccin está fixada na tag `v1.9.0`: a versão 2.x (branch `main`) usa
> `vim.iter()`, que só existe no Neovim 0.10+, enquanto o Neovim do Zorin é
> 0.9.5 — sem o pin, o `colorscheme catppuccin-mocha` quebra o editor com
> `E5113: attempt to call field 'iter'`. Depois de atualizar o Neovim para
> 0.10+, basta remover `'tag': 'v1.9.0'` da linha do `Plug`.

## Requisitos

### Linux

- vim
- neovim
- [vim-plug](https://github.com/junegunn/vim-plug)
- tmux com [TPM](https://github.com/tmux-plugins/tpm)
- git
- GNU Stow
- zsh com [Oh My Zsh](https://ohmyz.sh/)
- [Powerlevel10k](https://github.com/romkatv/powerlevel10k)

### Windows

- PowerShell 7
- Alacritty
- Winget
- [OhMyPosh](https://ohmyposh.dev/)
- Windows Terminal
