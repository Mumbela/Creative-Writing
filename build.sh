#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRAFTS_DIR="$ROOT_DIR/drafts"
BUILD_DIR="$ROOT_DIR/build"
TEMPLATES_DIR="$ROOT_DIR/templates"
SCRIPTS_DIR="$ROOT_DIR/scripts"
FRONT_MATTER_DIR="$TEMPLATES_DIR/front_matter"
BACK_MATTER_DIR="$TEMPLATES_DIR/back_matter"

log() {
  printf '%s\n' "$1"
}

warn() {
  printf 'Warning: %s\n' "$1" >&2
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'Required command not found: %s\n' "$1" >&2
    exit 1
  fi
}

safe_name() {
  local value="$1"
  value="${value//\\/_}"
  value="${value//\//_}"
  value="${value//:/_}"
  value="${value//\*/_}"
  value="${value//\?/_}"
  value="${value//\"/_}"
  value="${value//</_}"
  value="${value//>/_}"
  value="${value//|/_}"
  value="$(printf '%s' "$value" | sed -E 's/[[:space:]]+/ /g; s/^ +| +$//g')"
  if [[ -z "$value" ]]; then
    printf 'book'
  else
    printf '%s' "$value"
  fi
}

read_metadata() {
  local path="$1"
  awk -F': *' '
    /^[[:space:]]*#/ { next }
    /^[[:space:]]*$/ { next }
    NF >= 2 {
      key = $1
      sub(/^[[:space:]]+|[[:space:]]+$/, "", key)
      value = substr($0, index($0, $2))
      sub(/^[[:space:]]+|[[:space:]]+$/, "", value)
      gsub(/^"|"$/, "", value)
      gsub(/^'\''|'\''$/, "", value)
      print key "=" value
    }
  ' "$path"
}

metadata_value() {
  local key="$1"
  local path="$2"
  awk -v target="$key" '
    /^[[:space:]]*#/ { next }
    /^[[:space:]]*$/ { next }
    {
      split($0, parts, ":")
      key = parts[1]
      sub(/^[[:space:]]+|[[:space:]]+$/, "", key)
      if (key != target) {
        next
      }
      value = substr($0, index($0, ":") + 1)
      sub(/^[[:space:]]+|[[:space:]]+$/, "", value)
      gsub(/^"|"$/, "", value)
      gsub(/^'\''|'\''$/, "", value)
      print value
      exit
    }
  ' "$path"
}

chapter_files() {
  local book_dir="$1"
  local chapter_dir="$book_dir/chapters"
  if [[ -d "$chapter_dir" ]]; then
    find "$chapter_dir" -maxdepth 1 -type f \( -name '*.md' -o -name '*.txt' \) | sort
  else
    find "$book_dir" -maxdepth 1 -type f \( -name '*.md' -o -name '*.txt' \) \
      ! -name 'metadata.yml' ! -name 'metadata.yaml' ! -name 'cover.jpg' ! -name 'cover.jpeg' ! -name 'cover.png' | sort
  fi
}

make_cover_file() {
  local book_dir="$1"
  local output_dir="$2"
  local title="$3"
  local title_continuation="$4"
  local subtitle="$5"
  local caption="$6"
  local completion_date="$7"
  local author_name="$8"
  local tmp_file
  tmp_file="$(mktemp "$output_dir/cover-XXXXXX.md")"

  {
    printf '```{=latex}\n'
    printf '\\clearpage\n'
    printf '\\thispagestyle{empty}\n'
    printf '```\n\n'
    if [[ -f "$book_dir/cover.jpg" ]]; then
      printf '![%s](cover.jpg)\n\n' "$title"
    fi
    printf '# {{book_title}}\n'
    if [[ -n "$title_continuation" ]]; then printf '## {{book_title_continuation}}\n'; fi
    if [[ -n "$subtitle" ]]; then printf '## {{sub_title}}\n'; fi
    if [[ -n "$caption" ]]; then printf '{{book_caption}}\n'; fi
    if [[ -n "$completion_date" ]]; then printf 'Completed on: {{completion_date}}\n'; fi
    if [[ -n "$author_name" ]]; then printf 'Author: {{author_name}}\n'; fi
    printf '\n```{=latex}\n'
    printf '\\newpage\n'
    printf '```\n'
    printf '```{=openxml}\n'
    printf '<w:p><w:r><w:br w:type="page"/></w:r></w:p>\n'
    printf '```\n'
  } >"$tmp_file"

  printf '%s\n' "$tmp_file"
}

optimize_pdf() {
  local input_pdf="$1"
  local optimized_pdf="$2"
  local pdfa_pdf="$3"

  local gs_cmd=""
  if command -v gswin64c >/dev/null 2>&1; then
    gs_cmd="gswin64c"
  elif command -v gs >/dev/null 2>&1; then
    gs_cmd="gs"
  else
    warn "Ghostscript not found. Skipping optimized PDF and PDF/A outputs."
    return
  fi

  MSYS2_ARG_CONV_EXCL='-dPDFSETTINGS=' "$gs_cmd" -sDEVICE=pdfwrite -dCompatibilityLevel=1.6 -dPDFSETTINGS=/printer -dNOPAUSE -dQUIET -dBATCH -sOutputFile="$optimized_pdf" "$input_pdf"
  "$gs_cmd" -sDEVICE=pdfwrite -dCompatibilityLevel=1.4 -dPDFA=2 -dNOOUTERSAVE -dNOPAUSE -dQUIET -dBATCH -sProcessColorModel=DeviceRGB -sColorConversionStrategy=UseDeviceIndependentColor -sColorConversionStrategyForImages=UseDeviceIndependentColor -sOutputFile="$pdfa_pdf" "$input_pdf"
}

require_cmd pandoc

mkdir -p "$BUILD_DIR"

shopt -s nullglob
book_dirs=("$DRAFTS_DIR"/*/)
shopt -u nullglob

if [[ ${#book_dirs[@]} -eq 0 ]]; then
  warn "No book directories found under '$DRAFTS_DIR'."
  exit 0
fi

built_any=0
for book_dir in "${book_dirs[@]}"; do
  book_name="$(basename "$book_dir")"
  [[ "$book_name" == "book_template" || "$book_name" == .* ]] && continue

  metadata_path=""
  if [[ -f "$book_dir/metadata.yml" ]]; then
    metadata_path="$book_dir/metadata.yml"
  elif [[ -f "$book_dir/metadata.yaml" ]]; then
    metadata_path="$book_dir/metadata.yaml"
  else
    warn "Skipping '$book_name' because metadata.yml is missing."
    continue
  fi

  book_title="$(metadata_value book_title "$metadata_path")"
  if [[ -z "$book_title" ]]; then
    book_title="$book_name"
  fi
  book_title_continuation="$(metadata_value book_title_continuation "$metadata_path")"
  subtitle="$(metadata_value sub_title "$metadata_path")"
  caption="$(metadata_value book_caption "$metadata_path")"
  completion_date="$(metadata_value completion_date "$metadata_path")"
  author_name="$(metadata_value author_name "$metadata_path")"
  output_dir="$BUILD_DIR/$book_name"
  rm -rf "$output_dir"
  mkdir -p "$output_dir"

  chapters=()
  while IFS= read -r chapter; do
    [[ -n "$chapter" ]] && chapters+=("$chapter")
  done < <(chapter_files "$book_dir")

  if [[ ${#chapters[@]} -eq 0 ]]; then
    warn "Skipping '$book_name' because no chapter files were found."
    rm -rf "$output_dir"
    continue
  fi

  cover_file="$(make_cover_file "$book_dir" "$output_dir" "$book_title" "$book_title_continuation" "$subtitle" "$caption" "$completion_date" "$author_name")"

  inputs=(
    "$cover_file"
    "$FRONT_MATTER_DIR/01_copyright.md"
    "$FRONT_MATTER_DIR/02_toc.md"
  )
  inputs+=("${chapters[@]}")
  inputs+=("$BACK_MATTER_DIR/999_endnotes.md")

  safe_title="$(safe_name "$book_title")"
  docx_path="$output_dir/$safe_title.docx"
  pdf_path="$output_dir/${safe_title}_full.pdf"
  optimized_pdf_path="$output_dir/${safe_title}_full_optimized.pdf"
  pdfa_path="$output_dir/${safe_title}_full_PDFA.pdf"

  log "Building '$book_title' -> $output_dir"
  pandoc --from markdown --lua-filter "$SCRIPTS_DIR/replace_vars.lua" --metadata-file "$metadata_path" --resource-path "$book_dir" --output "$docx_path" "${inputs[@]}"
  pandoc --from markdown --lua-filter "$SCRIPTS_DIR/replace_vars.lua" --metadata-file "$metadata_path" --resource-path "$book_dir" --pdf-engine xelatex --output "$pdf_path" "${inputs[@]}"
  optimize_pdf "$pdf_path" "$optimized_pdf_path" "$pdfa_path"

  rm -f "$cover_file"
  built_any=1
done

if [[ "$built_any" -eq 0 ]]; then
  warn "No buildable book directories found under '$DRAFTS_DIR'."
fi
