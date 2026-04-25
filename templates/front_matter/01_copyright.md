```{=latex}
\pagenumbering{roman}
\vspace*{\fill}
\noindent
{\raggedright
Copyright (c) {{copyright_year}} {{copyright_holder}}\\
{{copyright_statement}}
}
\newpage
```

```{=openxml}
<w:p>
  <w:pPr><w:jc w:val="left"/><w:spacing w:before="12000"/></w:pPr>
  <w:r><w:t>Copyright (c) {{copyright_year}} {{copyright_holder}}</w:t></w:r>
</w:p>
<w:p><w:r><w:t>{{copyright_statement}}</w:t></w:r></w:p>
<w:p><w:r><w:br w:type="page"/></w:r></w:p>
```
