# Changelog

Todas as mudanças notáveis neste projeto serão documentadas neste arquivo.

O formato é baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/),
e este projeto adere ao [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.1] - 2026-12-09

### Corrigido

- `nvim/.config/nvim/init.vim`: o `colorscheme catppuccin-mocha` quebrava o Neovim ao abrir com `E5113: attempt to call field 'iter' (a nil value)` em `catppuccin/lib/detect_integrations.lua` — a catppuccin 2.x (branch `main`) passou a usar `vim.iter()`, que só existe no Neovim 0.10+, e o Neovim do Zorin é 0.9.5. O plugin agora está fixado na tag `v1.9.0` (última 1.x), então `:PlugInstall`/`:PlugUpdate` continuam funcionando sem reintroduzir o erro

### Alterado

- `VERSION`: atualizado de `1.3.0` para `1.3.1`

## [1.3.0] - 2026-12-09

### Adicionado

- `tmux/.tmux/scripts/sysmon.sh` — medidores de CPU, memória e disco do status line, lendo `/proc/stat`, `/proc/meminfo` e `df` (com fallback para `free` e, em macOS, `top`/`vm_stat`)
- `tmux/.tmux/scripts/validate-tmux.sh` — valida o `~/.tmux.conf` num servidor descartável: parse, versão do tmux, `@plugin`/TPM, caminhos, tema aplicado, módulos de CPU/memória/disco e seus rótulos, terminfo, backend de clipboard e key bindings
- `tmux/.tmux/scripts/clip.sh` — copia para o clipboard escolhendo o backend (wl-copy/xsel/xclip/pbcopy)
- `tmux/.tmux/status/cpu.conf` — módulo catppuccin de CPU baseado no `sysmon.sh`
- `tmux/.tmux/status/ram.conf` — módulo catppuccin de memória (a catppuccin não traz um)
- `tmux/.tmux/status/disk.conf` — módulo catppuccin de espaço em disco (`df` de `@sysmon_disk_path`, padrão `/`)
- rótulos `CPU` / `RAM` / `DISCO` no lugar dos ícones (`@sysmon_*_label`), já que sem eles não dá para saber qual número é qual
- `install.sh`: roda o validador do tmux ao instalar o pacote `tmux` (sem interromper a instalação)
- validador cobre o módulo de disco e os rótulos dos três medidores
- README.md: seções de validação e de copiar do copy-mode

### Corrigido

- `tmux/.tmux.conf`: o módulo `#{E:@catppuccin_status_cpu}` aparecia vazio e com cores quebradas — ele renderiza `#{cpu_percentage}`/`#{cpu_fg_color}`, variáveis que só existem com o plugin `tmux-cpu`, que não está instalado
- `tmux/.tmux.conf`: `status-right` passou a ser montado sem `-F` nos módulos que usam `#()`, pois a expansão no momento do `set` transformava o comando em string vazia
- `tmux/.tmux.conf`: `y` e o fim do arrasto no copy-mode chamavam `xsel`, que não funciona numa sessão Wayland; agora usam o `clip.sh`

### Alterado

- `tmux/.tmux.conf`: status line mostra `aplicação │ CPU │ RAM │ DISCO │ sessão`; valores ficam em `peach` a partir de 60% (80% no disco) e `red` a partir de 85% (90% no disco)
- `tmux/.tmux.conf`: removidos `setw -q -g utf8 on` (opção inexistente no tmux 3.x, ignorada em silêncio) e o `run` do `catppuccin.tmux` (o TPM já carrega o plugin pelos `@plugin`, então era carregado duas vezes)
- `tmux/.tmux.conf`: removida a linha comentada `run '~/.tmux/plugins/tmux-cpu/cpu.tmux'`, que não é mais necessária
- `VERSION`: atualizado de `1.2.0` para `1.3.0`

## [1.2.0] - 2026-07-22

### Adicionado

- `alacritty/.config/alacritty/alacritty.toml` — configuração do Alacritty para Linux com shell `/bin/zsh`
- `alacritty/.config/alacritty/gruvebox_material.toml` — tema Gruvbox Material Dark para Alacritty

### Alterado

- `.gitignore`: adicionado `**/*.backup.*` para ignorar backups do Stow em subpastas
- `VERSION`: atualizado de `1.1.0` para `1.2.0`

### Removido

- `alacritty/.config/alacritty/` — arquivos de backup (`*.backup.*`) gerados pelo install.sh
- `tmux/.tmux/` — diretório vazio sem conteúdo

## [1.1.0] - 2026-07-22

### Adicionado

- `windows/alacritty.toml` — configuração do Alacritty para Windows (cópia da config original)

### Alterado

- `alacritty/.config/alacritty/alacritty.toml` — ajustado para Linux: `import` usa `~/.config/alacritty/`, `working_directory` usa `~`, shell alterado para `/bin/bash`
- `VERSION`: atualizado de `1.0.0` para `1.1.0`

## [1.0.1] - 2026-07-22

### Corrigido

- README.md: estrutura atualizada — removido diretório `tmux/.tmux/` inexistente, adicionado pacote `alacritty/`
- README.md: seção de gerenciamento manual com Stow agora usa `<pacote>` como placeholder e `zsh` como exemplo, com explicação clara de que cada diretório é um pacote
- `.pre-commit-config.yaml`: atualizado `pre-commit-hooks` de `v2.1.0` para `v5.0.0`
- `VERSION`: atualizado de `0.2.0` para `1.0.0`

## [1.0.0] - 2026-07-22

### Adicionado

- Gerenciamento via GNU Stow
- Script `install.sh` para instalação automatizada
- Pacotes Stow: `alacritty/`, `bash/`, `git/`, `nvim/`, `tmux/`, `vim/`
- CHANGELOG.md

### Alterado

- Reorganização completa da estrutura de diretórios para compatibilidade com Stow
- `.bashrc` atualizado com a versão do sistema
- `.tmux.conf` atualizado com a versão do sistema (tema Catppuccin)
- `init.vim` atualizado com a versão do sistema (coc.nvim, Catppuccin)
- `.gitignore` atualizado com regras para backups do Stow e Windows
- README.md atualizado com instruções do Stow

### Removido

- Diretório `linux/` (substituído pelos pacotes `bash/` e `tmux/`)
- Diretório `nvim_vim/` (substituído pelos pacotes `nvim/` e `vim/`)

## [0.2.0] - Anterior

### Estrutura antiga

- Organização por sistema operacional: `linux/`, `windows/`
- Sem gerenciamento via Stow
