```{=latex}
\clearpage
\thispagestyle{empty}
\begin{center}
{\fontsize{26}{30}\selectfont\bfseries {{book_title}}}\\[0.6em]
{\fontsize{26}{30}\selectfont\bfseries {{book_title_continuation}}}\\[0.6em]
{\fontsize{26}{30}\selectfont\bfseries {{book_caption}}}

{\fontsize{12}{14}\selectfont {{sub_title}}}
\end{center}

\vfill
\begin{flushleft}
Completed on: {{completion_date}}\\
Author: {{author_name}}
\end{flushleft}
\newpage
```

```{=openxml}
<w:p>
  <w:pPr><w:jc w:val="center"/><w:spacing w:after="240"/></w:pPr>
  <w:r><w:rPr><w:b/><w:sz w:val="52"/></w:rPr><w:t>{{book_title}}</w:t></w:r>
</w:p>
<w:p/>
<w:p>
  <w:pPr><w:jc w:val="center"/><w:spacing w:after="240"/></w:pPr>
  <w:r><w:rPr><w:b/><w:sz w:val="52"/></w:rPr><w:t>{{book_title_continuation}}</w:t></w:r>
</w:p>
<w:p/>
<w:p>
  <w:pPr><w:jc w:val="center"/><w:spacing w:after="240"/></w:pPr>
  <w:r><w:rPr><w:b/><w:sz w:val="52"/></w:rPr><w:t>{{sub_title}}</w:t></w:r>
</w:p>
<w:p>
  <w:pPr><w:jc w:val="center"/></w:pPr>
  <w:r><w:rPr><w:sz w:val="24"/></w:rPr><w:t>{{book_caption}}</w:t></w:r>
</w:p>
<w:p/><w:p/><w:p/><w:p/><w:p/><w:p/><w:p/><w:p/>
<w:p>
  <w:pPr><w:jc w:val="left"/></w:pPr>
  <w:r><w:rPr><w:sz w:val="24"/></w:rPr><w:t>Completed on: {{completion_date}}</w:t></w:r>
</w:p>
<w:p>
  <w:pPr><w:jc w:val="left"/></w:pPr>
  <w:r><w:rPr><w:sz w:val="24"/></w:rPr><w:t>Author: {{author_name}}</w:t></w:r>
</w:p>
<w:p>
  <w:pPr>
    <w:sectPr>
      <w:type w:val="nextPage"/>
      <w:pgNumType w:fmt="roman" w:start="1"/>
    </w:sectPr>
  </w:pPr>
</w:p>
```
