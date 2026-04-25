**Table of Contents**

```{=openxml}
<w:p>
  <w:r><w:fldChar w:fldCharType="begin"/></w:r>
  <w:r><w:instrText xml:space="preserve"> TOC \\o "1-3" \\h \\z \\u </w:instrText></w:r>
  <w:r><w:fldChar w:fldCharType="separate"/></w:r>
  <w:r><w:t>Table of Contents</w:t></w:r>
  <w:r><w:fldChar w:fldCharType="end"/></w:r>
</w:p>
```

\tableofcontents
\newpage
```{=latex}
\pagenumbering{arabic}
```
```{=openxml}
<w:p>
  <w:pPr>
    <w:sectPr>
      <w:type w:val="nextPage"/>
      <w:pgNumType w:fmt="decimal" w:start="1"/>
    </w:sectPr>
  </w:pPr>
</w:p>
```
