param(
  [Parameter(Position = 0)]
  [ValidateSet('Build', 'NewBook')]
  [string]$Command = 'Build',

  [Parameter(Position = 1)]
  [string]$Name,

  [switch]$Clean
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$DraftsDir = Join-Path $Root 'drafts'
$BuildDir = Join-Path $Root 'build'
$TemplatesDir = Join-Path $Root 'templates'
$ScriptsDir = Join-Path $Root 'scripts'
$FrontMatterDir = Join-Path $TemplatesDir 'front_matter'
$BackMatterDir = Join-Path $TemplatesDir 'back_matter'

function Write-Info {
  param([string]$Message)
  Write-Host $Message
}

function Assert-Command {
  param([string]$Name)
  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    throw "Required command not found: $Name"
  }
}

function Get-SafeFileName {
  param([string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) {
    return 'book'
  }

  $invalid = [IO.Path]::GetInvalidFileNameChars()
  foreach ($char in $invalid) {
    $Name = $Name.Replace($char, '_')
  }

  $Name = $Name.Trim()
  if ([string]::IsNullOrWhiteSpace($Name)) {
    return 'book'
  }

  return ($Name -replace '\s+', ' ')
}

function Read-MetadataFile {
  param([string]$Path)

  $meta = @{}
  if (-not (Test-Path -LiteralPath $Path)) {
    return $meta
  }

  foreach ($line in Get-Content -LiteralPath $Path) {
    $trimmed = $line.Trim()
    if (-not $trimmed -or $trimmed.StartsWith('#')) {
      continue
    }

    $separator = $line.IndexOf(':')
    if ($separator -lt 1) {
      continue
    }

    $key = $line.Substring(0, $separator).Trim()
    $value = $line.Substring($separator + 1).Trim()

    if ($value.Length -ge 2) {
      $first = $value[0]
      $last = $value[$value.Length - 1]
      if (($first -eq '"' -and $last -eq '"') -or ($first -eq "'" -and $last -eq "'")) {
        $value = $value.Substring(1, $value.Length - 2)
      }
    }

    if ($key) {
      $meta[$key] = $value
    }
  }

  return $meta
}

function Get-BookDirectories {
  if (-not (Test-Path -LiteralPath $DraftsDir)) {
    return @()
  }

  return Get-ChildItem -LiteralPath $DraftsDir -Directory |
    Where-Object { $_.Name -ne 'book_template' -and -not $_.Name.StartsWith('.') } |
    Sort-Object Name
}

function Get-ChapterFiles {
  param([string]$BookDir)

  $chapterDir = Join-Path $BookDir 'chapters'
  if (Test-Path -LiteralPath $chapterDir) {
    return Get-ChildItem -LiteralPath $chapterDir -File |
      Where-Object { $_.Extension -in '.md', '.txt' } |
      Sort-Object Name
  }

  return Get-ChildItem -LiteralPath $BookDir -File |
    Where-Object {
      $_.Extension -in '.md', '.txt' -and
      $_.Name -notin @('metadata.yml', 'metadata.yaml', 'cover.jpg', 'cover.jpeg', 'cover.png')
    } |
    Sort-Object Name
}

function Get-BookInputs {
  param([string]$BookDir)

  $inputs = @()

  $metadataPath = @(
    (Join-Path $BookDir 'metadata.yml'),
    (Join-Path $BookDir 'metadata.yaml')
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

  if ($metadataPath) {
    $inputs += $metadataPath
  }

  $coverPath = Join-Path $BookDir 'cover.jpg'
  if (Test-Path -LiteralPath $coverPath) {
    $inputs += $coverPath
  }

  $chapterFiles = Get-ChapterFiles $BookDir
  $inputs += $chapterFiles.FullName

  $inputs += (Join-Path $FrontMatterDir '00_cover.md')
  $inputs += (Join-Path $FrontMatterDir '01_copyright.md')
  $inputs += (Join-Path $FrontMatterDir '02_toc.md')
  $inputs += (Join-Path $BackMatterDir '999_endnotes.md')
  $inputs += (Join-Path $ScriptsDir 'replace_vars.lua')

  return $inputs | Where-Object { $_ } | Sort-Object -Unique
}

function Get-FileSignature {
  param([string]$Path)

  $relative = $Path.Replace($Root + [IO.Path]::DirectorySeparatorChar, '')
  if ($relative -eq $Path) {
    $relative = $Path.Replace($Root + '/', '')
  }
  $relative = $relative.Replace([IO.Path]::DirectorySeparatorChar, '/')
  $relative = $relative.TrimStart('/')
  $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
  return "$relative|$hash"
}

function Get-BookSignature {
  param([string]$BookDir)

  $inputs = Get-BookInputs $BookDir
  if (-not $inputs -or $inputs.Count -eq 0) {
    return ''
  }

  $signatureLines = foreach ($input in $inputs) {
    if (Test-Path -LiteralPath $input) {
      Get-FileSignature $input
    }
  }

  return ($signatureLines -join [Environment]::NewLine)
}

function Get-SignaturePath {
  param([string]$OutputDir)
  return (Join-Path $OutputDir '.build.signature')
}

function Test-BookNeedsBuild {
  param(
    [string]$BookDir,
    [string[]]$OutputFiles
  )

  $missingOutput = $false
  $outputTimes = @()
  foreach ($outputFile in $OutputFiles) {
    if (-not (Test-Path -LiteralPath $outputFile)) {
      $missingOutput = $true
      break
    }
    $outputTimes += (Get-Item -LiteralPath $outputFile).LastWriteTimeUtc
  }

  if ($missingOutput) {
    return $true
  }

  $inputs = Get-BookInputs $BookDir
  if (-not $inputs -or $inputs.Count -eq 0) {
    return $true
  }

  $latestInput = ($inputs | ForEach-Object { (Get-Item -LiteralPath $_).LastWriteTimeUtc } | Measure-Object -Maximum).Maximum
  $oldestOutput = ($outputTimes | Measure-Object -Minimum).Minimum
  return ($latestInput -gt $oldestOutput)
}

function New-Book {
  param([string]$BookName)

  if ([string]::IsNullOrWhiteSpace($BookName)) {
    throw 'Please provide a book name with -Name.'
  }

  $templateBookDir = Join-Path $DraftsDir 'book_template'
  if (-not (Test-Path -LiteralPath $templateBookDir)) {
    throw "Template directory not found: $templateBookDir"
  }

  $targetBookDir = Join-Path $DraftsDir $BookName
  if (Test-Path -LiteralPath $targetBookDir) {
    throw "Target directory already exists: $targetBookDir"
  }

  Copy-Item -LiteralPath $templateBookDir -Destination $targetBookDir -Recurse

  $metadataPath = Join-Path $targetBookDir 'metadata.yml'
  if (Test-Path -LiteralPath $metadataPath) {
    $metadataText = Get-Content -LiteralPath $metadataPath -Raw
    $metadataText = $metadataText.Replace('Book Title', $BookName)
    $statement = 'All rights reserved. No part of this publication may be reproduced, distributed, or transmitted in any form or by any means, including photocopying, recording, or other electronic or mechanical methods, without the prior written permission of the publisher, except in the case of brief quotations embodied in critical reviews and certain other noncommercial uses permitted by copyright law.'
    $metadataText = [regex]::Replace(
      $metadataText,
      '(?m)^copyright_statement:\s*".*"$',
      'copyright_statement: "' + $statement + '"'
    )
    Set-Content -LiteralPath $metadataPath -Value $metadataText -Encoding utf8
  }

  Write-Host "Created new book at $targetBookDir"
}

function New-CoverMarkdown {
  param(
    [hashtable]$Metadata,
    [string]$BookDir,
    [string]$OutputDir
  )

  $coverPath = Join-Path $BookDir 'cover.jpg'
  $title = if ($Metadata.book_title) { $Metadata.book_title } else { Split-Path -Leaf $BookDir }
  $titleContinuation = if ($Metadata.book_title_continuation) { $Metadata.book_title_continuation } else { '' }
  $subtitle = if ($Metadata.sub_title) { $Metadata.sub_title } else { '' }
  $caption = if ($Metadata.book_caption) { $Metadata.book_caption } else { '' }
  $completionDate = if ($Metadata.completion_date) { $Metadata.completion_date } else { '' }
  $authorName = if ($Metadata.author_name) { $Metadata.author_name } else { '' }

  $tmp = Join-Path $OutputDir ("cover-{0}.md" -f ([Guid]::NewGuid().ToString('N')))

  $contentLines = @(
    '```{=latex}',
    '\clearpage',
    '\thispagestyle{empty}',
    '```',
    ''
  )

  if (Test-Path -LiteralPath $coverPath) {
    $coverAlt = if ($Metadata.book_title) { $Metadata.book_title } else { Split-Path -Leaf $BookDir }
    $contentLines += "![$coverAlt](cover.jpg)"
    $contentLines += ''
  }

  $contentLines += '{{book_title}}'
  if ($titleContinuation) {
    $contentLines += '{{book_title_continuation}}'
  }
  if ($subtitle) {
    $contentLines += '{{sub_title}}'
  }
  if ($caption) {
    $contentLines += '{{book_caption}}'
  }
  if ($completionDate) {
    $contentLines += 'Completed on: {{completion_date}}'
  }
  if ($authorName) {
    $contentLines += 'Author: {{author_name}}'
  }

  $contentLines += @(
    '',
    '```{=latex}',
    '\newpage',
    '```',
    '```{=openxml}',
    '<w:p><w:r><w:br w:type="page"/></w:r></w:p>',
    '```'
  )

  $content = $contentLines -join [Environment]::NewLine
  $content | Set-Content -LiteralPath $tmp -Encoding utf8

  return $tmp
}

function New-PageBreakMarkdown {
  param([string]$OutputDir)

  $tmp = Join-Path $OutputDir ("page-break-{0}.md" -f ([Guid]::NewGuid().ToString('N')))
  $contentLines = @(
    '```{=latex}',
    '\clearpage',
    '```',
    '```{=openxml}',
    '<w:p><w:r><w:br w:type="page"/></w:r></w:p>',
    '```'
  )
  ($contentLines -join [Environment]::NewLine) | Set-Content -LiteralPath $tmp -Encoding utf8
  return $tmp
}

function Invoke-PandocBuild {
  param(
    [string[]]$Inputs,
    [string]$MetadataFile,
    [string]$LuaFilter,
    [string]$OutputFile,
    [string]$ResourcePath,
    [switch]$Pdf
  )

  $args = @(
    '--from', 'markdown',
    '--lua-filter', $LuaFilter,
    '--metadata-file', $MetadataFile,
    '--resource-path', $ResourcePath,
    '--output', $OutputFile
  )

  if ($Pdf) {
    $args += @('--pdf-engine', 'xelatex')
  }

  $args += $Inputs
  & pandoc @args
}

function Optimize-Pdf {
  param(
    [string]$InputPdf,
    [string]$OptimizedPdf,
    [string]$PdfaPdf
  )

  $gs = Get-Command gswin64c -ErrorAction SilentlyContinue
  if (-not $gs) {
    $gs = Get-Command gs -ErrorAction SilentlyContinue
  }

  if (-not $gs) {
    Write-Warning 'Ghostscript not found. Skipping optimized PDF and PDF/A outputs.'
    return
  }

  $optimizedArgs = @(
    '-sDEVICE=pdfwrite',
    '-dCompatibilityLevel=1.6',
    '-dPDFSETTINGS=/printer',
    '-dNOPAUSE',
    '-dQUIET',
    '-dBATCH',
    "-sOutputFile=$OptimizedPdf",
    $InputPdf
  )
  & $gs.Path @optimizedArgs
  if ($LASTEXITCODE -ne 0) {
    throw "Ghostscript failed while writing '$OptimizedPdf'."
  }

  $pdfaArgs = @(
    '-sDEVICE=pdfwrite',
    '-dCompatibilityLevel=1.4',
    '-dPDFA=2',
    '-dNOOUTERSAVE',
    '-dNOPAUSE',
    '-dQUIET',
    '-dBATCH',
    '-sProcessColorModel=DeviceRGB',
    '-sColorConversionStrategy=UseDeviceIndependentColor',
    '-sColorConversionStrategyForImages=UseDeviceIndependentColor',
    "-sOutputFile=$PdfaPdf",
    $InputPdf
  )
  & $gs.Path @pdfaArgs
  if ($LASTEXITCODE -ne 0) {
    throw "Ghostscript failed while writing '$PdfaPdf'."
  }
}

if ($Command -eq 'NewBook') {
  New-Book -BookName $Name
  exit 0
}

Assert-Command 'pandoc'

if ($Clean -and (Test-Path -LiteralPath $BuildDir)) {
  Remove-Item -LiteralPath $BuildDir -Recurse -Force
}

if (-not (Test-Path -LiteralPath $BuildDir)) {
  New-Item -ItemType Directory -Path $BuildDir | Out-Null
}

$bookDirs = Get-BookDirectories
if (-not $bookDirs) {
  Write-Warning "No book directories found under '$DraftsDir'."
  exit 0
}

foreach ($bookDirInfo in $bookDirs) {
  $bookDir = $bookDirInfo.FullName
  $metadataPath = @(
    (Join-Path $bookDir 'metadata.yml'),
    (Join-Path $bookDir 'metadata.yaml')
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

  if (-not $metadataPath) {
    Write-Warning "Skipping '$($bookDirInfo.Name)' because metadata.yml is missing."
    continue
  }

  $metadata = Read-MetadataFile $metadataPath
  $bookTitle = if ($metadata.book_title) { $metadata.book_title } else { $bookDirInfo.Name }
  $safeTitle = Get-SafeFileName $bookTitle
  $outputBookDir = Join-Path $BuildDir $bookDirInfo.Name
  $docxPath = Join-Path $outputBookDir ($safeTitle + '.docx')
  $pdfPath = Join-Path $outputBookDir ($safeTitle + '_full.pdf')
  $optimizedPdfPath = Join-Path $outputBookDir ($safeTitle + '_full_optimized.pdf')
  $pdfaPath = Join-Path $outputBookDir ($safeTitle + '_full_PDFA.pdf')

  $needsBuild = Test-BookNeedsBuild -BookDir $bookDir -OutputFiles @($docxPath, $pdfPath, $optimizedPdfPath, $pdfaPath)
  if (-not $needsBuild) {
    Write-Info "Skipping '$($bookDirInfo.Name)' because nothing changed."
    continue
  }

  if (Test-Path -LiteralPath $outputBookDir) {
    Remove-Item -LiteralPath $outputBookDir -Recurse -Force
  }
  New-Item -ItemType Directory -Path $outputBookDir | Out-Null

  $chapterFiles = Get-ChapterFiles $bookDir
  if (-not $chapterFiles) {
    Write-Warning "Skipping '$($bookDirInfo.Name)' because no chapter files were found."
    Remove-Item -LiteralPath $outputBookDir -Recurse -Force -ErrorAction SilentlyContinue
    continue
  }

  $coverFile = New-CoverMarkdown -Metadata $metadata -BookDir $bookDir -OutputDir $outputBookDir
  $frontMatter = @(
    $coverFile,
    (Join-Path $FrontMatterDir '01_copyright.md'),
    (Join-Path $FrontMatterDir '02_toc.md')
  )
  $backMatter = Join-Path $BackMatterDir '999_endnotes.md'
  $pageBreakFile = New-PageBreakMarkdown -OutputDir $outputBookDir

  $inputs = @()
  $inputs += $frontMatter
  for ($i = 0; $i -lt $chapterFiles.Count; $i++) {
    if ($i -gt 0) {
      $inputs += $pageBreakFile
    }
    $inputs += $chapterFiles[$i].FullName
  }
  $inputs += $backMatter

  Write-Info "Building '$bookTitle' -> $outputBookDir"
  Invoke-PandocBuild -Inputs $inputs -MetadataFile $metadataPath -LuaFilter (Join-Path $ScriptsDir 'replace_vars.lua') -OutputFile $docxPath -ResourcePath $bookDir
  Invoke-PandocBuild -Inputs $inputs -MetadataFile $metadataPath -LuaFilter (Join-Path $ScriptsDir 'replace_vars.lua') -OutputFile $pdfPath -ResourcePath $bookDir -Pdf
  Optimize-Pdf -InputPdf $pdfPath -OptimizedPdf $optimizedPdfPath -PdfaPdf $pdfaPath

  Remove-Item -LiteralPath $coverFile -Force -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath $pageBreakFile -Force -ErrorAction SilentlyContinue
}
