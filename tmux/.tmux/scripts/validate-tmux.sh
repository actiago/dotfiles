#!/usr/bin/env bash
#
# validate-tmux.sh - check that ~/.tmux.conf (this dotfiles' tmux package) loads
# cleanly and that everything it references actually exists on this machine.
#
#   validate-tmux.sh            # validates ~/.tmux.conf
#   validate-tmux.sh <file>     # validates another config file
#
# Starts a throw-away tmux server on its own socket, so a running session is
# never touched. Exit code is 0 when nothing failed (warnings are allowed).
#
# Checks: config parses without errors, tmux version supports the directives
# used, plugin/tpm/script paths exist, the catppuccin theme really got applied,
# the cpu/ram modules are built and their commands return values, required
# binaries (awk, clipboard backend) are present, terminfo entry exists, and the
# key bindings from the config are in place.

set -u

config="${1:-$HOME/.tmux.conf}"
socket="tmux-validate-$$"
plugin_dir="$HOME/.tmux/plugins"
ok=0
warn=0
fail=0

if [ -t 1 ]; then
  c_ok=$'\033[32m'; c_warn=$'\033[33m'; c_fail=$'\033[31m'; c_dim=$'\033[2m'; c_off=$'\033[0m'
else
  c_ok=''; c_warn=''; c_fail=''; c_dim=''; c_off=''
fi

pass() { ok=$((ok + 1)); printf '%s  ok  %s%s\n' "$c_ok" "$c_off" "$1"; }
maybe() { warn=$((warn + 1)); printf '%s warn %s %s\n' "$c_warn" "$c_off" "$1"; }
bad() { fail=$((fail + 1)); printf '%s fail %s %s\n' "$c_fail" "$c_off" "$1"; }
note() { printf '%s       %s%s\n' "$c_dim" "$1" "$c_off"; }

cleanup() { tmux -L "$socket" kill-server 2>/dev/null; }
trap cleanup EXIT INT TERM

# --- 1. prerequisites ---------------------------------------------------------

if ! command -v tmux >/dev/null 2>&1; then
  bad "tmux não encontrado no PATH"
  printf '\n%d ok, %d avisos, %d falhas\n' "$ok" "$warn" "$fail"
  exit 1
fi

version="$(tmux -V | awk '{print $2}')"
major="${version%%.*}"
minor="$(printf '%s' "$version" | cut -d. -f2 | tr -dc '0-9')"
if [ "${major:-0}" -gt 3 ] || { [ "${major:-0}" -eq 3 ] && [ "${minor:-0}" -ge 2 ]; }; then
  pass "tmux $version (>= 3.2, necessário para %hidden / #{E:...} / source -F)"
else
  bad "tmux $version: os módulos de status exigem tmux >= 3.2"
fi

if [ ! -r "$config" ]; then
  bad "config não encontrado ou ilegível: $config"
  printf '\n%d ok, %d avisos, %d falhas\n' "$ok" "$warn" "$fail"
  exit 1
fi
pass "config legível: $config -> $(readlink -f "$config")"

# --- 2. o config carrega sem erros -------------------------------------------

startup_err="$(tmux -L "$socket" -f "$config" new-session -d -s validation 'sleep 60' 2>&1)"
if [ -n "$startup_err" ]; then
  bad "o tmux reclamou ao carregar o config:"
  printf '%s\n' "$startup_err" | sed 's/^/         /'
else
  pass "config carregado sem mensagens de erro"
fi

if ! tmux -L "$socket" has-session -t validation 2>/dev/null; then
  bad "o servidor de validação não subiu; as demais checagens não são confiáveis"
fi

# --- 3. caminhos referenciados -------------------------------------------------

check_file() { # <path> <label> <executável?>
  if [ ! -e "$1" ]; then
    bad "$2: não existe ($1)"
  elif [ "${3:-}" = "x" ] && [ ! -x "$1" ]; then
    bad "$2: sem permissão de execução ($1)"
  else
    pass "$2: $1"
  fi
}

check_file "$plugin_dir/tpm/tpm" "TPM"
check_file "$plugin_dir/tmux/catppuccin.tmux" "catppuccin (script de entrada)" x
check_file "$plugin_dir/tmux/utils/status_module.conf" "catppuccin (builder de módulos)"
check_file "$HOME/.tmux/status/cpu.conf" "módulo de CPU"
check_file "$HOME/.tmux/status/ram.conf" "módulo de memória"
check_file "$HOME/.tmux/status/disk.conf" "módulo de disco"
check_file "$HOME/.tmux/scripts/sysmon.sh" "medidores (sysmon.sh)" x
check_file "$HOME/.tmux/scripts/clip.sh" "clipboard (clip.sh)" x

# plugins declarados com @plugin vs. diretórios instalados
# plugins declarados com @plugin vs. diretórios instalados
# (lidos do arquivo, como o próprio TPM faz: `show-options` guarda só o último)
plugins="$(grep -E '^[[:space:]]*set(-option)? +-g +@plugin' "$config" 2>/dev/null |
  awk '{ gsub(/['"'"'"]/, ""); print $4 }')"
if [ -z "$plugins" ]; then
  maybe "nenhum @plugin declarado no config"
else
  for plugin in $plugins; do
    name="${plugin##*/}"
    name="${name%%#*}"
    dir="$plugin_dir/$name"
    if [ -d "$dir" ]; then
      pass "@plugin $plugin -> $dir"
    else
      bad "@plugin $plugin não está instalado (rode prefix + I dentro do tmux)"
    fi
  done
fi

# --- 4. tema e módulos realmente aplicados ------------------------------------

opt_is_set() { [ -n "$(tmux -L "$socket" show-options -gqv "$1" 2>/dev/null)" ]; }

for opt in @thm_bg @catppuccin_status_left_separator @catppuccin_status_application; do
  if opt_is_set "$opt"; then
    pass "catppuccin aplicado: $opt"
  else
    bad "catppuccin não aplicado ($opt vazio): o plugin não foi carregado"
  fi
done

for module in cpu ram disk; do
  frame="$(tmux -L "$socket" show-options -gqv "@catppuccin_status_$module" 2>/dev/null)"
  text="$(tmux -L "$socket" show-options -gqv "@catppuccin_${module}_text" 2>/dev/null)"
  case "$text" in
  *sysmon.sh*) pass "módulo $module usa sysmon.sh" ;;
  '') bad "módulo $module não definido (@catppuccin_${module}_text vazio)" ;;
  *) maybe "módulo $module existe mas não usa sysmon.sh: $text" ;;
  esac
  case "$frame" in
  *cpu_fg_color*|*ram_fg_color*|*disk_fg_color*)
    bad "módulo $module ainda referencia #{...fg_color} (dependência do plugin tmux-cpu)"
    ;;
  ''|*sysmon*|*'@thm_'*)
    if [ -n "$frame" ]; then pass "moldura do módulo $module construída pelo catppuccin"; fi
    ;;
  esac

  # rótulo: sem ele os números não se distinguem entre si
  label="$(tmux -L "$socket" show-options -gqv "@sysmon_${module}_label" 2>/dev/null)"
  if [ -n "$label" ]; then
    pass "rótulo do módulo $module: '$label'"
  else
    maybe "módulo $module sem rótulo (@sysmon_${module}_label vazio): só o ícone identifica o recurso"
  fi
done

right="$(tmux -L "$socket" show-options -gqv status-right 2>/dev/null)"
for want in cpu ram disk session; do
  case "$right" in
  *"@catppuccin_status_$want"*) pass "status-right inclui $want" ;;
  *) bad "status-right não inclui o módulo $want" ;;
  esac
done
case "$right" in
*'#('*) maybe "status-right guarda comandos #() (esperado com sysmon.sh)" ;;
esac

# --- 5. os comandos dos medidores respondem -----------------------------------

disk_path="$(tmux -L "$socket" show-options -gqv @sysmon_disk_path 2>/dev/null)"
disk_path="${disk_path:-/}"
if [ -x "$HOME/.tmux/scripts/sysmon.sh" ]; then
  for meter in cpu mem; do
    value="$("$HOME/.tmux/scripts/sysmon.sh" "$meter" 2>&1)"
    case "$value" in
    *%*) pass "sysmon.sh $meter -> $value" ;;
    *) bad "sysmon.sh $meter não devolveu percentual: [$value]" ;;
    esac
  done
  value="$("$HOME/.tmux/scripts/sysmon.sh" disk "$disk_path" 2>&1)"
  case "$value" in
  *%*) pass "sysmon.sh disk $disk_path -> $value" ;;
  *) bad "sysmon.sh disk $disk_path não devolveu percentual: [$value]" ;;
  esac
fi

# --- 6. ambiente: binários e terminfo -----------------------------------------

for bin in awk sed; do
  if command -v "$bin" >/dev/null 2>&1; then pass "$bin disponível"; else bad "$bin não encontrado"; fi
done

terminal="$(tmux -L "$socket" show-options -gqv default-terminal 2>/dev/null)"
terminal="${terminal:-screen-256color}"
if infocmp "$terminal" >/dev/null 2>&1; then
  pass "terminfo de default-terminal ($terminal) presente"
else
  bad "entrada terminfo '$terminal' ausente: instale ncurses-term"
fi

clip_ok=""
for bin in wl-copy xsel xclip pbcopy; do
  command -v "$bin" >/dev/null 2>&1 && clip_ok="${clip_ok:+$clip_ok, }$bin"
done
if [ -n "$clip_ok" ]; then
  pass "backends de clipboard: $clip_ok"
else
  bad "nenhum backend de clipboard (wl-copy/xsel/xclip/pbcopy): copiar do tmux não funciona"
fi
case "${XDG_SESSION_TYPE:-}" in
wayland)
  if command -v wl-copy >/dev/null 2>&1; then
    pass "sessão Wayland com wl-copy (preferido pelo clip.sh)"
  else
    maybe "sessão Wayland sem wl-copy: o clip.sh vai cair para xsel via XWayland"
  fi
  ;;
esac

# --- 7. key bindings ----------------------------------------------------------

keys="$(tmux -L "$socket" list-keys 2>/dev/null)"
check_bind() { # <padrão grep -E> <descrição>
  if printf '%s\n' "$keys" | grep -Eq "$1"; then pass "binding: $2"; else bad "binding ausente: $2"; fi
}
prefix='^bind-key[[:space:]]+(-T[[:space:]]+prefix[[:space:]]+)?'
check_bind "${prefix}r[[:space:]]+source-file" "prefix + r recarrega o config"
check_bind "${prefix}c[[:space:]]+new-window" "prefix + c nova janela"
check_bind "${prefix}h[[:space:]]+select-pane -L" "prefix + h/j/k/l navega painéis"
check_bind "${prefix}"'\\\\[[:space:]]+split-window -h' "prefix + \\ divide na horizontal"
check_bind "${prefix}-[[:space:]]+split-window -v" "prefix + - divide na vertical"
check_bind 'copy-mode-vi[[:space:]]+y[[:space:]].*clip\.sh' "y no copy-mode copia com clip.sh"
check_bind 'copy-mode-vi[[:space:]]+MouseDragEnd1Pane[[:space:]].*clip\.sh' "fim do arrasto copia com clip.sh"

# --- resumo -------------------------------------------------------------------

printf '\n%s%d ok%s, %s%d avisos%s, %s%d falhas%s\n' \
  "$c_ok" "$ok" "$c_off" "$c_warn" "$warn" "$c_off" "$c_fail" "$fail" "$c_off"

if [ "$fail" -gt 0 ]; then
  note "corrija as falhas acima; recarregue o tmux com prefix + r"
  exit 1
fi
exit 0
