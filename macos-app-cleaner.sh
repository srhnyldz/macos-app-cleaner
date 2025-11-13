#!/usr/bin/env bash

# macOS Application Cleaner - Interactive, Colorful, EN/TR

set -euo pipefail

# ---------- Colors ----------
RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"
RED="\033[31m"
GREEN="\033[32m"
YELLOW="\033[33m"
BLUE="\033[34m"
MAGENTA="\033[35m"
CYAN="\033[36m"

LANG_UI="en"

# ---------- Localization ----------
t() {
  local key="$1"
  case "${LANG_UI}:${key}" in
    en:welcome) echo "macOS Application Cleaner";;
    tr:welcome) echo "macOS Uygulama Temizleyici";;

    en:subtitle) echo "Select applications to remove and clean their leftovers";;
    tr:subtitle) echo "Uygulamaları ve geride bıraktıkları izleri temizlemek için seç";;

    en:scanning_apps) echo "Scanning installed applications...";;
    tr:scanning_apps) echo "Yüklü uygulamalar taranıyor...";;

    en:no_apps_found) echo "No applications found in /Applications or ~/Applications.";;
    tr:no_apps_found) echo "/Applications veya ~/Applications içinde uygulama bulunamadı.";;
    
    en:app_list_title) echo "Installed Applications";;
    tr:app_list_title) echo "Yüklü Uygulamalar";;

    en:enter_selection) echo "Enter app numbers to clean (comma-separated, e.g. 1,3,7)";;
    tr:enter_selection) echo "Temizlenecek uygulama numaralarını gir (virgülle ayır, örn: 1,3,7)";;

    en:enter_selection_hint) echo "Or type 'r' to refresh list, 'lang' to change language, 'q' to quit";;
    tr:enter_selection_hint) echo "Veya 'r' ile listeyi yenile, 'lang' ile dili değiştir, 'q' ile çık";;

    en:invalid_selection) echo "Invalid selection. Please enter valid numbers separated by commas.";;
    tr:invalid_selection) echo "Geçersiz seçim. Lütfen virgülle ayrılmış geçerli numaralar gir.";;

    en:cleaning_for) echo "Cleaning traces for";;
    tr:cleaning_for) echo "İzler temizleniyor";;

    en:searching_traces) echo "Searching for related files and folders...";;
    tr:searching_traces) echo "İlgili dosya ve klasörler aranıyor...";;

    en:no_traces_found) echo "No extra traces found. Only the .app bundle will be removed.";;
    tr:no_traces_found) echo "Ek iz bulunamadı. Sadece .app paketi silinecek.";;

    en:traces_found) echo "The following paths seem related to this app:";;
    tr:traces_found) echo "Bu uygulamayla ilişkili görünen yollar:";;

    en:confirm_delete_all) echo "Do you want to delete ALL of these paths? (y/N)";;
    tr:confirm_delete_all) echo "Bu yolların TAMAMINI silmek istiyor musun? (y/N)";;

    en:deleting) echo "Deleting";;
    tr:deleting) echo "Siliniyor";;

    en:done_app) echo "Cleaning finished for";;
    tr:done_app) echo "Temizleme tamamlandı";;

    en:all_done) echo "All selected applications have been processed.";;
    tr:all_done) echo "Seçilen tüm uygulamalar işlendi.";;

    en:goodbye) echo "Goodbye!";;
    tr:goodbye) echo "Güle güle!";;

    en:lang_prompt) echo "Select language: 1) English  2) Turkish";;
    tr:lang_prompt) echo "Dil seç: 1) İngilizce  2) Türkçe";;

    en:lang_changed) echo "Language changed.";;
    tr:lang_changed) echo "Dil değiştirildi.";;

    en:using_lang) echo "Using language";;
    tr:using_lang) echo "Kullanılan dil";;

    en:confirm_root_warning) echo "WARNING: Some paths are under /Library or /Applications and will be removed with sudo.";;
    tr:confirm_root_warning) echo "UYARI: Bazı yollar /Library veya /Applications altında ve sudo ile silinecek.";;

    en:press_enter_continue) echo "Press Enter to continue...";;
    tr:press_enter_continue) echo "Devam etmek için Enter'a bas...";;

    en:help_text) echo "Usage: $0 [--lang=en|tr] or simply: $0 en / $0 tr";;
    tr:help_text) echo "Kullanım: $0 [--lang=en|tr] veya sadece: $0 en / $0 tr";;

    *)
      # fallback English
      case "${key}" in
        welcome) echo "macOS Application Cleaner";;
        *) echo "${key}";;
      esac
      ;;
  esac
}

pause() {
  printf "%b%s%b" "${DIM}" "$(t press_enter_continue)" "${RESET}"
  read -r _
}

# ---------- Language from args ----------
set_lang_from_arg() {
  if [ "$#" -gt 0 ]; then
    case "$1" in
      en|EN) LANG_UI="en";;
      tr|TR) LANG_UI="tr";;
      --lang=*|-l=*)
        local val="${1#*=}"
        [ "$val" = "tr" ] && LANG_UI="tr" || LANG_UI="en"
        ;;
      --lang|-l)
        if [ "$#" -ge 2 ]; then
          [ "$2" = "tr" ] && LANG_UI="tr" || LANG_UI="en"
        fi
        ;;
      -h|--help)
        t help_text
        exit 0
        ;;
    esac
  fi
}

change_language_interactive() {
  echo
  printf "%b%s%b\n" "${BOLD}${CYAN}" "$(t lang_prompt)" "${RESET}"
  printf "  1) English\n"
  printf "  2) Türkçe\n"
  printf " > "
  read -r choice
  case "$choice" in
    1) LANG_UI="en";;
    2) LANG_UI="tr";;
    *) ;;
  esac
  printf "%b%s: %s%b\n" "${GREEN}" "$(t lang_changed)" "$(t using_lang)" "${RESET}"
  echo
}

# ---------- Application scanning ----------
list_applications() {
  local raw_paths=()
  local app

  printf "%b%s%b\n" "${DIM}" "$(t scanning_apps)" "${RESET}"

  # Collect .app bundles from /Applications and ~/Applications
  while IFS= read -r -d '' app; do
    raw_paths+=("$app")
  done < <(find "/Applications" "$HOME/Applications" -maxdepth 1 -iname "*.app" -print0 2>/dev/null || true)

  if [ "${#raw_paths[@]}" -eq 0 ]; then
    printf "%b%s%b\n" "${RED}" "$(t no_apps_found)" "${RESET}"
    exit 0
  fi

  # Sort case-insensitive
  local sorted
  IFS=$'\n' sorted=($(printf '%s\n' "${raw_paths[@]}" | sort -f)); unset IFS
  raw_paths=("${sorted[@]}")

  APP_NAMES=()
  APP_PATHS=()

  local p base
  for p in "${raw_paths[@]}"; do
    base="${p##*/}"
    base="${base%.app}"
    APP_NAMES+=("$base")
    APP_PATHS+=("$p")
  done
}

draw_app_list() {
  local title
  title="$(t app_list_title)"

  echo
  printf "%b┌──────────────────────────────────────────────┐%b\n" "${MAGENTA}" "${RESET}"
  printf "%b│ %-44s │%b\n" "${MAGENTA}" "$title" "${RESET}"
  printf "%b├─────┬───────────────────────────────────────┤%b\n" "${MAGENTA}" "${RESET}"

  local i name
  for i in "${!APP_NAMES[@]}"; do
    name="${APP_NAMES[$i]}"
    printf "%b│%b %3d %b│ %-37s %b│%b\n" \
      "${MAGENTA}" "${CYAN}" $((i+1)) "${MAGENTA}" "$name" "${MAGENTA}" "${RESET}"
  done

  printf "%b└─────┴───────────────────────────────────────┘%b\n" "${MAGENTA}" "${RESET}"
  echo
  printf "%b- %s%b\n" "${YELLOW}" "$(t enter_selection)" "${RESET}"
  printf "%b- %s%b\n" "${DIM}" "$(t enter_selection_hint)" "${RESET}"
  printf " > "
}

# ---------- Cleaning logic ----------
search_traces_for_app() {
  local app_name="$1"
  local app_path="$2"

  TRACE_CANDIDATES=()
  TRACE_CANDIDATES+=("$app_path")

  local keys=()
  keys+=("$app_name")
  # second key: dot-joined
  local key2
  key2="$(echo "$app_name" | tr ' ' '.' )"
  keys+=("$key2")

  local base_dirs=(
    "/Applications"
    "/Applications/Utilities"
    "$HOME/Applications"
    "$HOME/Library/Application Support"
    "$HOME/Library/Preferences"
    "$HOME/Library/Caches"
    "$HOME/Library/Logs"
    "$HOME/Library/Saved Application State"
    "$HOME/Library/Containers"
    "$HOME/Library/Group Containers"
    "$HOME/Library/Application Scripts"
    "/Library/Application Support"
    "/Library/Preferences"
    "/Library/Caches"
    "/Library/LaunchAgents"
    "/Library/LaunchDaemons"
  )

  printf "%b%s%b\n" "${DIM}" "$(t searching_traces)" "${RESET}"

  local dir key path
  for dir in "${base_dirs[@]}"; do
    [ -d "$dir" ] || continue
    for key in "${keys[@]}"; do
      [ -n "$key" ] || continue
      while IFS= read -r -d '' path; do
        TRACE_CANDIDATES+=("$path")
      done < <(find "$dir" -maxdepth 6 -iname "*${key}*" -print0 2>/dev/null || true)
    done
  done

  # Deduplicate
  local uniq
  IFS=$'\n' uniq=($(printf '%s\n' "${TRACE_CANDIDATES[@]}" | sort -u)); unset IFS
  TRACE_CANDIDATES=("${uniq[@]}")
}

confirm_and_delete_traces() {
  local app_name="$1"

  if [ "${#TRACE_CANDIDATES[@]}" -eq 1 ]; then
    printf "%b%s%b\n" "${YELLOW}" "$(t no_traces_found)" "${RESET}"
  else
    echo
    printf "%b%s%b\n" "${BOLD}" "$(t traces_found)" "${RESET}"
    local p
    for p in "${TRACE_CANDIDATES[@]}"; do
      printf " - %s\n" "$p"
    done
  fi

  echo
  printf "%b%s%b\n" "${RED}" "$(t confirm_root_warning)" "${RESET}"
  printf "%b%s%b " "${YELLOW}" "$(t confirm_delete_all)" "${RESET}"
  read -r confirm
  case "$confirm" in
    y|Y|yes|YES)
      ;;
    *)
      return 0
      ;;
  esac

  echo
  local target
  for target in "${TRACE_CANDIDATES[@]}"; do
    if [ -e "$target" ]; then
      printf "%b%s:%b %s\n" "${RED}" "$(t deleting)" "${RESET}" "$target"
      if [[ "$target" == /Library/* || "$target" == /Applications/* ]]; then
        sudo rm -rf -- "$target"
      else
        rm -rf -- "$target"
      fi
    fi
  done
}

# ---------- Main flow ----------
main_loop() {
  while true; do
    list_applications
    clear
    printf "%b=== %s ===%b\n" "${BOLD}${GREEN}" "$(t welcome)" "${RESET}"
    printf "%b%s%b\n\n" "${DIM}" "$(t subtitle)" "${RESET}"
    printf "%b%s: %s%b\n" "${BLUE}" "$(t using_lang)" "${RESET}" "$LANG_UI"
    draw_app_list

    local selection
    read -r selection

    case "$selection" in
      q|Q)
        printf "%b%s%b\n" "${GREEN}" "$(t goodbye)" "${RESET}"
        exit 0
        ;;
      r|R)
        continue
        ;;
      lang|LANG|Lang)
        change_language_interactive
        continue
        ;;
    esac

    # Normalize and split by comma
    selection="${selection// /}"   # remove spaces
    [ -z "$selection" ] && continue
    local parts=()
    IFS=',' read -r -a parts <<< "$selection"; unset IFS

    local idx real_index
    local valid_indices=()

    for idx in "${parts[@]}"; do
      if ! echo "$idx" | grep -Eq '^[0-9]+$'; then
        printf "%b%s%b\n" "${RED}" "$(t invalid_selection)" "${RESET}"
        pause
        continue 2
      fi
      real_index=$((idx-1))
      if [ "$real_index" -lt 0 ] || [ "$real_index" -ge "${#APP_NAMES[@]}" ]; then
        printf "%b%s%b\n" "${RED}" "$(t invalid_selection)" "${RESET}"
        pause
        continue 2
      fi
      valid_indices+=("$real_index")
    done

    # Remove duplicates in valid_indices
    if [ "${#valid_indices[@]}" -eq 0 ]; then
      continue
    fi
    local uniq
    IFS=$'\n' uniq=($(printf '%s\n' "${valid_indices[@]}" | sort -u)); unset IFS
    valid_indices=("${uniq[@]}")

    # Process each selected app
    local i app_name app_path
    for i in "${valid_indices[@]}"; do
      app_name="${APP_NAMES[$i]}"
      app_path="${APP_PATHS[$i]}"

      echo
      printf "%b%s %s%b\n" "${BOLD}${CYAN}" "$(t cleaning_for)" "$app_name" "${RESET}"
      search_traces_for_app "$app_name" "$app_path"
      confirm_and_delete_traces "$app_name"
      printf "%b%s %s%b\n" "${GREEN}" "$(t done_app)" "$app_name" "${RESET}"
      echo
    done

    printf "%b%s%b\n" "${BOLD}${GREEN}" "$(t all_done)" "${RESET}"
    pause
  done
}

# ---------- Entry ----------
set_lang_from_arg "$@"
main_loop
