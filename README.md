# Novel Drafting System

A modular, version-controlled system for drafting multiple novels at once using Markdown, Pandoc, and automated builds.

Each book lives in its own folder under `drafts/`. The `book_template` folder is the starter template for new books and is never built directly.

Outputs:
- DOCX
- PDF with clickable TOC and bookmarks
- Optimized PDF
- PDF/A archival PDF

## Project Structure
```text
|-- 00_meta/
|-- build/
|   |-- my-novel/
|-- drafts/
|   |-- book_template/
|   |-- my-novel/
|-- scripts/
|-- templates/
|-- build.ps1
|-- build.sh
```

## Requirements
- Pandoc
- XeLaTeX such as TeX Live or MiKTeX
- Ghostscript for optimized PDF and PDF/A
- PowerShell on Windows
- Bash on macOS/Linux

Check your tools:
```bash
pandoc --version
xelatex --version
gs --version
```

On Windows:
```powershell
gswin64c --version
```

## Create A Book
1. Review `drafts/book_template/` to see the starter layout.
2. Create a new book folder from the template:
   - Windows PowerShell: `./build.ps1 NewBook -Name "My Novel"`
   - Or use the shortcut wrapper: `./scripts/new_book.ps1 -Name "My Novel"`
3. Add your chapter files to `drafts/my-novel/chapters/`.
4. Edit `drafts/my-novel/metadata.yml` with the book title and author details.
5. Write your synopsis in `drafts/my-novel/notes/synopsis.md`.
6. Optionally add `drafts/my-novel/cover.jpg` if you want an image cover.

## Writing Rules
- Keep each novel in its own folder under `drafts/`.
- Chapter files are compiled in filename order, so use `000.md` for an optional prologue, `001.md`, `002.md`, and `998.md` for an optional epilogue.
- You can use Markdown (`.md`) or plain text (`.txt`) files for chapters.
- The build inserts page breaks automatically, so you do not need to copy LaTeX or OpenXML page-break snippets into each chapter.
- Keep `metadata.yml` in the root of each book folder.

## Metadata
Required metadata is minimal:
- `book_title`

Recommended fields:
- `book_title_continuation`
- `sub_title`
- `book_caption`
- `completion_date`
- `author_name`
- `copyright_year`
- `copyright_holder`
- `copyright_statement`

The `copyright_statement` field is prefilled in the book template with the standard all-rights-reserved notice.

If `cover.jpg` exists, it is used for the cover page image. If not, the cover page is generated from the metadata fields above.

## Build The Books
Run the build command from the repo root:
```powershell
./build.ps1
```

On macOS/Linux:
```bash
./build.sh
```

The build scans every folder in `drafts/` except `book_template`, builds each book separately, and writes output to `build/<book-folder>/`.

If a book’s inputs have not changed since the last successful build, that book is skipped automatically.

If you want to create a new book from the same entrypoint, use:
```powershell
./build.ps1 NewBook -Name "My Novel"
```

## Build Outputs
Each book produces:
- `<Book Title>.docx`
- `<Book Title>_full.pdf`
- `<Book Title>_full_optimized.pdf`
- `<Book Title>_full_PDFA.pdf`

## VS Code
Use `Ctrl + Shift + B` to run the default build task from `.vscode/tasks.json`.

## Troubleshooting
- `pandoc` not found: install Pandoc and ensure it is on PATH.
- `xelatex` errors: install the missing LaTeX packages.
- Ghostscript missing: optimized PDF and PDF/A outputs will be skipped.
- Empty build output: confirm there is at least one book folder in `drafts/` with `metadata.yml` and chapter files.
